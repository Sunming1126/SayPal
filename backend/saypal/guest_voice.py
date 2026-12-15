"""Opt-in proof of possession for guest voice clients, independent of account login."""
import asyncio
import base64
import binascii
import hashlib
import ipaddress
import json
import os
import re
import secrets
import time

from cryptography.exceptions import InvalidSignature, UnsupportedAlgorithm
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from fastapi import HTTPException, Request
from fastapi.responses import JSONResponse

from .guest_voice_store import GuestVoiceStore, TOKEN_SECONDS


_MAX_BODY = 2048
_CHALLENGE = re.compile(r'[A-Za-z0-9_-]{43}')
_BEARER = re.compile(r'(?i:Bearer) ([A-Za-z0-9_-]{43})')
_RTC_PATH = re.compile(r'/rtc/session/[^/]+/(start|stop)')
_NO_STORE = {'Cache-Control': 'no-store'}


def _digest(value):
    return hashlib.sha256(value.encode('ascii')).digest()


def _decode(value, maximum):
    if not isinstance(value, str) or not value or len(value) > maximum:
        raise ValueError('invalid_base64')
    decoded = base64.b64decode(value, validate=True)
    if base64.b64encode(decoded).decode('ascii') != value:
        raise ValueError('noncanonical_base64')
    return decoded


def _device_key(value):
    try:
        data = _decode(value, 124)
        if len(data) != 91:
            raise ValueError('invalid_spki')
        key = serialization.load_der_public_key(data)
        if (not isinstance(key, ec.EllipticCurvePublicKey)
                or not isinstance(key.curve, ec.SECP256R1)
                or key.public_bytes(serialization.Encoding.DER,
                                    serialization.PublicFormat.SubjectPublicKeyInfo) != data):
            raise ValueError('invalid_spki')
        return hashlib.sha256(data).hexdigest(), key
    except (ValueError, binascii.Error, UnsupportedAlgorithm):
        raise HTTPException(400, 'invalid_public_key') from None


def _unique_fields(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise ValueError('duplicate_fields')
    return fields


async def _read_json(request, fields):
    raw = bytearray()
    async for chunk in request.stream():
        if len(raw) + len(chunk) > _MAX_BODY:
            raise HTTPException(413, 'request_too_large')
        raw.extend(chunk)
    if request.headers.get('content-type', '').split(';')[0].strip().lower() != 'application/json':
        raise HTTPException(415, 'expected_json')
    try:
        body = json.loads(raw.decode('utf-8'), object_pairs_hook=_unique_fields)
    except (ValueError, RecursionError):
        raise HTTPException(400, 'invalid_guest_request') from None
    if not isinstance(body, dict) or body.keys() != fields:
        raise HTTPException(400, 'invalid_guest_request')
    return body


class GuestVoice:
    """The public key identifies an installation, not an account or hardware attestation."""

    @classmethod
    def from_env(cls):
        path = os.getenv('SAYPAL_GUEST_DB', '').strip()
        return cls(path, trust_proxy=os.getenv('SAYPAL_GUEST_TRUST_PROXY') == '1') if path else None

    def __init__(self, path, *, trust_proxy=False, clock=time.time):
        self._store = GuestVoiceStore(path, clock=clock)
        self._trust_proxy = trust_proxy

    def close(self):
        self._store.close()

    def _source(self, request):
        if 'origin' in request.headers:
            raise HTTPException(403, 'forbidden')
        # Only enable this behind a proxy that replaces, never appends, X-Real-IP.
        forwarded = request.headers.getlist('x-real-ip') if self._trust_proxy else []
        if len(forwarded) > 1:
            raise HTTPException(400, 'invalid_proxy_address')
        peer = request.client.host if request.client else ''
        try:
            address = ipaddress.ip_address(forwarded[0] if len(forwarded) == 1 else peer)
            address = getattr(address, 'ipv4_mapped', None) or address
            source = address.packed
        except ValueError:
            if forwarded:
                raise HTTPException(400, 'invalid_proxy_address') from None
            # Non-IP transports (e.g. a Unix socket) share one conservative bucket.
            source = b'unknown'
        return hashlib.sha256(source).hexdigest()

    def _challenge(self, body):
        device, _ = _device_key(body['publicKey'])
        challenge = secrets.token_urlsafe(32)
        self._store.issue_challenge(device, _digest(challenge))
        return {'challenge': challenge}

    def _session(self, body):
        device, key = _device_key(body['publicKey'])
        challenge = body['challenge']
        if not isinstance(challenge, str) or not _CHALLENGE.fullmatch(challenge):
            raise HTTPException(400, 'invalid_challenge')
        if not self._store.consume_challenge(device, _digest(challenge)):
            raise HTTPException(401, 'invalid_guest_proof')
        try:
            signature = _decode(body['signature'], 96)
            key.verify(signature, ('saypal-voice-v1\n' + challenge).encode('utf-8'),
                       ec.ECDSA(hashes.SHA256()))
        except (InvalidSignature, ValueError, binascii.Error):
            raise HTTPException(401, 'invalid_guest_proof') from None
        token = secrets.token_urlsafe(32)
        self._store.issue_token(device, _digest(token))
        return {'accessToken': token, 'expiresIn': TOKEN_SECONDS}

    def register(self, api):
        async def exchange(request, fields, handler):
            try:
                await asyncio.to_thread(self._store.admit_auth, self._source(request))
                async with asyncio.timeout(6):
                    body = await _read_json(request, fields)
                result = await asyncio.to_thread(handler, body)
                return JSONResponse(result, headers=_NO_STORE)
            except TimeoutError:
                raise HTTPException(408, 'guest_request_timeout', headers=_NO_STORE) from None
            except HTTPException as error:
                error.headers = {**(error.headers or {}), **_NO_STORE}
                raise

        @api.post('/auth/guest/challenge')
        async def challenge(request: Request):
            return await exchange(request, {'publicKey'}, self._challenge)

        @api.post('/auth/guest/session')
        async def session(request: Request):
            return await exchange(request, {'publicKey', 'challenge', 'signature'}, self._session)

    def _authorize(self, request, operation):
        source = self._source(request)
        headers = request.headers.getlist('authorization')
        match = _BEARER.fullmatch(headers[0]) if len(headers) == 1 else None
        if not match:
            raise HTTPException(401, 'invalid_guest_token')
        return self._store.authorize(_digest(match[1]), source, operation)

    def authorize(self, request_or_ws):
        scope = request_or_ws.scope
        path = getattr(scope.get('route'), 'path', None) or scope['path']
        rtc = _RTC_PATH.fullmatch(path)
        operation = 'api'
        if rtc:
            operation = 'stop' if rtc[1] == 'stop' else 'rtc_start'
        elif path == '/ielts/speaking/transcribe':
            operation = 'transcribe'
        return self._authorize(request_or_ws, operation)

    def authorize_turn(self, ws, kind):
        """Recheck each paid WS command, not every PCM frame or the recording's end."""
        if kind not in ('start', 'text', 'topic', 'translate'):
            raise HTTPException(400, 'invalid_guest_turn')
        return self._authorize(ws, 'transcribe' if kind == 'start' else 'api')

    def set_disabled(self, device_id, disabled=True):
        """Operator-only control. Deliberately not exposed through the HTTP API."""
        if not isinstance(device_id, str) or not re.fullmatch(r'[0-9a-f]{64}', device_id):
            raise ValueError('Invalid guest device ID')
        if type(disabled) is not bool:
            raise ValueError('Expected a boolean')
        self._store.set_disabled(device_id, disabled)
