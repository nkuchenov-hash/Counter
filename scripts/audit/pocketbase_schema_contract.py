#!/usr/bin/env python3
"""Fail when app-owned PocketBase collection constants drift from governing docs/migrations."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "lib/data/pb_config.dart"
MANIFEST = ROOT / "docs/POCKETBASE_MANIFEST.md"
PATH_REPOSITORY = ROOT / "lib/data/paths/path_repository.dart"
PATH_SERVICE = ROOT / "lib/data/paths/path_service.dart"
MIGRATIONS = ROOT / "pb_migrations"


def main() -> int:
    config = CONFIG.read_text(encoding="utf-8")
    manifest = MANIFEST.read_text(encoding="utf-8")
    repository = PATH_REPOSITORY.read_text(encoding="utf-8")
    path_service = PATH_SERVICE.read_text(encoding="utf-8")
    violations: list[str] = []

    block_match = re.search(
        r"abstract class PbCollections\s*\{(?P<body>.*?)\n\}",
        config,
        flags=re.S,
    )
    if block_match is None:
        violations.append("PB_COLLECTIONS_BLOCK_MISSING")
        literal_collections: set[str] = set()
    else:
        literal_collections = set(
            re.findall(
                r"static const String \w+\s*=\s*['\"]([^'\"]+)['\"]",
                block_match.group("body"),
            )
        )

    for name in sorted(literal_collections):
        if f"`{name}`" not in manifest and f"**{name}**" not in manifest:
            violations.append(f"PB_COLLECTION_UNDOCUMENTED {name}")

    if "LIFEOS_PATH::" in repository:
        violations.append("PATH_REPOSITORY_LEGACY_MARKER")
    for token in ("category_link", "active_revision_link"):
        if token not in repository:
            violations.append(f"PATH_REPOSITORY_RELATION_MISSING {token}")
    if "deleteOwnedPathRevision" in path_service:
        violations.append("PATH_REVISION_CLIENT_DELETE_API_FORBIDDEN")

    path_migrations = sorted(MIGRATIONS.glob("*_durable_paths.js"))
    if len(path_migrations) != 1:
        violations.append(
            f"DURABLE_PATH_MIGRATION_COUNT expected=1 actual={len(path_migrations)}"
        )
    else:
        migration = path_migrations[0].read_text(encoding="utf-8")
        for token in (
            "paths",
            "path_revisions",
            'name: "category_link"',
            'name: "active_revision_link"',
            "@request.body.path_id:changed = false",
            "active_revision_link.lifecycle = 'published'",
            "active_revision_link.path_id = @request.body.path_id",
        ):
            if token not in migration:
                violations.append(f"DURABLE_PATH_MIGRATION_MISSING {token}")

        revision_collection = migration.split('name: "path_revisions"', 1)
        if len(revision_collection) != 2:
            violations.append("PATH_REVISION_COLLECTION_BLOCK_MISSING")
        else:
            revision_rules = revision_collection[1].split('name: "paths"', 1)[0]
            if "updateRule: null" not in revision_rules:
                violations.append("PATH_REVISION_UPDATE_RULE_MUST_BE_CLOSED")
            if "deleteRule: null" not in revision_rules:
                violations.append("PATH_REVISION_DELETE_RULE_MUST_BE_CLOSED")

        path_collection = migration.split('name: "paths"', 1)
        if len(path_collection) != 2:
            violations.append("PATH_COLLECTION_BLOCK_MISSING")
        else:
            path_schema = path_collection[1].split("app.save(paths)", 1)[0]
            if 'name: "title"' in path_schema:
                violations.append("PATH_REDUNDANT_TITLE_FIELD_FORBIDDEN")

    plan_audit_migrations = sorted(MIGRATIONS.glob("*_plans_postponement_audit.js"))
    if len(plan_audit_migrations) != 1:
        violations.append(
            "PLANS_POSTPONEMENT_AUDIT_MIGRATION_COUNT "
            f"expected=1 actual={len(plan_audit_migrations)}"
        )
    else:
        plan_audit_migration = plan_audit_migrations[0].read_text(encoding="utf-8")
        for token in (
            'name: "initial_date_key"',
            'name: "is_postponed"',
            "new TextField",
            "new BoolField",
            "app.save(plans)",
        ):
            if token not in plan_audit_migration:
                violations.append(f"PLANS_POSTPONEMENT_AUDIT_MIGRATION_MISSING {token}")

    required_manifest_tokens = (
        "`paths`",
        "`path_revisions`",
        "category_link",
        "active_revision_link",
        "append-only",
        "same owner",
        "published",
        "pb_migrations/",
        "initial_date_key",
        "is_postponed",
    )
    for token in required_manifest_tokens:
        if token not in manifest:
            violations.append(f"PATH_SCHEMA_MANIFEST_MISSING {token}")

    if violations:
        print("pocketbase_schema_contract: FAIL", file=sys.stderr)
        for violation in violations:
            print(f"  - {violation}", file=sys.stderr)
        return 1

    print(
        "pocketbase_schema_contract: OK "
        f"literal_collections={len(literal_collections)} "
        f"path_migration={path_migrations[0].name} "
        f"plan_audit_migration={plan_audit_migrations[0].name}"
    )
    return 0


def audit_timeline(database: Path, owner: str | None = None) -> dict:
    """Read-only audit. Run against a private SQLite snapshot; no repairs."""
    import sqlite3
    from datetime import datetime, timezone

    def instant(raw):
        if not raw:
            return None
        value = datetime.fromisoformat(str(raw).replace("Z", "+00:00"))
        if value.tzinfo is None:
            value = value.replace(tzinfo=timezone.utc)
        return value

    issues = []
    groups = {}
    records = {}
    with sqlite3.connect(database.resolve().as_uri() + "?mode=ro", uri=True) as db:
        db.execute("PRAGMA query_only=ON")
        db.row_factory = sqlite3.Row
        query = "SELECT id,user_id,parent_id,status,start_time,end_time FROM records"
        params = ()
        if owner is not None:
            query += " WHERE user_id = ?"
            params = (owner,)
        for row in db.execute(query, params):
            rid, uid = row["id"], row["user_id"]
            parent = row["parent_id"] or ""
            try:
                start, end = instant(row["start_time"]), instant(row["end_time"])
            except (TypeError, ValueError):
                issues.append({"kind":"invalid_timestamp","id":rid})
                continue
            if start is None or (end is not None and end < start):
                issues.append({"kind":"invalid_interval","id":rid})
                continue
            if (row["status"] == "running") != (end is None):
                issues.append({"kind":"status_end_mismatch","id":rid})
            records[rid] = (uid, parent, start, end)
            groups.setdefault((uid, parent), []).append((rid, start, end))
    infinity = datetime.max.replace(tzinfo=timezone.utc)
    for (uid,parent), rows in groups.items():
        rows.sort(key=lambda row:(row[1],row[0]))
        maximum = None
        for rid,start,end in rows:
            if parent:
                p = records.get(parent)
                if (p is None or p[0] != uid or start < p[2]
                    or (p[3] is not None and (end is None or end > p[3]))):
                    issues.append({"kind":"outside_parent","id":rid,"parent_id":parent})
            if end == start:
                continue
            if maximum and maximum[2] > start:
                issues.append({
                    "kind":"overlap","id":rid,"other_id":maximum[0],
                    "start":start.isoformat(),
                    "other_end":None if maximum[2] == infinity else maximum[2].isoformat(),
                    "candidate_previous_end":start.isoformat(),
                    "requires_review":True,
                })
            if maximum is None or (end or infinity) > maximum[2]:
                maximum = (rid,start,end or infinity)
    return {"read_only":True,"records_checked":len(records),"issue_count":len(issues),
            "issues":issues,"repair_applied":False}


def audit_timeline_self_test() -> None:
    import sqlite3
    import tempfile
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "fixture.db"
        with sqlite3.connect(path) as db:
            db.execute("CREATE TABLE records (id TEXT,user_id TEXT,parent_id TEXT,status TEXT,start_time TEXT,end_time TEXT)")
            db.executemany("INSERT INTO records VALUES (?,?,?,?,?,?)", [
                ("a","owner","","stopped","2026-11-29 06:18:00.000Z","2026-11-29 15:27:00.000Z"),
                ("b","owner","","stopped","2026-11-29 07:36:00.000Z","2026-11-29 15:27:00.000Z"),
                ("c","owner","","stopped","2026-11-29 08:14:00.000Z","2026-11-29 09:00:00.000Z"),
                ("other","another","","running","2026-11-29 06:18:00.000Z",""),
            ])
        before = path.read_bytes()
        result = audit_timeline(path, "owner")
        assert result["records_checked"] == 3 and result["issue_count"] == 2, result
        assert path.read_bytes() == before and not result["repair_applied"]
    print("P0 read-only history audit self-test passed")


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--audit-timeline-self-test":
        audit_timeline_self_test()
    elif len(sys.argv) > 1 and sys.argv[1] == "--audit-timeline":
        import argparse
        import json
        parser = argparse.ArgumentParser(description="Read-only Timeline audit on private SQLite snapshot")
        parser.add_argument("--audit-timeline", required=True, type=Path)
        parser.add_argument("--owner")
        args = parser.parse_args()
        print(json.dumps(audit_timeline(args.audit_timeline, args.owner), indent=2))
    else:
        raise SystemExit(main())
