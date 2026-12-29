import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_menu_icons.dart';
import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Live PocketBase outbox health — real state, no simulated connection indicator.
class LifeOsSyncStatusPage extends StatelessWidget {
  const LifeOsSyncStatusPage({
    super.key,
    this.testSync,
    this.testDiagnostics,
    this.testAdmin,
  });

  @visibleForTesting
  final OfflineSyncController? testSync;
  @visibleForTesting
  final SyncDiagnostics? testDiagnostics;
  @visibleForTesting
  final bool Function()? testAdmin;

  @override
  Widget build(BuildContext context) {
    final ru = currentLocale.value.toLowerCase().startsWith('ru');
    final db = DatabaseService.instance;
    final settingsUpdates = testAdmin == null ? db.userSettingsStream : null;
    final sync = testSync ?? db.offlineSync;
    bool canView() => testAdmin?.call() ?? db.canViewAndroidSyncDiagnostics;
    return Theme(
      data: settingsNeutralTheme(context),
      child: Builder(builder: (context) => Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerLowest,
        appBar: AppSettingsBreadcrumbBar(
          parentLabel: ru ? 'О приложении' : 'About',
          title: ru ? 'Диагностика данных' : 'Data diagnostics',
          alignWithSettingsBody: true,
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: ListenableBuilder(
          listenable: sync,
          builder: (context, _) {
            final status = sync.authPaused
                ? (ru ? 'Нужна авторизация' : 'Sign-in required')
                : sync.isOffline
                ? (ru ? 'Нет соединения' : 'Offline')
                : sync.isSyncing
                ? (ru ? 'Синхронизация…' : 'Syncing…')
                : sync.hasBlockingSyncError
                ? (ru ? 'Ошибка синхронизации' : 'Sync error')
                : (ru ? 'Подключено' : 'Connected');
            return AppSettingsPageBody(
              children: [
                AppSettingsNavigationGroup(
                  children: [
                    AppSettingsInfoRow(
                      label: ru ? 'Состояние' : 'Status',
                      value: status,
                    ),
                    AppSettingsInfoRow(
                      label: ru ? 'Ожидают отправки' : 'Pending changes',
                      value: sync.pendingCount.toString(),
                    ),
                  ],
                ),
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  StreamBuilder(
                    stream: settingsUpdates,
                    builder: (_, _) => canView()
                        ? _LatestSyncFailureCard(
                            diagnostics: testDiagnostics ?? db.syncDiagnostics,
                            canView: canView,
                          )
                        : const SizedBox.shrink(),
                  ),
                AppSettingsSectionCard(
                  title: ru ? 'Локальные изменения' : 'Local changes',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(ru
                          ? 'Изменения хранятся локально до подтверждённой отправки на сервер.'
                          : 'Changes remain local until the server confirms delivery.'),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        icon: Icon(AppMenuIcons.icon(AppMenuIconRole.sync)),
                        onPressed: sync.isSyncing ? null : () => unawaited(
                          DatabaseService.instance.flushPendingLocalMutations()),
                        label: Text(ru ? 'Повторить синхронизацию' : 'Retry synchronization'),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      )),
    );
  }
}

class _LatestSyncFailureCard extends StatefulWidget {
  const _LatestSyncFailureCard({
    required this.diagnostics,
    required this.canView,
  });

  final SyncDiagnostics diagnostics;
  final bool Function() canView;

  @override
  State<_LatestSyncFailureCard> createState() => _LatestSyncFailureCardState();
}

class _LatestSyncFailureCardState extends State<_LatestSyncFailureCard> {
  Timer? _timer;
  Duration get _remaining => widget.diagnostics.remainingCooldown;

  @override
  void initState() {
    super.initState();
    widget.diagnostics.addListener(_changed);
    _scheduleTick();
  }

  @override
  void didUpdateWidget(covariant _LatestSyncFailureCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.diagnostics == widget.diagnostics) return;
    oldWidget.diagnostics.removeListener(_changed);
    widget.diagnostics.addListener(_changed);
    _scheduleTick();
  }

  @override
  void dispose() {
    widget.diagnostics.removeListener(_changed);
    _timer?.cancel();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _scheduleTick();
  }

  void _scheduleTick() {
    _timer?.cancel();
    if (_remaining > Duration.zero) {
      _timer = Timer(const Duration(seconds: 1), _changed);
    }
  }

  List<(String, String)> _rows() {
    String label(String key) => t(currentLocale.value, 'sync_diag_$key');
    final failure = widget.diagnostics.latest;
    final time = failure?.at.toUtc().toIso8601String();
    final remaining = _remaining;
    return [
      if (failure != null) ...[
        (label('phase'), label(failure.operation.isRead ? 'read' : 'send')),
        (label('operation'), label(failure.operation.name)),
        (label('http'), failure.httpStatus?.toString() ?? '—'),
        (label('time'), '${time!.split('.').first.replaceFirst('T', ' ')} UTC'),
      ],
      if (remaining > Duration.zero)
        (label('wait'), '${(remaining.inMilliseconds / 1000).ceil()} ${label('seconds')}'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canView()) return const SizedBox.shrink();
    final rows = _rows();
    String label(String key) => t(currentLocale.value, 'sync_diag_$key');
    return AppSettingsSectionCard(
      title: label('latest'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.diagnostics.latest == null) Text(label('none')),
          if (rows.isNotEmpty) ...[
            AppSettingsNavigationGroup(children: [
              for (final (label, value) in rows)
                AppSettingsInfoRow(label: label, value: value),
            ]),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.secondary(
                label: label('copy'),
                onPressed: () async {
                  if (!widget.canView()) return;
                  final text = _rows()
                      .map((row) => '${row.$1}: ${row.$2}').join('\n');
                  if (text.isEmpty) return;
                  await Clipboard.setData(ClipboardData(text: text));
                  if (!context.mounted || !widget.canView()) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(label('copied'))),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

typedef LifeOsExportLoader =
    Future<Map<String, Object?>> Function({
      DateTime? fromDay,
      DateTime? throughDay,
      String? categoryId,
      required Set<String> collections,
    });

typedef LifeOsExportSaver =
    Future<bool> Function(String extension, Uint8List bytes);

/// Settings content only: uses the signed-in session and the shared Settings shell.
class LifeOsDataExportSection extends StatefulWidget {
  const LifeOsDataExportSection({
    super.key,
    this.load,
    this.save,
    this.ownerId,
  });

  final LifeOsExportLoader? load;
  final LifeOsExportSaver? save;
  final String? Function()? ownerId;

  @override
  State<LifeOsDataExportSection> createState() =>
      _LifeOsDataExportSectionState();
}

class _LifeOsDataExportSectionState extends State<LifeOsDataExportSection> {
  final Set<String> _collections = {'records', 'categories', 'tags'};
  DateTime? _from, _through;
  String? _categoryId, _categoryName, _error, _preparedOwner, _saved;
  Map<String, Object?>? _result;
  bool _busy = false;

  bool get _ru => currentLocale.value.toLowerCase().startsWith('ru');
  String _tr(String ru, String en) => _ru ? ru : en;
  String? _owner() => widget.ownerId == null
      ? DatabaseService.instance.currentProfileId
      : widget.ownerId!();
  LifeOsExportLoader get _load =>
      widget.load ?? DatabaseService.instance.exportOwnData;

  Map<String, String> get _labels => {
    'records': _tr('Записи', 'Records'),
    'plans': _tr('Планы и заметки', 'Plans and notes'),
    'categories': _tr('Категории', 'Categories'),
    'tags': _tr('Теги', 'Tags'),
  };

  void _edit(VoidCallback change) => setState(() {
    change();
    _result = null;
    _preparedOwner = null;
    _error = _saved = null;
  });

  String _dateLabel(DateTime? date) => date == null
      ? _tr('Без ограничения', 'Any date')
      : MaterialLocalizations.of(context).formatCompactDate(date);

  Future<void> _pickDate({required bool start}) async {
    final date = await showAppDateOnlyPicker(
      context: context,
      initialDate: (start ? _from : _through) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (!mounted || date == null) return;
    _edit(() {
      if (start) {
        _from = date;
      } else {
        _through = date;
      }
    });
  }

  Future<void> _pickCategory() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final owner = _owner();
    try {
      final result = await _load(collections: {'categories'});
      if (!mounted) return;
      if (owner == null || owner != _owner())
        throw StateError('account changed');
      final paths = Map<String, String>.from(result['category_paths']! as Map);
      final chosen = await showDialog<String>(
        context: context,
        builder: (_) => _ExportCategoryDialog(
          paths: paths,
          selected: _categoryId,
          russian: _ru,
        ),
      );
      if (!mounted || chosen == null) return;
      if (owner != _owner()) throw StateError('account changed');
      _edit(() {
        _categoryId = chosen.isEmpty ? null : chosen;
        _categoryName = paths[chosen];
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = _tr(
            'Не удалось загрузить категории. Попробуйте ещё раз.',
            'Could not load categories. Try again.',
          );
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepare() async {
    final owner = _owner();
    setState(() {
      _error = _saved = null;
      _result = null;
      _preparedOwner = null;
      _busy = true;
    });
    try {
      if (owner == null || owner.isEmpty) throw StateError('signed out');
      final result = await _load(
        fromDay: _from,
        throughDay: _through,
        categoryId: _categoryId,
        collections: Set<String>.of(_collections),
      );
      if (!mounted) return;
      if (owner != _owner()) throw StateError('account changed');
      setState(() {
        _result = result;
        _preparedOwner = owner;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = _tr(
            'Экспорт не завершён. Проверьте подключение и повторите.',
            'Export did not finish. Check your connection and try again.',
          );
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String extension) async {
    final result = _result;
    if (result == null ||
        _preparedOwner == null ||
        _preparedOwner != _owner()) {
      _edit(() {});
      return;
    }
    setState(() {
      _busy = true;
      _saved = _error = null;
    });
    try {
      final content = extension == 'csv'
          ? lifeOsOwnDataCsv(result)
          : const JsonEncoder.withIndent('  ').convert(result);
      final bytes = Uint8List.fromList(utf8.encode(content));
      if (_preparedOwner != _owner()) return;
      final saved = await (widget.save ?? _saveToDevice)(extension, bytes);
      if (mounted && saved)
        setState(() {
          _saved = _tr('Файл экспорта сохранён.', 'Export file saved.');
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = _tr(
            'Не удалось сохранить файл.',
            'Could not save the file.',
          );
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _saveToDevice(String extension, Uint8List bytes) async {
    final mime = extension == 'csv' ? 'text/csv' : 'application/json';
    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: 'LifeOS-export',
        bytes: bytes,
        fileExtension: extension,
        mimeType: MimeType.custom,
        customMimeType: mime,
      );
      return true;
    }
    final location = await FileSaver.instance.saveAs(
      name: 'LifeOS-export',
      bytes: bytes,
      fileExtension: extension,
      mimeType: MimeType.custom,
      customMimeType: mime,
    );
    return location != null && location.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final labels = _labels;
    final result = _preparedOwner != null && _preparedOwner == _owner()
        ? _result
        : null;
    final counts = result?['counts'] as Map?;
    final invalid =
        _from != null && _through != null && _from!.isAfter(_through!);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSettingsSectionCard(
          title: _tr('Параметры экспорта', 'Export options'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _tr(
                  'Скачайте свои данные. Без дат выгружается вся история.',
                  'Download your own data. Leave dates blank to export all history.',
                ),
              ),
              const SizedBox(height: 8),
              AppSettingsNavigationGroup(
                children: [
                  AppSettingsNavigationRow(
                    title: _tr('С даты', 'From date'),
                    value: _dateLabel(_from),
                    compact: true,
                    onTap: _busy ? null : () => _pickDate(start: true),
                  ),
                  AppSettingsNavigationRow(
                    title: _tr('По дату включительно', 'Through date'),
                    value: _dateLabel(_through),
                    compact: true,
                    onTap: _busy ? null : () => _pickDate(start: false),
                  ),
                  AppSettingsNavigationRow(
                    title: _tr('Категория', 'Category'),
                    value:
                        _categoryName ?? _tr('Все категории', 'All categories'),
                    subtitle: _tr(
                      'Записи и планы, включая подкатегории',
                      'Records and plans, including subcategories',
                    ),
                    compact: true,
                    onTap: _busy ? null : _pickCategory,
                  ),
                ],
              ),
              if (_from != null || _through != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton.ghost(
                    label: _tr('Сбросить даты', 'Clear dates'),
                    onPressed: _busy
                        ? null
                        : () => _edit(() {
                            _from = _through = null;
                          }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSettingsSectionCard(
          title: _tr('Типы данных', 'Data types'),
          child: AppSettingsNavigationGroup(
            children: [
              for (final entry in labels.entries)
                AppSettingsControlRow(
                  title: entry.value,
                  value: _collections.contains(entry.key),
                  onChanged: _busy
                      ? null
                      : (enabled) => _edit(() {
                          if (enabled) {
                            _collections.add(entry.key);
                          } else {
                            _collections.remove(entry.key);
                          }
                        }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppSettingsSectionCard(
          title: _tr('Скачать файл', 'Download file'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _tr(
                  'Выгружаются данные, уже сохранённые на сервере.',
                  'Exports include data already saved on the server.',
                ),
              ),
              const SizedBox(height: 8),
              if (invalid || _error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    invalid
                        ? _tr(
                            'Начальная дата позже конечной.',
                            'Start date is after end date.',
                          )
                        : _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              if (counts != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    [
                      for (final entry in labels.entries)
                        if (counts.containsKey(entry.key))
                          '${entry.value}: ${counts[entry.key]}',
                    ].join('\n'),
                  ),
                ),
              if (_saved != null)
                Semantics(liveRegion: true, child: Text(_saved!)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppButton.primary(
                    label: _tr('Подготовить экспорт', 'Prepare export'),
                    loading: _busy && result == null,
                    onPressed: _busy || invalid || _collections.isEmpty
                        ? null
                        : _prepare,
                  ),
                  AppButton.secondary(
                    label: _tr('Скачать CSV', 'Download CSV'),
                    onPressed: result == null || _busy
                        ? null
                        : () => _save('csv'),
                  ),
                  AppButton.secondary(
                    label: _tr('Скачать JSON', 'Download JSON'),
                    onPressed: result == null || _busy
                        ? null
                        : () => _save('json'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExportCategoryDialog extends StatefulWidget {
  const _ExportCategoryDialog({
    required this.paths,
    required this.selected,
    required this.russian,
  });
  final Map<String, String> paths;
  final String? selected;
  final bool russian;

  @override
  State<_ExportCategoryDialog> createState() => _ExportCategoryDialogState();
}

class _ExportCategoryDialogState extends State<_ExportCategoryDialog> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options =
        [
              MapEntry('', widget.russian ? 'Все категории' : 'All categories'),
              ...(widget.paths.entries.toList()..sort(
                (a, b) =>
                    a.value.toLowerCase().compareTo(b.value.toLowerCase()),
              )),
            ]
            .where(
              (entry) =>
                  entry.key.isEmpty ||
                  entry.value.toLowerCase().contains(_query),
            )
            .toList();
    return AlertDialog(
      title: Text(widget.russian ? 'Категория' : 'Category'),
      content: SizedBox(
        width: 440,
        height: 330,
        child: Column(
          children: [
            AppTextField(
              controller: _search,
              variant: AppTextFieldVariant.search,
              hintText: widget.russian
                  ? 'Поиск категорий'
                  : 'Search categories',
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final row = options[index];
                  return AppSettingsSelectionRow(
                    title: row.value,
                    selected: (widget.selected ?? '') == row.key,
                    onTap: () => Navigator.of(context).pop(row.key),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        AppButton.ghost(
          label: widget.russian ? 'Отмена' : 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Produce the same Excel-friendly CSV shape as the standalone export.
String lifeOsOwnDataCsv(Map<String, Object?> result) {
  final collections = Map<String, Object?>.from(result['collections']! as Map);
  final paths = Map<String, String>.from(result['category_paths']! as Map);
  final rows = <Map<String, Object?>>[];
  final keys = <String>{'collection', 'category_path'};
  for (final entry in collections.entries) {
    for (final item in entry.value! as List) {
      final row = Map<String, Object?>.from(item as Map);
      final categoryLink = (row['category_link'] ?? '').toString();
      final categoryKey = categoryLink.isNotEmpty
          ? categoryLink
          : (row['category_id'] ?? '').toString();
      final flat = {
        ...row,
        'collection': entry.key,
        'category_path': paths[categoryKey] ?? '',
      };
      rows.add(flat);
      keys.addAll(flat.keys);
    }
  }
  String cell(Object? value) {
    var text = switch (value) {
      null => '',
      Map() || List() => jsonEncode(value),
      _ => value.toString(),
    };
    if (value is String && RegExp(r'^\s*[=+\-@]').hasMatch(text)) {
      text = "'$text";
    }
    return '"${text.replaceAll('"', '""')}"';
  }

  return '\uFEFF${[keys.map(cell).join(','), ...rows.map((row) => keys.map((key) => cell(row[key])).join(','))].join('\r\n')}';
}
