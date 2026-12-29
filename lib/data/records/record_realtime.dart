part of '../database_service.dart';

Future<void> Function()? _realtimeRecoveryConnectUnsubscribe;
Future<void>? _realtimeRecoveryConnectSubscribeFuture;
bool _realtimeTransportGapDetected = false;
Timer? _realtimeGapCatchUpTimer;
Future<void>? _realtimeGapCatchUpInFlight;
// Keep confirmed REST and SSE changes while an older full-list response is pending.
// Monotonic request order: an older REST response cannot replace a newer
// successfully applied full-list snapshot even when no SSE event was emitted.
int _recordsNetworkFetchSequence = 0;
int _recordsLastAppliedFetchSequence = 0;
int _recordsFullFetchesInFlight = 0;
int _recordsChangeSequence = 0;
int _recordsSessionGeneration = 0;
final Map<String, ({int sequence, String owner, RecordModel? row})>
    _recordsRealtimeDuringFullFetch = {};


extension RecordRealtimeExtension on DatabaseService {
  /// A malformed realtime push must not be lost silently. Recover only on
  /// exceptions/invalid events; successful pushes keep the zero-extra-GET path.
  void _recoverDroppedRealtimeEvent(String source) {
    if (!_isInitialized || !_hasAuthenticatedUserId || isPbRealtimeUnavailable) {
      return;
    }
    _realtimeTransportGapDetected = true;
    planStreamLifecycleLog(
      'realtime event not applied source=$source; authoritative catch-up armed',
    );
    _scheduleRealtimeGapCatchUp(delay: Duration.zero);
  }

  void _onPbRecordsSubscriptionEvent(RecordSubscriptionEvent e) {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    final action = e.action.toLowerCase().trim();
    if (action == 'delete') {
      final id = e.record?.id.trim() ?? '';
      if (id.isEmpty) {
        _recoverDroppedRealtimeEvent('records_delete_missing_id');
        return;
      }
      final owner = DatabaseService._pbRecordRowUserIdString(e.record!);
      if (owner.isNotEmpty && !_isCurrentRecordCreateOwner(owner)) return;
      _rememberConfirmedRecordChange(id, null);
      if (kIsWeb && WebRecordJournal.recordStartupRecoveryPending &&
          _cachedFlatRecords.any((row) =>
            CategoryServiceExtension.recordsTablePk(row) == id &&
            (row['_highlanderPendingPost'] == true || row['_localHandoffSuccessor'] != null))) {
        return;
      }
      _removeCachedFlatRecordByPk(id);
      return;
    }
    if (action != 'create' && action != 'update') {
      _recoverDroppedRealtimeEvent('records_unexpected_action');
      return;
    }
    final rec = e.record;
    if (rec == null) {
      _recoverDroppedRealtimeEvent('records_missing_payload');
      return;
    }
    try {
      final recovering = kIsWeb && WebRecordJournal.recordStartupRecoveryPending;
      final owner = DatabaseService._pbRecordRowUserIdString(rec);
      if (recovering && (owner.isEmpty || !_isCurrentRecordCreateOwner(owner))) return;
      if (recovering) {
        final biz = (rec.data['record_id'] ?? '').toString().trim();
        if (biz.isNotEmpty && _cachedFlatRecords.any((row) =>
            row['record_id'] == biz && row['_highlanderPendingPost'] == true)) {
          _rememberConfirmedRecordChange(rec.id, rec);
          return;
        }
      }
      final applied = _upsertFlatRecordFromPbModel(
        rec,
        preserveExpand: true,
        suppressTimelineNotify: recovering,
        logSuccessLine: false,
      );
      if (!applied) {
        _recoverDroppedRealtimeEvent('records_invalid_payload');
      } else if (recovering) {
        _projectRecoveredDisplayHandoffs();
        _markTimelineDayIndexDirty();
        _notifyTimelineAfterRecordCacheMutation();
      }
    } catch (_) {
      _recoverDroppedRealtimeEvent('records_apply_failed');
    }
  }

  @visibleForTesting
  void debugApplyRecordRealtimeEventForJournalTest(RecordSubscriptionEvent event) =>
      _onPbRecordsSubscriptionEvent(event);

  // Only versions confirmed after this particular GET began may overlay it.
  // Never replay across accounts; never overwrite a newer server revision.
  void _rememberConfirmedRecordChange(String id, RecordModel? row) {
    final owner = _pb.authStore.record?.id ?? '';
    if (!_isCurrentRecordCreateOwner(owner)) return;
    final sequence = ++_recordsChangeSequence;
    if (_recordsFullFetchesInFlight == 0) return;
    _recordsRealtimeDuringFullFetch[id] = (
      sequence: sequence, owner: owner, row: row,
    );
  }

  bool _recordModelIsOlderThanRow(RecordModel model, Map<String, dynamic> row) {
    final incoming = CategoryServiceExtension._parseDateTimeUtc(model.data['updated']);
    final current = CategoryServiceExtension._parseDateTimeUtc(row['updated']);
    return incoming != null && current != null && incoming.isBefore(current);
  }

  void _replayRecordRealtimeOverFetchedSnapshot(int afterSequence, String owner) {
    for (final change in _recordsRealtimeDuringFullFetch.entries) {
      final value = change.value;
      if (value.sequence <= afterSequence || value.owner != owner) continue;
      if (value.row == null) {
        _cachedFlatRecords = [
          for (final row in _cachedFlatRecords)
            if (CategoryServiceExtension.recordsTablePk(row) != change.key) row,
        ];
      } else {
        _upsertFlatRecordFromPbModel(value.row!,
            preserveExpand: true, suppressTimelineNotify: true,
            logSuccessLine: false, rememberDuringFetch: false);
      }
    }
  }

  /// PocketBase automatically restores SSE subscriptions after a transport
  /// reconnect, but events that happened while the transport was down are not
  /// replayed. Mark the gap and reconcile authoritative state on PB_CONNECT.
  void _installRealtimeGapGuard() {
    _pb.realtime.onDisconnect = (subscriptions) {
      if (isPbRealtimeUnavailable) return;
      final hasLiveDataTopic = subscriptions.entries.any(
        (entry) => entry.key != 'PB_CONNECT' && entry.value.isNotEmpty,
      );
      if (!hasLiveDataTopic) return;
      _realtimeTransportGapDetected = true;
      planStreamLifecycleLog(
        'realtime transport disconnected; sdk autoreconnect active; '
        'authoritative catch-up armed subscriptions=${subscriptions.length}',
      );
    };
  }

  void _onPocketBaseRealtimeConnect(dynamic _) {
    if (!_realtimeTransportGapDetected ||
        isPbRealtimeUnavailable ||
        !_isInitialized ||
        !_hasAuthenticatedUserId) {
      return;
    }

    // A successful PB_CONNECT proves the PocketBase endpoint is reachable
    // again. Do not let an older HTTP circuit cooldown suppress the immediate
    // authoritative pull that closes the missed-event gap.
    _clearPocketBaseConnectivityBackoff();
    _scheduleRealtimeGapCatchUp();
  }

  Future<void> _reconcileRealtimeGapAuthoritativeState() async {
    // Full clients register plans and/or catalog bridges. Reuse their canonical
    // foreground recovery, then explicitly rehydrate profile + tags because
    // those catalog subscriptions can also miss events during the same gap.
    // Wear-lite intentionally registers records only; keep its recovery cheap
    // and do not pull Plans/catalog domains that the watch does not display.
    final hasFullAppRealtimeBridge =
        _plansRealtimeUnsubscribe != null ||
        _categoriesRealtimeUnsubscribe != null ||
        _tagsRealtimeUnsubscribe != null ||
        _profileRealtimeUnsubscribe != null;

    if (!hasFullAppRealtimeBridge) {
      _lastSuccessfulRecordsNetworkFetchAt = null;
      await _fetchRecordsIntoCache(forceNetwork: true);
      if (!kIsWeb || !WebRecordJournal.recordStartupRecoveryPending) {
        await _reconcileDuplicatePrimaryRunningRecords();
      }
      return;
    }

    // If a foreground refresh started BEFORE the reconnect, awaiting its
    // future alone is not a catch-up: its REST snapshot may predate the
    // missed events. Always issue another authoritative pull afterward.
    final earlierRefresh = _foregroundDataRefreshFuture;
    if (earlierRefresh != null) {
      try {
        await earlierRefresh;
      } catch (_) {}
    }
    await refreshForegroundData();
    if (_pbHttpBackoffActive) {
      throw StateError('realtime_gap_catchup_offline');
    }
    try {
      await _loadSettingsFromNoco();
    } catch (_) {}
    try {
      await fetchTagsForCurrentUser(scope: TagCatalogScope.plan);
      notifyTagsCatalogChanged();
    } catch (_) {}
    try {
      await _loadRulesFromNoco();
    } catch (_) {}
  }

  void _scheduleRealtimeGapCatchUp({
    Duration delay = const Duration(milliseconds: 200),
  }) {
    // Do not join an older foreground refresh (or another gap recovery).
    // A disconnect during an active recovery must run another catch-up
    // after the earlier one finishes, not be silently marked handled.
    if (_realtimeGapCatchUpInFlight != null) return;
    _realtimeGapCatchUpTimer?.cancel();
    _realtimeGapCatchUpTimer = Timer(delay, () {
      _realtimeGapCatchUpTimer = null;
      if (!_realtimeTransportGapDetected ||
          !_isInitialized ||
          !_hasAuthenticatedUserId ||
          isPbRealtimeUnavailable) {
        return;
      }

      _realtimeTransportGapDetected = false;
      planStreamLifecycleLog(
        'realtime transport reconnected; authoritative catch-up starting',
      );
      final recovery = _reconcileRealtimeGapAuthoritativeState();
      _realtimeGapCatchUpInFlight = recovery;
      unawaited(recovery.then((_) {
        planStreamLifecycleLog(
          'realtime reconnect authoritative catch-up complete',
        );
      }).catchError((Object error, StackTrace _) {
        _realtimeTransportGapDetected = true;
        planStreamLifecycleLog('realtime catch-up retry after failure: $error');
      }).whenComplete(() {
        if (identical(_realtimeGapCatchUpInFlight, recovery)) {
          _realtimeGapCatchUpInFlight = null;
        }
        if (_realtimeTransportGapDetected && _isInitialized &&
            _hasAuthenticatedUserId && !isPbRealtimeUnavailable) {
          // Avoid a tight network retry loop on a temporarily broken server.
          _scheduleRealtimeGapCatchUp(
            delay: const Duration(seconds: 5),
          );
        }
      }));
    });
  }

  Future<void> _ensureRealtimeRecoverySubscription() async {
    _installRealtimeGapGuard();
    if (_realtimeRecoveryConnectUnsubscribe != null) {
      if (_realtimeTransportGapDetected) {
        _scheduleRealtimeGapCatchUp();
      }
      return;
    }

    final existing = _realtimeRecoveryConnectSubscribeFuture;
    if (existing != null) return existing;

    late final Future<void> run;
    run = () async {
      try {
        final unsubscribe = await _pb.realtime.subscribe(
          'PB_CONNECT',
          _onPocketBaseRealtimeConnect,
        );
        _realtimeRecoveryConnectUnsubscribe = unsubscribe;
        if (_realtimeTransportGapDetected) {
          _scheduleRealtimeGapCatchUp();
        }
      } catch (error) {
        _realtimeTransportGapDetected = true;
        _logRecordsRealtimeSubscribeQuiet(error);
      }
    }();
    _realtimeRecoveryConnectSubscribeFuture = run;
    try {
      await run;
    } finally {
      if (identical(_realtimeRecoveryConnectSubscribeFuture, run)) {
        _realtimeRecoveryConnectSubscribeFuture = null;
      }
    }
  }

  Future<void> _cancelRealtimeRecoverySubscription() async {
    _realtimeGapCatchUpTimer?.cancel();
    _realtimeGapCatchUpTimer = null;
    _realtimeTransportGapDetected = false;
    final unsubscribe = _realtimeRecoveryConnectUnsubscribe;
    _realtimeRecoveryConnectUnsubscribe = null;
    if (unsubscribe != null) {
      try {
        await unsubscribe();
      } catch (_) {}
    }
  }

  Future<void> _cancelRecordsRealtimeSubscription() async {
    final unsub = _recordsRealtimeUnsubscribe;
    _recordsRealtimeUnsubscribe = null;
    if (unsub != null) {
      try {
        await unsub();
      } catch (_) {}
    }
    try {
      await _pb.collection(PbCollections.records).unsubscribe();
    } catch (_) {}

    // During normal bridge re-arm the authenticated session is still present,
    // so keep PB_CONNECT alive. On sign-out/session teardown or when the
    // realtime endpoint is known unavailable, remove the recovery listener too
    // so the SSE transport can close cleanly instead of reconnecting forever.
    if (!_hasAuthenticatedUserId || isPbRealtimeUnavailable) {
      await _cancelRealtimeRecoverySubscription();
    }
  }

  Future<void> _startRecordsRealtimeSubscription() async {
    final existing = _recordsRealtimeSubscribeFuture;
    if (existing != null) {
      return existing;
    }
    final f = _startRecordsRealtimeSubscriptionBody();
    _recordsRealtimeSubscribeFuture = f;
    try {
      await f;
    } finally {
      _recordsRealtimeSubscribeFuture = null;
    }
  }

  Future<void> _startRecordsRealtimeSubscriptionBody() async {
    await _cancelRecordsRealtimeSubscription();
    if (!_hasAuthenticatedUserId) return;
    if (isPbRealtimeUnavailable) {
      _realtimeTransportGapDetected = true;
      _logRecordsRealtimeSubscribeQuiet('realtime_endpoint_unavailable');
      return;
    }
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) {
        _realtimeTransportGapDetected = true;
        _logRecordsRealtimeSubscribeQuiet('pb_http_backoff_active');
        _scheduleRecordsRealtimeReconnectAfterFailure();
        return;
      }
      final filter = _pocketBaseOwnerFilterClauseForRecords();
      if (filter == null || filter.isEmpty) return;
      Future<void> Function()? unsub;
      try {
        unsub = await _pb
            .collection(PbCollections.records)
            .subscribe(
              '*',
              _onPbRecordsSubscriptionEvent,
              filter: filter,
              expand: '$kPbRecordCategoryExpand,$kPbRecordTagsExpand',
            );
      } on ClientException catch (_) {
        unsub = await _pb
            .collection(PbCollections.records)
            .subscribe(
              '*',
              _onPbRecordsSubscriptionEvent,
              filter: filter,
              expand: kPbRecordCategoryExpand,
            );
      } catch (_) {
        unsub = await _pb
            .collection(PbCollections.records)
            .subscribe('*', _onPbRecordsSubscriptionEvent, filter: filter);
      }
      _recordsRealtimeUnsubscribe = unsub;
      await _ensureRealtimeRecoverySubscription();
      _recordsRealtimeFailureStreak = 0;
      _recordsRealtimeReconnectTimer?.cancel();
      _recordsRealtimeReconnectTimer = null;
    } catch (e) {
      _realtimeTransportGapDetected = true;
      _logRecordsRealtimeSubscribeQuiet(e);
      _handleRealtimeSubscribeFailure(e, source: 'records');
      _scheduleRecordsRealtimeReconnectAfterFailure();
    }
  }
}
