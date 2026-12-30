import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart';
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

  test('eight approved Material Rounded pairs preserve exact reviewed artwork', () {
    const expected = <String, (String, String)>{
      'material__faucet': ('6084719ade829abba1c42668177aee92735ef782fee0e6e9d5288d933fcfcec3', 'eeba24ecea6d3083fae57a3700246f21a063706101937840060290a1d45df4cc'),
      'material__vacuum': ('de99d350211e04ee36d9fb92022d8d933bf030a5f11670ae3d72e80b76cc5311', '1d9a86c676546b807c9bcf115b458d9cbf50a4d6268bcf9376fb77bc2ed0ec9b'),
      'material__mop': ('d70c857b385379f15e95e445564efedec3fb3f9c488f20b40b9fe893703061f5', '3d8164620c23e68372445fc9edadef214dd43d491a80d86ba08b409c993850dc'),
      'material__iron': ('46bafdbbcc162bb01e1ad4644b6e7ef0164f50bcce6b0ae3d9c1b73d3dccb318', 'ebf2379516bbea3c51861c9926de53f4c61c720554caddb3bc2f890c2d46a40c'),
      'material__kettle': ('0638841014d9ab7e403eab370b4a314a63266fb333fa260be7e33dad1bedfc0c', '70d76943c5cb10ff57dbdb0efb9efef04f5d6f8f6c069e3d46b497f41b3b8127'),
      'material__blender': ('06ba7847505ae73b75390220f96b21a385572afc052c81881c62ebcbbae407e1', 'c7eaeb500d5a59d41da81b8c8019dd3dbd3b8ce90ffb31bffb9b7799741b89d0'),
      'material__skillet': ('fcfcc90a0d542f8b2e22a86f53df772671f87560bba1ed41ffd469594676063d', '20ac8b470d191e6c619c35ee732400b5d9f38597528bf2205aedc90ca6df08f0'),
      'material__coffee_maker': ('66e7c717f2d4b3e8297c51c89aba967c1d19a6b75bd62c108ebe04052b08ce35', 'ea82ee4972bbc20ad12cd0da312b762c59986729e3a7d4ad9b81e520969b76fb'),
    };
    for (final entry in expected.entries) {
      final icon = kCategorySupplementalIcons[entry.key]!;
      expect(icon.supportsFill, isTrue);
      expect(sha256.convert(utf8.encode(icon.outlineSvg)).toString(), entry.value.$1);
      expect(sha256.convert(utf8.encode(icon.filledSvg!)).toString(), entry.value.$2);
      expect(icon.outlineSource, contains('MaterialSymbolsRounded'));
      expect(icon.outlineSource, endsWith('FILL=0'));
      expect(icon.filledSource, endsWith('FILL=1'));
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
    expect(find.descendant(of: star, matching: find.byIcon(FluentIcons.star_24_regular)), findsOneWidget);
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
    expect(find.descendant(of: star, matching: find.byIcon(FluentIcons.star_24_filled)), findsOneWidget);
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
