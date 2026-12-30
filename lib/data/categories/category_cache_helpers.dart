part of '../database_service.dart';

int _categoryCatalogReadGeneration = 0;

extension CategoryCacheExtension on DatabaseService {
  static const String _nordicCategoryColorMigrationKey =
      'life_os_nordic_category_colors_v1';

  MaterialColor _closestNordicFamilyForExistingColor(int? colorValue) {
    if (colorValue == null || colorValue == 0) return kCategoryNeutral;
    final color = Color(colorValue);
    final hsv = HSVColor.fromColor(color);
    if (hsv.saturation < 0.16) return kCategoryNeutral;

    final families = kCategoryPickerMaterialColors
        .where((c) => c != kCategoryNeutral)
        .toList(growable: false);
    MaterialColor best = families.first;
    var bestDistance = double.infinity;
    for (final family in families) {
      final target = HSVColor.fromColor(family[500]!);
      final rawHue = (hsv.hue - target.hue).abs();
      final hueDistance = rawHue > 180 ? 360 - rawHue : rawHue;
      final saturationDistance = (hsv.saturation - target.saturation).abs();
      final valueDistance = (hsv.value - target.value).abs();
      final distance =
          hueDistance + saturationDistance * 22 + valueDistance * 10;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = family;
      }
    }
    return best;
  }

  Future<void> _migrateExistingCategoryColorsToNordicOnce() async {
    if (_rules.isEmpty) return;
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    final owner = (currentProfileId ?? _userIdForWhere ?? 'default').trim();
    final key = '${_nordicCategoryColorMigrationKey}_$owner';
    if (prefs.getBool(key) ?? false) return;

    final changes = <({CategoryRule rule, int color})>[];

    void collectChildren(CategoryRule parent, MaterialColor family) {
      final children = parent.children ?? const <CategoryRule>[];
      for (var i = 0; i < children.length; i++) {
        final child = children[i];
        final nextColor = categoryNordicChildColorValue(
          family[500]!.toARGB32(),
          i,
        );
        if (child.colorValue != nextColor) {
          child.colorValue = nextColor;
          changes.add((rule: child, color: nextColor));
        }
        collectChildren(child, family);
      }
    }

    for (final root in _rules) {
      if (root.isArchived) continue;
      final family = _closestNordicFamilyForExistingColor(root.colorValue);
      final rootColor = family[500]!.toARGB32();
      if (root.colorValue != rootColor) {
        root.colorValue = rootColor;
        changes.add((rule: root, color: rootColor));
      }
      collectChildren(root, family);
    }

    if (changes.isEmpty) {
      await prefs.setBool(key, true);
      return;
    }

    _categoryController.add(List.from(_rules));

    var allSaved = true;
    for (final change in changes) {
      try {
        final result = await patchCategoryDelta(
          change.rule.id,
          <String, dynamic>{'color_value': change.color},
        );
        if (!result.ok) allSaved = false;
      } catch (_) {
        allSaved = false;
      }
    }

    if (allSaved) {
      await prefs.setBool(key, true);
      DatabaseService._log(
        'NORDIC_CATEGORY_COLORS: migrated ${changes.length} categories',
      );
    } else {
      DatabaseService._log(
        'NORDIC_CATEGORY_COLORS: partial migration; will retry next launch',
      );
    }
  }
  Future<void> _restoreCategoryPendingEdits({bool Function()? stillCurrent}) async {
    final owner = _verifiedCategoryMutationOwner();
    final authId = _pocketBase?.authStore.record?.id;
    final session = _recordsSessionGeneration;
    bool sameOwner() =>
        (stillCurrent?.call() ?? true) && session == _recordsSessionGeneration &&
        _pocketBase?.authStore.record?.id == authId &&
        _verifiedCategoryMutationOwner() == owner;
    if (!sameOwner()) return;
    if (_optimisticCategoryOwner != owner) {
      _optimisticCategoryEdits.clear();
      _categoryIconCaptureInFlight.clear();
      _optimisticCategoryOwner = owner;
    }
    if (owner == null) return;
    if (owner.isNotEmpty) {
      try {
        final prefs = _prefs ?? await SharedPreferences.getInstance();
        try {
          final confirmed = await CategoryLocalJournal.readConfirmed(prefs, owner);
          if (!sameOwner()) return;
          for (final entry in confirmed.entries) {
            final category = getCategoryRuleByBackendRowId(entry.key);
            if (category != null && entry.value is Map) {
              final state = Map<String, dynamic>.from(entry.value as Map);
              if ((state['revision'] as num).toInt() > category.iconRevision) {
                _applyConfirmedCategoryIcon(category, state);
              }
            }
          }
        } catch (error) {
          // A separate confirmed-cache error must not block pending recovery.
          DatabaseService._log('CATEGORY_ICON_CONFIRMED_RESTORE: $error');
        }
        if (!sameOwner()) return;
        await flushCategoryOrderSyncNow();
        if (!sameOwner()) return;
        final pending = await CategoryMutationOutbox.load(prefs, owner);
        if (!sameOwner()) return;
        final pendingIconIds = <int>{};
        const iconFields = ['icon_key', 'icon_filled',
          CategoryMutationOutbox.iconMutationField];
        for (final row in pending) {
          final id = (row['categoryId'] as num).toInt();
          final delta = Map<String, dynamic>.from(row['fields'] as Map);
          final merged = {
            ...delta,
            ...?_optimisticCategoryEdits[id],
          };
          if (delta.containsKey(CategoryMutationOutbox.iconMutationField)) {
            pendingIconIds.add(id);
            if (!_categoryIconCaptureInFlight.containsKey(id)) {
              for (final key in iconFields) {
                merged[key] = delta[key];
              }
            }
          }
          _optimisticCategoryEdits[id] = merged;
        }
        for (final id in _optimisticCategoryEdits.keys.toList()) {
          if (pendingIconIds.contains(id) ||
              _categoryIconCaptureInFlight.containsKey(id)) continue;
          final overlay = _optimisticCategoryEdits[id]!;
          for (final field in iconFields) {
            overlay.remove(field);
          }
          if (overlay.isEmpty) _optimisticCategoryEdits.remove(id);
        }
      } catch (e) {
        // A corrupt journal must not erase or falsify the current UI state.
        DatabaseService._log('CATEGORY_OUTBOX_RESTORE: $e');
      }
    }
    if (!sameOwner()) return;
    var orderChanged = false;
    for (final e in _optimisticCategoryEdits.entries) {
      final category = getCategoryRuleById(e.key);
      if (category != null) {
        orderChanged |= e.value['order'] is int;
        _applyOptimisticCategoryFields(category, e.value);
      }
    }
    if (orderChanged) _sortCategoryBranch(_rules);
  }

  Set<String> _categoryCacheOwnerAliases() {
    final auth = _pocketBase?.authStore.record;
    final owner = _verifiedCategoryMutationOwner();
    if (auth == null || owner == null) return {};
    return {
      owner, auth.id,
      if ((auth.data['user_id']?.toString().trim() ?? '').isNotEmpty)
        auth.data['user_id'].toString().trim(),
    };
  }

  bool _isOwnedCategoryCacheRow(Map<String, dynamic> row, Set<String> aliases) {
    final raw = row['user_id'] ?? (row['fields'] is Map
        ? (row['fields'] as Map)['user_id'] : null);
    final owner = (normalizeLinkScalar(raw) ?? raw)?.toString().trim() ?? '';
    return owner.isNotEmpty && aliases.contains(owner);
  }

  Iterable<String> _categoryCacheCandidateKeys(Set<String> aliases) sync* {
    final base = DatabaseService._cacheCategoriesRawKey;
    for (final owner in aliases) yield '${base}_$owner';
    // Legacy files are read-only fallbacks; individual rows must still prove
    // ownership. Never migrate unowned data or delete it.
    yield '${base}_anon';
    yield base;
  }

  Future<List<Map<String, dynamic>>?> _readCachedCategoryMaps() async {
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    if (aliases.isEmpty) return null;
    bool current() => session == _recordsSessionGeneration &&
        setEquals(aliases, _categoryCacheOwnerAliases());
    if (kIsWeb) {
      // The Web cache uses the same verified owner aliases as native. A
      // journal row being in a scoped store is not ownership evidence:
      // validate every returned row and never reuse another account's data.
      for (final owner in aliases) {
        try {
          final raw = await CategoryLocalJournal.readWebCatalog(owner);
          if (!current()) return null;
          if (raw == null) continue;
          final decoded = jsonDecode(raw);
          if (decoded is! List) continue;
          final rows = [
            for (final item in decoded)
              if (item is Map) Map<String, dynamic>.from(item),
          ];
          final owned = rows.where((row) => _isOwnedCategoryCacheRow(row, aliases)).toList();
          if (owned.isNotEmpty) return owned;
        } catch (_) {
          if (!current()) return null;
          // Corrupt local state remains untouched. Read verified legacy caches.
        }
      }
    }
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (!current()) return null;
      var hasOwnedEmptyCache = false;
      for (final key in _categoryCacheCandidateKeys(aliases)) {
        final raw = prefs.getString(key);
        if (raw == null || raw.trim().isEmpty) continue;
        dynamic decoded;
        try { decoded = jsonDecode(raw); } catch (_) { continue; }
        if (decoded is! List) continue;
        final rows = [
          for (final e in decoded)
            if (e is Map) Map<String, dynamic>.from(e),
        ];
        final owned = rows.where((row) => _isOwnedCategoryCacheRow(row, aliases)).toList();
        if (owned.isNotEmpty) return owned;
        if (decoded.isEmpty && aliases.any((owner) =>
            key == '${DatabaseService._cacheCategoriesRawKey}_$owner')) {
          hasOwnedEmptyCache = true;
        }
      }
      return hasOwnedEmptyCache ? [] : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCategoryCacheMaps(
    List<Map<String, dynamic>> rows, {bool Function()? stillCurrent}
  ) async {
    if (rows.isEmpty) return;
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    if (aliases.isEmpty || !rows.every((row) => _isOwnedCategoryCacheRow(row, aliases))) return;
    bool current() => (stillCurrent?.call() ?? true) &&
        session == _recordsSessionGeneration && setEquals(aliases, _categoryCacheOwnerAliases());
    if (!current()) return;
    final encoded = jsonEncode(rows);
    if (kIsWeb) {
      final owner = _verifiedCategoryMutationOwner();
      if (owner != null && aliases.contains(owner)) {
        try {
          await CategoryLocalJournal.writeWebCatalog(owner, encoded, stillCurrent: current);
          return;
        } catch (_) { /* Best-effort verified legacy fallback only. */ }
      }
    }
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      for (final owner in aliases) {
        if (!current()) return;
        await prefs.setString('${DatabaseService._cacheCategoriesRawKey}_$owner', encoded);
      }
    } catch (_) {}
  }

  String? _categoryOwnerFilterClauseForRead() {
    // Category rows may still carry the legacy profile `user_id` on older data,
    // while new rows use the PocketBase auth record id. Reads must accept both,
    // just like records reads do, so a migration cannot make the catalog vanish.
    return _pocketBaseOwnerFilterClauseForRecords();
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final session = _recordsSessionGeneration;
    final profile = currentProfileId;
    var aliases = <String>{};
    bool current() => session == _recordsSessionGeneration &&
        profile == currentProfileId && setEquals(aliases, _categoryCacheOwnerAliases());
    Future<List<Map<String, dynamic>>> activeCache() async {
      if (!current()) return [];
      final cached = await _readCachedCategoryMaps();
      if (!current() || cached == null) return [];
      return [
        for (final row in cached)
          if (_categoryFlatRowIsActive(CategoryServiceExtension._flattenNocoRecord(
            row, allowCategoryIdAsRowPk: true,
          ))) row,
      ];
    }
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (session != _recordsSessionGeneration || profile != currentProfileId) return [];
      aliases = _categoryCacheOwnerAliases();
      if (aliases.isEmpty) return [];
      final ownerFilter = _categoryOwnerFilterClauseForRead();
      if (_pbHttpBackoffActive || ownerFilter == null || ownerFilter.isEmpty) {
        return activeCache();
      }
      final list = await _pb.collection(PbCollections.categories)
          .getFullList(filter: '$ownerFilter && is_archived = false');
      if (!current()) return [];
      final out = list.map((r) {
        final m = Map<String, dynamic>.from(r.data);
        m['id'] = r.id;
        m['_pb_record_id'] = r.id;
        return m;
      }).toList();
      // A passive read is not deletion evidence.
      // An active-only query must not replace the complete archived+active
      // boot catalog. The complete owner-scoped refresh owns that cache.
      if (out.isEmpty || out.any((row) => !_isOwnedCategoryCacheRow(row, aliases))) {
        return activeCache();
      }
      return out;
    } catch (e) {
      if (!current()) return [];
      _maybeOpenPbCircuitFromListFailure(e, 'fetchCategories');
      return activeCache();
    }
  }

  Future<List<Map<String, dynamic>>> getCategories() => fetchCategories();

  /// PocketBase **categories**: every row for the compatible owner identity
  /// (active + archived) for slug reservation / collision checks.
  ///
  /// `null` means the network result is unknown (backoff/error). An empty list
  /// means PocketBase answered with zero visible rows, which is still not
  /// sufficient by itself to destroy a known local category catalog.
  Future<List<Map<String, dynamic>>?> _fetchAllCategoryMapsForUser({
    bool verifyReachability = true,
  }) async {
    final sessionAtStart = _recordsSessionGeneration;
    final profileAtStart = currentProfileId;
    bool sameSession() => sessionAtStart == _recordsSessionGeneration &&
        profileAtStart == currentProfileId;
    try {
      await ensurePocketBaseReady(verifyReachability: verifyReachability);
      if (!sameSession()) return null;
      if (verifyReachability ? _pbHttpBackoffActive : _recordOutboxBackoffActive) {
        return null;
      }
      final aliases = _categoryCacheOwnerAliases();
      final session = _recordsSessionGeneration;
      if (aliases.isEmpty) return null;
      final ownerFilter = _categoryOwnerFilterClauseForRead();
      if (ownerFilter == null || ownerFilter.isEmpty) return null;
      final list = await _pb
          .collection(PbCollections.categories)
          .getFullList(filter: ownerFilter);
      if (session != _recordsSessionGeneration ||
          !setEquals(aliases, _categoryCacheOwnerAliases())) return null;
      final rows = list.map((r) {
        final m = Map<String, dynamic>.from(r.data);
        m['id'] = r.id;
        m['_pb_record_id'] = r.id;
        return m;
      }).toList();
      return rows.every((row) => _isOwnedCategoryCacheRow(row, aliases)) ? rows : null;
    } on ClientException catch (e) {
      if (!sameSession()) return null;
      _maybeOpenPbCircuitFromListFailure(e, 'fetchAllCategories');
      return null;
    } catch (e) {
      if (!sameSession()) return null;
      _maybeOpenPbCircuitFromListFailure(e, 'fetchAllCategories');
      return null;
    }
  }

  void _rebuildReservedCategorySlugsFromRows(List<Map<String, dynamic>> rows) {
    final set = <String>{};
    for (final row in rows) {
      final flat = CategoryServiceExtension._flattenNocoRecord(
        row,
        allowCategoryIdAsRowPk: true,
      );
      void add(dynamic v) {
        final s = (v ?? '').toString().trim().toLowerCase();
        if (s.isNotEmpty) set.add(s);
      }

      add(flat['category_id'] ?? flat['Category_id']);
      add(flat['normalized_id'] ?? flat['normalizedId']);
    }
    _reservedCategorySlugsLower = set;
  }

  void _rebuildCategoryDialogUniverse(List<Map<String, dynamic>> allRawRows) {
    final list = <Map<String, dynamic>>[];
    for (final row in allRawRows) {
      final flat = CategoryServiceExtension._flattenNocoRecord(
        row,
        allowCategoryIdAsRowPk: true,
      );
      final name =
          CategoryRecordBridgeExtension._categoryDisplayNameFromRow(flat);
      final archRaw = flat['is_archived'] ?? flat['isArchived'];
      var isArc = _jsonBoolFromDynamic(archRaw);
      final st = (flat['status'] ?? '').toString().trim().toLowerCase();
      if (st == 'archived' || st == 'deleted') isArc = true;
      final pb = (row['id'] ?? row['_pb_record_id'] ?? flat['id'] ?? '')
          .toString()
          .trim();
      list.add({
        'name': name,
        'nameLower': name.trim().toLowerCase(),
        'isArchived': isArc,
        'pbRowId': pb,
      });
    }
    _categoryDialogUniverse = list;
  }

  /// First paint uses the last-known scoped category tree, never a
  /// network call. The background category refresh reconciles afterward.
  /// An absent/invalid disk cache must never erase a valid in-memory tree.
  Future<void> restoreCategoryRulesFromLocalCacheAtBoot() async {
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    final generation = ++_categoryCatalogReadGeneration;
    bool current() => session == _recordsSessionGeneration &&
        generation == _categoryCatalogReadGeneration &&
        setEquals(aliases, _categoryCacheOwnerAliases());
    if (aliases.isEmpty) return;
    try {
      final rows = await _readCachedCategoryMaps();
      if (!current()) return;
      if (rows == null || rows.isEmpty) {
        await _restoreCategoryPendingEdits(stillCurrent: current);
        if (current()) _categoryController.add(List.from(_rules));
        return;
      }
      _rebuildReservedCategorySlugsFromRows(rows);
      _rebuildCategoryDialogUniverse(rows);
      final flat = rows
          .map(
            (row) => CategoryServiceExtension._flattenNocoRecord(
              row,
              allowCategoryIdAsRowPk: true,
            ),
          )
          .where(_categoryFlatRowIsActive)
          .toList();
      if (flat.isNotEmpty) {
        final built = _buildCategoryTreeFromFlat(flat);
        if (built.$1.isNotEmpty) {
          _rules = built.$1;
        }
      }
      await _restoreCategoryPendingEdits(stillCurrent: current);
      if (current()) _categoryController.add(List.from(_rules));
    } catch (e) {
      if (!current()) return;
      DatabaseService._log('CATEGORY_LOCAL_BOOT: $e');
      _categoryController.add(List.from(_rules));
    }
  }

  Future<void> _loadRulesFromNoco({
    bool verifyReachability = true,
  }) async {
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    final generation = ++_categoryCatalogReadGeneration;
    bool current() => session == _recordsSessionGeneration &&
        generation == _categoryCatalogReadGeneration &&
        setEquals(aliases, _categoryCacheOwnerAliases());
    if (aliases.isEmpty) return;
    List<Map<String, dynamic>>? allRows;
    try {
      final fetched = await _fetchAllCategoryMapsForUser(
        verifyReachability: verifyReachability,
      );
      if (!current()) return;
      if (fetched == null) {
        allRows = await _readCachedCategoryMaps();
      } else if (fetched.isNotEmpty) {
        allRows = fetched;
        await _writeCategoryCacheMaps(fetched, stillCurrent: current);
        if (!current()) return;
      } else {
        // CRITICAL INVARIANT: a passive protected-list read returning [] is not
        // proof that the user deleted every category. PocketBase may return a
        // successful empty list while auth/owner visibility is temporarily
        // unresolved. Never overwrite a known-good catalog with that response.
        final cached = await _readCachedCategoryMaps();
        if (!current()) return;
        if (cached != null && cached.isNotEmpty) {
          allRows = cached;
          _scheduleAppOpenSyncRetry();
        } else if (_rules.isNotEmpty) {
          _categoryController.add(List.from(_rules));
          _scheduleAppOpenSyncRetry();
          return;
        } else {
          allRows = fetched;
        }
      }
    } catch (e) {
      DatabaseService._log('CATEGORY_FETCH: $e');
      allRows = await _readCachedCategoryMaps();
    }

    if (!current()) return;
    if (allRows == null) {
      // Unknown network state is not evidence that categories were deleted.
      // Preserve the last in-memory catalog and keep pickers usable.
      _categoryController.add(List.from(_rules));
      return;
    }
    if (allRows.isEmpty) {
      // A genuinely new account may have no categories. Existing known
      // categories are never cleared by passive bootstrap/sync; explicit CRUD
      // is responsible for updating the in-memory catalog after real deletion.
      if (_rules.isNotEmpty) {
        _categoryController.add(List.from(_rules));
        _scheduleAppOpenSyncRetry();
        return;
      }
      _categoryController.add(List.from(_rules));
      return;
    }
    try {
      _rebuildReservedCategorySlugsFromRows(allRows);
      _rebuildCategoryDialogUniverse(allRows);
      final flat = allRows
          .map(
            (e) => CategoryServiceExtension._flattenNocoRecord(
              e,
              allowCategoryIdAsRowPk: true,
            ),
          )
          .where(_categoryFlatRowIsActive)
          .toList();
      if (flat.isEmpty && _rules.isNotEmpty) {
        // Same invariant after flattening/archive interpretation: malformed or
        // temporarily invisible rows may not erase the last valid tree.
        _categoryController.add(List.from(_rules));
        _scheduleAppOpenSyncRetry();
        return;
      }
      final built = flat.isEmpty
          ? (<CategoryRule>[], <List<CategoryRule>>[])
          : _buildCategoryTreeFromFlat(flat);
      _rules = built.$1;
      // Pending and confirmed local optimistic edits must beat stale GETs.
      await _restoreCategoryPendingEdits(stillCurrent: current);
      if (!current()) return;
      _categoryController.add(List.from(_rules));
      // Never auto-recolor a user's existing category hierarchy on refresh.
      // The old Nordic mass migration violated explicit user overrides.
      for (final g in built.$2) {
        unawaited(
          _persistCategoryOrdersBulkForce(g, contextLabel: 'nullOrderInit'),
        );
      }
      DatabaseService._log('Successfully loaded ${_rules.length} categories');
    } catch (e, s) {
      if (!current()) return;
      DatabaseService._log('CATEGORY_CRASH: $e');
      DatabaseService._log(s);
      // Parsing failure is not evidence of a legitimately empty catalog.
      // Keep the last valid in-memory tree instead of blanking the UI.
      _categoryController.add(List.from(_rules));
    }
  }

  /// Reload categories (active + archived metadata) from PocketBase into [_rules] and dialog universe.
}
