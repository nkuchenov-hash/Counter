import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/shell_adaptive.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

/// One heading role. Named constructors expose only the properties that apply
/// to the chosen context. Each variant keeps its existing visual/interaction
/// contract; hosts continue to own their shell, scrolling and persistence.
sealed class AppHeader extends Widget {
  const factory AppHeader.page({
    Key? key,
    required String parentLabel,
    required String title,
    required VoidCallback onBack,
    List<Widget> actions,
  }) = AppHeaderPage;

  const factory AppHeader.section({
    Key? key,
    required String title,
    required Widget controls,
  }) = AppHeaderSection;

  const factory AppHeader.sheet({Key? key, required String title}) =
      AppHeaderSheet;

  const factory AppHeader.editor({
    Key? key,
    required TextEditingController controller,
    required ValueChanged<String> onChanged,
    required VoidCallback onClose,
    required bool creating,
    required bool writing,
    String? contextLabel,
    String? contextTime,
    ValueChanged<String>? onSubmitted,
  }) = AppHeaderEditor;
}

TextStyle? _titleLarge(BuildContext context) => Theme.of(
  context,
).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700);

/// A static section title for ordinary bottom sheets.
class AppHeaderSheet extends StatelessWidget implements AppHeader {
  const AppHeaderSheet({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    child: Text(title, style: _titleLarge(context)),
  );
}

/// Shared back-and-title row for pinned headers and app bars.
class AppHeaderPage extends StatelessWidget implements AppHeader {
  const AppHeaderPage({
    super.key,
    required this.parentLabel,
    required this.title,
    required this.onBack,
    this.actions = const <Widget>[],
  });

  final String parentLabel;
  final String title;
  final VoidCallback onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIconButton(
        icon: Icons.arrow_back_rounded,
        tooltip: parentLabel,
        onPressed: onBack,
        variant: AppIconButtonVariant.frosted,
        shape: AppIconButtonShape.circular,
        size: AppIconButtonSize.l,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _titleLarge(context),
        ),
      ),
      for (final action in actions) ...[const SizedBox(width: 4), action],
    ],
  );
}

/// Canonical one-line heading row for desktop primary sections.
///
/// Feature-owned controls live on the same line as the section name; the shell
/// must not add a second copy of the title above this row. Keep this chrome to
/// one visual line; section-specific content starts below it.
class AppHeaderSection extends StatelessWidget implements AppHeader {
  const AppHeaderSection({
    super.key,
    required this.title,
    required this.controls,
  });

  final String title;
  final Widget controls;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kShellDesktopContentHorizontalPadding,
        kShellDesktopContentTopPadding,
        kShellDesktopContentHorizontalPadding,
        6,
      ),
      child: SizedBox(
        height: AppControlTokens.height,
        child: Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 20),
            const Spacer(),
            controls,
          ],
        ),
      ),
    );
  }
}

/// Shared native editor chrome derived from the approved B1 prototype.
/// Domain mutations and persistence remain in the host edit sheets.
class AppHeaderEditor extends StatefulWidget implements AppHeader {
  const AppHeaderEditor({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClose,
    required this.creating,
    required this.writing,
    this.contextLabel,
    this.contextTime,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onClose;
  final bool creating, writing;
  final String? contextLabel, contextTime;
  @override
  State<AppHeaderEditor> createState() => _AppHeaderEditorState();
}

class _AppHeaderEditorState extends State<AppHeaderEditor> {
  final FocusNode _focus = FocusNode();
  bool _editing = false;
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editing = widget.creating || _editing;
    final titleStyle = TextStyle(
      fontSize: widget.writing ? 22 : 28,
      height: 1.22,
      fontWeight: FontWeight.w700,
      letterSpacing: -.65,
      color: scheme.onSurface,
    );
    // The title and pencil are one group, not two opposite-edge actions.
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        widget.writing ? 8 : 10,
        24,
        widget.writing ? 4 : 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.writing ? 42 : 40),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        fit: FlexFit.loose,
                        child: editing || widget.writing
                            ? AppTextField(
                                surface: AppTextFieldSurface.inlineTitle,
                                hintText: t(currentLocale.value, 'title_label'),
                                textInputAction: TextInputAction.done,
                                controller: widget.controller,
                                focusNode: _focus,
                                readOnly: !editing || widget.writing,
                                minLines: 1,
                                maxLines: 2,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                inlineTitleStyle: titleStyle,
                                onChanged: widget.onChanged,
                                onSubmitted: (raw) {
                                  widget.onSubmitted?.call(raw);
                                  if (!widget.creating)
                                    setState(() => _editing = false);
                                  _focus.unfocus();
                                },
                                onTap: () {
                                  if (!widget.creating &&
                                      !widget.writing &&
                                      !_editing) {
                                    setState(() => _editing = true);
                                    _focus.requestFocus();
                                  }
                                },
                              )
                            : GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  setState(() => _editing = true);
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted) _focus.requestFocus();
                                  });
                                },
                                child: ValueListenableBuilder<TextEditingValue>(
                                  valueListenable: widget.controller,
                                  builder: (context, value, _) => Text(
                                    value.text.isEmpty
                                        ? t(currentLocale.value, 'title_label')
                                        : value.text,
                                    style: titleStyle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                      ),
                      if (!widget.creating && !widget.writing)
                        AppIconButton(
                          tooltip: _editing
                              ? t(currentLocale.value, 'save')
                              : t(currentLocale.value, 'title_label'),
                          size: AppIconButtonSize.s,
                          onPressed: () {
                            setState(() => _editing = !_editing);
                            if (_editing) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _focus.requestFocus();
                              });
                            } else {
                              _focus.unfocus();
                            }
                          },
                          icon: _editing
                              ? Icons.check_rounded
                              : Icons.edit_outlined,
                        ),
                    ],
                  ),
                ),
                if (widget.writing)
                  AppButton.ghost(
                    onPressed: () =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    label: currentLocale.value == 'ru' ? 'Готово' : 'Done',
                  )
                else
                  AppIconButton(
                    size: AppIconButtonSize.s,
                    shape: AppIconButtonShape.circular,
                    variant: AppIconButtonVariant.filled,
                    onPressed: widget.onClose,
                    tooltip: currentLocale.value == 'ru' ? 'Закрыть' : 'Close',
                    icon: Icons.close_rounded,
                  ),
              ],
            ),
          ),
          if (widget.writing)
            Padding(
              padding: const EdgeInsets.only(top: 5, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.contextLabel ?? '',
                      style: TextStyle(
                        fontSize: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    widget.contextTime ?? '',
                    style: TextStyle(
                      fontSize: 14,
                      color: scheme.onSurfaceVariant,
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
