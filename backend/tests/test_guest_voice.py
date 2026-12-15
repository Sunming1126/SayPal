import base64
import hashlib
import os
import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from pathlib import Path
from unittest.mock import patch

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi import FastAPI, HTTPException, Request, WebSocket
from fastapi.testclient import TestClient

from saypal.guest_voice import GuestVoice


_CHALLENGE = '/auth/guest/challenge'
_SESSION = '/auth/guest/session'
_START = '/rtc/session/room1/start'
_STOP = '/rtc/session/room1/stop'
_TRANSCRIBE = '/ielts/speaking/transcribe'


def _b64(value):
    return base64.b64encode(value).decode('ascii')


def _spki(private_key):
    return private_key.public_key().public_bytes(
        serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo,
    )


def _proof(key, challenge, prefix=b'saypal-voice-v1\n'):
    signature = key.sign(prefix + challenge.encode('utf-8'), ec.ECDSA(hashes.SHA256()))
    return {'publicKey': _b64(_spki(key)), 'challenge': challenge, 'signature': _b64(signature)}


def _bearer(token):
    return {'Authorization': 'Bearer ' + token}


def _app(guest):
    api = FastAPI()
    guest.register(api)

    @api.post('/translate')
    @api.post('/ielts/speaking/transcribe')
    @api.post('/rtc/session/{session_id}/start')
    @api.post('/rtc/session/{session_id}/stop')
    async def check(request: Request):
        return {'device': guest.authorize(request)}

    @api.websocket('/chat/voice')
    async def chat(ws: WebSocket):
        await ws.accept()
        try:
            await ws.send_text(guest.authorize(ws))
            while (kind := await ws.receive_text()) != 'close':
                await ws.send_text(guest.authorize_turn(ws, kind))
        except HTTPException as error:
            await ws.send_text(str(error.status_code))
        await ws.close()

    return api


class GuestVoiceTest(unittest.TestCase):
    def setUp(self):
        folder = self.enterContext(tempfile.TemporaryDirectory())
        self.db = Path(folder) / 'auth.sqlite3'
        self.now = 86400 * 20000 + 30
        self.key = ec.generate_private_key(ec.SECP256R1())
        self.device = hashlib.sha256(_spki(self.key)).hexdigest()
        self.setup_service()

    def setup_service(self, *, trust_proxy=False, **limits):
        settings = {'SAYPAL_GUEST_' + key: str(value) for key, value in limits.items()}
        with patch.dict(os.environ, settings):
            self.guest = self.enterContext(closing(GuestVoice(
                self.db, trust_proxy=trust_proxy, clock=lambda: self.now,
            )))
        self.client = self.enterContext(TestClient(_app(self.guest)))

    def challenge(self, key=None):
        reply = self.client.post(_CHALLENGE, json={'publicKey': _b64(_spki(key or self.key))})
        self.assertEqual(reply.status_code, 200, reply.text)
        self.assertEqual(reply.headers['cache-control'], 'no-store')
        value = reply.json()['challenge']
        self.assertRegex(value, r'^[a-zA-Z0-9_-]{43}$')
        return value

    def token(self, key=None):
        key = key or self.key
        reply = self.client.post(_SESSION, json=_proof(key, self.challenge(key)))
        self.assertEqual(reply.status_code, 200, reply.text)
        self.assertEqual(reply.headers['cache-control'], 'no-store')
        data = reply.json()
        self.assertEqual(set(data), {'accessToken', 'expiresIn'})
        self.assertEqual(data['expiresIn'], 1800)
        return data['accessToken']

    def test_explicit_opt_in_and_only_hashes_survive_restart(self):
        with patch.dict(os.environ, SAYPAL_GUEST_DB=' '):
            self.assertIsNone(GuestVoice.from_env())
        with patch.dict(os.environ, SAYPAL_GUEST_DB=str(self.db), SAYPAL_GUEST_TRUST_PROXY='1'):
            with closing(GuestVoice.from_env()) as configured:
                self.assertIsInstance(configured, GuestVoice)
        challenge = self.challenge()
        with closing(sqlite3.connect(self.db)) as db:
            digest = db.execute('SELECT digest FROM guest_challenges').fetchone()[0]
            self.assertEqual(digest, hashlib.sha256(challenge.encode()).digest())
        self.setup_service()
        token = self.client.post(_SESSION, json=_proof(self.key, challenge)).json()['accessToken']
        with closing(sqlite3.connect(self.db)) as db:
            row = db.execute('SELECT digest,device_id FROM guest_tokens').fetchone()
            self.assertEqual(row, (hashlib.sha256(token.encode()).digest(), self.device))
        self.assertNotIn(token.encode(), self.db.read_bytes())
        self.guest.close()
        self.guest.close()
        self.assertEqual(self.client.post('/translate', headers=_bearer(token)).status_code, 200)
        self.setup_service()
        for value in (token, self.token()):
            reply = self.client.post('/translate', headers=_bearer(value))
            self.assertEqual(reply.json(), {'device': self.device})

    def test_bound_key_failed_proof_replay_and_wrong_domain(self):
        other = ec.generate_private_key(ec.SECP256R1())
        challenge = self.challenge()
        self.assertEqual(self.client.post(_SESSION, json=_proof(other, challenge)).status_code, 401)
        payload = _proof(self.key, challenge)
        wrong = {**payload, 'signature': _proof(other, challenge)['signature']}
        self.assertEqual(self.client.post(_SESSION, json=wrong).status_code, 401)
        self.assertEqual(self.client.post(_SESSION, json=payload).status_code, 401)
        wrong_domain = _proof(self.key, self.challenge(), prefix=b'saypal-voice-v1\\n')
        self.assertEqual(self.client.post(_SESSION, json=wrong_domain).status_code, 401)
        valid = _proof(self.key, self.challenge())
        self.assertEqual(self.client.post(_SESSION, json=valid).status_code, 200)
        self.assertEqual(self.client.post(_SESSION, json=valid).status_code, 401)

    def test_atomic_exchange_across_workers(self):
        proof = _proof(self.key, self.challenge())
        previous = self.client
        self.setup_service()
        with ThreadPoolExecutor(2) as pool:
            calls = [pool.submit(client.post, _SESSION, json=proof) for client in (previous, self.client)]
            self.assertEqual(sorted(call.result().status_code for call in calls), [200, 401])

    def test_parallel_workers_cannot_overspend_last_request(self):
        self.setup_service(API_GLOBAL_DAY=1)
        headers = _bearer(self.token())
        previous = self.client
        self.setup_service(API_GLOBAL_DAY=1)
        with ThreadPoolExecutor(2) as pool:
            calls = [pool.submit(client.post, '/translate', headers=headers)
                     for client in (previous, self.client)]
            self.assertEqual(sorted(call.result().status_code for call in calls), [200, 429])

    def test_app_opt_in_legacy_compatibility_and_repeated_lifespan(self):
        class TranslationStub:
            def missing(self):
                return []

            async def translate_text(self, _text, *, target):
                return 'hello'

        data = {'text': '你好', 'target': 'en'}
        with patch.dict(os.environ, SAYPAL_GUEST_DB='', SAYPAL_CHAT_TOKEN='legacy-test'):
            from saypal.app import create_app
            with TestClient(create_app(TranslationStub())) as client:
                self.assertEqual(client.post(_CHALLENGE, json={}).status_code, 404)
                self.assertEqual(client.post('/translate', json=data).status_code, 403)
        path = self.db.with_name('integration.sqlite3')
        with patch.dict(os.environ, SAYPAL_GUEST_DB=str(path), SAYPAL_CHAT_TOKEN='legacy-test',
                        SAYPAL_GUEST_API_GLOBAL_DAY='2'):
            api = create_app(TranslationStub())
            with TestClient(api) as client:
                self.assertEqual(client.post('/translate', json=data).status_code, 401)
                result = client.post(_CHALLENGE, json={'publicKey': _b64(_spki(self.key))})
                proof = _proof(self.key, result.json()['challenge'])
                headers = _bearer(client.post(_SESSION, json=proof).json()['accessToken'])
                self.assertEqual(client.post('/translate', headers=headers, json=data).status_code, 200)
            with TestClient(api) as client:
                self.assertEqual(client.post('/translate', headers=headers, json=data).status_code, 200)
                self.assertEqual(client.post('/translate', headers=headers, json=data).status_code, 429)
                legacy = client.post('/translate', headers=_bearer('legacy-test'), json=data)
                self.assertEqual(legacy.status_code, 200)

    def test_challenge_and_access_token_expiry(self):
        proof = _proof(self.key, self.challenge())
        self.now += 120
        self.assertEqual(self.client.post(_SESSION, json=proof).status_code, 401)
        token = self.token()
        self.now += 1799
        self.assertEqual(self.client.post('/translate', headers=_bearer(token)).status_code, 200)
        self.now += 1
        self.assertEqual(self.client.post('/translate', headers=_bearer(token)).status_code, 401)
        self.assertNotEqual(token, self.token())

    def test_reject_origin_invalid_keys_signatures_and_oversized_or_ambiguous_json(self):
        public = _b64(_spki(self.key))
        for url in (_CHALLENGE, _SESSION):
            reply = self.client.post(url, headers={'Origin': 'https://example.test'}, json={})
            self.assertEqual(reply.status_code, 403)
            self.assertEqual(reply.headers['cache-control'], 'no-store')
            self.assertEqual(self.client.post(url, content=b'x' * 2049).status_code, 413)
        for key in (None, {}, 'bad!', public + '=', _b64(_spki(ec.generate_private_key(ec.SECP384R1()))),
                    _b64(b'\x00' * 91), _b64(_spki(ec.generate_private_key(ec.SECP256K1())))):
            self.assertEqual(self.client.post(_CHALLENGE, json={'publicKey': key}).status_code, 400)
        headers = {'Content-Type': 'application/json; charset=utf-8'}
        for text in ('[0]', '{"publicKey":"abc","publicKey":"' + public + '"}', '{', 'null'):
            self.assertEqual(self.client.post(_CHALLENGE, headers=headers, content=text).status_code, 400)
        self.assertEqual(self.client.post(_CHALLENGE, json={'publicKey': public, 'extra': 'x'}).status_code, 400)
        invalid = {**_proof(self.key, self.challenge()), 'signature': 'not+base64!'}
        self.assertEqual(self.client.post(_SESSION, json=invalid).status_code, 401)
        token = self.token()
        for headers in ({}, {'Authorization': 'Basic invalid'}, _bearer('x' * 43), _bearer(token + 'k'),
                        [('Authorization', 'Bearer ' + token), ('Authorization', 'Bearer ' + token)]):
            self.assertEqual(self.client.post('/translate', headers=headers).status_code, 401)
        reply = self.client.post('/translate', headers={**_bearer(token), 'Origin': ''})
        self.assertEqual(reply.status_code, 403)

    def test_disabling_one_installation_survives_restart_and_restoring_requires_new_proof(self):
        current = _bearer(self.token())
        other = _bearer(self.token(ec.generate_private_key(ec.SECP256R1())))
        old = _proof(self.key, self.challenge())
        self.guest.set_disabled(self.device)
        self.setup_service()
        self.assertEqual(self.client.post(_STOP, headers=current).status_code, 403)
        self.assertEqual(self.client.post(_SESSION, json=old).status_code, 403)
        blocked = self.client.post(_CHALLENGE, json={'publicKey': old['publicKey']})
        self.assertEqual(blocked.status_code, 403)
        self.assertEqual(self.client.post('/translate', headers=other).status_code, 200)
        self.guest.set_disabled(self.device, False)
        self.assertEqual(self.client.post(_SESSION, json=old).status_code, 401)
        self.assertEqual(self.client.post('/translate', headers=current).status_code, 401)
        self.assertEqual(self.client.post('/translate', headers=_bearer(self.token())).status_code, 200)

    def test_device_rate_limit_persists_over_token_refresh_and_expires_on_utc_day_boundary(self):
        self.setup_service(API_DEVICE_MINUTE=1, API_DEVICE_DAY=2)
        headers = _bearer(self.token())
        self.assertEqual(self.client.post('/translate', headers=headers).status_code, 200)
        headers = _bearer(self.token())
        limited = self.client.post('/translate', headers=headers)
        self.assertEqual(limited.status_code, 429)
        self.assertEqual(limited.headers['retry-after'], '30')
        self.now += 60
        self.assertEqual(self.client.post('/translate', headers=headers).status_code, 200)
        self.now += 60
        self.assertEqual(self.client.post('/translate', headers=headers).status_code, 429)
        self.now += 86400
        self.assertEqual(self.client.post('/translate', headers=_bearer(self.token())).status_code, 200)

    def test_proxy_is_opt_in_and_ignores_untrusted_forwarded_for(self):
        self.setup_service(API_IP_MINUTE=1)
        common = _bearer(self.token())
        first = {**common, 'X-Real-IP': '192.0.2.1'}
        second = {**common, 'X-Real-IP': '192.0.2.2'}
        self.assertEqual(self.client.post('/translate', headers=first).status_code, 200)
        self.assertEqual(self.client.post('/translate', headers=second).status_code, 429)
        self.setup_service(trust_proxy=True, API_IP_MINUTE=1)
        self.assertEqual(self.client.post('/translate', headers=first).status_code, 200)
        self.assertEqual(self.client.post('/translate', headers=second).status_code, 200)
        mapped = {**common, 'X-Real-IP': '::ffff:192.0.2.1', 'X-Forwarded-For': '192.0.2.3'}
        self.assertEqual(self.client.post('/translate', headers=mapped).status_code, 429)
        bad = {**common, 'X-Real-IP': 'not an ip'}
        self.assertEqual(self.client.post('/translate', headers=bad).status_code, 400)

    def test_global_cap_across_installations_and_sources_and_exempt_stop(self):
        self.setup_service(trust_proxy=True, API_GLOBAL_DAY=1)
        first = {**_bearer(self.token()), 'X-Real-IP': '192.0.2.1'}
        second = {**_bearer(self.token(ec.generate_private_key(ec.SECP256R1()))), 'X-Real-IP': '192.0.2.2'}
        self.assertEqual(self.client.post(_START, headers=first).status_code, 200)
        self.setup_service(trust_proxy=True, API_GLOBAL_DAY=1)
        self.assertEqual(self.client.post(_TRANSCRIBE, headers=second).status_code, 429)
        self.assertEqual(self.client.post(_STOP, headers=first).status_code, 200)
        self.assertEqual(self.client.post(_STOP).status_code, 401)

    def test_expensive_operation_caps_and_atomic_quota_rollback(self):
        self.setup_service(API_DEVICE_DAY=3, RTC_START_DEVICE_DAY=1, TRANSCRIBE_DEVICE_DAY=1)
        headers = _bearer(self.token())
        for path in (_START, _TRANSCRIBE):
            self.assertEqual(self.client.post(path, headers=headers).status_code, 200)
            self.assertEqual(self.client.post(path, headers=headers).status_code, 429)
        self.assertEqual(self.client.post('/translate', headers=headers).status_code, 200)
        self.assertEqual(self.client.post('/translate', headers=headers).status_code, 429)
        self.assertEqual(self.client.post(_STOP, headers=headers).status_code, 200)

    def test_auth_admission_is_limited_even_for_invalid_bodies(self):
        self.setup_service(AUTH_IP_MINUTE=1)
        self.assertEqual(self.client.post(_CHALLENGE, json={}).status_code, 400)
        self.assertEqual(self.client.post(_SESSION, json={}).status_code, 429)

    def test_websocket_turns_recheck_expiry_and_share_transcription_budget(self):
        self.setup_service(TRANSCRIBE_DEVICE_DAY=1)
        headers = _bearer(self.token())
        with self.client.websocket_connect('/chat/voice', headers=headers) as ws:
            self.assertEqual(ws.receive_text(), self.device)
            for kind in ('text', 'topic', 'translate', 'start'):
                ws.send_text(kind)
                self.assertEqual(ws.receive_text(), self.device)
            ws.send_text('start')
            self.assertEqual(ws.receive_text(), '429')
        with self.client.websocket_connect('/chat/voice', headers=headers) as ws:
            self.assertEqual(ws.receive_text(), self.device)
            self.now += 1800
            ws.send_text('text')
            self.assertEqual(ws.receive_text(), '401')
