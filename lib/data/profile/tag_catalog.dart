part of '../database_service.dart';

extension TagCatalogExtension on DatabaseService {
  String? get _activeTagCatalogOwner {
    final id = _pocketBase?.authStore.record?.id.trim() ?? '';
    return id.isEmpty ? null : id;
  }

  bool _isCurrentTagMutationOwner(String? owner) => owner != null &&
      _activeTagCatalogOwner == owner && _tagCatalogOwner == owner &&
      _pb.authStore.isValid;

  bool get tagCatalogKnown => _activeTagCatalogOwner != null &&
      _tagCatalogOwner == _activeTagCatalogOwner && _tagCatalogKnown;

  List<Tag> get cachedUserTagsCatalog => _activeTagCatalogOwner != null &&
      _tagCatalogOwner == _activeTagCatalogOwner
      ? List.unmodifiable(_userTagsCatalogCache) : const <Tag>[];

  List<Tag> cachedTagsForScope(TagCatalogScope scope) =>
      cachedUserTagsCatalog.where(scope.matchesTag).toList();

  Stream<void> get tagsCatalogUpdated => _tagsCatalogRefreshController.stream;

  String _tagCatalogStorageKey(String owner) =>
      'tag_catalog_v1_${kPocketBaseUrl}_$owner';

  void _emitTagCatalogChanged() {
    if (!_tagsCatalogRefreshController.isClosed) {
      _tagsCatalogRefreshController.add(null);
    }
  }

  void _resetTagCatalog() {
    _userTagsCatalogCache = [];
    _tagCatalogOwner = null;
    _tagCatalogKnown = false;
    _tagCatalogRevision++;
    _tagCatalogRefreshInFlight = null;
    _emitTagCatalogChanged();
  }

  void _alignTagCatalogOwner() {
    final owner = _activeTagCatalogOwner;
    if (_tagCatalogOwner != owner) {
      _resetTagCatalog();
      _tagCatalogOwner = owner;
    }
  }

  Future<void> restoreTagCatalogFromLocalCacheAtBoot() async {
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (owner == null || _tagCatalogKnown) return;
    final revision = _tagCatalogRevision;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_tagCatalogStorageKey(owner));
      if (raw == null) return;
      final rows = jsonDecode(raw) as List;
      final tags = rows.map((row) =>
          Tag.fromPocketJson(Map<String, dynamic>.from(row as Map))).toList();
      if (tags.any((tag) => (tag.pbRecordId ?? '').length != 15)) return;
      if (_activeTagCatalogOwner != owner ||
          _tagCatalogRevision != revision || _tagCatalogKnown) return;
      _userTagsCatalogCache = List.unmodifiable(tags);
      _tagCatalogKnown = true;
      _emitTagCatalogChanged();
    } catch (e) {
      DatabaseService._log('TAG_CACHE_RESTORE: $e');
    }
  }

  String _tagSnapshotJson(List<Tag> tags) => jsonEncode([
      for (final tag in tags)
        {
          'id': tag.pbRecordId, 'tag_id': tag.tagId, 'name': tag.name,
          'color': tag.color, 'icon': tag.icon, 'sort_order': tag.sortOrder,
          'domain': tag.domain,
          'default_plan_duration_minutes': tag.defaultPlanDurationMinutes,
        },
    ]);

  Future<void> _persistTagCatalog() async {
    final owner = _activeTagCatalogOwner;
    if (owner == null || !tagCatalogKnown) return;
    final revision = _tagCatalogRevision;
    final snapshot = _tagSnapshotJson(_userTagsCatalogCache);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_tagCatalogRevision != revision ||
          _activeTagCatalogOwner != owner) return;
      await prefs.setString(_tagCatalogStorageKey(owner), snapshot);
    } catch (e) {
      DatabaseService._log('TAG_CACHE_PERSIST: $e');
    }
  }

  void notifyTagsCatalogChanged() {
    _tagCatalogRevision++;
    _emitTagCatalogChanged();
    unawaited(_persistTagCatalog());
    syncEmbeddedPlanTagsFromCatalog();
  }

  Future<List<Map<String, dynamic>>> _fetchTagRowsStrict() async {
    final owner = _activeTagCatalogOwner;
    if (owner == null) {
      throw StateError('Tag catalog requires an authenticated profile');
    }
    await ensurePocketBaseReady(verifyReachability: false);
    if (_activeTagCatalogOwner != owner || !_pb.authStore.isValid) {
      throw StateError('Tag catalog session changed');
    }
    if (_pbHttpBackoffActive) {
      throw StateError('Tag catalog refresh deferred during network backoff');
    }
    final ownerFilter = _pocketBaseOwnerFilterClauseForRecords();
    if (ownerFilter == null || ownerFilter.isEmpty) {
      throw StateError('Tag catalog owner unavailable');
    }
    final list = await _pb.collection(PbCollections.tags)
        .getFullList(filter: ownerFilter).timeout(const Duration(seconds: 25));
    if (_activeTagCatalogOwner != owner || !_pb.authStore.isValid) {
      throw StateError('Tag catalog session changed');
    }
    return [
      for (final r in list)
        {...r.data, 'id': r.id, '_pb_record_id': r.id},
    ];
  }

  /// Compatibility raw API. Errors never enter the canonical cache.
  Future<List<Map<String, dynamic>>> fetchTags() async {
    try {
      return await _fetchTagRowsStrict();
    } catch (e) {
      _maybeOpenPbCircuitFromListFailure(e, 'fetchTags');
      return [];
    }
  }

  Future<void> refreshTagCatalog() {
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (owner == null || !_isInitialized) return Future.value();
    final active = _tagCatalogRefreshInFlight;
    if (active != null) return active;
    final revision = _tagCatalogRevision;
    late final Future<void> run;
    run = (() async {
      try {
        final rows = await _fetchTagRowsStrict();
        final tags = rows.map(Tag.fromPocketJson).toList();
        if (tags.any((t) => (t.pbRecordId ?? '').length != 15)) {
          throw StateError('Invalid tag catalog relation id');
        }
        tags.sort((a, b) {
          final c = a.sortOrder.compareTo(b.sortOrder);
          return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        if (_activeTagCatalogOwner != owner ||
            _tagCatalogRevision != revision) return;
        // A passive empty read is not deletion evidence: PocketBase can
        // return HTTP 200 with no rows when ownership rules have changed.
        if (tags.isEmpty && _userTagsCatalogCache.isNotEmpty) return;
        final changed = !_tagCatalogKnown ||
            _tagSnapshotJson(_userTagsCatalogCache) != _tagSnapshotJson(tags);
        _userTagsCatalogCache = List.unmodifiable(tags);
        _tagCatalogKnown = true;
        if (changed) notifyTagsCatalogChanged();
      } catch (e) {
        if (_activeTagCatalogOwner != owner) return;
        _maybeOpenPbCircuitFromListFailure(e, 'fetchTags');
        DatabaseService._log('TAGS_FETCH: $e');
      }
    })().whenComplete(() {
      if (identical(_tagCatalogRefreshInFlight, run)) {
        _tagCatalogRefreshInFlight = null;
      }
    });
    _tagCatalogRefreshInFlight = run;
    return run;
  }

  Future<List<Tag>> fetchTagsForCurrentUser({
    TagCatalogScope scope = TagCatalogScope.plan,
  }) async {
    if (!tagCatalogKnown) await refreshTagCatalog();
    return cachedTagsForScope(scope);
  }

  /// Writes `sort_order` 0…n-1 for [ordered] (PocketBase **tags** rows). Concurrent PATCH per row.
  Future<bool> persistTagsSortOrderForCurrentUser(List<Tag> ordered) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (ordered.isEmpty) return true;
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (!_isCurrentTagMutationOwner(owner)) return false;
    try {
      await ensurePocketBaseReady();
      if (!_isCurrentTagMutationOwner(owner)) return false;
      final jobs = <Future<dynamic>>[];
      for (var i = 0; i < ordered.length; i++) {
        final rid = ordered[i].pbRecordId?.trim() ?? '';
        if (rid.isEmpty) continue;
        jobs.add(
          _pb
              .collection(PbCollections.tags)
              .update(
                rid,
                body: <String, dynamic>{
                  'user_id': owner,
                  'sort_order': i,
                },
              ),
        );
      }
      if (jobs.isEmpty) return false;
      await Future.wait(jobs);
      if (!_isCurrentTagMutationOwner(owner)) return false;
      final next = <Tag>[
        for (var i = 0; i < ordered.length; i++)
          ordered[i].copyWith(sortOrder: i),
      ];
      final reorderedIds = next.map((tag) => tag.pbRecordId).toSet();
      _userTagsCatalogCache = List.unmodifiable([
        ..._userTagsCatalogCache.where((tag) => !reorderedIds.contains(tag.pbRecordId)),
        ...next,
      ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)));
      notifyTagsCatalogChanged();
      return true;
    } catch (e, st) {
      DatabaseService._log('TAG_SORT_PERSIST: $e');
      DatabaseService._log(st.toString());
      return false;
    }
  }

  /// POST one tag row: `user_id`, `tag_id` (business), `name`, optional `color` / `icon` (@DATA_MAP `tags`).
  Future<Tag?> createTagForCurrentUser({
    required String name,
    required String colorHex,
    required String iconKey,
    String domain = 'plan',
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return null;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final dom = domain.trim().toLowerCase() == 'list' ? 'list' : 'plan';
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (!_isCurrentTagMutationOwner(owner)) return null;
    try {
      // Allocate the next business ID only from a fresh server read.
      final rows = await _fetchTagRowsStrict();
      if (!_isCurrentTagMutationOwner(owner)) return null;
      final scope = dom == 'list' ? TagCatalogScope.list : TagCatalogScope.plan;
      final existing = rows.map(Tag.fromPocketJson).where(scope.matchesTag);
      var nextBiz = 1;
      var nextOrder = 0;
      for (final t in existing) {
        if (t.tagId >= nextBiz) nextBiz = t.tagId + 1;
        if (t.sortOrder >= nextOrder) nextOrder = t.sortOrder + 1;
      }
      final created = await _pb
          .collection(PbCollections.tags)
          .create(
            body: <String, dynamic>{
              'tag_id': nextBiz,
              'user_id': owner,
              'name': trimmed,
              'color': colorHex,
              'icon': iconKey,
              'sort_order': nextOrder,
              'domain': dom,
            },
          );
      if (!_isCurrentTagMutationOwner(owner)) return null;
      final tag = Tag.fromPocketJson(<String, dynamic>{
        ...created.data,
        'id': created.id,
      });
      _userTagsCatalogCache = [..._userTagsCatalogCache, tag];
      notifyTagsCatalogChanged();
      return tag;
    } catch (e, st) {
      DatabaseService._log('CREATE_TAG: $e');
      DatabaseService._log(st.toString());
      return null;
    }
  }

  /// PocketBase **tags** collection row id.
  Future<bool> deleteTagByPocketRecordId(String pocketRecordId) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) {
      return false;
    }
    final id = pocketRecordId.trim();
    if (id.isEmpty) return false;
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (!_isCurrentTagMutationOwner(owner)) return false;
    try {
      await _pb.collection(PbCollections.tags).delete(id);
      if (!_isCurrentTagMutationOwner(owner)) return false;
      _userTagsCatalogCache = _userTagsCatalogCache
          .where((t) => t.pbRecordId != id)
          .toList();
      notifyTagsCatalogChanged();
      return true;
    } catch (e, st) {
      DatabaseService._log('DELETE_TAG_PB: $e');
      DatabaseService._log(st.toString());
      return false;
    }
  }

  /// Update one **tags** row on PocketBase.
  Future<bool> patchTagForCurrentUser({
    required String pocketRecordId,
    required String name,
    required String colorHex,
    required String iconKey,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final rid = pocketRecordId.trim();
    if (rid.isEmpty) return false;
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (!_isCurrentTagMutationOwner(owner)) return false;
    try {
      await _pb
          .collection(PbCollections.tags)
          .update(
            rid,
            body: <String, dynamic>{
              'user_id': owner,
              'name': trimmed,
              'color': colorHex,
              'icon': iconKey,
            },
          );
      if (!_isCurrentTagMutationOwner(owner)) return false;
      _userTagsCatalogCache = [
        for (final t in _userTagsCatalogCache)
          if (t.pbRecordId == rid)
            t.copyWith(name: trimmed, color: colorHex, icon: iconKey)
          else
            t,
      ];
      notifyTagsCatalogChanged();
      return true;
    } catch (e, st) {
      DatabaseService._log('TAG_PATCH: $e');
      DatabaseService._log(st.toString());
      return false;
    }
  }

  /// PATCH `tags.default_plan_duration_minutes` for the current user.
  /// Returns `null` on success, or a [dictionary] error key on failure.
  Future<String?> patchTagDefaultPlanDurationForCurrentUser({
    required String pocketRecordId,
    int? durationMinutes,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) {
      return 'toast_error';
    }
    final rid = pocketRecordId.trim();
    if (rid.isEmpty) return 'toast_error';
    _alignTagCatalogOwner();
    final owner = _activeTagCatalogOwner;
    if (!_isCurrentTagMutationOwner(owner)) return 'toast_error';
    final sanitized = durationMinutes == null
        ? null
        : DatabaseService.instance.sanitizeTagDefaultPlanDurationMinutes(
            durationMinutes,
          );
    Tag? prior;
    for (final t in _userTagsCatalogCache) {
      if (t.pbRecordId?.trim() == rid) {
        prior = t;
        break;
      }
    }
    final tagBizId = prior?.tagId ?? 0;
    print(
      'TAG_DURATION_SAVE_REQUEST tagId=$tagBizId pbId=$rid minutes=${sanitized ?? 'null'}',
    );
    try {
      final body = <String, dynamic>{'user_id': owner};
      if (sanitized == null) {
        body['default_plan_duration_minutes'] = null;
      } else {
        body['default_plan_duration_minutes'] = sanitized;
      }
      final record = await _pb
          .collection(PbCollections.tags)
          .update(rid, body: body);
      if (!_isCurrentTagMutationOwner(owner)) return 'toast_error';
      final row = Map<String, dynamic>.from(record.data);
      row['id'] = record.id;
      final verified = Tag.fromPocketJson(row);
      final persisted = verified.defaultPlanDurationMinutes;
      if (sanitized == null) {
        if (persisted != null) {
          print(
            'TAG_DURATION_SAVE_FAIL tagId=$tagBizId pbId=$rid status=verify '
            'error=clear_expected_null_got_$persisted',
          );
          return 'tag_duration_field_not_configured';
        }
      } else if (persisted != sanitized) {
        print(
          'TAG_DURATION_SAVE_FAIL tagId=$tagBizId pbId=$rid status=verify '
          'error=expected_${sanitized}_got_${persisted ?? 'null'}',
        );
        return 'tag_duration_field_not_configured';
      }
      _userTagsCatalogCache = [
        for (final t in _userTagsCatalogCache)
          if (t.pbRecordId?.trim() == rid) verified else t,
      ];
      notifyTagsCatalogChanged();
      print(
        'TAG_DURATION_SAVE_SUCCESS tagId=$tagBizId pbId=$rid minutes=${persisted ?? 'null'}',
      );
      print(
        'TAG_DURATION_CACHE_UPDATED tagId=$tagBizId minutes=${persisted ?? 'null'}',
      );
      return null;
    } on ClientException catch (e, st) {
      DatabaseService._log('TAG_DURATION_PATCH: $e');
      DatabaseService._log(st.toString());
      print(
        'TAG_DURATION_SAVE_FAIL tagId=$tagBizId pbId=$rid status=${e.statusCode} error=$e',
      );
      if (e.statusCode == 400 || e.statusCode == 404) {
        return 'tag_duration_field_not_configured';
      }
      return 'toast_error';
    } catch (e, st) {
      DatabaseService._log('TAG_DURATION_PATCH: $e');
      DatabaseService._log(st.toString());
      print(
        'TAG_DURATION_SAVE_FAIL tagId=$tagBizId pbId=$rid status=- error=$e',
      );
      return 'toast_error';
    }
  }

  /// PocketBase `tags_link` values: **only** `tags` collection record ids ([Tag.pbRecordId]).
  /// Resolves by business [Tag.tagId] against [fetchTagsForCurrentUser] when pb id missing on the instance.
  /// Never uses tag name, Noco wrapper id, or any non-PB identifier.
  Future<List<String>> _pbTagRecordIdsFromTags(List<Tag> tags) async {
    if (tags.isEmpty) return [];
    if (tags.any((t) => t.rendersAsChip && (t.pbRecordId ?? '').trim().isEmpty)) {
      if (!tagCatalogKnown) await refreshTagCatalog();
    }
    final catalog = cachedUserTagsCatalog;
    final byBiz = <String, Tag>{};
    for (final t in catalog) {
      if (t.tagId != 0) {
        final domain = TagCatalogScope.list.matchesTag(t) ? 'list' : 'plan';
        byBiz['$domain:${t.tagId}'] = t;
      }
    }
    final out = <String>[];
    final seen = <String>{};
    for (final t in tags) {
      if (!t.rendersAsChip) continue;
      var pid = t.pbRecordId?.trim() ?? '';
      if (pid.isEmpty && t.tagId != 0) {
        final domain = TagCatalogScope.list.matchesTag(t) ? 'list' : 'plan';
        pid = byBiz['$domain:${t.tagId}']?.pbRecordId?.trim() ?? '';
      }
      if (pid.isEmpty) {
        if (kDebugMode) {
          debugPrint(
            '[PB] _pbTagRecordIdsFromTags: skip — no PocketBase record id '
            '(tagId=${t.tagId} name="${t.name}")',
          );
        }
        throw ClientException(statusCode: 503,
            response: {'message': 'Tag relation not resolved; retry sync'});
      }
      if (pid.length != 15) {
        throw ClientException(statusCode: 503,
            response: {'message': 'Invalid tag relation; retry sync'});
      }
      if (seen.add(pid)) out.add(pid);
    }
    return out;
  }
}
