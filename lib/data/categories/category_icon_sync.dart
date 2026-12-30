part of '../database_service.dart';

extension CategoryIconSyncExtension on DatabaseService {
  /// Only the currently verified profile may enqueue account-visible icons.
  String? get categoryIconOwner => _verifiedCategoryMutationOwner();

  CategoryRule? currentIconCategory(CategoryRule category) {
    final rowId = category.backendRowId;
    if (rowId != null && rowId.isNotEmpty) {
      return getCategoryRuleByBackendRowId(rowId);
    }
    final current = getCategoryRuleById(category.id);
    return current != null && current.categoryKey == category.categoryKey
        ? current
        : null;
  }

  /// Durable local capture, never waits for the server. Legacy preferences
  /// are only proposed for categories with no confirmed/optimistic stable icon.
  Future<void> stageCategoryIcon(
    CategoryRule category,
    String key,
    bool filled, {
    bool legacyImport = false,
  }) async {
    final existing = currentIconCategory(category);
    final owner = _verifiedCategoryMutationOwner();
    if (owner == null || existing == null || existing.isArchived) {
      throw StateError('Category icon cannot be captured for this profile');
    }
    final authId = _pocketBase?.authStore.record?.id;
    bool sameOwner() =>
        _pocketBase?.authStore.record?.id == authId &&
        _verifiedCategoryMutationOwner() == owner;
    if (legacyImport &&
        (existing.iconRevision != 0 ||
            (existing.iconKey?.isNotEmpty ?? false) ||
            existing.backendRowId == null ||
            existing.backendRowId!.isEmpty)) {
      return;
    }
    if (!RegExp(r'^[A-Za-z0-9_-]{1,160}$').hasMatch(key)) {
      throw ArgumentError.value(key, 'category icon key');
    }
    final id = const Uuid().v4();
    final beforeKey = existing.iconKey;
    final beforeFilled = existing.iconFilled;
    final rowId = _categoryBackendRowIdStrict(existing) ?? '';
    final delta = <String, dynamic>{
      'icon_key': key,
      'icon_filled': filled,
      CategoryMutationOutbox.iconMutationField: <String, dynamic>{
        'id': id,
        'baseRevision': existing.iconRevision,
        'ancestors': <String>[],
        'legacy': legacyImport,
      },
    };
    if (_optimisticCategoryOwner != owner) {
      _optimisticCategoryEdits.clear();
      _categoryIconCaptureInFlight.clear();
      _optimisticCategoryOwner = owner;
    }
    final prior = Map<String, dynamic>.from(
      _optimisticCategoryEdits[existing.id] ?? const {},
    );
    final priorIcon = prior[CategoryMutationOutbox.iconMutationField];
    if (!legacyImport && priorIcon is Map && priorIcon['id'] is String) {
      (delta[CategoryMutationOutbox.iconMutationField] as Map)['ancestors'] = [
        priorIcon['id'],
      ];
    }
    // A real user edit paints immediately. A background legacy migration
    // must not replace a newer visible or pending selection.
    if (!legacyImport) {
      _categoryIconCaptureInFlight[existing.id] = id;
      _optimisticCategoryEdits[existing.id] = {...prior, ...delta};
      _applyOptimisticCategoryFields(existing, delta);
      _categoryController.add(List<CategoryRule>.from(_rules));
    }
    var captured = false;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (!sameOwner()) throw StateError('Category icon owner changed');
      await CategoryMutationOutbox.enqueue(
        prefs,
        owner,
        categoryId: existing.id,
        pocketBaseId: rowId,
        fields: delta,
      );
      captured = true;
      if (!sameOwner()) return;
      if (legacyImport) {
        final queued = await CategoryMutationOutbox.load(prefs, owner);
        if (!sameOwner()) return;
        Map<String, dynamic>? row;
        for (final entry in queued) {
          if (entry['categoryId'] == existing.id) {
            row = entry;
            break;
          }
        }
        final current = currentIconCategory(category);
        if (row != null &&
            current != null &&
            current.iconRevision == 0 &&
            !(current.iconKey?.isNotEmpty ?? false)) {
          final fields = Map<String, dynamic>.from(row['fields'] as Map);
          _optimisticCategoryEdits[current.id] = {
            ...?_optimisticCategoryEdits[current.id],
            ...fields,
          };
          _applyOptimisticCategoryFields(current, fields);
          _categoryController.add(List<CategoryRule>.from(_rules));
        }
      }
      await offlineSync.refreshPendingCount();
      if (sameOwner()) unawaited(flushPendingCategoryMutations());
    } catch (e) {
      if (captured) {
        DatabaseService._log('CATEGORY_ICON_AFTER_CAPTURE: $e');
        if (sameOwner()) unawaited(flushPendingCategoryMutations());
        return;
      }
      // If durable capture itself failed, restore only this exact optimistic
      // icon. Never undo a subsequent user's choice or another field edit.
      if (!legacyImport && sameOwner()) {
        final current = currentIconCategory(category);
        final overlay = _optimisticCategoryEdits[existing.id];
        final pending = overlay?[CategoryMutationOutbox.iconMutationField];
        if (current != null && pending is Map && pending['id'] == id) {
          current.iconKey = beforeKey;
          current.iconFilled = beforeFilled;
          final restored = Map<String, dynamic>.from(overlay!);
          for (final field in [
            'icon_key',
            'icon_filled',
            CategoryMutationOutbox.iconMutationField,
          ]) {
            if (prior.containsKey(field)) {
              restored[field] = prior[field];
            } else {
              restored.remove(field);
            }
          }
          if (restored.isEmpty) {
            _optimisticCategoryEdits.remove(existing.id);
          } else {
            _optimisticCategoryEdits[existing.id] = restored;
          }
          _categoryController.add(List<CategoryRule>.from(_rules));
        }
      }
      rethrow;
    } finally {
      if (_categoryIconCaptureInFlight[existing.id] == id) {
        _categoryIconCaptureInFlight.remove(existing.id);
      }
    }
  }

  void _applyConfirmedCategoryIcon(
    CategoryRule rule,
    Map<String, dynamic> state, {
    bool keepOptimistic = false,
  }) {
    final revision = (state['revision'] as num).toInt();
    if (revision < rule.iconRevision) return;
    rule.iconRevision = revision;
    rule.iconOperationId = state['operationId'] as String;
    if (!keepOptimistic) {
      final key = state['key'] as String;
      rule.iconKey = key.isEmpty ? null : key;
      rule.iconFilled = state['filled'] as bool;
    }
  }

  Map<String, dynamic> _validateRemoteCategoryIcon(Map<String, dynamic> reply) {
    final revision = reply['revision'];
    if (reply['key'] is! String ||
        reply['filled'] is! bool ||
        revision is! num ||
        revision < 0 ||
        revision != revision.truncate() ||
        reply['operationId'] is! String ||
        reply['applied'] is! bool ||
        reply['conflict'] is! bool ||
        reply['applied'] == reply['conflict']) {
      throw const FormatException('Invalid category icon acknowledgement');
    }
    return {
      'key': reply['key'],
      'filled': reply['filled'],
      'revision': revision.toInt(),
      'operationId': reply['operationId'],
    };
  }
}
