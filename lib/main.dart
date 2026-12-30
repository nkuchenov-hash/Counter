import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/core/category_icon_system.dart';
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:counter/core/navigation/app_navigator.dart';

import 'package:counter/core/app_build_info.dart';
import 'package:counter/core/services/desktop_main_window.dart';
import 'package:counter/shared/voice/platforms/desktop/desktop_stt_cloud_service.dart';
import 'package:counter/shared/diagnostics/performance/rebuild_metrics.dart';
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/app/shell/app_shell.dart';
import 'package:counter/features/auth/auth_screen.dart';
import 'package:counter/features/auth/oauth_session.dart';
import 'package:counter/data/auth_bridge.dart';
import 'package:counter/data/voice/desktop_stt_cloud_backend.dart';
import 'package:counter/data/voice/desktop_voice_glossary.dart';
import 'package:counter/data/voice/desktop_voice_recognition_postprocess.dart';
import 'package:counter/shared/voice/platforms/desktop/desktop_stt_orchestrator.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/health/sleep_foreground_reconcile_service.dart';
import 'package:counter/data/context/context_awareness_coordinator.dart';
import 'package:counter/data/records/unfilled_time_gap_service.dart';
import 'package:counter/services/notification_service.dart';
import 'package:counter/l10n/app_locales.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/features/wear/wear_main_wrapper.dart';
import 'package:counter/features/wear/wear_platform.dart';
import 'package:counter/features/wear/wear_runtime.dart';
import 'package:counter/features/wear/wear_timer_screen.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/web_history.dart';
import 'package:counter/core/url_strategy_stub.dart'
    if (dart.library.html) 'package:flutter_web_plugins/url_strategy.dart'
    as url_strategy;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:counter/shared/diagnostics/runtime_log.dart';
import 'package:counter/shared/diagnostics/platform_log.dart';
import 'package:counter/shared/diagnostics/startup_log.dart';
import 'package:counter/shared/diagnostics/performance/runtime_flags.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:counter/shared/categories/presentation/plan_category_lookup.dart';
import 'package:counter/shared/time/app_clock.dart';
import 'package:counter/shared/time/profile_timezone_actions.dart';
import 'package:counter/shared/time/timezone_quick_preferences.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/data/plans/shared_note_guest_session.dart';
import 'package:counter/features/notes/shared_note_guest_app.dart';

/// P0T stabilization: disable biometric gate until phone pass.
const bool kP0tBiometricGateDisabled = true;

String? _startupNetworkErrorMessage;
bool _startupNetworkErrorShown = false;

void _wireAppClock() {
  final db = DatabaseService.instance;
  AppClock.wallNow =
      () => db.applyUserOffset(DatabaseService.getPlanetaryNow());
  AppClock.timeTicks = db.timeUpdates;
  AppClock.timezoneShortLabel = db.profileTimezoneShortLabel;
}

void _wireProfileTimezoneActions() {
  final db = DatabaseService.instance;
  ProfileTimezoneActions.shortLabel = db.profileTimezoneShortLabel;
  ProfileTimezoneActions.settingsStream = db.userSettingsStream;
  ProfileTimezoneActions.currentSettings = () => db.settings;
  ProfileTimezoneActions.saveTimezone = db.updateTimeZone;
}

bool _automaticTimezoneReconcileRunning = false;

/// Reconcile only after the authenticated first frame or app resume.
/// Never block startup, plan gestures, record start/stop, or the main thread.
Future<void> _reconcileAutomaticTimezoneIfReady() async {
  if (_automaticTimezoneReconcileRunning || appWearHost) return;
  final db = DatabaseService.instance;
  final id = db.currentProfileId;
  if (!db.isInitialized || id == null || id.isEmpty) return;
  _automaticTimezoneReconcileRunning = true;
  try {
    await TimezoneQuickPreferenceStore.reconcileAutomatic(
      profileId: id,
      currentTimezone: db.settings.preferredTimeZone,
      saveTimezone: db.updateTimeZone,
    );
  } catch (_) {
    // Manual profile selection remains intact when OS detection is unavailable.
  } finally {
    _automaticTimezoneReconcileRunning = false;
  }
}

void _wirePlanCategoryLookup() {
  final db = DatabaseService.instance;
  PlanCategoryLookup.resolve = (categoryId) => PlanCategoryPresentation(
        color: db.getCategoryColor(categoryId),
        icon: db.getCategoryRuleById(categoryId)?.iconOrDefault,
        breadcrumbPath: db.getCategoryPath(categoryId),
      );
}

void _wireCategorySharedContracts() {
  final db = DatabaseService.instance;
  CategoryIconStore.instance.bindAccountSource(CategoryIconAccountSource(
    owner: () => db.categoryIconOwner,
    profile: () => db.currentProfileId,
    roots: () => db.categoryRules,
    changes: () => db.categoryStream,
    stage: db.stageCategoryIcon,
  ));
  CategoryTreeSource.getChildrenOf = db.getChildrenOf;
  CategoryTreeSource.categoryStream = () => db.categoryStream;
  CategoryTreeSource.pathFromRootToLocalId = db.categoryPathFromRootToLocalId;
  CategoryTreeSource.categoryExists = db.categoryExists;
  CategoryTreeSource.getCategoryPath = db.getCategoryPath;
  CategoryTreeSource.newLocalId = db.newId;
  CategoryTreeSource.getParentId = db.getParentId;
  CategoryPickerActions.isCreateAllowed = () {
    if (!db.isInitialized) return false;
    if (db.offlineSync.isOffline) return false;
    final ownerPbId = db.currentProfileId;
    return ownerPbId?.isNotEmpty ?? false;
  };
  CategoryPickerActions.findCreatedUnderParent =
      ({required parentLocalId, required displayName}) =>
          db.findCreatedCategoryLocalIdUnderParent(
            parentLocalId: parentLocalId,
            displayName: displayName,
          );
  CategoryPickerActions.addNestedCategory = db.addNestedCategory;
}

void _wireDesktopSttCloudBackend() {
  DesktopSttCloudBackendHooks.isSessionReady =
      DesktopSttCloudBackend.isSessionReady;
  DesktopSttCloudBackendHooks.postTranscribeCommand =
      DesktopSttCloudBackend.postTranscribeCommand;
}

void _wireDesktopVoiceBrainHooks() {
  registerDesktopVoiceGlossaryBuilder();
  DesktopSttOrchestrator.postprocessHook = ({
    required rawModelText,
    required glossary,
  }) {
    final post = DesktopVoiceRecognitionPostprocess.apply(
      rawModelText: rawModelText,
      glossary: glossary,
    );
    return DesktopVoicePostprocessSnapshot(
      postprocessedText: post.postprocessedText,
      rejected: post.rejected,
      rejectReason: post.rejectReason,
      appliedRules: post.appliedRules,
    );
  };
}

void main() {
  runZonedGuarded(
    () {
      unawaited(_mainAsync());
    },
    (error, stack) {
      final stackTop = stack.toString().split('\n').first;
      if (kIsWeb) {
        RuntimeLog.webError(exception: error, stackTop: stackTop);
      } else {
        RuntimeLog.androidError(exception: error, stackTop: stackTop);
      }
    },
  );
}

Future<void> _mainAsync() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Do not restore an account, access preferences, or log capability fragments.
  if (kIsWeb && SharedNoteGuestAccess.isGuestUri(Uri.base)) {
    final access = SharedNoteGuestAccess.parse(Uri.base);
    final language = PlatformDispatcher.instance.locale.languageCode;
    currentLocale.value = language == 'ru' ? 'ru' : 'en';
    url_strategy.setUrlStrategy(null); // Preserve capability fragment on reload.
    runApp(SharedNoteGuestApp(access: access));
    return;
  }
  StartupLog.ensureStarted();
  RuntimeLog.releaseLogGuard();
  RuntimeLog.biometricGate(enabled: false, reason: 'stabilization');
  RuntimeLog.logAdjVmWarmDisabledIfNeeded();
  final platform = p0uPlatformLabel();
  RuntimeLog.p0tDisabled(platform: platform, enabled: kUseMountedDayStrip);
  FlutterError.onError = (details) {
    final stackTop = details.stack?.toString().split('\n').first;
    if (kIsWeb) {
      RuntimeLog.webError(exception: details.exception, stackTop: stackTop);
    } else {
      RuntimeLog.androidError(exception: details.exception, stackTop: stackTop);
    }
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    final stackTop = stack.toString().split('\n').first;
    if (kIsWeb) {
      RuntimeLog.webError(exception: error, stackTop: stackTop);
    } else {
      RuntimeLog.androidError(exception: error, stackTop: stackTop);
    }
    return false;
  };
  RebuildMetrics.instance.attachIfNeeded();
  if (!kIsWeb && Platform.isWindows) {
    await DesktopMainWindow.ensureInitialized();
  }
  if (!kIsWeb) {
    unawaited(NotificationService.instance.ensureInitialized());
    try {
      appWearHost = await WearPlatform.isWearHost();
    } catch (_) {
      appWearHost = false;
    }
  } else {
    appWearHost = false;
  }
  // Keep Android's status/navigation windows transparent so Flutter can paint
  // one continuous edge-to-edge surface behind the system indicators.
  if (!kIsWeb && Platform.isAndroid && !appWearHost) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  // Browser: render Flutter before touching browser storage or network.
  // Desktop/Android keep their original local DB client preinitialization to
  // preserve platform/plugin startup contracts; no health network wait.
  if (!kIsWeb) {
    try {
      await DatabaseService.instance.ensurePocketBaseReady(
        verifyReachability: false,
      );
    } catch (_) {}
  }
  _wireDesktopSttCloudBackend();
  _wireDesktopVoiceBrainHooks();
  final bootLocale =
      materialLocaleForUiLanguage(currentLocale.value).toString();
  try {
    await initializeDateFormatting(bootLocale, null);
    if (!appWearHost) {
      unawaited(
        Future.microtask(() async {
          for (final loc in kAppSupportedMaterialLocales) {
            final tag = loc.toString();
            if (tag == bootLocale) continue;
            try {
              await initializeDateFormatting(tag, null);
            } catch (_) {}
          }
        }),
      );
    }
  } catch (_) {}
  try {
    tz_data.initializeTimeZones();
  } catch (_) {}
  // Session restore runs exactly once in RootAuthWrapper. Repeating a
  // secure-storage write before runApp used to delay even the first frame.
  url_strategy.usePathUrlStrategy();
  if (kIsWeb) {
    // ignore: avoid_print
    print(AppBuildInfo.bootLogLine(route: Uri.base.toString()));
  } else {
    // ignore: avoid_print
    print(AppBuildInfo.bootLogLine());
  }
  runApp(const DateTimeTrackerApp());
  if (!kIsWeb && Platform.isWindows) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(DesktopMainWindow.applyAfterFirstFrame());
    });
  }
  if (kIsWeb) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        final id = await AuthBridge.checkSession(verifyWithServer: false);
        if (id == null || id.isEmpty) {
          clearOAuthParams();
        }
      } catch (_) {}
    });
  }
}

class DateTimeTrackerApp extends StatefulWidget {
  const DateTimeTrackerApp({super.key});

  @override
  State<DateTimeTrackerApp> createState() => _DateTimeTrackerAppState();
}

class _DateTimeTrackerAppState extends State<DateTimeTrackerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || appWearHost) return;
    final db = DatabaseService.instance;
    if (!db.isInitialized || (db.currentProfileId?.isNotEmpty != true)) return;
    unawaited(SleepForegroundReconcileService.instance.reconcile());
    unawaited(_reconcileAutomaticTimezoneIfReady());
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: currentLocale,
      builder: (context, locale, _) {
        return StreamBuilder<UserSettings>(
          stream: DatabaseService.instance.userSettingsStream,
          initialData: DatabaseService.instance.settings,
          builder: (context, settingsSnap) {
            final s = settingsSnap.data ?? DatabaseService.instance.settings;
            return MaterialApp(
              navigatorKey: appRootNavigatorKey,
              scaffoldMessengerKey: appSnackMessengerKey,
              title: t(locale, 'app_title'),
              locale: materialLocaleForUiLanguage(locale),
              debugShowCheckedModeBanner: false,
              theme: appLightTheme,
              darkTheme: appDarkTheme,
              themeMode: parseAppThemeMode(s.themeMode),
              localizationsDelegates: [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                ...FlutterQuillLocalizations.localizationsDelegates,
              ],
              supportedLocales: kAppSupportedMaterialLocales,
              localeResolutionCallback: (deviceLocale, supported) {
                if (supported.isEmpty) {
                  return const Locale('en', 'US');
                }
                if (deviceLocale == null) return supported.first;
                for (final l in supported) {
                  if (l.languageCode == deviceLocale.languageCode) {
                    return l;
                  }
                }
                return supported.first;
              },
              builder: (context, child) {
                Intl.defaultLocale = materialLocaleForUiLanguage(
                  locale,
                ).toString();
                if (!_startupNetworkErrorShown &&
                    _startupNetworkErrorMessage != null) {
                  _startupNetworkErrorShown = true;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    final msg = _startupNetworkErrorMessage;
                    if (msg == null) return;
                    ScaffoldMessenger.of(context).showMaterialBanner(
                      MaterialBanner(
                        content: Text(msg),
                        actions: [
                          TextButton(
                            onPressed: () => ScaffoldMessenger.of(
                              context,
                            ).hideCurrentMaterialBanner(),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                  });
                }
                var out = child ?? const SizedBox.shrink();
                if (appWearHost) {
                  out = WearMainWrapper(child: out);
                }
                return kIsWeb ? WebAppSnackLayer(child: out) : out;
              },
              onGenerateRoute: (settings) {
                final name = settings.name ?? '/';
                if (name == '/' ||
                    name == '/Counter' ||
                    name.startsWith('/Counter/')) {
                  return MaterialPageRoute(
                    builder: (_) => const RootAuthWrapper(),
                    settings: settings,
                  );
                }
                return MaterialPageRoute(
                  builder: (_) => const RootAuthWrapper(),
                  settings: settings,
                );
              },
              home: const RootAuthWrapper(),
            );
          },
        );
      },
    );
  }
}

class RootAuthWrapper extends StatefulWidget {
  const RootAuthWrapper({super.key});

  @override
  State<RootAuthWrapper> createState() => _RootAuthWrapperState();
}

class _RootAuthWrapperState extends State<RootAuthWrapper> {
  String? _profileId;
  bool _checked = false;
  String? _authMessageKey;
  bool _handlingSessionInvalid = false;
  bool _profileHydrationFailed = false;
  String? _profileHydrationMessage;
  bool _startupIsSlow = false;
  bool _bootstrapRunning = false;
  Timer? _bootstrapWatchdog;

  /// Never show an unbounded spinner during a slow or stalled restore.
  /// The startup continues in the background; this status is removed
  /// automatically if cached profile/data hydration succeeds.
  Future<void> _postAuthBootstrap({String? failureMessageKey}) async {
    if (_bootstrapRunning) return;
    _bootstrapRunning = true;
    _bootstrapWatchdog?.cancel();
    _startupIsSlow = false;
    _bootstrapWatchdog = Timer(const Duration(seconds: 8), () {
      if (!mounted || _checked) return;
      setState(() => _startupIsSlow = true);
    });
    try {
      await _postAuthBootstrapBody(failureMessageKey: failureMessageKey);
    } catch (e, st) {
      // A plugin/decoding exception must resolve the loading state, too.
      debugPrint('LIFE_OS_BOOT_FAILED: $e\\n$st');
      if (!mounted) return;
      setState(() {
        _profileHydrationFailed = true;
        _profileHydrationMessage = 'Ошибка запуска приложения: $e';
        _profileId = DatabaseService.instance.currentProfileId;
        _checked = true;
      });
    } finally {
      _bootstrapWatchdog?.cancel();
      _bootstrapRunning = false;
    }
  }

  Future<void> _retryStalledBootstrap() async {
    // A stalled async storage operation may still be modifying global state.
    // Reload the browser to start a clean, single restore, rather than
    // launch a second overlapping initialization against the same caches.
    if (kIsWeb) {
      await launchUrl(Uri.base, webOnlyWindowName: '_self');
    } else if (!_bootstrapRunning) {
      await _postAuthBootstrap();
    }
  }

  Future<void> _postAuthBootstrapBody({String? failureMessageKey}) async {
    if (mounted) {
      setState(() {
        _checked = false;
        _authMessageKey = null;
        _profileHydrationFailed = false;
        _profileHydrationMessage = null;
      });
    }
    if (kIsWeb) print('WEB_BOOT_STAGE stage=session status=start');
    final id = await AuthBridge.checkSession(verifyWithServer: false);
    if (kIsWeb) {
      print('WEB_BOOT_STAGE stage=session status=${id == null || id.isEmpty ? 'missing' : 'ready'}');
    }
    if (id == null || id.isEmpty) {
      if (!mounted) return;
      setState(() {
        _profileId = null;
        _checked = true;
        _authMessageKey = failureMessageKey;
        _profileHydrationFailed = false;
      });
      return;
    }

    DatabaseService.instance.currentProfileId = id;
    final ok = appWearHost
        ? await DatabaseService.instance.loadInitialDataWearLite(id)
        : await DatabaseService.instance.loadInitialData(id);
    if (!mounted) return;
    final authStore = DatabaseService.instance.pocketBase.authStore;
    final authStillValid = authStore.isValid && authStore.record != null;
    if (authStillValid && ok && DatabaseService.instance.isInitialized) {
      final lang = DatabaseService.instance.settings.primaryLanguage;
      if (lang.isNotEmpty) {
        currentLocale.value = resolvedUiLanguageCode(lang);
      }
      DatabaseService.instance.offlineSync.resumeAfterAuthIfNeeded();
      OfflineSyncController.resetVisibleDiagForNewSession();
      _wireAppClock();
      _wireProfileTimezoneActions();
      _wirePlanCategoryLookup();
      _wireCategorySharedContracts();
      _wireDesktopSttCloudBackend();
      _wireDesktopVoiceBrainHooks();
      setState(() {
        _profileId = id;
        _checked = true;
        _authMessageKey = null;
        _profileHydrationFailed = false;
      });
      if (!appWearHost) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(SleepForegroundReconcileService.instance.reconcile());
          ContextAwarenessCoordinator.instance.attach(id);
        });
      }
      StartupLog.markFirstShellBuild();
      StartupLog.armFirstFrameMarker();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        StartupLog.markFirstFrame();
        unawaited(_reconcileAutomaticTimezoneIfReady());
      });
      return;
    }

    // A data/cache failure is not an authentication failure. Preserve the
    // valid session, even if the profile was already hydrated before a
    // later initialization stage failed.
    if (authStillValid) {
      setState(() {
        _profileId = id;
        _checked = true;
        _authMessageKey = null;
        _profileHydrationFailed = true;
        _profileHydrationMessage =
            DatabaseService.instance.profileHydrationError ??
            DatabaseService.instance.loadErrorMessage ??
            'Could not restore your saved data.';
      });
      return;
    }

    setState(() {
      _profileId = null;
      _checked = true;
      _authMessageKey = failureMessageKey ?? 'auth_session_expired';
      _profileHydrationFailed = false;
    });
  }

  Future<void> _handleSessionInvalid() async {
    if (_handlingSessionInvalid) return;
    _handlingSessionInvalid = true;
    try {
      DatabaseService.instance.offlineSync.setAuthPaused(
        true,
        message: 'session_invalid',
      );
    } catch (_) {}
    if (mounted) {
      setState(() {
        _profileId = null;
        _checked = true;
        _authMessageKey = 'auth_session_expired';
      });
    }
    UnfilledTimeGapService.instance.stopForSignOut();
    await ContextAwarenessCoordinator.instance.stopForSignOut();
    try {
      await AuthBridge.signOut();
    } catch (_) {}
    try {
      DatabaseService.instance.clearLocalStateOnSignOut();
    } catch (_) {}
    _handlingSessionInvalid = false;
  }

  void _handleOfflineSyncChanged() {
    if (!mounted || _handlingSessionInvalid) return;
    if (_profileId == null || _profileId!.isEmpty) return;
    if (!DatabaseService.instance.offlineSync.authPaused) return;
    unawaited(_handleSessionInvalid());
  }

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.offlineSync.addListener(_handleOfflineSyncChanged);
    DatabaseService.instance.onSessionInvalid = () async {
      await _handleSessionInvalid();
    };
    DatabaseService.instance.onSignOut = clearSession;
    _postAuthBootstrap();
  }

  @override
  void dispose() {
    _bootstrapWatchdog?.cancel();
    DatabaseService.instance.offlineSync.removeListener(
      _handleOfflineSyncChanged,
    );
    super.dispose();
  }

  void clearSession() {
    UnfilledTimeGapService.instance.stopForSignOut();
    unawaited(ContextAwarenessCoordinator.instance.stopForSignOut());
    setState(() {
      _profileId = null;
      _checked = true;
      _authMessageKey = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) {
      return _startupIsSlow
          ? _SlowStartupScreen(
              onRetry: () => unawaited(_retryStalledBootstrap()),
            )
          : const _LoadingScreen();
    }
    if (_profileHydrationFailed && _profileId != null && _profileId!.isNotEmpty) {
      return _ProfileHydrationErrorScreen(
        message: _profileHydrationMessage,
        onRetry: () => unawaited(_postAuthBootstrap()),
        onSignOut: () => unawaited(_handleSessionInvalid()),
      );
    }
    if (_profileId != null && _profileId!.isNotEmpty) {
      DatabaseService.instance.currentProfileId = _profileId;
      if (appWearHost) {
        return const WearTimerScreen();
      }
      final biometricEnabled =
          DatabaseService.instance.settings.biometricEnabled;
      if (kP0tBiometricGateDisabled) {
      } else if (biometricEnabled) {
        return const _BiometricGate(child: LifeOSDashboard());
      }
      return const LifeOSDashboard();
    }
    return AuthScreen(
      initialMessageKey: _authMessageKey,
      onSignedIn: () async {
        await _postAuthBootstrap(failureMessageKey: 'auth_session_expired');
      },
    );
  }
}

/// Visible, recoverable state if the cached web session or local database
/// stalls during startup. No cache deletion and no sign-out are performed.
class _SlowStartupScreen extends StatelessWidget {
  const _SlowStartupScreen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLoading(size: AppLoadingSize.medium),
                  const SizedBox(height: 24),
                  Text(
                    'LIFE OS загружается слишком долго',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Восстановление данных задержалось. Сохранённые '
                    'данные не удаляются. Можно повторить загрузку.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Повторить загрузку'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: AppLoading());
  }
}

class _ProfileHydrationErrorScreen extends StatelessWidget {
  const _ProfileHydrationErrorScreen({
    required this.onRetry,
    required this.onSignOut,
    this.message,
  });

  final VoidCallback onRetry;
  final VoidCallback onSignOut;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(
                AppUiIcons.cloudOff,
                size: 48,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                t(loc, 'profile_hydration_error_title'),
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message ?? t(loc, 'profile_hydration_error_body'),
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                AppBuildInfo.bootLogLine(route: kIsWeb ? Uri.base.toString() : null),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              FilledButton(
                onPressed: onRetry,
                child: Text(t(loc, 'profile_hydration_retry')),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: onSignOut,
                child: Text(t(loc, 'log_out')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BiometricGate extends StatefulWidget {
  const _BiometricGate({required this.child});

  final Widget child;

  @override
  State<_BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends State<_BiometricGate>
    with WidgetsBindingObserver {
  bool _unlocked = false;
  bool _checking = true;
  bool _biometricAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _evaluateLockRequirement();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(AuthBridge.markAppBackgrounded());
      return;
    }
    if (state == AppLifecycleState.resumed && _unlocked) {
      unawaited(_evaluateLockRequirement());
    }
  }

  Future<void> _evaluateLockRequirement() async {
    if (kIsWeb) {
      if (mounted) setState(() => _unlocked = true);
      return;
    }
    try {
      final available = await AuthBridge.canUseBiometricAuth();
      if (!mounted) return;
      if (!available) {
        setState(() {
          _unlocked = true;
          _checking = false;
          _biometricAvailable = false;
        });
        return;
      }
      final shouldLock = await AuthBridge.shouldRequireBiometricAppLock();
      if (!mounted) return;
      if (!shouldLock) {
        await AuthBridge.markAppUnlockSuccessful();
        if (!mounted) return;
        setState(() {
          _unlocked = true;
          _checking = false;
          _biometricAvailable = true;
          _error = null;
        });
        return;
      }
      setState(() {
        _unlocked = false;
        _checking = false;
        _biometricAvailable = true;
        _error = null;
      });
      unawaited(_authenticateAppLock());
    } catch (e) {
      if (mounted) {
        setState(() {
          _unlocked = true;
          _checking = false;
          _biometricAvailable = false;
        });
      }
    }
  }

  Future<void> _authenticateAppLock() async {
    if (!_biometricAvailable || _checking) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await AuthBridge.authenticateAppLock(
      localizedReason: t(currentLocale.value, 'vault_locked_subtitle'),
    );
    if (!mounted) return;
    setState(() {
      _checking = false;
      _unlocked = ok;
      _error = ok ? null : t(currentLocale.value, 'auth_biometric_failed');
    });
  }

  Future<void> _signInAgain() async {
    try {
      await AuthBridge.signOut();
      DatabaseService.instance.clearLocalStateOnSignOut();
    } catch (_) {}
    try {
      await OAuthSession.instance.signOut();
    } catch (_) {}
    if (!mounted) return;
    final root = context.findAncestorStateOfType<_RootAuthWrapperState>();
    if (root != null && root.mounted) {
      root.clearSession();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  AppUiIcons.lockClosedFilled,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  t(currentLocale.value, 'vault_locked'),
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  t(currentLocale.value, 'vault_locked_subtitle'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                if (_checking)
                  const AppLoading()
                else ...[
                  FilledButton.icon(
                    onPressed: _authenticateAppLock,
                    icon: const Icon(AppUiIcons.fingerprint),
                    label: Text(
                      t(currentLocale.value, 'unlock_with_biometric'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _signInAgain,
                    child: Text(t(currentLocale.value, 'sign_in_again')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}