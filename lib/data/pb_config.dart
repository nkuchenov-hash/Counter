/// PocketBase backend — collection names and shared config.
library;

import 'package:counter/core/constants.dart';
import 'package:flutter/foundation.dart';

/// Canonical restored production PocketBase. Web and native release builds
/// must authenticate against the same instance and the same profiles data.
const String kPocketBaseProductionUrl = 'https://137-22-146-109.sslip.io';

/// Compatibility alias for callers that previously used the web-only address.
/// Never diverge the native and web production origins.
const String kPocketBaseRecoveredWebUrl = kPocketBaseProductionUrl;

String _pocketBaseUrlForWeb() {
  final host = Uri.base.host;
  final isLocalHost =
      host.isEmpty || host == 'localhost' || host == '127.0.0.1';
  if (isLocalHost) {
    return 'http://localhost:8090';
  }
  return kPocketBaseRecoveredWebUrl;
}

/// Resolves the PocketBase base URL (no trailing slash) for the current platform and build mode.
String resolvePocketBaseUrl() {
  if (kIsWeb) {
    return _pocketBaseUrlForWeb();
  }
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      kDebugMode) {
    return 'http://10.0.2.2:8090';
  }
  return kPocketBaseProductionUrl;
}

/// Effective API root — use this everywhere instead of a hard-coded host.
String get kPocketBaseUrl => resolvePocketBaseUrl();

/// Only an explicit authentication rejection invalidates the locally valid
/// session. Rate limiting, timeout, forbidden routes and server errors do not.
bool isPocketBaseSessionRejected(int statusCode) => statusCode == 401;

/// Non-collection HTTP routes served by the same app backend (reverse proxy / edge).
/// Client code must stay **vendor-neutral** — no LLM provider names in Flutter.
abstract class PbAppApiRoutes {
  static const String planMaterialize = '/api/plans/materialize';
  static const String planSkipOccurrence = '/api/plans/skip-occurrence';

  /// Owner-scoped, revision-checked stable category icon mutation.
  static String categoryIcon(String rowId) =>
      '/api/lifeos/category-icon/${Uri.encodeComponent(rowId)}';

  /// POST: natural-language task utterance → structured hints (title, optional clock).
  /// Body and schema are defined server-side; see POCKETBASE_MANIFEST / deployment docs.
  static const String aiParseTask = '/api/ai/parse-task';

  /// POST: command-mode WAV transcription with glossary context (server-side provider).
  static const String aiTranscribeCommand = '/api/ai/transcribe-command';

  /// POST: safe password-reset lookup/send route.
  /// Body: `{ "email": "..." }`; response never exposes profile data.
  static const String authRequestPasswordReset =
      '/api/auth/request-password-reset';

  /// Authenticated cloud sleep-sync routes served by PocketBase hooks.
  static const String sleepSyncStatus = '/api/sleep-sync/status';
  static const String sleepSyncXiaomiConnect =
      '/api/sleep-sync/xiaomi/connect';
  // Legacy endpoint retained for existing installed clients.
  static const String sleepSyncGoogleFitConnect =
      '/api/sleep-sync/google-fit/connect';
  static const String sleepSyncSettings = '/api/sleep-sync/settings';
  static const String sleepSyncRun = '/api/sleep-sync/run';
  static const String sleepSyncConnection = '/api/sleep-sync/connection';

  /// Server-owned read-only calendar integrations.
  static const String calendarIntegrationsStatus =
      '/api/calendar-integrations/status';
  static const String calendarIntegrationsSettings =
      '/api/calendar-integrations/settings';

  static String calendarIntegrationConnect(String provider) =>
      '/api/calendar-integrations/$provider/connect';

  static String calendarIntegrationSync(String provider) =>
      '/api/calendar-integrations/$provider/sync';

  static String calendarIntegrationConnection(String provider) =>
      '/api/calendar-integrations/$provider';

  /// People cloud source integrations. Device contacts and Telegram export are
  /// intentionally client-owned and do not use these routes.
  static const String peopleIntegrationsStatus =
      '/api/people-integrations/status';

  static String peopleIntegrationConnect(String provider) =>
      '/api/people-integrations/$provider/connect';

  static String peopleIntegrationSync(String provider) =>
      '/api/people-integrations/$provider/sync';

  static String peopleIntegrationConnection(String provider) =>
      '/api/people-integrations/$provider';
}

/// PocketBase collection names (Admin → Collections). Must match server.
abstract class PbCollections {
  static const String profiles = TableNames.profiles;
  static const String records = TableNames.records;
  static const String categories = TableNames.categories;
  static const String plans = TableNames.plans;
  static const String tags = 'tags';
  static const String paths = 'paths';
  static const String pathRevisions = 'path_revisions';
  static const String sleepSyncConnections = 'sleep_sync_connections';
  static const String calendarIntegrations = 'calendar_integrations';
  static const String people = 'people';
  static const String peopleCircles = 'people_circles';
  static const String peopleSourceContacts = 'people_source_contacts';
  static const String peopleIntegrations = 'people_integrations';
}

/// PocketBase Admin → OAuth2 provider **names** must match these strings exactly.
abstract class PbOauthProviderNames {
  static const String google = 'google';
  static const String apple = 'apple';
  static const String yandex = 'yandex';
}

/// `records` → `categories` relation field (Timeline expand).
const String kPbRecordCategoryExpand = 'category_link';

/// `plans` → `tags` M2M (`database_service` `expand: tags_link`).
const String kPbPlanTagsExpand = 'tags_link';

/// `records` → `tags` M2M (optional; manifest also allows comma-separated `tags` text).
const String kPbRecordTagsExpand = 'tags_link';
