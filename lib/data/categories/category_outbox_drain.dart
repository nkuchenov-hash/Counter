part of '../database_service.dart';

extension CategoryOutboxDrainExtension on DatabaseService {
  String? _verifiedCategoryMutationOwner() {
    final record = _pocketBase?.authStore.record;
    return CategoryMutationOutbox.resolveOwnerKey(
      profileId: currentProfileId,
      authRecordId: record?.id,
      authBusinessId: record?.data['user_id']?.toString(),
    );
  }

  /// Retry happens through the existing SyncManager boot/reconnect drain.
  /// This function has no user-facing network error reporting.
  Future<void> flushPendingCategoryMutations() async {
    if (_categoryMutationFlushInFlight ||
        offlineSync.isOffline ||
        offlineSync.authPaused)
      return;
    _categoryMutationFlushInFlight = true;
    try {
      final owner = _verifiedCategoryMutationOwner();
      if (owner == null || !_isInitialized || !_pb.authStore.isValid) return;
      final authId = _pb.authStore.record!.id;
      final token = _pb.authStore.token;
      bool sameSession() =>
          _pb.authStore.isValid &&
          _pb.authStore.token == token &&
          _pb.authStore.record?.id == authId &&
          _verifiedCategoryMutationOwner() == owner;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final pending = await CategoryMutationOutbox.load(prefs, owner);
      for (final entry in pending) {
        if (offlineSync.isOffline ||
            offlineSync.authPaused ||
            _pbHttpBackoffActive ||
            !sameSession())
          break;
        final categoryId = (entry['categoryId'] as num).toInt();
        var pbId = (entry['pocketBaseId'] ?? '').toString();
        if (pbId.isEmpty) {
          // Defer missing row resolution to online sync, never the editor.
          try {
            await ensurePocketBaseReady();
            if (!sameSession()) break;
            await _loadRulesFromNoco();
            if (!sameSession()) break;
            pbId =
                _categoryBackendRowIdStrict(getCategoryRuleById(categoryId)) ??
                '';
          } catch (_) {}
          if (pbId.isEmpty) break;
        }
        final delta = Map<String, dynamic>.from(entry['fields'] as Map);
        final category = getCategoryRuleById(categoryId);
        final biz = category == null ? null : _categoryStringPkForApi(category);
        try {
          await ensurePocketBaseReady();
          if (!sameSession() || offlineSync.authPaused || _pbHttpBackoffActive)
            break;
          final fields = _categoryPatchFieldsWithJsonLongText(<String, dynamic>{
            'user_id': _pidForPbFilter,
            if (biz != null && biz.isNotEmpty) 'category_id': biz,
            ...delta,
          });
          await _pb
              .collection(PbCollections.categories)
              .update(pbId, body: _nocoFieldsForPatch(fields))
              .timeout(const Duration(seconds: 10));
          if (!sameSession()) break;
          final acknowledged = await CategoryMutationOutbox.acknowledge(
            prefs,
            owner,
            categoryId: categoryId,
            revision: (entry['revision'] as num).toInt(),
          );
          if (!sameSession()) break;
          if (acknowledged) {
            final optimistic = _optimisticCategoryEdits[categoryId];
            // Never clear a local overlay if another color/name change
            // occurred while this exact revision was in flight.
            if (optimistic != null &&
                optimistic.length == delta.length &&
                delta.entries.every((e) => optimistic[e.key] == e.value)) {
              _optimisticCategoryEdits.remove(categoryId);
            }
          }
        } catch (_) {
          // Offline, rejected connection, or expired auth: retain the exact
          // journal entry; never roll back a user's visible local edit.
          break;
        }
      }
      await offlineSync.refreshPendingCount();
    } finally {
      _categoryMutationFlushInFlight = false;
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
    }
  }
}
