part of '../database_service.dart';

/// Optimistic sibling reorder with atomic local capture and background replay.
extension CategoryOrderSyncExtension on DatabaseService {
  /// Optimistic sibling order: sets [order] to 0..n-1 and replaces the sibling list in memory.
  void applyLocalCategorySiblingOrder(
    int? parentId,
    List<CategoryRule> ordered,
  ) {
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
    _categoryController.add(List.from(_rules));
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

  /// Bulk PATCH `order` for **every** row (no baseline skip). Used for null-order init and post–parent-move sibling sync.
  Future<void> _persistCategoryOrdersBulkForce(
    List<CategoryRule> ordered, {
    String contextLabel = 'categoryOrderForce',
  }) async {
    if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) return;

    var n = 0;
    try {
      await ensurePocketBaseReady();
      for (final r in ordered) {
        if (r.id == -1) continue;
        final pbId = _categoryBackendRowIdStrict(r);
        if (pbId == null) continue;
        final biz = _categoryStringPkForApi(r);
        final body = _nocoFieldsForPatch(
          _categoryPatchFieldsWithJsonLongText(<String, dynamic>{
            'user_id': _pidForPbFilter,
            if (biz != null && biz.isNotEmpty) 'category_id': biz,
            'order': r.order,
          }),
        );
        await _pb.collection(PbCollections.categories).update(pbId, body: body);
        n++;
      }
    } catch (e, st) {
      DatabaseService._log('$contextLabel: PB order sync exception $e');
      DatabaseService._log(st.toString());
    }
    DatabaseService._log('$contextLabel: PocketBase order ok ($n row(s))');
  }

  /// Paint synchronously; persist one complete sibling ordering before any
  /// remote PATCH. Later drags (including undo) coalesce by category revision.
  Future<void> persistCategorySiblingOrder(
    int? parentId,
    List<CategoryRule> ordered, {
    List<CategoryRule>? baselineBeforeReorder,
  }) async {
    final owner = _verifiedCategoryMutationOwner();
    if (!_isInitialized || owner == null || !_hasAuthenticatedUserId ||
        (parentId != null && getCategoryRuleById(parentId) == null)) {
      AppSnack.failed();
      return;
    }
    final before = baselineBeforeReorder ?? getChildrenOf(parentId);
    final snapshot = {for (final row in before) row.id: row.order};
    final currentIds = getChildrenOf(parentId).map((r) => r.id).toSet();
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
    applyLocalCategorySiblingOrder(parentId, ordered);
    final operation = () async {
      final accepted = previous == null ? snapshot : await previous;
      if (_verifiedCategoryMutationOwner() != owner) return accepted;
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        if (_verifiedCategoryMutationOwner() != owner) return accepted;
        await CategoryMutationOutbox.enqueueBatch(prefs, owner, changes);
        if (_verifiedCategoryMutationOwner() == owner) {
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
    if (_verifiedCategoryMutationOwner() != owner) return;
    if (identical(_categoryOrderLocalStages[parentId], operation)) {
      _categoryOrderLocalStages.remove(parentId);
      // A failed latest stage restores the most recent durable ordering,
      // never an intermediate drag that also failed local acceptance.
      final current = getChildrenOf(parentId);
      if (changes.any((change) =>
          accepted[change.categoryId] != change.fields['order'])) {
        for (final row in current) {
          final prior = accepted[row.id];
          if (prior != null) row.order = prior;
        }
        _sortCategoryBranch(_rules);
        _categoryController.add(List.from(_rules));
        AppSnack.failed();
      }
    }
    await offlineSync.refreshPendingCount();
    if (_verifiedCategoryMutationOwner() == owner) {
      unawaited(flushPendingCategoryMutations());
    }
  }

  /// Lifecycle flush waits only for local acceptance, never the network.
  Future<void> flushCategoryOrderSyncNow() async {
    await Future.wait(_categoryOrderLocalStages.values.toList());
  }
}
