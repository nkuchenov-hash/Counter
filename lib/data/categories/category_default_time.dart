part of '../database_service.dart';

extension CategoryDefaultTimeExtension on DatabaseService {
  static final RegExp _defaultPlanTimePattern = RegExp(
    r'^([01]\d|2[0-3]):([0-5]\d)$',
  );

  String? sanitizeDefaultPlanTime(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    final m = _defaultPlanTimePattern.firstMatch(s);
    if (m == null) return null;
    return '${m.group(1)}:${m.group(2)}';
  }

  /// `null` = use active profile timezone. Non-null = fixed IANA id.
  String? sanitizeDefaultPlanTimezone(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty || s.toLowerCase() == 'profile') return null;
    if (tz_cat.categoryDefaultTimezoneOptionForIana(s) != null) {
      return s;
    }
    try {
      tz.getLocation(s);
      return s;
    } catch (_) {
      return null;
    }
  }

  bool usesProfileDefaultPlanTimezone(String? stored) =>
      sanitizeDefaultPlanTimezone(stored) == null;

  String shortLabelForDefaultPlanTimezone(String? storedIana) {
    if (usesProfileDefaultPlanTimezone(storedIana)) {
      return profileTimezoneShortLabel();
    }
    return tz_cat.shortLabelForCategoryDefaultTimezoneIana(storedIana);
  }

  String formatDefaultPlanTimeWithTimezoneLabel(
    String hhmm,
    String? storedTimezoneIana,
  ) {
    final tzLabel = shortLabelForDefaultPlanTimezone(storedTimezoneIana);
    return tzLabel.isEmpty ? hhmm : '$hhmm · $tzLabel';
  }

  ({String? hhmm, String? timezoneIana, int? sourceCategoryId})?
  effectiveDefaultPlanScheduleForCategory(int categoryId) {
    final path = categoryPathFromRootToLocalId(categoryId);
    final ids = path.isEmpty ? <int>[categoryId] : path.reversed.toList();
    // Legacy Price Reporter defaults predate default_plan_timezone. They
    // mean New York business time, never the currently selected profile zone.
    final priceReporter = ids.any((id) {
      final name = getCategoryRuleById(id)?.name.trim().toLowerCase() ?? '';
      return name == 'price reporter' || name == 'price reporter inc.' ||
          name == 'price reporter inc';
    });
    for (final id in ids) {
      final rule = getCategoryRuleById(id);
      final own = sanitizeDefaultPlanTime(rule?.defaultPlanTime);
      if (own != null) {
        return (
          hhmm: own,
          timezoneIana: sanitizeDefaultPlanTimezone(rule?.defaultPlanTimezone) ??
              (priceReporter ? 'America/New_York' : null),
          sourceCategoryId: id,
        );
      }
    }
    return null;
  }

  String? effectiveDefaultPlanTimeForCategory(int categoryId) {
    return effectiveDefaultPlanScheduleForCategory(categoryId)?.hhmm;
  }

  String? effectiveDefaultPlanTimezoneForCategory(int categoryId) {
    return effectiveDefaultPlanScheduleForCategory(categoryId)?.timezoneIana;
  }

  /// Text/voice planning input has its own source clock. A fixed zone is
  /// inherited independently of the default hour; the profile only displays it.
  String? effectiveTextPlanInputTimezoneForCategory(int categoryId) {
    final path = categoryPathFromRootToLocalId(categoryId);
    final ids = path.isEmpty ? <int>[categoryId] : path.reversed.toList();
    return textPlanInputTimezoneForPath(
      ids.map(getCategoryRuleById).whereType<CategoryRule>().toList(),
    );
  }

  /// Nearest configured zone wins. Legacy Price Reporter trees without a
  /// stored zone use their already established New York business clock.
  String? textPlanInputTimezoneForPath(List<CategoryRule> leafToRoot) {
    for (final rule in leafToRoot) {
      final iana = sanitizeDefaultPlanTimezone(rule.defaultPlanTimezone);
      if (iana != null) return iana;
    }
    final legacyPriceReporter = leafToRoot.any((rule) {
      final name = rule.name.trim().toLowerCase();
      return name == 'price reporter' || name == 'price reporter inc.' ||
          name == 'price reporter inc';
    });
    return legacyPriceReporter ? 'America/New_York' : null;
  }

  /// A category's configured time is in its OWN timezone. Convert that anchor
  /// to the profile-wall day before collision/search/window arithmetic.
  /// This also handles a late category hour that is on the previous calendar
  /// date relative to the profile's selected day.
  DateTime? categoryDefaultStartProfileWallForDay(
    int categoryId,
    DateTime profileWallDay,
  ) {
    final schedule = effectiveDefaultPlanScheduleForCategory(categoryId);
    final hhmm = schedule?.hhmm;
    if (hhmm == null) return null;
    final hour = int.tryParse(hhmm.substring(0, 2));
    final minute = int.tryParse(hhmm.substring(3, 5));
    if (hour == null || minute == null) return null;
    final selected = DateTime(
      profileWallDay.year, profileWallDay.month, profileWallDay.day,
    );
    if (schedule!.timezoneIana == null) {
      return DateTime(selected.year, selected.month, selected.day, hour, minute);
    }

    DateTime? sameCategoryDay;
    for (final shift in const <int>[0, -1, 1]) {
      final categoryDay = DateTime(
        selected.year, selected.month, selected.day + shift,
      );
      final instant = wallUtcForCategoryDefaultWall(
        wallDay: categoryDay, hour: hour, minute: minute,
        timezoneIana: schedule.timezoneIana,
      );
      final wall = _profileWallFromUtc(instant);
      if (shift == 0) sameCategoryDay = wall;
      if (wall.year == selected.year &&
          wall.month == selected.month &&
          wall.day == selected.day) {
        return wall;
      }
    }
    return sameCategoryDay;
  }

  DateTime wallUtcForCategoryDefaultWall({
    required DateTime wallDay,
    required int hour,
    required int minute,
    String? timezoneIana,
  }) {
    final wall = DateTime(wallDay.year, wallDay.month, wallDay.day, hour, minute);
    final iana = sanitizeDefaultPlanTimezone(timezoneIana);
    if (iana == null) {
      return _profileUtcFromWall(wall).toUtc();
    }
    return wall_clock.wallClockToUtcForIanaId(wall, iana);
  }

  DateTime? wallDateTimeForCategoryDefaultPlanTime(
    int categoryId,
    DateTime wallDay,
  ) {
    final schedule = effectiveDefaultPlanScheduleForCategory(categoryId);
    if (schedule?.hhmm == null) return null;
    final h = int.tryParse(schedule!.hhmm!.substring(0, 2));
    final m = int.tryParse(schedule.hhmm!.substring(3, 5));
    if (h == null || m == null) return null;
    return DateTime(wallDay.year, wallDay.month, wallDay.day, h, m);
  }

  static bool isDefaultPlanTimezoneFieldMissingError(String? detail) {
    final d = detail?.toLowerCase() ?? '';
    return d.contains('default_plan_timezone');
  }

  /// Hot path for Time View settings: patch only the two schedule-default fields
  /// and update the already-loaded category in memory. A default-time edit must
  /// not refetch/rebuild the entire category tree via [patchCategoryDelta].
  Future<({bool ok, String? errorDetail})>
  _patchCategoryDefaultPlanScheduleFields(
    int categoryId,
    Map<String, dynamic> fields,
  ) async {
    if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) {
      return (ok: false, errorDetail: 'not_initialized');
    }
    if (fields.isEmpty) return (ok: true, errorDetail: null);

    final existing = getCategoryRuleById(categoryId);
    if (existing == null) {
      return (ok: false, errorDetail: 'category_not_found');
    }
    final pbId = _categoryBackendRowIdStrict(existing);
    if (pbId == null) {
      return (ok: false, errorDetail: 'missing_backend_row_id');
    }
    final biz = _categoryStringPkForApi(existing);

    try {
      final prepared = _categoryPatchFieldsWithJsonLongText(<String, dynamic>{
        'user_id': _pidForPbFilter,
        if (biz != null && biz.isNotEmpty) 'category_id': biz,
        'order': existing.order,
        ...fields,
      });
      final body = _nocoFieldsForPatch(prepared);
      await ensurePocketBaseReady();
      await _pb.collection(PbCollections.categories).update(pbId, body: body);

      if (fields.containsKey('default_plan_time')) {
        existing.defaultPlanTime = sanitizeDefaultPlanTime(
          fields['default_plan_time'],
        );
      }
      if (fields.containsKey('default_plan_timezone')) {
        existing.defaultPlanTimezone = sanitizeDefaultPlanTimezone(
          fields['default_plan_timezone'],
        );
      }
      _categoryController.add(List<CategoryRule>.from(_rules));
      return (ok: true, errorDetail: null);
    } on ClientException catch (e) {
      if (e.statusCode == 404) {
        _emitCategorySyncNotice('category_sync_not_found');
      }
      return (ok: false, errorDetail: e.toString());
    } catch (e) {
      DatabaseService._log('PATCH_CATEGORY_DEFAULT_PLAN_SCHEDULE: $e');
      return (ok: false, errorDetail: e.toString());
    }
  }

  Future<({bool ok, String? errorDetail, bool timezoneFieldMissing})>
  updateCategoryDefaultPlanSchedule(
    int categoryId,
    String? hhmm,
    String? timezoneIana,
  ) async {
    final sanitized = sanitizeDefaultPlanTime(hhmm);
    if (sanitized == null) {
      final existing = getCategoryRuleById(categoryId);
      final clearFields = <String, dynamic>{'default_plan_time': null};
      if (sanitizeDefaultPlanTimezone(existing?.defaultPlanTimezone) != null) {
        clearFields['default_plan_timezone'] = null;
      }
      final clear = await _patchCategoryDefaultPlanScheduleFields(
        categoryId,
        clearFields,
      );
      return (
        ok: clear.ok,
        errorDetail: clear.errorDetail,
        timezoneFieldMissing: isDefaultPlanTimezoneFieldMissingError(
          clear.errorDetail,
        ),
      );
    }
    final tzStored = sanitizeDefaultPlanTimezone(timezoneIana);
    final fields = <String, dynamic>{'default_plan_time': sanitized};
    if (tzStored != null) {
      fields['default_plan_timezone'] = tzStored;
    } else {
      final existing = getCategoryRuleById(categoryId)?.defaultPlanTimezone;
      if (sanitizeDefaultPlanTimezone(existing) != null) {
        fields['default_plan_timezone'] = null;
      }
    }
    final result = await _patchCategoryDefaultPlanScheduleFields(
      categoryId,
      fields,
    );
    return (
      ok: result.ok,
      errorDetail: result.errorDetail,
      timezoneFieldMissing: isDefaultPlanTimezoneFieldMissingError(
        result.errorDetail,
      ),
    );
  }

  Future<({bool ok, String? errorDetail})> updateCategoryDefaultPlanTime(
    int categoryId,
    String? hhmm,
  ) {
    return updateCategoryDefaultPlanSchedule(
      categoryId,
      hhmm,
      null,
    ).then(
      (r) => (ok: r.ok, errorDetail: r.errorDetail),
    );
  }
}
