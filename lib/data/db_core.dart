// ignore_for_file: unused_import
part of 'database_service.dart';

Future<void>? _foregroundDataRefreshFuture;
Timer? _appOpenSyncRetryTimer;
Timer? _webStartupRecoveryTimer;

/// Start realtime first, but never let a slow handshake or write queue gate
/// the initial authenticated snapshot. Realtime keeps connecting in parallel.
@visibleForTesting
Future<void> lifeOsPrioritizeForegroundSnapshot({
  required Future<void> Function() connectRealtime,
  required Future<void> Function() pullSnapshot,
  required Future<void> Function() drainOutbox,
  Duration realtimeGrace = const Duration(seconds: 1),
}) async {
  try {
    await connectRealtime().timeout(realtimeGrace);
  } catch (_) {
    // The subscriptions handle their own retries.
  }
  try {
    await pullSnapshot();
  } finally {
    unawaited(drainOutbox().catchError((Object _, StackTrace _) {}));
  }
}

/// Start both independent authenticated reads before waiting for either one.
@visibleForTesting
Future<void> lifeOsReadForegroundRecordsAndPlans({
  required Future<void> Function() readRecords,
  required Future<void> Function() readPlans,
}) => Future.wait<void>([readPlans(), readRecords()]);

/// Start each outbox independently, even if another takes time or throws.
@visibleForTesting
Future<void> lifeOsDrainIndependentOutboxes({
  required Future<void> Function() records,
  required Future<void> Function() plans,
  required Future<void> Function() categories,
}) => Future.wait<void>([
  Future<void>.sync(records),
  Future<void>.sync(plans),
  Future<void>.sync(categories),
]);

/// A Web journal can be owned by another tab or still opening. The root
/// watchdog already offers a retry; do not report success before the same
/// account's restore has actually finished. Abandoning the Future can race
/// a subsequent initialization and incorrectly display a sign-in screen.
@visibleForTesting
Future<void> lifeOsAwaitLocalCacheRestore(
  Future<void> restoring, {
  required bool isWeb,
  required void Function() onNativeTimeout,
  Duration nativeTimeout = const Duration(seconds: 25),
}) async {
  if (isWeb) {
    await restoring;
    return;
  }
  await restoring.timeout(nativeTimeout, onTimeout: onNativeTimeout);
}

/// Bootstrap, PocketBase init/health, lifecycle observer, realtime reconnect,
/// loadInitialData, clearLocalStateOnSignOut.
extension DbCoreExtension on DatabaseService {
  // ---------------------------------------------------------------------------
  // PocketBase init & health
  // ---------------------------------------------------------------------------

  Future<void> ensurePocketBaseReady({bool verifyReachability = true}) async {
    if (_pocketBase == null) {
      final prefs = await SharedPreferences.getInstance();
      final baseUrl = kPocketBaseUrl;
      _pocketBase = PocketBase(
        baseUrl,
        authStore: AsyncAuthStore(
          save: (data) async =>
              prefs.setString(DatabaseService._pbAuthPrefsKey, data),
          initial: prefs.getString(DatabaseService._pbAuthPrefsKey),
          clear: () async => prefs.remove(DatabaseService._pbAuthPrefsKey),
        ),
      );
      if (kDebugMode && !_pbHttpBackoffActive) {
        debugPrint('[PB_BASE_URL] $baseUrl');
        debugPrint(
          '[PB] PocketBase SDK ready — base URL $baseUrl (auth prefs key $DatabaseService._pbAuthPrefsKey)',
        );
      }
    }
    // Boot needs an authStore instance, not a blocking health round-trip.
    // The first post-shell foreground sync verifies connectivity.
    if (verifyReachability) await _maybeVerifyPocketBaseReachable();
    _attachPocketBaseRealtimeGuards();
    SyncManager.instance.attachIfNeeded();
  }

  void _attachPocketBaseRealtimeGuards() {
    if (_pocketBaseRealtimeGuardsAttached || _pocketBase == null) return;
    _pocketBaseRealtimeGuardsAttached = true;
    _pocketBase!.realtime.onDisconnect = (subscriptions) {
      if (subscriptions.isEmpty || isPbRealtimeUnavailable) return;
      // PocketBase's realtime client preserves the registered topics and
      // reconnects/resubmits them itself. Starting our own delayed teardown here
      // races that built-in reconnect and creates avoidable cross-device gaps.
      planStreamLifecycleLog(
        'realtime transport disconnected; sdk autoreconnect active '
        'subscriptions=${subscriptions.length}',
      );
    };
  }

  bool _isRealtimeEndpointUnavailableError(Object e) {
    if (e is ClientException && e.statusCode == 404) return true;
    final s = e.toString().toLowerCase();
    return s.contains('/api/realtime') && s.contains('404') ||
        s.contains('failed to establish sse');
  }

  void _markRealtimeEndpointUnavailable(
    Object e, {
    String source = 'realtime',
  }) {
    if (!_isRealtimeEndpointUnavailableError(e) &&
        !(e is ClientException && e.statusCode == 404)) {
      return;
    }
    const retryDelay = Duration(seconds: 30);
    _realtimeEndpointUnavailableUntil = DateTime.now().add(retryDelay);
    planStreamLifecycleLog(
      'realtimeSubscribe status=error code=404 source=$source '
      'retryAt=${_realtimeEndpointUnavailableUntil!.toIso8601String()}',
    );
    unawaited(_cancelRecordsRealtimeSubscription());
    unawaited(_cancelPlansRealtimeSubscription());
    unawaited(_cancelCatalogRealtimeSubscriptions());
    _recordsRealtimeReconnectTimer?.cancel();
    _plansRealtimeReconnectTimer?.cancel();
    _catalogRealtimeReconnectTimer?.cancel();
    _recordsRealtimeReconnectTimer = Timer(retryDelay, () {
      _recordsRealtimeReconnectTimer = null;
      _realtimeEndpointUnavailableUntil = null;
      if (!_hasAuthenticatedUserId) return;
      unawaited(_startRecordsRealtimeSubscription());
      unawaited(_startPlansRealtimeSubscription());
      unawaited(_startCatalogRealtimeSubscriptions());
    });
    offlineSync.reconcileStuckSyncingBanner(
      syncFlushInFlight: isSyncFlushInFlight,
    );
  }

  void _handleRealtimeSubscribeFailure(Object e, {required String source}) {
    if (_isRealtimeEndpointUnavailableError(e) ||
        (e is ClientException && e.statusCode == 404)) {
      _markRealtimeEndpointUnavailable(e, source: source);
      return;
    }
    planStreamLifecycleLog(
      'realtimeSubscribe status=error source=$source exception=$e',
    );
  }

  Future<void> _maybeVerifyPocketBaseReachable() async {
    final now = DateTime.now();
    final until = _pbReadBackoffUntil;
    if (until != null && now.isBefore(until)) {
      return;
    }
    final lastProbe = _pbLastHealthProbeAt;
    if (lastProbe != null &&
        _pbLastHealthOk == true &&
        now.difference(lastProbe) < DatabaseService._kMinGapHealthWhenOk) {
      return;
    }
    final report = _captureSyncFailure();
    try {
      await _pb.health.check().timeout(const Duration(seconds: 3));
      _clearPocketBaseConnectivityBackoff();
      _pbLastHealthProbeAt = DateTime.now();
      final wasOk = _pbLastHealthOk;
      _pbLastHealthOk = true;
      if (kDebugMode && wasOk != true) {
        debugPrint('[PB] /api/health OK — $kPocketBaseUrl');
      }
    } catch (e) {
      report(SyncDiagnosticOperation.serverCheck, e is ClientException ? e.statusCode : null);
      _registerPocketBaseUnreachable(e);
    }
  }

  void _registerPocketBaseUnreachable(Object e) {
    final until = DateTime.now().add(
      const Duration(seconds: DatabaseService._pbCircuitCooldownSeconds),
    );
    if (_androidSyncDiagnostics && e is TimeoutException) {
      _pbAndroidHealthTimeoutUntil = until;
    } else {
      _pbNextAllowedNetworkAt = until;
    }
    if (_androidSyncDiagnostics) {
      syncDiagnostics.updateCooldown(_pbReadBackoffUntil);
    }
    _pbLastHealthProbeAt = DateTime.now();
    final wasOk = _pbLastHealthOk;
    _pbLastHealthOk = false;
    if (kDebugMode && wasOk != false) {
      debugPrint(
        '[PB] /api/health failed — circuit ${DatabaseService._pbCircuitCooldownSeconds}s: $e',
      );
    }
  }

  void _clearPocketBaseConnectivityBackoff() {
    _pbNextAllowedNetworkAt = null;
    _pbAndroidHealthTimeoutUntil = null;
    if (_androidSyncDiagnostics) syncDiagnostics.updateCooldown(null);
  }

  bool _isPbCircuitWorthyFailure(Object e) {
    if (e is ClientException) {
      final c = e.statusCode;
      if (c == 404 || c == 408 || c == 425 || c == 429) return true;
      if (c >= 500) return true;
      if (c <= 0) return true;
      final blob = '${e.originalError} $e'.toLowerCase();
      if (blob.contains('socket') ||
          blob.contains('connection refused') ||
          blob.contains('failed host lookup') ||
          blob.contains('network is unreachable') ||
          blob.contains('timed out') ||
          blob.contains('connection reset')) {
        return true;
      }
    }
    final s = e.toString().toLowerCase();
    return e is TimeoutException ||
        s.contains('socketexception') ||
        s.contains('connection refused') ||
        s.contains('failed host lookup') ||
        s.contains('connection reset') ||
        s.contains('err_connection_refused');
  }

  void _maybeOpenPbCircuitFromListFailure(Object e, String reason) {
    if (!_isPbCircuitWorthyFailure(e)) return;
    _pbNextAllowedNetworkAt = DateTime.now().add(
      const Duration(seconds: DatabaseService._pbCircuitCooldownSeconds),
    );
    if (_androidSyncDiagnostics) syncDiagnostics.updateCooldown(_pbReadBackoffUntil);
    if (kDebugMode) {
      debugPrint(
        '[PB] $reason — circuit ${DatabaseService._pbCircuitCooldownSeconds}s (404/connection): $e',
      );
    }
  }

  /// Same as [_maybeVerifyPocketBaseReachable] — used from [_loadInner] (debug builds).
  Future<void> _debugPocketBaseHealth() async {
    await _maybeVerifyPocketBaseReachable();
  }

  // ---------------------------------------------------------------------------
  // Realtime reconnect
  // ---------------------------------------------------------------------------

  /// Re-subscribe to `records` + `plans` realtime after auth when init ran without a session.
  Future<void> ensureRecordsRealtimeBridge() async {
    if (isPbRealtimeUnavailable) return;
    _recordsRealtimeReconnectTimer?.cancel();
    _recordsRealtimeReconnectTimer = null;
    _recordsRealtimeFailureStreak = 0;
    unawaited(_startRecordsRealtimeSubscription());
    unawaited(ensurePlansRealtimeBridge());
  }

  Duration _recordsRealtimeDelayForCurrentFailureStreak() {
    final idx = _recordsRealtimeFailureStreak.clamp(
      0,
      DatabaseService._kRealtimeBackoffSeconds.length - 1,
    );
    return Duration(seconds: DatabaseService._kRealtimeBackoffSeconds[idx]);
  }

  void _logRecordsRealtimeSubscribeQuiet(Object e) {
    final now = DateTime.now();
    if (_lastRealtimeSubscribeErrorLogAt != null &&
        now.difference(_lastRealtimeSubscribeErrorLogAt!) <
            const Duration(seconds: 5)) {
      return;
    }
    _lastRealtimeSubscribeErrorLogAt = now;
    DatabaseService._log(
      'records realtime subscribe failed (next backoff ${_recordsRealtimeDelayForCurrentFailureStreak().inSeconds}s): $e',
    );
  }

  void _scheduleRecordsRealtimeReconnectAfterFailure() {
    if (!_hasAuthenticatedUserId) return;
    if (isPbRealtimeUnavailable) return;
    _recordsRealtimeReconnectTimer?.cancel();
    final delay = _recordsRealtimeDelayForCurrentFailureStreak();
    if (_recordsRealtimeFailureStreak <
        DatabaseService._kRealtimeBackoffSeconds.length) {
      _recordsRealtimeFailureStreak++;
    }
    _recordsRealtimeReconnectTimer = Timer(delay, () {
      _recordsRealtimeReconnectTimer = null;
      unawaited(_startRecordsRealtimeSubscription());
    });
  }

  // ---------------------------------------------------------------------------
  // Cache hydration
  // ---------------------------------------------------------------------------

  Future<void> _hydrateRecordsCacheFromPrefsIfEmpty({
    bool restorePending = true,
    bool reportJournalFailure = false,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final owner = currentProfileId;
      if (owner == null || owner.isEmpty) return;
      if (_cachedFlatRecords.isEmpty) {
        final key = _scopedDataCacheKey(DatabaseService._cacheRecordsFlatKey);
        final durable = kIsWeb
            ? await WebRecordJournal.readRecordsSnapshot(key)
                .timeout(const Duration(milliseconds: 180), onTimeout: () => null)
            : null;
        if (currentProfileId != owner) return;
        final raw = durable ?? prefs.getString(key);
        if (_cachedFlatRecords.isEmpty && raw != null && raw.isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            _cachedFlatRecords = [
              for (final e in decoded)
                if (e is Map) Map<String, dynamic>.from(e),
            ];
          }
        }
      }
      if (restorePending) {
        await _mergePendingRecordCreatesIntoRows(_cachedFlatRecords, prefs);
      }
      _syncCanonicalRunningBusinessIdCache('prefsHydrate');
    } catch (e) {
      if (kIsWeb && restorePending) {
        offlineSync.markRecordJournalUnavailable();
      }
      DatabaseService._log('record cache hydration failed: $e');
      if (reportJournalFailure) rethrow;
    }
  }

  Future<void> _persistRecordsBootCache(String key, String json) async {
    if (kIsWeb) {
      // Keep the legacy cache as a fallback; large histories can exceed
      // localStorage quota, which must not make the next reload a cold start.
      if (await WebRecordJournal.writeRecordsSnapshot(key, json)) return;
    }
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(key, json);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Lifecycle observer
  // ---------------------------------------------------------------------------

  void _scheduleAppOpenSyncRetry() {
    _appOpenSyncRetryTimer?.cancel();
    final until = _pbReadBackoffUntil;
    final remaining = until?.difference(DateTime.now()) ?? Duration.zero;
    final delay = remaining.isNegative ? Duration.zero : remaining;
    _appOpenSyncRetryTimer = Timer(
      delay + const Duration(milliseconds: 250),
      () {
        _appOpenSyncRetryTimer = null;
        if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) {
          return;
        }
        unawaited(refreshForegroundData());
      },
    );
  }

  void _registerAppLifecycleObserverOnce() {
    if (DatabaseService._appLifecycleObserverRegistered) return;
    DatabaseService._appLifecycleObserver.onResumed = () {
      if (_pbHttpBackoffActive) {
        _scheduleAppOpenSyncRetry();
      } else {
        unawaited(refreshForegroundData());
      }
    };
    WidgetsBinding.instance.addObserver(DatabaseService._appLifecycleObserver);
    DatabaseService._appLifecycleObserverRegistered = true;
  }

  void _unregisterAppLifecycleObserver() {
    if (!DatabaseService._appLifecycleObserverRegistered) return;
    WidgetsBinding.instance.removeObserver(
      DatabaseService._appLifecycleObserver,
    );
    DatabaseService._appLifecycleObserverRegistered = false;
    DatabaseService._appLifecycleObserver.onResumed = null;
  }

  // ---------------------------------------------------------------------------
  // Sign-out
  // ---------------------------------------------------------------------------

  void clearLocalStateOnSignOut() {
    _recordsSessionGeneration++;
    _webStartupRecoveryTimer?.cancel();
    _webStartupRecoveryTimer = null;
    if (kIsWeb) WebRecordJournal.startupRecoveryPending = false;
    _notesTimestampHydrationSession = null;
    _notesTimestampHydrationFetchedAt = null;
    _notesTimestampHydrationInFlight = null;
    _recordsRealtimeDuringFullFetch.clear();
    _unregisterAppLifecycleObserver();
    _appOpenSyncRetryTimer?.cancel();
    _appOpenSyncRetryTimer = null;
    _foregroundDataRefreshFuture = null;
    _planAlarmRescheduleDebounceTimer?.cancel();
    _planAlarmRescheduleDebounceTimer = null;
    _planningNotifyNetworkDebounceTimer?.cancel();
    _planningNotifyNetworkDebounceTimer = null;
    _planningLocalRefreshDebounceTimer?.cancel();
    _planningLocalRefreshDebounceTimer = null;
    _planningHeavySideEffectsDebounceTimer?.cancel();
    _planningHeavySideEffectsDebounceTimer = null;
    _activeNotesEditorSessions = 0;
    _planningHeavySideEffectsDeferredForNotes = false;
    _planningRefreshWantsNetworkPump = false;
    unawaited(NotificationService.instance.cancelAllPlanReminders());
    unawaited(_cancelPlansRealtimeSubscription());
    unawaited(_cancelCatalogRealtimeSubscriptions());
    _catalogRealtimeReconnectTimer?.cancel();
    _catalogRealtimeReconnectTimer = null;
    _allPlansUserCache = [];
    _allPlansUserCacheFetchedAt = null;
    _recordsRealtimeReconnectTimer?.cancel();
    _recordsRealtimeReconnectTimer = null;
    _recordsRealtimeFailureStreak = 0;
    _lastRealtimeSubscribeErrorLogAt = null;
    unawaited(_cancelRecordsRealtimeSubscription());
    try {
      _pocketBase?.authStore.clear();
    } catch (_) {}
    _clearPocketBaseConnectivityBackoff();
    _lastSuccessfulRecordsNetworkFetchAt = null;
    _pbLastHealthProbeAt = null;
    _pbLastHealthOk = null;
    try {
      _isInitialized = false;
      currentProfileId = null;
      _loadErrorMessage = null;
      _rules = [];
      _reservedCategorySlugsLower.clear();
      _categoryDialogUniverse = [];
      _tasksCache = [];
      _cachedFlatRecords = [];
      _resetCanonicalRunningBusinessIdCache();
      _timelineWarmWindow?.invalidateAll();
      _plansWarmWindow?.invalidateAll();
      _timelineBodyCache?.invalidateAll();
      _plansBodyCache?.invalidateAll();
      _settings = UserSettings(userId: '');
      _profileHydratedFromPb = false;
      _profileHydrationError = null;
      _profilePbRecordId = null;
      _resetTagCatalog();
      _lastAggregatedKey = null;
      _lastStatsNodeRoots = null;
      _recordRestDefinitive404Keys.clear();
      _planningOptimisticByDateKey.clear();
      _optimisticDeletedPlanKeys.clear();
      _pendingPlanMutationRevisionByBusinessId.clear();
      _primaryHighlanderNetworkChain = Future.value();
      _settingsController.add(_settings);
      _categoryController.add(List.from(_rules));
      _tasksController.add(List.from(_tasksCache));
      currentLocale.value = 'en';
      clearOptimisticTimelineUi();
      _stopRecordInFlightKeys.clear();
      _writeRecordMutationInFlight = false;
      _cancelPlanOrderDebounceTimer();
      _pendingPlanOrderSyncList = null;
      _planReorderBaselineByPlanId = null;
      _cancelCategoryOrderDebounceTimer();
      _pendingCategoryOrderSyncList = null;
      _categoryReorderBaselineByLocalId = null;
      _profilePbRecordId = null;
    } catch (_) {}
    unawaited(() async {
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        await prefs.remove(_profileThemeModeKey);
        await prefs.remove(_profileTzLabelKey);
        await prefs.remove(_profileTzOffsetKey);
      } catch (_) {}
    }());
  }

  // ---------------------------------------------------------------------------
  // Data region
  // ---------------------------------------------------------------------------

  Future<void> setDataRegion(String region) async {
    _dataRegion = region == 'russia' ? 'russia' : 'global';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dataRegionKey, _dataRegion);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Load initial data
  // ---------------------------------------------------------------------------

  Future<bool> loadInitialData(String uid) async {
    await ensurePocketBaseReady(verifyReachability: false);
    _isInitialized = false;
    _loadErrorMessage = null;
    _profileHydratedFromPb = false;
    _profileHydrationError = null;
    final trimmed = uid.trim();
    if (trimmed.isEmpty) {
      _loadErrorMessage = 'Invalid profile';
      _isInitialized = true;
      return false;
    }
    currentProfileId = trimmed;
    if (kIsWeb) WebRecordJournal.startupRecoveryPending = true;
    try {
      _prefs = await SharedPreferences.getInstance();
      // Server health is checked by refreshForegroundData after the shell
      // paints; do not pay up to 3s here on every reload.
      if (kIsWeb) print('WEB_BOOT_STAGE stage=profile status=start');
      await StartupLog.stageAsync(
        'profileFetch',
        () => _loadSettingsFromNoco().timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            throw _ProfileFetchFailedException(
              0,
              'Could not load your profile settings.',
            );
          },
        ),
        blocksFirstFrame: true,
      );
      if (kIsWeb) print('WEB_BOOT_STAGE stage=profile status=ready');
      await StartupLog.stageAsync(
        'localCacheRestore',
        () => lifeOsAwaitLocalCacheRestore(
          _loadInnerAfterProfile(),
          isWeb: kIsWeb,
          onNativeTimeout: () {
            _loadErrorMessage ??=
                'Data sync timed out; profile loaded — tap Profile to retry sync.';
          },
        ),
        blocksFirstFrame: true,
      );
      return true;
    } on _ProfileFetchFailedException catch (e) {
      _profileHydratedFromPb = false;
      _profileHydrationError =
          e.message ?? 'Could not load your profile settings.';
      _loadErrorMessage = _profileHydrationError;
      _isInitialized = false;
      return false;
    } catch (e, st) {
      // ignore: avoid_print
      print('DatabaseService.loadInitialData failed: $e\n$st');
      if (!_profileHydratedFromPb) {
        _profileHydrationError ??= 'Could not load your profile settings.';
        _isInitialized = false;
        return false;
      }
      _isInitialized = true;
      _loadErrorMessage = 'Sync Error: $e';
      _settingsController.add(_settings);
      return true;
    }
  }

  /// Wear OS companion: skips planning fetch and startup maintenance.
  Future<bool> loadInitialDataWearLite(String uid) async {
    await ensurePocketBaseReady();
    _isInitialized = false;
    _loadErrorMessage = null;
    _profileHydratedFromPb = false;
    _profileHydrationError = null;
    final trimmed = uid.trim();
    if (trimmed.isEmpty) {
      _loadErrorMessage = 'Invalid profile';
      _isInitialized = true;
      return false;
    }
    currentProfileId = trimmed;
    try {
      _prefs = await SharedPreferences.getInstance();
      await _debugPocketBaseHealth();
      await _loadSettingsFromNoco().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw _ProfileFetchFailedException(
            0,
            'Could not load your profile settings.',
          );
        },
      );
      await _loadInnerWearLiteAfterProfile().timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          _loadErrorMessage ??= 'Wear data sync timed out.';
        },
      );
      return true;
    } on _ProfileFetchFailedException catch (e) {
      _profileHydratedFromPb = false;
      _profileHydrationError =
          e.message ?? 'Could not load your profile settings.';
      _loadErrorMessage = _profileHydrationError;
      _isInitialized = false;
      return false;
    } catch (e, st) {
      // ignore: avoid_print
      print('DatabaseService.loadInitialDataWearLite failed: $e\n$st');
      if (!_profileHydratedFromPb) {
        _profileHydrationError ??= 'Could not load your profile settings.';
        _isInitialized = false;
        return false;
      }
      _isInitialized = true;
      _loadErrorMessage = 'Sync Error: $e';
      _settingsController.add(_settings);
      return true;
    }
  }

  Future<void> _loadInnerWearLiteAfterProfile() async {
    // Category hydration is cache-safe under PocketBase backoff. Never render
    // a partial shell with records but an empty category tree.
    await _loadRulesFromNoco();
    if (_pbHttpBackoffActive) {
      await bootstrapTimelineRecordsCacheFromPrefsAtBoot();
      _loadErrorMessage ??= 'PocketBase unreachable; retry scheduled.';
      _settingsController.add(_settings);
      _categoryController.add(List.from(_rules));
      _tasksController.add(List.from(_tasksCache));
      _isInitialized = true;
      return;
    }
    await bootstrapTimelineRecordsCacheFromPrefsAtBoot();
    try {
      await _fetchRecordsIntoCache(forceNetwork: true);
    } catch (_) {}
    _settingsController.add(_settings);
    _categoryController.add(List.from(_rules));
    _tasksController.add(List.from(_tasksCache));
    _isInitialized = true;
    _registerAppLifecycleObserverOnce();
    // LAW_OF_THE_MAIN_THREAD / Wear-lite: do not block watch bootstrap on realtime socket.
    unawaited(
      _startRecordsRealtimeSubscription().catchError(
        (Object _, StackTrace _) {},
      ),
    );
  }

  Future<void> _loadInnerAfterProfile() async {
    // Restore the complete known category tree before showing the shell, but
    // never keep the user waiting for a category network request.
    if (kIsWeb) print('WEB_BOOT_STAGE stage=category_cache status=start');
    await restoreCategoryRulesFromLocalCacheAtBoot();
    if (kIsWeb) print('WEB_BOOT_STAGE stage=tag_cache status=start');
    await restoreTagCatalogFromLocalCacheAtBoot();
    if (kIsWeb) {
      await _restoreWebDisplayBeforeJournal();
      return;
    }
    await restorePendingPlanDeletionsAtBoot();
    if (_pbHttpBackoffActive) {
      await bootstrapTimelineRecordsCacheFromPrefsAtBoot(criticalOnly: true);
      await restorePlansWarmSnapshotsFromDiskAtBoot();
      await DatabaseService.instance.scrubPersistedPlanningDayCachesOnRestore();
      await restoreTimelineWarmSnapshotsFromDiskAtBoot();
      _loadErrorMessage ??= 'PocketBase unreachable; retry scheduled.';
      _settingsController.add(_settings);
      _categoryController.add(List.from(_rules));
      _tasksController.add(List.from(_tasksCache));
      _isInitialized = true;
      _registerAppLifecycleObserverOnce();
      _scheduleAppOpenSyncRetry();
      StartupLog.scheduleAfterFirstFrame(
        'deferredBootWork',
        _runDeferredBootWorkAfterFirstShell,
      );
      return;
    }
    await bootstrapTimelineRecordsCacheFromPrefsAtBoot(criticalOnly: true);
    await restorePlansWarmSnapshotsFromDiskAtBoot();
    await restoreTimelineWarmSnapshotsFromDiskAtBoot();
    _settingsController.add(_settings);
    _categoryController.add(List.from(_rules));
    _tasksController.add(List.from(_tasksCache));
    _isInitialized = true;
    _registerAppLifecycleObserverOnce();
    // Category reconciliation cannot gate first paint. Empty server lists
    // cannot erase the cached tree (enforced by _loadRulesFromNoco).
    unawaited(_loadRulesFromNoco().catchError((Object _, StackTrace _) {}));
    // App-open freshness is asynchronous; auth, realtime and a single catch-up
    // pull will run without blocking the restored local shell.
    unawaited(refreshForegroundData());
    StartupLog.scheduleAfterFirstFrame(
      'deferredBootWork',
      _runDeferredBootWorkAfterFirstShell,
    );
  }

  /// Web display cache and durable mutation journal are two different things.
  /// Never let a stalled IndexedDB queue gate the authenticated shell. Until
  /// its projection is recovered, new local mutations cannot be accepted
  /// against stale history. No queue is interpreted as empty or discarded.
  Future<void> _restoreWebDisplayBeforeJournal() async {
    final owner = currentProfileId;
    final generation = _recordsSessionGeneration;
    WebRecordJournal.startupRecoveryPending = true;
    print('WEB_BOOT_STAGE stage=display_cache status=start');
    await bootstrapTimelineRecordsCacheFromPrefsAtBoot(
      criticalOnly: true,
      restorePending: false,
    );
    await restorePlansWarmSnapshotsFromDiskAtBoot();
    await restoreTimelineWarmSnapshotsFromDiskAtBoot();
    if (currentProfileId != owner || generation != _recordsSessionGeneration) {
      return;
    }
    _settingsController.add(_settings);
    _categoryController.add(List.from(_rules));
    _tasksController.add(List.from(_tasksCache));
    _isInitialized = true;
    _registerAppLifecycleObserverOnce();
    print('WEB_BOOT_STAGE stage=display_cache status=ready');
    StartupLog.scheduleAfterFirstFrame(
      'webJournalRecovery',
      () => _recoverWebStartupJournal(owner, generation),
    );
  }

  Future<void> _recoverWebStartupJournal(
    String? owner,
    int generation,
  ) async {
    bool sameOwner() => owner != null &&
        currentProfileId == owner &&
        generation == _recordsSessionGeneration &&
        _pocketBase?.authStore.isValid == true;
    if (!sameOwner()) return;
    _webStartupRecoveryTimer?.cancel();
    _webStartupRecoveryTimer = null;
    final warning = Timer(const Duration(milliseconds: 800), () {
      if (!sameOwner() || !WebRecordJournal.startupRecoveryPending) return;
      offlineSync.markPlanJournalUnavailable();
      offlineSync.markRecordJournalUnavailable();
      print('WEB_BOOT_STAGE stage=journal status=waiting');
    });
    try {
      // A failure is not an empty journal. Both paths keep original local
      // payloads, and only the current owner can receive their projection.
      await Future.wait<void>([
        restorePendingPlanDeletionsAtBoot(reportJournalFailure: true),
        bootstrapTimelineRecordsCacheFromPrefsAtBoot(
          criticalOnly: true,
          reportJournalFailure: true,
        ),
      ]);
      if (!sameOwner()) return;
      _notifyTimelineAfterRecordCacheMutation();
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      WebRecordJournal.startupRecoveryPending = false;
      print('WEB_BOOT_STAGE stage=journal status=ready');
      unawaited(_loadRulesFromNoco().catchError((Object _, StackTrace _) {}));
      unawaited(offlineSync.refreshPendingCount());
      unawaited(_runDeferredBootWorkAfterFirstShell());
    } catch (_) {
      if (!sameOwner()) return;
      offlineSync.markPlanJournalUnavailable();
      offlineSync.markRecordJournalUnavailable();
      print('WEB_BOOT_STAGE stage=journal status=retry');
      _webStartupRecoveryTimer = Timer(const Duration(seconds: 5), () {
        _webStartupRecoveryTimer = null;
        unawaited(_recoverWebStartupJournal(owner, generation));
      });
    } finally {
      warning.cancel();
    }
  }

  /// Non-critical boot work — runs after first rendered frame (P0U.3).
  Future<void> _runDeferredBootWorkAfterFirstShell() async {
    final projected = getProjectedToday();
    final timelineToday = getTimelineDeviceLocalToday();
    if (kUseMountedDayStrip) {
      preparePlansMountedWindowBoot(projected, criticalOnly: true);
      prepareTimelineMountedWindowBoot(timelineToday, criticalOnly: true);
      preparePlansCriticalRenderReady(projected);
      prepareTimelineCriticalRenderReady(timelineToday);
      schedulePlansMountedWindowBootBackground(projected);
      scheduleTimelineMountedWindowBootBackground(timelineToday);
    } else {
      StartupLog.deferred(name: 'plansWarmWindow', reason: 'backgroundOnly');
      StartupLog.deferred(name: 'timelineWarmWindow', reason: 'backgroundOnly');
      final warmSw = Stopwatch()..start();
      if (kPlansWarmWindowEnabled) {
        ensurePlansWarmWindow(projected);
        StartupLog.deferredConfirmedAfterFrame(name: 'plansWarmWindow');
      } else {
        StartupLog.deferred(
          name: 'plansWarmWindow',
          reason: 'p0DuplicateSafetyDisabled',
        );
      }
      ensureTimelineWarmWindow(timelineToday);
      prebuildTimelineCriticalBodiesSync(timelineToday);
      StartupLog.deferredConfirmedAfterFrame(name: 'recordsWarmWindow');
      warmSw.stop();
      StartupLog.bootStage(
        name: 'plansWarmWindow',
        ms: warmSw.elapsedMilliseconds,
        blocksFirstFrame: false,
      );
      StartupLog.bootStage(
        name: 'recordsWarmWindow',
        ms: warmSw.elapsedMilliseconds,
        blocksFirstFrame: false,
      );
    }
    StartupLog.deferred(name: 'syncBootstrap', reason: 'canRunAfterShell');
    unawaited(
      _runOneShotUntitledGhostRecordCleanDeferred().catchError(
        (Object _, StackTrace _) {},
      ),
    );
    final syncSw = Stopwatch()..start();
    try {
      await refreshForegroundData();
    } catch (_) {}
    syncSw.stop();
    StartupLog.bootStage(
      name: 'syncBootstrap',
      ms: syncSw.elapsedMilliseconds,
      blocksFirstFrame: false,
    );
    StartupLog.markInteractive();
  }

  /// Foreground/app-open refresh: arm push first, then one catch-up pull.
  /// Never polls and never requires a user gesture.
  Future<void> refreshForegroundData() {
    // The early Web shell can render before its durable local overlay. Do
    // not race that overlay with an independent catch-up/drain operation.
    if (kIsWeb && WebRecordJournal.startupRecoveryPending) {
      return Future<void>.value();
    }
    final active = _foregroundDataRefreshFuture;
    if (active != null) return active;
    late final Future<void> run;
    run = _refreshForegroundDataBody().whenComplete(() {
      if (identical(_foregroundDataRefreshFuture, run)) {
        _foregroundDataRefreshFuture = null;
      }
    });
    _foregroundDataRefreshFuture = run;
    return run;
  }

  // Allow the existing authenticated refresh to complete on Android links
  // where TLS and proxy setup can exceed the optional 3s health probe.
  Duration get _foregroundAuthDeadline => _androidSyncDiagnostics
      ? const Duration(seconds: 8)
      : const Duration(seconds: 3);

  Future<void> _refreshForegroundDataBody() async {
    if (!(currentProfileId?.isNotEmpty ?? false)) return;
    if (!_isInitialized) return;
    if (_pbHttpBackoffActive) {
      _scheduleAppOpenSyncRetry();
      return;
    }
    _appOpenSyncRetryTimer?.cancel();
    _appOpenSyncRetryTimer = null;

    final foregroundOwner = currentProfileId;
    final authenticatedOwner = _pb.authStore.record?.id ?? '';
    bool sameOwner() => _isInitialized &&
        _pb.authStore.isValid &&
        authenticatedOwner.isNotEmpty &&
        currentProfileId == foregroundOwner &&
        _pb.authStore.record?.id == authenticatedOwner;
    if (authenticatedOwner.isEmpty) return;

    // Never let an expired/revoked server token turn protected collections
    // into authoritative empty caches. PocketBase list rules intentionally
    // return 200 with zero visible rows for an unauthenticated request.
    try {
      await _pb
          .collection(PbCollections.profiles)
          .authRefresh()
          .timeout(_foregroundAuthDeadline);
    } on ClientException catch (e) {
      if (isPocketBaseSessionRejected(e.statusCode)) {
        final handler = onSessionInvalid;
        if (handler != null) {
          await handler();
        }
        return;
      }
      _maybeOpenPbCircuitFromListFailure(e, 'foregroundAuthRefresh');
      if (_pbHttpBackoffActive) {
        _scheduleAppOpenSyncRetry();
      }
      return;
    } catch (e) {
      _maybeOpenPbCircuitFromListFailure(e, 'foregroundAuthRefresh');
      if (_pbHttpBackoffActive) {
        _scheduleAppOpenSyncRetry();
      }
      return;
    }

    if (!sameOwner()) return;

    var startedPull = false;
    await lifeOsPrioritizeForegroundSnapshot(
      connectRealtime: () async {
        final realtimeBridgesRegistered =
            _recordsRealtimeUnsubscribe != null &&
            _plansRealtimeUnsubscribe != null &&
            _categoriesRealtimeUnsubscribe != null &&
            _tagsRealtimeUnsubscribe != null &&
            _profileRealtimeUnsubscribe != null;
        if (!realtimeBridgesRegistered) {
          await Future.wait<void>([
            _startRecordsRealtimeSubscription(),
            _startPlansRealtimeSubscription(),
            _startCatalogRealtimeSubscriptions(),
          ]);
          // A handshake that finished after the read began might have
          // missed events between the snapshot and topic registration.
          if (startedPull && sameOwner() && _recordsRealtimeUnsubscribe != null) {
            _realtimeTransportGapDetected = true;
            _scheduleRealtimeGapCatchUp();
          }
        }
      },
      pullSnapshot: () async {
        if (!sameOwner()) return;
        startedPull = true;
        if (_pbHttpBackoffActive) {
          _scheduleAppOpenSyncRetry();
          return;
        }
        unawaited(refreshTagCatalog());
        try {
          _lastSuccessfulRecordsNetworkFetchAt = null;
          Future<void> pullPlanningCatalog() async {
            if (!sameOwner()) return;
            await _ensureAllPlansUserCacheFresh(force: true);
            if (!sameOwner()) return;
            await _loadPlanningTasksForToday();
            if (!sameOwner()) return;
            // Publish Plans independently of a slow full-history Records pull.
            notifyPlanningRefresh(scheduleNetworkRefresh: false);
            persistPlansWarmSnapshotsToDisk();
          }
          if (kIsWeb) {
            await lifeOsReadForegroundRecordsAndPlans(
              readPlans: pullPlanningCatalog,
              readRecords: () async { await _fetchRecordsIntoCache(forceNetwork: true); },
            );
          } else {
            await _fetchRecordsIntoCache(forceNetwork: true);
            await pullPlanningCatalog();
          }
          if (!sameOwner()) return;
          unawaited(_loadRulesFromNoco().catchError((Object _, StackTrace _) {}));
          notifyPlanningRefresh(scheduleNetworkRefresh: false, pumpNetworkNow: true);
          persistPlansWarmSnapshotsToDisk();
          persistTimelineWarmSnapshotsToDisk();
        } catch (_) {
          if (sameOwner() && _pbHttpBackoffActive) _scheduleAppOpenSyncRetry();
        }
      },
      drainOutbox: () async {
        if (!sameOwner() || _pbHttpBackoffActive) return;
        await offlineSync.bootstrapFromOutboxes(pbBackoffActive: false);
        if (!sameOwner()) return;
        await flushPendingLocalMutations();
        if (sameOwner()) await _reconcileDuplicatePrimaryRunningRecords();
      },
    );
  }

  /// Recover a write-paused queue independently of incoming realtime.
  /// A locally valid token is not proof of server authentication.
  Future<void> retryAuthPausedOutgoingSync() async {
    if (!_isInitialized || !_hasAuthenticatedUserId ||
        !offlineSync.authPaused || offlineSync.pendingCount <= 0 ||
        _recordOutboxBackoffActive) {
      return;
    }
    final owner = (_pb.authStore.record?.id ?? '').trim();
    if (owner.isEmpty) return;
    try {
      await _pb.collection(PbCollections.profiles).authRefresh()
          .timeout(_foregroundAuthDeadline);
    } on ClientException catch (e) {
      if ((_pb.authStore.record?.id ?? '').trim() != owner) return;
      if (isPocketBaseSessionRejected(e.statusCode)) {
        final handler = onSessionInvalid;
        if (handler != null) await handler();
      } else {
        _maybeOpenPbCircuitFromListFailure(e, 'outgoingAuthRecovery');
      }
      return;
    } catch (e) {
      _maybeOpenPbCircuitFromListFailure(e, 'outgoingAuthRecovery');
      return;
    }
    if (!_isInitialized || !_hasAuthenticatedUserId ||
        (_pb.authStore.record?.id ?? '').trim() != owner ||
        !offlineSync.authPaused) {
      return;
    }
    offlineSync.resumeAfterAuthIfNeeded();
    await flushPendingLocalMutations();
  }

  /// Drains all local PocketBase mutation outboxes (records + plans/lists).
  Future<void> flushPendingLocalMutations() async {
    if (_hasAuthenticatedUserId) {
      try {
        if (_pb.authStore.isValid) {
          offlineSync.resumeAfterAuthIfNeeded();
        }
      } catch (_) {}
    }
    try {
      await lifeOsDrainIndependentOutboxes(
        records: flushPendingRecordMutations,
        plans: flushPendingPlanMutations,
        categories: flushPendingCategoryMutations,
      );
    } finally {
      await offlineSync.refreshPendingCount();
      offlineSync.reconcileStuckSyncingBanner(
        syncFlushInFlight: isSyncFlushInFlight,
      );
      offlineSync.reconcileAfterDrain();
    }
  }
}
