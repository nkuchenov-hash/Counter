import 'dart:convert';
import 'dart:async';

// Tests replace the platform interface beneath the real sync manager.
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';

import 'package:counter/core/app_snackbar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/features/shared/activity_detail_sheet.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;

import 'package:counter/data/models.dart';
import 'package:counter/features/shared/edit_sheet/category_edit_draft.dart';
import 'package:counter/features/shared/edit_sheet/record_edit_save_policy.dart';
import 'package:counter/shared/categories/picker/create_category_from_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

// resolvePlanningEditDraftCategoryId / planPatchShouldIncludeCategoryRelation
// live in category_edit_draft.dart; picker create lives in shared/categories/picker.

void main() {
  test('plain create retains journal until one exact owned server receipt', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final db = DatabaseService.instance;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const owner = 'testowner000001', other = 'testowner000002', cat = 'testcategory001';
    const pbId = 'testrecord00001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    Map<String, dynamic>? stored;
    var posts = 0;
    var unique = false;
    var observedBadReceipt = false;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    addTearDown(() async {
      await SyncManager.instance.dispose(); db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness(); debugDefaultTargetPlatformOverride = null;
    });
    Future<void> waitFor(String error) async {
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (DateTime.now().isBefore(deadline)) {
        final queue = await RecordMutationOutbox.load(prefs);
        if (queue.length == 1 && queue.single['lastError'] == error) return;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      fail('No expected retained receipt error: $error');
    }
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 101, name: 'Fixture', backendRowId: cat, normalizedId: 'fixture'),
      ]);
      final start = DateTime.utc(2026, 12, 19, 9);
      expect(await db.writeCompletedRecord('Receipt test', start,
        start.add(const Duration(minutes: 10)), categoryId: 101), isTrue);
      await waitFor('record_create HTTP 409');
      expect(observedBadReceipt, isTrue);
      expect(posts, 1);
      final biz = stored!['record_id'] as String;
      expect(db.debugFlatRecordRowForTestKey(biz)?['id'], isNot('testrecord00002'));
      unique = true;
      await db.flushPendingRecordMutations();
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).isNotEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      expect(db.debugFlatRecordRowForTestKey(biz)?['id'], pbId);
      expect(posts, 1);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/records/records')) {
        if (req.method == 'POST') {
          posts++;
          stored = {...Map<String,dynamic>.from(jsonDecode(req.body) as Map), 'id': pbId};
          expect(req.headers['authorization'], token);
          return ok({...stored!, 'id': 'testrecord00002', 'user_id': other});
        }
        if (stored != null && !unique && !observedBadReceipt) {
          final queue = await RecordMutationOutbox.load(prefs);
          expect(queue.single['lastError'], 'record_create HTTP 503');
          observedBadReceipt = true;
        }
        final rows = stored == null ? [] : [stored!, if (!unique) {...stored!, 'id': 'testrecord00003'}];
        return ok({'items': rows, 'page': 1, 'perPage': 2, 'totalPages': 1, 'totalItems': rows.length});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected receipt fixture request: ${req.method} ${req.url.path}');
    }));
  });
  _stoppedEditorTests();
  group('Web Timeline conflict details', () {
    final start = DateTime.utc(2026, 12, 21, 14, 30);
    final end = DateTime.utc(2026, 12, 21, 15, 20);
    Map<String, dynamic> row(DateTime? stop) => {
      'title': 'Existing activity',
      'startTime': start.toIso8601String(),
      'endTime': stop?.toIso8601String(),
      'status': stop == null ? 'running' : 'stopped',
    };
    DateTime project(DateTime time) => time.add(const Duration(hours: 3));

    test('names the other record and shows both times on the profile clock', () async {
      await initializeDateFormatting('ru');
      final message = formatRecordTimeConflict(
        row(end), locale: 'ru', toDisplay: project,
      );
      expect(message, contains('пересечение с «Existing activity»'));
      expect(message, contains('17:30–18:20'));
    });

    test('names an active record without printing a fake finish time', () {
      final message = formatRecordTimeConflict(
        row(null), locale: 'en', toDisplay: project,
      );
      expect(message, contains('Existing activity'));
      expect(message, contains('Dec 21, 2026 17:30 · Ongoing...'));
      expect(message, isNot(contains('9999')));
    });

    test('shows the date change when an interval crosses local midnight', () {
      final message = formatRecordTimeConflict(
        row(DateTime.utc(2026, 12, 21, 22, 10)),
        locale: 'en',
        toDisplay: project,
      );
      expect(message, contains('Dec 21, 2026 17:30–Dec 22, 2026 01:10'));
    });

    test('retains the generic error when no blocking row is known', () {
      expect(formatRecordTimeConflict(null, locale: 'en', toDisplay: project),
          'Time conflict! This overlaps with an existing record.');
    });
  });

  group('classifyRecordEditSaveMode', () {
    test('running with null end uses metadata mode even without system id', () {
      expect(
        classifyRecordEditSaveMode(
          hasPersistedOrClientRecordId: false,
          endTimeIsNull: true,
          status: 'running',
        ),
        RecordEditSaveMode.runningMetadata,
      );
    });

    test('running with business UUID key still uses metadata mode', () {
      expect(
        classifyRecordEditSaveMode(
          hasPersistedOrClientRecordId: true,
          endTimeIsNull: true,
          status: 'running',
        ),
        RecordEditSaveMode.runningMetadata,
      );
    });

    test('empty id + no end + empty status still treated as running metadata', () {
      expect(
        classifyRecordEditSaveMode(
          hasPersistedOrClientRecordId: false,
          endTimeIsNull: true,
          status: '',
        ),
        RecordEditSaveMode.runningMetadata,
      );
    });

    test('past-date create: no key + has end path is createCompletedInterval', () {
      expect(
        classifyRecordEditSaveMode(
          hasPersistedOrClientRecordId: false,
          endTimeIsNull: false,
          status: 'completed',
        ),
        RecordEditSaveMode.createCompletedInterval,
      );
    });

    test('stopped interval with key uses stoppedInterval', () {
      expect(
        classifyRecordEditSaveMode(
          hasPersistedOrClientRecordId: true,
          endTimeIsNull: false,
          status: 'completed',
        ),
        RecordEditSaveMode.stoppedInterval,
      );
    });
  });

  group('recordEditHasUpdatableRecordKey', () {
    test('accepts PB system id', () {
      expect(
        recordEditHasUpdatableRecordKey(
          systemOrOptimisticId: 'abc123def456789',
          businessRecordId: null,
        ),
        isTrue,
      );
    });

    test('accepts business UUID when system id empty (fromMap filtered UUID)', () {
      expect(
        recordEditHasUpdatableRecordKey(
          systemOrOptimisticId: '',
          businessRecordId: '11111111-2222-4333-8444-555555555555',
        ),
        isTrue,
      );
    });

    test('rejects true create placeholder with no keys', () {
      expect(
        recordEditHasUpdatableRecordKey(
          systemOrOptimisticId: '',
          businessRecordId: null,
        ),
        isFalse,
      );
    });
  });

  group('validateRecordEditSave — running category-only', () {
    DateTime toUtc(DateTime d) => DateTime.utc(d.year, d.month, d.day, d.hour, d.minute);

    test('running category save does not require end time', () {
      final start = DateTime(2026, 7, 8, 9, 0);
      final v = validateRecordEditSave(
        title: '4U Mobility Sales reporting',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: true,
        recordStatus: 'running',
        draftStartDisplay: start,
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.isOk, isTrue);
      expect(v.mode, RecordEditSaveMode.runningMetadata);
      expect(v.errorKey, isNull);
    });

    test('running save with empty system id but business UUID key still ok', () {
      expect(
        recordEditHasUpdatableRecordKey(
          systemOrOptimisticId: '',
          businessRecordId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        ),
        isTrue,
      );
      final v = validateRecordEditSave(
        title: '4U Mobility Sales reporting',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: true,
        recordStatus: 'running',
        draftStartDisplay: DateTime(2026, 7, 8, 9, 0),
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.isOk, isTrue);
      expect(v.mode, RecordEditSaveMode.runningMetadata);
      expect(v.errorKey, isNot('edit_save_time_required'));
    });

    test('BUG REGRESSION: empty id + running must NOT force create time error', () {
      // Previously isCreate = id.isEmpty routed running rows into create path
      // which required start+end → snackbar edit_save_time_required.
      final wronglyAsCreate = validateRecordEditSave(
        title: '4U Mobility Sales reporting',
        hasUpdatableRecordKey: false,
        recordEndTimeIsNull: true,
        recordStatus: 'running',
        draftStartDisplay: DateTime(2026, 7, 8, 9, 0),
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(wronglyAsCreate.mode, RecordEditSaveMode.runningMetadata);
      expect(wronglyAsCreate.isOk, isTrue);
      expect(wronglyAsCreate.errorKey, isNull);
    });

    test('running metadata draft keeps end null and stays running', () {
      const life = 42;
      const fourU = 501;
      final draft = buildRunningRecordMetadataSaveDraft(
        title: '4U Mobility Sales reporting',
        categoryId: fourU,
        startUtc: DateTime.utc(2026, 7, 8, 13, 0),
      );
      expect(draft.categoryId, fourU);
      expect(draft.categoryId, isNot(life));
      expect(draft.endUtcIsNull, isTrue);
      expect(draft.statusRemainsRunning, isTrue);
    });

    test('running missing start still shows time required', () {
      final v = validateRecordEditSave(
        title: 'Task',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: true,
        recordStatus: 'running',
        draftStartDisplay: null,
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.isOk, isFalse);
      expect(v.errorKey, 'edit_save_time_required');
    });
  });

  group('running record + NEW category create → Save persistence', () {
    const lifeLocalId = 42;
    const newLocalId = 777;
    const newPbCategoryId = 'newcatpbrow00001'; // 15-char

    test('category change must not toast success when PB relation unresolved',
        () {
      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: newLocalId,
          categoryResolvableForPbPatch: false,
        ),
        RunningRecordCategorySaveUiOutcome.categoryUnresolved,
      );
    });

    test('category change may toast success only when relation resolvable', () {
      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: newLocalId,
          categoryResolvableForPbPatch: true,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );
    });

    test('unchanged category still allows success toast', () {
      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: lifeLocalId,
          categoryResolvableForPbPatch: false,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );
    });

    test('PATCH fields use same 15-char PB id for category_id and category_link',
        () {
      final fields = recordCategoryPatchFieldsFromRelationId(
        pocketBaseCategoryRowId: newPbCategoryId,
      );
      expect(fields, isNotNull);
      expect(fields!.categoryId, newPbCategoryId);
      expect(fields.categoryLink, newPbCategoryId);
      expect(fields.categoryId, fields.categoryLink);
      expect(fields.categoryId, isNot('life'));
      expect(fields.categoryId, isNot(contains(' > ')));
    });

    test('PATCH rejects breadcrumb / slug-shaped relation ids', () {
      expect(
        recordCategoryPatchFieldsFromRelationId(
          pocketBaseCategoryRowId: 'Work > Price Reporter',
        ),
        isNull,
      );
      expect(
        recordCategoryPatchFieldsFromRelationId(
          pocketBaseCategoryRowId: 'life',
        ),
        isNull,
      );
    });

    test(
        'optimistic cache row matches newly created category (not Life fallback)',
        () {
      expect(
        optimisticRecordCategoryRowMatchesSelection(
          selectedLocalCategoryId: newLocalId,
          cacheLocalCategoryId: newLocalId,
          cacheCategoryIdField: newPbCategoryId,
          cacheCategoryLinkField: newPbCategoryId,
          selectedPocketBaseCategoryRowId: newPbCategoryId,
        ),
        isTrue,
      );
      // BUG: business slug in category_id + Life local id left on card.
      expect(
        optimisticRecordCategoryRowMatchesSelection(
          selectedLocalCategoryId: newLocalId,
          cacheLocalCategoryId: lifeLocalId,
          cacheCategoryIdField: 'life',
          cacheCategoryLinkField: newPbCategoryId,
          selectedPocketBaseCategoryRowId: newPbCategoryId,
        ),
        isFalse,
      );
      expect(
        optimisticRecordCategoryRowMatchesSelection(
          selectedLocalCategoryId: newLocalId,
          cacheLocalCategoryId: newLocalId,
          cacheCategoryIdField: 'new_client_slug',
          cacheCategoryLinkField: newPbCategoryId,
          selectedPocketBaseCategoryRowId: newPbCategoryId,
        ),
        isFalse,
      );
    });

    test('running create handoff draft uses new id and stays running', () async {
      categoryPickerAddNestedCategoryOverride = (parentId, child) async {
        expect(child.id, isNot(CategoryRule.uncategorizedSyntheticId));
        return newLocalId;
      };
      categoryCreateFromPickerAllowedOverride = () => true;

      final created = await createCategoryFromPickerSubmit(
        name: 'New Client Nested',
        target: const CategoryPickerCreateTarget.child(
          parentLocalId: 100,
          parentDisplayName: 'Price Reporter',
        ),
      );
      expect(created, newLocalId);

      final draft = buildRunningRecordMetadataSaveDraft(
        title: '4U Mobility Sales reporting',
        categoryId: created,
        startUtc: DateTime.utc(2026, 7, 8, 13, 0),
      );
      expect(draft.categoryId, newLocalId);
      expect(draft.categoryId, isNot(lifeLocalId));
      expect(draft.endUtcIsNull, isTrue);
      expect(draft.statusRemainsRunning, isTrue);

      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: draft.categoryId,
          categoryResolvableForPbPatch: true,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );

      categoryPickerAddNestedCategoryOverride = null;
      categoryCreateFromPickerAllowedOverride = null;
    });

    test('existing category selection still persists (draft + patch shape)', () {
      const work = 10;
      final draft = buildRunningRecordMetadataSaveDraft(
        title: 'Task',
        categoryId: work,
        startUtc: DateTime.utc(2026, 7, 8, 13, 0),
      );
      expect(draft.categoryId, work);
      expect(draft.endUtcIsNull, isTrue);
      final fields = recordCategoryPatchFieldsFromRelationId(
        pocketBaseCategoryRowId: 'workcategory001',
      );
      expect(fields?.categoryId, fields?.categoryLink);
    });
  });

  group('Timeline record create→Save PATCH vs Plans (separate proofs)', () {
    const lifeLocalId = 42;
    const lifePbId = 'lifecategory0001'; // 15-char
    const newLocalId = 777;
    const newPbCategoryId = 'newcatpbrow00001'; // 15-char

    test('Plans path: create handoff → plan PATCH includes new relation',
        () async {
      // Control case — must remain green; do not share with record assertion.
      categoryPickerAddNestedCategoryOverride = (parentId, child) async {
        return newLocalId;
      };
      categoryCreateFromPickerAllowedOverride = () => true;

      final fromCreate = await createCategoryFromPickerSubmit(
        name: 'RGH Products',
        target: const CategoryPickerCreateTarget.child(
          parentLocalId: 100,
          parentDisplayName: 'Price Reporter',
        ),
      );
      expect(fromCreate, newLocalId);

      final draftCategoryId = resolvePlanningEditDraftCategoryId(
        draftCategoryId: fromCreate!,
        originalTaskCategoryId: lifeLocalId,
        existsInTree: true,
        knownPairIds: const [lifeLocalId],
      );
      expect(draftCategoryId, newLocalId);
      expect(
        planPatchShouldIncludeCategoryRelation(
          localCategoryId: draftCategoryId,
          pocketBaseCategoryRowId: newPbCategoryId,
        ),
        isTrue,
      );

      categoryPickerAddNestedCategoryOverride = null;
      categoryCreateFromPickerAllowedOverride = null;
    });

    test(
        'Records path: create→Save must emit dual PB relation ids (not Life)',
        () async {
      categoryPickerAddNestedCategoryOverride = (parentId, child) async {
        return newLocalId;
      };
      categoryCreateFromPickerAllowedOverride = () => true;

      final created = await createCategoryFromPickerSubmit(
        name: 'New Client Nested',
        target: const CategoryPickerCreateTarget.child(
          parentLocalId: 100,
          parentDisplayName: 'Price Reporter',
        ),
      );
      expect(created, newLocalId);

      // Fire-time draft (Timeline Save) — same ownership helper as Plans.
      final draftCat = resolvePlanningEditDraftCategoryId(
        draftCategoryId: created!,
        originalTaskCategoryId: lifeLocalId,
        existsInTree: true,
        knownPairIds: const [lifeLocalId],
      );
      expect(draftCat, newLocalId);
      expect(draftCat, isNot(lifeLocalId));

      final runningDraft = buildRunningRecordMetadataSaveDraft(
        title: '4U Mobility Sales reporting',
        categoryId: draftCat,
        startUtc: DateTime.utc(2026, 7, 8, 13, 0),
      );
      expect(runningDraft.categoryId, newLocalId);
      expect(runningDraft.endUtcIsNull, isTrue);

      // Record-specific PATCH shape (not plan-only prove).
      final patch = recordPatchCategoryFieldsForResolvedLocal(
        localCategoryId: runningDraft.categoryId,
        pocketBaseCategoryRowId: newPbCategoryId,
      );
      expect(patch, isNotNull);
      expect(patch!['category_id'], newPbCategoryId);
      expect(patch['category_link'], newPbCategoryId);
      expect(patch['category_id'], isNot(lifePbId));
      expect(patch['category_id'], isNot('life'));

      // Optimistic cache must match before toast success.
      expect(
        optimisticRecordCategoryRowMatchesSelection(
          selectedLocalCategoryId: newLocalId,
          cacheLocalCategoryId: newLocalId,
          cacheCategoryIdField: newPbCategoryId,
          cacheCategoryLinkField: newPbCategoryId,
          selectedPocketBaseCategoryRowId: newPbCategoryId,
        ),
        isTrue,
      );

      // Toast gate: unresolved → fail (no false success).
      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: newLocalId,
          categoryResolvableForPbPatch: false,
        ),
        RunningRecordCategorySaveUiOutcome.categoryUnresolved,
      );
      expect(
        runningRecordCategorySaveUiOutcome(
          originalCategoryId: lifeLocalId,
          requestedCategoryId: newLocalId,
          categoryResolvableForPbPatch: true,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );

      categoryPickerAddNestedCategoryOverride = null;
      categoryCreateFromPickerAllowedOverride = null;
    });

    test(
        'Records hydrate upsert must NOT restore Life over a concrete new category',
        () {
      // Prior Life + server returns new category → keep server (bug was restore).
      expect(
        shouldPreservePriorRecordCategoryOnUpsert(
          priorLocalIsConcrete: true,
          mergedLocalIsConcrete: true,
          priorLocalId: lifeLocalId,
          mergedLocalId: newLocalId,
        ),
        isFalse,
      );
      // Prior Life + server cannot resolve → preserve prior (expand lag).
      expect(
        shouldPreservePriorRecordCategoryOnUpsert(
          priorLocalIsConcrete: true,
          mergedLocalIsConcrete: false,
          priorLocalId: lifeLocalId,
          mergedLocalId: null,
        ),
        isTrue,
      );
    });

    test(
        'PATCH normalize with allowFallback:false keeps dual PB ids verbatim',
        () {
      expect(
        keepVerbatimRecordCategoryRelationIds(
          allowFallback: false,
          categoryIdField: newPbCategoryId,
          categoryLinkField: newPbCategoryId,
        ),
        isTrue,
      );
      // Must not keep slug / Life fallback shapes.
      expect(
        keepVerbatimRecordCategoryRelationIds(
          allowFallback: false,
          categoryIdField: 'life',
          categoryLinkField: 'life',
        ),
        isFalse,
      );
      // allowFallback true → create/outbox path owns fallback logic.
      expect(
        keepVerbatimRecordCategoryRelationIds(
          allowFallback: true,
          categoryIdField: newPbCategoryId,
          categoryLinkField: newPbCategoryId,
        ),
        isFalse,
      );
    });
  });

  group('validateRecordEditSave — stopped / create intervals', () {
    DateTime toUtc(DateTime d) => DateTime.utc(d.year, d.month, d.day, d.hour, d.minute);

    test('stopped missing end shows time required', () {
      final v = validateRecordEditSave(
        title: 'Done task',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: false,
        recordStatus: 'completed',
        draftStartDisplay: DateTime(2026, 7, 8, 9, 0),
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.isOk, isFalse);
      expect(v.errorKey, 'edit_save_time_required');
    });

    test('stopped invalid end-before-start shows end_time_after_start', () {
      final v = validateRecordEditSave(
        title: 'Done task',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: false,
        recordStatus: 'completed',
        draftStartDisplay: DateTime(2026, 7, 8, 10, 0),
        draftEndDisplay: DateTime(2026, 7, 8, 9, 0),
        displayToUtc: toUtc,
      );
      expect(v.isOk, isFalse);
      expect(v.errorKey, 'end_time_after_start');
    });

    test('create completed interval requires both times', () {
      final v = validateRecordEditSave(
        title: 'Past entry',
        hasUpdatableRecordKey: false,
        recordEndTimeIsNull: false,
        recordStatus: 'completed',
        draftStartDisplay: DateTime(2026, 7, 7, 9, 0),
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.isOk, isFalse);
      expect(v.errorKey, 'edit_save_time_required');
    });

    test('stopped valid interval save ok', () {
      final v = validateRecordEditSave(
        title: 'Done task',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: false,
        recordStatus: 'completed',
        draftStartDisplay: DateTime(2026, 7, 8, 9, 0),
        draftEndDisplay: DateTime(2026, 7, 8, 10, 0),
        displayToUtc: toUtc,
      );
      expect(v.isOk, isTrue);
      expect(v.mode, RecordEditSaveMode.stoppedInterval);
      expect(v.startUtc, isNotNull);
      expect(v.endUtc, isNotNull);
    });

    test('empty title always fails first', () {
      final v = validateRecordEditSave(
        title: '  ',
        hasUpdatableRecordKey: true,
        recordEndTimeIsNull: true,
        recordStatus: 'running',
        draftStartDisplay: DateTime(2026, 7, 8, 9, 0),
        draftEndDisplay: null,
        displayToUtc: toUtc,
      );
      expect(v.errorKey, 'edit_save_title_required');
    });
  });
}

const _fixtureOwner = 'editminuteown01';
const _fixtureTarget = 'editminuterec01';
const _fixtureNeighbor = 'editminuterec02';
const _fixtureOther = 'editminuterec03';

Map<String, dynamic> _fixtureRow(
  String id, String title, DateTime start, DateTime? end, {
  String owner = _fixtureOwner, String? parent,
}) => {
  'id': id, '_pb_record_id': id, 'record_id': '$id-business',
  'user_id': owner, 'title': title, 'type': 'record',
  'status': end == null ? 'running' : 'stopped',
  'start_time': start.toIso8601String(), 'end_time': end?.toIso8601String(),
  'parent_id': parent,
};

class _EditorConnectivityFixture extends ConnectivityPlatform {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      [ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      Stream.value([ConnectivityResult.wifi]);
}

void _stoppedEditorTests() {
  DateTime utc(int hour, int minute, [int sec = 0, int ms = 0]) =>
      DateTime.utc(2026, 12, 21, hour, minute, sec, ms);
  final start = utc(12, 37, 23, 250);
  final end = utc(15, 9);
  final earlierEnd = utc(12, 37, 40, 500);
  final db = DatabaseService.instance;

  group('existing shared Timeline minute boundaries', () {
    setUpAll(() => initializeDateFormatting());
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tz.initializeTimeZones();
      db.debugResetRecordBrainTestHarness();
      db.debugActivateRecordBrainTestHarness(userId: _fixtureOwner, categories: []);
    });
    tearDown(() {
      db.debugResetRecordBrainTestHarness();
    });

    test('end-only extension can repair a hidden overlap at the original start', () {
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', start, end),
      );
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureNeighbor, 'Previous', utc(12, 11), earlierEnd),
      );
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, utc(16, 9)),
          (earlierEnd, utc(16, 9)));
    });

    test('only an unambiguous single cached primary edge is eligible', () {
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', start, end),
      );
      // A child is deliberately allowed to run in parallel.
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        _fixtureOther, 'Child', utc(12, 0), utc(17, 0), parent: _fixtureTarget,
      ));
      final requested = utc(16, 9, 41, 500);
      final followingStart = utc(16, 9, 15, 125);
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        _fixtureNeighbor, 'Following', followingStart, null,
      ));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, requested),
          (start, followingStart));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, followingStart),
          (start, followingStart));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, utc(16, 10)), isNull);
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        'editminuteoth01', 'Second candidate', utc(16, 9, 31), utc(16, 11),
      ));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, requested), isNull);
      expect(db.resolveStoppedRecordEditInterval('absent row', start, requested),
          (start, requested));
    });

    for (final (overhang, useX, moveStart) in [
      (false, false, false), (true, false, false), (true, true, false),
      (false, false, true), (true, false, true),
    ]) {
      testWidgets(overhang
          ? 'real editor rejects genuine ${moveStart ? 'start' : 'end'} overlaps via ${useX ? 'X' : 'Close'}'
          : 'real editor saves exact touching ${moveStart ? 'start' : 'end'} bounds through outgoing PATCH',
        (tester) async {
          debugDefaultTargetPlatformOverride = kIsWeb
              ? TargetPlatform.linux : TargetPlatform.android;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final previousConnectivity = ConnectivityPlatform.instance;
          ConnectivityPlatform.instance = _EditorConnectivityFixture();
          addTearDown(() async {
            await SyncManager.instance.dispose();
            ConnectivityPlatform.instance = previousConnectivity;
          });
          final previousExists = CategoryTreeSource.categoryExists;
          final previousPath = CategoryTreeSource.getCategoryPath;
          CategoryTreeSource.categoryExists = db.categoryExists;
          CategoryTreeSource.getCategoryPath = db.getCategoryPath;
          addTearDown(() {
            CategoryTreeSource.categoryExists = previousExists;
            CategoryTreeSource.getCategoryPath = previousPath;
          });
          final originalLocale = currentLocale.value;
          currentLocale.value = 'en';
          addTearDown(() => currentLocale.value = originalLocale);
          tester.view.physicalSize = kIsWeb
              ? const Size(1250, 900) : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final targetStart = moveStart ? utc(19, 5, 23, 250) : start;
          final targetEnd = moveStart ? utc(20, 9, 17, 125) : end;
          final exactPreviousEnd = moveStart
              ? utc(19, 2, 40, 500) : earlierEnd;
          final target = _fixtureRow(
            _fixtureTarget, 'Editing activity', targetStart, targetEnd,
          );
          final neighbor = _fixtureRow(
            _fixtureNeighbor, 'Previous activity',
            moveStart ? utc(18, 30) : utc(12, 11),
            overhang
                ? exactPreviousEnd.add(const Duration(minutes: 1))
                : exactPreviousEnd,
          );
          db.debugSeedFlatRecordRowForTest(target);
          db.debugSeedFlatRecordRowForTest(neighbor);
          var storedTarget = Map<String, dynamic>.from(target);
          final requests = <({String path, Map<String, dynamic> body})>[];
          final saved = <TimelineRecord>[];
          final expiry = (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
          final token = 'e30.${base64Url.encode(utf8.encode(jsonEncode({'exp': expiry}))).replaceAll('=', '')}.stub';
          await http.runWithClient(() async {
            await db.ensurePocketBaseReady(verifyReachability: false);
            db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _fixtureOwner}));
            addTearDown(db.pocketBase.authStore.clear);
            await tester.pumpWidget(MaterialApp(
              theme: ThemeData(dialogTheme: const DialogThemeData(
                constraints: BoxConstraints.tightFor(width: 650))),
              scaffoldMessengerKey: appSnackMessengerKey,
              builder: kIsWeb
                  ? (_, child) => WebAppSnackLayer(child: child!) : null,
              home: Scaffold(body: Builder(builder: (context) => TextButton(
                onPressed: () => showAppEditSheet<void>(
                  context: context,
                  builder: (_, scroll, sheet) => ActivityDetailSheet(
                    kind: ActivityDetailKind.timelineRecord,
                    timelineRecord: TimelineRecord(
                      id: _fixtureTarget, recordId: target['record_id'] as String,
                      title: target['title'] as String, status: 'stopped',
                      startTime: targetStart, endTime: targetEnd,
                    ),
                    scrollController: scroll,
                    onSaved: (row) {
                      saved.add(row as TimelineRecord);
                      Navigator.of(sheet).pop();
                    },
                    onDelete: () {}, onStop: () {},
                  ),
                ),
                child: const Text('Open activity'),
              ))),
            ));
            await tester.tap(find.text('Open activity'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));

            String clock(DateTime time) {
              final wall = db.applyUserOffset(time);
              return '${wall.hour.toString().padLeft(2, '0')}:${wall.minute.toString().padLeft(2, '0')}';
            }

            Future<void> pick(DateTime initial, {DateTime? wanted}) async {
              final control = find.text(clock(initial));
              expect(control, findsOneWidget);
              await tester.ensureVisible(control);
              await tester.tap(control);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              final from = db.applyUserOffset(initial);
              final to = db.applyUserOffset(wanted ?? initial);
              if (kIsWeb) {
                final picker = find.byType(AlertDialog);
                expect(picker, findsOneWidget);
                Future<void> changeField(int oldValue, int value) async {
                  if (oldValue == value) return;
                  final field = find.descendant(
                    of: picker,
                    matching: find.byWidgetPredicate((w) =>
                      w is TextFormField && w.controller?.text ==
                        oldValue.toString().padLeft(2, '0')),
                  );
                  expect(field, findsOneWidget);
                  await tester.enterText(field, value.toString().padLeft(2, '0'));
                }
                await changeField(from.hour, to.hour);
                await changeField(from.minute, to.minute);
                await tester.tap(find.descendant(
                  of: picker, matching: find.text('Save'),
                ));
              } else {
                // Android opens the actual touch Omni picker. Simulate its
                // minute-precision completion result on its real route,
                // rather than bypassing the sheet or invoking Brain directly.
                final underlying = tester.element(
                  find.text('Open activity', skipOffstage: false),
                );
                Navigator.of(underlying, rootNavigator: true).pop<DateTime>(
                  DateTime(to.year, to.month, to.day, to.hour, to.minute),
                );
              }
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.byType(ActivityDetailSheet), findsOneWidget);
            }

            await pick(targetStart);
            await pick(targetEnd);
            expect(requests, isEmpty, reason: 'accepting an unchanged minute is a no-op');
            expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], target['start_time']);
            expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['end_time'], target['end_time']);

            final wanted = moveStart ? utc(19, 2) : utc(16, 9);
            await pick(moveStart ? targetStart : targetEnd, wanted: wanted);
            final close = useX ? find.byTooltip('Close') : find.text('Close');
            expect(close, findsOneWidget);
            await tester.ensureVisible(close);
            await tester.tap(close);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            await tester.pump(const Duration(milliseconds: 200));
            expect(find.byType(ActivityDetailSheet), findsNothing);
            final timeWrites = requests.where((patch) =>
              patch.body.containsKey('start_time') || patch.body.containsKey('end_time'));
            if (overhang) {
              expect(find.textContaining('Previous activity'), findsOneWidget);
              expect(saved, isEmpty);
              expect(timeWrites, isEmpty);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], target['start_time']);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['end_time'], target['end_time']);
              expect(requests, isEmpty, reason: 'a rejected time edit is not sent');
            } else {
              expect(timeWrites, hasLength(1));
              for (final patch in timeWrites) {
                expect(patch.path, endsWith('/$_fixtureTarget'));
                expect(patch.body['start_time'], exactPreviousEnd.toIso8601String(),
                    reason: 'PATCH carries the exact preceding end');
                expect(patch.body['end_time'],
                    (moveStart ? targetEnd : wanted).toIso8601String());
              }
              expect(saved.single.startTime, exactPreviousEnd);
              expect(saved.single.endTime, moveStart ? targetEnd : wanted);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], exactPreviousEnd.toIso8601String(),
                  reason: 'subsequent metadata acknowledgement preserves the blended start');
              expect(find.textContaining('Previous activity'), findsNothing);
            }
            expect(db.debugFlatRecordRowForTestKey(_fixtureNeighbor)?['end_time'], neighbor['end_time']);
            expect(requests.every((patch) => patch.path.endsWith('/$_fixtureTarget')), isTrue);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 4));
            debugDefaultTargetPlatformOverride = null;
          }, () => MockClient((req) async {
            if (req.method == 'PATCH') {
              final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
              requests.add((path: req.url.path, body: body));
              storedTarget = {...storedTarget, ...body};
              return http.Response(jsonEncode(storedTarget), 200);
            }
            final body = req.url.path.endsWith('/health')
                ? {'code': 200, 'message': 'ok', 'data': {}}
                : {'page': 1, 'perPage': 100, 'totalPages': 1, 'totalItems': 0, 'items': []};
            return http.Response(jsonEncode(body), 200);
          }));
        },
      );
    }
  });
}
