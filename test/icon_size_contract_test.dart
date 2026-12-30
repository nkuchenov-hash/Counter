import 'package:counter/core/app_icon_sizes.dart';
import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_timezone_icon.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_controls.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_sections.dart';
import 'package:counter/features/settings/categories/category_row_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('visible icon scale has a shared floor, not a control-size floor', () {
    expect(AppIconSizes.minimum, 20);
    expect(AppIconSizes.standard, 24);
    expect(AppIconSizes.large, 32);
    expect(AppIconSizes.atLeastMinimum(16), 20);
    expect(AppIconSizes.atLeastMinimum(18), 20);
    expect(AppIconSizes.atLeastMinimum(32), 32);
    for (final depth in [0, 1, 2, 3]) {
      for (final side in [48.0, 66.0, 96.0, 120.0]) {
        final layout = CategoryDepthLayout.forDepthAndSide(depth, side);
        expect(layout.iconBrowse, greaterThanOrEqualTo(20));
        expect(layout.addGlyphSize, greaterThanOrEqualTo(20));
      }
    }
  });

  testWidgets('actual render owners and inherited Material glyphs stay >=20', (
    tester,
  ) async {
    final controller = TextEditingController();
    for (final theme in [appLightTheme, appDarkTheme]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in AppButtonSize.values)
                  AppButton.primary(
                    label: 'OK',
                    size: size,
                    icon: Icons.add,
                    onPressed: () {},
                  ),
                for (final size in AppIconButtonSize.values)
                  AppIconButton(
                    icon: Icons.settings,
                    tooltip: 'Settings',
                    size: size,
                    onPressed: () {},
                  ),
                FilledButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('A'),
                ),
                TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('B'),
                ),
                OutlinedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('C'),
                ),
                ElevatedButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('D'),
                ),
                AppRemovableChip(
                  label: const Text('Chip'),
                  avatar: const Icon(Icons.work_outline),
                  onDeleted: () {},
                ),
                const CategorySvgIcon(
                  selection: CategoryIconSelection('home'),
                  size: 16,
                ),
                const CategorySvgIcon(
                  selection: CategoryIconSelection('material__faucet'),
                  size: 16,
                ),
                const AppTimezoneIcon(
                  timezoneKey: AppTimezoneIconKey.utc,
                  size: 16,
                ),
                const PlanCardRecurringGlyph(),
                const PlanCardScheduleConflictIcon(),
                PlanCardCheckbox(
                  selectMode: false,
                  isSelected: false,
                  displayIsDone: true,
                  toggleDoneEnabled: true,
                  onToggleDone: () {},
                ),
                SizedBox(
                  width: 250,
                  child: AppTextField(
                    controller: controller,
                    variant: AppTextFieldVariant.search,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final element in find.byType(Icon).evaluate()) {
        final icon = element.widget as Icon;
        final effective = icon.size ?? IconTheme.of(element).size ?? 24;
        expect(effective, greaterThanOrEqualTo(20), reason: '${icon.icon}');
        final box = element.renderObject as RenderBox;
        expect(
          box.size.width,
          greaterThanOrEqualTo(20 - .01),
          reason: '${icon.icon}: width',
        );
        expect(
          box.size.height,
          greaterThanOrEqualTo(20 - .01),
          reason: '${icon.icon}: height',
        );
      }
      expect(
        tester.getSize(find.byType(SvgPicture).first),
        const Size.square(20),
      );
      expect(
        tester.getSize(find.byType(AppTimezoneIcon)),
        const Size.square(20),
      );
      final buttons = find.byType(AppIconButton);
      expect(tester.getSize(buttons.at(0)), const Size.square(32));
      expect(tester.getSize(buttons.at(1)), const Size.square(44));
      expect(tester.getSize(buttons.at(2)), const Size.square(48));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
    controller.dispose();
  });
}
