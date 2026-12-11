import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/pb_config.dart';

/// Explicit owner-only, read-only export. No cached data, mutations, AI
/// provider calls, arbitrary collection names, or credentials in the output.
class ViktorDataExport {
  ViktorDataExport(this.db);
  final DatabaseService db;

  static const collections = <String>[
    'records', 'plans', 'categories', 'tags', 'paths', 'path_revisions',
    'people', 'people_circles', 'people_source_contacts',
    'viktor_threads', 'viktor_turns',
  ];

  static String dayKey(DateTime day) => day.toIso8601String().substring(0, 10);
  static String pbDate(DateTime instant) =>
      instant.toUtc().toIso8601String().replaceFirst('T', ' ');
  static String quote(String value) => jsonEncode(value);

  Future<String> authenticate() async {
    await db.ensurePocketBaseReady(verifyReachability: false);
    final store = db.pocketBase.authStore;
    final owner = store.record?.id ?? '';
    if (!store.isValid || !RegExp(r'^[a-zA-Z0-9]{15}$').hasMatch(owner)) {
      throw StateError('Sign in to LifeOS first.');
    }
    await db.pocketBase.collection(PbCollections.profiles).authRefresh()
        .timeout(const Duration(seconds: 45));
    checkOwner(owner);
    return owner;
  }

  void checkOwner(String owner) {
    final auth = db.pocketBase.authStore;
    if (!auth.isValid || auth.record?.id != owner) {
      throw StateError('Account changed or session expired. Export cancelled.');
    }
  }

  Future<List<Map<String, dynamic>>> readPages(String name, String owner,
      {String? dateFilter, void Function(String, int, int)? progress}) async {
    if (!collections.contains(name)) throw ArgumentError('Unsupported collection');
    checkOwner(owner);
    final filter = 'user_id = ' + quote(owner) +
        (dateFilter == null ? '' : ' && (' + dateFilter + ')');
    final rows = <Map<String, dynamic>>[];
    final ids = <String>{};
    int? expected;
    for (var page = 1; ; page++) {
      checkOwner(owner);
      final result = await db.pocketBase.collection(name).getList(
        page: page, perPage: 200, sort: 'id', filter: filter,
      ).timeout(const Duration(seconds: 45));
      checkOwner(owner);
      expected ??= result.totalItems;
      if (expected != result.totalItems) {
        throw StateError('$name changed during export; retry.');
      }
      for (final item in result.items) {
        if (item.data['user_id'] != owner || !ids.add(item.id)) {
          throw StateError('$name: owner mismatch or duplicate row.');
        }
        rows.add({...item.toJson(), 'id': item.id});
      }
      progress?.call(name, rows.length, expected);
      if (page >= result.totalPages) {
        if (rows.length != expected) throw StateError('$name: incomplete export.');
        return rows;
      }
      if (result.items.isEmpty) throw StateError('$name: empty intermediate page.');
    }
  }

  static Set<String> descendants(List<Map<String, dynamic>> categories, String root) {
    final ids = <String>{root};
    var changed = true;
    while (changed) {
      changed = false;
      for (final row in categories) {
        if (ids.contains(row['parent_id']) && row['id'] is String) {
          changed = ids.add(row['id'] as String) || changed;
        }
      }
    }
    return ids;
  }

  static Map<String, String> categoryPaths(List<Map<String, dynamic>> rows) {
    final byId = {for (final row in rows) row['id'].toString(): row};
    final paths = <String, String>{};
    for (final id in byId.keys) {
      final names = <String>[];
      final seen = <String>{};
      var current = id;
      while (byId.containsKey(current) && seen.add(current)) {
        final row = byId[current]!;
        names.insert(0, (row['name'] ?? current).toString());
        current = (row['parent_id'] ?? '').toString();
      }
      paths[id] = names.join(' / ');
    }
    return paths;
  }

  Future<Map<String, dynamic>> export({
    required String owner, required Set<String> selected,
    DateTime? from, DateTime? to, String? categoryId,
    required String timezone, String planDateField = 'start_time',
    void Function(String, int, int)? progress,
  }) async {
    if (selected.isEmpty || !collections.toSet().containsAll(selected)) {
      throw ArgumentError('Select supported collections.');
    }
    if (from != null && to != null && from.isAfter(to)) {
      throw ArgumentError('Invalid date range.');
    }
    if (!const ['start_time', 'created'].contains(planDateField)) {
      throw ArgumentError('Invalid plan date field.');
    }
    checkOwner(owner);
    final lower = from == null ? null : utcRangeForDateInTimezone(from, timezone).$1;
    final upper = to == null ? null : utcRangeForDateInTimezone(to, timezone).$2;
    final now = DateTime.now().toUtc();
    final categories = await readPages('categories', owner, progress: progress);
    final paths = categoryPaths(categories);
    if (categoryId != null && !paths.containsKey(categoryId)) {
      throw StateError('Selected category no longer exists.');
    }
    final allowed = categoryId == null ? null : descendants(categories, categoryId);
    final output = <String, List<Map<String, dynamic>>>{};
    for (final name in collections.where(selected.contains)) {
      final conditions = <String>[];
      if (name == 'records') {
        if (lower != null) {
          conditions.add('(end_time > ' + quote(pbDate(lower)) +
            ' || (end_time = "" && start_time <= ' + quote(pbDate(now)) + '))');
        }
        if (upper != null) conditions.add('start_time < ' + quote(pbDate(upper)));
      } else if (name != 'categories' && name != 'tags') {
        final field = name == 'plans' ? planDateField : 'created';
        if (lower != null) conditions.add('$field >= ' + quote(pbDate(lower)));
        if (upper != null) conditions.add('$field < ' + quote(pbDate(upper)));
      }
      var rows = name == 'categories' ? categories : await readPages(
        name, owner, dateFilter: conditions.isEmpty ? null : conditions.join(' && '),
        progress: progress,
      );
      if (allowed != null && (name == 'records' || name == 'plans')) {
        rows = rows.where((row) => allowed.contains(row['category_id']) ||
          allowed.contains(row['category_link'])).toList();
      }
      output[name] = rows;
    }
    checkOwner(owner);
    var seconds = 0;
    for (final row in output['records'] ?? const <Map<String, dynamic>>[]) {
      final start = DateTime.tryParse((row['start_time'] ?? '').toString())?.toUtc();
      final rawEnd = (row['end_time'] ?? '').toString();
      final end = rawEnd.isEmpty ? now : DateTime.tryParse(rawEnd)?.toUtc();
      if (start == null || end == null) continue;
      final a = lower != null && start.isBefore(lower) ? lower : start;
      final b = upper != null && end.isAfter(upper) ? upper : end;
      if (b.isAfter(a)) seconds += b.difference(a).inSeconds;
    }
    return {
      'exported_at': now.toIso8601String(),
      'scope': {'from': from == null ? null : dayKey(from),
        'to': to == null ? null : dayKey(to), 'timezone': timezone,
        'category': categoryId == null ? null : paths[categoryId],
        'plan_date_field': planDateField},
      'counts': output.map((key, rows) => MapEntry(key, rows.length)),
      'record_seconds_in_range_including_overlaps': seconds,
      'category_paths': paths,
      'collections': output,
    };
  }

  static String csvCell(Object? value) {
    var text = value == null ? '' : value is String ? value : jsonEncode(value);
    if (RegExp(r'^\s*[=+\-@]').hasMatch(text) ||
        text.startsWith('\t') || text.startsWith('\r')) text = "'$text";
    return '"' + text.replaceAll('"', '""') + '"';
  }

  static String csv(Map<String, dynamic> result) {
    final paths = result['category_paths'] as Map<String, String>;
    final data = result['collections'] as Map<String, List<Map<String, dynamic>>>;
    final rows = <Map<String, dynamic>>[];
    for (final entry in data.entries) {
      for (final row in entry.value) {
        rows.add({...row, 'export_collection': entry.key,
          'export_category_path': paths[row['category_link']] ??
              paths[row['category_id']] ?? ''});
      }
    }
    final columns = <String>{'export_collection', 'export_category_path',
      for (final row in rows) ...row.keys}.toList();
    return '\uFEFF' + [columns.map(csvCell).join(','),
      for (final row in rows) columns.map((key) => csvCell(row[key])).join(',')
    ].join('\r\n');
  }
}

/// Direct explicit export intent, never interpreted as an AI write. Unknown
/// phrases use the review screen; they must never silently select all history.
class ViktorExportIntent {
  const ViktorExportIntent({required this.selected, required this.format,
    this.from, this.to, this.categoryName, required this.periodKnown});
  final Set<String> selected;
  final String format;
  final DateTime? from, to;
  final String? categoryName;
  final bool periodKnown;

  static bool matches(String input) => RegExp(
    r'^\s*(?:пожалуйста[,\s]+)?(?:выгрузи|выгрузить|экспортируй|скачай|export|download)(?:\s|$)',
    caseSensitive: false,
  ).hasMatch(input);

  static ViktorExportIntent parse(String input, DateTime today) {
    final text = input.toLowerCase();
    final selected = <String>{};
    final types = <String, RegExp>{
      'records': RegExp(r'records?|запис[иейь]|работ[ауе]|статистик'),
      'plans': RegExp(r'plans?|план[ыов]?|задач'),
      'categories': RegExp(r'categories|категори'),
      'tags': RegExp(r'(?:^|[^a-zа-яё0-9])(?:tags?|тег[а-яё]*)(?=$|[^a-zа-яё0-9])'),
      'paths': RegExp(r'paths?|пут[иь]'),
      'people': RegExp(r'people|людей|люди'),
      'viktor_turns': RegExp(r'истори[юя]\s+(?:виктора|чатов)|chat history'),
    };
    for (final entry in types.entries) {
      if (entry.key == 'categories' && RegExp(r'подкатегори|по\s+категори').hasMatch(text)) continue;
      if (entry.value.hasMatch(text)) selected.add(entry.key);
    }
    if (RegExp(r'все\s+данные|all\s+data').hasMatch(text)) {
      selected.addAll(ViktorDataExport.collections);
    }
    if (RegExp(r'notes?|заметк').hasMatch(text)) selected.addAll(['records','plans']);
    final category = RegExp(r'(?:^|\s)(?:по\s+(?:категории\s+)?|category\s+)(.+?)(?=\s+за\s+|\s+с\s+\d|\s+from\s+|,|\s+в\s+(?:csv|json)|$)',
      caseSensitive: false).firstMatch(input);
    final categoryName = category?.group(1)?.trim()
        .replaceAll(RegExp(r'^["«]|["»]$'), '');
    DateTime? from, to;
    var known = false;
    DateTime shift(int days) => DateTime(today.year,today.month,today.day + days);
    if (RegExp(r'за\s+вс[её]\s+время|all\s+time|вся\s+история').hasMatch(text)) {
      known = true;
    } else {
      final relative = RegExp(r'(?:последни[ехяю]|last)\s+(\d+|одну|один|две|два|три|четыре|пять|one|two|three|four|five)\s+(недел[а-яё]*|д(?:ень|ня|ней)|weeks?|days?)',
        unicode: true).firstMatch(text);
      if (relative != null) {
        const words = {'одну':1,'один':1,'две':2,'два':2,'три':3,'четыре':4,'пять':5,
          'one':1,'two':2,'three':3,'four':4,'five':5};
        final n = int.tryParse(relative.group(1)!) ?? words[relative.group(1)!] ?? 0;
        if (n > 0 && n <= 3660) {
          final unit = relative.group(2)!;
          final days = unit.startsWith('недел') || unit.startsWith('week') ? n * 7 : n;
          from = shift(1-days); to = shift(0); known = true;
        }
      } else if (RegExp(r'за\s+сегодня|for\s+today').hasMatch(text)) {
        from = to = shift(0); known = true;
      } else if (RegExp(r'за\s+вчера|for\s+yesterday').hasMatch(text)) {
        from = to = shift(-1); known = true;
      } else {
        final dates = RegExp(r'\d{4}-\d{2}-\d{2}|\d{1,2}\.\d{1,2}\.\d{4}')
            .allMatches(text).map((m) => m.group(0)!).toList();
        DateTime? parseDate(String s) {
          final p = s.contains('.') ? s.split('.').reversed.toList() : s.split('-');
          final y=int.parse(p[0]),m=int.parse(p[1]),d=int.parse(p[2]);
          final date=DateTime(y,m,d);
          return date.year==y && date.month==m && date.day==d ? date : null;
        }
        if (dates.length == 1 || dates.length == 2) {
          from = parseDate(dates.first); to = parseDate(dates.last);
          known = from != null && to != null && !from.isAfter(to);
          if (!known) { from = null; to = null; }
        }
      }
    }
    return ViktorExportIntent(selected:selected,
      format: text.contains('json') ? 'json' : 'csv', from:from,to:to,
      categoryName:categoryName,periodKnown:known);
  }
}
