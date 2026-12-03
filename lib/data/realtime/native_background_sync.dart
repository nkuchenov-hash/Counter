part of '../database_service.dart';

/// Native Android transport inbox. A snapshot and its cursor are one
/// indivisible file; this model does not expose a parallel UI data source.
class NativeSyncSnapshot {
  NativeSyncSnapshot._(this.owner, this.base, this.epoch, this.head,
      this.capturedAt, this.rows);
  final String owner;
  final String base;
  final String epoch;
  final int head;
  final int capturedAt;
  final Map<String, List<Map<String, dynamic>>> rows;

  static const domains = ['categories', 'tags', 'plans', 'records', 'profiles'];
  static final _idPattern = RegExp(r'^[a-z0-9]{15}$');

  static NativeSyncSnapshot decode(String raw) {
    final body = jsonDecode(raw);
    if (body is! Map || body['version'] != 1) {
      throw const FormatException('Unknown snapshot version');
    }
    final owner = body['owner'];
    final base = body['base'];
    final epoch = body['epoch'];
    final head = body['head'];
    final capturedAt = body['capturedAt'];
    final rawDomains = body['domains'];
    if (owner is! String || !_idPattern.hasMatch(owner) ||
        base is! String || !base.startsWith('https://') ||
        epoch is! String || epoch.isEmpty || head is! int || head < 0 ||
        capturedAt is! int || capturedAt <= 0 ||
        body['generation'] is! String || rawDomains is! Map) {
      throw const FormatException('Incomplete snapshot envelope');
    }
    final rows = <String, List<Map<String, dynamic>>>{};
    for (final domain in domains) {
      final entries = rawDomains[domain];
      if (entries is! Map) throw const FormatException('Missing snapshot domain');
      final list = <Map<String, dynamic>>[];
      for (final entry in entries.entries) {
        final id = entry.key;
        final row = entry.value;
        if (id is! String || !_idPattern.hasMatch(id) || row is! Map ||
            row['id'] != id ||
            (domain == 'profiles' ? id != owner : row['user_id'] != owner)) {
          throw const FormatException('Snapshot row owner or identity mismatch');
        }
        list.add(Map<String, dynamic>.from(row));
      }
      if (domain == 'profiles' && list.length != 1) {
        throw const FormatException('Missing authenticated profile');
      }
      rows[domain] = list;
    }
    return NativeSyncSnapshot._(owner, base, epoch, head, capturedAt, rows);
  }

  bool covers({required String expectedOwner, required String expectedBase,
      String? epochFloor, int? revisionFloor, int? captureFloor}) =>
      owner == expectedOwner && base == expectedBase &&
      (epochFloor == null || epochFloor == epoch) &&
      (revisionFloor == null || head >= revisionFloor) &&
      (captureFloor == null || capturedAt >= captureFloor);
}

NativeSyncSnapshot _decodeNativeSyncSnapshot(String raw) =>
    NativeSyncSnapshot.decode(raw);

const _nativeSyncChannel = MethodChannel('counter/background_sync');
bool _nativeBackgroundSyncEnabled = false;
Future<bool>? _nativeSnapshotImportFlight;
int _nativeSnapshotChangeSerial = 0;
int _nativeSyncPauseMs = 0;
String? _nativeFloorOwner;
String? _nativeFloorEpoch;
int? _nativeFloorHead;

extension NativeBackgroundSyncExtension on DatabaseService {
  bool get _nativeSyncPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _startNativeBackgroundSync() {
    if (!_nativeSyncPlatform || !_hasAuthenticatedUserId) return;
    final owner = _userIdForWhere!;
    _nativeBackgroundSyncEnabled = true;
    _nativeSyncChannel.setMethodCallHandler((call) async {
      if (call.method == 'snapshotReady' && !_syncJournalForeground &&
          _nativeBackgroundSyncEnabled && _isInitialized) {
        await _restoreNativeBackgroundSnapshot(cold: false);
      }
    });
    unawaited(_nativeSyncChannel.invokeMethod<void>('start', {
      'owner': owner, 'base': kPocketBaseUrl,
    }).catchError((Object _, StackTrace __) {}));
  }

  void _stopNativeBackgroundSync() {
    if (!_nativeSyncPlatform) return;
    final owner = _userIdForWhere;
    _nativeBackgroundSyncEnabled = false;
    _nativeSnapshotImportFlight = null;
    _nativeSnapshotChangeSerial++;
    _nativeSyncPauseMs = 0;
    _nativeFloorOwner = null;
    _nativeFloorEpoch = null;
    _nativeFloorHead = null;
    _nativeSyncChannel.setMethodCallHandler(null);
    unawaited(_nativeSyncChannel.invokeMethod<void>('stop', {
      'owner': owner ?? '',
    }).catchError((Object _, StackTrace __) {}));
  }

  void _recordNativeSyncPause() {
    final owner = _userIdForWhere;
    if (!_nativeBackgroundSyncEnabled || owner == null) return;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    _nativeSyncPauseMs = stamp;
    unawaited(() async {
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        if (owner == _userIdForWhere) {
          await prefs.setInt('native_sync_pause_v1_' + owner, stamp);
        }
      } catch (_) {}
    }());
  }

  // This floor is NOT a persistent replay cursor. It is only a stale-file
  // rejection barrier; a cursor is restored exclusively with full data.
  void _persistNativeSnapshotFloor(String owner, String epoch, int head) {
    if (!_nativeSyncPlatform || owner != _userIdForWhere) return;
    if (_nativeFloorOwner == owner && _nativeFloorEpoch == epoch &&
        _nativeFloorHead == head) return;
    _nativeFloorOwner = owner;
    _nativeFloorEpoch = epoch;
    _nativeFloorHead = head;
    unawaited(() async {
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        if (owner == _userIdForWhere && _nativeFloorOwner == owner &&
            _nativeFloorEpoch == epoch && _nativeFloorHead == head) {
          await prefs.setString('native_sync_floor_v1_' + owner,
              jsonEncode({'epoch': epoch, 'head': head}));
        }
      } catch (_) {}
    }());
  }

  Future<bool> _restoreNativeBackgroundSnapshot({required bool cold}) {
    if (!_nativeSyncPlatform || !_hasAuthenticatedUserId ||
        !_pb.authStore.isValid ||
        (!cold && !_nativeBackgroundSyncEnabled)) return Future.value(false);
    final existing = _nativeSnapshotImportFlight;
    if (existing != null) return existing;
    late final Future<bool> run;
    run = _readAndAdoptNativeSnapshot(cold: cold).whenComplete(() {
      if (identical(_nativeSnapshotImportFlight, run)) {
        _nativeSnapshotImportFlight = null;
      }
    });
    _nativeSnapshotImportFlight = run;
    return run;
  }

  bool _nativeImportBusy() =>
      _syncJournalFlight != null || _recordsFullFetchesInFlight > 0 ||
      _plansFullFetchesInFlight > 0 || _tagCatalogFlight != null ||
      _activeNotesEditorSessions > 0 || isSyncFlushInFlight ||
      _writeRecordMutationInFlight || _directPlanCreatesInFlight.isNotEmpty ||
      offlineSync.pendingCount > 0;

  Future<bool> _readAndAdoptNativeSnapshot({required bool cold}) async {
    final owner = _userIdForWhere;
    final profile = currentProfileId;
    if (owner == null || profile == null || profile.isEmpty ||
        _nativeImportBusy()) return false;
    final generation = _syncJournalGeneration;
    final receiptSerial = _syncJournalReceiptSerial;
    final catalogSerial = _nativeSnapshotChangeSerial;
    final recordSequence = _recordsNetworkFetchSequence;
    final planSequence = _plansNetworkFetchSequence;
    final tagRevision = _tagCatalogRevision;
    final cursor = _syncJournalCursor;
    bool stillCurrent() => _pb.authStore.isValid &&
        owner == _userIdForWhere && profile == currentProfileId &&
        generation == _syncJournalGeneration && receiptSerial == _syncJournalReceiptSerial &&
        catalogSerial == _nativeSnapshotChangeSerial &&
        recordSequence == _recordsNetworkFetchSequence &&
        planSequence == _plansNetworkFetchSequence && tagRevision == _tagCatalogRevision &&
        cursor == _syncJournalCursor && !_nativeImportBusy();

    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      // Never replace an accepted local intent with a server-only snapshot.
      // The usual durable outbox and journal reconciliation handles this case.
      final pending = await Future.wait([
        RecordMutationOutbox.load(prefs),
        PlanMutationOutbox.load(prefs),
        CategoryMutationOutbox.load(prefs, profile),
        if (profile != owner) CategoryMutationOutbox.load(prefs, owner),
      ]);
      if (pending.any((items) => items.isNotEmpty) || !stillCurrent()) return false;
      if (!cold && (_planningOptimisticByDateKey.isNotEmpty ||
          _plansVerifiedAwaitingList.isNotEmpty ||
          receiptSerial != _syncJournalVerifiedReceiptSerial)) return false;

      final raw = await _nativeSyncChannel.invokeMethod<String>('read', {'owner': owner});
      if (raw == null || raw.isEmpty || !stillCurrent()) return false;
      final snapshot = await compute(_decodeNativeSyncSnapshot, raw);
      if (!stillCurrent()) return false;

      String? epochFloor = _syncJournalEpoch;
      int? revisionFloor = _syncJournalCursor;
      final saved = prefs.getString('native_sync_floor_v1_' + owner);
      if (saved != null) {
        final decoded = jsonDecode(saved);
        if (decoded is Map && decoded['epoch'] is String && decoded['head'] is int) {
          if (epochFloor != null && epochFloor != decoded['epoch']) return false;
          epochFloor ??= decoded['epoch'] as String;
          final diskHead = decoded['head'] as int;
          if (revisionFloor == null || diskHead > revisionFloor) revisionFloor = diskHead;
        }
      }
      final paused = prefs.getInt('native_sync_pause_v1_' + owner) ?? 0;
      final captureFloor = max(paused, _nativeSyncPauseMs);
      if (!snapshot.covers(expectedOwner: owner, expectedBase: kPocketBaseUrl,
          epochFloor: epochFloor, revisionFloor: revisionFloor,
          captureFloor: captureFloor) ||
          (!cold && cursor != null && snapshot.head <= cursor)) return false;

      // Parse the complete envelope before exposing it. Reuse existing
      // canonical PocketBase mappers; no new model or rendering pipeline.
      final categoryRows = [
        for (final row in snapshot.rows['categories']!)
          <String, dynamic>{...row, '_pb_record_id': row['id']},
      ];
      final flat = categoryRows.map((row) =>
        CategoryServiceExtension._flattenNocoRecord(row,
          allowCategoryIdAsRowPk: true)).where(_categoryFlatRowIsActive).toList();
      final built = _buildCategoryTreeFromFlat(flat);
      final tags = [
        for (final row in snapshot.rows['tags']!) Tag.fromPocketJson(row),
      ]..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0 ? byOrder :
          a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      final recordModels = [
        for (final row in snapshot.rows['records']!) RecordModel.fromJson(row),
      ];
      final planModels = [
        for (final row in snapshot.rows['plans']!) RecordModel.fromJson(row),
      ];
      if (!stillCurrent()) return false;
      final previousRules = _rules;
      final previousSettings = _settings;
      final previousRegion = _dataRegion;
      final previousProfileRecordId = _profilePbRecordId;
      final previousHydrated = _profileHydratedFromPb;
      final previousHydrationError = _profileHydrationError;
      List<PlanningTask> plans;
      List<Map<String, dynamic>> records;
      try {
        _profilePbRecordId = owner;
        _applyProfileFromPbMap(snapshot.rows['profiles']!.single);
        _rules = built.$1;
        plans = scrubPlanningTasksForLocalCache([
          for (final row in planModels)
            _planningTaskFromPocketRecord(row, pocketTagCatalog: tags),
        ]);
        records = [for (final row in recordModels) _recordMapFromPb(row)];
        if (records.any((row) => CategoryServiceExtension.recordsTablePk(row).isEmpty) ||
            plans.any((plan) => plan.planRowIdForBackend.isEmpty)) {
          throw const FormatException('Invalid native snapshot identity');
        }
      } catch (_) {
        _rules = previousRules;
        _settings = previousSettings;
        _dataRegion = previousRegion;
        _profilePbRecordId = previousProfileRecordId;
        _profileHydratedFromPb = previousHydrated;
        _profileHydrationError = previousHydrationError;
        _settingsController.add(_settings);
        _syncMaterialAppLocaleFromSettings(_settings);
        return false;
      }

      _rebuildReservedCategorySlugsFromRows(categoryRows);
      _rebuildCategoryDialogUniverse(categoryRows);
      _tagCatalogOwner = owner;
      _tagCatalogRevision++;
      _tagCatalogConfirmed = true;
      _tagCatalogFailed = false;
      _userTagsCatalogCache = List.unmodifiable(tags);
      _allPlansUserCache = plans;
      _plansLastCompleteCatalogOwnerId = profile;
      final captured = DateTime.fromMillisecondsSinceEpoch(snapshot.capturedAt);
      _plansLastCompleteCatalogFetchAt = captured;
      _allPlansUserCacheFetchedAt = captured;
      _plansCatalogLoadFailed = false;
      _cachedFlatRecords = records;
      _lastSuccessfulRecordsNetworkFetchAt = captured;
      _plansWarmWindow?.invalidateAll();
      _plansBodyCache?.invalidateAll();
      _timelineWarmWindow?.invalidateAll();
      _timelineBodyCache?.invalidateAll();
      _markTimelineDayIndexDirty();
      _syncCanonicalRunningBusinessIdCache('nativeSnapshot');
      _tasksCache = planningDayTasksSnapshot(getProjectedToday());
      _syncJournalOwner = owner;
      _syncJournalEpoch = snapshot.epoch;
      _syncJournalCursor = snapshot.head;
      _syncJournalSupported = true;
      _syncJournalVerifiedReceiptSerial = receiptSerial;
      _persistNativeSnapshotFloor(owner, snapshot.epoch, snapshot.head);
      _categoryController.add(List.from(_rules));
      _tasksController.add(List.from(_tasksCache));
      _emitTagCatalogAvailability();
      if (!cold) {
        _notifyTimelineAfterRecordCacheMutation();
        notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
      }
      return true;
    } catch (_) {
      // A broken/older inbox does not erase any known local data. The
      // canonical local cache and ordinary realtime recovery still work.
      return false;
    }
  }
}
