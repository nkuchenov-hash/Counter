part of '../database_service.dart';

Future<bool>? _categoryHierarchyLocalStage;
final _categoryMetadataLocalStages = <int, Future<void>>{};

/// Optimistic sibling reorder with atomic local capture and background replay.
extension CategoryOrderSyncExtension on DatabaseService {
  /// Optimistic sibling order: sets [order] to 0..n-1 and replaces the sibling list in memory.
  void applyLocalCategorySiblingOrder(
    int? parentId,
    List<CategoryRule> ordered, {
    bool notify = true,
  }) {
    final next = List<CategoryRule>.from(ordered);
    for (var i = 0; i < next.length; i++) {
      next[i].order = i;
    }
    if (parentId == null) {
      _rules = next;
    } else {
      final parent = getCategoryRuleById(parentId);
      if (parent == null) return;
      parent.children = next;
    }
    if (notify) _categoryController.add(List.from(_rules));
  }

  int _nextCategoryOrderAmongSiblings(int? parentId) {
    final sibs = getChildrenOf(parentId);
    var m = -1;
    for (final r in sibs) {
      if (r.id == -1) continue;
      if (r.order > m) m = r.order;
    }
    return m + 1;
  }

  Future<bool> _stageCategoryParentMove(int categoryId, int? destination, {
    int? insertionIndex,
  }) async {
    final owner = _verifiedCategoryMutationOwner();
    final session = _recordsSessionGeneration;
    bool current() => owner != null && session == _recordsSessionGeneration &&
        _verifiedCategoryMutationOwner() == owner;
    if (!_isInitialized || !current() || !_hasAuthenticatedUserId) return false;
    // A previous local write is short and independent of PocketBase. Do not
    // capture a hierarchy against an unaccepted sibling ordering.
    while (_categoryHierarchyLocalStage != null || _categoryOrderLocalStages.isNotEmpty ||
        _categoryMetadataLocalStages.isNotEmpty) {
      await flushCategoryOrderSyncNow();
      if (!current()) return false;
    }
    final node = getCategoryRuleById(categoryId);
    final pbId = _categoryBackendRowIdStrict(node);
    if (node == null || !DatabaseService._isLikelyPocketBaseRowId(pbId ?? '')) return false;
    final oldParent = getParentId(categoryId);
    if (oldParent == destination) return true;
    final parentPbId = _parentCategoryIdStringForApi(destination);
    if (destination != null &&
        (!DatabaseService._isLikelyPocketBaseRowId(parentPbId ?? '') ||
            getRecordIdsInSubtree(categoryId).contains(destination))) return false;
    final oldBefore = getChildrenOf(oldParent);
    final newBefore = getChildrenOf(destination);
    final priorOrders = {for (final row in [...oldBefore, ...newBefore]) row.id: row.order};
    final oldAfter = oldBefore.where((r) => r.id != categoryId).toList();
    final newAfter = List<CategoryRule>.from(newBefore);
    newAfter.insert((insertionIndex ?? newAfter.length).clamp(0, newAfter.length).toInt(), node);
    final changes = [
      for (final group in [oldAfter, newAfter])
        for (var i = 0; i < group.length; i++)
          if (group[i].id != -1)
            (categoryId: group[i].id,
             pocketBaseId: _categoryBackendRowIdStrict(group[i]) ?? '',
             fields: <String, dynamic>{'order': i,
               if (group[i].id == categoryId) 'parent_id': parentPbId ?? ''}),
    ];
    if (changes.any((c) => !DatabaseService._isLikelyPocketBaseRowId(c.pocketBaseId))) return false;
    final release = Completer<bool>();
    _categoryHierarchyLocalStage = release.future;
    // A GET started before the drag cannot overwrite the tentative tree.
    _categoryCatalogReadGeneration++;
    try {
      if (!_moveCategoryInRules(categoryId, destination)) return false;
      applyLocalCategorySiblingOrder(oldParent, oldAfter, notify: false);
      applyLocalCategorySiblingOrder(destination, newAfter, notify: false);
      _categoryController.add(List.from(_rules));
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (!current()) return false;
      await CategoryMutationOutbox.enqueueBatch(prefs, owner!, changes);
      if (current()) {
        if (_optimisticCategoryOwner != owner) {
          _optimisticCategoryEdits.clear();
          _optimisticCategoryOwner = owner;
        }
        for (final change in changes) {
          _optimisticCategoryEdits[change.categoryId] = {
            ...?_optimisticCategoryEdits[change.categoryId], ...change.fields,
          };
        }
        unawaited(offlineSync.refreshPendingCount());
        unawaited(flushPendingCategoryMutations());
      }
      return true;
    } catch (e) {
      // A failed journal write is not a successful move. Restore both groups
      // from the pre-drag snapshot; no remote requests have been made.
      if (current()) {
        _moveCategoryInRules(categoryId, oldParent);
        applyLocalCategorySiblingOrder(destination, newBefore, notify: false);
        applyLocalCategorySiblingOrder(oldParent, oldBefore, notify: false);
        for (final row in [...oldBefore, ...newBefore]) {
          row.order = priorOrders[row.id]!;
        }
        _categoryController.add(List.from(_rules));
      }
      DatabaseService._log('CATEGORY_PARENT_LOCAL: $e');
      unawaited(offlineSync.refreshPendingCount());
      return false;
    } finally {
      if (identical(_categoryHierarchyLocalStage, release.future)) {
        _categoryHierarchyLocalStage = null;
      }
      release.complete(true);
    }
  }

  /// Paint synchronously; persist one complete sibling ordering before any
  /// remote PATCH. Later drags (including undo) coalesce by category revision.
  Future<void> persistCategorySiblingOrder(
    int? parentId,
    List<CategoryRule> ordered, {
    List<CategoryRule>? baselineBeforeReorder,
  }) async {
    final owner = _verifiedCategoryMutationOwner();
    final session = _recordsSessionGeneration;
    bool current() => session == _recordsSessionGeneration &&
        _verifiedCategoryMutationOwner() == owner;
    while (_categoryHierarchyLocalStage != null) {
      await _categoryHierarchyLocalStage;
      if (!current()) return;
    }
    if (!_isInitialized || owner == null || !_hasAuthenticatedUserId ||
        (parentId != null && getCategoryRuleById(parentId) == null)) {
      AppSnack.failed();
      return;
    }
    final before = baselineBeforeReorder ?? getChildrenOf(parentId);
    final snapshot = {for (final row in before) row.id: row.order};
    final liveSiblings = {for (final row in getChildrenOf(parentId)) row.id: row};
    final currentIds = liveSiblings.keys.toSet();
    if (ordered.length != currentIds.length ||
        ordered.map((r) => r.id).toSet().length != currentIds.length ||
        !ordered.every((r) => currentIds.contains(r.id))) {
      AppSnack.failed();
      return;
    }
    final changes = [
      for (var i = 0; i < ordered.length; i++)
        if (ordered[i].id != -1)
          (categoryId: ordered[i].id,
           pocketBaseId: _categoryBackendRowIdStrict(ordered[i]) ?? '',
           fields: <String, dynamic>{'order': i}),
    ];
    if (changes.isEmpty) return;
    final previous = _categoryOrderLocalStages[parentId];
    applyLocalCategorySiblingOrder(parentId, [for (final row in ordered) liveSiblings[row.id]!]);
    final operation = () async {
      final accepted = previous == null ? snapshot : await previous;
      if (!current()) return accepted;
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        if (!current()) return accepted;
        await CategoryMutationOutbox.enqueueBatch(prefs, owner, changes);
        if (current()) {
          if (_optimisticCategoryOwner != owner) {
            _optimisticCategoryEdits.clear();
            _categoryIconCaptureInFlight.clear();
            _optimisticCategoryOwner = owner;
          }
          for (final change in changes) {
            _optimisticCategoryEdits[change.categoryId] = {
              ...?_optimisticCategoryEdits[change.categoryId],
              ...change.fields,
            };
          }
        }
        return {for (final change in changes)
          change.categoryId: change.fields['order'] as int};
      } catch (e) {
        DatabaseService._log('CATEGORY_ORDER_LOCAL: $e');
        return accepted;
      }
    }();
    _categoryOrderLocalStages[parentId] = operation;
    final accepted = await operation;
    if (!current()) return;
    if (identical(_categoryOrderLocalStages[parentId], operation)) {
      _categoryOrderLocalStages.remove(parentId);
      // A failed latest stage restores the most recent durable ordering,
      // never an intermediate drag that also failed local acceptance.
      final siblings = getChildrenOf(parentId);
      if (changes.any((change) =>
          accepted[change.categoryId] != change.fields['order'])) {
        for (final row in siblings) {
          final prior = accepted[row.id];
          if (prior != null) row.order = prior;
        }
        _sortCategoryBranch(_rules);
        _categoryController.add(List.from(_rules));
        AppSnack.failed();
      }
    }
    unawaited(offlineSync.refreshPendingCount());
    if (current()) {
      unawaited(flushPendingCategoryMutations());
    }
  }

  /// Lifecycle flush waits only for local acceptance, never the network.
  Future<void> flushCategoryOrderSyncNow() async {
    while (_categoryHierarchyLocalStage != null || _categoryOrderLocalStages.isNotEmpty ||
        _categoryMetadataLocalStages.isNotEmpty) {
      final hierarchy = _categoryHierarchyLocalStage;
      if (hierarchy != null) await hierarchy;
      if (_categoryOrderLocalStages.isNotEmpty) {
        await Future.wait(_categoryOrderLocalStages.values.toList());
      }
      if (_categoryMetadataLocalStages.isNotEmpty) {
        await Future.wait(_categoryMetadataLocalStages.values.toList());
      }
    }
  }
}
