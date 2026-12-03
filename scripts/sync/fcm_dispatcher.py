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
            elif status == 404:
                # The token is no longer registered; wait for its replacement.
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
        return response.status_code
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
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    send = fcm_sender(args.project)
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
    main()
