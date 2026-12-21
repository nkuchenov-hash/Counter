import 'package:counter/core/app_snackbar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

// --- Time helpers (Planetary: UTC + profile offset). Used by sheets. ---
/// Calendar date for UI (localized month/day per [currentLocale]).
String formatDate(DateTime date) =>
    DateFormat.yMMMd(currentLocale.value).format(date);
String formatTimeOfDay(DateTime dt) =>
    DateFormat.Hm(currentLocale.value).format(dt);
DateTime utcToDisplay(DateTime utc) =>
    DatabaseService.instance.applyUserOffset(utc);
DateTime displayToUtc(DateTime displayNaive) =>
    DatabaseService.instance.displayTimeToUtc(displayNaive);
DateTime displayNow() =>
    DatabaseService.instance.applyUserOffset(DatabaseService.getPlanetaryNow());

/// Keep the existing native post-Save feedback separate from Web preflight.
Future<void> reportNativeRecordConflictAfterSave(
  BuildContext context, String key, DateTime startUtc, DateTime endUtc,
) => Future<void>(() {
  final conflict = DatabaseService.instance.findFirstOverlappingRecordInCache(
    startUtc, endUtc, excludeRecordId: key,
  );
  if (!context.mounted || conflict == null) return;
  final loc = currentLocale.value;
  final title = (conflict['title'] ?? '').toString().trim();
  final label = title.isNotEmpty ? title : t(loc, 'untitled');
  AppSnack.warning(t(loc, 'time_conflict_with_title').replaceFirst('%s', label));
});
