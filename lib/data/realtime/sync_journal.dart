part of '../database_service.dart';

/// Bounded, owner-scoped replay window. Never persist a cursor independently
/// of the complete data snapshot: cold starts establish a new baseline.
class SyncJournalPage {
  SyncJournalPage._(this.epoch, this.head, this.reset, this.through, this.events);
  final String epoch;
  final int head;
  final bool reset;
  final int through;
  final List<SyncJournalEvent> events;

  static SyncJournalPage decode(Map<String, dynamic> body, {
    required String? previousEpoch, required int? after,
  }) {
    final epoch = body['epoch'];
    final head = body['head'];
    final reset = body['reset'];
    final raw = body['events'];
    if (epoch is! String || epoch.isEmpty || head is! int || head < 0 ||
        reset is! bool || raw is! List || raw.length > 128) {
      throw const FormatException('Invalid sync journal page');
    }
    if (reset) {
      if (raw.isNotEmpty) throw const FormatException('Invalid reset page');
      return SyncJournalPage._(epoch, head, true, head, const []);
    }
    if (after == null || previousEpoch != epoch || after > head) {
      throw const FormatException('Invalid sync journal cursor');
    }
    final events = <SyncJournalEvent>[];
    var through = after;
    for (final item in raw) {
      if (item is! Map) throw const FormatException('Invalid event');
      final event = SyncJournalEvent.decode(Map<String, dynamic>.from(item));
      if (event.revision != through + 1 || event.revision > head ||
          event.latest < event.revision || event.latest > head) {
        throw const FormatException('Non-contiguous journal');
      }
      through = event.revision;
      events.add(event);
    }
    if (through < head && raw.isEmpty) {
      throw const FormatException('Missing journal events');
    }
    return SyncJournalPage._(epoch, head, false, through, events);
  }

  /// A later committed mutation of the same row supersedes an earlier one.
  List<SyncJournalEvent> get effectiveEvents =>
      events.where((event) => event.revision == event.latest).toList();
}

class SyncJournalEvent {
  SyncJournalEvent._(this.revision, this.latest, this.domain, this.id, this.action);
  final int revision;
  final int latest;
  final String domain;
  final String id;
  final String action;
  static const domains = {'records', 'plans', 'tags', 'categories', 'profiles'};

  static SyncJournalEvent decode(Map<String, dynamic> map) {
    final revision = map['revision'];
    final latest = map['latest'];
    final domain = map['domain'];
    final id = map['recordId'];
    final action = map['action'];
    if (revision is! int || latest is! int ||
        domain is! String || !domains.contains(domain) ||
        id is! String || !RegExp(r'^[a-z0-9]{15}$').hasMatch(id) ||
        (action != 'upsert' && action != 'delete')) {
      throw const FormatException('Invalid sync event');
    }
    return SyncJournalEvent._(revision, latest, domain, id, action as String);
  }
}

class _SyncReceipt {
  const _SyncReceipt(this.serial, this.record, this.deleted);
  final int serial;
  final RecordModel record;
  final bool deleted;
}

/// Receipt comparisons run during background catch-up, not on SSE paint.
bool _syncJournalDataEqual(dynamic a, dynamic b) {
  if (identical(a, b) || a == b) return true;
  if (a is Map && b is Map) {
    return a.length == b.length && a.keys.every(
      (key) => b.containsKey(key) && _syncJournalDataEqual(a[key], b[key]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_syncJournalDataEqual(a[i], b[i])) return false;
    }
    return true;
  }
  return false;
}

int _syncJournalGeneration = 0;
int _syncJournalReceiptSerial = 0;
int _syncJournalVerifiedReceiptSerial = 0;
int _syncJournalApplyFailures = 0;
String? _syncJournalOwner;
String? _syncJournalEpoch;
int? _syncJournalCursor;
Timer? _syncJournalTimer;
Future<bool>? _syncJournalFlight;
bool _syncJournalForeground = true;
bool _syncJournalSupported = false;
bool _syncJournalCatchUpRequested = false;
int _syncJournalFailureStreak = 0;
final Map<String, _SyncReceipt> _syncJournalReceipts = {};

extension SyncJournalExtension on DatabaseService {
  /// Only the foreground full app runs the watchdog (not Wear-lite).
  bool get _journalEligible => _syncJournalForeground && _isInitialized &&
      _hasAuthenticatedUserId && DatabaseService._appLifecycleObserverRegistered;

  void _rememberSyncReceipt(String domain, RecordModel record, {
    bool deleted = false,
  }) {
    if (_syncJournalOwner != _userIdForWhere || _syncJournalOwner == null) return;
    final key = domain + '/' + record.id;
    _syncJournalReceipts.remove(key);
    _syncJournalReceipts[key] = _SyncReceipt(++_syncJournalReceiptSerial, record, deleted);
    if (_syncJournalReceipts.length > 256) {
      _syncJournalReceipts.remove(_syncJournalReceipts.keys.first);
    }
  }

  void _resetSyncJournal() {
    _syncJournalGeneration++;
    _syncJournalTimer?.cancel();
    _syncJournalTimer = null;
    _syncJournalFlight = null;
    _syncJournalOwner = null;
    _syncJournalEpoch = null;
    _syncJournalCursor = null;
    _syncJournalSupported = false;
    _syncJournalCatchUpRequested = false;
    _syncJournalFailureStreak = 0;
    _syncJournalReceipts.clear();
    _syncJournalVerifiedReceiptSerial = _syncJournalReceiptSerial;
    _syncJournalForeground = true;
  }

  void _pauseSyncJournal() {
    _syncJournalForeground = false;
    _syncJournalTimer?.cancel();
    _syncJournalTimer = null;
  }

  void requestIncomingSyncRecovery() {
    if (!_journalEligible) return;
    _requestSyncJournalCheck();
    if (!_syncJournalSupported) unawaited(refreshForegroundData());
  }

  void _requestSyncJournalCheck() {
    if (!_journalEligible) return;
    if (_syncJournalFlight != null) {
      _syncJournalCatchUpRequested = true;
      return;
    }
    _scheduleSyncJournalCheck(Duration.zero);
  }

  void _scheduleSyncJournalCheck(Duration delay) {
    if (!_journalEligible) return;
    _syncJournalTimer?.cancel();
    _syncJournalTimer = Timer(delay, () {
      _syncJournalTimer = null;
      unawaited(_runSyncJournalCheck());
    });
  }

  Future<bool> _runSyncJournalCheck() {
    if (!_journalEligible) return Future.value(false);
    final owner = _userIdForWhere!;
    if (_syncJournalOwner != owner) {
      _resetSyncJournal();
      _syncJournalOwner = owner;
    }
    final existing = _syncJournalFlight;
    if (existing != null) return existing;
    _syncJournalTimer?.cancel();
    _syncJournalTimer = null;
    final generation = _syncJournalGeneration;
    late final Future<bool> run;
    run = _pullSyncJournal(owner, generation).whenComplete(() {
      if (!identical(_syncJournalFlight, run)) return;
      _syncJournalFlight = null;
      if (!_journalEligible || generation != _syncJournalGeneration) return;
      final again = _syncJournalCatchUpRequested;
      _syncJournalCatchUpRequested = false;
      final seconds = !_syncJournalSupported ? 60 :
          _syncJournalFailureStreak > 0
              ? (2 * _syncJournalFailureStreak).clamp(2, 30).toInt()
              : (_realtimeTransportGapDetected || isPbRealtimeUnavailable ||
                      _pb.realtime.clientId.isEmpty ? 2 : 60);
      _scheduleSyncJournalCheck(again ? Duration.zero : Duration(seconds: seconds));
    });
    _syncJournalFlight = run;
    return run;
  }

  bool _journalOwnerStillCurrent(String owner, int generation) =>
      generation == _syncJournalGeneration && owner == _userIdForWhere &&
      owner == _syncJournalOwner && _isInitialized;

  Future<bool> _pullSyncJournal(String owner, int generation) async {
    try {
      if (_pbHttpBackoffActive) return false;
      if (!_pb.authStore.isValid) {
        if (_foregroundDataRefreshFuture == null) {
          unawaited(refreshForegroundData());
        }
        throw StateError('Journal session needs refresh');
      }
      // At most eight bounded pages per pass; yield between pages.
      for (var index = 0; index < 8; index++) {
        if (!_journalEligible || !_journalOwnerStillCurrent(owner, generation)) return false;
        final body = await _pb.send<Map<String, dynamic>>(
          '/api/lifeos/sync/delta',
          query: {
            if (_syncJournalCursor != null) 'after': _syncJournalCursor.toString(),
            if (_syncJournalEpoch != null) 'epoch': _syncJournalEpoch!,
          },
        ).timeout(const Duration(seconds: 5));
        if (!_journalOwnerStillCurrent(owner, generation)) return false;
        final page = SyncJournalPage.decode(body,
          previousEpoch: _syncJournalEpoch, after: _syncJournalCursor);
        _syncJournalSupported = true;
        if (page.reset) {
          await _reconcileSyncJournalBaseline(owner, generation);
        } else {
          await _applySyncJournalPage(page, owner, generation);
        }
        if (!_journalOwnerStillCurrent(owner, generation)) return false;
        _syncJournalEpoch = page.epoch;
        _syncJournalCursor = page.through;
        _syncJournalFailureStreak = 0;
        _syncJournalVerifiedReceiptSerial = _syncJournalReceiptSerial;
        _persistNativeSnapshotFloor(owner, page.epoch, page.through);
        if (page.through == page.head) return true;
        await Future<void>.delayed(Duration.zero);
      }
      _syncJournalCatchUpRequested = true;
      return true;
    } on ClientException catch (error) {
      if (_journalOwnerStillCurrent(owner, generation)) {
        // Only a missing journal route means an older server. A row REST
        // failure must not disable the entire journal or advance its cursor.
        final journalRequest = error.toString().contains('/api/lifeos/sync/delta');
        if (error.statusCode == 404 && journalRequest) {
          _syncJournalSupported = false;
        } else if (error.statusCode == 401 && journalRequest &&
            _foregroundDataRefreshFuture == null) {
          unawaited(refreshForegroundData());
        }
        _syncJournalFailureStreak++;
      }
      return false;
    } catch (error) {
      if (_journalOwnerStillCurrent(owner, generation)) _syncJournalFailureStreak++;
      return false;
    }
  }

  Future<void> _verifySyncJournalCategories() async {
    var verified = false;
    await _loadRulesFromNoco(journalResult: (ok) { verified = ok; });
    if (!verified) throw StateError('Category journal reconciliation unverified');
  }

  Future<void> _verifySyncJournalTags() async {
    await fetchTagsForCurrentUser();
    if (!tagCatalogConfirmed) throw StateError('Tag journal reconciliation unverified');
    syncEmbeddedPlanTagsFromCatalog();
  }

  Future<void> _reconcileSyncJournalBaseline(String owner, int generation) async {
    // Capture the server head BEFORE starting these reads. Any writes that
    // race the reads have greater revisions and are caught by the next page.
    final previousRecords = _recordsLastAppliedFetchSequence;
    final previousPlans = _plansLastAppliedFetchSequence;
    await Future.wait<void>([
      _fetchRecordsIntoCache(forceNetwork: true).then<void>((_) {}),
      _ensureAllPlansUserCacheFresh(force: true),
      _verifySyncJournalCategories(),
      _verifySyncJournalTags(),
      _fetchAndApplyProfileFromServer(afterCacheBoot: false),
    ]);
    if (!_journalOwnerStillCurrent(owner, generation) ||
        _recordsLastAppliedFetchSequence <= previousRecords ||
        _plansLastAppliedFetchSequence <= previousPlans || !planningCatalogConfirmed) {
      throw StateError('Journal baseline incomplete');
    }
    await _reconcileDuplicatePrimaryRunningRecords();
    if (!_journalOwnerStillCurrent(owner, generation)) throw StateError('Owner changed');
    await _loadPlanningTasksForToday();
    if (!_journalOwnerStillCurrent(owner, generation)) throw StateError('Owner changed');
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    persistPlansWarmSnapshotsToDisk();
    persistCompletePlansCatalogToDisk();
    persistTimelineWarmSnapshotsToDisk();
  }

  Future<void> _applySyncJournalPage(SyncJournalPage page, String owner,
      int generation) async {
    final events = page.effectiveEvents;
    final domains = events.map((e) => e.domain).toSet();
    // Metadata catalogs may refresh once per page; histories are never
    // refetched just to recover a changed record or plan.
    await Future.wait<void>([
      if (domains.contains(PbCollections.categories)) _verifySyncJournalCategories(),
      if (domains.contains(PbCollections.tags)) _verifySyncJournalTags(),
      if (domains.contains(PbCollections.profiles))
        _fetchAndApplyProfileFromServer(afterCacheBoot: false),
    ]);
    for (final domain in [PbCollections.records, PbCollections.plans]) {
      final changes = events.where((e) => e.domain == domain).toList();
      if (changes.isEmpty) continue;
      await _replaySyncJournalRows(domain, changes, owner, generation);
    }
  }

  Future<void> _replaySyncJournalRows(String domain, List<SyncJournalEvent> changes,
      String owner, int generation) async {
    if (!_journalOwnerStillCurrent(owner, generation)) throw StateError('Owner changed');
    final before = {
      for (final event in changes)
        event.id: _syncJournalReceipts[domain + '/' + event.id]?.serial,
    };
    final serialBefore = _syncJournalReceiptSerial;
    final expand = domain == PbCollections.plans ? kPbPlanTagsExpand :
        '$kPbRecordCategoryExpand,$kPbRecordTagsExpand';
    // Limit URL length and use a single read per small batch; not one
    // request per event. Splitting also avoids proxy filter-length limits.
    final byId = <String, RecordModel>{};
    for (var start = 0; start < changes.length; start += 32) {
      final batch = changes.skip(start).take(32).toList();
      final batchIds = batch.map((e) => 'id = "' + _escapeForPbFilter(e.id) + '"').join(' || ');
      final batchFilter = 'user_id = "' + _escapeForPbFilter(owner) + '" && (' + batchIds + ')';
      final rows = await _pb.collection(domain).getList(
        page: 1, perPage: batch.length, filter: batchFilter, expand: expand,
      ).timeout(const Duration(seconds: 5));
      if (!_journalOwnerStillCurrent(owner, generation)) throw StateError('Owner changed');
      for (final record in rows.items) {
        if (record.data['user_id']?.toString() != owner) {
          throw StateError('Journal row owner mismatch');
        }
        byId[record.id] = record;
      }
    }
    final failures = _syncJournalApplyFailures;
    for (final event in changes) {
      final key = domain + '/' + event.id;
      final receipt = _syncJournalReceipts[key];
      // A newer direct SSE event arrived while the targeted read was in
      // flight. Its version wins over the older REST response.
      if (receipt != null && receipt.serial != before[event.id]) continue;
      if (receipt == null && _syncJournalReceiptSerial - serialBefore >= 256) {
        throw StateError('Receipt window overflow');
      }
      final row = byId[event.id];
      if (row == null && event.action != 'delete') {
        // Could be a newer delete beyond this page or an access failure.
        // Never acknowledge a missing upsert or treat it as deletion.
        throw StateError('Journal upsert not visible');
      }
      final record = row ?? RecordModel.fromJson({
        'id': event.id,
        'collectionName': domain,
        'user_id': owner,
      });
      final deleted = row == null;
      if (receipt != null && receipt.deleted == deleted &&
          (deleted || _syncJournalDataEqual(receipt.record.data, record.data))) {
        continue; // Fast SSE already painted exactly this authoritative row.
      }
      final synthetic = RecordSubscriptionEvent.fromJson({
        'action': deleted ? 'delete' : 'update',
        'record': record.toJson(),
      });
      if (domain == PbCollections.plans) {
        _onPbPlansSubscriptionEvent(synthetic);
      } else {
        _onPbRecordsSubscriptionEvent(synthetic);
      }
      if (_syncJournalApplyFailures != failures) throw StateError('Replay failed');
    }
  }
}
