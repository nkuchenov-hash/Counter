import 'dart:async';

import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/data/models.dart';
import 'package:counter/l10n/category_db_display.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:counter/shared/categories/picker/create_category_from_picker.dart';
import 'package:counter/shared/categories/tree/category_tree_body.dart';
import 'package:counter/shared/categories/tree/category_tree_filter.dart';
import 'package:flutter/material.dart';

export 'package:counter/shared/categories/picker/category_picker_models.dart'
    show
        CategoryTreeSheetAll,
        CategoryTreeSheetPicked,
        CategoryTreeSheetResult,
        categoryPickerAddInsideLabel,
        categoryPickerBottomAddKey,
        categoryPickerCreateListTile,
        categoryPickerFolderAddKey,
        categoryPickerRowAddKey,
        categoryPickerTopAddKey,
        categoryTreeNodeShowsPickerAddChild;
export 'package:counter/shared/categories/tree/category_tree_filter.dart'
    show
        categoryBranchOpacityForSelection,
        filterCategoryRootsForPickerSearch;

String _labelForRule(CategoryRule r) {
  final loc = currentLocale.value;
  final raw =
      (r.localizedNames?[loc] ?? r.localizedNames?['en'] ?? r.name).trim();
  return localizeCategoryDbSegment(raw, loc);
}

Future<CategoryTreeSheetResult?> showCategoryTreeSheet(
  BuildContext context, {
  int? initialCategoryId,
  bool showAllCategoriesRow = false,
  bool allowCreate = true,
}) {
  return showModalBottomSheet<CategoryTreeSheetResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    builder: (ctx) {
      final sheetHeight =
          (MediaQuery.sizeOf(ctx).height * 0.82).clamp(320.0, 720.0);
      return Theme(
        data: settingsNeutralTheme(ctx),
        child: SizedBox(
          height: sheetHeight,
          child: _CategoryTreePickerSheet(
            initialCategoryId: initialCategoryId,
            showAllCategoriesRow: showAllCategoriesRow,
            allowCreate: allowCreate,
          ),
        ),
      );
    },
  );
}

class _CategoryTreePickerSheet extends StatefulWidget {
  const _CategoryTreePickerSheet({
    required this.initialCategoryId,
    required this.showAllCategoriesRow,
    required this.allowCreate,
  });

  final int? initialCategoryId;
  final bool showAllCategoriesRow;
  final bool allowCreate;

  @override
  State<_CategoryTreePickerSheet> createState() =>
      _CategoryTreePickerSheetState();
}

class _CategoryTreePickerSheetState extends State<_CategoryTreePickerSheet> {
  late final TextEditingController _searchController;
  StreamSubscription<List<CategoryRule>>? _catSub;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text);
    });
    _catSub = CategoryTreeSource.watchCategories().listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _catSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<CategoryRule> get _visibleRoots {
    final roots = CategoryTreeSource.childrenOf(null);
    return filterCategoryRootsForPickerSearch(roots, _query, _labelForRule);
  }

  bool get _hasSearchMatch => _visibleRoots.isNotEmpty;

  bool get _canCreate =>
      widget.allowCreate && categoryCreateFromPickerAllowed();

  String? get _offlineCreateHint {
    if (_canCreate) return null;
    return t(currentLocale.value, 'category_create_requires_connection');
  }

  Future<void> _createCategory({
    String? initialName,
    required CategoryPickerCreateTarget target,
  }) async {
    final id = await showCreateCategoryFromPickerDialog(
      context,
      initialName: initialName,
      target: target,
    );
    if (!mounted || id == null) return;
    Navigator.of(context).pop(CategoryTreeSheetPicked(id));
  }

  void _onRootAddCategory() {
    unawaited(_createCategory(target: const CategoryPickerCreateTarget.root()));
  }

  void _onPickerAddChild(CategoryRule parent) {
    unawaited(
      _createCategory(
        target: CategoryPickerCreateTarget.child(
          parentLocalId: parent.id,
          parentDisplayName: _labelForRule(parent),
        ),
      ),
    );
  }

  void _selectCategory(int id) {
    Navigator.of(context).pop(CategoryTreeSheetPicked(id));
  }

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final roots = _visibleRoots;
    final trimmedQuery = _query.trim();
    final showNamedCreate =
        widget.allowCreate && trimmedQuery.isNotEmpty && !_hasSearchMatch;
    final offlineHint = widget.allowCreate ? _offlineCreateHint : null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              t(loc, 'category_label'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: AppTextField(
              controller: _searchController,
              variant: AppTextFieldVariant.search,
              hintText: t(loc, 'category_label'),
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          if (widget.allowCreate)
            categoryPickerCreateListTile(
              key: categoryPickerTopAddKey,
              label: t(loc, 'category_picker_add_root'),
              subtitle: offlineHint,
              onTap: _canCreate ? _onRootAddCategory : null,
            ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              children: [
                if (widget.showAllCategoriesRow)
                  ListTile(
                    title: Text(t(loc, 'lists_filter_all')),
                    leading: const Icon(Icons.filter_alt_off_rounded),
                    onTap: () =>
                        Navigator.of(context).pop(CategoryTreeSheetAll()),
                  ),
                if (showNamedCreate)
                  categoryPickerCreateListTile(
                    key: const ValueKey<String>('category_picker_named_create'),
                    label: t(loc, 'category_picker_create_named')
                        .replaceFirst('%s', trimmedQuery),
                    subtitle: offlineHint,
                    onTap: _canCreate
                        ? () => unawaited(
                              _createCategory(
                                initialName: trimmedQuery,
                                target: const CategoryPickerCreateTarget.root(),
                              ),
                            )
                        : null,
                  ),
                if (roots.isEmpty && !showNamedCreate)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      t(loc, 'category_picker_empty_hint'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  )
                else
                  CategoryTreeBody(
                    roots: roots,
                    selectedCategoryId: widget.initialCategoryId,
                    expandSelectionPath: false,
                    expandAll:
                        categoryPickerSearchExpandsFilteredTree(trimmedQuery),
                    onSelect: _selectCategory,
                    showEditChrome: false,
                    showPickerCreateChrome: widget.allowCreate,
                    onPickerAddChild: _canCreate ? _onPickerAddChild : null,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (widget.allowCreate)
            categoryPickerCreateListTile(
              key: categoryPickerBottomAddKey,
              label: t(loc, 'category_picker_add_root'),
              subtitle: offlineHint,
              onTap: _canCreate ? _onRootAddCategory : null,
            ),
        ],
      ),
    );
  }
}

Future<Set<int>?> showCategoryTreeMultiPicker(
  BuildContext context, {
  Set<int> initialCategoryIds = const <int>{},
}) {
  return showModalBottomSheet<Set<int>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
    builder: (ctx) {
      final sheetHeight =
          (MediaQuery.sizeOf(ctx).height * 0.82).clamp(320.0, 720.0);
      return Theme(
        data: settingsNeutralTheme(ctx),
        child: SizedBox(
          height: sheetHeight,
          child: _CategoryTreeMultiPickerSheet(
          initialCategoryIds: initialCategoryIds,
          ),
        ),
      );
    },
  );
}

class _CategoryTreeMultiPickerSheet extends StatefulWidget {
  const _CategoryTreeMultiPickerSheet({required this.initialCategoryIds});

  final Set<int> initialCategoryIds;

  @override
  State<_CategoryTreeMultiPickerSheet> createState() =>
      _CategoryTreeMultiPickerSheetState();
}

class _CategoryTreeMultiPickerSheetState
    extends State<_CategoryTreeMultiPickerSheet> {
  late final TextEditingController _searchController;
  late Set<int> _selectedIds;
  StreamSubscription<List<CategoryRule>>? _catSub;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedIds = Set<int>.from(widget.initialCategoryIds);
    _searchController = TextEditingController()
      ..addListener(() => setState(() => _query = _searchController.text));
    _catSub = CategoryTreeSource.watchCategories().listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _catSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<CategoryRule> get _visibleRoots => filterCategoryRootsForPickerSearch(
        CategoryTreeSource.childrenOf(null),
        _query,
        _labelForRule,
      );

  bool get _canCreate => categoryCreateFromPickerAllowed();

  Future<void> _createCategory({
    String? initialName,
    required CategoryPickerCreateTarget target,
  }) async {
    final id = await showCreateCategoryFromPickerDialog(
      context,
      initialName: initialName,
      target: target,
    );
    if (!mounted || id == null) return;
    setState(() => _selectedIds.add(id));
  }

  void _toggle(int id, [bool? checked]) {
    setState(() {
      final next = checked ?? !_selectedIds.contains(id);
      if (next) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final roots = _visibleRoots;
    final trimmedQuery = _query.trim();
    final showNamedCreate = trimmedQuery.isNotEmpty && roots.isEmpty;
    final offlineHint = _canCreate
        ? null
        : t(loc, 'category_create_requires_connection');
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Text(
              t(loc, 'category_label'),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: AppTextField(
              controller: _searchController,
              variant: AppTextFieldVariant.search,
              hintText: t(loc, 'category_label'),
              textCapitalization: TextCapitalization.sentences,
            ),
          ),
          if (widget.allowCreate)
            categoryPickerCreateListTile(
              key: categoryPickerTopAddKey,
              label: t(loc, 'category_picker_add_root'),
              subtitle: offlineHint,
              onTap: _canCreate
                  ? () => unawaited(
                        _createCategory(
                          target: const CategoryPickerCreateTarget.root(),
                        ),
                      )
                  : null,
            ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              children: [
                if (showNamedCreate)
                  categoryPickerCreateListTile(
                    key: const ValueKey<String>(
                      'category_multi_picker_named_create',
                    ),
                    label: t(loc, 'category_picker_create_named')
                        .replaceFirst('%s', trimmedQuery),
                    subtitle: offlineHint,
                    onTap: _canCreate
                        ? () => unawaited(
                              _createCategory(
                                initialName: trimmedQuery,
                                target: const CategoryPickerCreateTarget.root(),
                              ),
                            )
                        : null,
                  ),
                if (roots.isEmpty && !showNamedCreate)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      t(loc, 'category_picker_empty_hint'),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  CategoryTreeBody(
                    roots: roots,
                    selectedCategoryId: null,
                    checkedCategoryIds: _selectedIds,
                    onCheckedChanged: _toggle,
                    expandSelectionPath: false,
                    expandAll:
                        categoryPickerSearchExpandsFilteredTree(trimmedQuery),
                    onSelect: (id) => _toggle(id),
                    showEditChrome: false,
                    showPickerCreateChrome: true,
                    onPickerAddChild: _canCreate
                        ? (parent) => unawaited(
                              _createCategory(
                                target: CategoryPickerCreateTarget.child(
                                  parentLocalId: parent.id,
                                  parentDisplayName: _labelForRule(parent),
                                ),
                              ),
                            )
                        : null,
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    MaterialLocalizations.of(context).cancelButtonLabel,
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    Set<int>.unmodifiable(_selectedIds),
                  ),
                  child: Text(MaterialLocalizations.of(context).okButtonLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Picker sheet: returns chosen category id, or null if dismissed unchanged.
Future<int?> showCategoryTreePicker(
  BuildContext context, {
  int? initialCategoryId,
}) async {
  final r = await showCategoryTreeSheet(
    context,
    initialCategoryId: initialCategoryId,
    showAllCategoriesRow: false,
  );
  if (r is CategoryTreeSheetPicked) return r.id;
  return null;
}

/// Form field: tap opens tree sheet; displays breadcrumb path text.
class CategoryTreeFormField extends StatelessWidget {
  const CategoryTreeFormField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.decoration,
    this.enabled = true,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final InputDecoration decoration;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final pathText = value != null && CategoryTreeSource.exists(value!)
        ? CategoryTreeSource.pathLabel(value!)
        : null;

    return InkWell(
      onTap: !enabled
          ? null
          : () async {
              final r = await showCategoryTreeSheet(
                context,
                initialCategoryId: value,
                showAllCategoriesRow: false,
              );
              if (r is CategoryTreeSheetPicked) {
                onChanged(r.id);
              }
            },
      borderRadius: BorderRadius.circular(4),
      child: InputDecorator(
        decoration: decoration,
        isEmpty: pathText == null || pathText.isEmpty,
        child: Row(
          children: [
            Expanded(
              child: Text(
                pathText ?? decoration.hintText ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: pathText == null
                          ? Theme.of(context).hintColor
                          : null,
                    ),
              ),
            ),
            Icon(
              Icons.arrow_drop_down_rounded,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}