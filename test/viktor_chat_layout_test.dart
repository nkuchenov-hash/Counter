import 'package:counter/core/app_ui_icons.dart';
import 'dart:typed_data';

import 'package:counter/data/ai/viktor_voice_recorder.dart';
import 'package:counter/features/viktor/viktor_chat_page.dart';
import 'package:counter/data/ai/viktor_schedule_planner.dart';
import 'package:counter/data/ai/viktor_tag_duration_reflow.dart';
import 'package:counter/data/models.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_settings_breadcrumb_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Viktor shows actionable conflict choices on narrow screens',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final day = DateTime(2026, 11, 9);
    final plan = PlanningTask(
      id: 1, pocketRecordId: 'aaaaabbbbbccccc',
      title: 'GSG Temp Staffing ADD SIN Run',
      categoryId: 1, dateKey: '2026-11-09',
      startTime: day.add(const Duration(hours: 21)),
      endDateTime: day.add(const Duration(hours: 22)),
    );
    ViktorDurationConflictChoice? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (ctx) => TextButton(
        onPressed: () async {
          selected = await showDialog<ViktorDurationConflictChoice>(
            context: ctx,
            builder: (_) => ViktorDurationConflictDialog(
              conflict: ViktorTagDurationOverflow(
                day: day, plan: plan, minutes: 60,
              ),
            ),
          );
        },
        child: const Text('Conflict'),
      ))),
    ));
    await tester.tap(find.text('Conflict'));
    await tester.pumpAndSettle();
    expect(find.text('Расписание не помещается'), findsOneWidget);
    expect(find.textContaining('GSG Temp Staffing ADD SIN Run'),
        findsOneWidget);
    expect(find.textContaining('Перенести часть гибких задач'), findsOneWidget);
    expect(find.text('Показать частичный вариант'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Показать частичный вариант'));
    await tester.pumpAndSettle();
    expect(selected, ViktorDurationConflictChoice.previewSubset);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Conflict'));
    await tester.pumpAndSettle();
    expect(find.text('Обсудить варианты'), findsOneWidget);
    await tester.tap(find.text('Обсудить варианты'));
    await tester.pumpAndSettle();
    expect(selected, ViktorDurationConflictChoice.discuss);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Conflict'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(selected, ViktorDurationConflictChoice.dismiss);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Viktor 30-plan review has readable rows and fixed footer on mobile',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final moves = List<ViktorBulkMove>.generate(30, (index) {
      final day = DateTime(2026, 11, index < 15 ? 9 : 10);
      final start = day.add(Duration(minutes: 60 * 9 + (index % 15) * 25));
      final end = start.add(const Duration(minutes: 25));
      final plan = PlanningTask(
        id: index + 1,
        pocketRecordId: 'aaaaabbbbb' + index.toString().padLeft(5, '0'),
        title: 'Plan ' + index.toString(),
        categoryId: 1,
        dateKey: index < 15 ? '2026-11-09' : '2026-11-10',
        startTime: start,
        endDateTime: end,
      );
      return ViktorBulkMove(
        plan, start, end.add(const Duration(minutes: 15)),
        plan.dateKey, 'compact',
      );
    });
    final preview = ViktorBulkPreview(moves, 'snapshot');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => TextButton(
          onPressed: () => showDialog<bool>(
            context: context,
            builder: (_) => ViktorTagDurationReviewDialog(preview: preview),
          ),
          child: const Text('Open preview'),
        )),
      ),
    ));
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
    expect(find.text('Проверить длительности'), findsOneWidget);
    expect(find.textContaining('30 изменений длительности'), findsOneWidget);
    expect(find.text('Plan 0'), findsOneWidget);
    expect(find.text('Применить'), findsOneWidget);
    final reviewList = find.byKey(const Key('viktor_duration_changes_list'));
    expect(reviewList, findsOneWidget);
    expect(tester.widget<Scrollbar>(
      find.ancestor(of: reviewList, matching: find.byType(Scrollbar))
          .first).thumbVisibility, isTrue);
    final dialogBottom = tester.getBottomLeft(
        find.byType(ViktorTagDurationReviewDialog)).dy;
    expect(dialogBottom, lessThanOrEqualTo(720));
    await tester.drag(reviewList, const Offset(0, -1300));
    await tester.pumpAndSettle();
    expect(find.text('Применить'), findsOneWidget,
        reason: 'Approval controls must not scroll out of view');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(find.byType(ViktorTagDurationReviewDialog), findsNothing);
  });


  test('Viktor WAV is a complete mono 16kHz PCM16 recording', () {
    final pcm = Uint8List.fromList([1, 2, 3, 4, 5, 6]);
    final wav = buildViktorWav(pcm);
    final data = ByteData.sublistView(wav);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    expect(String.fromCharCodes(wav.sublist(36, 40)), 'data');
    expect(data.getUint32(4, Endian.little), 42);
    expect(data.getUint16(20, Endian.little), 1);
    expect(data.getUint16(22, Endian.little), 1);
    expect(data.getUint32(24, Endian.little), 16000);
    expect(data.getUint16(34, Endian.little), 16);
    expect(data.getUint32(40, Endian.little), 6);
    expect(wav.sublist(44), pcm);
  });

  test('Viktor rejects invalid unaligned PCM chunks', () {
    expect(() => buildViktorWav(Uint8List(0)), throwsArgumentError);
    expect(() => buildViktorWav(Uint8List(3)), throwsArgumentError);
  });

  SharedPreferences.setMockInitialValues(<String, Object>{});

  testWidgets('Viktor mobile drawer shows isolated chats and new thread',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 720);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 28)),
    ));
    expect(find.byType(AppSettingsBackHeader), findsOneWidget);
    expect(find.byIcon(AppUiIcons.arrowLeftDirectional), findsOneWidget);
    expect(find.byIcon(Icons.menu), findsNothing);
    expect(find.text('Виктор'), findsOneWidget);
    expect(find.text('Общий чат'), findsNothing);
    await tester.tap(find.byTooltip('Диалоги'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Общий чат'), findsOneWidget);
    final newChat = find.byKey(const Key('viktor_new_chat'));
    expect(newChat, findsOneWidget);
    expect(tester.getRect(newChat).left, greaterThanOrEqualTo(0));
    await tester.tap(newChat);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Viktor desktop shows collapsible chat panel',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 28)),
    ));
    expect(find.text('Общий чат'), findsOneWidget);
    await tester.tap(find.byTooltip('Диалоги'));
    await tester.pump();
    expect(find.text('Общий чат'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final width in <double>[320, 390, 768]) {
    testWidgets('Viktor composer never overflows at width $width',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        home: ViktorChatPage(wallDay: DateTime(2026, 10, 17)),
      ));
      await tester.pump();
      expect(find.text('Виктор'), findsOneWidget);
      expect(find.byIcon(AppUiIcons.mic), findsOneWidget);
      expect(find.byIcon(AppUiIcons.arrowUp), findsOneWidget);
      expect(find.byIcon(AppUiIcons.options), findsOneWidget);
      expect(tester.takeException(), isNull);

      final fieldFinder = find.byKey(const Key('viktor_composer_input'));
      final field = tester.widget<TextField>(fieldFinder);
      expect(field.minLines, 1);
      expect(field.maxLines, 8);
      expect(field.keyboardType, TextInputType.multiline);
      expect(field.decoration?.hintMaxLines, 1);
      expect(field.style?.fontSize, greaterThanOrEqualTo(16));
      final editor = tester.getRect(fieldFinder);
      expect(editor.left, greaterThanOrEqualTo(0));
      expect(editor.right, lessThanOrEqualTo(width));
    });
  }
  testWidgets('Viktor composer expands for multiline messages and keeps shortcuts',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 17)),
    ));
    await tester.pump();

    final fieldFinder = find.byKey(const Key('viktor_composer_input'));
    final field = tester.widget<TextField>(fieldFinder);
    final initialHeight = tester.getSize(fieldFinder).height;
    field.controller!.text = 'Первая строка\nВторая строка\n'
        'Третья строка\nЧетвёртая строка';
    await tester.pump();
    expect(tester.getSize(fieldFinder).height, greaterThan(initialHeight));

    final shortcuts = tester.widget<CallbackShortcuts>(
      find.byType(CallbackShortcuts));
    expect(shortcuts.bindings.containsKey(
      const SingleActivator(LogicalKeyboardKey.enter)), isTrue);
    expect(shortcuts.bindings.containsKey(
      const SingleActivator(LogicalKeyboardKey.numpadEnter)), isTrue);
    // Shift+Enter remains the ordinary multiline newline shortcut.
    expect(shortcuts.bindings.containsKey(
      const SingleActivator(LogicalKeyboardKey.enter, shift: true)), isFalse);
    expect(tester.takeException(), isNull);
  });


  // The empty composer must match the compact, inline ChatGPT layout:
  // no separate white editor rectangle stacked above a toolbar.
  for (final width in <double>[320, 390, 768, 1440]) {
    testWidgets('Viktor empty composer is compact and inline at $width',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        home: ViktorChatPage(wallDay: DateTime(2026, 10, 24)),
      ));
      await tester.pump();

      final surface = tester.getRect(
        find.byKey(const Key('viktor_composer_surface')));
      final editor = tester.getRect(
        find.byKey(const Key('viktor_composer_input')));
      final mic = tester.getRect(
        find.byTooltip('Продиктовать Виктору'));
      final send = tester.getRect(
        find.byTooltip('Отправить Виктору'));

      expect(surface.height, lessThan(80));
      final contentColumn = tester.getRect(
        find.byKey(const Key('viktor_message_content_column')).first);
      expect(contentColumn.width,
          closeTo(width < kViktorChatContentMaxWidth
              ? width : kViktorChatContentMaxWidth, 1));
      // Composer uses the SAME content grid as messages, with identical
      // left and right 16px insets (no mysterious 660/760px mismatch).
      expect(surface.left, closeTo(contentColumn.left + 16, 1));
      expect(surface.right, closeTo(contentColumn.right - 16, 1));
      expect(surface.width, lessThanOrEqualTo(kViktorChatContentMaxWidth));
      // Distinguish the actual painted disc from its larger touch target:
      // User feedback requires a visible 42px disc with equal optical gaps.
      final touch = tester.getRect(
        find.byKey(const Key('viktor_send_touch_target')));
      final disc = tester.getRect(
        find.byKey(const Key('viktor_send_button_surface')));
      expect(touch.width, 48);
      expect(touch.height, 48);
      expect(disc.width, 42);
      expect(disc.height, 42);
      expect(disc.center, touch.center);
      final rightInset = surface.right - disc.right;
      final topInset = disc.top - surface.top;
      final bottomInset = surface.bottom - disc.bottom;
      expect(rightInset, closeTo(10, 2));
      expect(topInset, closeTo(bottomInset, 1));
      // Capsule edge and button edge have the same visual breathing room.
      expect(rightInset, closeTo(topInset, 2));
      expect(surface.left, greaterThanOrEqualTo(0));
      expect(surface.right, lessThanOrEqualTo(width));
      expect(editor.right, lessThanOrEqualTo(mic.left));
      expect(mic.right, lessThanOrEqualTo(send.left));
      expect((mic.center.dy - send.center.dy).abs(), lessThan(2));
      expect((editor.center.dy - mic.center.dy).abs(), lessThan(4));
      final material = tester.widget<Material>(
        find.byKey(const Key('viktor_composer_surface')));
      final colors = Theme.of(tester.element(
        find.byKey(const Key('viktor_composer_surface')))).colorScheme;
      expect(material.elevation, greaterThanOrEqualTo(4));
      expect(material.color, colors.surfaceContainer);
      expect(material.color, isNot(colors.surface));
      final sendSurface = tester.widget<DecoratedBox>(
        find.byKey(const Key('viktor_send_button_surface')));
      final decoration = sendSurface.decoration as BoxDecoration;
      expect(decoration.shape, BoxShape.circle);
      expect(decoration.color, isNot(Colors.transparent));
      // They occupy the same horizontal strip rather than two stacked rows.
      expect(editor.bottom, greaterThan(mic.top));
      expect(editor.top, lessThan(send.bottom));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Viktor expands long drafts without a permanent second row',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 24)),
    ));
    await tester.pump();

    final surfaceFinder = find.byKey(const Key('viktor_composer_surface'));
    final initialHeight = tester.getSize(surfaceFinder).height;
    final field = tester.widget<TextField>(
      find.byKey(const Key('viktor_composer_input')));
    field.controller!.text = List.filled(40, 'Большое сообщение').join('\n');
    await tester.pump();

    expect(tester.getSize(surfaceFinder).height,
      greaterThan(initialHeight));
    expect(tester.getSize(surfaceFinder).height, lessThan(275));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Viktor field ignores global white input fill and hides desktop scrollbars',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(
        platform: TargetPlatform.windows,
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 24)),
    ));
    await tester.pump();

    final field = tester.widget<TextField>(
      find.byKey(const Key('viktor_composer_input')));
    // This explicit override prevents a white rectangle being painted
    // inside the capsule by the app-level InputDecorationTheme.
    expect(field.decoration?.filled, isFalse);
    expect(field.decoration?.fillColor, Colors.transparent);
    expect(field.decoration?.border, InputBorder.none);

    // On desktop, the conversation viewport starts after the visible 270px
    // thread panel, while the scrollbar remains at the message-area edge.
    final viewport = tester.getRect(
      find.byKey(const Key('viktor_chat_messages_viewport')));
    final scrollbar = tester.getRect(
      find.byKey(const Key('viktor_edge_scrollbar')));
    expect(viewport.left, closeTo(270, 0.1));
    expect(viewport.right, closeTo(1440, 0.1));
    expect(scrollbar.left, closeTo(270, 0.1));
    expect(scrollbar.right, closeTo(1440, 0.1));

    final edgeScrollbar = tester.widget<Scrollbar>(
      find.byKey(const Key('viktor_edge_scrollbar')));
    expect(edgeScrollbar.thumbVisibility, false);
    expect(edgeScrollbar.trackVisibility, false);
    expect(edgeScrollbar.thickness, 3);
    expect(edgeScrollbar.interactive, false);
    // Chat content remains within the centered grid; the scrollbar does not
    // move back to the content-column edge.
    final content = tester.getRect(
      find.byKey(const Key('viktor_message_content_column')).first);
    expect(content.width, closeTo(kViktorChatContentMaxWidth, 1));
    expect(content.center.dx, closeTo((270 + 1440) / 2, 1));
    final intro = tester.getRect(find.textContaining('Я Виктор'));
    expect(intro.left, greaterThanOrEqualTo(content.left));
    expect(intro.right, lessThanOrEqualTo(content.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Viktor send button becomes high-contrast with a filled draft',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: ViktorChatPage(wallDay: DateTime(2026, 10, 24)),
    ));
    await tester.pump();
    final editor = tester.widget<TextField>(
        find.byKey(const Key('viktor_composer_input')));
    editor.controller!.text = 'Купить тыквы';
    await tester.pump();

    final touch = tester.getSize(
      find.byKey(const Key('viktor_send_touch_target')));
    final disc = tester.getSize(
      find.byKey(const Key('viktor_send_button_surface')));
    expect(touch, const Size(48, 48));
    expect(disc, const Size(42, 42));
    expect(find.byKey(const Key('viktor_send_tap')), findsOneWidget);
    expect(find.byTooltip('Отправить Виктору'), findsOneWidget);
    final ink = tester.widget<InkWell>(
      find.byKey(const Key('viktor_send_tap')));
    expect(ink.customBorder, isA<CircleBorder>());
    expect(tester.takeException(), isNull);
  });


  for (final dark in <bool>[false, true]) {
    testWidgets('Viktor composer contrasts with real LIFE OS theme dark=$dark',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final theme = dark ? appDarkTheme : appLightTheme;
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: ViktorChatPage(wallDay: DateTime(2026, 10, 24)),
      ));
      await tester.pump();

      final material = tester.widget<Material>(
          find.byKey(const Key('viktor_composer_surface')));
      expect(material.color, theme.colorScheme.surfaceContainer);
      // LIFE OS defines surfaceContainerLowest == surface; using that token
      // would recreate the user's invisible composer screenshot.
      expect(material.color, isNot(theme.colorScheme.surface));
      expect(material.elevation, greaterThanOrEqualTo(4));
      expect(find.byKey(const Key('viktor_send_button_surface')),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }


}
