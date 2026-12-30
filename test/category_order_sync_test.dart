import 'package:counter/core/app_ui_icons.dart';
import 'dart:convert';

import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/settings/categories/category_list_view.dart';
import 'package:counter/features/settings/categories/category_row_widget.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  secondaryHeaderTests();
  final db = DatabaseService.instance;

  tearDown(() {
    db.debugResetRecordBrainTestHarness();
  });


  group('actual category destination header', () {
    for (final (width, locale, dark) in <(double, String, bool)>[
      (320, 'ru', true), (390, 'en', false), (900, 'ru', false),
      (1440, 'en', true),
    ]) {
      testWidgets('category header follows shell form factor at $width $locale $dark',
          (tester) async {
        final oldLocale = currentLocale.value;
        currentLocale.value = locale;
        addTearDown(() => currentLocale.value = oldLocale);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        SharedPreferences.setMockInitialValues(<String, Object>{});
        final category = CategoryRule(id: 100, name: 'Root',
          children: [CategoryRule(id: 101, name: 'Child')]);
        db.debugActivateRecordBrainTestHarness(
          userId: 'categoryhead004', categories: [category]);
        final active = ValueNotifier<int>(4);
        addTearDown(active.dispose);
        var backCount = 0;
        await tester.pumpWidget(MaterialApp(
          theme: dark ? appDarkTheme : appLightTheme,
          home: CategoriesPage(
            rules: [category],
            activeTab: active,
            onBack: () { backCount++; active.value = 7; },
            onChanged: () async {},
          ),
        ));
        await tester.pump();
        final title = find.text(t(locale, 'categories_title'));
        expect(title, findsOneWidget);
        if (width >= 900) {
          expect(find.byType(AppSettingsBackHeader), findsNothing);
          expect(find.byType(AppDesktopSectionControlRow), findsOneWidget);
        } else {
          final header = find.byType(AppSettingsBackHeader);
          expect(header, findsOneWidget);
          final back = find.descendant(of: header,
              matching: find.byIcon(AppUiIcons.arrowLeftDirectional));
          final settings = find.descendant(of: header,
              matching: find.byIcon(AppUiIcons.settings));
          final expand = find.descendant(of: header,
              matching: find.byIcon(AppUiIcons.chevronUpDown));
          expect(back, findsOneWidget);
          expect(settings, findsOneWidget);
          expect(expand, findsOneWidget);
          expect(tester.getCenter(back).dy,
              closeTo(tester.getCenter(title).dy, 1));
          expect(tester.getRect(settings).right, lessThan(width));
          expect(find.text(locale == 'ru' ? 'Категории и теги' : 'Categories & tags'),
              findsNothing);
          await tester.tap(expand);
          await tester.pump();
          expect(find.text('Child'), findsOneWidget);
          await tester.tap(settings);
          await tester.pumpAndSettle();
          expect(find.text(locale == 'ru' ? 'Показывать поиск' : 'Show search'),
              findsOneWidget);
          await tester.tap(find.byType(SwitchListTile));
          await tester.pumpAndSettle();
          await tester.tap(back);
          await tester.pump();
          expect(backCount, 1);
          expect(active.value, 7);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('stationary category drop geometry', () {
    test('top / center / bottom are unambiguous and do not depend on list insertion', () {
      expect(categoryDropPositionFor(0, 60), CategoryDropPosition.before);
      expect(categoryDropPositionFor(10, 60), CategoryDropPosition.before);
      expect(categoryDropPositionFor(30, 60), CategoryDropPosition.inside);
      expect(categoryDropPositionFor(50, 60), CategoryDropPosition.after);
      expect(categoryDropPositionFor(60, 60), CategoryDropPosition.after);
    });

    testWidgets('category nesting target stays in place while dragging', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const owner = 'testowner000001';
      const parentRow = '000000000000110';
      const movingRow = '000000000000120';
      final parent = CategoryRule(id: 110, name: 'Fixed target',
        backendRowId: parentRow, normalizedId: 'fixed-target');
      final moving = CategoryRule(id: 120, name: 'Moving category',
        backendRowId: movingRow, normalizedId: 'moving-category', order: 1);
      final rows = <String, Map<String, dynamic>>{
        parentRow: {'id': parentRow, 'category_id': 'fixed-target',
          'name': parent.name, 'user_id': owner, 'order': 0,
          'parent_id': '', 'is_archived': false},
        movingRow: {'id': movingRow, 'category_id': 'moving-category',
          'name': moving.name, 'user_id': owner, 'order': 1,
          'parent_id': '', 'is_archived': false},
      };
      final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
        'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      })))}.unused';
      final requests = <String>[];
      final unexpected = <String>[];
      var categoryReads = 0;
      final previousLocale = currentLocale.value;
      try {
        // This is a geometry test, but dropping a row also invokes actual
        // Brain persistence. Supply valid owner-scoped PocketBase responses
        // instead of Flutter's synthetic HTTP 400 and its unrelated retries.
        await http.runWithClient(() async {
          await db.ensurePocketBaseReady(verifyReachability: false);
          db.pocketBase.authStore.save(token, RecordModel.fromJson(
              {'id': owner, 'user_id': owner}));
          db.debugActivateRecordBrainTestHarness(
            userId: owner, categories: [parent, moving]);
          await tester.pumpWidget(MaterialApp(
            home: CategoriesPage(
              rules: [parent, moving],
              onChanged: () async {},
            ),
          ));

          const targetKey = ValueKey('category-drag-source-110');
          const sourceKey = ValueKey('category-drag-source-120');
          final target = find.byKey(targetKey);
          final source = find.byKey(sourceKey);
          final initialTarget = tester.getTopLeft(target);
          final initialSource = tester.getTopLeft(source);
          final gesture = await tester.startGesture(tester.getCenter(source));
          await tester.pump(const Duration(milliseconds: 350));
          // Ensure Flutter actually recognized the long press before we move.
          expect(
            find.descendant(
              of: source,
              matching: find.byWidgetPredicate(
                (w) => w is Opacity && w.opacity < 0.5,
              ),
            ),
            findsOneWidget,
          );
          await gesture.moveTo(tester.getCenter(target));
          await tester.pump(const Duration(milliseconds: 30));
          expect(find.byIcon(AppUiIcons.arrowTurnRight),
              findsOneWidget);
          // Hover previews must not move either real row. Only the dragged
          // floating feedback moves.
          expect(tester.getTopLeft(target), initialTarget);
          expect(tester.getTopLeft(source), initialSource);
          expect(find.byKey(const ValueKey('category-stationary-tree')),
              findsOneWidget);
          await gesture.up();
          await tester.pump();
          expect(db.getParentId(120), 110);
          // The new local commit does not schedule an unnecessary catalog
          // GET. Wait for its two background PATCH acknowledgements, then
          // independently verify the authoritative hierarchy on refresh.
          for (var i = 0; i < 30 && requests.length < 2; i++) {
            await tester.pump(const Duration(milliseconds: 30));
          }
          await tester.pumpAndSettle();
          await db.refreshCategoryRulesFromServer();
          await tester.pump();
          expect(categoryReads, greaterThan(0));
          expect(requests, contains('PATCH $movingRow'));
          expect(requests, contains('PATCH $parentRow'));
          expect(rows[movingRow]!['parent_id'], parentRow);
          expect(db.getParentId(120), 110);
          expect(unexpected, isEmpty);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        }, () => MockClient((request) async {
          http.Response ok(Object data) => http.Response(jsonEncode(data), 200);
          final path = request.url.path;
          if (path == '/api/health') {
            return ok({'code': 200, 'message': 'ok'});
          }
          if (request.method == 'PATCH' &&
              path.startsWith('/api/collections/categories/records/')) {
            final row = path.split('/').last;
            if (rows.containsKey(row) && request.headers['authorization'] == token) {
              requests.add('PATCH $row');
              rows[row]!.addAll(Map<String, dynamic>.from(
                  jsonDecode(request.body) as Map));
              return ok(rows[row]!);
            }
          }
          if (request.method == 'GET' &&
              path == '/api/collections/categories/records' &&
              (request.url.queryParameters['filter'] ?? '').contains(owner)) {
            categoryReads++;
            return ok({'items': rows.values.toList(), 'page': 1, 'perPage': 100,
              'totalItems': rows.length, 'totalPages': 1});
          }
          unexpected.add('${request.method} $path');
          return http.Response('{}', 400);
        }));
      } finally {
        // Dispose the plugin-backed subscription in the real async zone,
        // after the fake-clock widget work and HTTP fixture have finished.
        await tester.runAsync(() async {
          await SyncManager.instance.dispose();
          db.clearLocalStateOnSignOut();
          db.debugResetRecordBrainTestHarness();
        });
        currentLocale.value = previousLocale;
      }
    });
  });

  group('CategoryOrderSyncExtension', () {
    test('applyLocalCategorySiblingOrder assigns 0..n-1 for root and child siblings', () {
      final a = CategoryRule(id: 1, name: 'A', order: 5);
      final b = CategoryRule(id: 2, name: 'B', order: 3);
      final c = CategoryRule(id: 3, name: 'C', order: 0);
      final parent = CategoryRule(
        id: 10,
        name: 'Parent',
        children: [
          CategoryRule(id: 11, name: 'Child1', order: 2),
          CategoryRule(id: 12, name: 'Child2', order: 0),
        ],
      );
      db.debugActivateRecordBrainTestHarness(
        userId: 'categoryorder01',
        categories: [a, b, c, parent],
      );

      db.applyLocalCategorySiblingOrder(null, [c, a, b, parent]);
      final roots = db.getChildrenOf(null);
      expect(roots.map((r) => r.id).toList(), [3, 1, 2, 10]);
      expect(roots.take(3).map((r) => r.order).toList(), [0, 1, 2]);

      final storedParent = db.getCategoryRuleById(10)!;
      db.applyLocalCategorySiblingOrder(10, [
        storedParent.children![1],
        storedParent.children![0],
      ]);
      final kids = db.getChildrenOf(10);
      expect(kids.map((r) => r.id).toList(), [12, 11]);
      expect(kids.map((r) => r.order).toList(), [0, 1]);
    });

    testWidgets('category band selects and opens the editor on long press', (
      tester,
    ) async {
      final a = CategoryRule(id: 1, name: 'A');
      final b = CategoryRule(id: 2, name: 'B');
      int? selectedId;
      CategoryRule? edited;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 420,
              child: StatefulBuilder(
                builder: (context, setState) => CategoryRowWidget(
                  items: [a, b],
                  depth: 0,
                  immediateParentId: null,
                  selectedId: selectedId,
                  onSelect: (id) => setState(() => selectedId = id),
                  onLongPressOpenEditor: (rule) => edited = rule,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('A'));
      await tester.pump();
      expect(selectedId, 1);

      await tester.tap(find.text('A'));
      await tester.pump();
      expect(selectedId, isNull);

      await tester.longPress(find.text('B'));
      await tester.pump();
      expect(edited?.id, 2);
    });

    testWidgets('drilling into child categories preserves the hierarchy', (
      tester,
    ) async {
      final parent = CategoryRule(
        id: 10,
        name: 'Parent',
        children: [CategoryRule(id: 11, name: 'Child')],
      );
      db.debugActivateRecordBrainTestHarness(
        userId: 'categorydrag02',
        categories: [parent],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CategoriesPage(
            rules: [parent],
            onChanged: () async {},
          ),
        ),
      );

      await tester.tap(find.text('Parent'));
      await tester.pump();
      expect(find.text('Child'), findsOneWidget);

      await tester.tap(find.text('Child'));
      await tester.pump();
      expect(db.getParentId(10), isNull);
      expect(db.getParentId(11), 10);
      expect(db.getChildrenOf(null).map((r) => r.id), contains(10));
      expect(db.getChildrenOf(10).map((r) => r.id), contains(11));
    });
  });
}

/// Geometry and shell Back behavior are independent of data/network, and run
/// in both native and Chrome via app_control_consistency_test.dart.
void secondaryHeaderTests() {
  for (final width in <double>[320, 390, 900, 1440]) {
    for (final dark in <bool>[false, true]) {
      testWidgets('canonical secondary inline title and actions at $width dark=$dark',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        var backs = 0;
        var expansions = 0;
        var settings = 0;
        const title = 'Длительность планов по тегам';
        await tester.pumpWidget(MaterialApp(
          theme: dark ? appDarkTheme : appLightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(body: Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(height: 48, child: AppSettingsBackHeader(
              parentLabel: 'Организация', title: title,
              onBack: () => backs++,
              actions: [
                AppIconButton(icon: AppUiIcons.chevronUpDown,
                  tooltip: 'Развернуть', onPressed: () => expansions++),
                AppIconButton(icon: AppUiIcons.settings,
                  tooltip: 'Настройки', onPressed: () => settings++),
              ],
            )),
          )),
        ));
        final buttons = find.byType(AppIconButton);
        final titleFinder = find.text(title);
        expect(buttons, findsNWidgets(3));
        expect(titleFinder, findsOneWidget);
        final back = tester.widget<AppIconButton>(buttons.first);
        expect(back.variant, AppIconButtonVariant.frosted);
        expect(back.shape, AppIconButtonShape.circular);
        expect(back.size, AppIconButtonSize.l);
        expect(tester.getSize(buttons.first), const Size(48, 48));
        expect(tester.getRect(buttons.first).right + 12,
            closeTo(tester.getRect(titleFinder).left, 1));
        expect(tester.getCenter(buttons.first).dy,
            closeTo(tester.getCenter(titleFinder).dy, 1));
        final text = tester.widget<Text>(titleFinder);
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
        expect(find.text('Организация'), findsNothing);
        expect(tester.getRect(titleFinder).right,
            lessThanOrEqualTo(tester.getRect(buttons.at(1)).left));
        expect(tester.getRect(buttons.last).right, lessThanOrEqualTo(width - 16));
        await tester.tap(buttons.first);
        await tester.tap(buttons.at(1));
        await tester.tap(buttons.last);
        expect((backs, expansions, settings), (1, 1, 1));
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final width in <double>[390, 1440]) {
    testWidgets('system Back only belongs to active phone secondary tab at $width',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final active = ValueNotifier<int>(4);
      addTearDown(active.dispose);
      final navigator = GlobalKey<NavigatorState>();
      var categoryBacks = 0;
      var pathsBacks = 0;
      await tester.pumpWidget(MaterialApp(navigatorKey: navigator,
          home: const Scaffold(body: Text('Parent route'))));
      final route = navigator.currentState!.push<void>(MaterialPageRoute<void>(
        builder: (_) => Scaffold(body: Stack(children: [
          AppSettingsShellBackScope(activeTab: active, tabIndex: 4,
            onBack: () { categoryBacks++; active.value = 7; },
            child: const Text('Category destination')),
          AppSettingsShellBackScope(activeTab: active, tabIndex: 6,
            onBack: () { pathsBacks++; active.value = 7; },
            child: const Text('Paths destination')),
        ])),
      ));
      await tester.pumpAndSettle();
      await navigator.currentState!.maybePop();
      await tester.pumpAndSettle();
      if (width < 900) {
        expect((categoryBacks, pathsBacks), (1, 0));
        expect(active.value, 7);
        expect(find.text('Category destination'), findsOneWidget);
        active.value = 6;
        await tester.pump();
        await navigator.currentState!.maybePop();
        await tester.pumpAndSettle();
        expect((categoryBacks, pathsBacks), (1, 1));
        expect(active.value, 7);
        await navigator.currentState!.maybePop();
        await tester.pumpAndSettle();
      } else {
        expect((categoryBacks, pathsBacks), (0, 0));
      }
      await route;
      expect(find.text('Parent route'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
