import 'dart:async';
import 'dart:convert';

import 'package:counter/core/app_build_info.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/features/profile/menu/life_os_menu_page.dart';
import 'package:counter/features/profile/menu/life_os_settings_tabs_page.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('phone About restores verified developer rows, never leaks an old role',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final previousLocale = currentLocale.value;
    currentLocale.value = 'en';
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => currentLocale.value = previousLocale);
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    const a = 'testaccount0001', b = 'testaccount0002';
    Map<String, dynamic> profile(String id, bool admin) => {
      'id': id, 'user_id': id, 'primary_language': 'en',
      'preferred_timezone': 'UTC', 'is_admin': admin,
    };
    String token(String id) => '$id.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    void login(String owner) {
      // A stale cached login may claim admin, but a live GET must prove it.
      db.pocketBase.authStore.save(token(owner), RecordModel.fromJson(profile(owner, true)));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    }
    http.Response payload(String owner, bool admin) =>
        http.Response(jsonEncode(profile(owner, admin)), 200);
    final first = Completer<http.Response>();
    final delayed = Completer<http.Response>();
    var aRequests = 0;
    var bRequests = 0;
    final actions = <LifeOsMenuAction>[];
    Future<void> pumpUntil(bool Function() done) async {
      for (var i = 0; i < 30 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(done(), isTrue);
    }
    try {
      await http.runWithClient(() async {
        await tester.runAsync(() async {
          await db.ensurePocketBaseReady(verifyReachability: false);
          login(a);
        });
        expect(db.canViewVerifiedProfileAdmin, isFalse);
        await tester.pumpWidget(MaterialApp(home: Scaffold(
          body: LifeOsSettingsTabsPage(onAction: actions.add),
        )));
        final about = find.text('About');
        await tester.ensureVisible(about);
        await tester.tap(about);
        await tester.pumpAndSettle();
        expect(find.text(AppBuildInfo.displayLabel), findsOneWidget);
        expect(find.text('Diagnostics'), findsNothing);
        expect(find.text('Dev / Design Lab'), findsNothing);
        // Actual About entry initiated a profile GET; no health or history.
        expect(aRequests, 1);
        first.complete(payload(a, true));
        await tester.pumpAndSettle();
        expect(db.canViewAndroidSyncDiagnostics, isTrue);
        expect(find.text('Diagnostics'), findsOneWidget);
        await tester.tap(find.text('Diagnostics'));
        expect(actions, [LifeOsMenuAction.diagnostics]);
        // Verified same-account revocation must remove the existing rows.
        var revoked = false;
        unawaited(db.refreshProfileForDiagnostics().then((_) => revoked = true));
        await pumpUntil(() => revoked);
        await tester.pumpAndSettle();
        expect(db.canViewVerifiedProfileAdmin, isFalse);
        expect(find.text('Diagnostics'), findsNothing);
        // A slow admin reply from the old account must not grant the new one.
        var oldRefreshDone = false;
        unawaited(db.refreshProfileForDiagnostics().then((_) => oldRefreshDone = true));
        // Mock HTTP futures and widget events share the fake clock. Waiting
        // inside runAsync on a fake-zone Completer stalls the dispatch signal.
        await pumpUntil(() => aRequests == 3);
        expect(oldRefreshDone, isFalse);
        login(b);
        var newRefreshDone = false;
        unawaited(db.refreshProfileForDiagnostics().then((_) => newRefreshDone = true));
        await pumpUntil(() => newRefreshDone);
        expect(bRequests, 1);
        expect(db.settings.userId, b);
        expect(oldRefreshDone, isFalse);
        delayed.complete(payload(a, true));
        await pumpUntil(() => oldRefreshDone);
        await tester.pumpAndSettle();
        expect(bRequests, 1);
        expect(db.settings.userId, b);
        expect(db.canViewVerifiedProfileAdmin, isFalse);
        expect(db.canViewAndroidSyncDiagnostics, isFalse);
        expect(find.text('Diagnostics'), findsNothing);
        expect(find.text('Dev / Design Lab'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => MockClient((req) async {
        if (req.url.path.endsWith('/profiles/records/$a')) {
          aRequests++;
          if (aRequests == 1) return first.future;
          if (aRequests == 2) return payload(a, false);
          if (aRequests == 3) return delayed.future;
        }
        if (req.url.path.endsWith('/profiles/records/$b')) {
          bRequests++;
          return payload(b, false);
        }
        fail('Unexpected network request: ${req.method} ${req.url.path}');
      }));
    } finally {
      await tester.runAsync(() async {
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.debugResetRecordBrainTestHarness();
      });
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
