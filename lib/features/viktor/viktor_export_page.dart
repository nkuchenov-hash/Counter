import 'dart:convert';
import 'dart:typed_data';

import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/data/ai/viktor_data_export.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';

/// Shared screen for Settings and Viktor. The server data never enters the
/// model context. Only an export receipt is returned to the conversation.
class ViktorExportPage extends StatefulWidget {
  const ViktorExportPage({super.key, this.intent});
  final ViktorExportIntent? intent;

  @override
  State<ViktorExportPage> createState() => _ViktorExportPageState();
}

class _ViktorExportPageState extends State<ViktorExportPage> {
  final _db = DatabaseService.instance;
  late final _service = ViktorDataExport(_db);
  late String _zone = _db.settings.preferredTimeZone;
  late Set<String> _selected;
  DateTime? _from, _to;
  String? _category;
  Map<String, String> _categories = {};
  Map<String, dynamic>? _result;
  String? _resultOwner;
  String? _screenOwner;
  String _status = '';
  String _planDate = 'start_time';
  bool _busy = false, _ready = false, _scopeReview = false;
  bool get _ru => currentLocale.value.toLowerCase().startsWith('ru');
  String tr(String ru, String en) => _ru ? ru : en;

  @override
  void initState() {
    super.initState();
    final intent = widget.intent;
    _selected = {...(intent?.selected ?? {'records','categories','tags'})};
    _from = intent?.from; _to = intent?.to;
    _scopeReview = intent != null && (!intent.periodKnown || _selected.isEmpty);
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() { _busy = true; _ready = false; _result = null;
      _status = tr('Проверка сессии…','Checking session…'); });
    try {
      final owner = await _service.authenticate();
      final rows = await _service.readPages('categories', owner);
      final categories = ViktorDataExport.categoryPaths(rows);
      final wanted = widget.intent?.categoryName?.toLowerCase();
      String? match;
      if (wanted != null && wanted.isNotEmpty) {
        final matches = categories.entries.where((e) =>
          e.value.toLowerCase() == wanted ||
          e.value.split(' / ').last.toLowerCase() == wanted).toList();
        if (matches.length == 1) {
          match = matches.single.key;
        } else {
          _scopeReview = true;
        }
      }
      if (!mounted) return;
      setState(() {
        _screenOwner = owner;
        _categories = categories; _category = match; _ready = true;
        _status = _scopeReview
            ? tr('Проверьте период, категорию и типы данных.', 'Review dates, category and data types.')
            : tr('Подключено к серверу. Проверьте параметры.', 'Connected to server. Review export scope.');
      });
    } catch (e) {
      if (mounted) setState(() => _status = tr('Не удалось подключиться к серверу. Повторите вход или запрос.', 'Server unavailable. Sign in again or retry.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(bool start) async {
    final current = start ? _from : _to;
    final date = await showDatePicker(context: context,
      initialDate: current ?? _db.getProjectedToday(),
      firstDate: DateTime(1900), lastDate: DateTime(2200));
    if (date != null && mounted) setState(() {
      if (start) { _from = date; } else { _to = date; }
      _result = null;
    });
  }

  Future<void> _run() async {
    setState(() { _busy = true; _result = null; _scopeReview = false;
      _status = tr('Загрузка с сервера…','Reading from server…'); });
    try {
      final owner = await _service.authenticate();
      if (owner != _screenOwner) throw StateError('Account changed.');
      final data = await _service.export(owner: owner, selected: _selected,
        from: _from,to: _to,categoryId: _category,
        timezone: _zone, planDateField: _planDate,
        progress: (name, count, total) {
          if (mounted) setState(() => _status = '$name: $count / $total');
        });
      if (!mounted) return;
      _service.checkOwner(owner);
      setState(() { _resultOwner = owner; _result = data;
        _status = tr('Все страницы получены.','All result pages received.'); });
    } catch (e) {
      if (mounted) setState(() => _status = tr(
        'Выгрузка не завершена. Проверьте параметры и соединение; файл не создан.',
        'Export incomplete. Check scope and connection; no file was created.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(String format) async {
    final result = _result;
    if (result == null) return;
    setState(() => _busy = true);
    try {
      final owner = _resultOwner;
      if (owner == null) throw StateError('Missing export owner.');
      _service.checkOwner(owner);
      final content = format == 'json' ? const JsonEncoder.withIndent('  ').convert(result)
          : ViktorDataExport.csv(result);
      final path = await FileSaver.instance.saveAs(
        name: 'LifeOS-export-' + DateTime.now().millisecondsSinceEpoch.toString(),
        bytes: Uint8List.fromList(utf8.encode(content)),
        fileExtension: format, mimeType: MimeType.other,
      );
      if (!mounted) return;
      if (path == null) {
        setState(() => _status = tr('Сохранение не подтверждено.', 'Save not confirmed.'));
      } else if (widget.intent != null) {
        Navigator.of(context).pop(tr('Выгрузка передана на сохранение: ', 'Export passed to save: ') +
            format.toUpperCase() + '. ' + _summary(result));
      } else {
        setState(() => _status = tr('Файл передан на сохранение.', 'File passed to save.'));
      }
    } catch (e) {
      if (mounted) setState(() => _status = tr('Не удалось сохранить файл.', 'Could not save file.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _summary(Map<String, dynamic> result) {
    final counts = result['counts'] as Map;
    final seconds = result['record_seconds_in_range_including_overlaps'] as int;
    final hours = (seconds ~/ 3600).toString();
    final minutes = ((seconds % 3600) ~/ 60).toString();
    return [
      for (final entry in counts.entries) entry.key.toString() + ': ' + entry.value.toString(),
      if (counts.containsKey('records')) tr(
        'Время Records (с пересечениями): $hours ч $minutes мин',
        'Records time (including overlaps): $hours h $minutes min'),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories.entries.toList()
      ..sort((a,b) => a.value.compareTo(b.value));
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Выгрузка данных','Data export'))),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text(tr('Данные непосредственно из PocketBase, без кэша.',
            'Read directly from PocketBase, without cache.')),
          if (widget.intent != null) Padding(padding: const EdgeInsets.only(top: 12),
            child: Text(tr('Запрос Виктора: проверьте параметры перед выгрузкой.',
              'Viktor request: review the scope before exporting.'))),
          if (_scopeReview) Text(tr('Некоторые параметры запроса требуют выбора.',
            'Some request parameters need your selection.')),
          const SizedBox(height: 12),
          for (final start in [true,false]) Row(children: [
            Expanded(child: AppButton.outlined(
              label: (start ? tr('С даты: ','From: ') : tr('По дату: ','Through: ')) +
                ((start ? _from : _to) == null ? tr('Без ограничения','Unbounded') :
                  ViktorDataExport.dayKey((start ? _from : _to)!)),
              onPressed: _busy ? null : () => _pick(start))),
            IconButton(tooltip: tr('Очистить дату','Clear date'), icon: const Icon(Icons.close),
              onPressed: _busy ? null : () => setState(() {
                if (start) { _from = null; } else { _to = null; } _result = null;
              })),
          ]),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(initialValue: _zone,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Часовой пояс','Time zone')),
            items: [for (final zone in <String>{_zone, ..._db.profileTimezoneOptions})
              DropdownMenuItem(value:zone,child: Text(zone))],
            onChanged: _busy ? null : (zone) => setState(() {
              _zone = zone ?? _zone; _result = null;
            })),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(key: ValueKey(_screenOwner),
            initialValue: _category ?? '', isExpanded: true,
            decoration: InputDecoration(labelText: tr('Категория + подкатегории','Category and descendants')),
            items: [DropdownMenuItem(value:'',child: Text(tr('Все категории','All categories'))),
              for (final entry in categories) DropdownMenuItem(value:entry.key,
                child: Text(entry.value, overflow: TextOverflow.ellipsis))],
            onChanged: !_ready || _busy ? null : (value) => setState(() {
              _category = value == '' ? null : value; _result = null;
            })),
          DropdownButtonFormField<String>(initialValue: _planDate,
            decoration: InputDecoration(labelText: tr('Дата Plans','Plans date')),
            items: [DropdownMenuItem(value:'start_time',child: Text(tr('Запланированное начало','Scheduled start'))),
              DropdownMenuItem(value:'created',child: Text(tr('Создание','Created')))],
            onChanged: _busy ? null : (v) => setState(() {
              _planDate = v ?? 'start_time'; _result = null;
            })),
          const SizedBox(height: 12),
          Text(tr('Типы данных (Notes входят в Records и Plans).',
            'Collections (Notes are included in Records and Plans).')),
          for (final name in ViktorDataExport.collections)
            CheckboxListTile(contentPadding: EdgeInsets.zero, title: Text(name),
              value: _selected.contains(name), onChanged: _busy ? null : (value) =>
                setState(() { if (value == true) { _selected.add(name); }
                  else { _selected.remove(name); } _result = null; })),
          if (!_ready && !_busy) AppButton.outlined(label: tr('Повторить подключение','Retry connection'),
            onPressed: _loadCategories),
          AppButton.primary(label: tr('Получить данные','Get data'), loading: _busy,
            onPressed: _ready && !_busy && _selected.isNotEmpty && _zone.isNotEmpty
                ? _run : null),
          const SizedBox(height: 12),
          Text(_status),
          if (result != null) ...[
            const SizedBox(height: 12),
            SelectableText(_summary(result)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final format in ['csv','json'])
                AppButton(label: tr('Скачать ','Save ') + format.toUpperCase(),
                  variant: widget.intent?.format == format ? AppButtonVariant.primary : AppButtonVariant.outlined,
                  onPressed: _busy ? null : () => _save(format)),
            ]),
          ],
        ]),
      ))),
    );
  }
}
