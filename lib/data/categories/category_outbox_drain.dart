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
  /// Failed mutations remain durable, while independent category edits can
  /// still be sent after a row-specific rejection.
  Future<void> flushPendingCategoryMutations() async {
    if (offlineSync.isOffline || offlineSync.authPaused) return;
    if (_categoryMutationFlushInFlight) {
      _categoryMutationFlushRequested = true;
      return;
    }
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
      if (!sameSession() || pending.isEmpty) return;
      if (offlineSync.pendingCount == 0) await offlineSync.refreshPendingCount();
      if (!sameSession()) return;
      bool attemptedMissingRowRefresh = false;
      void reportFailure(String code) {
        if (sameSession() && offlineSync.lastError != code) {
          offlineSync.setLastError(code);
        }
      }
      for (final entry in pending) {
        if (offlineSync.isOffline ||
            offlineSync.authPaused ||
            _recordOutboxBackoffActive ||
            !sameSession())
          break;
        final categoryId = (entry['categoryId'] as num).toInt();
        var pbId = (entry['pocketBaseId'] ?? '').toString();
        if (pbId.isEmpty) {
          // Defer missing row resolution to online sync, never the editor.
          try {
            // One catalog refresh per pass, not one full read per queued row.
            if (!attemptedMissingRowRefresh) {
              attemptedMissingRowRefresh = true;
              await ensurePocketBaseReady(verifyReachability: false);
              if (!sameSession()) break;
              await _loadRulesFromNoco(verifyReachability: false);
            }
            if (!sameSession()) break;
            pbId =
                _categoryBackendRowIdStrict(getCategoryRuleById(categoryId)) ??
                '';
          } catch (_) {
            reportFailure('category_row_unresolved');
            break;
          }
          if (pbId.isEmpty) {
            reportFailure('category_row_unresolved');
            continue;
          }
        }
        final delta = Map<String, dynamic>.from(entry['fields'] as Map);
        final category = getCategoryRuleById(categoryId);
        final biz = category == null ? null : _categoryStringPkForApi(category);
        try {
          await ensurePocketBaseReady(verifyReachability: false);
          if (!sameSession() || offlineSync.authPaused || _recordOutboxBackoffActive)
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
        } on ClientException catch (e) {
          if (!sameSession()) break;
          // Never acknowledge a rejected edit. Validation/deleted-row conflicts
          // concern this row, not unrelated categories. Global failures still
          // stop the pass and use the existing bounded SyncManager retry.
          final code = e.statusCode;
          if (code == 401 || code == 403) {
            offlineSync.setAuthPaused(true, message: 'HTTP $code');
            break;
          }
          reportFailure('category_update_failed_$code');
          if (code == 400 || code == 404 || code == 409 || code == 422) {
            continue;
          }
          break;
        } catch (_) {
          reportFailure('category_update_unavailable');
          break;
        }
      }
      await offlineSync.refreshPendingCount();
    } finally {
      _categoryMutationFlushInFlight = false;
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
      if (_categoryMutationFlushRequested) {
        _categoryMutationFlushRequested = false;
        unawaited(flushPendingCategoryMutations());
      }
    }
  }
}
