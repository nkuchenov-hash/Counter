// Canonical Omni picker: one adaptive route, editable wall-clock fields and
// touch controls. Date-only/time-only callers keep their explicit semantics.
import 'package:counter/core/app_ui_icons.dart';
import 'dart:math' as math;

import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum _PickerContent { dateAndTime, dateOnly, timeOnly, monthDay }

/// Keep the established entry point; all platforms now share the same picker.
Future<DateTime?> showOmniDateTimePickerDialog(
  BuildContext context, {
  required DateTime initial,
  required DateTime firstDate,
  required DateTime lastDate,
  Rect? sourceRect,
  String? heading,
}) {
  final monthDay =
      firstDate.year == 2000 &&
      firstDate.month == 1 &&
      firstDate.day == 1 &&
      lastDate.year == 2000 &&
      lastDate.month == 12 &&
      lastDate.day == 31;
  return _showPicker(
    context,
    initial: initial,
    firstDate: firstDate,
    lastDate: lastDate,
    heading: heading,
    content: monthDay ? _PickerContent.monthDay : _PickerContent.dateAndTime,
  );
}

Future<DateTime?> showAppDateOnlyPicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? heading,
}) => _showPicker(
  context,
  initial: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  heading: heading,
  content: _PickerContent.dateOnly,
);

Future<TimeOfDay?> showAppTimeOnlyPicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? heading,
}) async {
  final picked = await _showPicker(
    context,
    initial: DateTime(2000, 1, 1, initialTime.hour, initialTime.minute),
    firstDate: DateTime(2000),
    lastDate: DateTime(2000),
    heading: heading,
    content: _PickerContent.timeOnly,
  );
  return picked == null ? null : TimeOfDay.fromDateTime(picked);
}

Future<DateTime?> _showPicker(
  BuildContext context, {
  required DateTime initial,
  required DateTime firstDate,
  required DateTime lastDate,
  required _PickerContent content,
  String? heading,
}) {
  final size = MediaQuery.sizeOf(context);
  final combined = content == _PickerContent.dateAndTime;
  final compact = size.width < 600;
  final fullscreen = combined && compact && size.height < 720;
  final picker = _OmniPicker(
    initial: initial,
    firstDate: DateUtils.dateOnly(firstDate),
    lastDate: DateUtils.dateOnly(lastDate),
    content: content,
    heading: heading,
  );
  // The keyboard must have exactly one inset owner. Scaffold owns it on a
  // full-screen route; the bottom sheet owns it explicitly otherwise.
  FocusManager.instance.primaryFocus?.unfocus();
  if (fullscreen) {
    return Navigator.of(context, rootNavigator: true).push<DateTime>(
      MaterialPageRoute<DateTime>(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(body: SafeArea(child: picker)),
      ),
    );
  }
  return showModalBottomSheet<DateTime>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: BoxConstraints(maxWidth: combined ? 720 : 480),
    builder: (ctx) => LayoutBuilder(
      builder: (ctx, constraints) {
        final inset = MediaQuery.viewInsetsOf(ctx).bottom;
        final available = math.max(0.0, constraints.maxHeight - inset);
        final target = switch (content) {
          _PickerContent.dateAndTime => compact ? size.height * .96 : 660.0,
          _PickerContent.dateOnly => 490.0,
          _PickerContent.timeOnly => 360.0,
          _PickerContent.monthDay => 510.0,
        };
        return Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: SizedBox(
            height: math.min(target, available),
            child: SafeArea(top: false, child: picker),
          ),
        );
      },
    ),
  );
}

class _OmniPicker extends StatefulWidget {
  const _OmniPicker({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
    required this.content,
    this.heading,
  });
  final DateTime initial, firstDate, lastDate;
  final _PickerContent content;
  final String? heading;
  @override
  State<_OmniPicker> createState() => _OmniPickerState();
}

class _OmniPickerState extends State<_OmniPicker> {
  final _form = GlobalKey<FormState>();
  final _dateFocus = FocusNode();
  final _timeFocus = FocusNode();
  late final TextEditingController _date, _time;
  late DateTime _day, _wheel;
  int _calendarRevision = 0;
  int _wheelRevision = 0;
  bool get _ru => currentLocale.value.toLowerCase().startsWith('ru');
  bool get _monthDay => widget.content == _PickerContent.monthDay;
  bool get _hasDate => widget.content != _PickerContent.timeOnly;
  bool get _hasTime =>
      widget.content == _PickerContent.dateAndTime ||
      widget.content == _PickerContent.timeOnly;

  DateTime _clampDay(DateTime d) {
    final day = DateUtils.dateOnly(d);
    if (day.isBefore(widget.firstDate)) return widget.firstDate;
    if (day.isAfter(widget.lastDate)) return widget.lastDate;
    return day;
  }

  String _dateFormat(DateTime d) =>
      DateFormat(_ru ? 'dd.MM.yyyy' : 'MM/dd/yyyy').format(d);
  String _timeFormat(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  DateTime? _parseDate(String raw) {
    final value = raw.trim();
    for (final pattern in [
      _ru ? 'dd.MM.yyyy' : 'MM/dd/yyyy',
      'dd.MM.yyyy',
      'yyyy-MM-dd',
    ]) {
      try {
        final parsed = DateFormat(pattern).parseStrict(value);
        // Do not turn a partially entered year into a different date.
        if (DateFormat(pattern).format(parsed) == value) return parsed;
      } on FormatException {
        /* keep the unfinished text */
      }
    }
    return null;
  }

  DateTime? _parseTime(String raw) {
    final value = raw.trim();
    final match =
        RegExp(r'^([0-9]{1,2})[:.]([0-9]{2})$').firstMatch(value) ??
        RegExp(r'^([0-9]{2})([0-9]{2})$').firstMatch(value);
    if (match == null) return null;
    final h = int.parse(match[1]!);
    final m = int.parse(match[2]!);
    if (h > 23 || m > 59) return null;
    return DateTime(2000, 1, 1, h, m);
  }

  @override
  void initState() {
    super.initState();
    _day = _clampDay(widget.initial);
    _wheel = DateTime(2000, 1, 1, widget.initial.hour, widget.initial.minute);
    _date = TextEditingController(text: _dateFormat(_day));
    _time = TextEditingController(text: _timeFormat(_wheel));
  }

  @override
  void dispose() {
    _date.dispose();
    _time.dispose();
    _dateFocus.dispose();
    _timeFocus.dispose();
    super.dispose();
  }

  bool _inRange(DateTime d) =>
      !d.isBefore(widget.firstDate) && !d.isAfter(widget.lastDate);
  void _typedDate(String value) {
    final parsed = _parseDate(value);
    if (parsed == null || !_inRange(parsed) || parsed == _day) return;
    setState(() {
      _day = parsed;
      _calendarRevision++;
    });
  }

  void _typedTime(String value) {
    final parsed = _parseTime(value);
    if (parsed == null || parsed == _wheel) return;
    setState(() {
      _wheel = parsed;
      _wheelRevision++;
    });
  }

  void _calendarChanged(DateTime value) {
    setState(() {
      _day = _clampDay(value);
      _date.text = _dateFormat(_day);
    });
  }

  void _wheelChanged(DateTime value) {
    // Do not rebuild/re-key a moving wheel on its own scroll callbacks.
    _wheel = DateTime(2000, 1, 1, value.hour, value.minute);
    _time.text = _timeFormat(_wheel);
  }

  void _submit() {
    if (_monthDay) {
      Navigator.of(context).pop(DateTime(2000, _day.month, _day.day));
      return;
    }
    if (_form.currentState?.validate() != true) return;
    final day = _hasDate ? _parseDate(_date.text)! : _day;
    final time = _hasTime ? _parseTime(_time.text)! : DateTime(2000);
    Navigator.of(
      context,
    ).pop(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Widget _monthDayBody() {
    final maxDay = DateTime(2000, _day.month + 1, 0).day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int>(
          icon: const Icon(AppUiIcons.chevronDown),
          initialValue: _day.month,
          decoration: InputDecoration(labelText: _ru ? 'Месяц' : 'Month'),
          items: [
            for (var m = 1; m <= 12; m++)
              DropdownMenuItem(
                value: m,
                child: Text(
                  DateFormat.MMMM(
                    currentLocale.value,
                  ).format(DateTime(2000, m, 1)),
                ),
              ),
          ],
          onChanged: (m) {
            if (m != null)
              setState(
                () => _day = DateTime(
                  2000,
                  m,
                  _day.day.clamp(1, DateTime(2000, m + 1, 0).day),
                ),
              );
          },
        ),
        const SizedBox(height: 16),
        Text(_ru ? 'День' : 'Day'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var day = 1; day <= maxDay; day++)
              SizedBox(
                width: 44,
                height: 40,
                child: day == _day.day
                    ? FilledButton(
                        onPressed: () => setState(
                          () => _day = DateTime(2000, _day.month, day),
                        ),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$day'),
                      )
                    : TextButton(
                        onPressed: () => setState(
                          () => _day = DateTime(2000, _day.month, day),
                        ),
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$day'),
                      ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mat = MaterialLocalizations.of(context);
    final loc = currentLocale.value;
    final title =
        widget.heading ??
        (_monthDay
            ? (_ru ? 'Дата рождения' : 'Birthday date')
            : _hasTime && _hasDate
            ? (_ru ? 'Дата и время' : 'Date and time')
            : _hasDate
            ? (_ru ? 'Дата' : 'Date')
            : (_ru ? 'Время' : 'Time'));
    final dateField = AppTextField(
      key: const ValueKey('omni-date-input'),
      controller: _date,
      focusNode: _dateFocus,
      labelText: _ru ? 'Дата' : 'Date',
      hintText: _ru ? 'ДД.ММ.ГГГГ' : 'MM/DD/YYYY',
      keyboardType: TextInputType.datetime,
      textInputAction: _hasTime ? TextInputAction.next : TextInputAction.done,
      onChanged: _typedDate,
      onSubmitted: (_) {
        if (_hasTime) {
          _timeFocus.requestFocus();
        } else {
          _submit();
        }
      },
      validator: (raw) {
        final value = _parseDate(raw ?? '');
        if (value == null) return mat.invalidDateFormatLabel;
        return _inRange(value) ? null : mat.dateOutOfRangeLabel;
      },
    );
    final timeField = AppTextField(
      key: const ValueKey('omni-time-input'),
      controller: _time,
      focusNode: _timeFocus,
      labelText: _ru ? 'Время' : 'Time',
      hintText: 'HH:MM',
      keyboardType: TextInputType.datetime,
      textInputAction: TextInputAction.done,
      onChanged: _typedTime,
      onSubmitted: (_) => _submit(),
      validator: (raw) =>
          _parseTime(raw ?? '') == null ? mat.invalidTimeLabel : null,
    );
    final calendar = CalendarDatePicker(
      key: ValueKey('omni-calendar-$_calendarRevision'),
      initialDate: _day,
      firstDate: widget.firstDate,
      lastDate: widget.lastDate,
      onDateChanged: _calendarChanged,
    );
    final wheel = SizedBox(
      height: 192,
      child: CupertinoTheme(
        data: CupertinoThemeData(
          brightness: theme.brightness,
          primaryColor: theme.colorScheme.primary,
        ),
        child: CupertinoDatePicker(
          key: ValueKey('omni-wheel-$_wheelRevision'),
          mode: CupertinoDatePickerMode.time,
          use24hFormat: true,
          minuteInterval: 1,
          initialDateTime: _wheel,
          onDateTimeChanged: _wheelChanged,
        ),
      ),
    );
    return Material(
      key: const ValueKey('omni-picker-surface'),
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (widget.heading != null && _hasDate && _hasTime)
            Text(
              _ru ? 'Дата и время' : 'Date and time',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Expanded(
            child: Form(
              key: _form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: _monthDay
                    ? _monthDayBody()
                    : LayoutBuilder(
                        builder: (ctx, constraints) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_hasDate &&
                                _hasTime &&
                                constraints.maxWidth >= 300)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: dateField),
                                  const SizedBox(width: 12),
                                  Expanded(child: timeField),
                                ],
                              )
                            else ...[
                              if (_hasDate) dateField,
                              if (_hasTime) timeField,
                            ],
                            const SizedBox(height: 12),
                            if (_hasDate &&
                                _hasTime &&
                                constraints.maxWidth >= 600)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(child: calendar),
                                  const SizedBox(width: 12),
                                  Expanded(child: wheel),
                                ],
                              )
                            else ...[
                              if (_hasDate) calendar,
                              if (_hasDate && _hasTime) const Divider(),
                              if (_hasTime) wheel,
                            ],
                          ],
                        ),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(t(loc, 'cancel')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('omni-picker-submit'),
                    onPressed: _submit,
                    child: Text(t(loc, 'save')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
