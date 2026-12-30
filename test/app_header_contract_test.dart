import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_header.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('historical names are aliases, not separate components', () {
    expect(AppSettingsBackHeader, AppHeaderPage);
    expect(AppDesktopSectionControlRow, AppHeaderSection);
    expect(EditorV45Title, AppHeaderEditor);
  });

  for (final width in [390.0, 1440.0]) {
    testWidgets('one heading role preserves variant interaction at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final previous = currentLocale.value;
      currentLocale.value = 'en';
      addTearDown(() => currentLocale.value = previous);
      final controller = TextEditingController(text: 'Meeting');
      addTearDown(controller.dispose);

      Future<void> show(AppHeader header) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: appLightTheme,
            home: Scaffold(body: Column(children: [header])),
          ),
        );
        await tester.pump();
        expect(find.byWidgetPredicate((w) => w is AppHeader), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      int backs = 0, actions = 0, closes = 0;
      String? changed, submitted;
      await show(
        AppHeader.page(
          parentLabel: 'Settings',
          title: 'Categories',
          onBack: () => backs++,
          actions: [
            AppIconButton(
              icon: Icons.settings_outlined,
              tooltip: 'Configure',
              onPressed: () => actions++,
            ),
          ],
        ),
      );
      expect(find.text('Settings'), findsNothing);
      expect(find.text('Categories'), findsOneWidget);
      await tester.tap(find.byTooltip('Settings'));
      await tester.tap(find.byTooltip('Configure'));
      expect(backs, 1);
      expect(actions, 1);

      await show(
        AppHeader.section(
          title: 'Categories',
          controls: TextButton(
            onPressed: () => actions++,
            child: const Text('Configure'),
          ),
        ),
      );
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
      await tester.tap(find.text('Configure'));
      expect(actions, 2);

      await show(const AppHeader.sheet(title: 'Choose category'));
      expect(find.text('Choose category'), findsOneWidget);
      expect(find.byType(AppIconButton), findsNothing);

      await show(
        AppHeader.editor(
          controller: controller,
          onChanged: (v) => changed = v,
          onSubmitted: (v) => submitted = v,
          onClose: () => closes++,
          creating: false,
          writing: false,
        ),
      );
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pump();
      await tester.pump();
      final field = find.byType(EditableText);
      expect(field, findsOneWidget);
      await tester.enterText(field, 'Edited meeting');
      expect(changed, 'Edited meeting');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(submitted, 'Edited meeting');
      expect(find.text('Edited meeting'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      expect(closes, 1);
      expect(tester.takeException(), isNull);

      await show(
        AppHeader.editor(
          controller: controller,
          onChanged: (_) {},
          onClose: () => closes++,
          creating: false,
          writing: true,
          contextLabel: 'Record note',
          contextTime: '09:00 — 10:00',
        ),
      );
      expect(find.text('Record note'), findsOneWidget);
      expect(find.text('09:00 — 10:00'), findsOneWidget);
      await tester.tap(find.text('Done'));
      expect(closes, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
