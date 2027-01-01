part of '../database_service.dart';

int _categoryCatalogReadGeneration = 0;
({int session, int generation, Set<String> aliases, bool verify, Future<void> read})? _categoryCatalogReadFlight;
Future<void> _categoryCacheWriteTail = Future<void>.value();

Future<T> _serializeCategoryCacheWrite<T>(Future<T> Function() work) {
  final next = _categoryCacheWriteTail.then((_) => work());
  _categoryCacheWriteTail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
  return next;
}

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
  /// Paint category metadata immediately and report success only after the
  /// owner-scoped journal accepts the exact delta. Serialize same-row local
  /// acceptance so a rejected later save restores the last accepted value.
  Future<void> stageCategoryDelta(int categoryId, Map<String, dynamic> fields) async {
    if (fields.isEmpty) return;
    final owner = _verifiedCategoryMutationOwner();
    final session = _recordsSessionGeneration;
    bool current() => owner != null && session == _recordsSessionGeneration &&
        owner == _verifiedCategoryMutationOwner();
    if (!_isInitialized || !current()) throw StateError('Category owner unavailable');
    while (_categoryHierarchyLocalStage != null || _categoryMetadataLocalStages[categoryId] != null) {
      final before = _categoryHierarchyLocalStage ?? _categoryMetadataLocalStages[categoryId];
      await before;
      if (!current()) throw StateError('Category session changed');
    }
    final category = getCategoryRuleById(categoryId);
    if (category == null || categoryId == -1) throw StateError('Category no longer exists');
    final delta = Map<String, dynamic>.from(jsonDecode(jsonEncode(fields)) as Map);
    if (delta['name'] is String && siblingHasTag(getParentId(categoryId),
        delta['name'] as String, excludeId: categoryId)) throw StateError('duplicate_name');
    final snapshot = <String, dynamic>{
      if (delta.containsKey('name')) 'name': category.name,
      if (delta.containsKey('color_value')) 'color_value': category.colorValue,
      if (delta.containsKey('icon_code_point')) 'icon_code_point': category.iconCodePoint,
      if (delta.containsKey('localized_names')) 'localized_names':
        Map<String, String>.from(category.localizedNames ?? const {}),
      if (delta.containsKey('keywords')) 'keywords': category.keywords == null ? null :
        {for (final e in category.keywords!.entries) e.key: List<String>.from(e.value)},
      if (delta.containsKey('default_plan_time')) 'default_plan_time': category.defaultPlanTime,
      if (delta.containsKey('default_plan_timezone')) 'default_plan_timezone': category.defaultPlanTimezone,
    };
    if (snapshot.length != delta.length) throw ArgumentError('Unsupported category metadata delta');
    final completed = Completer<void>();
    _categoryMetadataLocalStages[categoryId] = completed.future;
    _categoryCatalogReadGeneration++;
    try {
      _applyOptimisticCategoryFields(category, delta);
      _categoryController.add(List<CategoryRule>.from(_rules));
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (!current()) throw StateError('Category session changed');
      final rowId = _categoryBackendRowIdStrict(category) ?? '';
      await CategoryMutationOutbox.enqueue(prefs, owner!, categoryId: categoryId,
          pocketBaseId: DatabaseService._isLikelyPocketBaseRowId(rowId) ? rowId : '', fields: delta);
      if (current()) {
        if (_optimisticCategoryOwner != owner) {
          _optimisticCategoryEdits.clear();
          _categoryIconCaptureInFlight.clear();
          _optimisticCategoryOwner = owner;
        }
        _optimisticCategoryEdits[categoryId] = {
          ...?_optimisticCategoryEdits[categoryId], ...delta,
        };
        unawaited(offlineSync.refreshPendingCount());
        unawaited(flushPendingCategoryMutations());
      }
    } catch (e) {
      if (current()) {
        final latest = getCategoryRuleById(categoryId);
        if (latest != null) {
          _applyOptimisticCategoryFields(latest, snapshot);
          _categoryController.add(List<CategoryRule>.from(_rules));
        }
        unawaited(offlineSync.refreshPendingCount());
      }
      rethrow;
    } finally {
      if (identical(_categoryMetadataLocalStages[categoryId], completed.future)) {
        _categoryMetadataLocalStages.remove(categoryId);
      }
      completed.complete();
    }
  }

  Future<void> _readCategoryPendingEdits({bool Function()? stillCurrent}) async {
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
  }

  // The confirmed icon revision must be applied to the newly built tree,
  // not to discarded CategoryRule instances from the previous projection.
  Future<void> _restoreConfirmedCategoryIcons(bool Function() current) async {
    final owner = _verifiedCategoryMutationOwner();
    if (owner == null || !current()) return;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final confirmed = await CategoryLocalJournal.readConfirmed(prefs, owner);
      if (!current() || _verifiedCategoryMutationOwner() != owner) return;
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
      DatabaseService._log('CATEGORY_ICON_CONFIRMED_RESTORE: $error');
    }
  }

  void _applyCategoryPendingEdits() {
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

  // Serialize full reads and confirmed row updates against the same physical
  // Web IndexedDB/native cache; an older read cannot overwrite an accepted ACK.
  Future<bool> _persistOwnedCategoryMaps(
    List<Map<String, dynamic>> rows, Set<String> aliases,
    bool Function() current,
  ) async {
    if (rows.isEmpty || aliases.isEmpty || !current() ||
        !rows.every((row) => _isOwnedCategoryCacheRow(row, aliases))) return false;
    try {
      final encoded = jsonEncode(rows);
      if (kIsWeb) {
        final owner = _verifiedCategoryMutationOwner();
        if (owner == null || !aliases.contains(owner)) return false;
        await CategoryLocalJournal.writeWebCatalog(owner, encoded, stillCurrent: current);
        return current();
      }
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      for (final owner in aliases) {
        if (!current()) return false;
        if (!await prefs.setString('${DatabaseService._cacheCategoriesRawKey}_$owner', encoded)) return false;
      }
      return current();
    } catch (_) { return false; }
  }

  Future<bool> _writeCategoryCacheMaps(
    List<Map<String, dynamic>> rows, {required int generation,}
  ) {
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    return _serializeCategoryCacheWrite(() =>
        _persistOwnedCategoryMaps(rows, aliases, () =>
            session == _recordsSessionGeneration &&
            generation == _categoryCatalogReadGeneration &&
            setEquals(aliases, _categoryCacheOwnerAliases())));
  }

  Future<bool> _cacheCategoryAcknowledgement(RecordModel response,
      Map<String, dynamic> delta, bool Function() sessionCurrent) {
    final aliases = _categoryCacheOwnerAliases();
    _categoryCatalogReadGeneration++;
    return _serializeCategoryCacheWrite(() async {
      if (!sessionCurrent() || aliases.isEmpty) return false;
      final existing = await _readCachedCategoryMaps();
      if (!sessionCurrent()) return false;
      // Do not turn a partial cache into the complete owner catalog.
      if (existing == null || existing.isEmpty) return true;
      final index = existing.indexWhere((r) =>
          (r['_pb_record_id'] ?? r['id']).toString() == response.id);
      if (index < 0) return true;
      final revised = {...existing[index], ...delta, ...response.data,
        'id': response.id, '_pb_record_id': response.id};
      if (!_isOwnedCategoryCacheRow(revised, aliases)) return false;
      existing[index] = revised;
      return _persistOwnedCategoryMaps(existing, aliases, sessionCurrent);
    });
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
        await _readCategoryPendingEdits(stillCurrent: current);
        if (!current()) return;
        await _restoreConfirmedCategoryIcons(current);
        if (!current()) return;
        _applyCategoryPendingEdits();
        if (current()) _categoryController.add(List.from(_rules));
        return;
      }
      await _readCategoryPendingEdits(stillCurrent: current);
      if (!current()) return;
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
      await _restoreConfirmedCategoryIcons(current);
      if (!current()) return;
      _applyCategoryPendingEdits();
      if (current()) _categoryController.add(List.from(_rules));
    } catch (e) {
      if (!current()) return;
      DatabaseService._log('CATEGORY_LOCAL_BOOT: $e');
      _categoryController.add(List.from(_rules));
    }
  }

  Future<void> _loadRulesFromNoco({
    bool verifyReachability = true,
    bool forceFresh = false,
  }) {
    // Android's optional health read may time out even when authenticated
    // category traffic works. Do not have a foreground dependency wait on
    // that probe or duplicate a simultaneous startup reconciliation.
    final verify = verifyReachability && !_androidSyncDiagnostics;
    final aliases = _categoryCacheOwnerAliases();
    final session = _recordsSessionGeneration;
    final running = _categoryCatalogReadFlight;
    if (!forceFresh && running != null && running.session == session &&
        running.generation == _categoryCatalogReadGeneration &&
        running.verify == verify && setEquals(running.aliases, aliases)) {
      return running.read;
    }
    final read = _loadCategoryRulesOnce(verifyReachability: verify);
    final generation = _categoryCatalogReadGeneration;
    _categoryCatalogReadFlight = (session: session, generation: generation,
        aliases: aliases, verify: verify, read: read);
    unawaited(read.then<void>((_) {
      if (identical(_categoryCatalogReadFlight?.read, read)) _categoryCatalogReadFlight = null;
    }, onError: (Object _, StackTrace __) {
      if (identical(_categoryCatalogReadFlight?.read, read)) _categoryCatalogReadFlight = null;
    }));
    return read;
  }

  Future<void> _loadCategoryRulesOnce({required bool verifyReachability}) async {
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
        await _writeCategoryCacheMaps(fetched, generation: generation);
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
      await _readCategoryPendingEdits(stillCurrent: current);
      if (!current()) return;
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
      await _restoreConfirmedCategoryIcons(current);
      if (!current()) return;
      _applyCategoryPendingEdits();
      if (!current()) return;
      _categoryController.add(List.from(_rules));
      // Never auto-recolor a user's existing category hierarchy on refresh.
      // The old Nordic mass migration violated explicit user overrides.
      // Legacy missing orders are assigned locally by the tree builder.
      // Do not write a passive GET back to the server: a remote edit or a
      // locally staged hierarchy may already have superseded the response.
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
