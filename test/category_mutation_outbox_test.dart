import 'package:counter/core/category_color_palette.dart';
import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('unreadable journals stay visible without hiding healthy queue counts', () async {
    final prefs = await SharedPreferences.getInstance();
    final sync = OfflineSyncController()..categoryOwnerResolver = () => 'account-a';
    addTearDown(sync.dispose);
    await CategoryMutationOutbox.enqueue(prefs, 'account-a', categoryId: 7,
        pocketBaseId: 'row-7', fields: {'name': 'pending'});
    await prefs.setString('record_mutation_outbox_v1', '{broken');
    await sync.refreshPendingCount();
    expect(sync.categoriesOutboxCount, 1);
    expect(sync.pendingCount, 1);
    expect(sync.hasBlockingSyncError, isTrue);
    expect(sync.isFullySynced, isFalse);
    expect(prefs.getString('record_mutation_outbox_v1'), '{broken');
    await prefs.remove('record_mutation_outbox_v1');
    await RecordMutationOutbox.enqueue(prefs,
        RecordMutationOutbox.newRecordUpdateItem(businessId: 'record-a',
            originalQueryId: 'record-a', patchFields: {'title': 'pending'}));
    const categoryKey = 'category_mutation_outbox_v1_account-a';
    for (final damaged in ['', '[{}]']) {
      await prefs.setString(categoryKey, damaged);
      await sync.refreshPendingCount();
      expect(sync.recordsOutboxCount, 1);
      expect(sync.hasBlockingSyncError, isTrue);
      await expectLater(CategoryMutationOutbox.enqueue(prefs, 'account-a',
          categoryId: 8, pocketBaseId: 'row-8', fields: {'name': 'new'}),
          throwsFormatException);
      expect(prefs.getString(categoryKey), damaged);
    }
    // Synthetic repair proves the error clears only when the journal is readable.
    await prefs.remove(categoryKey);
    await prefs.remove('record_mutation_outbox_v1');
    await sync.refreshPendingCount();
    expect(sync.pendingCount, 0);
    expect(sync.isFullySynced, isTrue);
  });

  test('verified business profile UUID keeps its existing journal readable',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'profile-business-a', categoryId: 7, pocketBaseId: 'row-7',
      fields: {'name': 'offline edit'},
    );
    final key = CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a',
      authRecordId: 'pb-system-a',
      authBusinessId: 'profile-business-a',
    );
    expect(key, 'profile-business-a');
    final queued = await CategoryMutationOutbox.load(prefs, key!);
    expect(queued.single['fields'], {'name': 'offline edit'});
    final rejected = CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a',
      authRecordId: 'pb-system-b',
      authBusinessId: 'profile-business-b',
    );
    expect(rejected, isNull);
    expect(await CategoryMutationOutbox.load(prefs, 'profile-business-a'),
        hasLength(1));
  });

  test('canonical auth ID and missing profile use the same verified key', () {
    for (final profile in [null, '', 'pb-system-a']) {
      expect(CategoryMutationOutbox.resolveOwnerKey(
        profileId: profile, authRecordId: 'pb-system-a',
        authBusinessId: 'profile-business-a',
      ), 'pb-system-a');
    }
    expect(CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a', authRecordId: null,
      authBusinessId: 'profile-business-a',
    ), isNull);
  });

  test('edits are durable across load and isolated by owner', () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[500]!.toARGB32()},
    );
    final reloaded = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(reloaded, hasLength(1));
    expect((reloaded.first['fields'] as Map)['color_value'],
        kNordicWork[500]!.toARGB32());
    expect(await CategoryMutationOutbox.load(prefs, 'account-b'), isEmpty);
  });

  test('newer offline color wins over older server acknowledgement', () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[600]!.toARGB32()},
    );
    final oldRevision = (await CategoryMutationOutbox.load(
        prefs, 'account-a')).single['revision'] as int;
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicPeople[400]!.toARGB32()},
    );
    expect(await CategoryMutationOutbox.acknowledge(
      prefs, 'account-a', categoryId: 12, revision: oldRevision,
    ), isFalse);
    final pending = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(pending, hasLength(1));
    expect((pending.single['fields'] as Map)['color_value'],
        kNordicPeople[400]!.toARGB32());
    expect(await CategoryMutationOutbox.acknowledge(
      prefs, 'account-a', categoryId: 12,
      revision: pending.single['revision'] as int,
    ), isTrue);
    expect(await CategoryMutationOutbox.load(prefs, 'account-a'), isEmpty);
  });

  test('multiple edits coalesce without losing unrelated fields or categories',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'name': 'Price Reporter'},
    );
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[400]!.toARGB32()},
    );
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 13, pocketBaseId: 'pb-category13',
      fields: {'icon_code_point': 42},
    );
    final pending = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(pending, hasLength(2));
    final fields = pending.first['fields'] as Map;
    expect(fields['name'], 'Price Reporter');
    expect(fields['color_value'], kNordicWork[400]!.toARGB32());
    expect((pending.last['fields'] as Map)['icon_code_point'], 42);
  });

  test('neutral grey family is achromatic at every selectable intensity', () {
    for (final level in kCategorySelectableTones) {
      final color = kCategoryNeutral[level]!;
      expect(color.r, color.g);
      expect(color.g, color.b);
    }
    expect(kCategorySelectableTones, [400, 500, 600]);
  });
}
