// ---------------------------------------------------------------------------
// Omni-Picker (Web / desktop): single dialog — typed date + calendar, typed time + drum.
// See ARCHITECTURE.md §8.1 Omni-Picker Law — never chain showDatePicker + showTimePicker.
// A fixed full-year 2000 range is the canonical month/day-only mode used for
// yearless birthdays: no year and no time are shown in the picker UI.
// ---------------------------------------------------------------------------

import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Unified date+time picker for keyboard-friendly surfaces. Single dialog only.
Future<DateTime?> showOmniDateTimePickerDialog(
  BuildContext context, {
  required DateTime initial,
  required DateTime firstDate,
  required DateTime lastDate,
  Rect? sourceRect,
  String? heading,
  bool useRootNavigator = true,
}) {
  final picker = _OmniDateTimePickerDialog(
    initial: initial,
    firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
    lastDate: DateTime(lastDate.year, lastDate.month, lastDate.day),
    heading: heading,
  );
  if (sourceRect == null || MediaQuery.disableAnimationsOf(context)) {
    return showDialog<DateTime>(context: context, useRootNavigator: useRootNavigator, builder: (_) => picker);
  }
  final themes = InheritedTheme.capture(from: context,
    to: Navigator.of(context, rootNavigator: useRootNavigator).context);
  return showGeneralDialog<DateTime>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: .45),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, _) => SafeArea(child: themes.wrap(picker)),
    transitionBuilder: (ctx, animation, _, child) =>
        omniPickerOriginTransition(ctx, animation, sourceRect, child),
  );
}

/// Route transition shared with the mobile Omni picker; no new date logic.
Widget omniPickerOriginTransition(BuildContext context,
    Animation<double> animation, Rect source, Widget child) {
  if (MediaQuery.disableAnimationsOf(context)) return child;
  final size = MediaQuery.sizeOf(context);
  final anchor = Alignment(
    (source.center.dx / size.width * 2 - 1).clamp(-1.0, 1.0).toDouble(),
    (source.center.dy / size.height * 2 - 1).clamp(-1.0, 1.0).toDouble(),
  );
  return AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final progress = Curves.easeOutCubic.transform(animation.value);
      return Opacity(
        opacity: progress,
        child: Transform.scale(
          scale: .06 + .94 * progress,
          alignment: anchor,
          child: child,
        ),
      );
    },
  );
}

Widget omniPickerHeading(BuildContext context, String heading) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(heading, style: Theme.of(context).textTheme.headlineSmall?.copyWith(
      fontSize: 23, fontWeight: FontWeight.w700)),
    const SizedBox(height: 3),
    Text(currentLocale.value == 'ru' ? 'Дата и время' : 'Date and time',
      style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
  ],
);

class _OmniDateTimePickerDialog extends StatefulWidget {
  const _OmniDateTimePickerDialog({
    required this.initial,
    required this.firstDate,
    required this.lastDate,
    this.heading,
  });

  final DateTime initial;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? heading;

  @override
  State<_OmniDateTimePickerDialog> createState() =>
      _OmniDateTimePickerDialogState();
}

class _OmniDateTimePickerDialogState extends State<_OmniDateTimePickerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _hourFocus = FocusNode();
  final _minuteFocus = FocusNode();

  late TextEditingController _hourController;
  late TextEditingController _minuteController;
  late TextEditingController _dateTextController;

  late DateTime _selectedDay;
  /// Fixed calendar date for the Cupertino time wheel (time-of-day only).
  late DateTime _wheelTime;

  bool _dateTextFromCalendar = false;
  bool _ignoreWheelCallback = false;

  bool get _monthDayOnly =>
      widget.firstDate.year == 2000 &&
      widget.firstDate.month == 1 &&
      widget.firstDate.day == 1 &&
      widget.lastDate.year == 2000 &&
      widget.lastDate.month == 12 &&
      widget.lastDate.day == 31;

  DateTime _clampDay(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (day.isBefore(widget.firstDate)) return widget.firstDate;
    if (day.isAfter(widget.lastDate)) return widget.lastDate;
    return day;
  }

  String _formatDateField(DateTime d) {
    final loc = currentLocale.value;
    return DateFormat.yMd(loc).format(DateTime(d.year, d.month, d.day));
  }

  DateTime? _tryParseDateField(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final loc = currentLocale.value;
    try {
      return DateFormat.yMd(loc).parseStrict(s);
    } catch (_) {
      try {
        return DateFormat.yMd(loc).parseLoose(s);
      } catch (_) {
        return DateTime.tryParse(s);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _selectedDay = _clampDay(DateTime(i.year, i.month, i.day));
    _dateTextController = TextEditingController(text: _formatDateField(_selectedDay));
    _hourController = TextEditingController(
      text: i.hour.toString().padLeft(2, '0'),
    );
    _minuteController = TextEditingController(
      text: i.minute.toString().padLeft(2, '0'),
    );
    _wheelTime = DateTime(2000, 1, 1, i.hour, i.minute);
  }

  @override
  void dispose() {
    _dateTextController.dispose();
    _hourController.dispose();
    _minuteController.dispose();
    _hourFocus.dispose();
    _minuteFocus.dispose();
    super.dispose();
  }

  void _onDateTextChanged(String value) {
    if (_dateTextFromCalendar) return;
    final parsed = _tryParseDateField(value);
    if (parsed == null) return;
    final next = _clampDay(parsed);
    if (next == _selectedDay &&
        _formatDateField(next) == value.trim()) {
      return;
    }
    setState(() {
      _selectedDay = next;
      _dateTextFromCalendar = true;
      _dateTextController.value = TextEditingValue(
        text: _formatDateField(next),
        selection: TextSelection.collapsed(offset: _formatDateField(next).length),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dateTextFromCalendar = false;
    });
  }

  void _onCalendarDateChanged(DateTime d) {
    final next = _clampDay(DateTime(d.year, d.month, d.day));
    _dateTextFromCalendar = true;
    setState(() {
      _selectedDay = next;
      _dateTextController.text = _formatDateField(next);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dateTextFromCalendar = false;
    });
  }

  void _setMonth(int month) {
    final maxDay = DateTime(2000, month + 1, 0).day;
    final day = _selectedDay.day.clamp(1, maxDay);
    setState(() {
      _selectedDay = DateTime(2000, month, day);
    });
  }

  void _setDay(int day) {
    setState(() {
      _selectedDay = DateTime(2000, _selectedDay.month, day);
    });
  }

  void _applyTimeFromWheel(DateTime dt) {
    if (_ignoreWheelCallback) return;
    final h = dt.hour.clamp(0, 23);
    final m = dt.minute.clamp(0, 59);
    _hourController.text = h.toString().padLeft(2, '0');
    _minuteController.text = m.toString().padLeft(2, '0');
    setState(() {
      _wheelTime = DateTime(2000, 1, 1, h, m);
    });
  }

  void _syncWheelFromTypedTime() {
    final h = int.tryParse(_hourController.text.trim());
    final m = int.tryParse(_minuteController.text.trim());
    if (h == null || m == null) return;
    final ch = h.clamp(0, 23);
    final cm = m.clamp(0, 59);
    if (ch == _wheelTime.hour && cm == _wheelTime.minute) return;
    _ignoreWheelCallback = true;
    setState(() {
      _wheelTime = DateTime(2000, 1, 1, ch, cm);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ignoreWheelCallback = false;
    });
  }

  String? _validateHour(String? s) {
    final mat = MaterialLocalizations.of(context);
    if (s == null || s.trim().isEmpty) return mat.invalidTimeLabel;
    final h = int.tryParse(s.trim());
    if (h == null || h < 0 || h > 23) return mat.invalidTimeLabel;
    return null;
  }

  String? _validateMinute(String? s) {
    final mat = MaterialLocalizations.of(context);
    if (s == null || s.trim().isEmpty) return mat.invalidTimeLabel;
    final m = int.tryParse(s.trim());
    if (m == null || m < 0 || m > 59) return mat.invalidTimeLabel;
    return null;
  }

  String? _validateDateText(String? s) {
    if (s == null || s.trim().isEmpty) {
      return MaterialLocalizations.of(context).invalidDateFormatLabel;
    }
    final p = _tryParseDateField(s);
    if (p == null) {
      return MaterialLocalizations.of(context).invalidDateFormatLabel;
    }
    final day = DateTime(p.year, p.month, p.day);
    if (day.isBefore(widget.firstDate) || day.isAfter(widget.lastDate)) {
      return MaterialLocalizations.of(context).dateOutOfRangeLabel;
    }
    return null;
  }

  void _submit() {
    if (_monthDayOnly) {
      final d = _selectedDay;
      Navigator.of(context).pop(DateTime(2000, d.month, d.day));
      return;
    }
    final form = _formKey.currentState;
    if (form == null) return;
    if (!form.validate()) return;
    if (!mounted) return;
    final h = int.parse(_hourController.text.trim());
    final m = int.parse(_minuteController.text.trim());
    final d = _selectedDay;
    Navigator.of(context).pop(DateTime(d.year, d.month, d.day, h, m));
  }

  static const double _kDialogContentMaxWidth = 600;
  static const double _kDigitalFontSize = 24;
  static const double _kTimeBoxWidth = 76;
  static const double _kDrumHeight = 216;

  Widget _buildMonthDayPicker(
    BuildContext context,
    ThemeData theme,
    ColorScheme scheme,
  ) {
    final loc = currentLocale.value;
    final maxDay = DateTime(2000, _selectedDay.month + 1, 0).day;
    final months = List<int>.generate(12, (index) => index + 1);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _selectedDay.month,
            decoration: InputDecoration(
              labelText: loc.toLowerCase().startsWith('ru') ? 'Месяц' : 'Month',
            ),
            items: [
              for (final month in months)
                DropdownMenuItem<int>(
                  value: month,
                  child: Text(
                    DateFormat.MMMM(loc).format(DateTime(2000, month, 1)),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) _setMonth(value);
            },
          ),
          const SizedBox(height: 18),
          Text(
            loc.toLowerCase().startsWith('ru') ? 'День' : 'Day',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = 1; day <= maxDay; day++)
                SizedBox(
                  width: 44,
                  height: 40,
                  child: day == _selectedDay.day
                      ? FilledButton(
                          onPressed: () => _setDay(day),
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 40),
                          ),
                          child: Text('$day'),
                        )
                      : TextButton(
                          onPressed: () => _setDay(day),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 40),
                          ),
                          child: Text('$day'),
                        ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final theme = Theme.of(context);
    final mat = MaterialLocalizations.of(context);
    final scheme = theme.colorScheme;

    if (_monthDayOnly) {
      return AlertDialog(
        title: Text(loc.toLowerCase().startsWith('ru') ? 'Дата рождения' : 'Birthday date'),
        content: _buildMonthDayPicker(context, theme, scheme),
        actionsAlignment: MainAxisAlignment.end,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t(loc, 'cancel')),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(t(loc, 'save')),
          ),
        ],
      );
    }

    final screenW = MediaQuery.sizeOf(context).width;
    final dialogW = screenW - 48 < _kDialogContentMaxWidth
        ? screenW - 48
        : _kDialogContentMaxWidth;
    final wide = screenW >= 560;

    final timeFill = scheme.surfaceContainerHighest.withValues(alpha: 0.65);
    final timeBorder = scheme.outlineVariant.withValues(alpha: 0.5);
    final sectionBorder = scheme.outlineVariant.withValues(alpha: 0.45);

    InputDecoration digitalDecoration() {
      return const InputDecoration(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        counterText: '',
        filled: false,
      );
    }

    Widget digitalField({
      required TextEditingController controller,
      required FocusNode focusNode,
      required String? Function(String?) validator,
      required TextInputAction textInputAction,
      required void Function(String?) onFieldSubmitted,
      required void Function(String) onChanged,
    }) {
      return Container(
        width: _kTimeBoxWidth,
        decoration: BoxDecoration(
          color: timeFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: timeBorder, width: 1),
        ),
        alignment: Alignment.center,
        child: TextFormField(
          controller: controller,
          focusNode: focusNode,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontSize: _kDigitalFontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            height: 1.1,
          ),
          decoration: digitalDecoration(),
          keyboardType: TextInputType.number,
          textInputAction: textInputAction,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
          onChanged: onChanged,
        ),
      );
    }

    final dateSection = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: sectionBorder),
        borderRadius: BorderRadius.circular(12),
        color: scheme.surfaceContainerLowest.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mat.datePickerHelpText,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _dateTextController,
            labelText: mat.dateInputLabel,
            keyboardType: TextInputType.datetime,
            textInputAction: TextInputAction.next,
            onChanged: _onDateTextChanged,
            validator: _validateDateText,
          ),
          const SizedBox(height: 12),
          CalendarDatePicker(
            initialDate: _selectedDay,
            firstDate: widget.firstDate,
            lastDate: widget.lastDate,
            onDateChanged: _onCalendarDateChanged,
          ),
        ],
      ),
    );

    final timeSection = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: sectionBorder),
        borderRadius: BorderRadius.circular(12),
        color: scheme.surfaceContainerLowest.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mat.timePickerInputHelpText,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              digitalField(
                controller: _hourController,
                focusNode: _hourFocus,
                validator: _validateHour,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _minuteFocus.requestFocus(),
                onChanged: (_) => _syncWheelFromTypedTime(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  ':',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: _kDigitalFontSize + 2,
                    fontWeight: FontWeight.w300,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              digitalField(
                controller: _minuteController,
                focusNode: _minuteFocus,
                validator: _validateMinute,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                onChanged: (_) => _syncWheelFromTypedTime(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _kDrumHeight,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: theme.brightness,
                primaryColor: scheme.primary,
              ),
              child: CupertinoDatePicker(
                key: ValueKey<int>(
                  _wheelTime.hour * 60 + _wheelTime.minute,
                ),
                mode: CupertinoDatePickerMode.time,
                use24hFormat: true,
                minuteInterval: 1,
                initialDateTime: _wheelTime,
                onDateTimeChanged: (DateTime dt) {
                  if (_ignoreWheelCallback) return;
                  _applyTimeFromWheel(dt);
                },
              ),
            ),
          ),
        ],
      ),
    );

    final body = wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: dateSection),
              const SizedBox(width: 12),
              Expanded(child: timeSection),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              dateSection,
              const SizedBox(height: 12),
              timeSection,
            ],
          );

    // A fixed-width Dialog avoids AlertDialog's intrinsic measurement of
    // CalendarDatePicker and CupertinoDatePicker's viewport.
    // In a nested mobile preview that intrinsic pass could fail before paint.
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      shape: RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: dialogW,
        child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Padding(padding:const EdgeInsets.fromLTRB(18,18,18,10),
            child:widget.heading == null ? Text(t(loc,'omni_picker_dialog_title'),style:theme.textTheme.titleLarge)
              : omniPickerHeading(context,widget.heading!)),
          Flexible(child:Form(key:_formKey,child:SingleChildScrollView(
            padding:const EdgeInsets.symmetric(horizontal:12),child:body))),
          Padding(padding:const EdgeInsets.fromLTRB(12,8,12,12),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[
            TextButton(onPressed:()=>Navigator.of(context).pop(),child:Text(t(loc,'cancel'))),
            const SizedBox(width:8),
            FilledButton(onPressed:_submit,child:Text(t(loc,'save'))),
          ])),
        ]),
      ),
    );
  }
}
