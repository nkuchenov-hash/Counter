import 'dart:ui' as ui;
import 'package:counter/core/app_colors.dart';
import 'package:counter/core/widgets/app_menu_icons.dart';
import 'package:flutter/material.dart';
import 'package:counter/core/widgets/editor_pointer_feedback.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/features/notes/notes_glm_surface.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:intl/intl.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/shared/categories/picker/category_tree_picker.dart';

/// Shared native editor chrome derived from the approved B1 prototype.
/// Domain mutations and persistence remain in the host edit sheets.
class EditorV45Title extends StatefulWidget {
  const EditorV45Title({super.key, required this.controller, required this.onChanged,
    required this.onClose, required this.creating, required this.writing,
    this.contextLabel, this.contextTime, this.titleHint, this.readingProgress = 0,
    this.hasChanges = false, this.onSave});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClose;
  final VoidCallback? onSave;
  final bool hasChanges;
  final bool creating, writing;
  final String? contextLabel, contextTime, titleHint;
  final double readingProgress;
  @override
  State<EditorV45Title> createState() => _EditorV45TitleState();
}
class _EditorV45TitleState extends State<EditorV45Title> {
  final FocusNode _focus = FocusNode();
  bool _editing = false;
  @override
  void initState() {
    super.initState();
    _focus.addListener(_finishTitleEditingOnBlur);
  }
  void _finishTitleEditingOnBlur() {
    if (mounted && !_focus.hasFocus && _editing) setState(() => _editing = false);
  }
  @override
  void dispose() { _focus.removeListener(_finishTitleEditingOnBlur); _focus.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editing = widget.creating || _editing;
    final titleStyle = TextStyle(fontSize: widget.writing ? 22 : 28 - 10 * widget.readingProgress, height: 1.22,
      fontWeight: widget.creating && widget.controller.text.isEmpty ? FontWeight.w500 : FontWeight.w700, letterSpacing: -.65, color: scheme.onSurface);
    // The title is directly editable; the single trailing action represents the draft state.
    return Padding(
      padding: EdgeInsets.fromLTRB(24, widget.writing ? 8 : 10 - 4 * widget.readingProgress, 24, widget.writing ? 4 : 12 - 8 * widget.readingProgress),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ConstrainedBox(constraints: BoxConstraints(minHeight: widget.writing ? 42 : 40 - 8 * widget.readingProgress), child: Row(children: [
          Expanded(child: Row(children: [
          Flexible(fit: FlexFit.loose, child: editing || widget.writing
            ? AppTextField(
            surface: AppTextFieldSurface.inlineTitle,
            hintText: widget.titleHint ?? t(currentLocale.value, 'title_label'),
            textInputAction: TextInputAction.done,
            controller: widget.controller, focusNode: _focus,
            readOnly: !editing || widget.writing,
            minLines: 1, maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            inlineTitleStyle: titleStyle,
            inlineTitleHintColor: NotesFigmaTokens.textSecondary(context).withValues(alpha: widget.creating ? .73 : .55),
            onChanged: widget.onChanged,
            onSubmitted: (_) { if (!widget.creating) setState(() => _editing = false); _focus.unfocus(); },
            onTap: () { if (!widget.creating && !widget.writing && !_editing) {
              setState(() => _editing = true); _focus.requestFocus();
            }},
          ) : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () { setState(() => _editing = true); WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _focus.requestFocus(); }); },
            child: ValueListenableBuilder<TextEditingValue>(valueListenable: widget.controller,
              builder: (context, value, _) => Text(value.text.isEmpty ? t(currentLocale.value, 'title_label') : value.text,
                style: titleStyle, maxLines: 2, overflow: TextOverflow.ellipsis)),
          )),
          ])),
          const SizedBox(width: 10),
          AppIconButton(
            key: const ValueKey('v45-single-header-action'),
            size: AppIconButtonSize.l, shape: AppIconButtonShape.circular,
            variant: AppIconButtonVariant.frosted,
            icon: widget.hasChanges && widget.onSave != null
              ? Icons.check_rounded
              : widget.writing ? AppMenuIcons.icon(AppMenuIconRole.back) : AppMenuIcons.icon(AppMenuIconRole.close),
            tooltip: widget.hasChanges && widget.onSave != null
              ? t(currentLocale.value, 'save')
              : widget.writing ? (currentLocale.value == 'ru' ? 'Назад' : 'Back')
                : (currentLocale.value == 'ru' ? 'Закрыть' : 'Close'),
            onPressed: widget.hasChanges && widget.onSave != null
              ? widget.onSave
              : widget.writing ? () => FocusManager.instance.primaryFocus?.unfocus() : widget.onClose,
          ),
        ])),
        TweenAnimationBuilder<double>(
          tween: Tween(end: widget.writing ? 1.0 : 0.0),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 340),
          curve: Curves.easeInOutCubic,
          builder: (_, amount, child) => ClipRect(child: Align(alignment: Alignment.topCenter,
            heightFactor: amount, child: ExcludeSemantics(excluding: !widget.writing,
              child: Opacity(opacity: amount,child: child)))),
          child: Padding(padding: const EdgeInsets.only(top:5,bottom:4),
            child: Row(children:[
              Expanded(child: Text(widget.contextLabel ?? '',style:TextStyle(fontSize:14,color:scheme.onSurfaceVariant))),
              Text(widget.contextTime ?? '',style:TextStyle(fontSize:14,color:scheme.onSurfaceVariant)),
            ])),
        ),
      ]),
    );
  }
}

/// Use the current app locale when available; the widget remains safe before
/// the international date-symbol tables have finished initializing.
String editorV45Date(BuildContext context, DateTime date) {
  try {
    return DateFormat('d MMMM, E', currentLocale.value).format(date);
  } catch (_) {
    return MaterialLocalizations.of(context).formatShortDate(date);
  }
}

String editorV45Time(DateTime? date) => date == null ? '—:—' :
  '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
String editorV45Range(DateTime? start, DateTime? end) =>
  start == null ? '' : end == null ? editorV45Time(start) : '${editorV45Time(start)} — ${editorV45Time(end)}';

class EditorV45TimeCard extends StatelessWidget {
  const EditorV45TimeCard({super.key, this.start, this.end, this.fallbackDate,
    required this.onStart, this.onEnd, this.running = false, this.compact = false, this.readingProgress});
  final DateTime? start, end, fallbackDate;
  final ValueChanged<Rect?> onStart;
  final ValueChanged<Rect?>? onEnd;
  final bool running, compact;
  final double? readingProgress;
  @override
  Widget build(BuildContext context) {
    final p = readingProgress ?? (compact ? 1.0 : 0.0);
    final s = Theme.of(context).colorScheme;
    final ru = currentLocale.value == 'ru';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final duration = start != null && end != null && !running ? end!.difference(start!) : null;
    final mins = duration?.inMinutes ?? -1;
    final label = mins < 0 ? '' : [
      if (mins >= 1440) '${mins ~/ 1440} ${ru ? 'д' : 'd'}',
      if (mins ~/ 60 % 24 > 0) '${mins ~/ 60 % 24} ${ru ? 'ч' : 'h'}',
      if (mins % 60 > 0 || mins == 0) '${mins % 60} ${ru ? 'мин' : 'min'}',
    ].join(' ');
    return Container(
      padding: EdgeInsets.fromLTRB(14, 14 - 9*p, 14, 12 - 8*p),
      decoration: BoxDecoration(color: dark ? AppColors.editorTimeCardDark : AppColors.editorTimeCardLight, borderRadius: BorderRadius.circular(18),
        border: Border.all(color: dark ? AppColors.editorRuleDark : AppColors.editorRuleLight)),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _EditorTimePoint(label: ru ? 'Начало' : 'Start', value: start,
            fallbackDate: fallbackDate, onTap: onStart, compact: compact, readingProgress: p)),
          const SizedBox(width: 14),
          Expanded(child: _EditorTimePoint(label: ru ? 'Окончание' : 'End', value: end,
            fallbackDate: fallbackDate, onTap: onEnd, end: true, running: running, compact: compact, readingProgress: p)),
        ]),
        if (label.isNotEmpty) Padding(padding: EdgeInsets.only(top: 12 - 8*p),
          child: Row(children: [
            const _DurationLine(), Padding(padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(label, style: TextStyle(fontSize: 13, color: s.onSurfaceVariant))),
            const _DurationLine(reverse: true),
          ])),
      ]),
    );
  }
}
class _DurationLine extends StatelessWidget {
  const _DurationLine({this.reverse = false});
  final bool reverse;
  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline;
    final dot = Container(width: 5, height: 5, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
    final line = Expanded(child: Container(height: 1, color: color));
    return Expanded(child: Row(children: reverse ? [line, dot] : [dot, line]));
  }
}
// HTML v45 B1: interaction is painted inside a fixed hit target.
// The date, time and chevron react together; no nested hover card.
class _EditorTimePoint extends StatefulWidget {
  const _EditorTimePoint({required this.label, this.value, this.fallbackDate, this.onTap, this.end = false, this.running = false, this.compact = false, this.readingProgress});
  final String label;
  final DateTime? value, fallbackDate;
  final ValueChanged<Rect?>? onTap;
  final bool end, running, compact;
  final double? readingProgress;
  @override
  State<_EditorTimePoint> createState() => _EditorTimePointState();
}

class _EditorTimePointState extends State<_EditorTimePoint> {
  final _timeKey = GlobalKey();
  DateTime? _formattedDate;
  String? _formattedLocale;
  String _dateLabel = '—';

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final date = widget.value ?? widget.fallbackDate;
    final locale = currentLocale.value;
    if (date != _formattedDate || locale != _formattedLocale) {
      _dateLabel = date == null ? '—' : editorV45Date(context, date);
      _formattedDate = date;
      _formattedLocale = locale;
    }
    final value = widget.value;
    final running = widget.running;
    final end = widget.end;
    final onTap = widget.onTap;
    final label = widget.label;
    final timeLabel = running ? t(locale, 'running_label') : editorV45Time(value);
    final p = widget.readingProgress ?? (widget.compact ? 1.0 : 0.0);
    return _EditorFlatInteraction(
      pressScale: .97,
      onTap: onTap == null ? null : () {
        final render = _timeKey.currentContext?.findRenderObject();
        final rect = render is RenderBox && render.hasSize ? render.localToGlobal(Offset.zero) & render.size : null;
        onTap!(rect);
      },
      builder: (context, amount) {
        final dim = Color.lerp(s.onSurfaceVariant,s.primary,amount)!;
        final ink = Color.lerp(value == null && !running ? s.onSurfaceVariant : s.onSurface,s.primary,amount)!;
        final time = Text(timeLabel, key:_timeKey,
          maxLines:1, style:TextStyle(fontSize:running ? 16 : 32-10*p, height:1.13,
          fontWeight:value == null && !running ? FontWeight.w500 : FontWeight.w700,color:ink));
        final chevron = Icon(Icons.expand_more_rounded,size:17,color:dim);
        return Column(crossAxisAlignment:end ? CrossAxisAlignment.end : CrossAxisAlignment.start,children:[
          Text(label,style:TextStyle(fontSize:14-2*p,color:dim)),
          SizedBox(height:4-3*p),
          FittedBox(fit:BoxFit.scaleDown,alignment:end ? Alignment.centerRight : Alignment.centerLeft,
            child:Row(mainAxisSize:MainAxisSize.min,children:[
              if(end && onTap != null) chevron,time,if(!end && onTap != null) chevron,
            ])),
          SizedBox(height:4-3*p),
          Text(_dateLabel,maxLines:1,overflow:TextOverflow.ellipsis,
            style:TextStyle(fontSize:14-2*p,color:dim)),
        ]);
      });
  }
}

class _EditorFlatInteraction extends StatefulWidget {
  const _EditorFlatInteraction({required this.onTap,required this.builder,this.pressScale=.97});
  final VoidCallback? onTap;
  final Widget Function(BuildContext,double) builder;
  final double pressScale;
  @override
  State<_EditorFlatInteraction> createState()=>_EditorFlatInteractionState();
}
class _EditorFlatInteractionState extends State<_EditorFlatInteraction> {
  bool _hover=false,_pressed=false,_focus=false;
  @override
  Widget build(BuildContext context) {
    final reduced=MediaQuery.disableAnimationsOf(context);
    final enabled=widget.onTap!=null;
    final active=enabled && (_hover||_pressed||_focus);
    final transparent=Theme.of(context).colorScheme.primary.withValues(alpha:0);
    return InkWell(
      onTap:widget.onTap,
      onHover:(v)=>setState(()=>_hover=v),
      onHighlightChanged:(v)=>setState(()=>_pressed=v),
      onFocusChange:(v)=>setState(()=>_focus=v),
      splashFactory:NoSplash.splashFactory,
      overlayColor:WidgetStatePropertyAll(transparent),
      mouseCursor:enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child:TweenAnimationBuilder<double>(
        duration:reduced ? Duration.zero : const Duration(milliseconds:120),
        curve:const Cubic(.25,.1,.25,1), // CSS ease
        tween:Tween(end:enabled && _pressed && !reduced ? widget.pressScale : 1.0),
        builder:(context,scale,child)=>Transform.scale(scale:scale,transformHitTests:false,child:child),
        child:TweenAnimationBuilder<double>(
          duration:reduced ? Duration.zero : const Duration(milliseconds:150),
          curve:const Cubic(.25,.1,.25,1),tween:Tween(end:active ? 1.0 : 0.0),
          builder:(context,value,_)=>widget.builder(context,value),
        ),
      ),
    );
  }
}

class EditorV45MetadataRow extends StatelessWidget {
  const EditorV45MetadataRow({super.key, required this.icon, required this.label, required this.value, this.onTap, this.readingProgress, this.expanded = false});
  final IconData icon;
  final String label, value;
  final bool expanded;
  final VoidCallback? onTap;
  final double? readingProgress;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return _EditorFlatInteraction(onTap:onTap, builder:(context,amount) {
      final dim=Color.lerp(s.onSurfaceVariant,s.primary,expanded ? 1 : amount)!;
      final ink=Color.lerp(s.onSurface,s.primary,expanded ? 1 : amount)!;
      return ConstrainedBox(constraints:BoxConstraints(minHeight:readingProgress==null ? 48 : 48-14*readingProgress!),
        child:Row(children:[
          Icon(icon,size:20,color:dim),const SizedBox(width:8),
          Text(label,style:TextStyle(fontSize:16,color:dim)),const SizedBox(width:8),
          Expanded(child:Text(value,textAlign:TextAlign.end,maxLines:1,softWrap:false,overflow:TextOverflow.ellipsis,style:TextStyle(fontSize:16,fontWeight:FontWeight.w500,color:ink))),
          const SizedBox(width:4),AnimatedRotation(turns:expanded ? .5 : 0,
            duration:MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:150),
            child:Icon(Icons.expand_more_rounded,size:16,color:dim)),
        ]));
    });
  }
}

/// Non-modal, anchored choice menu matching the B1 HTML listbox.
class EditorV45ChoiceRow extends StatefulWidget {
  const EditorV45ChoiceRow({super.key,required this.icon,required this.label,
    required this.value,required this.options,required this.onChanged,this.readingProgress});
  final IconData icon;
  final String label,value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final double? readingProgress;
  @override
  State<EditorV45ChoiceRow> createState()=>_EditorV45ChoiceRowState();
}
class _EditorV45ChoiceRowState extends State<EditorV45ChoiceRow> {
  final _anchor=GlobalKey();
  bool _open=false;
  Future<void> _show() async {
    if(_open)return;
    final row=_anchor.currentContext?.findRenderObject();
    final overlay=Navigator.of(context).overlay?.context.findRenderObject();
    if(row is! RenderBox || overlay is! RenderBox)return;
    final rect=Rect.fromPoints(row.localToGlobal(Offset.zero,ancestor:overlay),
      row.localToGlobal(row.size.bottomRight(Offset.zero),ancestor:overlay));
    final width=rect.width.clamp(0.0,235.0).toDouble();
    final theme=Theme.of(context),s=theme.colorScheme;
    setState(()=>_open=true);
    final selected=await showMenu<String>(
      context:context,useRootNavigator:false,
      position:RelativeRect.fromRect(Rect.fromLTWH(rect.right-width,rect.bottom+3,width,0),Offset.zero & overlay.size),
      constraints:BoxConstraints.tightFor(width:width),
      color:s.surface,surfaceTintColor:Colors.transparent,
      elevation:5,shadowColor:Colors.black.withValues(alpha:.13),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(13),side:BorderSide(color:s.outlineVariant)),
      menuPadding:const EdgeInsets.all(5),
      items:widget.options.map((value){
        final active=value==widget.value;
        return PopupMenuItem<String>(
          key:ValueKey('editor-choice-$value'),value:value,
          height:48,padding:EdgeInsets.zero,
          child:Container(height:48,padding:const EdgeInsets.symmetric(horizontal:12),
            decoration:BoxDecoration(
              color:active?s.onSurface.withValues(alpha:.08):Colors.transparent,
              borderRadius:BorderRadius.circular(8)),
            child:Row(children:[
              Expanded(child:Text(value,style:TextStyle(fontSize:16,height:1.3,
                fontWeight:active?FontWeight.w500:FontWeight.w400,color:s.onSurface))),
              if(active)Icon(Icons.check_rounded,key:const ValueKey('editor-choice-selected'),size:17,color:s.primary)
              else const SizedBox(width:17),
            ])),
        );
      }).toList(),
    );
    if(!mounted)return;
    setState(()=>_open=false);
    if(selected!=null)widget.onChanged(selected);
  }
  @override
  Widget build(BuildContext context)=>EditorV45MetadataRow(
    key:_anchor,icon:widget.icon,label:widget.label,value:widget.value,
    readingProgress:widget.readingProgress,expanded:_open,onTap:_show);
}

class EditorV45CategoryRow extends StatelessWidget {
  const EditorV45CategoryRow({super.key, required this.value, required this.display, required this.onChanged, this.readingProgress});
  final int? value;
  final String display;
  final ValueChanged<int> onChanged;
  final double? readingProgress;
  @override
  Widget build(BuildContext context) => EditorV45MetadataRow(icon: AppMenuIcons.icon(AppMenuIconRole.folder),
    label: t(currentLocale.value, 'category_label'), value: display, readingProgress: readingProgress,
    onTap: () async { final id = await showCategoryTreePicker(context, initialCategoryId: value);
      if (id != null && context.mounted) onChanged(id); });
}

class EditorV45Actions extends StatelessWidget {
  const EditorV45Actions({super.key, required this.primaryLabel, required this.onPrimary, this.onCancel, this.onDelete, this.onStop, this.bottomInsetOverride});
  final String primaryLabel;
  final VoidCallback? onPrimary, onCancel, onDelete, onStop;
  final double? bottomInsetOverride;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final loc = currentLocale.value;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final nativePhone = Theme.of(context).platform == TargetPlatform.android && MediaQuery.widthOf(context) < 600;
    final pill = DecoratedBox(key: const ValueKey('v45-action-pill'), decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark
          ? [AppColors.editorGlassDarkTop.withValues(alpha: .65), AppColors.editorGlassDarkBottom.withValues(alpha: .53)]
          : [AppNeutralTones.white.withValues(alpha: .70), AppNeutralTones.white.withValues(alpha: .56)]),
        borderRadius: BorderRadius.circular(29), border: Border.all(color: s.outlineVariant),
        boxShadow: [BoxShadow(color: s.shadow.withValues(alpha: .06), blurRadius: 14, offset: const Offset(0, 3))]),
        child: Padding(padding: const EdgeInsets.all(5), child: Row(children: [
          if (onStop != null) AppIconButton(onPressed: onStop, tooltip: t(loc, 'stop'), icon: Icons.stop_rounded),
          if (onDelete != null) Expanded(flex: 100, child: EditorPressFeedback(pressedScale:.97,child:TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: s.error, minimumSize: const Size(0, 44)),
            onPressed: onDelete, icon: const Icon(Icons.delete_outline, size: 18), label: Text(t(loc, 'delete')))))
          else if (onCancel != null) Expanded(flex: 100, child: AppButton.ghost(onPressed: onCancel, label: t(loc, 'cancel'))),
          if (onDelete != null || onCancel != null) const SizedBox(width: 14),
          Expanded(flex: 155, child: AppButton.primary(onPressed: onPrimary, label: primaryLabel)),
        ])));
    return SafeArea(top: false, minimum: EdgeInsets.fromLTRB(24, 4, 24, bottomInsetOverride ?? _v45ActionBottomInset(context)),
      child: Align(alignment: Alignment.bottomCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: nativePhone || EditorInteractionScope.enabledOf(context)
          ? RepaintBoundary(child: pill)
          : ClipRRect(borderRadius: BorderRadius.circular(29),
          child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9), child: pill)),
      )),
    );
  }
}

/// Keep the editor subtree mounted while chrome slides out of the way.
class EditorV45Collapsible extends StatelessWidget {
  const EditorV45Collapsible({super.key, required this.collapsed, required this.child});
  final bool collapsed;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: collapsed ? 0.0 : 1.0),
    duration: MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.viewInsetsOf(context).bottom > 0
      ? Duration.zero : const Duration(milliseconds: 340),
    curve: Curves.easeInOutCubic,
    // Keep actual details visible and mounted during the closing transition.
    // The clipping height changes, not the underlying content's geometry.
    builder: (context, amount, child) => ClipRect(
      child: Align(alignment: Alignment.topCenter, heightFactor: amount,
        child: ExcludeSemantics(excluding: collapsed,
          child: IgnorePointer(ignoring: collapsed, child: child)))),
    child: child,
  );
}

double _v45ActionBottomInset(BuildContext context) =>
  MediaQuery.widthOf(context) >= 768 ? 14 : 22;

/// Overlay actions on the same feathered paper surface as Notes tools.
class EditorV45ActionOverlay extends StatelessWidget {
  const EditorV45ActionOverlay({super.key, required this.content, required this.actions, required this.visible});
  final Widget content, actions;
  final bool visible;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    Positioned.fill(child: content),
    Positioned(left: 0, right: 0, bottom: 0,
      child: IgnorePointer(ignoring: !visible, child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0,.15),
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 340), curve: Curves.easeInOutCubic,
        child: AnimatedOpacity(opacity: visible ? 1 : 0,
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 340), curve: Curves.easeInOutCubic,
          child: NotesBottomGlassFade(height: 100,
        toolbarBottomInset: _v45ActionBottomInset(context),
        apertureMaxWidth: 440, apertureSideInset: 24, apertureHeight: 56,
        enableBackdropBlur: false,
        child: Align(alignment: Alignment.bottomCenter, child: actions)))))),
  ]);
}
