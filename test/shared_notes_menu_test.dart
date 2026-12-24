import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('coalescing keeps the earliest shared note merge base', () {
    const key = '_lifeosSharedEditBase';
    final a = {'notes_delta': {'blocks': ['first'], key: {'document': 'original'}}};
    final b = {'notes_delta': {'blocks': ['second'], key: {'document': 'first'}}};
    final merged = mergePlanMutationPayloads(a, b)['notes_delta'] as Map;
    expect(merged['blocks'], ['second']);
    expect((merged[key] as Map)['document'], 'original');
    expect((merged[key] as Map)['alternatives'], [{'document':'first','title':null}]);
    expect(mergePlanMutationPayloads({'title': 'A'}, {'title': 'B'}), {'title': 'B'});
  });
  testWidgets('share is in the existing standalone note more menu', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldLocale = currentLocale.value;
    currentLocale.value = 'ru';
    addTearDown(() => currentLocale.value = oldLocale);
    final title = TextEditingController(text: 'Продукты');
    addTearDown(title.dispose);
    var opened = 0;
    await tester.pumpWidget(MaterialApp(home: NotesEditorScreen(
      titleController: title, onTitleChanged: (_) {},
      onDone: () {}, pinned: false, onTogglePinned: () {},
      onDelete: () {}, onShare: () => opened++,
      content: const SizedBox.shrink(), toolbar: const SizedBox.shrink(),
    )));
    expect(find.text('Поделиться'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Поделиться'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });
}
