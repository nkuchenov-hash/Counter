import 'package:counter/core/app_icon_sizes.dart';
import 'dart:io';

import 'package:counter/core/category_color_palette.dart';
import 'package:counter/core/life_color_compat.dart' show kCategoryYellowGlyphTones;
import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/category_icon_svg_catalog.dart';
import 'package:counter/core/category_icon_catalog_generated.g.dart';
import 'package:counter/core/fluent_full_catalog_generated.g.dart';
import 'package:counter/features/settings/categories/category_icon_collection_preference.dart';
import 'package:counter/features/settings/categories/category_icon_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('human category subjects are curated independently of UI icons', () {
    final keys = kMatchedCategoryIcons.keys.toSet();
    expect(keys.length, greaterThan(200));
    final selectable = keys.where(isSelectableCategoryIconKey).toSet();
    final everyday = CategoryIconStore.catalogFor().map((e) => e.key).toSet();
    expect(everyday.intersection(keys), selectable);
    expect(everyday, containsAll(kCategorySupplementalIcons.keys));
    expect(everyday, containsAll([
      'fluent__showerhead', 'fluent__broom', 'fluent__sleep',
    ]));
    final expectedSubjects = [
      'person', 'dog', 'cat', 'tree', 'bicycle', 'car', 'taxi', 'bed',
      'couch', 'washer', 'dishwasher', 'tv', 'dumbbell', 'soccer',
      'clothes_hanger', 'oven', 'book_open',
    ];
    expect(selectable, containsAll(expectedSubjects));
    expect(selectable, isNot(contains('arrow_down')));
    expect(selectable, isNot(contains('chevron_left')));
    expect(selectable, isNot(contains('plus')));
    expect(selectable, isNot(contains('currency_euro')));
    expect(selectable, isNot(contains('fridge')));
    expect(selectable, isNot(contains('flowers')));
    expect(CategoryIconStore.isValidKey('fridge'), isTrue,
        reason: 'Previously saved Material artwork still renders.');
    for (final entry in kMatchedCategoryIcons.entries) {
      expect(entry.value.fluentOutline, isNot(entry.value.fluentFilled),
          reason: '${entry.key} must have separate Outline/Fill styles');
      expect(CategoryIconStore.isValidKey(entry.key), isTrue);
    }
  });

  test('starter collection is small and focused on everyday subjects', () {
    expect(kDefaultCategoryIconKeys.length, inInclusiveRange(25, 50));
    expect(kDefaultCategoryIconKeys.every(CategoryIconStore.isValidKey), isTrue);
    expect(kDefaultCategoryIconKeys, containsAll([
      'dog', 'cat', 'tree', 'car', 'taxi', 'bicycle', 'tv', 'washer',
      'dumbbell', 'clothes_hanger', 'book_open',
    ]));
    expect(kDefaultCategoryIconKeys, isNot(contains('arrow_left')));
    expect(kDefaultCategoryIconKeys, isNot(contains('banknotes')));
  });

  test('complete pinned Fluent library is available only on request', () {
    expect(kFullFluentCategoryIcons.length, greaterThan(2000));
    expect(CategoryIconStore.fullFluentCount,
        lessThanOrEqualTo(kFullFluentCategoryIcons.length + kCategorySupplementalIcons.length));
    final everyday = CategoryIconStore.catalogFor();
    final entire = CategoryIconStore.catalogFor(includeFullFluent: true);
    expect(entire.length, lessThanOrEqualTo(kFullFluentCategoryIcons.length + kCategorySupplementalIcons.length));
    expect(entire.length, greaterThan(2000));

    // No duplicate image in either gallery, even when aliases differ.
    final validGlyphs = <(IconData, IconData)>{
      for (final icon in kFullFluentCategoryIcons.values)
        (icon.fluentOutline, icon.fluentFilled),
    };
    for (final choices in [everyday, entire]) {
      final keys = choices.map((choice) => choice.key).toList();
      expect(keys.toSet().length, keys.length,
          reason: 'Each semantic ID appears exactly once');
      final artworks = <(IconData, IconData)>[];
      final supplementalArtworks = <String>{};
      for (final item in choices) {
        final supplemental = kCategorySupplementalIcons[item.key];
        if (supplemental != null) {
          expect(supplementalArtworks.add(supplemental.outlineSvg), isTrue);
          if (supplemental.supportsFill) {
            expect(supplemental.filledSvg, isNot(supplemental.outlineSvg));
            expect(supplementalArtworks.add(supplemental.filledSvg!), isTrue);
          }
          continue;
        }
        final icon = kMatchedCategoryIcons[item.key] ??
            kFullFluentCategoryIcons[item.key]!;
        final pair = (icon.fluentOutline, icon.fluentFilled);
        expect(validGlyphs, contains(pair),
            reason: '${item.key} must be Fluent, never Material');
        artworks.add(pair);
      }
      expect(artworks.toSet().length, artworks.length,
          reason: 'No duplicated glyphs are permitted in a category gallery');
    }
    expect(entire.any((item) => item.key == 'fluent__animal_dog'), isFalse,
        reason: 'Dog is already shown as a curated everyday icon.');
    for (final key in ['tv', 'shopping_bag', 'food']) {
      expect(everyday.where((item) => item.key == key).length, 1,
          reason: '$key was present in both catalogs and must not repeat');
    }
    expect(categoryPickerRepresentative('fluent__animal_dog'), 'dog');
    expect(categoryPickerRepresentative('fridge'), isNull);
    expect(everyday.where((entry) => entry.key.startsWith('fluent__'))
        .map((entry) => entry.key), containsAll([
          'fluent__toilet', 'fluent__showerhead', 'fluent__sleep',
        ]));
    expect(CategoryIconStore.isValidKey('fluent__animal_dog'), isTrue);
    expect(CategoryIconStore.isValidKey('fluent__vehicle_car'), isTrue);
  });

  test('old auto-selected giant libraries migrate, custom collections do not', () {
    expect(isLegacyAutoSelectedCollection([
      'home', 'heart', 'briefcase', 'calendar', 'folder', 'clock', 'star',
      'book', 'cart', 'cake', 'moon', 'bell', 'lock', 'camera', 'wallet',
      'gift', 'phone', 'document', 'cloud', 'tag', 'trophy', 'map',
      'key', 'light_bulb', 'pencil', 'musical_note',
    ]), isTrue);
    expect(isLegacyAutoSelectedCollection(
        kMatchedCategoryIcons.keys.take(103).toList()), isTrue);
    expect(isLegacyAutoSelectedCollection(
        kMatchedCategoryIcons.keys.take(144).toList()), isTrue);
    expect(isLegacyAutoSelectedCollection(['home', 'dog', 'taxi']), isFalse);
  });

  test('category manager and Notes use the same semantic renderer', () {
    final manager =
        File('lib/features/settings/categories/category_list_view.dart')
            .readAsStringSync();
    final notes =
        File('lib/features/notes/widgets/notes_library_production_shell.dart')
            .readAsStringSync();
    final folderTabs =
        File('lib/features/notes/widgets/notes_folder_pane.dart')
            .readAsStringSync();
    expect(manager, contains('CategoryGlyph(category: r,'));
    expect(manager, isNot(contains('Icon(categoryManagerIconFor(r)')));
    expect(notes, contains('category: rule,'));
    expect(notes, isNot(contains('IconData(rule.iconCodePoint!')));
    expect(folderTabs, contains('CategoryGlyph('));
  });

  test('picker prioritizes real-life subjects and preserves Outline/Fill', () {
    final picker = File(
      'lib/features/settings/categories/category_icon_picker.dart',
    ).readAsStringSync();
    expect(picker, contains('store.quickCatalog'));
    expect(picker, contains('CategoryIconStore.search(query)'));
    expect(picker, contains('category-icon-all-fluent'));
    expect(picker, contains('category-icon-my-icons'));
    expect(picker, contains('category-icon-favorite-toggle'));
    expect(picker, contains('Tooltip('));
    expect(picker, contains('maxCrossAxisExtent: 58'));
    expect(picker, contains('CategoryIconStore.isValidKey'));
    expect(picker, contains('category-icon-style-toggle'));
    expect(picker, contains('category-icon-apply'));
    expect(picker, isNot(contains('kCompleteFluentCategoryIcons')));
    expect(picker, isNot(contains('kCompleteHeroCategoryIcons')));
  });

  testWidgets('Appearance collection persistence keeps stable semantic IDs',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      final store = CategoryIconStore.instance;
      await store.ensureLoaded();
      await store.setQuickKeys(kDefaultCategoryIconKeys);
      await store.setQuickKeys(['home', 'tree', 'dog']);
      expect(store.quickKeys, ['house', 'tree', 'dog']);
      await store.setQuickKeys(['home', 'tree', 'dog', 'taxi',
          'fluent__animal_dog', 'fridge', 'door']);
      expect(store.quickKeys, contains('taxi'));
      expect(store.quickKeys.where((key) => key == 'dog').length, 1,
          reason: 'Fluent dog and curated dog are one icon, not two');
      expect(store.quickKeys, isNot(contains('fridge')));
      expect(store.quickKeys, isNot(contains('door')));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('takto.category.icon_quick_collection.v1'),
          contains('taxi'));
      await store.setQuickKeys(kDefaultCategoryIconKeys);
    });
  });

  test('Category settings expose searchable collection controls', () {
    final screen = File(
      'lib/features/settings/categories/category_icon_collection_preference.dart',
    ).readAsStringSync();
    final settings = File('lib/features/profile/menu/life_os_settings_tabs_page.dart')
        .readAsStringSync();
    final profile = File('lib/features/profile/profile_view.dart').readAsStringSync();
    expect(settings, contains('CategoryIconCollectionPreference'));
    expect(profile, isNot(contains('CategoryIconCollectionPreference')));
    expect(screen, contains('showCategoryIconCollectionEditor'));
    expect(screen, contains('matched-icon-collection-grid'));
    expect(screen, contains('reset-default-icons'));
    expect(screen, contains('save-icon-collection'));
    expect(screen, contains('clear-icon-collection'));
    expect(screen, contains('selected-icon-catalog'));
    expect(screen, contains('everyday-icon-catalog'));
  });

  testWidgets('My icons edits selected icons in one unified grid',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await CategoryIconStore.instance.ensureLoaded();
      await CategoryIconStore.instance.setQuickKeys(['home', 'folder', 'heart']);
    });
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: CategoryIconCollectionPreference(isRussian: false),
      )),
    ));
    await tester.tap(find.byKey(const ValueKey('manage-category-icons')));
    await tester.pumpAndSettle();
    final grid = find.byKey(const ValueKey('matched-icon-collection-grid'));
    final selectedGridFirst = tester.widget<GridView>(grid);
    expect((selectedGridFirst.childrenDelegate as SliverChildBuilderDelegate)
        .childCount, 3);
    final selectedKey = CategoryIconStore.instance.quickKeys.first;
    final home = find.byKey(ValueKey('custom-icon-$selectedKey'));
    expect(home, findsOneWidget);
    expect(find.descendant(of: home, matching: find.byIcon(Icons.check_circle)),
        findsNothing, reason: 'Selection tint without overlapping glyph');
    final selectionSemantics = find.ancestor(of: home, matching: find.byType(Semantics));
    expect(tester.widgetList<Semantics>(selectionSemantics)
        .any((element) => element.properties.selected == true), isTrue);

    await tester.tap(find.byKey(const ValueKey('everyday-icon-catalog')));
    await tester.pumpAndSettle();
    final everydayGrid = tester.widget<GridView>(grid);
    expect((everydayGrid.childrenDelegate as SliverChildBuilderDelegate).childCount,
        CategoryIconStore.catalogFor().length);
    final dog = find.byKey(const ValueKey('custom-icon-dog'));
    expect(dog, findsOneWidget);
    await tester.tap(dog); // One tap adds.
    await tester.pump();
    expect(find.textContaining('4 selected'), findsOneWidget);
    await tester.tap(dog); // Second tap removes.
    await tester.pump();
    expect(find.textContaining('3 selected'), findsOneWidget);
    expect(find.byKey(const ValueKey('selected-icon-catalog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('selected-icon-catalog')));
    await tester.pumpAndSettle();
    final selectedGrid = tester.widget<GridView>(grid);
    expect((selectedGrid.childrenDelegate as SliverChildBuilderDelegate).childCount,
        3);
    expect(find.byKey(const ValueKey('toggle-icon-catalog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('toggle-icon-catalog')));
    await tester.pumpAndSettle();
    final fluentGrid = tester.widget<GridView>(grid);
    expect((fluentGrid.childrenDelegate as SliverChildBuilderDelegate).childCount,
        CategoryIconStore.catalogFor(includeFullFluent: true).length);
    expect(find.textContaining('shown'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('clear-icon-collection')));
    await tester.pump();
    expect(find.textContaining('0 selected'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reset-default-icons')));
    await tester.pump();
    expect(find.textContaining('${kDefaultCategoryIconKeys.length} selected'),
        findsOneWidget);
  });

  test('human-first catalog covers everyday life and keeps legacy art', () {
    expect(kHumanCategorySubjects.length, greaterThanOrEqualTo(110));
    expect(kDefaultCategoryIconKeys.take(5),
        ['dog', 'cat', 'tree', 'car', 'taxi']);
    expect(kDefaultCategoryIconKeys.indexOf('dog'),
        lessThan(kDefaultCategoryIconKeys.indexOf('work')));
    expect(kDefaultCategoryIconKeys, isNot(contains('fridge')));
    expect(kDefaultCategoryIconKeys, isNot(contains('flowers')));
    expect(isSelectableCategoryIconKey('arrow_left'), isFalse);
    expect(CategoryIconStore.isValidKey('arrow_left'), isTrue,
        reason: 'Previously saved controls must remain renderable.');
  });

  testWidgets('actual category picker shows dogs and cars before technical art',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showCategoryIconPicker(context,
              initial: const CategoryIconSelection('home')),
          child: const Text('Open icon picker'),
        ),
      )),
    ));
    await tester.tap(find.text('Open icon picker'));
    await tester.pumpAndSettle();
    // Full library is the default, with everyday subjects first.
    final all = find.byKey(const ValueKey('category-icon-all-fluent'));
    expect(tester.widget<ChoiceChip>(all).selected, isTrue);
    expect(find.byKey(const ValueKey('category-icon-everyday')), findsNothing);
    expect(find.byKey(const ValueKey('category-icon-dog')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-icon-car')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('category-icon-all-fluent')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'animal_dog');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-icon-dog')), findsOneWidget);
    expect(find.byKey(const ValueKey('category-icon-fluent__animal_dog')),
        findsNothing, reason: 'Official alias must not show a second dog');
    await tester.tap(find.byKey(const ValueKey('category-icon-my-icons')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'dog');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-icon-dog')), findsOneWidget,
        reason: 'Search must be global even when My icons is active.');
  });

  test('picker has no build/count debug footer; deployment keeps cache guard', () {
    final picker = File(
      'lib/features/settings/categories/category_icon_picker.dart',
    ).readAsStringSync();
    final collection = File(
      'lib/features/settings/categories/category_icon_collection_preference.dart',
    ).readAsStringSync();
    final html = File('web/index.html').readAsStringSync();
    final deploy = File('.github/workflows/deploy.yml').readAsStringSync();
    expect(picker, isNot(contains('icon-picker-build-and-count')));
    expect(picker, isNot(contains('AppBuildInfo.gitCommit')));
    expect(collection, contains('showCategoryIconCollectionEditor'));
    expect(html, contains('lifeos-legacy-sw-upgraded'));
    expect(deploy, contains('Retire obsolete Flutter cache-first service worker'));
  });

  test('old family-specific keys map to shared semantics safely', () {
    final migrated = CategoryIconSelection.fromJson(
      {'key': 'shopping_cart', 'filled': true});
    expect(migrated, const CategoryIconSelection('cart', filled: true));
    expect(CategoryIconStore.canonicalKey('food_cake'), 'cake');
    expect(CategoryIconStore.canonicalKey('weather_moon'), 'moon');
    expect(CategoryIconStore.canonicalKey('book_open'), 'book_open');
    expect(CategoryIconStore.canonicalKey('unmapped_icon'), isNull);
    // Unsupported old choices are not discarded from local storage.
    expect(CategoryIconSelection.fromJson({'key': 'unmapped_icon'})?.key,
        'unmapped_icon');
  });

  test('v7 category icon plates keep the official yellow hierarchy', () {
    final tones = kCategorySelectableTones;
    final expectedAlpha = <double>[0.13, 0.17, 0.21];
    for (var i = 0; i < tones.length; i++) {
      final accent = kNordicFood[tones[i]]!;
      expect(categoryIconPlateColor(accent).a,
          closeTo(expectedAlpha[i], 0.001));
      expect(categoryIconGlyphColor(accent), kCategoryYellowGlyphTones[i]);
      expect(accent.toARGB32(), kNordicFood[tones[i]]!.toARGB32(),
          reason: 'Only rendering changes; persist original category colors');
    }
    expect(categoryIconPlateColor(kNordicWork[400]!).a,
        closeTo(0.12, 0.001));
    expect(categoryIconPlateColor(kNordicWork[500]!).a,
        closeTo(0.15, 0.001));
    expect(categoryIconPlateColor(kNordicWork[600]!).a,
        closeTo(0.18, 0.001));
    final custom = const Color(0xFFABC123);
    expect(categoryIconGlyphColor(custom), custom,
        reason: 'Custom colors cannot be silently replaced');
    expect(categoryIconPlateColor(custom).a, closeTo(0.15, 0.001));
  });

  testWidgets('category icons use a single original glyph at every size and hue',
      (tester) async {
    final cases = [
      ('dog', false, 22.0, kNordicFood[500]!),
      ('cat', false, 18.0, kNordicWork[500]!),
      ('tree', false, 24.0, kNordicPeople[500]!),
      ('car', false, 32.0, kNordicFood[500]!),
      ('folder', true, 22.0, kNordicFood[500]!),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Row(children: [
          for (final (key, filled, size, color) in cases)
            CategorySvgIcon(
              key: ValueKey(key),
              selection: CategoryIconSelection(key, filled: filled),
              size: size,
              color: color,
              semanticLabel: key,
            ),
        ]),
      ),
    ));
    for (final (key, filled, size, color) in cases) {
      final component = find.byKey(ValueKey(key));
      final glyph = find.descendant(of: component, matching: find.byType(Icon));
      final artwork = kMatchedCategoryIcons[key]!;
      expect(glyph, findsOneWidget);
      final icon = tester.widget<Icon>(glyph);
      expect(icon.icon, filled ? artwork.fluentFilled : artwork.fluentOutline);
      final expectedSize = AppIconSizes.atLeastMinimum(size);
      expect(icon.size, expectedSize);
      expect(icon.color, categoryIconGlyphColor(color));
      expect(icon.semanticLabel, key);
      expect(tester.getSize(component), Size.square(expectedSize));
      expect(find.descendant(of: component, matching: find.byType(Stack)),
          findsNothing, reason: 'No overlaid glyph layer');
      expect(find.descendant(of: component, matching: find.byType(Text)),
          findsNothing, reason: 'No second stroked text glyph');
    }
  });
}
