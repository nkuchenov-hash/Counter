import 'package:counter/shared/time/profile_timezone_catalog.dart';
import 'package:counter/core/widgets/timezone_quick_picker.dart';
import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:counter/features/profile/menu/life_os_locale_timezone_section.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/features/settings/timezone_settings.dart' as tz_settings;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:counter/data/local_sync/web_record_journal.dart';
import 'package:flutter/material.dart';
import 'package:counter/features/profile/profile_view.dart';
import 'package:counter/data/database_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

// Morning prompt migrated to IndexedDB on Web; native still uses the stable
// SharedPreferences device key. Each case must reset and inspect the actual
// platform store, not merely reset a now-irrelevant browser prefs mock.
Future<void> resetMorningPrompt() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  if (kIsWeb) {
    await WebRecordJournal.writePreferenceBool(MorningStartPreference.deviceKey, null);
  }
}

Future<bool?> persistedMorningPrompt() async {
  if (kIsWeb) {
    return WebRecordJournal.readPreferenceBool(MorningStartPreference.deviceKey);
  }
  return (await SharedPreferences.getInstance()).getBool(MorningStartPreference.deviceKey);
}

// Browser IndexedDB events run outside Flutter's fake widget clock. Give the
// real request and widget rebuild a bounded opportunity to finish, rather
// than pumping fake time until the loading indicator times out.
Future<void> settleMorningPrompt(WidgetTester tester, Finder switchFinder,
    {bool? persisted}) async {
  if (kIsWeb) {
    for (var i = 0; i < 50; i++) {
      final durable = await tester.runAsync(() async {
        final value = await persistedMorningPrompt();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return value;
      });
      await tester.pump();
      if (switchFinder.evaluate().length == 1 &&
          tester.widget<SwitchListTile>(switchFinder).onChanged != null &&
          (persisted == null || durable == persisted)) {
        await tester.pumpAndSettle();
        return;
      }
    }
    fail('Morning prompt did not load/save through IndexedDB within the test deadline');
  }
  await tester.pumpAndSettle();
}

void main() {
  test('unfinished translations fall back to English without TODO markers', () {
    for (final locale in ['ar', 'de', 'es', 'fr', 'it', 'ko', 'zh']) {
      expect(t(locale, 'plan_reminder_label'), t('en', 'plan_reminder_label'));
      expect(l10n[locale]!.values.where((value) => value.startsWith('[TODO]')), isEmpty);
    }
    expect(t('ru', 'lists_title'), 'Списки');
  });

  setUpAll(() {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('UTC'));
  });

  testWidgets('Language and Time are separate non-navigation settings cards',
      (tester) async {
    final old = currentLocale.value;
    currentLocale.value = 'ru';
    addTearDown(() => currentLocale.value = old);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: LifeOsLocaleTimezoneControls(),
      )),
    ));
    await tester.pump();
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Часовой пояс'), findsOneWidget);
    expect(find.text('Время'), findsNothing);
    expect(find.text('Язык приложения'), findsNothing);
    expect(find.text('Язык и время'), findsNothing);
    expect(find.byType(AppSettingsSectionCard), findsNWidgets(2));
    expect(find.byType(AppSettingsNavigationGroup), findsNothing);
  });

  testWidgets('desktop quick switch contains only chosen time zones', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: Builder(
        builder: (context) => TextButton(
          onPressed: () async => showTimezoneQuickPicker(
            context: context,
            currentTimezone: 'Moscow',
            favoriteIds: const <String>['Moscow', 'New York'],
          ),
          child: const Text('Pick time zone'),
        ),
      ))),
    ));
    await tester.tap(find.text('Pick time zone'));
    await tester.pumpAndSettle();
    expect(find.text('Automatic'), findsNothing);
    expect(find.text('Автоматически'), findsNothing);
    expect(find.textContaining('Moscow'), findsWidgets);
    expect(find.textContaining('New York'), findsWidgets);
  });

  testWidgets('phone quick switch has no automatic option', (tester) async {
    tester.view.physicalSize = const Size(390, 840);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: Builder(
        builder: (context) => TextButton(
          onPressed: () async => showTimezoneQuickPicker(
            context: context,
            currentTimezone: 'Moscow',
            favoriteIds: const <String>['Moscow', 'New York'],
          ),
          child: const Text('Pick time zone'),
        ),
      ))),
    ));
    await tester.tap(find.text('Pick time zone'));
    await tester.pumpAndSettle();
    expect(find.text('Automatic'), findsNothing);
    expect(find.text('Автоматически'), findsNothing);
    expect(find.textContaining('Moscow'), findsWidgets);
    expect(find.textContaining('New York'), findsWidgets);
  });

  group('profile_timezone_catalog', () {
    test('picker labels use current July DST labels', () {
      final july = DateTime.utc(2026, 7, 2, 12);

      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[0],
          atUtc: july,
        ),
        'UTC · Fixed · UTC+0',
      );
      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[1],
          atUtc: july,
        ),
        'London · LON · BST · UTC+1',
      );
      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[2],
          atUtc: july,
        ),
        'Moscow · MSK · UTC+3',
      );
      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[3],
          atUtc: july,
        ),
        'Dubai · DXB · UTC+4',
      );
      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[4],
          atUtc: july,
        ),
        'New York · NY · EDT · UTC\u22124',
      );
    });

    test('London and New York winter labels use standard time', () {
      final winter = DateTime.utc(2026, 1, 15, 12);

      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[1],
          atUtc: winter,
        ),
        'London · LON · GMT · UTC+0',
      );
      expect(
        formatProfileTimezonePickerLabel(
          kProfileTimezoneCatalog[4],
          atUtc: winter,
        ),
        'New York · NY · EST · UTC\u22125',
      );
    });

    test('Moscow and Dubai remain fixed across seasons', () {
      final july = DateTime.utc(2026, 7, 2, 12);
      final winter = DateTime.utc(2026, 1, 15, 12);

      expect(
        formatProfileTimezoneSecondaryLine(
          kProfileTimezoneCatalog[2],
          atUtc: july,
        ),
        'UTC+3',
      );
      expect(
        formatProfileTimezoneSecondaryLine(
          kProfileTimezoneCatalog[2],
          atUtc: winter,
        ),
        'UTC+3',
      );
      expect(
        formatProfileTimezoneSecondaryLine(
          kProfileTimezoneCatalog[3],
          atUtc: july,
        ),
        'UTC+4',
      );
      expect(
        formatProfileTimezoneSecondaryLine(
          kProfileTimezoneCatalog[3],
          atUtc: winter,
        ),
        'UTC+4',
      );
    });

    test('catalog aligns with profile timezone values and icons', () {
      expect(tz_settings.kProfileTimezoneCatalog.map((e) => e.profileValue), [
        'UTC',
        'London',
        'Moscow',
        'Dubai',
        'New York',
      ]);
      expect(kProfileTimezoneCatalog[0].ianaId, 'Etc/UTC');
      expect(kProfileTimezoneCatalog[1].ianaId, 'Europe/London');
      expect(kProfileTimezoneCatalog[4].ianaId, 'America/New_York');
    });

    test('legacy GMT+3 resolves to Moscow catalog entry', () {
      final entry = catalogEntryForStoredTimezone('GMT+3');
      expect(entry?.profileValue, 'Moscow');
      expect(entry?.shortLabel, 'MSK');
    });

    test('profileTimezoneValuesMatch keeps UTC separate from London', () {
      expect(profileTimezoneValuesMatch('Moscow', 'GMT+3'), isTrue);
      expect(profileTimezoneValuesMatch('UTC', 'London'), isFalse);
      expect(
        catalogEntryForStoredTimezone('London (UTC+0)')?.profileValue,
        'London',
      );
      expect(catalogEntryForStoredTimezone('UTC+0')?.profileValue, 'UTC');
    });

    test('filterProfileTimezoneCatalog searches city, code, and IANA id', () {
      final ny = filterProfileTimezoneCatalog('ny');
      expect(ny.map((e) => e.profileValue), contains('New York'));

      final msk = filterProfileTimezoneCatalog('msk');
      expect(msk.single.profileValue, 'Moscow');

      final london = filterProfileTimezoneCatalog('Europe/London');
      expect(london.single.profileValue, 'London');
    });

    test('offset helpers use current IANA offsets', () {
      final july = DateTime.utc(2026, 7, 2, 12);
      final winter = DateTime.utc(2026, 1, 15, 12);

      expect(currentOffsetHoursForProfileTimezone('UTC', atUtc: july), 0);
      expect(currentOffsetHoursForProfileTimezone('London', atUtc: july), 1);
      expect(currentOffsetHoursForProfileTimezone('London', atUtc: winter), 0);
      expect(currentOffsetHoursForProfileTimezone('New York', atUtc: july), -4);
      expect(
        currentOffsetHoursForProfileTimezone('New York', atUtc: winter),
        -5,
      );
      expect(currentOffsetHoursForProfileTimezone('Moscow', atUtc: july), 3);
      expect(currentOffsetHoursForProfileTimezone('Dubai', atUtc: july), 4);
    });

    test('legacy offsetForLabel delegates to catalog offsets', () {
      expect(tz_settings.offsetForLabel('Moscow'), 3);
      expect(tz_settings.offsetForLabel('GMT+3'), 3);
    });
  });

  group('morning_start_settings_widget', () {
    setUp(resetMorningPrompt);
    tearDown(resetMorningPrompt);

    testWidgets('switch can be turned off and remains off after remount', (tester) async {
      final switchFinder = find.byType(SwitchListTile);
      Future<void> openSettings({bool? persisted}) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: MorningStartSettingsSection()),
          ),
        );
        await settleMorningPrompt(tester, switchFinder, persisted: persisted);
      }

      await openSettings();
      expect(switchFinder, findsOneWidget);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isTrue);

      await tester.tap(switchFinder);
      await settleMorningPrompt(tester, switchFinder, persisted: false);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
      final saved = kIsWeb
          ? await tester.runAsync(persistedMorningPrompt)
          : await persistedMorningPrompt();
      expect(saved, isFalse);
      if (kIsWeb) {
        expect((await SharedPreferences.getInstance()).getBool(MorningStartPreference.deviceKey), isNull);
        SharedPreferences.setMockInitialValues(<String, Object>{});
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await openSettings(persisted: false);
      expect(tester.widget<SwitchListTile>(switchFinder).value, isFalse);
    });
  });

  group('morning_start_preference', () {
    setUp(resetMorningPrompt);
    tearDown(resetMorningPrompt);

    test('enabled by default', () async {
      expect(await MorningStartPreference.isEnabled('profile-1'), isTrue);
    });

    test('off/on value survives subsequent reads', () async {
      await MorningStartPreference.setEnabled('profile-1', false);
      expect(await MorningStartPreference.isEnabled('profile-1'), isFalse);
      await MorningStartPreference.setEnabled('profile-1', true);
      expect(await MorningStartPreference.isEnabled('profile-1'), isTrue);
    });

    test('disabled value survives profile hydration and identity changes', () async {
      // Settings can mount with a null profile before auth hydration finishes.
      await MorningStartPreference.setEnabled(null, false);
      expect(await MorningStartPreference.isEnabled('profile-1'), isFalse);
      expect(await MorningStartPreference.isEnabled(null), isFalse);
      expect(await persistedMorningPrompt(), isFalse);
    });

    test('persists across simulated browser reload', () async {
      await MorningStartPreference.setEnabled('profile-1', false);
      final saved = await persistedMorningPrompt();
      expect(saved, isFalse);

      // Web's persisted value survives a completely empty old cache; native
      // reloads its actual device-key value from persistent preferences.
      if (kIsWeb) {
        expect((await SharedPreferences.getInstance()).getBool(MorningStartPreference.deviceKey), isNull);
        SharedPreferences.setMockInitialValues(<String, Object>{});
      } else {
        final prefs = await SharedPreferences.getInstance();
        await prefs.reload();
        expect(prefs.getBool(MorningStartPreference.deviceKey), saved);
        SharedPreferences.setMockInitialValues({MorningStartPreference.deviceKey: saved!});
      }
      expect(await MorningStartPreference.isEnabled(null), isFalse);
      expect(await MorningStartPreference.isEnabled('profile-2'), isFalse);
    });

    test('migrates a disabled setting from the old profile-scoped key', () async {
      SharedPreferences.setMockInitialValues({
        'lifeos.morning_start.profile-1.enabled': false,
      });
      expect(await MorningStartPreference.isEnabled('profile-1'), isFalse);
      expect(await persistedMorningPrompt(), isFalse);
    });

    test('migrates disabled value when former profile id differs at reload', () async {
      SharedPreferences.setMockInitialValues({
        'lifeos.morning_start.early-session-profile.enabled': false,
      });
      expect(await MorningStartPreference.isEnabled('resolved-user-id'), isFalse);
      expect(await persistedMorningPrompt(), isFalse);
    });

    test('migrates disabled local preference even after profile hydration', () async {
      SharedPreferences.setMockInitialValues({
        'lifeos.morning_start.local.enabled': false,
      });
      expect(await MorningStartPreference.isEnabled('profile-1'), isFalse);
      expect(await persistedMorningPrompt(), isFalse);
    });
  });
}
