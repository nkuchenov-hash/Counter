import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'dart:async';

import 'package:counter/core/app_snackbar.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/planning/settings/default_plan_category_search.dart';
import 'package:counter/features/planning/settings/default_plan_timezone_search.dart';
import 'package:counter/features/settings/timezone_settings.dart' as timezone_settings;
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

/// Category defaults editor embedded in the canonical Planning Settings page.
/// Do not navigate back to Planning or use the legacy Time View bottom sheet.
class DefaultPlanTimesSettingsBlock extends StatefulWidget {
  const DefaultPlanTimesSettingsBlock({super.key});

  @override
  State<DefaultPlanTimesSettingsBlock> createState() =>
      _DefaultPlanTimesSettingsBlockState();
}

class _DefaultPlanTimesSettingsBlockState
    extends State<DefaultPlanTimesSettingsBlock> {
  int? _selectedCategoryId;
  TimeOfDay _draftTime = const TimeOfDay(hour: 9, minute: 0);
  bool _hasOwnTime = false;
  String _timezoneMode = 'inherit';
  String _fixedTimezone = timezone_settings.kCategoryDefaultTimezoneOptions.first.ianaId;
  bool _saving = false;

  DatabaseService get _db => DatabaseService.instance;
  String get _loc => currentLocale.value;
  bool get _ru => _loc.toLowerCase().startsWith('ru');

  String _hhmm(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  void _selectCategory(int id) {
    final rule = _db.getCategoryRuleById(id);
    final effective = _db.effectiveDefaultPlanScheduleForCategory(id);
    final current = _db.sanitizeDefaultPlanTime(rule?.defaultPlanTime) ??
        effective?.hhmm ?? '09:00';
    final ownRule = _db.sanitizeCategoryPlanTimezoneRule(rule?.defaultPlanTimezone);
    final effectiveZone = _db.effectiveTextPlanInputTimezoneForCategory(id);
    setState(() {
      _selectedCategoryId = id;
      _draftTime = TimeOfDay(
        hour: int.parse(current.substring(0, 2)),
        minute: int.parse(current.substring(3, 5)),
      );
      _hasOwnTime = _db.sanitizeDefaultPlanTime(rule?.defaultPlanTime) != null;
      _timezoneMode = ownRule == null ? 'inherit'
          : ownRule == 'profile' ? 'profile' : 'fixed';
      _fixedTimezone = _db.sanitizeDefaultPlanTimezone(ownRule) ??
          effectiveZone ?? timezone_settings.kCategoryDefaultTimezoneOptions.first.ianaId;
    });
  }

  Future<void> _chooseCategory() async {
    final options = [
      for (final pair in _db.allCategoryIdPathPairs)
        if (pair.id != CategoryRule.uncategorizedSyntheticId)
          DefaultPlanCategoryOption(id: pair.id, path: pair.path),
    ];
    final chosen = await showSearch<DefaultPlanCategoryOption?>(
      context: context,
      delegate: DefaultPlanCategorySearchDelegate(loc: _loc, options: options),
    );
    if (chosen != null && mounted) _selectCategory(chosen.id);
  }

  Future<void> _chooseTime() async {
    final picked = await showAppTimeOnlyPicker(
      context: context,
      initialTime: _draftTime,
    );
    if (picked != null && mounted) {
      setState(() {
        _draftTime = picked;
        _hasOwnTime = true;
      });
    }
  }

  Future<void> _chooseTimezone() async {
    final picked = await showSearch<String?>(
      context: context,
      delegate: DefaultPlanTimezoneSearchDelegate(
        loc: _loc,
        options: timezone_settings.kCategoryDefaultTimezoneOptions,
      ),
    );
    if (picked != null && mounted) setState(() => _fixedTimezone = picked);
  }

  void _error(bool timezoneMissing) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(timezoneMissing
          ? t(_loc, 'plan_default_timezone_field_missing')
          : t(_loc, 'toast_error')),
    ));
  }

  Future<void> _save() async {
    final id = _selectedCategoryId;
    if (id == null || _saving) return;
    setState(() => _saving = true);
    try {
      final result = await _db.updateCategoryDefaultPlanSchedule(
        id, _hasOwnTime ? _hhmm(_draftTime) : null,
        _timezoneMode == 'inherit' ? null :
            _timezoneMode == 'profile' ? 'profile' : _fixedTimezone,
      );
      if (!mounted) return;
      if (!result.ok) {
        _error(result.timezoneFieldMissing);
      } else {
        setState(() => _selectedCategoryId = null);
        AppSnack.saved();
      }
    } catch (_) {
      if (mounted) _error(false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Clearing the default hour is a draft action. Save commits both
  // independent rule values together; the timezone remains selected.

  @override
  Widget build(BuildContext context) {
    final pairs = _db.allCategoryIdPathPairs
        .where((p) => p.id != CategoryRule.uncategorizedSyntheticId)
        .toList();
    final configured = pairs.where((p) {
      final rule = _db.getCategoryRuleById(p.id);
      return _db.sanitizeDefaultPlanTime(rule?.defaultPlanTime) != null ||
          _db.sanitizeCategoryPlanTimezoneRule(rule?.defaultPlanTimezone) != null;
    }).toList();
    final selected = pairs.where((p) => p.id == _selectedCategoryId);
    final selectedPath = selected.isEmpty ? null : selected.first.path;
    final selectedRule = _selectedCategoryId == null
        ? null : _db.getCategoryRuleById(_selectedCategoryId!);
    final selectedOwn = _db.sanitizeDefaultPlanTime(selectedRule?.defaultPlanTime);
    final inherited = _selectedCategoryId == null
        ? null : _db.effectiveDefaultPlanScheduleForCategory(_selectedCategoryId!);

    // The route owns the only page title and back action. Keep the editor
    // aligned to its leading edge, with a readable width on wide displays.
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t(_loc, 'plan_default_times_subtitle'),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(t(_loc, 'plan_default_times_profile_tz_notice')
                .replaceFirst('%s', _db.profileTimezoneShortLabel()),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12, runSpacing: 8,
              children: [
                Text(t(_loc, 'plan_default_time_configured_categories'),
                  style: Theme.of(context).textTheme.titleMedium),
                AppButton.primary(
                  label: _ru ? 'Добавить правило' : 'Add rule',
                  icon: AppUiIcons.add,
                  onPressed: _saving || pairs.isEmpty || _selectedCategoryId != null
                    ? null : () => unawaited(_chooseCategory()),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_selectedCategoryId != null && selectedPath != null) ...[
              AppSettingsSectionCard(
                title: selectedPath,
                subtitle: selectedOwn == null && inherited?.hhmm != null
                    ? t(_loc, 'plan_default_time_inherited').replaceFirst(
                        '%s',
                        _db.formatDefaultPlanTimeWithTimezoneLabel(
                          inherited!.hhmm!, inherited.timezoneIana))
                    : selectedOwn == null
                        ? t(_loc, 'plan_default_time_none')
                        : t(_loc, 'plan_default_time_own').replaceFirst(
                            '%s',
                            _db.formatDefaultPlanTimeWithTimezoneLabel(
                              selectedOwn, inherited?.timezoneIana)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSettingsNavigationGroup(children: [
                      AppSettingsNavigationRow(
                        compact: true,
                        title: t(_loc, 'plan_default_time_field_time'),
                        value: _hasOwnTime ? _hhmm(_draftTime)
                            : t(_loc, 'plan_default_time_none'),
                        onTap: _saving ? null : () => unawaited(_chooseTime()),
                        leading: const Icon(AppUiIcons.clock),
                      ),
                    ]),
                    if (_hasOwnTime)
                      AppButton.ghost(
                        label: t(_loc, 'plan_default_time_clear'),
                        onPressed: _saving ? null : () =>
                            setState(() => _hasOwnTime = false),
                      ),
                    const SizedBox(height: 15),
                    Text(t(_loc, 'plan_default_time_field_timezone'),
                      style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      ChoiceChip(
                        label: Text(t(_loc, 'plan_category_timezone_inherit')),
                        selected: _timezoneMode == 'inherit',
                        onSelected: _saving ? null : (_) =>
                            setState(() => _timezoneMode = 'inherit'),
                      ),
                      ChoiceChip(
                        label: Text(t(_loc, 'plan_default_time_tz_profile')
                            .replaceFirst('%s', _db.profileTimezoneShortLabel())),
                        selected: _timezoneMode == 'profile',
                        onSelected: _saving ? null : (_) =>
                            setState(() => _timezoneMode = 'profile'),
                      ),
                      ChoiceChip(
                        label: Text(t(_loc, 'plan_default_time_tz_fixed')),
                        selected: _timezoneMode == 'fixed',
                        onSelected: _saving ? null : (_) =>
                            setState(() => _timezoneMode = 'fixed'),
                      ),
                    ]),
                    if (_timezoneMode == 'fixed') ...[
                      const SizedBox(height: 12),
                      AppSettingsNavigationGroup(children: [
                        AppSettingsNavigationRow(
                          compact: true,
                          title: timezone_settings
                              .shortLabelForCategoryDefaultTimezoneIana(_fixedTimezone),
                          subtitle: _fixedTimezone.replaceAll('_', ' '),
                          onTap: _saving ? null : () => unawaited(_chooseTimezone()),
                          leading: const Icon(AppUiIcons.earth),
                        ),
                      ]),
                    ],
                    const SizedBox(height: 18),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      AppButton.primary(
                        label: t(_loc, 'save'),
                        loading: _saving,
                        onPressed: _saving ? null : () => unawaited(_save()),
                      ),
                      AppButton.ghost(
                        label: t(_loc, 'cancel'),
                        onPressed: _saving ? null : () => setState(() => _selectedCategoryId = null),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
            if (configured.isEmpty && _selectedCategoryId == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(t(_loc, 'plan_default_time_none')),
              )
            else if (configured.isNotEmpty)
              AppSettingsNavigationGroup(children: [
                for (final pair in configured)
                  AppSettingsNavigationRow(
                    compact: true,
                    title: pair.path,
                    value: _db.formatDefaultPlanTimeWithTimezoneLabel(
                      _db.sanitizeDefaultPlanTime(
                        _db.getCategoryRuleById(pair.id)?.defaultPlanTime) ??
                          t(_loc, 'plan_default_time_none'),
                      _db.effectiveTextPlanInputTimezoneForCategory(pair.id),
                    ),
                    onTap: _saving || _selectedCategoryId != null ? null : () => _selectCategory(pair.id),
                    leading: const Icon(AppUiIcons.clock),
                  ),
              ]),
          ],
        ),
      ),
    );
  }
}
