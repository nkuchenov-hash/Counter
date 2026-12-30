// ---------------------------------------------------------------------------
// TAG MANAGER — CRUD for @DATA_MAP `tags` (user_id, tag_id, name, color, icon, sort_order).
// UI_ISOLATION: strings via t(); HTTP only via DatabaseService.
// ---------------------------------------------------------------------------

import 'package:counter/core/app_ui_icons.dart';
import 'dart:async';

import 'package:counter/core/app_snackbar.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/core/tag_contrast.dart';
import 'package:counter/core/category_color_palette.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_state_views.dart';

/// One semantic palette for the whole app. This only changes the color
/// choices offered for NEW tags; stored tag.color and the special yellow-tag
/// contrast/alpha behavior remain untouched, including legacy custom hexes.
List<String> get kTagManagerPalette => kLifeTagColorPresets;

class TagManagerPage extends StatefulWidget {
  const TagManagerPage({
    super.key,
    this.embeddedInHub = false,
    this.pocketTagDomain = 'plan',
    this.standaloneTitle,
    this.backLabel,
  });

  /// When true, no [AppBar] — shown as a tab in the unified tag settings screen.
  final bool embeddedInHub;

  /// PocketBase `tags.domain` for list vs plan ecosystem (`plan` | `list`).
  final String pocketTagDomain;
  final String? standaloneTitle;
  final String? backLabel;

  @override
  State<TagManagerPage> createState() => _TagManagerPageState();
}

class _TagManagerPageState extends State<TagManagerPage> {
  List<Tag> _tags = [];
  bool _loading = true;
  StreamSubscription<void>? _catalogSubscription;

  @override
  void initState() {
    super.initState();
    _tags = DatabaseService.instance.cachedTagsForScope(_tagScope);
    _loading = !DatabaseService.instance.tagCatalogKnown;
    _catalogSubscription = DatabaseService.instance.tagsCatalogUpdated.listen((_) {
      if (mounted) setState(() {
        _tags = DatabaseService.instance.cachedTagsForScope(_tagScope);
      });
    });
    if (_loading) unawaited(_reload());
  }

  @override
  void dispose() {
    unawaited(_catalogSubscription?.cancel());
    super.dispose();
  }

  TagCatalogScope get _tagScope =>
      widget.pocketTagDomain.trim().toLowerCase() == 'list'
          ? TagCatalogScope.list
          : TagCatalogScope.plan;

  Future<void> _reload() async {
    setState(() => _loading = _tags.isEmpty && !DatabaseService.instance.tagCatalogKnown);
    final list =
        await DatabaseService.instance.fetchTagsForCurrentUser(scope: _tagScope);
    if (!mounted) return;
    setState(() {
      _tags = list;
      _loading = false;
    });
  }

  String _initialColorHex(Tag? existing) {
    final c = existing?.color?.trim();
    if (c != null && c.length >= 7 && c.startsWith('#')) {
      final color = parseTagDisplayColor(c, tagName: existing?.name ?? '');
      if (color != null) {
        return '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      }
    }
    return kTagManagerPalette.first;
  }

  String _initialIconKey(Tag? existing) {
    final ik = existing?.icon?.trim();
    if (ik != null && kTagManagerIconKeys.contains(ik)) return ik;
    return kTagManagerIconKeys.first;
  }

  /// [existing] null = create; non-null = edit (PATCH via [DatabaseService.patchTagForCurrentUser]).
  Future<void> _presentTagEditor({Tag? existing}) async {
    final loc = currentLocale.value;
    final nameCtrl =
        TextEditingController(text: existing?.name ?? '');
    var pickedColor = _initialColorHex(existing);
    var pickedIcon = _initialIconKey(existing);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setD) {
            return AlertDialog(
              title: Text(t(
                loc,
                existing == null
                    ? 'tag_create_dialog_title'
                    : 'tag_edit_dialog_title',
              )),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: nameCtrl,
                      autofocus: true,
                      labelText: t(loc, 'tag_name_label'),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 12),
                    Text(t(loc, 'tag_pick_color'),
                        style: Theme.of(ctx).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        // An existing legacy/custom tag retains its exact
                        // saved color, even when it is outside new presets.
                        if (existing?.color != null &&
                            !kTagManagerPalette.contains(_initialColorHex(existing)))
                          InkWell(
                            key: const ValueKey('tag-legacy-color-choice'),
                            onTap: () => setD(() => pickedColor = _initialColorHex(existing)),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: parseTagHexColor(existing!.color),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Theme.of(ctx).colorScheme.primary,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        for (final c in kTagManagerPalette)
                          InkWell(
                            onTap: () => setD(() => pickedColor = c),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: parseTagHexColor(c),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: pickedColor == c
                                      ? Theme.of(ctx).colorScheme.primary
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(t(loc, 'tag_pick_icon'),
                        style: Theme.of(ctx).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final ik in kTagManagerIconKeys)
                          IconButton.filledTonal(
                            onPressed: () => setD(() => pickedIcon = ik),
                            style: IconButton.styleFrom(
                              backgroundColor: pickedIcon == ik
                                  ? Theme.of(ctx).colorScheme.primaryContainer
                                  : null,
                            ),
                            icon: Icon(iconForTagKey(ik)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(t(loc, 'cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(t(loc, existing == null ? 'add' : 'save')),
                ),
              ],
            );
          },
        );
      },
    );
    final name = nameCtrl.text.trim();
    nameCtrl.dispose();
    if (ok != true || !mounted) return;
    if (name.isEmpty) return;

    if (existing == null) {
      final created = await DatabaseService.instance.createTagForCurrentUser(
        name: name,
        colorHex: pickedColor,
        iconKey: pickedIcon,
        domain: widget.pocketTagDomain.trim().toLowerCase() == 'list'
            ? 'list'
            : 'plan',
      );
      if (!mounted) return;
      if (created == null) {
        AppSnack.failed();
        return;
      }
      AppSnack.saved();
      await _reload();
      return;
    }

    final pbr = existing.pbRecordId?.trim() ?? '';
    if (pbr.isEmpty) {
      AppSnack.failed();
      return;
    }
    final patchOk = await DatabaseService.instance.patchTagForCurrentUser(
      pocketRecordId: pbr,
      name: name,
      colorHex: pickedColor,
      iconKey: pickedIcon,
    );
    if (!mounted) return;
    if (!patchOk) {
      AppSnack.failed();
      return;
    }
    AppSnack.saved();
    await _reload();
  }

  Future<void> _confirmDelete(Tag tag) async {
    final pbr = tag.pbRecordId?.trim() ?? '';
    if (pbr.isEmpty) {
      AppSnack.failed();
      return;
    }
    final loc = currentLocale.value;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t(loc, 'tag_delete_title')),
       content: Text(
          t(loc, 'tag_delete_body').replaceFirst('%s', tag.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t(loc, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t(loc, 'delete')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    final delOk = await DatabaseService.instance.deleteTagByPocketRecordId(pbr);
    if (!mounted) return;
    if (delOk) {
      AppSnack.deleted();
      await _reload();
    } else {
      AppSnack.failed();
    }
  }

  /// Indices match [_tags] only — the reorder hint lives above [ReorderableListView], not in it.
  void _onReorder(int oldIndex, int newIndex) {
    if (_tags.length < 2) return;
    if (oldIndex < 0 || oldIndex >= _tags.length) return;
    if (newIndex < 0 || newIndex > _tags.length) return;
    var ni = newIndex;
    if (oldIndex < ni) ni -= 1;
    if (ni < 0 || ni >= _tags.length) return;

    final previous = List<Tag>.from(_tags);
    final row = previous[oldIndex];
    final reordered = List<Tag>.from(previous);
    reordered.removeAt(oldIndex);
    reordered.insert(ni, row);
    final withSortOrder = <Tag>[
      for (var i = 0; i < reordered.length; i++)
        reordered[i].copyWith(sortOrder: i),
    ];
    setState(() => _tags = withSortOrder);
    unawaited(_persistReorderedTags(previous, withSortOrder));
  }

  Future<void> _persistReorderedTags(
    List<Tag> previousUiOrder,
    List<Tag> ordered,
  ) async {
    final ok = await DatabaseService.instance
        .persistTagsSortOrderForCurrentUser(ordered);
    if (!mounted) return;
    if (ok) return;
    setState(() => _tags = List<Tag>.from(previousUiOrder));
    AppSnack.failed();
  }

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      appBar: widget.embeddedInHub
          ? null
          : AppSettingsBreadcrumbBar(
              parentLabel: widget.backLabel ?? t(loc, 'settings'),
              title: widget.standaloneTitle ?? t(loc, 'tag_manager_title'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
      floatingActionButton: widget.embeddedInHub
          ? null
          : FloatingActionButton.extended(
              onPressed: _loading ? null : () => _presentTagEditor(existing: null),
              icon: const Icon(AppUiIcons.add),
              label: Text(t(loc, 'tag_create')),
            ),
      body: _loading
          ? const AppLoading()
          : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t(loc, 'tag_manager_reorder_hint'),
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                          if (widget.embeddedInHub) ...[
                            const SizedBox(width: 12),
                            AppButton(
                              label: t(loc, 'tag_create'),
                              icon: AppUiIcons.add,
                              onPressed: () => _presentTagEditor(existing: null),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      child: _tags.isEmpty && !DatabaseService.instance.tagCatalogKnown
                          ? AppErrorState(
                              message: t(loc, 'offline_sync_error'),
                              onRetry: _reload,
                            )
                          : _tags.isEmpty
                          ? AppEmptyState(
                              message: t(loc, 'tag_manager_empty'),
                              icon: AppUiIcons.tag,
                            )
                          : ReorderableListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        buildDefaultDragHandles: false,
                        itemCount: _tags.length,
                        onReorder: _onReorder,
                        itemBuilder: (ctx, i) {
                          final tag = _tags[i];
                          final c =
                              parseTagDisplayColor(tag.color, tagName: tag.name) ?? scheme.primary;
                          final avatarPlate =
                              tagManagerAvatarPlate(c, scheme.surface);
                          final avatarFg = tagVibrantForeground(c, surface: scheme.surface);
                          return ReorderableDragStartListener(
                            key: ValueKey<Object>(
                              tag.pbRecordId ?? 'tag-${tag.tagId}',
                            ),
                            index: i,
                            child: Material(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.vertical(
                                top: i == 0
                                    ? const Radius.circular(20)
                                    : Radius.zero,
                                bottom: i == _tags.length - 1
                                    ? const Radius.circular(20)
                                    : Radius.zero,
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListTile(
                                    contentPadding:
                                        const EdgeInsets.symmetric(horizontal: 20),
                                    minTileHeight: 70,
                                leading: CircleAvatar(
                                  radius: 20,
                                  backgroundColor: avatarPlate,
                                  foregroundColor: avatarFg,
                                  child: Icon(
                                      iconForTagKey(tag.icon), size: 22),
                                ),
                                title: Text(tag.name),
                                subtitle: Text('#${tag.tagId}'),
                                onTap: () => _presentTagEditor(existing: tag),
                                trailing: IconButton(
                                  tooltip: t(loc, 'delete'),
                                  icon: Icon(AppUiIcons.delete,
                                      color: scheme.onSurfaceVariant),
                                  onPressed: () => _confirmDelete(tag),
                                ),
                                  ),
                                  if (i != _tags.length - 1)
                                    Divider(
                                      height: 1,
                                      indent: 76,
                                      endIndent: 20,
                                      color: scheme.outlineVariant,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
