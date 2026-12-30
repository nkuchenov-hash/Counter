part of '../app_shell.dart';

/// Desktop voice integration owned by the shell boundary.
/// Command parsing/submission remains in [ShellVoiceRouting].
mixin ShellVoiceIntegration on ShellVoiceRouting {
  Future<void> refreshDesktopTrayMenu() async {
    if (!DesktopTrayService.isSupported) return;
    final loc = currentLocale.value;
    await DesktopTrayService.refreshMenuLabels(
      showCounter: t(loc, 'tray_show_counter'),
      startVoice: loc.startsWith('ru') ? 'Виктор · ИИ' : 'Viktor AI',
      stopRecord: t(loc, 'tray_stop_record'),
      settings: t(loc, 'tray_settings'),
      exitCounter: t(loc, 'tray_exit_counter'),
    );
  }

  Future<void> initDesktopVoiceLayer() async {
    if (!DesktopVoiceHotkey.isSupportedPlatform) return;
    await DesktopVoiceSettings.instance.loadIfNeeded();
    if (!mounted) return;

    DesktopVoiceInstalledIdentity.logBootMarkers();
    if (await DesktopTrayService.shouldStartHidden()) {
      unawaited(DesktopTrayService.hideMainWindow());
    }

    await DesktopTrayService.initialize(
      onShowApp: () {
        unawaited(DesktopTrayService.showMainWindow());
        setShellPageIndex(0);
        if (mounted) setState(() {});
      },
      onStartVoice: () => unawaited(_showViktorFromDesktop()),
      onStopRunningRecord: () => unawaited(stopAnyActiveTask()),
      onOpenSettings: () {
        unawaited(DesktopTrayService.showMainWindow());
        setShellPageIndex(5);
        if (mounted) setState(() {});
      },
      onExitApp: () async {
        closeDesktopVoiceOverlayIfOpen();
        await DesktopVoiceHotkey.detachGlobal();
        await DesktopTrayService.dispose();
        DesktopSttHelperService.instance.dispose();
        if (Platform.isWindows) exit(0);
      },
    );
    await refreshDesktopTrayMenu();
    unawaited(DesktopTrayService.applyAutostartRegistry());

    if (DesktopVoiceHotkey.isActive) {
      final ok = await DesktopVoiceHotkey.attachGlobal(
        onToggle: onDesktopVoiceHotkeyToggle,
      );
      DesktopVoiceHotkeyMarkers.logRegistration(ok: ok);
      if (ok) {
        DesktopVoicePipeline.mark('DESKTOP_VOICE_APP_READY');
      }
    } else {
      DesktopVoicePipeline.mark(
        'DESKTOP_VOICE_HOTKEY_SKIPPED',
        'voice_inactive',
      );
    }
  }

  String viktorOriginLabel() {
    final loc = currentLocale.value;
    final ru = loc.startsWith('ru');
    return switch (shellPageIndex) {
      0 => t(loc, 'tab_timeline'),
      1 => t(loc, 'tab_planning'),
      2 => t(loc, 'calendar'),
      3 => t(loc, 'tab_lists'),
      4 => t(loc, 'categories_title'),
      5 => ru ? 'Профиль' : 'Profile',
      6 => ru ? 'Пути' : 'Paths',
      7 => t(loc, 'settings'),
      8 => ru ? 'Люди' : 'People',
      _ => ru ? 'Назад' : 'Back',
    };
  }

  bool _viktorDesktopOpening = false;

  Future<void> _showViktorFromDesktop() async {
    if (_viktorDesktopOpening) return;
    _viktorDesktopOpening = true;
    try {
      await DesktopTrayService.showMainWindow();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ViktorChatPage(
            wallDay: shellDateOnly(selectedDate),
            backLabel: viktorOriginLabel(),
          ),
        ),
      );
    } finally {
      _viktorDesktopOpening = false;
    }
  }

  void onDesktopVoiceHotkeyToggle() {
    unawaited(_showViktorFromDesktop());
  }

  Future<bool> reattachDesktopVoiceHotkey() async {
    if (!mounted) return false;
    await DesktopVoiceSettings.instance.loadIfNeeded();
    if (!DesktopVoiceHotkey.isActive) {
      await DesktopVoiceHotkey.detachGlobal();
      DesktopVoicePipeline.mark(
        'DESKTOP_VOICE_HOTKEY_DETACHED',
        'voice_disabled',
      );
      if (mounted) setState(() {});
      return true;
    }
    final ok = await DesktopVoiceHotkey.reattachGlobal(
      onToggle: onDesktopVoiceHotkeyToggle,
    );
    DesktopVoiceHotkeyMarkers.logRegistration(
      ok: ok,
      error: ok
          ? null
          : DesktopVoiceSettings.instance.hotkeyRegistrationError,
    );
    if (ok) {
    }
    if (mounted) setState(() {});
    return ok;
  }
}
