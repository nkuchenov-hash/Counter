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
      final session = _recordsSessionGeneration;
      bool sameSession() =>
          session == _recordsSessionGeneration &&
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
          final ordinary = Map<String, dynamic>.from(delta);
          final iconMutation = ordinary.remove(CategoryMutationOutbox.iconMutationField);
          Map<String, dynamic>? remoteIcon;
          String? iconId;
          if (iconMutation != null) {
            if (iconMutation is! Map || ordinary['icon_key'] is! String ||
                ordinary['icon_filled'] is! bool || iconMutation['id'] is! String) {
              throw const FormatException('Invalid category icon mutation');
            }
            iconId = iconMutation['id'] as String;
            final payload = <String, dynamic>{
              'key': ordinary.remove('icon_key'),
              'filled': ordinary.remove('icon_filled'),
              'baseRevision': iconMutation['baseRevision'],
              'operationId': iconId,
              'ancestors': iconMutation['ancestors'],
              'legacy': iconMutation['legacy'],
            };
            final reply = await _pb.send<Map<String, dynamic>>(
              PbAppApiRoutes.categoryIcon(pbId), method: 'POST', body: payload,
            ).timeout(const Duration(seconds: 10));
            if (!sameSession()) break;
            remoteIcon = _validateRemoteCategoryIcon(reply);
            if (reply['conflict'] == true) {
              // Preserve the displaced intent before acknowledging it.
              await CategoryLocalJournal.archiveConflict(prefs, owner, iconId,
                  payload, remoteIcon);
            }
            await CategoryLocalJournal.putConfirmed(prefs, owner, pbId, remoteIcon);
            if (!sameSession()) break;
          }
          if (ordinary.isNotEmpty) {
            final fields = _categoryPatchFieldsWithJsonLongText(<String, dynamic>{
              'user_id': _pidForPbFilter,
              if (biz != null && biz.isNotEmpty) 'category_id': biz,
              ...ordinary,
            });
            final response = await _pb.collection(PbCollections.categories)
                .update(pbId, body: _nocoFieldsForPatch(fields))
                .timeout(const Duration(seconds: 10));
            if (!sameSession()) break;
            if (response.id != pbId || !_isOwnedCategoryCacheRow(response.data, _categoryCacheOwnerAliases()) ||
                (ordinary.containsKey('parent_id') &&
                  (normalizeLinkScalar(response.data['parent_id'])?.toString() ?? '') !=
                  (ordinary['parent_id']?.toString() ?? '')) ||
                (ordinary.containsKey('order') && response.data['order'] != ordinary['order'])) {
              reportFailure('category_ack_identity_or_order_mismatch');
              continue;
            }
            if (!await _cacheCategoryAcknowledgement(response, ordinary, sameSession)) {
              reportFailure('category_ack_cache_unavailable');
              break;
            }
          }
          if (!sameSession()) break;
          final acknowledged = await CategoryMutationOutbox.acknowledge(
            prefs,
            owner,
            categoryId: categoryId,
            revision: (entry['revision'] as num).toInt(),
            captureToken: entry['captureToken'] as String?,
            requireCaptureToken: true,
          );
          if (!sameSession()) break;
          final optimistic = _optimisticCategoryEdits[categoryId];
          if (remoteIcon != null) {
            final pending = optimistic?[CategoryMutationOutbox.iconMutationField];
            final stillSameIcon = pending is Map && pending['id'] == iconId;
            final current = getCategoryRuleByBackendRowId(pbId);
            if (current != null) {
              _applyConfirmedCategoryIcon(current, remoteIcon,
                  keepOptimistic: !acknowledged || (pending != null && !stillSameIcon));
            }
            if (acknowledged && stillSameIcon && optimistic != null) {
              optimistic.remove(CategoryMutationOutbox.iconMutationField);
              optimistic.remove('icon_key');
              optimistic.remove('icon_filled');
            }
          }
          if (acknowledged && optimistic != null &&
              optimistic.length == ordinary.length &&
              ordinary.entries.every((e) => optimistic[e.key] == e.value)) {
            _optimisticCategoryEdits.remove(categoryId);
          } else if (optimistic?.isEmpty == true) {
            _optimisticCategoryEdits.remove(categoryId);
          }
          if (remoteIcon != null) {
            _categoryController.add(List<CategoryRule>.from(_rules));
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
