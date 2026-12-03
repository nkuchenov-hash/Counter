part of '../database_service.dart';

/// Shared Planning day-stream hubs, refresh-event publication, and network-pump debounce.

/// Planning UI: manual refresh in addition to the 2s poll (after PATCH/cross-day optimistic).
final StreamController<void> _planningRefreshController =
    StreamController<void>.broadcast();

Timer? _planningLocalRefreshDebounceTimer;
Timer? _planningHeavySideEffectsDebounceTimer;
Timer? _planningNotifyNetworkDebounceTimer;

bool _planningRefreshWantsNetworkPump = false;

/// Notes owns its editor state while a note is open. Global Lists subscribers
/// must not turn every autosave/realtime echo into a full backlog network reload.
int _activeNotesEditorSessions = 0;
bool _planningHeavySideEffectsDeferredForNotes = false;

int _planningStreamIdSeq = 0;

final Map<String, _PlanningDayStreamHub> _planningStreamHubs = {};

/// Shared planning day stream — one hub per (day, global-listen) key; ref-counted listeners.
final class _PlanningDayStreamHub {
  _PlanningDayStreamHub({
    required this.streamId,
    required this.dayKey,
    required this.wallDay,
    required this.listenGlobal,
  });

  final String streamId;
  final String dayKey;
  final DateTime wallDay;
  final bool listenGlobal;
  int refCount = 0;
  final StreamController<List<PlanningTask>> controller =
      StreamController<List<PlanningTask>>.broadcast();
  StreamSubscription<void>? _pokeSub;
  bool _pumpBusy = false;
  bool _disposed = false;

  void acquire(DatabaseService db) {
    refCount++;
    planStreamLifecycleLog(
      'create streamId=$streamId user=${db.currentProfileId ?? '-'} '
      'date=$dayKey mode=listenGlobal=$listenGlobal '
      'activeForDay=${_planningStreamHubs.length}',
    );
    if (refCount == 1) {
      _bind(db);
    }
  }

  void release() {
    refCount--;
    if (refCount <= 0) {
      planStreamLifecycleLog('dispose streamId=$streamId');
      _disposeHub();
    }
  }

  void _bind(DatabaseService db) {
    // A day change reads the shared authoritative cache; it must not
    // unconditionally start another fetch and emit the same day twice.
    // Stale/missing cache still triggers the network pump as before.
    final cacheFresh = hasFreshCompletePlanningCatalog(
      currentUser: db.currentProfileId,
      fetchedOwner: _plansLastCompleteCatalogOwnerId,
      completedAt: _plansLastCompleteCatalogFetchAt,
      now: DateTime.now(),
      ttl: _allPlansUserCacheFreshTtl,
    );
    // A verified native snapshot + journal owns freshness. Do not turn
    // opening a day into a broad network fetch just because it is old.
    unawaited(_pump(db, network: !cacheFresh && !_syncJournalSupported));
    if (!listenGlobal) return;
    _pokeSub = _planningRefreshController.stream.listen((_) {
      final wantsNetwork = _planningRefreshWantsNetworkPump;
      if (wantsNetwork) {
        _planningRefreshWantsNetworkPump = false;
      }
      // A server event or optimistic update is a local cache notification,
      // not a request for another broad GET. Startup, explicit invalidation
      // and the journal recovery path own network reads.
      unawaited(_pump(db, network: wantsNetwork));
    });
  }

  void _emitFromCache(DatabaseService db) {
    if (_disposed || controller.isClosed) return;
    List<PlanningTask> base = [];
    if (_allPlansUserCache.isNotEmpty) {
      base = db._filterPlansForWallDay(_allPlansUserCache, wallDay);
    }
    // Restored day bodies must not disappear while the complete catalog is
    // still loading / offline. They belong to the currently scoped user.
    if (base.isEmpty && !db.planningCatalogHasSnapshot) {
      final restored = db.plansDayBodyCache.peek(dayKey);
      if (restored?.bodyReady == true && restored!.tasks.isNotEmpty) {
        base = restored.tasks;
      }
    }
    final merged = db._mergePlanningOptimistic(dayKey, base);
    db._logPlanDupTraceLayer(source: 'stream', tasks: merged, dayKey: dayKey);
    _logPlanningStreamEmit(merged);
    controller.add(merged);
  }

  Future<void> _pump(DatabaseService db, {required bool network}) async {
    _emitFromCache(db);
    if (!network || _pumpBusy || _disposed || controller.isClosed) return;
    _pumpBusy = true;
    try {
      List<PlanningTask> tasks;
      try {
        // A day swipe uses the complete cached catalog; do not issue an
        // extra per-empty-day fallback GET. Explicit reads keep that fallback.
        tasks = await db._fetchPlanningTasksForDate(
          wallDay, allowDayScopedFallback: false);
      } catch (_) {
        tasks = <PlanningTask>[];
      }
      if (!_disposed && !controller.isClosed) {
        // An unsuccessful refresh can return an empty list without proving
        // the owner has zero plans. Do not overwrite a populated cached day
        // with that synthetic empty response. A *successful* complete fetch,
        // including a legitimately empty day, remains authoritative.
        final verified = db.planningCatalogHasSnapshot;
        if (tasks.isEmpty && !verified) {
          final cacheDay = db.planningDayTasksSnapshot(wallDay);
          if (cacheDay.isNotEmpty) {
            tasks = cacheDay;
          } else {
            final restored = db.plansDayBodyCache.peek(dayKey);
            if (restored?.bodyReady == true &&
                restored!.tasks.isNotEmpty) {
              tasks = restored.tasks;
            }
          }
        }
        final merged = db._mergePlanningOptimistic(dayKey, tasks);
        db._logPlanDupTraceLayer(
          source: 'stream',
          tasks: merged,
          dayKey: dayKey,
        );
        _logPlanningStreamEmit(merged);
        controller.add(merged);
      }
    } finally {
      _pumpBusy = false;
    }
  }

  void _logPlanningStreamEmit(List<PlanningTask> merged) {
    // Duplicate tracing is diagnostic only; avoid an O(n) scan and allocation
    // on every incoming realtime event in production builds.
    if (kReleaseMode) return;
    final ids = merged.map((t) => t.planRowIdForBackend).toList();
    final unique = ids.toSet().length;
    planStreamLifecycleLog(
      'emit streamId=$streamId total=${merged.length} uniqueIds=$unique '
      'duplicateIds=${merged.length - unique}',
    );
  }

  void _disposeHub() {
    if (_disposed) return;
    _disposed = true;
    _pokeSub?.cancel();
    _pokeSub = null;
    _planningStreamHubs.remove('$dayKey|$listenGlobal');
    if (!controller.isClosed) {
      unawaited(controller.close());
    }
  }

  void emitCachedPlans(DatabaseService db) => _emitFromCache(db);
}

extension PlanStreamRefreshExtension on DatabaseService {
  // Apply remote PocketBase plans directly to local UI; no REST on success.
  void _onPbPlansSubscriptionEvent(RecordSubscriptionEvent e) {
    try {
      if (!_isInitialized || !_hasAuthenticatedUserId) return;
      final action = e.action.toLowerCase().trim();
      if (action == 'delete') {
        final id = e.record?.id.trim() ?? '';
        if (id.isEmpty) {
          _recoverDroppedRealtimeEvent('plans_delete_missing_id');
          return;
        }
        if (_plansFullFetchesInFlight > 0) {
          _plansRealtimeDuringFullFetch[id] = null;
        }
        _removePlanFromUserCache(id);
        clearOptimisticPlanningForPlanRow(id);
        _rememberSyncReceipt(PbCollections.plans, e.record!, deleted: true);
        notifyPlanningRefresh(
          scheduleNetworkRefresh: false,
          immediateLocal: true,
        );
        return;
      }
      if (action != 'create' && action != 'update') {
        _recoverDroppedRealtimeEvent('plans_unexpected_action');
        return;
      }
      final rec = e.record;
      if (rec == null) {
        _recoverDroppedRealtimeEvent('plans_missing_payload');
        return;
      }
      // Realtime delivery must never wait for another HTTP request. The event
      // is merged immediately using the current tag catalog/expand payload.
      try {
        final task = _planningTaskFromPocketRecord(
          rec,
          pocketTagCatalog: _userTagsCatalogCache,
        );
        if (_plansFullFetchesInFlight > 0) {
          _plansRealtimeDuringFullFetch[task.planRowIdForBackend] = task;
        }
        _upsertPlanInUserCache(task);
        _allPlansUserCacheFetchedAt = DateTime.now();
        final biz = _planBusinessUuidFromTask(task);
        if (!_hasPendingPlanMutationForBusinessId(biz)) {
          if (biz != null && biz.isNotEmpty) {
            clearOptimisticPlanningForPlanRow('optimistic-$biz');
          }
          clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
        }
        _rememberSyncReceipt(PbCollections.plans, rec);
        notifyPlanningRefresh(
          scheduleNetworkRefresh: false,
          immediateLocal: true,
        );
      } catch (error, stackTrace) {
        _recoverDroppedRealtimeEvent('plans_apply_failed');
        if (kDebugMode) {
          debugPrint('plans realtime merge failed: $error\n$stackTrace');
        }
      }
    } catch (_) {
      _recoverDroppedRealtimeEvent('plans_handler_failed');
    }
  }


  /// Marks a live Notes editing session. Lists uses [planningRefreshNotifications]
  /// and is intentionally isolated from autosave/realtime refresh fan-out until
  /// the last editor closes. Raw Planning streams continue to receive cache pokes.
  void beginNotesEditorSession() {
    _activeNotesEditorSessions++;
  }

  /// Ends a Notes editing session and publishes one consolidated refresh so the
  /// library can reconcile its cards once typing has stopped.
  void endNotesEditorSession() {
    if (_activeNotesEditorSessions > 0) {
      _activeNotesEditorSessions--;
    }
    if (_activeNotesEditorSessions != 0) return;

    if (_planningHeavySideEffectsDeferredForNotes) {
      _planningHeavySideEffectsDeferredForNotes = false;
      _planningHeavySideEffectsDebounceTimer?.cancel();
      _planningHeavySideEffectsDebounceTimer = Timer(
        const Duration(milliseconds: 50),
        () {
          _requestPlanAlarmReschedule();
          _refreshPlansWarmSnapshotsAfterCacheMutation();
          persistPlansWarmSnapshotsToDisk();
          persistCompletePlansCatalogToDisk();
        },
      );
    }

    if (!_planningRefreshController.isClosed) {
      _planningRefreshController.add(null);
    }
  }

  /// Ping planning/list subscribers. UI streams emit cache+overlay first; network refresh is debounced.
  void notifyPlanningRefresh({
    bool scheduleNetworkRefresh = true,
    bool pumpNetworkNow = false,
    bool immediateLocal = false,
  }) {
    if (pumpNetworkNow) {
      _planningRefreshWantsNetworkPump = true;
    }

    // A rich-text/title edit can call this once per key. Coalesce the visible
    // stream poke within the 100 ms interaction budget instead of rebuilding
    // the whole Planning surface for every keyboard event.
    _planningLocalRefreshDebounceTimer?.cancel();
    if (immediateLocal) {
      // Create/start/stop must never wait for a trailing debounce. Broadcast
      // the optimistic cache change immediately; network remains deferred.
      if (!_planningRefreshController.isClosed) {
        _planningRefreshController.add(null);
      }
    } else {
      _planningLocalRefreshDebounceTimer = Timer(
        const Duration(milliseconds: 50),
        () {
          if (!_planningRefreshController.isClosed) {
            _planningRefreshController.add(null);
          }
        },
      );
    }

    // Alarm rescheduling, warm-snapshot projection and disk persistence are
    // expensive on web. While Notes owns an active editor they are deferred;
    // the editor's text/controller state is the source of truth and one pass on
    // close is enough for an undated note edit.
    if (_activeNotesEditorSessions > 0) {
      _planningHeavySideEffectsDebounceTimer?.cancel();
      _planningHeavySideEffectsDeferredForNotes = true;
    } else {
      _planningHeavySideEffectsDebounceTimer?.cancel();
      _planningHeavySideEffectsDebounceTimer = Timer(
        const Duration(milliseconds: 450),
        () {
          _requestPlanAlarmReschedule();
          _refreshPlansWarmSnapshotsAfterCacheMutation();
          persistPlansWarmSnapshotsToDisk();
          persistCompletePlansCatalogToDisk();
        },
      );
    }

    if (scheduleNetworkRefresh) {
      _planningNotifyNetworkDebounceTimer?.cancel();
      _planningNotifyNetworkDebounceTimer = Timer(
        const Duration(milliseconds: 400),
        () {
          unawaited(() async {
            await _ensureAllPlansUserCacheFresh(force: true);
            _planningRefreshWantsNetworkPump = true;
            if (!_planningRefreshController.isClosed) {
              _planningRefreshController.add(null);
            }
          }());
        },
      );
    }
  }

  void _pokeAllPlanningStreamHubsFromCache() {
    for (final hub in _planningStreamHubs.values) {
      hub.emitCachedPlans(this);
    }
  }

  /// Legacy Lists/backlog subscriber. While a note editor is active it must not
  /// react to every autosave/realtime echo by starting another full backlog GET.
  /// A consolidated event is emitted from [endNotesEditorSession].
  Stream<void> get planningRefreshNotifications =>
      _planningRefreshController.stream.where(
        (_) => _activeNotesEditorSessions == 0,
      );

  /// Broadcast when planning cache should be re-read by UI (optimistic PATCH, realtime, etc.).
  Stream<void> get planningRefreshEvents => _planningRefreshController.stream;

  /// Planning list stream. **No periodic polling** (PageView keeps many days alive).
  /// [listenToGlobalPlanningRefresh]: only the **visible** planning day should be `true` so [notifyPlanningRefresh]
  /// does not fan out identical GETs to every off-screen [PlanningPage].
  ///
  /// One shared hub per (wall-day, global-listen) — ref-counted; replaces snapshot on emit (never append).
  Stream<List<PlanningTask>> planningStream(
    DateTime selectedDate, {
    bool listenToGlobalPlanningRefresh = true,
  }) {
    final targetDayStr =
        '${selectedDate.year}-${_two(selectedDate.month)}-${_two(selectedDate.day)}';
    final hubKey = '$targetDayStr|$listenToGlobalPlanningRefresh';
    final hub = _planningStreamHubs.putIfAbsent(
      hubKey,
      () => _PlanningDayStreamHub(
        streamId: 'ps-${++_planningStreamIdSeq}',
        dayKey: targetDayStr,
        wallDay: selectedDate,
        listenGlobal: listenToGlobalPlanningRefresh,
      ),
    );
    return Stream.multi((controller) {
      // Attach BEFORE acquire; acquire emits the initial cache synchronously.
      // Previous order dropped that event on broadcast streams, making a new
      // subscriber wait for the later server fetch before displaying plans.
      final sub = hub.controller.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      hub.acquire(this);
      if (hub.refCount > 1) {
        // Replay to this subscriber only, without rebuilding existing listeners.
        controller.add(planningDayTasksSnapshot(selectedDate));
      }
      if (!planningCatalogHasSnapshot) {
        final owner = currentProfileId;
        unawaited(() async {
          final offline = await _loadPlanningTasksDayCache(targetDayStr);
          if (owner == currentProfileId && !planningCatalogHasSnapshot &&
              !hub.controller.isClosed && offline.isNotEmpty) {
            final merged = _mergePlanningOptimistic(targetDayStr, offline);
            hub.controller.add(merged);
          }
        }());
      }
      controller.onCancel = () {
        sub.cancel();
        hub.release();
      };
    });
  }
}
