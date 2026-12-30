// Isolated integration-test entrypoint. Not part of the production app.
import 'dart:convert';
import 'dart:js_interop';

import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/settings/categories/category_editor_sheet.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

@JS('window.__lifeosIconFixture')
external set _fixture(JSAny? value);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Expose test-only Flutter semantics for real browser interaction.
  WidgetsBinding.instance.ensureSemantics();
  const owner = 'reloadowner0001';
  const row = 'reloadcategory1';
  final db = DatabaseService.instance;
  final pb = PocketBase('http://127.0.0.1:9');
  db.debugSwapPocketBaseForJournalTest(pb);
  final token =
      'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
  pb.authStore.save(
    token,
    RecordModel.fromJson({'id': owner, 'user_id': owner}),
  );
  db.offlineSync.setConnectivityOffline(true);
  db.debugActivateRecordBrainTestHarness(
    userId: owner,
    categories: [
      CategoryRule(
        id: 17,
        name: 'Toilet test',
        backendRowId: row,
        normalizedId: 'fixture-category',
        iconCodePoint: 123,
      ),
    ],
  );
  final store = CategoryIconStore.instance;
  store.bindAccountSource(
    CategoryIconAccountSource(
      owner: () => db.categoryIconOwner,
      profile: () => db.currentProfileId,
      roots: () => db.categoryRules,
      changes: () => db.categoryStream,
      stage: db.stageCategoryIcon,
    ),
  );
  // Keep the real SharedPreferencesWeb plugin; no mock initial values.
  await SharedPreferences.getInstance();
  await db.restoreCategoryRulesFromLocalCacheAtBoot();
  await store.ensureLoaded();
  currentLocale.value = 'en';
  var saved = 0;
  void publish() {
    final category = db.getCategoryRuleByBackendRowId(row)!;
    final selection = store.selectionFor(category);
    _fixture = <String, Object?>{
      'ready': true,
      'key': selection.key,
      'filled': selection.filled,
      'favorites': store.quickKeys,
      'saved': saved,
    }.jsify();
  }

  store.addListener(publish);
  publish();
  runApp(
    MaterialApp(
      theme: appLightTheme,
      home: Scaffold(
        body: CategoryEditorSheet(
          category: db.getCategoryRuleByBackendRowId(row)!,
          inline: true,
          onSaved: () {
            saved++;
            publish();
          },
        ),
      ),
    ),
  );
}
