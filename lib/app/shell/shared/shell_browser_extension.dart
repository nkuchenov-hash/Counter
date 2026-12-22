part of '../app_shell.dart';

const String _browserExtensionConsumedRequestIdsKey =
    'browser_extension_consumed_request_ids_v2';
const String _browserExtensionRecordSnapshotKey =
    'browser_extension_record_snapshot_v2';
const String _browserExtensionResponseKey =
    'browser_extension_response_v2';
const int _browserExtensionConsumedRequestLimit = 48;

mixin ShellBrowserExtensionQuickAdd on ShellDashboardBase {
  Future<void> initializeBrowserExtensionBridge() async {
    if (!kIsWeb) return;
    final existingSub = browserExtensionRecordSub;
    if (existingSub != null) {
      await existingSub.cancel();
    }
    browserExtensionRecordSub =
        DatabaseService.instance.timeUpdates.listen((_) {
      unawaited(_publishBrowserExtensionRecordSnapshot());
    });
    await _publishBrowserExtensionRecordSnapshot();
  }

  Future<Map<String, dynamic>> _browserExtensionRecordSnapshot() async {
    final db = DatabaseService.instance;
    Map<String, dynamic>? row;
    try {
      row = await db.activeRecordStream.first.timeout(
        const Duration(seconds: 2),
        onTimeout: () => null,
      );
    } catch (_) {}

    final base = <String, dynamic>{
      'active': row != null,
      'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
      'locale': currentLocale.value,
      'themeMode': db.settings.themeMode,
    };
    if (row == null) return base;

    final title = (row['title'] ?? '').toString().trim();
    final start = CategoryServiceExtension.startTimeFromRecord(row);
    final businessId = (row['record_id'] ?? '').toString().trim();
    final categoryPath = db.categoryDisplayPathForRecordData(row);
    final categoryColor = db.categoryDisplayColorForRecordData(row);
    final rgbHex = (categoryColor.toARGB32() & 0x00FFFFFF)
        .toRadixString(16)
        .padLeft(6, '0')
        .toUpperCase();

    return <String, dynamic>{
      ...base,
      'title': title,
      'categoryPath': categoryPath,
      'startTimeUtc': start?.toUtc().toIso8601String(),
      'recordId': businessId,
      'categoryColor': '#$rgbHex',
    };
  }

  Future<void> _publishBrowserExtensionRecordSnapshot() async {
    if (!kIsWeb) return;
    try {
      final snapshot = await _browserExtensionRecordSnapshot();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _browserExtensionRecordSnapshotKey,
        jsonEncode(snapshot),
      );
    } catch (_) {}
  }

  Future<void> _writeBrowserExtensionResponse({
    required String requestId,
    required String action,
    required bool ok,
    bool settled = true,
    String? error,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _browserExtensionResponseKey,
        jsonEncode(<String, dynamic>{
          'requestId': requestId,
          'action': action,
          'ok': ok,
          'settled': settled,
          if (error != null && error.isNotEmpty) 'error': error,
          'completedAtUtc': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } catch (_) {}
  }

  Future<SharedPreferences?> _browserExtensionPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _browserExtensionRequestWasConsumed(
    SharedPreferences prefs,
    String requestId,
  ) async {
    final consumed =
        prefs.getStringList(_browserExtensionConsumedRequestIdsKey) ??
        <String>[];
    return consumed.contains(requestId);
  }

  Future<void> _markBrowserExtensionRequestConsumed(
    SharedPreferences prefs,
    String requestId,
  ) async {
    final consumed =
        prefs.getStringList(_browserExtensionConsumedRequestIdsKey) ??
        <String>[];
    final next = <String>[
      for (final id in consumed)
        if (id != requestId) id,
      requestId,
    ];
    if (next.length > _browserExtensionConsumedRequestLimit) {
      next.removeRange(0, next.length - _browserExtensionConsumedRequestLimit);
    }
    await prefs.setStringList(_browserExtensionConsumedRequestIdsKey, next);
  }

  Future<void> consumeBrowserExtensionQuickAddIfPresent() async {
    if (!kIsWeb) return;

    final params = Uri.base.queryParameters;
    if (params['life_source'] != 'browser_extension') return;

    final action = (params['life_action'] ?? '').trim();
    if (action.isEmpty) return;

    final requestId = (params['life_request'] ?? '').trim();
    if (requestId.isEmpty) return;

    final prefs = await _browserExtensionPrefs();
    if (prefs == null) return;

    final alreadyConsumed =
        await _browserExtensionRequestWasConsumed(prefs, requestId);
    if (alreadyConsumed) {
      await _publishBrowserExtensionRecordSnapshot();
      await _writeBrowserExtensionResponse(
        requestId: requestId,
        action: action,
        ok: true,
      );
      if (action == 'quick_add') {
        final target = params['life_target'] == 'list' ? 'list' : 'plan';
        if (mounted) _showBrowserExtensionTarget(target);
      }
      return;
    }

    switch (action) {
      case 'bridge_sync':
        try {
          await DatabaseService.instance.getRecords(forceNetwork: true);
        } catch (_) {}
        await _publishBrowserExtensionRecordSnapshot();
        await _markBrowserExtensionRequestConsumed(prefs, requestId);
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: true,
        );
        return;

      case 'start_record':
        final rawText = (params['life_text'] ?? '').trim();
        if (rawText.isEmpty) {
          await _writeBrowserExtensionResponse(
            requestId: requestId,
            action: action,
            ok: false,
            error: 'empty_record_title',
          );
          return;
        }

        final db = DatabaseService.instance;
        final recordId = await db.startTimer(rawText);
        final accepted = recordId != null && recordId.trim().isNotEmpty;
        if (!accepted) {
          await _publishBrowserExtensionRecordSnapshot();
          await _writeBrowserExtensionResponse(
            requestId: requestId,
            action: action,
            ok: false,
            error: 'record_start_failed',
          );
          return;
        }

        // startTimer() performs the canonical optimistic Highlander handoff
        // synchronously before returning. The extension must acknowledge that
        // local success immediately instead of blocking the popup on the
        // PocketBase network chain.
        await _markBrowserExtensionRequestConsumed(prefs, requestId);
        await _publishBrowserExtensionRecordSnapshot();
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: true,
          settled: false,
        );

        // Keep the bridge page alive until Brain finishes the primary network
        // chain. The service worker treats settled=false as an early ACK and
        // closes the temporary tab only after the settled response arrives.
        try {
          await db.primaryRecordWriteNetworkChain;
        } catch (_) {}
        try {
          await db.getRecords(forceNetwork: true);
        } catch (_) {}
        await _publishBrowserExtensionRecordSnapshot();
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: true,
          settled: true,
        );
        return;

      case 'stop_record':
        final db = DatabaseService.instance;
        final ok = await db.stopAllRunningRecords(onLocallyAccepted: () async {
          await _markBrowserExtensionRequestConsumed(prefs, requestId);
          await _publishBrowserExtensionRecordSnapshot();
          await _writeBrowserExtensionResponse(
            requestId: requestId, action: action, ok: true, settled: false,
          );
        });
        if (ok) {
          await _markBrowserExtensionRequestConsumed(prefs, requestId);
        }
        await _publishBrowserExtensionRecordSnapshot();
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: ok,
          error: ok ? null : 'record_stop_failed',
        );
        return;

      case 'quick_add':
        final rawText = (params['life_text'] ?? '').trim();
        if (rawText.isEmpty) return;
        final target = params['life_target'] == 'list' ? 'list' : 'plan';
        final wallDay = DatabaseService.instance.getTimelineDeviceLocalToday();
        final added =
            await DatabaseService.instance.addPlanningTaskFromVoiceText(
          rawText: rawText,
          wallDay: wallDay,
          isBacklog: target == 'list',
        );
        if (!mounted) return;
        if (!added) {
          await _writeBrowserExtensionResponse(
            requestId: requestId,
            action: action,
            ok: false,
            error: 'quick_add_failed',
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t(currentLocale.value, 'sync_failed_retry'))),
          );
          return;
        }
        await _markBrowserExtensionRequestConsumed(prefs, requestId);
        await _publishBrowserExtensionRecordSnapshot();
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: true,
        );
        if (mounted) _showBrowserExtensionTarget(target);
        return;

      default:
        await _writeBrowserExtensionResponse(
          requestId: requestId,
          action: action,
          ok: false,
          error: 'unknown_action',
        );
    }
  }

  void _showBrowserExtensionTarget(String target) {
    final nextIndex = target == 'list' ? 3 : 1;
    final wallDay = DatabaseService.instance.getTimelineDeviceLocalToday();
    setState(() {
      shellPageIndex = nextIndex;
      if (nextIndex == 1) {
        selectedDate = wallDay;
        focusedDay = wallDay;
      }
    });
    shellPageIndexListenable.value = nextIndex;
    if (nextIndex == 1) {
      selectedDateListenable.value = wallDay;
    }
  }
}
