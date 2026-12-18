part of 'planning_page.dart';

/// Stable unique key for list tiles. Never use bare `id` alone — Noco `id` can be 0 for
/// multiple rows before sync, which duplicates [ValueKey]s and crashes the Time grid.
String _planKey(PlanningTask t) {
  final p = t.planRowIdForBackend.trim();
  final biz = t.planRowId?.trim() ?? '';
  if (biz.isNotEmpty && !p.startsWith('virt-') &&
      !biz.startsWith('optimistic-') && t.recurrenceInstanceDateKey == null) {
    return biz;
  }
  if (p.isNotEmpty) return p;
  return 'plan-fallback-${t.id}-${t.order}-${t.dateKey}-${t.categoryId}-${t.title}';
}
