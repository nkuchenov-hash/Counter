import 'package:counter/data/local_sync/category_local_journal.dart';
import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/core/category_icon_catalog_generated.g.dart';
import 'package:counter/core/fluent_full_catalog_generated.g.dart';
import 'package:counter/core/category_icon_ru_vocabulary.dart';
import 'package:counter/core/category_icon_svg_catalog.dart';
import 'package:counter/core/category_icon_labels.dart';
import 'package:counter/features/settings/categories/category_editor_sheet.dart';
import 'package:counter/features/settings/categories/category_icon_collection_preference.dart';
import 'package:counter/features/settings/categories/category_icon_picker.dart';
import 'package:counter/data/models.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // Match real production Cyrillic widths on the native runner. Flutter's
    // Ahem test fallback is intentionally square and cannot validate button
    // geometry. FontLoader can hang in Chrome widget tests (see the existing
    // app_control_consistency suite), so browser tests use sufficient space
    // for the fallback while exercising the same actual picker/editor logic.
    if (kIsWeb) return;
    final font = FontLoader('Onest')
      ..addFont(rootBundle.load('assets/fonts/Onest-Variable.ttf'));
    await font.load();
  });
  test('every pinned icon token has reviewed offline Russian vocabulary', () {
    final words = <String>{
      for (final name in kFullFluentCategoryIcons.keys)
        ...name.substring('fluent__'.length).split('_'),
    };
    expect(kFluentRussianTokens.keys.toSet(), words);
    expect(words.length, 991);
    for (final key in kFullFluentCategoryIcons.keys) {
      final name = key.substring('fluent__'.length);
      final localized = localizeFluentIconName(name);
      expect(localized.label, isNotEmpty, reason: key);
      expect(localized.aliases, isNotEmpty, reason: key);
      // A compound with any translated source term cannot silently fall back
      // to an English-only descriptor. Pure acronyms/digits are deliberate.
      final hasRussian = name.split('_').any((token) =>
          RegExp(r'[а-яёА-ЯЁ]').hasMatch(kFluentRussianTokens[token]!));
      if (hasRussian) {
        expect(RegExp(r'[а-яёА-ЯЁ]').hasMatch(localized.aliases), isTrue,
            reason: key);
      }
    }
  });

  test('offline search ranks everyday and technical concepts in RU and EN', () {
    const expected = <String, String>{
      'туалет': 'fluent__toilet', 'ТУАЛЕТА': 'fluent__toilet',
      'унитаз': 'fluent__toilet', 'wc': 'fluent__toilet',
      'toilet': 'fluent__toilet', 'туалетная бумага': 'phosphor__toilet_paper',
      'зубная щётка': 'health__dental_hygiene',
      'ЗУБНОЙ ЩЕТКИ': 'health__dental_hygiene',
      'чистка зубов': 'health__dental_hygiene',
      'toothbrush': 'health__dental_hygiene',
      'ванну': 'phosphor__bathtub', 'bathtub': 'phosphor__bathtub',
      'душ': 'fluent__showerhead', 'душевая лейка': 'fluent__showerhead',
      'раковины': 'hugeicons__sink_01', 'умывальник': 'hugeicons__sink_01',
      'sink': 'hugeicons__sink_01', 'кран': 'material__faucet',
      'faucet': 'material__faucet',
      'стирка': 'washer', 'стиральной машины': 'washer', 'laundry': 'washer',
      'посудомоечной машины': 'dishwasher',
      'уборки': 'fluent__broom', 'house cleaning': 'fluent__broom',
      'готовки': 'phosphor__cooking_pot', 'cooking pot': 'phosphor__cooking_pot',
      'холодильник': 'fluent__refrigerator', 'fridge': 'fluent__refrigerator',
      'микроволновая печь': 'fluent__microwave',
      'сон': 'fluent__sleep', 'ночной сон': 'fluent__sleep',
      'спорт': 'sports', 'спортивные тренировки': 'sports',
      'работа': 'work', 'job': 'work',
      'транспорт': 'car', 'автомобиля': 'car',
      'пробежка': 'fluent__person_running', 'йога': 'health__exercise_yoga',
      'мыло': 'phosphor__hand_soap', 'фен': 'phosphor__hair_dryer',
      'мытьё рук': 'health__wash_hands', 'собаку': 'dog',
      'пылесосить': 'material__vacuum', 'vacuum cleaner': 'material__vacuum',
      'мыть полы': 'material__mop', 'глажка одежды': 'material__iron',
      'электрочайник': 'material__kettle', 'блендер': 'material__blender',
      'сковородка': 'material__skillet', 'кофемашина': 'material__coffee_maker',
      'стрелка влево': 'fluent__arrow_left',
      'выравнивание текста по центру': 'fluent__text_align_center',
      'круговая диаграмма': 'fluent__data_pie',
    };
    final watch = Stopwatch()..start();
    for (final entry in expected.entries) {
      final result = CategoryIconStore.search(entry.key);
      expect(result, isNotEmpty, reason: entry.key);
      expect(result.first.key, entry.value, reason: entry.key);
    }
    watch.stop();
    debugPrint('Offline category search benchmark: ${expected.length} queries '
        'over ${CategoryIconStore.fullFluentCount} choices in ${watch.elapsedMilliseconds} ms');
    expect(CategoryIconStore.search('туалет ракета'), isEmpty);
    expect(CategoryIconStore.search('флюфжцщш'), isEmpty);
    final first = CategoryIconStore.search('туалет');
    expect(identical(first, CategoryIconStore.search('ТУАЛЕТ')), isTrue,
        reason: 'Unchanged normalized query uses the prebuilt index result');
  });

  test('all old selection keys and style bits are still round-trippable', () {
    for (final key in [
      ...kMatchedCategoryIcons.keys, ...kFullFluentCategoryIcons.keys,
    ]) {
      for (final filled in [false, true]) {
        final stored = CategoryIconSelection(key, filled: filled);
        expect(CategoryIconSelection.fromJson(stored.toJson()), stored);
      }
    }
    for (final entry in kCategorySupplementalIcons.entries) {
      expect(CategoryIconStore.isValidKey(entry.key), isTrue);
      expect(categoryPickerRepresentative(entry.key), entry.key);
      expect(CategoryIconStore.supportsFill(entry.key), entry.value.supportsFill);
    }
    expect(CategoryIconStore.supportsFill('hugeicons__sink_01'), isFalse);
    expect(kCategorySupplementalIcons['hugeicons__sink_01']!.filledSvg, isNull);
  });

  testWidgets('new and old selections and quick favorites persist unchanged',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      final store = CategoryIconStore.instance;
      await store.ensureLoaded();
      final oldFavorites = store.quickKeys;
      await store.setQuickKeys(['dog', 'fluent__toilet', 'hugeicons__sink_01',
          'fluent__animal_dog']);
      expect(store.quickKeys, ['dog', 'fluent__toilet', 'hugeicons__sink_01']);
      final oldCategory = CategoryRule(id: 1701, name: 'Legacy',
          backendRowId: 'legacytest00001');
      final newCategory = CategoryRule(id: 1702, name: 'New',
          backendRowId: 'newicon00000001');
      const old = CategoryIconSelection('fridge', filled: true);
      const chosen = CategoryIconSelection('fluent__toilet', filled: true);
      await store.setSelection(oldCategory, old);
      await store.setSelection(newCategory, chosen);
      expect(store.explicitFor(oldCategory), old);
      expect(store.explicitFor(newCategory), chosen);
      final prefs = await SharedPreferences.getInstance();
      final restored = await CategoryLocalJournal.readIconPreferences(prefs);
      expect(restored.selections['pb:legacytest00001'], contains('"key":"fridge"'));
      expect(restored.selections['pb:newicon00000001'], contains('"filled":true'));
      await store.setQuickKeys(oldFavorites);
    });
  });

  // Native reads the actual test asset bundle. Chrome's test runner cannot
  // reliably load arbitrary rootBundle assets (30s timeout); web CI instead
  // compares the license bytes in the actual compiled app after compilation.
  if (!kIsWeb) test('portable license notices are bundled with the artwork', () async {
    final notices = await rootBundle.loadString('assets/licenses/category-icons.txt');
    for (final name in ['Microsoft Corporation', 'Phosphor Icons', 'Health Icons',
      'CC0', 'Apache License', 'Hugeicons', 'MIT License']) {
      expect(notices, contains(name));
    }
    for (final icon in kCategorySupplementalIcons.values) {
      expect(notices, contains(icon.outlineSource));
      if (icon.filledSource != null) expect(notices, contains(icon.filledSource!));
    }
  });

  test('every supplemental SVG style compiles to vector graphics offline', () async {
    var count = 0;
    for (final entry in kCategorySupplementalIcons.entries) {
      final icon = entry.value;
      for (final artwork in [icon.outlineSvg, if (icon.filledSvg != null) icon.filledSvg!]) {
        final bytes = await SvgStringLoader(artwork).loadBytes(null);
        expect(bytes.lengthInBytes, greaterThan(0), reason: entry.key);
        count++;
      }
    }
    expect(count, 43);
  });

  testWidgets('supplement renders one real glyph, preserving color and style',
      (tester) async {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final entry in kCategorySupplementalIcons.entries) {
        for (final filled in [false, true]) {
          await tester.pumpWidget(MaterialApp(
            theme: brightness == Brightness.dark ? appDarkTheme : appLightTheme,
            home: Scaffold(body: Center(child: CategorySvgIcon(
              selection: CategoryIconSelection(entry.key, filled: filled),
              color: Colors.green, size: 26,
            ))),
          ));
          await tester.pumpAndSettle();
          expect(find.byType(SvgPicture), findsOneWidget, reason: entry.key);
          expect(tester.widget<SvgPicture>(find.byType(SvgPicture)).bytesLoader,
              SvgStringLoader(entry.value.svgFor(filled)));
          expect(find.descendant(of: find.byType(CategorySvgIcon),
              matching: find.byType(Icon)), findsNothing);
          expect(tester.takeException(), isNull);
        }
      }
    }
  });

  final editorCases = kIsWeb
      ? <(double, bool)>[(1440, true), (1440, false)]
      : <(double, bool)>[(360, true), (390, false), (900, false)];
  for (final (width, dark) in editorCases) {
  testWidgets('actual editor shows fallback then selected icon at $width dark=$dark',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final locale = currentLocale.value;
    currentLocale.value = 'ru';
    addTearDown(() => currentLocale.value = locale);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final category = CategoryRule(id: width.toInt()+600, name: 'Toilet');
    await tester.pumpWidget(MaterialApp(
      theme: dark ? appDarkTheme : appLightTheme,
      locale: const Locale('ru'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru'), Locale('en')],
      home: Scaffold(body: CategoryEditorSheet(
        category: category, onSaved: () {},
      )),
    ));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('category-full-icon-picker'));
    final preview = find.byKey(const ValueKey('category-selected-icon-preview'));
    expect(preview, findsOneWidget);
    expect(tester.widget<CategorySvgIcon>(preview).selection.key, 'folder');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'туалета');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-icon-fluent__toilet')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-icon-apply')));
    await tester.pumpAndSettle();
    final actual = tester.widget<CategorySvgIcon>(preview);
    expect(actual.selection.key, 'fluent__toilet');
    final header = tester.widgetList<CategorySvgIcon>(find.byType(CategorySvgIcon))
        .firstWhere((icon) => icon.key != const ValueKey('category-selected-icon-preview'));
    expect(header.selection, actual.selection);
    expect(header.color, actual.color);
    expect(CategoryIconStore.instance.explicitFor(category), isNull,
        reason: 'The chooser updates the draft, never saves a category automatically.');
    expect(tester.takeException(), isNull);
  });

  }

  testWidgets('narrow picker keeps style and apply controls visible',
      (tester) async {
    final width = kIsWeb ? 390.0 : 320.0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      theme: appDarkTheme,
      locale: Locale(kIsWeb ? 'en' : 'ru'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru'), Locale('en')],
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => showCategoryIconPicker(context,
            initial: const CategoryIconSelection('home')),
        child: const Text('Open picker'),
      ))),
    ));
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'туалет');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-icon-fluent__toilet')));
    await tester.pumpAndSettle();
    for (final key in ['category-icon-style-toggle', 'category-icon-apply']) {
      final rect = tester.getRect(find.byKey(ValueKey(key)));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(width));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('all is default, star adds/removes favorite, search remains global',
      (tester) async {
    final store = CategoryIconStore.instance;
    await tester.runAsync(() async {
      await store.ensureLoaded();
      await store.setQuickKeys(['dog']);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: appLightTheme,
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => showCategoryIconPicker(context,
            initial: const CategoryIconSelection('fluent__toilet')),
        child: const Text('Open picker'),
      ))),
    ));
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    final all = find.byKey(const ValueKey('category-icon-all-fluent'));
    final favorites = find.byKey(const ValueKey('category-icon-my-icons'));
    final star = find.byKey(const ValueKey('category-icon-favorite-toggle'));
    expect(tester.widget<ChoiceChip>(all).selected, isTrue);
    expect(find.text('Favorites'), findsOneWidget);
    expect(find.byKey(const ValueKey('category-icon-everyday')), findsNothing);
    expect(find.descendant(of: star, matching: find.byIcon(Icons.star_border_rounded)), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(star);
      for (var i = 0; i < 50; i++) {
        final saved = await CategoryLocalJournal.readIconPreferences(await SharedPreferences.getInstance());
        if (saved.quick?.contains('fluent__toilet') == true) return;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      fail('The picker star did not persist the favorite.');
    });
    await tester.pumpAndSettle();
    expect(find.descendant(of: star, matching: find.byIcon(Icons.star_rounded)), findsOneWidget);
    await tester.tap(favorites);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-icon-fluent__toilet')), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(star);
      for (var i = 0; i < 50; i++) {
        final saved = await CategoryLocalJournal.readIconPreferences(await SharedPreferences.getInstance());
        if (saved.quick?.contains('fluent__toilet') == false) return;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      fail('The picker star did not remove the favorite.');
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-icon-fluent__toilet')), findsNothing);
    await tester.enterText(find.byType(TextField).last, 'туалет');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('category-icon-fluent__toilet')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('collection search is global from favorites; sink has no fake fill',
      (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => Column(children: [
        TextButton(onPressed: () => showCategoryIconCollectionEditor(context),
            child: const Text('Collection')),
        TextButton(onPressed: () => showCategoryIconPicker(context,
            initial: const CategoryIconSelection('home', filled: true)),
            child: const Text('Picker')),
      ]),
    ))));
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'раковины');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('custom-icon-hugeicons__sink_01')),
        findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Picker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'раковины');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-icon-hugeicons__sink_01')));
    await tester.pumpAndSettle();
    final segmented = tester.widget<SegmentedButton<bool>>(
        find.byKey(const ValueKey('category-icon-style-toggle')));
    expect(segmented.selected, {false});
    expect(segmented.segments.singleWhere((s) => s.value).enabled, isFalse);
    expect(segmented.onSelectionChanged, isNull);
    expect(find.byKey(const ValueKey('icon-picker-build-and-count')), findsNothing);
    expect(tester.takeException(), isNull);
  });

}
