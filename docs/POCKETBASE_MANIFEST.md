# PocketBase manifest (project law)

## Viktor thread time metadata (2026-10-28)

- `viktor_turns` remains immutable, owner scoped. It gains optional `sent_at_utc`, `message_day`, and `message_timezone` text fields for client-submission context. Legacy rows remain unchanged and use the existing server `created` timestamp when the original profile day is unavailable.
- `viktor_threads` stores user-owned `thread_key`, `title`, server timestamps; all five direct rules enforce `user_id = @request.auth.id`, with a unique `user_id,thread_key` index. Historical `conversation_id=main` remains accessible without migration of existing message rows.
- Local unsent messages are still encrypted and owner scoped; each carries an immutable thread key and time information, falling back to `main` for old encrypted queue formats. No API keys or hidden tool observations go into dialogue history.



This file is the **single source of truth** for how this app talks to **PocketBase**: URL, collection names, auth, **relation fields**, **expand** paths, and **API rule intent** (what the server should enforce). Semantic field names stay aligned with **`docs/DATA_MAP.md`**.

**Code anchors:** `lib/data/pb_config.dart` (`kPocketBaseUrl`, `PbCollections`, `PbAppApiRoutes`, `kPbRecordCategoryExpand`, `kPbPlanTagsExpand`, `kPbRecordTagsExpand`), `lib/data/database_service.dart`, `lib/data/auth_bridge.dart`.

**App-owned HTTP (same host):**

- `POST /api/lifeos/record-handoff/start` accepts a valid new primary activity for the signed-in owner. Atomic placement uses its actual UTC start and the immediate indexed neighbors. If the preceding interval overlaps, its end is set to the new start, including a formerly manual end; a following interval caps the new one and is not modified. The same chronological placement applies to all primary creates, including already-completed offline records and provider imports. A supplied earlier valid end is preserved; a later known start caps a longer end. A replay of a unique owned primary business UUID returns the canonical stored receipt even if an explicit time edit moved the start after the first commit; it does not change this row or any neighbor. Ambiguous identities, non-primary matches and unauthorized records are not acknowledged. Explicit record edits remain separate. No whole-history repair, schema change, or client prompt.
- All owned Records creates, including plain completed/child REST writes, reject a duplicate owner/business UUID within the same database transaction. Concurrent clients receive one accepted row and one conflict, not duplicate intervals; the client may confirm the previously accepted UUID. Native authenticated record create/update validates newly assigned category, source-plan, and parent relations against the owner; an ordinary record update cannot transfer the owner or replace a nonempty stable business UUID. Native PATCH preserves current metadata fields omitted from its body when another write commits before validation. Existing unrelated legacy rows are not repaired or rewritten. Provider-owned revisions share chronological placement and cannot extend through another activity.
- `POST /api/lifeos/record-handoff/stop` is the server-side conditional explicit-stop contract (client rollout requires a separately verified server deployment). Body: exact PocketBase recordId, matching businessId (or legacy exact row ID), captured UTC endTime. Under a transaction and native collection rules, stop an open owned record at its captured end capped by its next chronological start; an already closed interval is unchanged unless the captured end is earlier and current auto-handoff provenance exactly matches the row. Explicit/manual ends are never rewritten by delayed stop retries. A successful response returns the canonical row, including no-op confirmations. No schema change.

- **Final records integrity barrier:** `1797800002_primary_interval_barrier.js` installs owner-scoped partial end/open indexes and SQLite BEFORE INSERT/UPDATE triggers. A primary interval cannot introduce an overlap through any write path; exact touching and zero duration are allowed. A preexisting corrupt row may contract to permit reviewed repair, without expanding its overlap. No automatic history rewrite or schema field changes. Ordinary new starts use the indexed immediate neighbors; no full-history scan.

- `POST /api/ai/parse-task` — optional structured parsing for voice/plan text; implemented behind the reverse proxy. Client calls `DatabaseService.parseTaskViaAiBackend` only (no vendor-specific SDKs).
- `POST /api/viktor/transcribe-yandex` and `POST /api/viktor/transcribe-yandex/status` — authenticated BYOK Yandex SpeechKit v3 async speech start/status. Implemented in `pb_hooks/viktor.transcribe_yandex.pb.js`; requests carry transient WAV base64, Yandex API key, folder ID, and operation ID. Requests have fixed outbound Yandex hosts. Raw audio is never stored; optionally the API key is persisted **encrypted** in the private Viktor vault at explicit user Save. Status polling returns 202 until recognized. Requires Yandex service-account roles for text/STT and appropriate API key scopes. No new PocketBase collections or schema fields.\n- `GET/POST/DELETE /api/viktor/connection` — server-owned, account-scoped BYOK credential vault. `POST` saves or updates a provider connection; `GET` returns **only** non-secret metadata, never API keys; `DELETE` disconnects. Implemented in `pb_hooks/viktor.connection.pb.js` and `viktor_connections` collection. DB's direct CRUD rules are all locked. Credentials encrypted AES-256-GCM with server-only `VIKTOR_VAULT_KEY`; deployed out of git/SQLite at `/etc/lifeos/viktor-vault.env`. Model/STT hooks may decrypt **only** the authenticated owner's provider connection; never return plaintext to devices. Existing transient-key BYOK remains fallback.\n- `POST /api/viktor/records/resize-adjacent` — signed-in owner-only atomic update of two consecutive primary Timeline records. Only shortening the first `end_time` and moving the second `start_time` to the resulting boundary are allowed; original revisions, ownership, adjacency and global overlaps are verified in one PocketBase transaction. The second record's end remains unchanged. The Brain gateway verifies both saved records after commit and never falls back to partial PATCHes. Implemented by `pb_hooks/viktor.record_resize.pb.js` and `lib/data/ai/viktor_atomic_record_gateway.dart`. No schema migration.
- `POST /api/plans/materialize` — signed-in exact-owner recurring occurrence create. Body uses normal plan-create fields plus parent system id and original instance date. One transaction creates the child and adds that date to the parent exception set. Retry is idempotent for the same business UUID; duplicate/legacy competing identities and preexisting skips conflict rather than overwriting data. `POST /api/plans/skip-occurrence` durably suppresses a virtual date; explicit pending-materialization cancellation also deletes the matching child inside that transaction. Both return the confirmed parent; create also returns the exact child. Implemented in `pb_hooks/plans.materialize.pb.js`. No client fallback to independent writes. Deploy routes before relying on remote completion; old installed clients retain their prior protocol.
- `POST /api/viktor/schedule/commit` — signed-in owner-only atomic scheduling endpoint. Every existing plan is revalidated inside one PocketBase transaction for ownership, original version, protected recurrence and interval conflicts. No partial writes or per-plan fallback. Implemented by `pb_hooks/viktor.schedule_commit.pb.js`, consumed by Brain `ViktorAtomicBulkGateway` with post-commit verification.
- `POST /api/viktor/propose` — PocketBase hook `pb_hooks/viktor.propose.pb.js`: authenticated, server-verified `profiles.tier=pro` request for strictly structured, vendor-neutral action proposals. `mode=byok` accepts a transient user API key per request; provider/model are allowlisted (OpenAI, Gemini, Groq, OpenRouter), provider URLs are never user supplied. This endpoint does **not** execute database writes or save API keys. Hosted mode requires server-side metering enablement and remains disabled by default. Flutter uses `ViktorGateway`; only the Brain-owned `ViktorExecutor` may execute validated proposals after previews and fresh ownership checks.
- `POST /api/ai/transcribe-command` — authenticated audio transcription. `command_mode: true` serves Desktop Voice; `command_mode: false` serves freeform Notes audio and returns `raw_transcript` or `transcript`. Audio remains stored/playable if transcription fails.
- `POST /api/auth/request-password-reset` — safe password-reset lookup/send route implemented in `pb_hooks/auth.request_password_reset.pb.js`. Body: `{ "email": "..." }`. Valid requests return one neutral accepted response regardless of account existence or SMTP outcome; legacy booleans remain constant for older clients. SMTP errors are server-only diagnostics. The route must never return profile ids, user ids, or private fields.
- `GET /api/sleep-sync/status`, `POST /api/sleep-sync/xiaomi/connect`, `POST /api/sleep-sync/run`, `POST /api/sleep-sync/settings`, `DELETE /api/sleep-sync/connection` — authenticated server-owned sleep integration. **Xiaomi Cloud is the primary production source**; Google Health is stale-data recovery only. Governing behavior: `docs/SERVER_SLEEP_SYNC_DEPLOY.md`.

---

## 1. Instance

- **Base URL:** no trailing slash; see `kPocketBaseUrl` in `pb_config.dart`.
- **Transport:** PocketBase REST via the official Dart SDK (`pocketbase` package).

---

## 2. Auth & identification

- **`profiles`** is the **Auth** collection. The authenticated user’s primary key is the **15-char** system **`id`** on that auth record.
- **Child collections** (`records`, `categories`, `plans`, `tags`, `paths`, `path_revisions`, …) store **`user_id` as a Relation** to **`profiles.id`** (same 15-char value), not arbitrary UUIDs in new rows.
- **Client source of truth for mutating `user_id`:** on every **POST/PATCH** for owned rows, the Brain sets **`user_id`** from **`pb.authStore.record.id`** (SDK 0.21+: alias of deprecated `model.id`). Session invalid → no writes; **401/403** must surface in UI (snackbar), not “silent null”.
- **Legacy:** Text field **`profiles.user_id`** (UUID) may still exist for historical NocoDB mapping; filters may OR legacy and auth id — see `DatabaseService` — but **new writes** target the **relation id**.

---

## 3. Relational data model (app architecture)

| Collection | Relation | Target | Role | App usage |
| :--- | :--- | :--- | :--- | :--- |
| **viktor_turns** | `user_id` | `profiles.id` | **Owner** | Immutable, per-message chat history. Only the authenticated owner may list/view/create/delete; updates forbidden. No provider keys. |
| **records** | `user_id` | `profiles.id` | **Owner** | Mandatory on create; must equal current auth id for rules. |
| **records** | `category_id` / `category_link` | `categories.id` | **Category** | Both relation fields; payload uses **15-char** `categories.id` in **each** (never business slug). Expand `category_link` for UI. |
| **records** | `source_plan_id` | `plans.id` | **Plan vs fact** | Optional. **Many records** may point to **one plan** (iterations). Omit/clear (`null`) for legacy or unlinked rows. |
| **records** | `tags_link` (optional) | `tags` | Tags | Expand `tags_link` when present; string **`tags`** may still hold CSV. |
| **plans** | `user_id` | `profiles.id` | **Owner** | Plan rows are tenant-scoped the same way as records. |
| **plans** | `tags_link` | `tags` | Tags | Expand per `kPbPlanTagsExpand`. |
| **categories** | `user_id` | `profiles.id` | **Owner** | Same ownership pattern. |
| **paths** | `user_id` | `profiles.id` | **Owner** | Stable Path/project identity + category relation + single `active_revision_link` execution relation. |
| **path_revisions** | `user_id` | `profiles.id` | **Owner** | Append-only Path snapshots; project linkage by stable `path_id`. |
| **sleep_sync_connections** | `user_id` | `profiles.id` | **Owner (server-only)** | Closed connection/sync state. Active provider is `xiaomi`; legacy `google_fit` / `google_health` rows may exist for migration/recovery. Clients use `/api/sleep-sync/*`, never direct collection access. |
| **calendar_integrations** | `user_id` | `profiles.id` | **Owner (server-only)** | Closed Microsoft/Google calendar connection state; clients use `/api/calendar-integrations/*`. |

**Cross-rule intent:** A **record** is always owned via **`records.user_id`**. If **`source_plan_id`** is set, the linked **plan must belong to the same user** so analytics and security stay consistent (enforce in PocketBase rules or hooks).

---

## 4. Collections (minimal schemas)

### 4.0 `viktor_connections` (server-only BYOK vault)

- `user_id` — required relation to `profiles.id`; unique together with `provider`.
- `provider` — select: yandex, gigachat, openai, groq, gemini, openrouter.
- `model` — non-secret model ID; `payload_enc` — AES-256-GCM encrypted JSON holding the API key, optional speech-provider API key, Yandex folder ID, GigaChat scope and speech-provider selection.
- All five direct API rules are `null` (superuser only). Only authenticated `/api/viktor/connection` routes may create/read/delete via server-side owner checks.
- Encryption master key: `VIKTOR_VAULT_KEY`, exactly 32 ASCII characters, generated only once on production server, persisted outside repo/DB/backups. If missing, routes fail closed; never store plaintext as a fallback. Keep stable across redeploys and back up separately.
- GET only returns provider, model, folder ID, speech-provider name and whether its key is saved — **never** plaintext BYOK secrets or ciphertext. Model and STT proxy requests use server-held secrets when the client has none. No secrets in URLs or logs.

### 4.1 `profiles` (auth)

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | **15-char primary key** for Auth; value used as **`user_id`** target on child relations. |
| `email` | email | Auth identity. |
| `user_id` | text | Legacy UUID on profile row (optional/historical). |
| `is_admin` | bool | Admin-only app flag; default false; used to gate internal tools such as Component Lab. Managed manually in PocketBase Admin UI and read-only in client UI. |
| `tag_display_mode` | text or select | App: **`text_chip`**, **`chip`**, **`dot`**, **`icon`**, **`icon_circle`**. |

Password reset is app-owned through `POST /api/auth/request-password-reset`; do not make `profiles` publicly listable/searchable just so Flutter can check whether an email exists. Deploy `pb_hooks/auth.request_password_reset.pb.js` next to the PocketBase executable and configure SMTP + password reset template/action URL in PocketBase Admin.

### 4.2 `categories`

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | **15-char**; used in record payloads. |
| `user_id` | relation | → `profiles.id`. |
| `category_id` | text | Business slug / UUID (`life`, …). |
| `name`, `normalized_id` | text | Display / search. |
| `icon_key`, `icon_filled` | text, bool | Stable semantic artwork and fill; old icon_code_point retained. |
| `icon_revision`, `icon_operation_id` | integer, text | Server-managed monotonic revision and idempotent operation identifier. |

`POST /api/lifeos/category-icon/{id}` requires the exact owner. It atomically applies an explicit mutation only at the observed revision (or its own pending ancestor); stale conflicts return the authoritative icon and are archived locally before queue acknowledgement. Legacy local choices may initialize only revision 0 with an empty key. Normal category REST writes remain compatible and cannot overwrite these protected fields.
| `default_plan_time` | text | Optional `HH:mm` 24-hour default start time for new scheduled plans in this category; empty = inherit nearest parent / no default. |
| `default_plan_timezone` | text | Independent category planning clock. IANA id = fixed; empty/null = inherit (profile at root); `profile` = explicitly use profile instead of inherited fixed zone. Applies to default hours and unqualified explicit text/voice times. |

### 4.3 `plans`

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | **15-char**; **only** this id may appear in **`records.source_plan_id`** and in REST URLs for plans. |
| `user_id` | relation | → `profiles.id`. |
| `plan_id` | text | Business UUID / metadata; **not** a REST path segment. |
| `title`, `is_done`, `order`, times, `checklist`, `notes_delta`, `notes_plain`, `tags` | — | See **`docs/DATA_MAP.md`**. |
| `initial_date_key` | text | Wall day `YYYY-MM-DD` of original plan commitment; **does not change** when the task is postponed to a future day. |
| `is_postponed` | bool | `true` when the scheduled wall day is after `initial_date_key` (bulk/single move ahead). |
| `rrule` | text | RFC 5545 recurrence rule for a stored series template. Empty/null = non-recurring. |
| `exception_dates` | json | `YYYY-MM-DD` dates suppressed from normal JIT series expansion. Default `[]`. |
| `parent_plan_id` | relation | Optional self-relation → `plans.id`. For a materialized recurring occurrence, points to its recurrence series row. |
| `recurrence_instance_date_key` | text | Optional `YYYY-MM-DD` original occurrence date for a materialized recurrence exception. Used with `parent_plan_id` for dedupe and future-series reparenting. |
| `reminder_offset` | number | Optional minutes before plan start for the reminder. |
| `tags_link` | relation(s) | Expand: `kPbPlanTagsExpand`. |

### 4.4 `records` (timeline)

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`user_id`** | relation | → **`profiles.id`** (**15-char**). **Create/Update rules:** must match `@request.auth.id` for standard tenants. |
| **`category_id`** | relation | → `categories.id` (15-char in API body). **Not** the business slug. |
| **`category_link`** | relation | → `categories.id` (same 15-char id as `category_id`). Required for **`expand: category_link`** (see `kPbRecordCategoryExpand`). |
| **`source_plan_id`** | relation | Optional → **`plans.id`**. Set only when linking “fact” to an owned plan; **clear** with `null` on unlink. |
| `status` | select | `running` / `stopped` / `completed` (app contract). |
| `start_time`, `end_time` | date | ISO strings; timeline buckets use **wall-clock** (see DATA_MAP). |
| `record_id` | text | Business UUID (passive); never used as REST path **id**. |
| `note` | text | Plain/search projection of the record note; legacy flat notes remain readable. |
| `notes_delta` | json | Canonical LIFE OS Notes block document. Record and Plan edit sheets reuse the same production Notes editor; the client also maintains the plain projection. |
| `checklist` | json | Existing dedicated record checklist, separate from Notes block content. |
| `tags_link` | relation(s) | Optional expand `kPbRecordTagsExpand`. |
| `sleep_source` | text | Imported sleep provider marker. Current primary value: `xiaomi`; legacy values may exist for historical/recovery rows. |
| `sleep_external_id` | text | Provider sleep identity used for exact-idempotent imports; Xiaomi revised-night overlap dedupe is additionally required because boundaries may change. |
| `external_source` / `external_id` / `external_kind` | text | Generic imported-record provenance used by current Xiaomi sleep rows (`xiaomi`, provider interval id, `sleep`). |

### 4.5 `tags` (if used)

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | 15-char. |
| `user_id` | relation | → `profiles.id`. |
| `default_plan_duration_minutes` | number | Optional minutes for auto-scheduled plan blocks when this tag is on the task. PB may return `10.0` (double); client accepts `num` / `int` / `double`. |


### 4.6 `paths`

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | PocketBase row id. |
| `user_id` | relation | → `profiles.id`; tenant owner. |
| `path_id` | text | Stable business identity; unique per owner. |
| `category_link` | relation | → `categories.id`; stable server relation; one Path per owner/category. |
| **`active_revision_link`** | relation | → `path_revisions.id`; **only executable revision relation**. API rules require the referenced revision to have the same owner and `path_id`. |
| `archived` | bool | Archived Paths are excluded from normal repository reads. |

### 4.7 `path_revisions`

| Field | Type | Notes |
| :--- | :--- | :--- |
| **`id`** | **system** | PocketBase row id. |
| `user_id` | relation | → `profiles.id`; tenant owner. |
| `path_id` | text | Parent Path business id. |
| `revision_id` | text | Immutable business revision id; unique within owner/path. |
| `version` | integer | Monotonic revision number per Path. |
| `lifecycle` | select | `draft` / `reviewed` / `published`; publication alone does not execute it — `paths.active_revision_link` does. |
| `goal` | text | Revision goal/end state. |
| `content` | JSON | Ordered `stages[]`, each with completion criteria and executable `actions[]`. |
| `source` | select | `manual` / `migration` / `ai` / `system`. |
| `parent_revision_id` | text | Previous revision business id when applicable. |

**Immutability:** client API has neither update nor delete rules for `path_revisions`. Edit = create next revision, then switch `paths.active_revision_link`. If pointer update fails, the unreferenced revision remains immutable audit history and is non-executable.


### 4.8 `sleep_sync_connections` (server-owned)

Originally created by `pb_migrations/1785390000_server_sleep_sync.js`; later sleep migrations extend provider/state fields for Google Health history and Xiaomi Cloud. Direct client collection rules are closed; authenticated Flutter uses the app-owned `/api/sleep-sync/*` routes.

| Field | Type | Notes |
| :--- | :--- | :--- |
| `user_id` | relation | → `profiles.id`; cascade delete. |
| `provider` | select | Current schema includes `xiaomi` plus legacy/recovery Google providers. **Xiaomi is the active primary production provider.** Unique together with owner. |
| `enabled` | bool | Background sync enabled. Xiaomi remains enabled while active; legacy Google rows are disabled except temporary recovery execution. |
| `daily_sync_minutes` | integer | Legacy/configured minute of day. It **must not gate missing-current-day Xiaomi sync**; missing-day checks run every 15 minutes regardless of this value. |
| `status` | select | `disconnected` / `connecting` / `connected` / `syncing` / `error`. |
| `refresh_token_enc`, `access_token_enc` | text | Legacy Google OAuth credentials; server-only. Xiaomi credentials are stored server-side by the Xiaomi runtime and never exposed to clients. |
| `access_token_expires_at` | date | OAuth token expiry where applicable. |
| `oauth_state`, `oauth_state_expires_at` | text/date | Authorization handshake state. |
| `last_sync_at`, `last_sync_local_day` | date/text | Last completed server sync / local-day marker. |
| `last_session_count`, `last_imported_count` | integer | Last sync diagnostics. |
| `last_error` | text | Bounded server diagnostic. |

The base migration adds `records.sleep_source` and `records.sleep_external_id` plus a partial unique owner/source/external-id index for exact-idempotent imported sleep. Xiaomi can revise bedtime/wake boundaries and therefore change an interval-derived external id; server overlap dedupe in `pb_hooks/sleep_sync.pb.js` is additionally required. See `docs/SERVER_SLEEP_SYNC_DEPLOY.md` for the complete scheduling, endpoint, dedupe, and fallback contract.

### 4.9 `calendar_integrations` (server-owned)

Created by `pb_migrations/1785960000_calendar_integrations.js`. Direct client collection rules are closed; authenticated Flutter uses `/api/calendar-integrations/*` routes.

| Field | Type | Notes |
| :--- | :--- | :--- |
| `user_id` | relation | → `profiles.id`; cascade delete. |
| `provider` | select | `microsoft` / `google`; unique together with owner. |
| `account_id`, `account_label` | text | Provider account identity/display label. |
| `enabled` | bool | Integration enabled. |
| `status` | select | `disconnected` / `connecting` / `connected` / `syncing` / `error`. |
| `calendars_json` | JSON | Selected calendars and per-calendar settings/fallbacks. |
| `sync_past_days`, `sync_future_days` | integer | Bounded server sync window. |
| `refresh_token_enc`, `access_token_enc` | text | Server-encrypted OAuth credentials. |
| `access_token_expires_at` | date | OAuth token expiry. |
| `oauth_state`, `oauth_state_expires_at` | text/date | OAuth handshake state. |
| `last_sync_at` | date | Last completed provider sync. |
| `last_error` | text | Bounded server diagnostic. |

The migration also adds the `plans.external_*` fields documented in `docs/CALENDAR_INTEGRATIONS.md` and a partial unique provider-occurrence index.

---

## 5. API rules (server contract)

PocketBase Admin should enforce **multi-tenant isolation** and **plan integrity**. Exact syntax depends on PB version; patterns below describe **required intent**.

### 5.1 Global

- **Authenticated-only** mutations: **Create / Update / Delete** on `records`, `plans`, `categories`, `tags`, `paths`, `path_revisions` require **`@request.auth.id != ""`** (or stricter).
- **List / View** on those collections: restrict rows to the current user (e.g. **`user_id = @request.auth.id`** on the row’s relation).
- **Path revisions:** client update is forbidden; revision snapshots are append-only. Only the `paths.active_revision_link` relation activates a revision.

### 5.2 `records`

- **Owner column:** Every create/update must keep **`user_id = @request.auth.id`** (for single-profile auth; adjust if you use team rules).
- **`source_plan_id`:** When present, the referenced plan must be readable/owned by the same user. Recommended approaches:
  - **Rule:** Allow `source_plan_id` only if empty **or** the linked **`plans.user_id`** equals **`@request.auth.id`** (implement via PB rule subquery / `~` filter on relation, or a **collection hook** that rejects mismatches), **or**
  - **Hook:** On create/update, verify plan ownership server-side.
- **Reject** cross-tenant links with **403**; the app treats **401/ 403** on record create/update as user-visible errors.

### 5.3 `plans`

- **Create / Update / Delete:** **`plans.user_id = @request.auth.id`** (same isolation as records).

### 5.4 `paths` / `path_revisions`

- `user_id` must equal `@request.auth.id` on create and remain unchanged; `path_id` and `category_link` are immutable after Path creation.
- `path_revisions` are append-only through the client API: update and delete are both closed.
- `paths.active_revision_link` is the sole active gate and may relate only to a `published` revision with the same owner and `path_id`; draft/review rows cannot be activated.
- Owner + `path_id` and owner + category are unique for `paths`; owner + path + revision/version are unique for revisions.

---

## 6. Client (Brain) obligations

- **Never** send legacy UUIDs as **`source_plan_id`** or **`user_id`** relation targets; only **15-char** PocketBase ids from cache or known-good fields.
- **POST `records`:** Body always includes **`user_id`** from **`authStore.record.id`**; optional **`source_plan_id`** when starting from a plan or after user confirmation / manual dropdown.
- **PATCH `records`:** Optional **`source_plan_id`** updates only when the user changes link; **`null`** clears the relation.
- **Errors:** **401** (session) and **403** (forbidden / wrong plan owner) → snackbar + log; no silent failure.
- **Sleep:** Flutter never owns the recurring Xiaomi scheduler. It may request status/manual run and refresh local records, but server correctness must continue with all clients closed.


### 6.1 PocketBase migrations

Versioned server schema/data migrations live in **`pb_migrations/`** and are part of the release contract. Apply them before deploying a client that depends on the new schema. `1787076000_durable_paths.js` creates `paths` / `path_revisions` and imports existing `LIFEOS_PATH::V2` roots deterministically without mutating the source rows. Sleep schema evolution includes the base server sleep migration and subsequent provider/recovery/Xiaomi migrations; do not infer the current sleep schema from the oldest migration alone.

---

## 7. UI & performance laws

- **Anti-blink:** A full `fetchRecords()` **fan-out** right after every small create/patch is **discouraged**; prefer atomic cache merge from the response (see `DatabaseService`).
- **Event-based debugging:** Logs on user actions (Start / Stop / Error); background loops stay quiet (project anti-spam rules).
- **Relation translation:** Resolve category **business slugs** (`categories.category_id`) to **15-char `categories.id`** before POST/PATCH on **records** (`category_id` **and** `category_link`) to avoid **400** (`validation_missing_rel_records`).

---

## 8. Cross-references

| Document | Role |
| :--- | :--- |
| **`docs/DATA_MAP.md`** | Field names, business keys, operational laws. |
| **`ARCHITECTURE.md`** | Brain / gate / data flow. |
| **`docs/SERVER_SLEEP_SYNC_DEPLOY.md`** | Canonical Xiaomi Cloud sleep pipeline, endpoint family, cadence, dedupe, fallback, and production verification. |

## People collections (2026-09-03)

Collections: `people`, `people_circles`, `people_source_contacts`, `people_integrations`.

- User-facing People collections are owner-scoped to `profiles.id`; `people_integrations` is server-only.
- External sync writes the hidden source index and never auto-creates visible People.
- Device contacts are imported only after explicit user action and OS permission.
- Google Contacts/Microsoft/VK/Facebook use server-owned integration routes under `/api/people-integrations/`.
- Telegram supports explicit export import; no fake bot/OAuth contact sync is presented.

### Viktor real audio STT (2026-10-20)

`POST /api/viktor/transcribe` in `pb_hooks/viktor.transcribe.pb.js` is an authenticated, no-storage BYOK WAV transcription route. Only OpenAI (gpt-4o-mini-transcribe), Groq (whisper-large-v3-turbo), and Gemini (gemini-2.5-flash audio input) are permitted, with fixed service URLs, user-supplied transient provider keys and a 60-second 16kHz mono PCM WAV limit. OpenRouter users choose a separate speech provider/key within Viktor settings. The server responds with the recognized text only. No server-funded AI, no persisted recordings or API keys; the voice input does not rely on the browser SpeechRecognition API. Tests: `test/viktor_audio_transcribe_hook_test.cjs` run in PocketBase validate workflow.


## Viktor Russian providers + two-card swap proposals (candidate, 2026-10-20)

`pb_hooks/viktor.propose.pb.js` recognizes BYOK providers `gigachat` and `yandex`, in addition to existing providers. Sber authorization keys are exchanged at a fixed OAuth endpoint with an allowlisted account scope; Yandex uses fixed AI Studio OpenAI-compatible endpoint and a user folder ID in `OpenAI-Project`. No provider-defined network URL, database write, or credential persistence. The proposal allowlist adds `swap_plan_positions {first_plan_id,second_plan_id,wall_day}`. All execution remains in the signed-in Flutter Brain; the model never edits PocketBase. See `docs/VIKTOR_RUSSIAN_AI_AND_SWAPS.md`.

### Shared notes

Migration `1798100000_shared_notes.js` adds the private SQLite capability
registry `lifeos_shared_notes` (not an API collection). Authenticated owner-only
`GET/POST /api/lifeos/notes/share/{id}` manage access to a single existing
text/checklist note. Public `GET /api/lifeos/shared-note/{key}` supplies an
escaped Open Graph preview and redirects to the canonical Web editor. The `/data` endpoint reads the
same note; write operations additionally require a separately generated
edit capability. The original owner-scoped plans collection stays private.

The capability-scoped GET/POST `/document` endpoint exposes only note title and shareable block data, omits owner metadata and validates the edit capability in the request body. Access validation and atomic title/document save preserve raw unchanged block fields, other guest and owner edits, and private metadata; stale conflicts return 409. No new collection or broad authentication.

The shared-note `POST /data` capability also accepts structural operations `insert`, `move`, and `group`. They compare the full ordered ID snapshot inside the write transaction, preserve original block objects, enforce unique IDs and the existing 300-block/size limits, and add only allowed standard text block types (with heading level 1–3). Grouping creates standard level-2 headings. Exact retries are no-ops; stale order returns 409. No new collection or permission is introduced.

On Android, a health probe or bulk catalog read with no HTTP response opens
only the read cooldown. The durable Records, Plans/Notes and known-category
write paths honor confirmed server/network cooldown and authorization but
must not wait for unrelated read cooldowns. Foreground plan/category writes
start independently while record handoff keeps its existing ordering. An acknowledged plan create does not wait
for passive tag hydration. Full plans expansion retries are restricted to
explicit validation errors, never transport failures or throttling.

A no-response optional health probe paces only the next health probe, not authenticated reads or writes on Android or Web. Actual bulk read failures pace reads and schedule an owner-scoped retry after an active snapshot finishes. Confirmed HTTP statuses retain network cooldown. Foreground authorization has a bounded 12-second deadline, does not authorize stale/foreign sessions, and a no-response refresh does not block already authorized outgoing writes. A later Web journal read failure re-enters existing read-only recovery, displaying verified server rows without discarding durable mutations.
