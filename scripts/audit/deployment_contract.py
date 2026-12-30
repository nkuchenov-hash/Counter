#!/usr/bin/env python3
"""Protect deployment ordering plus server-owned sleep synchronization invariants."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PB = ROOT / ".github/workflows/deploy-pocketbase.yml"
WEB = ROOT / ".github/workflows/deploy.yml"
SLEEP_HOOK = ROOT / "pb_hooks" / "sleep_sync.pb.js"
XIAOMI_RUNTIME = ROOT / "pb_hooks" / "xiaomi_sleep_runtime.js"
XIAOMI_BRIDGE = ROOT / "pb_hooks" / "xiaomi_sleep_bridge.py"
SLEEP_DOC = ROOT / "docs" / "SERVER_SLEEP_SYNC_DEPLOY.md"


def verify_independent_preview_deploy(web: str) -> None:
    """Exercise the pinned action's rsync filters and non-force push/rebase.

    Everything is a disposable local repository. No credentials or network.
    GitHub-hosted Linux CI must have rsync; local portability is retained.
    """
    rsync = shutil.which("rsync")
    if rsync is None:
        if os.environ.get("GITHUB_ACTIONS") == "true":
            raise AssertionError("GitHub-hosted deployment regression requires rsync")
        print("deployment_contract: local rsync scenario skipped (rsync unavailable)")
        return
    # The pinned action converts every clean-exclude line to an rsync protect
    # filter, so use the actual workflow patterns rather than duplicating them.
    exclude = re.search(r"(?m)^          clean-exclude: \|\n((?: {12}/[^\n]+\n)+)", web)
    assert exclude is not None, "no clean-exclude filters"
    patterns = exclude.group(1).split()

    def git(cwd: Path, *args: str, check: bool = True):
        return subprocess.run(
            ["git", "-C", str(cwd), *args], check=check,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        )

    def write(root: Path, name: str, content: str) -> None:
        p = root / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content, encoding="utf-8")

    def configure(root: Path) -> None:
        git(root, "config", "user.name", "Deployment contract fixture")
        git(root, "config", "user.email", "fixture@invalid.example")
        git(root, "config", "commit.gpgsign", "false")

    with tempfile.TemporaryDirectory(prefix="lifeos-pages-contract-") as temp:
        root = Path(temp)
        remote, deployed, preview, build = (root / n for n in ("remote", "deploy", "preview", "build"))
        for path in (remote, deployed, build):
            path.mkdir()
        git(remote, "init", "--bare", "--initial-branch=gh-pages")
        git(deployed, "init", "--initial-branch=gh-pages")
        configure(deployed)
        git(deployed, "remote", "add", "origin", str(remote))
        unchanged = "design-ideas/statistics-mvp-v4/index.html"
        edited = "design-ideas/other/nested/index.html"
        deleted = "design-ideas/remove-me/index.html"
        created = "design-ideas/new/nested/index.html"
        for name, value in ((unchanged, "exact V4"), (edited, "old edit"),
                            (deleted, "intentionally removed"), ("index.html", "old production"),
                            ("obsolete.js", "stale app asset"), ("mouser/index.html", "other project"),
                            ("mouser-mvp/index.html", "other MVP"), ("igropoisk/index.html", "game"),
                            (".github/workflows/deploy.yml", "canonical workflow"),
                            ("CNAME", "existing domain"), (".nojekyll", "existing flag")):
            write(deployed, name, value)
        git(deployed, "add", ".")
        git(deployed, "commit", "-m", "Existing published tree")
        git(deployed, "push", "origin", "gh-pages")
        git(root, "clone", str(remote), str(preview))
        configure(preview)

        # A contaminated production input must never include preview files.
        write(build, edited, "stale snapshot")
        write(build, "design-ideas/accidental/index.html", "not a production asset")
        shutil.rmtree(build / "design-ideas")  # production's explicit removal
        write(build, "index.html", "new production")
        write(build, "lifeos-build.txt", "validated revision")
        write(build, "igropoisk/index.html", "game")  # existing separate preservation step
        write(build, ".github/workflows/deploy.yml", "must not be copied by rsync")
        command = [rsync, "-q", "-av", "--checksum", "--progress", "--delete"]
        for pattern in patterns:
            command.extend(("--filter", f"P {pattern}"))
        for pattern in ("CNAME", ".nojekyll", ".ssh", ".git", ".github"):
            command.extend(("--exclude", pattern))
        subprocess.run([*command, f"{build}/.", str(deployed)], check=True)
        assert (deployed / unchanged).read_text() == "exact V4"
        assert (deployed / edited).read_text() == "old edit"
        assert (deployed / deleted).is_file()
        assert not (deployed / "design-ideas/accidental").exists()
        assert not (deployed / "obsolete.js").exists(), "production cleanup must still work"
        for path, content in (("mouser/index.html", "other project"), ("mouser-mvp/index.html", "other MVP"),
                              ("igropoisk/index.html", "game"), (".github/workflows/deploy.yml", "canonical workflow"),
                              ("CNAME", "existing domain"), (".nojekyll", "existing flag")):
            assert (deployed / path).read_text() == content, path
        git(deployed, "add", "-A")
        git(deployed, "commit", "-m", "Production deployment")
        changed = git(deployed, "diff", "--name-only", "HEAD^", "HEAD").stdout.splitlines()
        assert set(changed) == {"index.html", "lifeos-build.txt", "obsolete.js"}, changed

        # Independently publish additions, edits and deletions AFTER production
        # prepared its commit. The pinned action's non-force retry must rebase
        # only production changes, preserving all independent writes exactly.
        write(preview, edited, "new independent edit")
        write(preview, created, "new independent preview")
        (preview / deleted).unlink()
        git(preview, "add", "-A")
        git(preview, "commit", "-m", "Concurrent independent preview publication")
        git(preview, "push", "origin", "gh-pages")
        assert git(deployed, "push", "origin", "HEAD:gh-pages", check=False).returncode != 0
        git(deployed, "fetch", "origin", "gh-pages")
        git(deployed, "rebase", "FETCH_HEAD")
        git(deployed, "push", "origin", "HEAD:gh-pages")
        git(preview, "pull", "--ff-only", "origin", "gh-pages")
        assert (preview / unchanged).read_text() == "exact V4"
        assert (preview / edited).read_text() == "new independent edit"
        assert (preview / created).read_text() == "new independent preview"
        assert not (preview / deleted).exists(), "an intentional deletion was resurrected"
        assert not (preview / "design-ideas/accidental").exists()
        assert (preview / "index.html").read_text() == "new production"
        assert (preview / "lifeos-build.txt").read_text() == "validated revision"
        assert not (preview / "obsolete.js").exists()
    print("deployment_contract: preview rsync and concurrent non-force push/rebase regression OK")


def main() -> int:
    pb = PB.read_text(encoding="utf-8")
    web = WEB.read_text(encoding="utf-8")
    health_watch = (ROOT / ".github/workflows/pocketbase-health-watch.yml").read_text(encoding="utf-8")
    sleep_hook = SLEEP_HOOK.read_text(encoding="utf-8")
    xiaomi_runtime = XIAOMI_RUNTIME.read_text(encoding="utf-8")
    xiaomi_bridge = XIAOMI_BRIDGE.read_text(encoding="utf-8")
    sleep_doc = SLEEP_DOC.read_text(encoding="utf-8")
    xiaomi_validation = (ROOT / ".github/workflows/install-xiaomi-sleep-runtime.yml").read_text(encoding="utf-8")
    violations: list[str] = []

    for token in (
        "name: Deploy PocketBase hooks and migrations",
        "branches: [main]",
        "Detect PocketBase bundle changes",
        "SERVER_CHANGED",
        "find pb_hooks pb_migrations",
        "Validate main architecture contracts",
    ):
        if token not in pb:
            violations.append(f"POCKETBASE_DEPLOY_CONTRACT_MISSING {token}")

    for token in (
        "workflow_run:",
        "Deploy PocketBase hooks and migrations",
        "types: [completed]",
        "workflow_run.conclusion == 'success'",
        "workflow_run.event == 'push'",
        "workflow_run.head_branch == 'main'",
        "workflow_run.head_sha",
        "ref: ${{ steps.freshness.outputs.target_sha }}",
        "Checkout latest main for validation",
        "git merge-base --is-ancestor",
        "docs/APP_STRUCTURE_DETAILED",
        "target_sha=$MAIN_SHA",
        "group: life-os-web-deploy",
        "cp -R /tmp/counter-gh-pages/.github/workflows build/web/.github/workflows",
        "cp .github/workflows/deploy.yml build/web/.github/workflows/deploy.yml",
        "cp .github/workflows/deploy-pocketbase.yml build/web/.github/workflows/deploy-pocketbase.yml",
    ):
        if token not in web:
            violations.append(f"WEB_DEPLOY_ORDERING_MISSING {token}")

    # A migration must never hit live SQLite until it has been exercised on a
    # separate consistent snapshot. A plain node --check missed the Viktor outage.
    for token in (
        "sqlite3.connect",
        "source_db.backup(snapshot_db",
        "Insufficient free space for isolated migration preflight",
        'migrate up \\',
        '--migrationsDir="$preflight_dir/pb_migrations"',
        '--hooksDir="$preflight_dir/empty_hooks"',
        "PocketBase migration preflight passed",
    ):
        if token not in pb:
            violations.append(f"POCKETBASE_MIGRATION_PREFLIGHT_MISSING {token}")

    if "cp .github/workflows/pocketbase-health-watch.yml build/web/.github/workflows/pocketbase-health-watch.yml" not in web:
        violations.append("HEALTH_MONITOR_DEFAULT_BRANCH_COPY_MISSING")
    for token in (
        "Sync canonical Web workflow and PocketBase monitor to default branch",
        'cp .github/workflows/deploy.yml "$tmpdir/.github/workflows/deploy.yml"',
        'cp .github/workflows/pocketbase-health-watch.yml "$tmpdir/.github/workflows/pocketbase-health-watch.yml"',
        'git -C "$tmpdir" add .github/workflows/deploy.yml .github/workflows/pocketbase-health-watch.yml',
        'git -C "$tmpdir" push origin HEAD:gh-pages',
        'git -C "$tmpdir" rebase FETCH_HEAD',
    ):
        if token not in web:
            violations.append(f"DEFAULT_BRANCH_WORKFLOW_SYNC_MISSING {token}")

    # Independently published design previews are not production build assets.
    # The protected subtree must never be copied from stale branch snapshots,
    # shipped by production, cleaned, or lost in a forced branch update.
    for token in (
        "rm -rf build/web/design-ideas",
        "JamesIves/github-pages-deploy-action@fa24774553152dd7873cd16ebd8d959b010c5445",
        "force: false",
        "/design-ideas/***",
    ):
        if token not in web:
            violations.append(f"INDEPENDENT_DESIGN_PREVIEW_PROTECTION_MISSING {token}")
    if "cp -R /tmp/counter-gh-pages/design-ideas" in web or "force: true" in web or "push --force" in web:
        violations.append("INDEPENDENT_DESIGN_PREVIEW_DESTRUCTIVE_DEPLOY_FORBIDDEN")

    for token in (
        "schedule:",
        "api/health",
        "actions/github-script@v7",
        "issues.create(",
        "issues.update(",
        "PocketBase failed three health checks",
    ):
        if token not in health_watch:
            violations.append(f"HEALTH_MONITOR_CONTRACT_MISSING {token}")
    if "systemctl restart" in health_watch or "rm -rf" in health_watch:
        violations.append("HEALTH_MONITOR_MUTATING_PRODUCTION_FORBIDDEN")

    if "branches:\n      - main" in web or "branches: [main]" in web:
        violations.append("WEB_DEPLOY_DIRECT_MAIN_PUSH_FORBIDDEN")
    if "workflow_dispatch:" in web:
        violations.append("WEB_DEPLOY_MANUAL_BYPASS_FORBIDDEN")
    if "group: life-os-web-deploy-${{" in web:
        violations.append("WEB_DEPLOY_SHA_SCOPED_CONCURRENCY_FORBIDDEN")

    # SLEEP_SYNC_CONTRACT: Xiaomi Cloud is the primary server-owned source.
    # Relatives/share and authenticated self-account API families can lag
    # independently while returning success, so every pass must merge both.
    for token in (
        'XIAOMI_AGGREGATED_PATH = "/app/v1/relatives/get_aggregated_data"',
        'XIAOMI_FITNESS_PATH = "/app/v1/relatives/get_fitness_data"',
        'XIAOMI_LATEST_PATH = "/app/v1/relatives/get_latest_data"',
        'XIAOMI_SELF_FITNESS_PATH = "/app/v1/data/get_fitness_data_by_time"',
        "_fetch_relatives_sleep_api",
        "_fetch_self_sleep_api",
        '"POST",\n            XIAOMI_SELF_FITNESS_PATH',
        "sessions.update(relatives)",
        "sessions.update(self_data)",
    ):
        if token not in xiaomi_bridge:
            violations.append(f"XIAOMI_SLEEP_BRIDGE_CONTRACT_MISSING {token}")

    if "if current:\n                return current" in xiaomi_bridge:
        violations.append("XIAOMI_SLEEP_STALE_NONEMPTY_SHORT_CIRCUIT_FORBIDDEN")

    for token in (
        'cronAdd("lifeos_xiaomi_sleep_sync", "*/15 * * * *"',
        'provider = \'xiaomi\'',
        'connection.set("last_sync_at", "")',
        'xiaomi.set("last_sync_at", "")',
        "onBootstrap(function(e)",
    ):
        if token not in sleep_hook:
            violations.append(f"XIAOMI_SLEEP_SCHEDULER_CONTRACT_MISSING {token}")

    for forbidden in (
        "if (localMinutes < morningStart) continue;",
        "if (xiaomiMinutes < xiaomiMorningStart) continue;",
    ):
        if forbidden in sleep_hook:
            violations.append(f"XIAOMI_SLEEP_MORNING_GATE_FORBIDDEN {forbidden}")

    for token in (
        "overlap / shorter < 0.60",
        "45 * 24 * 60 * 60 * 1000",
        "app.delete(duplicate)",
    ):
        if token not in sleep_hook:
            violations.append(f"XIAOMI_SLEEP_DEDUPE_CONTRACT_MISSING {token}")

    for token in (
        'var __xiaomiProvider = "xiaomi"',
        'var providers = ["google_fit", "google_health"]',
    ):
        if token not in xiaomi_runtime:
            violations.append(f"XIAOMI_SLEEP_RUNTIME_CONTRACT_MISSING {token}")

    # Legacy Xiaomi provisioning must never deploy to an old host in parallel
    # with the canonical production PocketBase deployment.
    for forbidden in ("ssh -i", "provision:", "SSH_HOST="):
        if forbidden in xiaomi_validation:
            violations.append(f"XIAOMI_DUPLICATE_REMOTE_PROVISION_FORBIDDEN {forbidden}")
    if "python -m py_compile pb_hooks/xiaomi_sleep_bridge.py" not in xiaomi_validation:
        violations.append("XIAOMI_BRIDGE_VALIDATION_MISSING")

    # Xiaomi sign-in runs in a separate process. Regressions that wait for QR
    # generation inside POST /connect or forget to provision its venv prevent
    # every Android/Web user from connecting after a server recovery.
    connect_handler = xiaomi_runtime.split("function connect(e) {", 1)[-1].split("function authorize(e) {", 1)[0]
    authorize_handler = xiaomi_runtime.split("function authorize(e) {", 1)[-1].split("function settings(e) {", 1)[0]
    for token in (
        "authorization_url:",
        "__xiaomiExists(__xiaomiPython)",
        "__xiaomiExists(__xiaomiBridgePath())",
        'previousStatus !== "error"',
        "xiaomi_authorization_runtime_unavailable",
    ):
        if token not in connect_handler:
            violations.append(f"XIAOMI_AUTH_NONBLOCKING_MISSING {token}")
    for forbidden in ("waitScript", "seq 1 80", "__xiaomiRunSafe", ".output()"):
        if forbidden in connect_handler:
            violations.append(f"XIAOMI_AUTH_CONNECT_BLOCKING_FORBIDDEN {forbidden}")
    if "__xiaomiRunSafe" in authorize_handler:
        violations.append("XIAOMI_AUTH_CALLBACK_BLOCKING_IMPORT_FORBIDDEN")
    for token in (
        "http-equiv='refresh'",
        "doc.fresh_until",
        'phase === "awaiting_scan"',
        "freshUntil.getTime() > Date.now() + 5000",
        "freshQr ? __xiaomiHtmlEscape(doc.login_url",
        "if (!freshQr)",
        "Open fresh Xiaomi login",
    ):
        if token not in authorize_handler:
            violations.append(f"XIAOMI_AUTH_FRESH_QR_PAGE_MISSING {token}")

    # The Xiaomi QR loginUrl itself expires while PocketBase is still
    # authorized to serve the session page; rotate QR attempts and never
    # expose a stale link generated by an earlier worker attempt.
    for token in (
        "attempt_wait = min(75.0, remaining)",
        '"fresh_until"',
        "timedelta(seconds=45)",
    ):
        if token not in xiaomi_bridge:
            violations.append(f"XIAOMI_AUTH_QR_ROTATION_MISSING {token}")
    if "attempt_wait = min(240.0, remaining)" in xiaomi_bridge:
        violations.append("XIAOMI_AUTH_STALE_QR_ATTEMPT_FORBIDDEN")
    # Auth page must use the same active host as Android/Web, not the
    # retired PocketBase host from the pre-recovery installation.
    if 'return "https://137-22-146-109.sslip.io"' not in xiaomi_runtime:
        violations.append("XIAOMI_AUTH_CURRENT_PRODUCTION_ORIGIN_MISSING")
    if 'configured !== "https://217-114-0-201.sslip.io"' not in xiaomi_runtime:
        violations.append("XIAOMI_AUTH_STALE_ORIGIN_OVERRIDE_MISSING")

    for token in (
        "python3 -m venv /opt/lifeos-xiaomi-sleep",
        "python${py_version}-venv",
        "apt-get install -y --no-install-recommends",
        "mi-fitness==0.2.0",
        "from mi_fitness import MiHealthClient, XiaomiAuth",
    ):
        if token not in pb:
            violations.append(f"XIAOMI_RECOVERED_HOST_DEPENDENCY_MISSING {token}")

    for token in (
        "Xiaomi Health cloud",
        "/app/v1/relatives/get_aggregated_data",
        "/app/v1/relatives/get_latest_data",
        "/app/v1/data/get_fitness_data_by_time",
        "merge both Xiaomi API families",
        "every **15 minutes**",
        "Do not wait for a configured morning clock time",
        "60% of the shorter interval",
        "Google Fit / Google Health are not the active primary pipeline",
    ):
        if token not in sleep_doc:
            violations.append(f"SLEEP_SYNC_DOC_CONTRACT_MISSING {token}")

    if not violations:
        try:
            verify_independent_preview_deploy(web)
        except (AssertionError, OSError, subprocess.CalledProcessError) as exc:
            violations.append(f"INDEPENDENT_DESIGN_PREVIEW_BEHAVIOR_FAIL {exc}")

    if violations:
        print("deployment_contract: FAIL", file=sys.stderr)
        for violation in violations:
            print(f"  - {violation}", file=sys.stderr)
        return 1

    print(
        "deployment_contract: OK server-before-web ordering, merged Xiaomi sleep freshness, "
        "missing-day cadence, dedupe, and documentation contracts enforced"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
