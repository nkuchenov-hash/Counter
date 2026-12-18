// ignore_for_file: avoid_print
part of 'database_service.dart';

/// Thrown when profile fetch returns 404 or 422 (invalid session / UUID mismatch).
class _ProfileFetchFailedException implements Exception {
  _ProfileFetchFailedException(this.statusCode, [this.message]);
  final int statusCode;
  final String? message;
  @override
  String toString() => message ?? 'Profile fetch failed: $statusCode';
}

/// PocketBase **profiles** auth row id (for PATCH settings); set on profile load.
String? _profilePbRecordId;

bool _profileHydratedFromPb = false;
String? _profileHydrationError;

String _maskEmailForLog(String? raw) {
  final e = raw?.trim() ?? '';
  if (e.isEmpty) return '-';
  final at = e.indexOf('@');
  if (at <= 0) return '***';
  final local = e.substring(0, at);
  final domain = e.substring(at);
  if (local.length <= 1) return '*$domain';
  return '${local[0]}***$domain';
}

String? _authRecordEmail() {
  try {
    final pb = DatabaseService.instance.pocketBase;
    final e = pb.authStore.record?.data['email']?.toString().trim();
    return (e != null && e.isNotEmpty) ? e : null;
  } catch (_) {
    return null;
  }
}

String _dataRegion = 'global';

UserSettings _settings = UserSettings(userId: '');

final StreamController<UserSettings> _settingsController =
    StreamController<UserSettings>.broadcast();

/// Last [fetchTagsForCurrentUser] result (`sort_order` then name). Updated on every fetch; not broadcast.
List<Tag> _userTagsCatalogCache = [];
String? _tagCatalogOwner;
bool _tagCatalogKnown = false;
int _tagCatalogRevision = 0;
Future<void>? _tagCatalogRefreshInFlight;

/// Planning **Sort by Tags** grouping refreshes when tag order changes in Tag Manager (no plan list tick).
final StreamController<void> _tagsCatalogRefreshController =
    StreamController<void>.broadcast();

const String _dataRegionKey = 'data_region';
const String _profileTzLabelKey = 'profile_preferred_timezone';
const String _profileTzOffsetKey = 'profile_timezone_offset_hours';
const String _profileThemeModeKey = 'profile_theme_mode';
const String _profilePrimaryLangKey = 'profile_primary_language';

String? _lastProfileBootLogKey;
DateTime? _lastProfileBootLogAt;
String? _lastProfileHydratedLogKey;
DateTime? _lastProfileHydratedLogAt;
const Duration _profileDiagLogDebounce = Duration(seconds: 8);

extension ProfileServiceExtension on DatabaseService {
  UserSettings get settings => _settings;
  bool get profileHydratedFromPb => _profileHydratedFromPb;
  String? get profileHydrationError => _profileHydrationError;

  static String resolveProfileDisplayLabelFor({UserSettings? settings}) {
    final s = settings ?? _settings;
    final dn = s.displayName?.trim();
    if (dn != null && dn.isNotEmpty) return dn;
    final name = s.accountName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final email = s.profileEmail?.trim() ?? _authRecordEmail() ?? '';
    if (email.isNotEmpty) {
      if (email.contains('@')) {
        final local = email.split('@').first.trim();
        if (local.isNotEmpty) return local;
      }
      return email;
    }
    return '';
  }

  String get resolvedProfileDisplayLabel =>
      ProfileServiceExtension.resolveProfileDisplayLabelFor();
}

const _ownDataCollections = {'records', 'plans', 'categories', 'tags'};

extension ProfileOwnDataExport on DatabaseService {
  /// Export saved PocketBase rows for the currently signed-in owner.
  ///
  /// The dates are inclusive calendar days in the user's profile timezone.
  /// Records intersect the date range; plans are filtered by saved scheduled
  /// start. Dictionaries are exported whole and virtual recurrences are not
  /// generated. Unsynced local changes are not included.
  Future<Map<String, Object?>> exportOwnData({
    DateTime? fromDay,
    DateTime? throughDay,
    String? categoryId,
    Set<String> collections = _ownDataCollections,
  }) async {
    final pb = _pocketBase;
    final auth = pb?.authStore;
    final owner = auth?.record?.id.trim() ?? '';
    if (pb == null || auth == null || owner.isEmpty || !auth.isValid) {
      throw StateError('A signed-in owner is required for export.');
    }

    var ownerChanged = false;
    final subscription = auth.onChange.listen((event) {
      if (event.token.isEmpty || event.record?.id.trim() != owner) {
        ownerChanged = true;
      }
    });
    void requireCurrentOwner() {
      if (ownerChanged ||
          !identical(_pocketBase, pb) ||
          !auth.isValid ||
          auth.record?.id.trim() != owner) {
        throw StateError('The signed-in account changed during export.');
      }
    }

    final zone = _settings.preferredTimeZone;
    final offset = _settings.timezoneOffsetHours;
    try {
      return await assembleOwnDataExport(
        owner: owner,
        fromDay: fromDay,
        throughDay: throughDay,
        categoryId: categoryId,
        collections: collections,
        timezone: zone,
        wallToUtc: (wall) =>
            wall_clock.wallClockToUtcForLabel(wall, offset, zone),
        now: DateTime.now().toUtc(),
        requireCurrentOwner: requireCurrentOwner,
        fetchPage: (name, page, expression, values) => pb
            .collection(name)
            .getList(
              page: page,
              perPage: 200,
              filter: pb.filter(expression, values),
              sort: 'id',
            )
            .timeout(const Duration(seconds: 45)),
      );
    } finally {
      await subscription.cancel();
    }
  }
}

@visibleForTesting
Future<Map<String, Object?>> assembleOwnDataExport({
  required String owner,
  required DateTime? fromDay,
  required DateTime? throughDay,
  required String? categoryId,
  required Set<String> collections,
  required String timezone,
  required DateTime Function(DateTime wall) wallToUtc,
  required DateTime now,
  required void Function() requireCurrentOwner,
  required Future<ResultList<RecordModel>> Function(
    String collection,
    int page,
    String expression,
    Map<String, dynamic> values,
  )
  fetchPage,
}) async {
  final selected = Set<String>.of(collections);
  if (selected.isEmpty || !_ownDataCollections.containsAll(selected)) {
    throw ArgumentError('Select only records, plans, categories, or tags.');
  }
  DateTime wallDay(DateTime day, [int plusDays = 0]) =>
      DateTime.utc(day.year, day.month, day.day + plusDays);
  final first = fromDay == null ? null : wallDay(fromDay);
  final last = throughDay == null ? null : wallDay(throughDay);
  if (first != null && last != null && first.isAfter(last)) {
    throw ArgumentError('The initial day is after the final day.');
  }
  final lower = first == null ? null : wallToUtc(first);
  final upper = last == null ? null : wallToUtc(wallDay(last, 1));
  String pbDate(DateTime date) =>
      date.toUtc().toIso8601String().replaceFirst('T', ' ');

  Future<List<Map<String, Object?>>> read(String collection) async {
    final clauses = ['user_id = {:owner}'];
    final values = <String, dynamic>{'owner': owner};
    if (collection == 'records') {
      if (lower != null) {
        clauses.add(
          '(end_time > {:lower} || (end_time = "" && start_time <= {:now}))',
        );
        values['lower'] = pbDate(lower);
        values['now'] = pbDate(now);
      }
      if (upper != null) {
        clauses.add('start_time < {:upper}');
        values['upper'] = pbDate(upper);
      }
    } else if (collection == 'plans') {
      if (lower != null || upper != null) clauses.add('start_time != ""');
      if (lower != null) {
        clauses.add('start_time >= {:lower}');
        values['lower'] = pbDate(lower);
      }
      if (upper != null) {
        clauses.add('start_time < {:upper}');
        values['upper'] = pbDate(upper);
      }
    }

    final rows = <Map<String, Object?>>[];
    final seen = <String>{};
    int? expected, pages, pageSize;
    for (var page = 1; ; page++) {
      requireCurrentOwner();
      final result = await fetchPage(
        collection,
        page,
        clauses.join(' && '),
        values,
      );
      requireCurrentOwner();
      expected ??= result.totalItems;
      pages ??= result.totalPages;
      pageSize ??= result.perPage;
      final expectedPages = pageSize > 0
          ? (expected + pageSize - 1) ~/ pageSize
          : -1;
      if (expected < 0 ||
          result.page != page ||
          result.perPage != pageSize ||
          result.totalItems != expected ||
          result.totalPages != pages ||
          (pages != expectedPages && !(expected == 0 && pages == 1))) {
        throw StateError('Export pagination changed or is invalid.');
      }
      final remaining = expected - rows.length;
      final itemsThisPage = min(remaining, pageSize);
      if (result.items.length != itemsThisPage) {
        throw StateError('The export page is incomplete.');
      }
      for (final row in result.items) {
        if (row.data['user_id'] != owner ||
            row.id.isEmpty ||
            !seen.add(row.id)) {
          throw StateError('Export returned an unexpected or repeated row.');
        }
        rows.add(Map<String, Object?>.of(row.data)..remove('expand'));
      }
      if (page >= pages) {
        if (rows.length != expected)
          throw StateError('The export is incomplete.');
        return rows;
      }
    }
  }

  final categories = await read('categories');
  final byId = {for (final row in categories) row['id'] as String: row};
  final paths = <String, String>{};
  final children = <String, List<String>>{};
  for (final entry in byId.entries) {
    final parent = entry.value['parent_id'];
    if (parent is String && parent.isNotEmpty) {
      if (!byId.containsKey(parent)) {
        throw StateError('An exported category has an unavailable parent.');
      }
      children.putIfAbsent(parent, () => []).add(entry.key);
    }
  }
  String categoryPath(String id, Set<String> visiting) {
    final cached = paths[id];
    if (cached != null) return cached;
    if (!visiting.add(id))
      throw StateError('A category hierarchy contains a cycle.');
    final row = byId[id]!;
    final parent = row['parent_id'];
    final name = (row['name'] as String?)?.trim();
    final label = name == null || name.isEmpty ? id : name;
    final path = parent is String && parent.isNotEmpty
        ? '${categoryPath(parent, visiting)} / $label'
        : label;
    visiting.remove(id);
    return paths[id] = path;
  }

  for (final id in byId.keys) {
    categoryPath(id, <String>{});
  }
  final root = categoryId?.trim();
  final descendants = <String>{};
  if (root != null && root.isNotEmpty) {
    if (!byId.containsKey(root)) {
      throw ArgumentError('The selected category is unavailable.');
    }
    final stack = [root];
    while (stack.isNotEmpty) {
      final id = stack.removeLast();
      if (descendants.add(id)) stack.addAll(children[id] ?? const <String>[]);
    }
  }

  final result = <String, List<Map<String, Object?>>>{};
  for (final collection in _ownDataCollections.where(selected.contains)) {
    final rows = collection == 'categories'
        ? categories
        : await read(collection);
    result[collection] =
        descendants.isNotEmpty &&
            (collection == 'records' || collection == 'plans')
        ? rows
              .where(
                (row) =>
                    descendants.contains(row['category_link']) ||
                    descendants.contains(row['category_id']),
              )
              .toList(growable: false)
        : rows;
  }
  requireCurrentOwner();
  String? dayKey(DateTime? day) => day?.toIso8601String().split('T').first;
  return {
    'exported_at': now.toUtc().toIso8601String(),
    'scope': {
      'from': dayKey(first),
      'to': dayKey(last),
      'timezone': timezone,
      'category': root == null || root.isEmpty ? null : root,
      'plan_date_field': 'start_time',
    },
    'counts': result.map((key, value) => MapEntry(key, value.length)),
    'category_paths': paths,
    'collections': result,
  };
}
