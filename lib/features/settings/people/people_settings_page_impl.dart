import 'package:counter/core/app_ui_icons.dart';
import 'dart:async';

import 'package:counter/core/shell_adaptive.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:counter/data/people/people_models.dart';
import 'package:counter/data/people/people_service.dart';
import 'package:counter/features/settings/people/people_avatar.dart';
import 'package:counter/features/settings/people/people_person_editor.dart';
import 'package:counter/features/settings/people/people_sources_section.dart';
import 'package:counter/features/settings/people/people_strings.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

enum PeopleSettingsDestination { people, circles, sources }

class PeopleSettingsPage extends StatefulWidget {
  const PeopleSettingsPage({
    super.key,
    this.initialSection = PeopleSettingsDestination.people,
    this.onBackToMenu,
    this.activeTab,
  });

  final PeopleSettingsDestination initialSection;
  final VoidCallback? onBackToMenu;
  final ValueListenable<int>? activeTab;

  @override
  State<PeopleSettingsPage> createState() => _PeopleSettingsPageState();
}

class _PeopleSettingsPageState extends State<PeopleSettingsPage> {
  final PeopleService _service = PeopleService.instance;
  List<LifePerson> _people = const <LifePerson>[];
  List<PeopleCircle> _circles = const <PeopleCircle>[];
  PeopleSettingsDestination _section = PeopleSettingsDestination.people;
  bool _loading = true;
  String? _error;

  String get _locale => currentLocale.value;

  @override
  void initState() {
    super.initState();
    _section = widget.initialSection;
    unawaited(_loadHome());
  }

  Future<void> _loadHome() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final (people, circles) = await _service.fetchPeopleHome();
      people.sort(_personSort);
      circles.sort(_circleSort);
      if (!mounted) return;
      setState(() {
        _people = people;
        _circles = circles;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  int _personSort(LifePerson a, LifePerson b) {
    int rank(PersonRelationshipStatus status) => switch (status) {
          PersonRelationshipStatus.important => 0,
          PersonRelationshipStatus.known => 1,
          PersonRelationshipStatus.reference => 2,
          PersonRelationshipStatus.ignored => 3,
          PersonRelationshipStatus.blocked => 4,
        };
    final byStatus = rank(a.relationshipStatus).compareTo(rank(b.relationshipStatus));
    if (byStatus != 0) return byStatus;
    return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
  }

  int _circleSort(PeopleCircle a, PeopleCircle b) {
    final byOrder = a.sortOrder.compareTo(b.sortOrder);
    return byOrder != 0
        ? byOrder
        : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  void _upsertPerson(LifePerson person) {
    final next = List<LifePerson>.from(_people);
    final index = next.indexWhere((item) => item.recordId == person.recordId);
    if (index >= 0) {
      next[index] = person;
    } else {
      next.add(person);
    }
    next.sort(_personSort);
    setState(() => _people = next);
  }

  Future<void> _showPersonEditor({LifePerson? person}) async {
    final result = await showPeoplePersonEditor(
      context: context,
      service: _service,
      circles: _circles,
      locale: _locale,
      person: person,
    );
    if (!mounted || result == null) return;
    if (result.person != null) {
      _upsertPerson(result.person!);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(peopleT(_locale, 'saved'))),
      );
      return;
    }
    final archivedId = result.archivedRecordId;
    if (archivedId != null) {
      setState(() {
        _people = _people
            .where((item) => item.recordId != archivedId)
            .toList(growable: false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final embeddedInShell = widget.onBackToMenu != null;
    final desktop = shellUsesSideNavigation(MediaQuery.sizeOf(context).width);
    final page = Theme(
      data: settingsNeutralTheme(context),
      child: Scaffold(
        appBar: embeddedInShell && desktop ? null : AppSettingsBreadcrumbBar(
          parentLabel: _locale.toLowerCase().startsWith('ru')
              ? 'Настройки' : 'Settings',
          title: peopleT(_locale, 'title'),
          onBack: widget.onBackToMenu ??
              () => Navigator.of(context).maybePop(),
          actions: [
            IconButton(
              tooltip: peopleT(_locale, 'refresh'),
              onPressed: _loading ? null : () => unawaited(_loadHome()),
              icon: const Icon(AppUiIcons.arrowClockwise),
            ),
          ],
        ),
        body: AppSettingsPageBody(
          children: [
            if (embeddedInShell && desktop) ...[
              Row(children: [
                Expanded(
                  child: Text(
                    peopleT(_locale, 'title'),
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: peopleT(_locale, 'refresh'),
                  onPressed: _loading ? null : () => unawaited(_loadHome()),
                  icon: const Icon(AppUiIcons.arrowClockwise),
                ),
              ]),
              const SizedBox(height: 12),
            ],
            Text(
              peopleT(_locale, 'subtitle'),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<PeopleSettingsDestination>(
              segments: <ButtonSegment<PeopleSettingsDestination>>[
                ButtonSegment<PeopleSettingsDestination>(
                  value: PeopleSettingsDestination.people,
                  icon: const Icon(AppUiIcons.people),
                  label: Text(peopleT(_locale, 'tab_people')),
                ),
                ButtonSegment<PeopleSettingsDestination>(
                  value: PeopleSettingsDestination.circles,
                  icon: const Icon(AppUiIcons.connected),
                  label: Text(peopleT(_locale, 'tab_circles')),
                ),
                ButtonSegment<PeopleSettingsDestination>(
                  value: PeopleSettingsDestination.sources,
                  icon: const Icon(AppUiIcons.arrowBidirectionalLeftRight),
                  label: Text(peopleT(_locale, 'tab_sources')),
                ),
              ],
              selected: <PeopleSettingsDestination>{_section},
              onSelectionChanged: (selected) {
                if (selected.isNotEmpty) {
                  setState(() => _section = selected.first);
                }
              },
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: AppLoading(),
              )
            else if (_error != null)
              _InlineError(
                message: peopleT(_locale, 'load_failed'),
                detail: _error,
                onRetry: _loadHome,
              )
            else
              switch (_section) {
                PeopleSettingsDestination.people => _buildPeople(context),
                PeopleSettingsDestination.circles => _buildCircles(context),
                PeopleSettingsDestination.sources => PeopleSourcesSection(
                    locale: _locale,
                    people: _people,
                    onPersonLinked: _upsertPerson,
                  ),
              },
          ],
        ),
      ),
    );

    final tab = widget.activeTab;
    if (tab == null || !embeddedInShell) return page;
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      builder: (context, selectedTab, _) => PopScope(
        canPop: selectedTab != 8,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && selectedTab == 8) widget.onBackToMenu?.call();
        },
        child: page,
      ),
    );
  }

  Widget _buildPeople(BuildContext context) {
    final visible = _people
        .where((person) =>
            !person.archived &&
            person.relationshipStatus != PersonRelationshipStatus.ignored &&
            person.relationshipStatus != PersonRelationshipStatus.blocked)
        .toList(growable: false);
    final circleById = <String, PeopleCircle>{
      for (final circle in _circles) circle.recordId: circle,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton.primary(
            label: peopleT(_locale, 'add_person'),
            icon: AppUiIcons.personAdd,
            onPressed: () => unawaited(_showPersonEditor()),
          ),
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          AppSettingsSectionCard(
            title: peopleT(_locale, 'no_people'),
            child: Text(
              peopleT(_locale, 'no_people_hint'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          )
        else
          for (final person in visible)
            _PersonCard(
              person: person,
              relationshipLabels: _relationshipLabels(person),
              birthdayLabel: _birthdayLabel(person),
              circleNames: <String>[
                for (final id in person.circleRecordIds)
                  if (circleById[id] != null) circleById[id]!.name,
              ],
              onTap: () => unawaited(_showPersonEditor(person: person)),
            ),
      ],
    );
  }

  Widget _buildCircles(BuildContext context) {
    final countByCircle = <String, int>{};
    for (final person in _people) {
      if (person.archived ||
          person.relationshipStatus == PersonRelationshipStatus.ignored ||
          person.relationshipStatus == PersonRelationshipStatus.blocked) {
        continue;
      }
      for (final circleId in person.circleRecordIds) {
        countByCircle[circleId] = (countByCircle[circleId] ?? 0) + 1;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton.primary(
            label: peopleT(_locale, 'add_circle'),
            icon: AppUiIcons.add,
            onPressed: () => unawaited(_showCircleEditor()),
          ),
        ),
        const SizedBox(height: 16),
        if (_circles.isEmpty)
          AppSettingsSectionCard(
            title: peopleT(_locale, 'no_circles'),
            child: Text(
              peopleT(_locale, 'no_circles_hint'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          )
        else
          for (final circle in _circles)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const CircleAvatar(child: Icon(AppUiIcons.connected)),
                title: Text(circle.name),
                subtitle: Text(
                  peopleTf(
                    _locale,
                    'people_count',
                    countByCircle[circle.recordId] ?? 0,
                  ),
                ),
                onTap: () => unawaited(_showCircleEditor(circle: circle)),
                trailing: const Icon(AppUiIcons.chevronRightDirectional),
              ),
            ),
      ],
    );
  }

  Future<void> _showCircleEditor({PeopleCircle? circle}) async {
    final controller = TextEditingController(text: circle?.name ?? '');
    var saving = false;
    String? error;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> save() async {
              final name = controller.text.trim();
              if (name.isEmpty) {
                setDialogState(() => error = peopleT(_locale, 'required_name'));
                return;
              }
              setDialogState(() {
                saving = true;
                error = null;
              });
              try {
                final saved = circle == null
                    ? await _service.createCircle(name)
                    : await _service.renameCircle(
                        recordId: circle.recordId,
                        name: name,
                      );
                if (!mounted) return;
                final next = List<PeopleCircle>.from(_circles);
                final index = next.indexWhere(
                  (item) => item.recordId == saved.recordId,
                );
                if (index >= 0) {
                  next[index] = saved;
                } else {
                  next.add(saved);
                }
                next.sort(_circleSort);
                setState(() => _circles = next);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (_) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    saving = false;
                    error = peopleT(_locale, 'save_failed');
                  });
                }
              }
            }

            Future<void> archive() async {
              if (circle == null) return;
              setDialogState(() => saving = true);
              try {
                await _service.archiveCircle(circle.recordId);
                if (!mounted) return;
                setState(() {
                  _circles = _circles
                      .where((item) => item.recordId != circle.recordId)
                      .toList(growable: false);
                });
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (_) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    saving = false;
                    error = peopleT(_locale, 'save_failed');
                  });
                }
              }
            }

            return AlertDialog(
              title: Text(
                peopleT(_locale, circle == null ? 'add_circle' : 'edit_circle'),
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: controller,
                      autofocus: true,
                      enabled: !saving,
                      labelText: peopleT(_locale, 'circle_name'),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                if (circle != null)
                  AppButton.destructive(
                    label: peopleT(_locale, 'archive'),
                    onPressed: saving ? null : () => unawaited(archive()),
                  ),
                AppButton.ghost(
                  label: peopleT(_locale, 'cancel'),
                  onPressed: saving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                ),
                AppButton.primary(
                  label: peopleT(_locale, 'save'),
                  loading: saving,
                  onPressed: saving ? null : () => unawaited(save()),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  List<String> _relationshipLabels(LifePerson person) {
    final metaRaw = person.sourceRefs['_lifeos'];
    if (metaRaw is! Map) return const <String>[];
    final relationshipsRaw = metaRaw['relationships'];
    if (relationshipsRaw is! List) return const <String>[];
    final seen = <String>{};
    return <String>[
      for (final value in relationshipsRaw)
        if (value.toString().trim().isNotEmpty &&
            seen.add(value.toString().trim()))
          value.toString().trim(),
    ];
  }

  String _birthdayLabel(LifePerson person) {
    if (!person.hasBirthday) return peopleT(_locale, 'birthday_unknown');
    final month = person.birthdayMonth!;
    final day = person.birthdayDay!;
    final year = person.birthdayYear;
    if (_locale.toLowerCase().startsWith('ru')) {
      return year == null
          ? '$day.${month.toString().padLeft(2, '0')}'
          : '$day.${month.toString().padLeft(2, '0')}.$year';
    }
    return year == null ? '$month/$day' : '$month/$day/$year';
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.person,
    required this.relationshipLabels,
    required this.birthdayLabel,
    required this.circleNames,
    required this.onTap,
  });

  final LifePerson person;
  final List<String> relationshipLabels;
  final String birthdayLabel;
  final List<String> circleNames;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              PeopleAvatar(
                name: person.displayName,
                imageUrl: person.avatarUrl,
                radius: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.displayName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        for (final relationship in relationshipLabels)
                          Text(
                            relationship,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        Text(
                          birthdayLabel,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (person.primaryPhone.isNotEmpty)
                          Text(
                            person.primaryPhone,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    if (circleNames.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final circle in circleNames)
                            Chip(
                              label: Text(circle),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(AppUiIcons.chevronRightDirectional),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({
    required this.message,
    required this.onRetry,
    this.detail,
  });

  final String message;
  final String? detail;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppSettingsSectionCard(
      title: message,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (detail != null && detail!.isNotEmpty) ...[
            Text(
              detail!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
          ],
          AppButton.secondary(
            label: peopleT(currentLocale.value, 'retry'),
            icon: AppUiIcons.arrowClockwise,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
