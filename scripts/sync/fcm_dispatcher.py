#!/usr/bin/env python3
"""Read-only PocketBase journal -> content-free FCM wake hints.

Run one instance beside PocketBase with read access to data.db/WAL and a
service account authorized only to send FCM messages. Never log device
tokens, user IDs, source rows or Google credentials. No polling by clients.
"""
import argparse
import logging
import os
import sqlite3
import time
from pathlib import Path
from urllib.parse import quote

LOG = logging.getLogger("lifeos-sync-push")
REGISTRATION_TTL = 30 * 24 * 3600
SOURCE_DOMAINS = ("records", "plans", "tags", "categories", "profiles")
TOKEN_UNREGISTERED = 410
SQL = """
SELECT d.installation,d.owner,d.token,m.epoch,COALESCE(c.revision,0) AS head
FROM lifeos_sync_push_devices d
CROSS JOIN lifeos_sync_meta m
LEFT JOIN lifeos_sync_clock c ON c.owner=d.owner
JOIN profiles p ON p.id=d.owner
WHERE m.id=1 AND d.last_seen >= ?
"""

def registrations(db_path, now):
    uri = Path(db_path).resolve().as_uri() + "?mode=ro"
    with sqlite3.connect(uri, uri=True, timeout=3) as db:
        return db.execute(SQL, (int(now) - REGISTRATION_TTL,)).fetchall()

def schema_preflight(db_path):
    """Read-only check; never log source IDs or registered tokens."""
    uri = Path(db_path).resolve().as_uri() + "?mode=ro"
    expected = {f"lifeos_sync_{domain}_{kind}" for domain in SOURCE_DOMAINS
                for kind in ("insert", "update", "delete", "transfer")}
    with sqlite3.connect(uri, uri=True, timeout=3) as db:
        names = {row[0] for row in db.execute(
            "SELECT name FROM sqlite_master WHERE type='trigger' AND name GLOB 'lifeos_sync_*'")}
        if not expected.issubset(names):
            raise RuntimeError("journal_trigger_coverage")
        if not db.execute("SELECT epoch FROM lifeos_sync_meta WHERE id=1").fetchone():
            raise RuntimeError("journal_epoch_missing")
        db.execute("SELECT installation,owner,token,last_seen FROM lifeos_sync_push_devices LIMIT 0")
        for domain in SOURCE_DOMAINS:
            if domain == "profiles":
                continue
            # The journal and worker require canonical auth-record ownership.
            # Do not silently publish an incomplete native snapshot on a
            # legacy database; this is a read-only deployment blocker.
            bad = db.execute(
                f"SELECT 1 FROM {domain} AS src WHERE "
                "src.user_id IS NULL OR src.user_id='' OR NOT EXISTS "
                "(SELECT 1 FROM profiles p WHERE p.id=src.user_id) LIMIT 1"
            ).fetchone()
            if bad:
                raise RuntimeError("noncanonical_owner:" + domain)

def fcm_status(response):
    # A generic 404 can mean a misconfigured project, not a revoked token.
    if response.status_code == 404:
        try:
            details = response.json().get("error", {}).get("details", [])
            if any(isinstance(item, dict) and
                   item.get("errorCode") == "UNREGISTERED" for item in details):
                return TOKEN_UNREGISTERED
        except (ValueError, TypeError, AttributeError):
            pass
    return response.status_code

def message(token):
    return {"message": {
        "token": token,
        "data": {"lifeos_sync": "1"},
        "android": {
            "priority": "NORMAL",
            "collapse_key": "lifeos_sync",
            "ttl": "86400s",
        },
    }}

class Dispatcher:
    def __init__(self):
        self.sent = {}
        self.retry_after = {}
        self.failures = {}
        self.invalid_tokens = {}

    def tick(self, rows, send, now):
        active = set()
        for installation, owner, token, epoch, head in rows:
            key = installation
            active.add(key)
            fingerprint = (owner, token, epoch, head)
            if self.invalid_tokens.get(key) == token:
                continue
            self.invalid_tokens.pop(key, None)
            if self.sent.get(key) == fingerprint:
                continue
            if now < self.retry_after.get(key, 0):
                continue
            try:
                status = send(message(token))
            except Exception:
                status = 503
            if status == 200:
                self.sent[key] = fingerprint
                self.failures.pop(key, None)
                self.retry_after.pop(key, None)
            elif status == TOKEN_UNREGISTERED:
                # Only a confirmed FCM UNREGISTERED error invalidates a token.
                self.invalid_tokens[key] = token
                self.retry_after.pop(key, None)
                self.failures.pop(key, None)
            else:
                count = min(self.failures.get(key, 0) + 1, 8)
                self.failures[key] = count
                self.retry_after[key] = now + min(300, 2 ** count)
                LOG.warning("FCM delivery deferred (status=%s)", status)
        for key in set(self.sent) | set(self.retry_after) | set(self.failures) | set(self.invalid_tokens):
            if key not in active:
                self.sent.pop(key, None)
                self.retry_after.pop(key, None)
                self.failures.pop(key, None)
                self.invalid_tokens.pop(key, None)

def fcm_sender(project):
    from google.auth import default
    from google.auth.transport.requests import AuthorizedSession
    credentials, _ = default(scopes=["https://www.googleapis.com/auth/firebase.messaging"])
    session = AuthorizedSession(credentials)
    url = "https://fcm.googleapis.com/v1/projects/" + quote(project, safe="") + "/messages:send"
    def send(payload):
        # Do not log response content; it may contain a registration token.
        response = session.post(url, json=payload, timeout=12)
        return fcm_status(response)
    return send

def stamp(path):
    values = []
    for name in (str(path), str(path) + "-wal"):
        try:
            s = os.stat(name)
            values.append((s.st_ino, s.st_size, s.st_mtime_ns))
        except FileNotFoundError:
            values.append(None)
    return tuple(values)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", required=True)
    parser.add_argument("--project", required=True)
    parser.add_argument("--check", action="store_true",
                        help="read-only schema and FCM validate_only preflight")
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    try:
        schema_preflight(args.db)
    except (OSError, sqlite3.Error, RuntimeError) as error:
        # Only known, non-sensitive failure labels are logged.
        reason = str(error) if isinstance(error, RuntimeError) else "database_unavailable"
        LOG.error("Sync push preflight failed: %s", reason)
        return 2
    try:
        send = fcm_sender(args.project)
    except Exception:
        LOG.error("FCM credentials/dependencies unavailable")
        return 2
    if args.check:
        rows = registrations(args.db, time.time())
        if not rows:
            LOG.error("FCM validation requires a registered test installation")
            return 2
        try:
            status = send({**message(rows[0][2]), "validate_only": True})
        except Exception:
            status = 503
        if status != 200:
            LOG.error("FCM validation failed (status=%s)", status)
            return 2
        LOG.info("Schema and FCM validate_only passed; live delivery not verified")
        return 0
    dispatcher = Dispatcher()
    previous = None
    last_scan = 0.0
    while True:
        now = time.time()
        try:
            current = stamp(args.db)
            # Check the local SQLite WAL stamp, not a network API. A single
            # process services all devices; no scan while DB is unchanged
            # except the bounded retry/expiry safety pass.
            retry_due = any(v <= now for v in dispatcher.retry_after.values())
            if current != previous or retry_due or now - last_scan >= 60:
                dispatcher.tick(registrations(args.db, now), send, now)
                previous, last_scan = current, now
        except (OSError, sqlite3.Error):
            LOG.warning("Sync journal unavailable; retrying")
            time.sleep(5)
        time.sleep(1)

if __name__ == "__main__":
    raise SystemExit(main())
