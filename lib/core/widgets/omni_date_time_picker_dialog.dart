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
  bool htmlParity = false,
}) {
  final picker = _OmniDateTimePickerDialog(
    initial: initial,
    firstDate: DateTime(firstDate.year, firstDate.month, firstDate.day),
    lastDate: DateTime(lastDate.year, lastDate.month, lastDate.day),
    heading: heading,
    htmlParity:htmlParity,
  );
  if (sourceRect == null || MediaQuery.disableAnimationsOf(context)) {
    return showDialog<DateTime>(context: context, useRootNavigator: useRootNavigator,
      barrierColor: htmlParity ? const Color(0x45000000) : null,
      builder: (_) => picker);
  }
  final themes = InheritedTheme.capture(from: context,
    to: Navigator.of(context, rootNavigator: useRootNavigator).context);
  return showGeneralDialog<DateTime>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: htmlParity ? const Color(0x45000000)
        : Theme.of(context).colorScheme.scrim.withValues(alpha: .45),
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
    this.htmlParity=false,
  });

  final DateTime initial;
  final DateTime firstDate;
  final DateTime lastDate;
  final String? heading;
  final bool htmlParity;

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
  late DateTime _calendarMonth;
  int _wheelRevision=0;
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
    return (widget.htmlParity ? DateFormat('dd.MM.yyyy',loc) : DateFormat.yMd(loc)).format(DateTime(d.year, d.month, d.day));
  }

  DateTime? _tryParseDateField(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final loc = currentLocale.value;
    if(widget.htmlParity){try{return DateFormat('dd.MM.yyyy',loc).parseStrict(s);}catch(_){return null;}}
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
    _calendarMonth=DateTime(_selectedDay.year,_selectedDay.month);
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
      _calendarMonth=DateTime(next.year,next.month);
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
      _wheelRevision++;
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
    if (widget.htmlParity && MediaQuery.sizeOf(context).width < 560) {
      final d = _selectedDay;
      Navigator.of(context).pop(DateTime(d.year, d.month, d.day,
          _wheelTime.hour, _wheelTime.minute));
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

  Widget _htmlCalendar(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 560;
    final y=_calendarMonth.year,m=_calendarMonth.month;
    final first=DateTime(y,m,1);
    final offset=first.weekday-1;
    final days=DateTime(y,m+1,0).day;
    final weeks=(offset+days+6)~/7;
    void shift(int step)=>setState(()=>_calendarMonth=DateTime(y,m+step));
    final prior=DateTime(y,m-1),next=DateTime(y,m+1);
    final prevEnabled=!DateTime(prior.year,prior.month+1,0).isBefore(widget.firstDate);
    final nextEnabled=!next.isAfter(widget.lastDate);
    final raw=DateFormat.yMMMM(currentLocale.value).format(first);
    final title=raw.isEmpty?raw:raw[0].toUpperCase()+raw.substring(1);
    return Column(key:const ValueKey('html-omni-calendar'),mainAxisSize:MainAxisSize.min,children:[
      Row(children:[
        IconButton(tooltip:'Предыдущий месяц',onPressed:prevEnabled?()=>shift(-1):null,icon:const Icon(Icons.chevron_left_rounded),iconSize:18,constraints:BoxConstraints.tightFor(width:compact?36:32,height:compact?36:32),padding:EdgeInsets.zero),
        Expanded(child:Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w600))),
        IconButton(tooltip:'Следующий месяц',onPressed:nextEnabled?()=>shift(1):null,icon:const Icon(Icons.chevron_right_rounded),iconSize:18,constraints:BoxConstraints.tightFor(width:compact?36:32,height:compact?36:32),padding:EdgeInsets.zero),
      ]),
      SizedBox(height: compact ? 4 : 5),
      Row(children:[for(final day in (currentLocale.value == 'ru' ? ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'] : ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'])) Expanded(child:SizedBox(height:compact?21:22,child:Center(child:Text(day,style:TextStyle(fontSize:11,color:scheme.onSurfaceVariant)))))]),
      for(var week=0;week<weeks;week++) Row(children:[
        for(var col=0;col<7;col++) Expanded(child:Builder(builder:(context){
          final day=week*7+col-offset+1;
          if(day<1||day>days)return SizedBox(height:compact?35:36);
          final date=DateTime(y,m,day);
          final selected=date==_selectedDay;
          final enabled=!date.isBefore(widget.firstDate)&&!date.isAfter(widget.lastDate);
          return SizedBox(height:compact?35:36,child:Center(child:Material(
            color:selected?scheme.primary:Colors.transparent,shape:const CircleBorder(),
            child:InkWell(customBorder:const CircleBorder(),onTap:enabled?()=>_onCalendarDateChanged(date):null,
              child:SizedBox(width:34,height:34,child:Center(child:Text('$day',style:TextStyle(fontSize:14,
                fontWeight:selected?FontWeight.w600:FontWeight.w400,
                color:selected?scheme.onPrimary:enabled?scheme.onSurface:scheme.onSurfaceVariant.withValues(alpha:.4)))))))));
        })),
      ]),
    ]);
  }
  Widget _htmlWheels(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 560;
    final height = compact ? 140.0 : 216.0;
    final extent = compact ? 28.0 : 36.0;
    return SizedBox(height:height,child:Stack(alignment:Alignment.center,children:[
      Positioned(left:8,right:8,child:Container(height:extent,decoration:BoxDecoration(color:scheme.surfaceContainerHighest,borderRadius:BorderRadius.circular(8)))),
      Row(mainAxisAlignment:MainAxisAlignment.center,children:[
        for(final hours in [true,false]) ...[
          if(!hours)SizedBox(width:compact?12:14),
          SizedBox(width:compact?74:72,height:height,child: _HtmlTimeWheel(
            itemExtent: extent,
            key:ValueKey('html-wheel-$hours-$_wheelRevision'),count:hours?24:60,
            initial:hours?_wheelTime.hour:_wheelTime.minute,
            onChanged:(value)=>_applyTimeFromWheel(DateTime(2000,1,1,hours?value:_wheelTime.hour,hours?_wheelTime.minute:value)))),
        ],
      ]),
    ]));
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
    final dialogW = widget.htmlParity ? (screenW - 24).clamp(0.0,660.0).toDouble() : screenW - 48 < _kDialogContentMaxWidth
        ? screenW - 48
        : _kDialogContentMaxWidth;
    final wide = screenW >= 560;
    final compact = widget.htmlParity && !wide;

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
            widget.htmlParity ? 'Выберите дату' : mat.datePickerHelpText,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          AppTextField(
            controller: _dateTextController,
            labelText: widget.htmlParity ? 'Дата' : mat.dateInputLabel,
            keyboardType: TextInputType.datetime,
            textInputAction: TextInputAction.next,
            onChanged: _onDateTextChanged,
            validator: _validateDateText,
          ),
          const SizedBox(height: 12),
          if(widget.htmlParity) _htmlCalendar(context) else CalendarDatePicker(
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
            widget.htmlParity ? 'Введите время' : mat.timePickerInputHelpText,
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
          if(widget.htmlParity) _htmlWheels(context) else SizedBox(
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

    final body = compact
        ? Column(
            key: const ValueKey('html-omni-compact'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _htmlCalendar(context),
              const SizedBox(height: 10),
              Divider(height: 1, color: scheme.outlineVariant),
              const SizedBox(height: 10),
              _htmlWheels(context),
            ],
          )
        : wide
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
      insetPadding: EdgeInsets.symmetric(horizontal: 12, vertical: widget.htmlParity ? 12 : 18),
      backgroundColor: widget.htmlParity && theme.brightness == Brightness.light ? Colors.white : null,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius:BorderRadius.circular(compact?22:24)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: dialogW,
        child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Padding(padding:EdgeInsets.fromLTRB(compact?14:18,compact?14:18,compact?14:18,12),
            child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:widget.heading == null ? Text(t(loc,'omni_picker_dialog_title'),style:theme.textTheme.titleLarge)
              : omniPickerHeading(context,widget.heading!)),if(widget.htmlParity) IconButton(tooltip:'Закрыть',onPressed:()=>Navigator.of(context).pop(),icon:const Icon(Icons.close_rounded),iconSize:20,padding:EdgeInsets.zero,constraints:const BoxConstraints.tightFor(width:32,height:32))])),
          Flexible(child:Form(key:_formKey,child:SingleChildScrollView(
            padding:EdgeInsets.symmetric(horizontal:compact?14:12),child:body))),
          if (widget.htmlParity) Padding(
            padding: EdgeInsets.fromLTRB(compact?14:16,8,compact?14:16,0),
            child: Divider(height:1,color:scheme.outlineVariant),
          ),
          Padding(padding:EdgeInsets.fromLTRB(compact?14:12,8,compact?14:12,compact?14:12),child:Row(mainAxisAlignment:MainAxisAlignment.end,children:[
            TextButton(
              style: widget.htmlParity ? TextButton.styleFrom(
                foregroundColor:scheme.primary, minimumSize:const Size(0,40),
                padding:const EdgeInsets.symmetric(horizontal:14,vertical:9),
                shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
                textStyle:const TextStyle(fontSize:15,fontWeight:FontWeight.w600)) : null,
              onPressed:()=>Navigator.of(context).pop(),child:Text(t(loc,'cancel'))),
            const SizedBox(width:8),
            FilledButton(
              style: widget.htmlParity ? FilledButton.styleFrom(
                minimumSize:const Size(0,40),
                padding:const EdgeInsets.symmetric(horizontal:14,vertical:9),
                shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(10)),
                textStyle:const TextStyle(fontSize:15,fontWeight:FontWeight.w600)) : null,
              onPressed:_submit,child:Text(t(loc,'save'))),
          ])),
        ]),
      ),
    );
  }
}

class _HtmlTimeWheel extends StatefulWidget {
  const _HtmlTimeWheel({super.key,required this.count,required this.initial,required this.onChanged,required this.itemExtent});
  final int count,initial;
  final double itemExtent;
  final ValueChanged<int> onChanged;
  @override
  State<_HtmlTimeWheel> createState()=>_HtmlTimeWheelState();
}
class _HtmlTimeWheelState extends State<_HtmlTimeWheel> {
  late final FixedExtentScrollController _controller=FixedExtentScrollController(initialItem:widget.initial);
  late int _selected=widget.initial;
  @override
  void dispose(){_controller.dispose();super.dispose();}
  @override
  Widget build(BuildContext context) {
    final scheme=Theme.of(context).colorScheme;
    return ListWheelScrollView.useDelegate(controller:_controller,itemExtent:widget.itemExtent,
      physics:const FixedExtentScrollPhysics(),diameterRatio:8,perspective:.0001,
      onSelectedItemChanged:(i){setState(()=>_selected=i);widget.onChanged(i);},
      childDelegate:ListWheelChildBuilderDelegate(childCount:widget.count,builder:(context,i)=>
        GestureDetector(onTap:()=>_controller.animateToItem(i,duration:const Duration(milliseconds:150),curve:Curves.easeOut),
          child:Center(child:Text(i.toString().padLeft(2,'0'),style:TextStyle(
            fontSize:i==_selected?22:20,fontWeight:i==_selected?FontWeight.w600:FontWeight.w400,
            color:i==_selected?scheme.onSurface:scheme.onSurfaceVariant.withValues(alpha:.65)))))));
  }
}
