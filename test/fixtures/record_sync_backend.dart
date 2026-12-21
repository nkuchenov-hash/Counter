part of '../record_write_durability_test.dart';

const _owner = 'testowner000001';
const _foreign = 'testowner000002';
const _category = 'testcategory001';
const _plan = 'testplan0000001';
const _start = '2026-12-21T12:15:00.000Z';
const _profile = {'id': _owner, 'user_id': _owner, 'preferred_timezone': 'UTC'};
const _emptyList = {
  'items': [],
  'page': 1,
  'perPage': 100,
  'totalPages': 0,
  'totalItems': 0,
};

Map<String, dynamic> _startItem(
  String id, {
  String owner = _owner,
  bool fromPlan = false,
}) => RecordMutationOutbox.newHighlanderStartItem(
  businessId: id,
  runningFields: {
    'record_id': id,
    'user_id': owner,
    'title': 'Fixture',
    'start_time': _start,
    'status': 'running',
    if (fromPlan) ...{
      'category_id': 'fixture-category',
      'source_plan_id': _plan,
    },
  },
);

Future<void> _until(
  FutureOr<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 2),
  Future<String> Function()? observed,
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  final state = observed == null ? '' : ': ${await observed()}';
  fail('Expected sync condition did not arrive within $timeout$state');
}

class _Backend {
  final token =
      'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
  final stored = <String, Map<String, dynamic>>{};
  final postIds = <String>[];
  bool offline = false;
  bool categoryAvailable = false;
  bool rejectAuth = false;
  int planReads = 0;
  int categoryReads = 0;
  Duration authDelay = const Duration(milliseconds: 4500);
  Completer<http.Response>? hangAfterCommit;
  bool loseNextCommitReply = false;
  int healthStatus = 200;
  int completedHealth = 0;
  int inserts = 0;
  int patches = 0;
  String? rejectCategoryPatchId;
  final categoryPatchIds = <String>[];

  http.Response ok(Object body) => http.Response(jsonEncode(body), 200);

  Future<http.Response> respond(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/health') {
      final status = healthStatus;
      final response = Future<http.Response>.delayed(
        status == 200 ? const Duration(milliseconds: 4500) : Duration.zero,
        () {
          completedHealth++;
          return status == 200
              ? ok({'code': 200, 'message': 'ok'})
              : http.Response('{"message":"fixture server rejection"}', status);
        },
      );
      return response;
    }
    if (path.endsWith('/profiles/auth-refresh')) {
      final reject = rejectAuth;
      await Future<void>.delayed(authDelay);
      return reject
          ? http.Response('{}', 401)
          : ok({'token': token, 'record': _profile});
    }
    if (path.endsWith('/plans/records/$_plan')) {
      planReads++;
      return ok({'id': _plan, 'user_id': _owner, 'category_id': _category});
    }
    if (path.endsWith('/categories/records') && categoryAvailable) {
      expect(request.url.queryParameters['filter'], contains(_owner));
      categoryReads++;
      return ok({
        ..._emptyList,
        'totalPages': 1,
        'totalItems': 1,
        'items': [
          {
            'id': _category,
            'user_id': _owner,
            'category_id': 'fixture-category',
            'name': 'Fixture category',
            'order': 0,
            'is_archived': false,
          },
        ],
      });
    }
    if (path.endsWith('/profiles/records/$_owner')) return ok(_profile);
    if (path == '/api/realtime') return http.Response('{}', 404);
    if (path == '/api/lifeos/record-handoff/start') {
      expect(request.headers['authorization'], token);
      final input = (jsonDecode(request.body) as Map)['record'] as Map;
      expect(input['user_id'], _owner);
      expect(input['start_time'], _start);
      final id = input['record_id'] as String;
      postIds.add(id);
      if (rejectAuth) return http.Response('{}', 401);
      if (offline) throw const SocketException('fixture Wi-Fi unavailable');
      final replayed = stored.containsKey(id);
      final row = stored.putIfAbsent(id, () {
        inserts++;
        return {
          ...Map<String, dynamic>.from(input),
          'id': 'testrecord${inserts.toString().padLeft(5, '0')}',
        };
      });
      final hung = hangAfterCommit;
      if (hung != null) {
        hangAfterCommit = null;
        return hung.future;
      }
      if (loseNextCommitReply) {
        loseNextCommitReply = false;
        throw const SocketException('fixture reply lost after commit');
      }
      return ok({'record': row, 'updatedRecords': [], 'replayed': replayed});
    }
    if (request.method == 'PATCH' &&
        path.endsWith('/records/testrecord00001')) {
      expect(request.headers['authorization'], token);
      patches++;
      return ok({
        ...stored['slow-health']!,
        ...jsonDecode(request.body) as Map,
      });
    }
    if (request.method == 'PATCH' && path.contains('/categories/records/')) {
      expect(request.headers['authorization'], token);
      final id = path.split('/').last;
      categoryPatchIds.add(id);
      if (id == rejectCategoryPatchId) return http.Response('{}', 400);
      return ok({'id': id, ...jsonDecode(request.body) as Map});
    }
    if (path.startsWith('/api/collections/')) {
      return ok(_emptyList);
    }
    fail('Unexpected fixture request: ${request.method} $path');
  }
}

Future<void> _withAndroidRecordSync(
  _Backend backend,
  Future<void> Function(DatabaseService, SharedPreferences) exercise,
) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  final db = DatabaseService.instance;
  final prefs = await SharedPreferences.getInstance();
  addTearDown(() async {
    await SyncManager.instance.dispose();
    db.clearLocalStateOnSignOut();
    db.onSessionInvalid = null;
    debugDefaultTargetPlatformOverride = null;
  });
  await http.runWithClient(() async {
    await db.ensurePocketBaseReady(verifyReachability: false);
    db.pocketBase.authStore.save(backend.token, RecordModel.fromJson(_profile));
    expect(await db.loadInitialData(_owner), isTrue);
    await exercise(db, prefs);
  }, () => MockClient(backend.respond));
}
