import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'category_local_journal.dart';
import 'package:uuid/uuid.dart';

/// Durable per-user category PATCH journal. Newer revisions survive an older
/// in-flight server response, while edits to the same category coalesce.
abstract final class CategoryMutationOutbox {
  // Internal metadata is never passed through the old collection PATCH.
  static const iconMutationField = '__lifeos_category_icon_mutation';
  static const _prefix = 'category_mutation_outbox_v1_';
  static Future<void> _barrier = Future<void>.value();

  /// Keep the existing per-profile journal key, but only when it belongs to
  /// the exact authenticated row. A profile business UUID is not its PB ID.
  /// Never reinterpret an unverified legacy key as the current user's queue.
  static String? resolveOwnerKey({
    required String? profileId,
    required String? authRecordId,
    required String? authBusinessId,
  }) {
    final auth = (authRecordId ?? '').trim();
    if (auth.isEmpty) return null;
    final profile = (profileId ?? '').trim();
    if (profile.isEmpty || profile == auth) return auth;
    final business = (authBusinessId ?? '').trim();
    return business.isNotEmpty && profile == business ? profile : null;
  }

  static String _key(String owner) {
    final scoped = owner.trim();
    if (scoped.isEmpty) {
      throw StateError('Cannot save a category edit without a profile');
    }
    return '$_prefix$scoped';
  }

  static List<Map<String, dynamic>> _decode(String? raw) {
    if (raw == null) return [];
    final data = jsonDecode(raw);
    if (data is! List || data.any((item) => item is! Map ||
        item['categoryId'] is! int || item['revision'] is! int ||
        (item['revision'] as int) < 1 || item['fields'] is! Map)) {
      throw const FormatException('Invalid category outbox journal');
    }
    return [for (final row in data) Map<String, dynamic>.from(row as Map)];
  }

  static Future<T> _serialize<T>(Future<T> Function() action) {
    final next = _barrier.then((_) => action());
    _barrier = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  static Future<List<Map<String, dynamic>>> load(
      SharedPreferences prefs, String owner) async {
    await _barrier;
    final key = _key(owner);
    if (kIsWeb) {
      return CategoryLocalJournal.webQueue(owner, prefs.getString(key),
          (raw, _) async => _decode(raw));
    }
    return _decode(prefs.getString(key));
  }

  static Future<T> _mutate<T>(SharedPreferences prefs, String owner,
      Future<T> Function(List<Map<String, dynamic>> rows,
          Future<void> Function() save) action) => _serialize(() async {
    final key = _key(owner);
    if (kIsWeb) {
      return CategoryLocalJournal.webQueue(owner, prefs.getString(key),
          (raw, write) {
        final rows = _decode(raw);
        return action(rows, () => write(jsonEncode(rows)));
      });
    }
    final rows = _decode(prefs.getString(key));
    return action(rows, () async {
      if (!await prefs.setString(key, jsonEncode(rows))) {
        throw StateError('Failed to save category mutation locally');
      }
    });
  });

  static Future<void> enqueue(
    SharedPreferences prefs,
    String owner, {
    required int categoryId,
    required String pocketBaseId,
    required Map<String, dynamic> fields,
  }) => enqueueBatch(prefs, owner, [
    (categoryId: categoryId, pocketBaseId: pocketBaseId, fields: fields),
  ]);

  /// Capture all rows of one reorder with one serialized journal write.
  static Future<void> enqueueBatch(
    SharedPreferences prefs,
    String owner,
    List<({int categoryId, String pocketBaseId, Map<String, dynamic> fields})> changes,
  ) => _mutate(prefs, owner, (rows, save) async {
    if (changes.isEmpty) return;
    final seen = <int>{};
    for (final change in changes) {
      if (!seen.add(change.categoryId)) {
        throw StateError('Duplicate category in a mutation batch');
      }
      final i = rows.indexWhere((row) => row['categoryId'] == change.categoryId);
      final old = i < 0 ? <String, dynamic>{} : rows[i];
      final previous = old['fields'] is Map
          ? Map<String, dynamic>.from(old['fields'] as Map)
          : <String, dynamic>{};
      final revision = ((old['revision'] as num?)?.toInt() ?? 0) + 1;
      final delta = Map<String, dynamic>.from(change.fields);
      final previousIcon = previous[iconMutationField];
      final nextIcon = delta[iconMutationField];
      if (nextIcon is Map && previousIcon is Map) {
        // A legacy import may never overwrite a pending explicit edit from
        // another tab. Explicit rapid edits may supersede their own in-flight
        // predecessor, even if its acknowledgement has not yet arrived.
        if (nextIcon['legacy'] == true) {
          delta.remove(iconMutationField);
          delta.remove('icon_key');
          delta.remove('icon_filled');
        } else {
          delta[iconMutationField] = {
            ...nextIcon,
            'ancestors': <String>{
              for (final id in (nextIcon['ancestors'] as List? ?? const []))
                if (id is String) id,
              for (final id in (previousIcon['ancestors'] as List? ?? const []))
                if (id is String) id,
              if (previousIcon['id'] is String) previousIcon['id'] as String,
            }.toList(),
          };
        }
      }
      final value = <String, dynamic>{
        'categoryId': change.categoryId,
        'pocketBaseId': change.pocketBaseId.isNotEmpty
            ? change.pocketBaseId : (old['pocketBaseId'] ?? ''),
        'fields': <String, dynamic>{...previous, ...delta},
        'revision': revision,
        'captureToken': const Uuid().v4(),
      };
      if (i < 0) {
        rows.add(value);
      } else {
        rows[i] = value;
      }
    }
    await save();
  });

  static Future<bool> acknowledge(
    SharedPreferences prefs,
    String owner, {
    required int categoryId,
    required int revision,
    String? captureToken,
    bool requireCaptureToken = false,
  }) => _mutate(prefs, owner, (rows, save) async {
    final count = rows.length;
    rows.removeWhere((row) =>
      row['categoryId'] == categoryId && row['revision'] == revision &&
      (!requireCaptureToken || row['captureToken'] == captureToken));
    if (rows.length == count) return false;
    await save();
    return true;
  });
}
