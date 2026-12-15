"""Small, shared SQLite ledger for guest voice sessions and usage buckets."""
import os
import sqlite3
import threading
import time
from contextlib import contextmanager
from pathlib import Path

from fastapi import HTTPException


CHALLENGE_SECONDS = 120
TOKEN_SECONDS = 1800

# Each pair is (per minute, per UTC day). An expensive request also consumes
# the general API allowance. Admission to the auth endpoints has its own cap.
#                         device        source IP        all guests
_DEFAULTS = {
    'auth':       ((12, 160),    (60, 800),     (300, 5000)),
    'api':        ((60, 600),    (300, 3000),   (900, 12000)),
    'rtc_start':  ((5, 20),      (30, 120),     (100, 400)),
    'transcribe': ((12, 100),    (60, 600),     (180, 2400)),
}
_WINDOWS = ((60, 'MINUTE'), (86400, 'DAY'))


def _limits():
    result = {}
    for operation, defaults in _DEFAULTS.items():
        for owner, pair in zip(('device', 'ip', 'global'), defaults):
            for (seconds, period), default in zip(_WINDOWS, pair):
                name = f'SAYPAL_GUEST_{operation.upper()}_{owner.upper()}_{period}'
                value = int(os.getenv(name, str(default)))
                if not 0 <= value <= 2**31 - 1:
                    raise ValueError(f'Invalid quota for {name}')
                result[operation, owner, seconds] = value
    return result


_SCHEMA = """
CREATE TABLE IF NOT EXISTS guest_disabled (device_id TEXT PRIMARY KEY);
CREATE TABLE IF NOT EXISTS guest_challenges (
    digest BLOB PRIMARY KEY, device_id TEXT NOT NULL, expires INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS guest_challenge_expiry ON guest_challenges(expires);
CREATE TABLE IF NOT EXISTS guest_tokens (
    digest BLOB PRIMARY KEY, device_id TEXT NOT NULL, expires INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS guest_token_expiry ON guest_tokens(expires);
CREATE TABLE IF NOT EXISTS guest_usage (
    operation TEXT NOT NULL, subject TEXT NOT NULL, seconds INTEGER NOT NULL,
    expires INTEGER NOT NULL, used INTEGER NOT NULL,
    PRIMARY KEY(operation, subject, seconds, expires)
) WITHOUT ROWID;
CREATE INDEX IF NOT EXISTS guest_usage_expiry ON guest_usage(expires);
"""


class GuestVoiceStore:
    def __init__(self, path, *, clock=time.time):
        if not path or str(path) == ':memory:':
            raise ValueError('Guest voice requires a persistent SQLite file')
        self.path = Path(path)
        self.clock = clock
        self.limits = _limits()
        self.path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        self._lock = threading.Lock()
        self._db = self._connect()

    def _connect(self):
        db = sqlite3.connect(self.path, timeout=.1, check_same_thread=False)
        try:
            db.execute('PRAGMA journal_mode=WAL')
            db.executescript(_SCHEMA)
            return db
        except sqlite3.Error:
            db.close()
            raise

    def close(self):
        with self._lock:
            if self._db is not None:
                self._db.close()
                self._db = None

    @contextmanager
    def _transaction(self):
        # Transactions contain only local SQL, never await a body or a signature.
        # BEGIN IMMEDIATE serializes check-and-spend across workers and restarts.
        if not self._lock.acquire(timeout=.1):
            raise HTTPException(503, 'guest_store_busy')
        try:
            # Reopen lazily if another app lifespan starts in the same process.
            if self._db is None:
                self._db = self._connect()
            with self._db as db:
                db.execute('BEGIN IMMEDIATE')
                now = int(self.clock())
                db.execute('DELETE FROM guest_usage WHERE expires <= ?', (now,))
                db.execute('DELETE FROM guest_tokens WHERE expires <= ?', (now,))
                db.execute('DELETE FROM guest_challenges WHERE expires <= ?', (now,))
                yield db, now
        except sqlite3.Error:
            raise HTTPException(503, 'guest_store_unavailable') from None
        finally:
            self._lock.release()

    @staticmethod
    def _require_enabled(db, device):
        if db.execute('SELECT 1 FROM guest_disabled WHERE device_id = ?', (device,)).fetchone():
            raise HTTPException(403, 'guest_disabled')

    def _spend(self, db, now, operation, **owners):
        for owner, identity in owners.items():
            for seconds, _ in _WINDOWS:
                limit = self.limits[operation, owner, seconds]
                until = now - now % seconds + seconds
                changed = limit and db.execute(
                    'INSERT INTO guest_usage VALUES (?,?,?,?,1) '
                    'ON CONFLICT(operation,subject,seconds,expires) DO UPDATE SET used=used+1 '
                    'WHERE used < ?',
                    (operation, f'{owner}:{identity}', seconds, until, limit),
                ).rowcount
                if not changed:
                    # Roll back other counters for this rejected operation as well.
                    raise HTTPException(429, 'guest_quota_exceeded',
                                        headers={'Retry-After': str(until - now)})

    def admit_auth(self, source):
        # Count attempts before decoding any client-controlled key material.
        with self._transaction() as (db, now):
            self._spend(db, now, 'auth', **{'ip': source, 'global': '*'})

    def issue_challenge(self, device, digest):
        with self._transaction() as (db, now):
            self._require_enabled(db, device)
            self._spend(db, now, 'auth', device=device)
            db.execute('INSERT INTO guest_challenges VALUES (?,?,?)',
                       (digest, device, now + CHALLENGE_SECONDS))

    def consume_challenge(self, device, digest):
        with self._transaction() as (db, now):
            self._require_enabled(db, device)
            self._spend(db, now, 'auth', device=device)
            # A failed proof for this key also consumes the challenge. Another
            # key cannot consume a challenge bound to the legitimate device.
            return db.execute(
                'DELETE FROM guest_challenges WHERE digest = ? AND device_id = ? AND expires > ?',
                (digest, device, now),
            ).rowcount == 1

    def issue_token(self, device, digest):
        with self._transaction() as (db, now):
            self._require_enabled(db, device)
            db.execute('INSERT INTO guest_tokens VALUES (?,?,?)',
                       (digest, device, now + TOKEN_SECONDS))

    def authorize(self, digest, source, operation):
        with self._transaction() as (db, now):
            row = db.execute('SELECT device_id FROM guest_tokens WHERE digest = ? AND expires > ?',
                             (digest, now)).fetchone()
            if not row:
                raise HTTPException(401, 'invalid_guest_token')
            device = row[0]
            self._require_enabled(db, device)
            if operation != 'stop':
                owners = {'device': device, 'ip': source, 'global': '*'}
                self._spend(db, now, 'api', **owners)
                if operation != 'api':
                    self._spend(db, now, operation, **owners)
            return device

    def set_disabled(self, device, disabled):
        with self._transaction() as (db, _):
            if disabled:
                db.execute('INSERT OR IGNORE INTO guest_disabled VALUES (?)', (device,))
            else:
                # Re-enabling requires fresh proof. Do not resurrect old tokens.
                db.execute('DELETE FROM guest_tokens WHERE device_id = ?', (device,))
                db.execute('DELETE FROM guest_disabled WHERE device_id = ?', (device,))
            db.execute('DELETE FROM guest_challenges WHERE device_id = ?', (device,))
