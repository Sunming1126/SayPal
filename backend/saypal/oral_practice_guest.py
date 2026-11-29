"""Issue room credentials for the original oral-practice client in guest mode."""

import hashlib
import hmac
import os
import time
from uuid import UUID

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

from .rtc_gateway import issue_rtc_token


app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
_app_id = os.environ["ORAL_PRACTICE_VOLC_APP_ID"]
_app_key = os.environ["ORAL_PRACTICE_VOLC_RTC_APP_KEY"]
_guest_namespace = os.getenv(
    "ORAL_PRACTICE_GUEST_NAMESPACE", "saypal:oral-practice:guest:"
).encode()
_bootstrap_origin = os.getenv("ORAL_PRACTICE_GUEST_BOOTSTRAP_ORIGIN", "").rstrip("/")


class GuestBootstrapRequest(BaseModel):
    client_id: UUID


def _bootstrap_from_origin(
    user_id: str, room_id: str, client_id: UUID
) -> dict[str, str | int]:
    try:
        with httpx.Client(base_url=_bootstrap_origin, timeout=4.0) as client:
            path = f"/users/{user_id}/bootstrap"
            params = {"client_id": str(client_id)}
            response = client.get(path, params=params)
            if response.status_code == 400:
                status = response.json()
                if status.get("error") == "missing_credentials" and status.get(
                    "missing", {}
                ).get("rtc_room_id"):
                    client.put(
                        f"/users/{user_id}/credentials",
                        json={"rtc_room_id": room_id},
                    ).raise_for_status()
                    response = client.get(path, params=params)
            response.raise_for_status()
            body = response.json()
            app_id = body["app_id"]
            token = body["user_rtc_token"]
            expires_at = int(body["token"]["token_expire_time_s"])
            if (
                body["user_id"] != user_id
                or body["room_id"] != room_id
                or not isinstance(app_id, str)
                or not app_id
                or not isinstance(token, str)
                or not token.startswith("001" + app_id)
                or expires_at <= time.time() + 30
            ):
                raise ValueError("Unexpected guest credentials")
            return {
                "user_id": user_id,
                "room_id": room_id,
                "app_id": app_id,
                "user_rtc_token": token,
                "expires_at": expires_at,
            }
    except (httpx.HTTPError, ValueError, AttributeError, KeyError, TypeError):
        raise HTTPException(status_code=502, detail="Guest RTC setup failed") from None


@app.post("/bootstrap")
def bootstrap(request: GuestBootstrapRequest) -> dict[str, str | int]:
    guest = hmac.new(
        _app_key.encode(),
        _guest_namespace + request.client_id.bytes,
        hashlib.sha256,
    ).hexdigest()[:24]
    user_id = f"saypal_guest_{guest}"
    room_id = f"room_{user_id}"
    if _bootstrap_origin:
        return _bootstrap_from_origin(user_id, room_id, request.client_id)
    expires_at = int(time.time()) + 30 * 60
    return {
        "user_id": user_id,
        "room_id": room_id,
        "app_id": _app_id,
        "user_rtc_token": issue_rtc_token(
            app_id=_app_id,
            app_key=_app_key,
            room_id=room_id,
            user_id=user_id,
            expires_at=expires_at,
        ),
        "expires_at": expires_at,
    }
