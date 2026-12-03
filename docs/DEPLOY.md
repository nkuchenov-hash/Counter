# Deploy (GitHub Pages)

Run release commands from the **git repository root** (the directory containing `pubspec.yaml` and `.github/workflows/`).

## Commands

| Shell | Command |
| :--- | :--- |
| **PowerShell (normal)** | `.\update.ps1` |
| PowerShell (direct) | `.\scripts\manual\td.ps1` |
| macOS / Linux / Git Bash | `./scripts/manual/td` |

`update.ps1` is a one-line wrapper that calls `scripts/manual/td.ps1`.

First time on Unix, if needed: `chmod +x scripts/manual/td`

## What it does

1. Ensures `lib/core/env/env.dart` exists (copies from `env.dart.example` if missing; file is gitignored).
2. `flutter analyze --no-fatal-infos --no-fatal-warnings` (errors still block; infos/warnings do not)
3. `flutter build web --release --base-href="/Counter/" --no-tree-shake-icons --no-wasm-dry-run` (local sanity check; not committed)
4. If the working tree has changes: `git add -A` and commit `Deploy: <timestamp>`
5. `git push` to the current branch (usually `main`)

## What deploys the live site

A push to `main` starts [`.github/workflows/deploy-pocketbase.yml`](../.github/workflows/deploy-pocketbase.yml) first. That workflow validates the architecture/schema/deployment contracts and either deploys changed PocketBase hooks/migrations or completes as a validated no-op. Only after that workflow succeeds does [`.github/workflows/deploy.yml`](../.github/workflows/deploy.yml) run via `workflow_run` for the **same validated `head_sha`**.

The Web workflow then:

- checks out `github.event.workflow_run.head_sha` rather than an arbitrary newer `main`;
- runs `flutter build web --release --base-href="/Counter/" --no-tree-shake-icons`;
- uses [JamesIves/github-pages-deploy-action](https://github.com/JamesIves/github-pages-deploy-action) to publish `build/web` to the **`gh-pages`** branch.

This ordering is deliberate: a schema-dependent Web client must never become live before the matching PocketBase migration/hook release is validated and applied. UI-only pushes are not forced through SSH deployment; the PocketBase workflow detects no server-bundle change and acts as a validation-only gate.

**Live URL:** https://nkuchenov-hash.github.io/Counter/

**Publication evidence:** the live `/Counter/lifeos-build.txt` must identify the validated revision (or an explicitly permitted documentation-only descendant). A successful pull-request build or merge alone is not proof of production publication.

The deploy scripts do **not** push to `gh-pages` directly; Actions owns that step.

## Architecture Guard (structure CI)

Executable policy sources live under `scripts/audit/`; workflow YAML invokes them rather than duplicating their rules.

| Trigger | Workflow | What runs |
| :--- | :--- | :--- |
| Pull request targeting `main`, push to `main`, or manual guard run | [`.github/workflows/architecture-guard.yml`](../.github/workflows/architecture-guard.yml) (`Architecture Guard` / `strict-structure`) | Strict architecture guard, structure-growth ratchet, documentation parity, repository hygiene, PocketBase schema/deployment contracts, PocketBase JS syntax, whitespace check |
| Push to `main` | [`.github/workflows/deploy-pocketbase.yml`](../.github/workflows/deploy-pocketbase.yml) | Revalidates release-critical contracts, deploys server bundle only when changed, then completes the Web release gate |
| Successful PocketBase workflow from a `main` push | [`.github/workflows/deploy.yml`](../.github/workflows/deploy.yml) | Checks out the exact validated `head_sha`, builds Web, publishes `gh-pages` |
| Manual Windows installer | [`.github/workflows/windows-desktop-build.yml`](../.github/workflows/windows-desktop-build.yml) | Windows build/release checks before packaging |

Making `Architecture Guard / strict-structure` a **required** branch-protection check is a repository settings step (not configured by the workflow file alone). The release chain still reruns critical validation before production publication, so deployment correctness does not rely solely on branch protection.

## Why `--no-tree-shake-icons`

Category icons use dynamic `IconData` from stored `icon_code_point` values. Until the [fixed icon registry](ROADMAP.md#v6-tooling-cleanup--technical-debt) task is done (see `docs/ROADMAP.md` V6), web builds must keep this flag.

## Prerequisites

- Flutter stable on `PATH`
- Git remote `origin` → `https://github.com/nkuchenov-hash/Counter.git`
- Permission to push to `main`

## Browser extension (Chrome / Edge / Chromium browsers)

The unpacked Manifest V3 LIFE OS companion lives in `browser_extension/`.

Install for development/testing:

1. Open the browser extensions page (`chrome://extensions`, `edge://extensions`, or the Chromium equivalent).
2. Enable **Developer mode**.
3. Choose **Load unpacked** and select the `browser_extension/` folder (the folder that contains `manifest.json`).
4. Pin **LIFE OS** if desired.
5. `Alt+Shift+L` opens the companion popup.

The popup shows the **current active record with a live elapsed timer**, can **start a new running record**, can **stop the active record**, and has a one-click **Open LIFE OS** action. Context-menu actions may start the selected text or current page title as a record.

The extension does **not** authenticate to PocketBase and never writes PocketBase directly. It uses the already authenticated LIFE OS web origin as a bridge. If no app tab is open, an inactive temporary LIFE OS tab may be created to execute the Brain command; the bridge waits for the canonical result before closing.

The production web origin used by the extension is `https://nkuchenov-hash.github.io/Counter/`. If the canonical web origin changes, update `browser_extension/manifest.json` and `browser_extension/service_worker.js` together.

## Auth Flow And PocketBase Admin Setup

The app uses the PocketBase `profiles` auth collection as the only server login source. Startup follows one gate:

1. Initialize PocketBase and restore the SDK auth store.
2. If there is no valid PocketBase auth token/record, show `AuthView`.
3. If a token exists, load the current `profiles` auth row and then run the shared post-auth bootstrap (`loadInitialData`, realtime re-arm, pending-sync resume/flush).
4. If profile verification returns 401/403/404/422, clear unsafe local auth state, pause auth-blocked sync, and show login/session repair.
5. If PocketBase is temporarily unreachable but a prior valid session exists, the app may enter offline mode with cached state and the existing sync/offline banner.
6. If any in-app record/plan mutation receives 401/403, the mutation stays queued with `paused_auth`, pending sync is paused, and `RootAuthWrapper` routes to `AuthView`. A successful login returns through the same post-auth bootstrap and resumes pending sync.

PocketBase Admin requirements for production:

- `profiles` is an Auth collection with identity/password enabled.
- Google OAuth provider is enabled on `profiles`; Client ID and Client Secret are configured in PocketBase Admin.
- Yandex OAuth provider is enabled on `profiles`; Client ID and Client Secret are configured in PocketBase Admin.
- The Flutter auth screen discovers configured OAuth providers from PocketBase via `profiles.listAuthMethods()` and only renders Google/Yandex buttons when those provider names are returned by the server.
- Do not put OAuth secrets in Flutter code.
- OAuth redirect URL is the PocketBase redirect endpoint:
  - Production: `https://217-114-0-201.sslip.io/api/oauth2-redirect`
  - Local PocketBase: `http://127.0.0.1:8090/api/oauth2-redirect`
- The deployed web origin must be allowed wherever the OAuth provider requires app origins: `https://nkuchenov-hash.github.io/Counter/`.
- Android no longer declares Supabase-era callback schemes (`io.supabase.flutter://login-callback` or `mycounter://auth`). The current PocketBase Dart SDK all-in-one OAuth flow uses the PocketBase `/api/oauth2-redirect` endpoint; no app-owned Android deep link is active yet.
- Real-device Android Google/Yandex OAuth still must be verified after provider admin setup is complete. If the all-in-one flow cannot survive Android browser/app lifecycle behavior, add a deliberate `authWithOAuth2Code` exchange with a new app-owned redirect scheme instead of reusing Supabase callbacks.
- Deploy `pb_hooks/auth.request_password_reset.pb.js` to the production PocketBase `pb_hooks/` directory and reload/restart PocketBase. Flutter calls `POST /api/auth/request-password-reset` so the server can check `profiles.email` without exposing broad public profile search rules.
- The reset route returns a neutral acceptance response regardless of account existence, and never profile data. Legacy boolean keys are constant compatibility fields. Flutter falls back to PocketBase's native `profiles.requestPasswordReset(email)` endpoint when the route is missing; both paths show the same user-facing acceptance message. Validate mail delivery and SMTP failures through server diagnostics.
- Settings → Mail settings:
  - SMTP enabled.
  - Correct SMTP host.
  - Correct port.
  - Correct encryption mode.
  - Correct username/password or app password.
  - Correct sender address.
  - PocketBase Admin “Send test email” succeeds.
- Collections → `profiles` → Options:
  - Identity/password enabled.
  - Password reset email template configured.
  - Password reset Action URL configured correctly for the production reset flow.
  - Application URL configured if the PocketBase version/templates use it for email action links.
  - Email verification template/action URL configured if verification is enabled.
- Password reset failure debugging:
  - Watch PocketBase logs while clicking Forgot password.
  - If SMTP/send fails, `pb_hooks/auth.request_password_reset.pb.js` logs the server-side reason as `auth.request_password_reset mail send failed`.
  - Do not expose raw SMTP/server internals to Flutter users; the app shows the generic mail-service unavailable message.
- OTP/code login is not implemented in Flutter. Enable OTP only if the app intentionally adds an OTP UI and server flow.

OAuth implementation note: Flutter currently uses the PocketBase Dart SDK all-in-one `authWithOAuth2` flow for Google and Yandex on web/mobile. Android provider/admin setup must be verified on real devices; if Android lifecycle/backgrounding breaks the all-in-one flow, add a deliberate `authWithOAuth2Code` deep-link exchange instead of inventing a parallel auth path.

## Redeploy without code changes

If there is nothing to commit, `git push` is a no-op and Actions will not run. To force a full gated redeploy, create an empty commit on `main`; the PocketBase workflow validates/no-ops as appropriate, then the Web workflow publishes that exact SHA:

```bash
git commit --allow-empty -m "Redeploy"
git push origin main
```

Do not add a direct/manual Web deployment bypass around the server-before-client gate.

## Android signed release and update compatibility

The Android workflow runs its full Flutter test/analyze suite in five parallel verification lanes (native, browser focus, browser storage, analyzer and regression) alongside APK compilation. All five lanes must pass before publication. The final `build-apk` check requires both jobs to succeed; only then does the main-branch release job retrieve the staging artifact, verify its SHA-256 against the signed build output and publish the immutable release. PR APKs remain non-distributable. Flutter SDK caching reduces repeated toolchain setup. No test or signing gate is removed.

Routine Android source-only pushes restore Gradle caches without saving a new cache after every build. Android toolchain/dependency/workflow changes and manually dispatched main builds refresh the cache. If a previous revision cannot be fetched, the workflow refreshes the cache conservatively. The compilation job fetches the exact protected baseline required by the release guard rather than the entire repository history. Flutter retains its normal release plugin registration and dependency resolution. Manual cache refresh may take longer; all release verification and signing gates remain unchanged.

The Android release latency budget is 120 seconds from workflow creation (including queue delay) to the actual signed public release timestamp. The publish job reports the measured duration and warns when the budget is exceeded; it never labels a late release as on-budget. Hosted runners are ephemeral and cannot currently guarantee this target. A dedicated, isolated, persistent release builder with a preinstalled toolchain and retained incremental build state is needed to validate the warm-build target. Do not run untrusted public PR code on a privileged persistent release builder.

- **Only official APK publisher:** `.github/workflows/android-apk-build.yml` on `main`. It restores the permanent v2 Android signing identity from the private, encrypted `life-os-android-signing-identity-v2` backup, verifies `com.example.counter` and compares the actual APK certificate fingerprint with the original v2 keystore certificate before artifact/release upload.
- A release Gradle build without this identity **must fail**, never fall back to a fresh Android Debug key. PR builds may explicitly enable a non-distributable debug signing mode for compile/test proof; those APKs are never suitable for installation over production.
- For devices already installed with v2 signing, the APK's package ID, signing fingerprint and monotonic `versionCode` must match update requirements. For installations signed with a lost pre-v2 key, an in-place update cannot be promised; preserve the existing app and all local data until a safe verified migration exists. Do not advise uninstall as a workaround.

## Windows desktop release

**Normal user path:** one installer — **`CounterSetup.exe`**. No Visual Studio, Flutter SDK, or manual Release-folder copying on the target PC.

### Build installer (developer machine)

1. `flutter pub get`
2. `flutter test test/voice_command_parser_test.dart`
3. `flutter build windows --release --dart-define=DESKTOP_VOICE_COMMAND=true`
4. *(Only when rebuilding the helper)* `powershell -ExecutionPolicy Bypass -File installer\windows\build_stt_helper_en.ps1 -BackendSourceRoot <path-to-http-sidecar-source>` (or set `COUNTER_STT_BACKEND_ROOT`)
5. `powershell -ExecutionPolicy Bypass -File installer\windows\prepare_stt_payload.ps1 -ModelsSourceRoot <path-to-models>` (or set `COUNTER_STT_MODELS_ROOT`)
6. Compile Inno Setup (`installer/windows/counter.iss`)
7. Output: **`installer/windows/output/CounterSetup.exe`**

**Visual Studio C++ / ATL / MFC** is only required for local `flutter build windows`, not for running the installed app.

### CI path

1. GitHub Actions → **Windows desktop build (manual)** ([`.github/workflows/windows-desktop-build.yml`](../.github/workflows/windows-desktop-build.yml))
2. Download **`CounterSetup`** artifact
3. The clean-runner workflow does **not** provision the external offline STT model directories yet; treat the artifact as voice-complete only when the release payload has been prepared with the model source contract above.
4. Run **`CounterSetup.exe`**

### After installation

- **Start Menu:** Counter
- **Install folder:** `%LOCALAPPDATA%\Programs\Counter`
- **STT helper:** `%LOCALAPPDATA%\Programs\Counter\stt_helper\counter_stt_helper.exe` + bundled `whisper-tiny` model (local offline engine)
- **Tray:** closing the main window hides Counter to the system tray (hotkey stays alive)
- **Uninstall:** Windows Settings → Apps

### Desktop voice (Windows)

| Piece | Role |
| :--- | :--- |
| Global hotkey (default **Ctrl+Shift+Space**) | Opens voice widget without restoring main window |
| `counter_stt_helper.exe` | Local GOLOS HTTP sidecar on `127.0.0.1:8765` |
| `voice_command_parser.dart` | Deterministic Price Reporter command parse |
| `DatabaseService.writeRecord` | Optimistic Highlander record start (unchanged Brain path) |

Settings → **Desktop Voice** tab (wide layout ≥900px). Stored in local SharedPreferences per device, not PocketBase profile.

**Smoke test:** hotkey → say **`Price Reporter AGE SOLUTIONS ADD MOD`** → running Timeline record with correct category path.

Unsigned builds may trigger SmartScreen — **More info → Run anyway** for trusted local/CI builds.

### Debug fallback (engineers only)

Download artifact **`counter-windows-release-debug-<run_number>`** (not `CounterSetup`), extract, run `counter.exe` **inside** the folder with all DLLs and `data/`. Do not move only `counter.exe` out of the folder.

## PocketBase schema migrations

`pb_migrations/` is version-controlled server schema/data history. `.github/workflows/deploy-pocketbase.yml` syntax-checks **every** tracked `pb_hooks/**/*.js` and `pb_migrations/**/*.js` on pull requests. On push to `main` it validates the server bundle and, when the bundle changed, uploads the complete hooks+migrations package and restarts PocketBase; PocketBase applies unapplied migrations during startup before the new client release uses the schema.

For durable Paths, `1787076000_durable_paths.js` creates/imports the server schema. The PR validates it; merging the migration to `main` triggers the existing production PocketBase deployment before normal client use of `PbCollections.paths` / `PbCollections.pathRevisions`.

### Production release ordering law

Every `main` push starts `.github/workflows/deploy-pocketbase.yml`. It validates the complete tracked PocketBase JS bundle; if `pb_hooks/`, `pb_migrations/`, or the server workflow changed, it deploys/restarts PocketBase and lets unapplied migrations finish. `.github/workflows/deploy.yml` has **no direct/manual production entry**: it is triggered only by the successful server `workflow_run`, requires that run to be a `main` push, and checks out that exact `head_sha` before publishing LIFE OS Web. Therefore a schema-dependent Web client cannot be published ahead of its server migration.

A `main` push with no PocketBase bundle change still completes the server validation workflow but skips SSH/restart; Web remains downstream of the successful gate. To repeat a release, create an empty `main` commit and let the same gated chain run again rather than bypassing the server gate.

**Main integrity gate:** Architecture Guard runs on PRs and on every `main` push. Independently, the PocketBase release workflow reruns strict architecture, documentation parity, repository hygiene, PocketBase schema, and deployment-order contracts before its server stage. Web publication is downstream of that successful workflow, so a structurally invalid direct push cannot be released even when repository branch-protection settings are unavailable.


## Viktor cloud BYOK vault (required for cross-device connection)

The PocketBase workflow provisions `/etc/lifeos/viktor-vault.env` **once** on the VPS with a 32-character server-only `VIKTOR_VAULT_KEY` for PocketBase's AES-256-GCM `$security.encrypt`/`decrypt`. The file is mode 600 under `/etc/lifeos` and added via the service's systemd `EnvironmentFile`; it is never committed, downloaded, logged or regenerated on routine deploy. **Back up the vault key separately and securely**: losing/rotating it without migration renders already encrypted connections unreadable. This key is not the end user's Yandex/GPT API key.

The `1792533600_viktor_connections.js` migration creates a closed server-only collection. Authenticated `GET/POST/DELETE /api/viktor/connection` implements owner-isolated save/status/disconnect without returning API secrets. Model and speech PocketBase hooks read/decrypt only the authenticated user's connection. Missing master key returns 503; no plaintext fallback. Deployment/restart must complete before the matching web client is published. Test the first connection save from a signed-in account, log in on a second device, verify the model works with **no API key present in that device's memory**, and verify another account cannot view/use/delete it.

### PocketBase outage prevention (2026-10-23)

The 2026-10-23 production outage was caused by `1792710000_viktor_turns.js`
creating an index on `created` without declaring that field. The service
restarted continuously until `created` was added as a PocketBase `autodate`
field. The corrected migration is version-controlled and tested against the
previously failing missing-index-column case.

**Release gate:** on every PocketBase bundle change, the production deployment
workflow first takes a consistent SQLite snapshot using Python's SQLite backup
API and applies all pending migrations in a disposable data directory using the
installed PocketBase binary, isolated migration files and an empty hooks
directory. It checks available disk capacity before copying. If the snapshot or
trial migration fails, the live `pb_data`, hooks, migrations and running
service are not changed or restarted. This prevents the outage class that
syntax-only JS validation cannot catch. The preflight directory is removed
after the check. This preflight is not an off-site backup and does not validate
network-facing hooks.

**Availability watch:** `.github/workflows/pocketbase-health-watch.yml`
checks the HTTPS `/api/health` endpoint four times per hour, retries failed
requests, opens one deduplicated GitHub issue for an outage, and closes the
issue on confirmed recovery. `deploy.yml` publishes this workflow to the
repository's default `gh-pages` branch so the scheduled trigger runs. GitHub
issue notification delivery depends on repository notification settings.
The workflow does not restart production automatically or modify the database.
Because the Pages deployment action excludes `.github/` from its artifact sync,
the Web workflow also performs an explicit, non-force Git update of the health
watch file on the default `gh-pages` branch before publishing the web build.
The default-branch workflow must not rely solely on the Pages artifact copy.

Do not remove the preflight to speed up deployment. If a trial migration fails,
stop that release, inspect the migration and test in an isolated environment.
Keep production data and credentials out of GitHub Actions logs.

## Critical runtime release freeze

The critical release guard checks the exact tracked file content (path, mode and Git object identity) against the locked bootstrap revision or a human-admin-approved SHA-256 fingerprint. A changed file, new file or deletion in the protected runtime set fails the architecture, PocketBase, Android and Windows release gates. Ordinary presentation-only changes outside the protected paths do not require a new fingerprint. Web inherits the PocketBase validation gate. The bootstrap snapshot is a security baseline, not proof that the current sleep integration works.

For a specifically authorized change, use a separate PR and inspect its diff and focused tests. The owner must review the full protected tree and copy the exact `critical_tree_sha256` from the CI output into the repository Actions variable `LIFEOS_CRITICAL_APPROVED_DIGEST` only after approving the revision. An agent must not change the variable, the baseline, the protection scope, or the gate to clear a failure. Once configured, the new fingerprint replaces the initial approval. Rerun checks against the exact approved content. For a live service integration, verify real data after deployment; report any remaining external outage and never fabricate success.

**Required administrator setup (not achievable from the code alone):** create a ruleset targeting main; require pull requests and independent code-owner approval, dismiss stale approvals, require Architecture Guard / strict-structure and other applicable CI checks, prohibit force pushes/deletions and bypass, and keep ruleset/Actions-variable administration exclusively with a separate human administrator identity. Restrict production credentials using an independently controlled deployment environment, with review for critical releases. CODEOWNERS identifies the repository owner but cannot provide independent review if the author uses the same identity. Until administrator settings are configured, a writer who can rewrite workflows or main can bypass repository-local checks; the gate is not a substitute for branch protection. Do not grant agents administrator access merely to activate the protection.

### Generated structure map and PR checks

The `.github/workflows/viktor-structure-regen.yml` workflow is read-only. It regenerates the detailed map in its isolated checkout, uploads the generated document and patch when substantive changes exist, and checks the committed tracked-file manifest. It never writes a bot commit to the PR branch. Authors must run `python scripts/manual/generate_app_structure_detailed.py` and include `docs/APP_STRUCTURE_DETAILED.md` in the same source commit when the tracked-file inventory changes; if regeneration is only available in CI, apply its artifact in a normal author commit. This avoids GitHub's additional approval requirement for workflow-authored PR updates. Critical release guard, documentation parity, and PocketBase-before-Web release ordering remain mandatory.


## Android background sync sender (candidate; provision before release)

RuStore primary, FCM optional, no Firebase Messaging dependency in the ordinary APK. Register LIFE OS (package com.example.counter) in RuStore Console, upload a build signed with the permanent release certificate and pass moderation; store publication is not required for testing. Obtain the actual RuStore push project ID and service token. Configure the non-secret project ID as GitHub Actions repository variable LIFEOS_RUSTORE_PROJECT (wired into the canonical Android build), in the local Android build environment or Gradle property lifeosRuStoreProject; never put the service token in an APK, repository, chat or CI log. Device must have a supported RuStore/VK distributor, matching app signature and background access. Without project ID the RuStore component is disabled and the journal/SSE/WorkManager still run.

Run the existing read-only sender script `scripts/sync/fcm_dispatcher.py` (historical filename, now multi-provider) beside PocketBase with read access to the actual data.db/WAL/SHM. Set LIFEOS_RUSTORE_PROJECT and LIFEOS_RUSTORE_SERVICE_TOKEN in a restricted service environment outside Git. Start with --db pointing at the actual database. RuStore uses the Python standard library HTTPS client; no Google dependencies are necessary. Run with --check to verify local provider configuration and exact journal/owner schema; this does not authenticate to the provider or verify delivery. Service must restart on failure and never log credentials, tokens, or user content.

Optional FCM: explicitly set the Actions repository variable or local environment LIFEOS_FCM_ENABLED=true (or Gradle property lifeosFcmEnabled=true) for the Android build; provision a least-privilege FCM HTTP v1 service account outside Git, install google-auth/requests in the isolated sender environment and supply --fcm-project lifeos-f60e7 only if desired. RuStore and FCM run independent sender loops and may both send the same content-free hint. Failure or absence of Google must not block RuStore. The normal build excludes the FCM SDK and disables its receiver. Other existing Google integrations are outside this sync task and are not changed.

Before production, apply candidate migrations to isolated staging using the real PocketBase binary, check canonical owner IDs, test both Android build modes with permanent-signature candidate (never distribute debug-signed APK), verify real RuStore data-only delivery, no visible notification, duplicate hints, and offline-before-open after multiple hidden hours. Verify with FCM absent and RuStore unavailable separately. Measure latency/battery/network and preserve existing critical release gate. Normal Android OS restrictions remain; no unconditional force-stop or offline guarantee. No production service install, external credentials or migration performed by this branch.
