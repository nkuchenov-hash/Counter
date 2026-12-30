import 'package:counter/core/app_ui_icons.dart';
import 'dart:convert';
import 'dart:ui' as ui;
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

  test('remaining 10 approved optical variants preserve exact reviewed shapes', () {
    const expected = <String, (String, String?)>{
      'phosphor__toilet_paper': ('2d7a1edb61a9150c64b96a0e1bf314a5c2f709d59f3cbd293b2c209a17bd439b', '34f6d3c841c4a954764b34d039602c5518bfd7884efc0277353f5fa1404e60b4'),
      'phosphor__bathtub': ('2463179d32c8ae227fb4a5aaf35ad51997829941d4e94eb6f71cf593386cf577', 'bb91e8b06f955748e1ab6911b989e3fc300b7c5eb3d8a036c2d32d1e28e56e4b'),
      'phosphor__hand_soap': ('39518d4a944278dc225f02bd374517325a112b9c3e914f01d3e3865444e4be2f', '4c63142dbfda241ff2296d1011be4adb46a41082996a4134a52c35134f9237f6'),
      'phosphor__cooking_pot': ('22f8cf7bb85abe7686821553f8c6377229670bac7ab0516f40cd5160be7d0b48', 'e8ac0e44aed745667f8771499f7a6c5420d7faca8ace15d2d48feefccd152262'),
      'phosphor__towel': ('849efdfe8fb3d884aa0c46ad3168954961ec830e154ddd78d0479339ecacbc75', 'fc9683a8dbf70ad279206d7466cc45cbcff829cbb393cad083889e1e1e4aa2a6'),
      'phosphor__hair_dryer': ('80d560411c150f2cb3d27c95f8ff68a7fc855ea42fb8590be462f18b84920330', '047adb14824c3fae766bf2048d9b39035bfd4b91cb40296df9ee0cce9104e86c'),
      'health__dental_hygiene': ('d5159d72506c2c514e96d44d6d5cdeabed868dc68a143f4806da4dfb4f7e63c5', '1bb139c165f80f13e44b4fe4d7d5160ed42247bf4562cb3ebcc6dd7c4c85d70f'),
      'health__wash_hands': ('dc74fd8deaa96bc227c002e6b6c71b7d8fd6d8ae8b255615a47960268df5874d', '462c4837ade9ab79cbb8ef49107be876e627a5fbb5e33e7b62df3417a702f45e'),
      'health__exercise_yoga': ('c27607380ae8366de4a2075e8357ccc7da959dccce78a6b573bc111b7228fd25', '4312ee433bcc63c6172c597620f276105e1b9e3f7b43f3bfd74397706850c298'),
      'hugeicons__sink_01': ('e21871eedc2bdf906a50e32f4dc43091d4421f536123d9970608151fe237f2f6', null),
    };
    for (final entry in expected.entries) {
      final icon = kCategorySupplementalIcons[entry.key]!;
      expect(sha256.convert(utf8.encode(icon.outlineSvg)).toString(), entry.value.$1);
      expect(icon.supportsFill, entry.value.$2 != null);
      expect(RegExp(r'<svg\b').allMatches(icon.outlineSvg).length, 1);
      if (entry.value.$2 != null) {
        expect(sha256.convert(utf8.encode(icon.filledSvg!)).toString(), entry.value.$2);
        expect(RegExp(r'<svg\b').allMatches(icon.filledSvg!).length, 1);
      } else {
        expect(icon.filledSvg, isNull);
      }
    }
  });

  // Real Flutter/Skia rendering verifies flattened viewport transforms and
  // fill inheritance. The separately regenerated Inkscape masks establish
  // the exact approved optical measurements; minor rasterizer AA variation
  // is tolerated, not a different art box or painted mass.
  if (!kIsWeb) test('remaining optical artwork renders the reviewed box and ink area at 20/24/32dp', () async {
    const expected24 = <String, List<double>>{
      'phosphor__toilet_paper': [107.82, 179.43],
      'phosphor__bathtub': [86.2, 176.85],
      'phosphor__hand_soap': [88.4, 244.21],
      'phosphor__cooking_pot': [74.33, 193.49],
      'phosphor__towel': [106.46, 285.79],
      'phosphor__hair_dryer': [95.01, 184.53],
      'health__dental_hygiene': [117.67, 214.59],
      'health__wash_hands': [111.04, 146.44],
      'health__exercise_yoga': [110.94, 135.11],
      'hugeicons__sink_01': [82.62],
    };
    const supersample = 8;
    for (final entry in expected24.entries) {
      final icon = kCategorySupplementalIcons[entry.key]!;
      for (var v = 0; v < entry.value.length; v++) {
        final artwork = icon.svgFor(v == 1);
        final picture = await vg.loadPicture(SvgStringLoader(artwork), null);
        expect(picture.size.width, 24.0);
        expect(picture.size.height, 24.0);
        try {
          for (final size in [20, 24, 32]) {
            final px = size * supersample;
            final recorder = ui.PictureRecorder();
            final canvas = ui.Canvas(recorder)..scale(px / 24);
            canvas.drawPicture(picture.picture);
            final raster = recorder.endRecording();
            final image = await raster.toImage(px, px);
            final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
            var alpha = 0;
            var minX = px, minY = px, maxX = -1, maxY = -1;
            for (var y = 0; y < px; y++) {
              for (var x = 0; x < px; x++) {
                final a = bytes.getUint8((y * px + x) * 4 + 3);
                alpha += a;
                if (a < 128) continue;
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
              }
            }
            final w = (maxX - minX + 1) / supersample;
            final h = (maxY - minY + 1) / supersample;
            final box = w > h ? w : h;
            final ink = alpha / (255 * supersample * supersample);
            expect(box, closeTo(size * .85, .4), reason: '${entry.key} fill=$v size=$size');
            expect(ink, closeTo(entry.value[v] * size * size / (24 * 24), 3.5),
                reason: '${entry.key} fill=$v size=$size');
            image.dispose();
            raster.dispose();
          }
        } finally { picture.picture.dispose(); }
      }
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
    await tester.tap(find.byIcon(AppUiIcons.dismiss).last);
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
