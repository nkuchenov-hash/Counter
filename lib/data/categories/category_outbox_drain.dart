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

  bool _categoryJsonEquals(dynamic a, dynamic b) {
    if (a is Map && b is Map) {
      return a.length == b.length && a.entries.every((e) =>
          b.containsKey(e.key) && _categoryJsonEquals(e.value, b[e.key]));
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_categoryJsonEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  bool _categoryReceiptMatchesDelta(RecordModel response, Map<String, dynamic> delta) {
    for (final entry in delta.entries) {
      final value = response.data[entry.key];
      final expected = entry.value;
      switch (entry.key) {
        case 'parent_id':
          if ((normalizeLinkScalar(value)?.toString() ?? '') != (expected?.toString() ?? '')) return false;
          break;
        case 'default_plan_time':
          if (sanitizeDefaultPlanTime(value) != sanitizeDefaultPlanTime(expected) ||
              !response.data.containsKey(entry.key)) return false;
          break;
        case 'default_plan_timezone':
          if (sanitizeCategoryPlanTimezoneRule(value) != sanitizeCategoryPlanTimezoneRule(expected) ||
              !response.data.containsKey(entry.key)) return false;
          break;
        case 'localized_names':
        case 'keywords':
          dynamic actual = value;
          if (actual is String) {
            try { actual = jsonDecode(actual); } catch (_) { return false; }
          }
          if (!_categoryJsonEquals(actual, expected)) return false;
          break;
        case 'color_value':
        case 'icon_code_point':
          if ((value ?? 0) != (expected ?? 0) || !response.data.containsKey(entry.key)) return false;
          break;
        default:
          if (!_categoryJsonEquals(value, expected)) return false;
      }
    }
    return true;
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
                !_categoryReceiptMatchesDelta(response, ordinary)) {
              reportFailure('category_ack_identity_or_fields_mismatch');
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
              _categoryJsonEquals(optimistic, ordinary)) {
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
