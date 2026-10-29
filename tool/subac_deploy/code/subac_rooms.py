"""Group Subac rooms: hands out session codes and LiveKit tokens.

The app never holds the LiveKit secret. It asks this service for a ticket,
then joins the LiveKit room with it:

    POST /rooms                {"name": "Axmed", "max_members": 5}
      201 {"code": "K7M2QX", "url": "wss://…/livekit", "token": "…"}
    POST /rooms/{code}/join    {"name": "Cali"}
      200 {"code": "K7M2QX", "url": "wss://…/livekit", "token": "…"}
      404 no such session · 409 full · 422 bad name · 429 slow down
    GET  /healthz

A session *is* a LiveKit room named by its code: LiveKit keeps the count of
who is in and closes the room once everyone has left, so this service keeps
no state of its own and survives restarts.

Configuration (environment):
    LIVEKIT_API_KEY, LIVEKIT_API_SECRET   the pair in livekit.yaml
    LIVEKIT_API_URL      where this service reaches LiveKit (http://127.0.0.1:7880)
    LIVEKIT_PUBLIC_URL   what the app connects to (wss://212.47.78.160/livekit)
    SUBAC_TRUST_FORWARDED=1  take the client address from X-Forwarded-For
                         (only when behind the local reverse proxy)

Run:  uvicorn subac_rooms:app --host 127.0.0.1 --port 8091
"""

from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import threading
import time
import urllib.error
import urllib.request
from collections import deque
from dataclasses import dataclass

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse
from pydantic import BaseModel

CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # no 0/O, 1/I
CODE_LENGTH = 6
CODE_RE = re.compile(rf"^[{CODE_ALPHABET}]{{{CODE_LENGTH}}}$")
MAX_NAME = 40
# The fewest a session can be capped at: Subac takes two.
MIN_MEMBERS = 2


@dataclass(frozen=True)
class Settings:
    api_key: str
    api_secret: str
    api_url: str = "http://127.0.0.1:7880"
    public_url: str = "wss://212.47.78.160/livekit"
    max_members: int = 10
    token_ttl: int = 6 * 3600
    # A room nobody has joined yet closes after this; the host joins at once.
    empty_timeout: int = 600
    # Once everyone has left, the room (and its code) is gone after this.
    departure_timeout: int = 120
    trust_forwarded: bool = False
    # Creates + joins per client address per minute.
    rate_per_minute: int = 30

    @staticmethod
    def from_env() -> "Settings":
        return Settings(
            api_key=os.environ["LIVEKIT_API_KEY"],
            api_secret=os.environ["LIVEKIT_API_SECRET"],
            api_url=os.environ.get("LIVEKIT_API_URL", Settings.api_url),
            public_url=os.environ.get("LIVEKIT_PUBLIC_URL", Settings.public_url),
            trust_forwarded=os.environ.get("SUBAC_TRUST_FORWARDED") == "1",
        )


# ---- tokens -------------------------------------------------------------


def _b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def mint_token(
    settings: Settings,
    *,
    video: dict,
    identity: str = "",
    name: str = "",
    ttl: int | None = None,
    now: float | None = None,
) -> str:
    """A LiveKit access token (HS256 JWT) carrying the [video] grant."""
    now = int(time.time() if now is None else now)
    claims = {
        "iss": settings.api_key,
        "nbf": now - 10,
        "exp": now + (settings.token_ttl if ttl is None else ttl),
        "video": video,
    }
    if identity:
        claims["sub"] = identity
    if name:
        claims["name"] = name
    header = _b64(json.dumps({"alg": "HS256", "typ": "JWT"}).encode())
    body = _b64(json.dumps(claims, separators=(",", ":")).encode())
    signing_input = f"{header}.{body}".encode()
    sig = hmac.new(settings.api_secret.encode(), signing_input, hashlib.sha256)
    return f"{header}.{body}.{_b64(sig.digest())}"


def member_token(settings: Settings, code: str, name: str) -> str:
    """What one person joins the call with: their voice and the session's
    messages, nothing else (no camera, no screen)."""
    return mint_token(
        settings,
        identity=secrets.token_hex(6),
        name=name,
        video={
            "room": code,
            "roomJoin": True,
            "canPublish": True,
            "canSubscribe": True,
            "canPublishData": True,
            "canPublishSources": ["microphone"],
        },
    )


# ---- LiveKit's room API -------------------------------------------------


class LiveKitError(Exception):
    pass


class LiveKitApi:
    """The two RoomService calls this needs, over LiveKit's Twirp JSON API."""

    def __init__(self, settings: Settings):
        self._settings = settings

    def _call(self, method: str, body: dict, video: dict) -> dict:
        token = mint_token(self._settings, video=video, ttl=60)
        request = urllib.request.Request(
            f"{self._settings.api_url}/twirp/livekit.RoomService/{method}",
            data=json.dumps(body).encode(),
            headers={
                "Authorization": f"Bearer {token}",
                "Content-Type": "application/json",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(request, timeout=10) as response:
                return json.loads(response.read() or b"{}")
        except (urllib.error.URLError, OSError, ValueError) as e:
            raise LiveKitError(f"{method}: {e}") from e

    def room(self, code: str) -> dict | None:
        """The live room [code], or None."""
        found = self._call("ListRooms", {"names": [code]}, {"roomList": True})
        for room in found.get("rooms") or []:
            if room.get("name") == code:
                return room
        return None

    def create_room(self, code: str, max_members: int) -> None:
        s = self._settings
        self._call(
            "CreateRoom",
            {
                "name": code,
                "empty_timeout": s.empty_timeout,
                "departure_timeout": s.departure_timeout,
                "max_participants": max_members,
            },
            {"roomCreate": True},
        )


def participants_in(room: dict) -> int:
    # protojson leaves zeros out and may use either field spelling.
    return int(room.get("num_participants") or room.get("numParticipants") or 0)


def cap_of(room: dict, default: int) -> int:
    """How many the room was opened for; [default] if LiveKit leaves it out."""
    return int(room.get("max_participants") or room.get("maxParticipants") or default)


# ---- the service --------------------------------------------------------


class NameBody(BaseModel):
    name: str


class CreateBody(NameBody):
    # Null: as many as the server allows.
    max_members: int | None = None


def clean_name(raw: str) -> str:
    name = " ".join(raw.split())
    if not name or len(name) > MAX_NAME:
        raise HTTPException(422, "name must be 1-40 characters")
    return name


class RateLimiter:
    def __init__(self, per_minute: int):
        self._per_minute = per_minute
        self._hits: dict[str, deque[float]] = {}
        self._lock = threading.Lock()

    def allow(self, key: str, now: float | None = None) -> bool:
        now = time.monotonic() if now is None else now
        with self._lock:
            if len(self._hits) > 10_000:  # forget idle addresses
                for k in [k for k, v in self._hits.items() if not v or now - v[-1] > 60]:
                    del self._hits[k]
            hits = self._hits.setdefault(key, deque())
            while hits and now - hits[0] > 60:
                hits.popleft()
            if len(hits) >= self._per_minute:
                return False
            hits.append(now)
            return True


def create_app(settings: Settings, livekit: LiveKitApi | None = None) -> FastAPI:
    api = livekit or LiveKitApi(settings)
    limiter = RateLimiter(settings.rate_per_minute)
    app = FastAPI(title="Subac rooms", docs_url=None, redoc_url=None, openapi_url=None)

    def client_of(request: Request) -> str:
        if settings.trust_forwarded:
            forwarded = request.headers.get("x-forwarded-for", "")
            if forwarded:
                # The last hop is what our own proxy saw; earlier ones are
                # whatever the client claimed.
                return forwarded.split(",")[-1].strip()
        return request.client.host if request.client else "?"

    def check_rate(request: Request) -> None:
        if not limiter.allow(client_of(request)):
            raise HTTPException(429, "too many requests")

    def ticket(code: str, name: str) -> dict:
        return {
            "code": code,
            "url": settings.public_url,
            "token": member_token(settings, code, name),
        }

    @app.get("/healthz")
    def healthz() -> dict:
        return {"ok": True}

    # Plain `def`: FastAPI runs these on its thread pool, so the blocking
    # calls to LiveKit never stall the event loop.
    @app.post("/rooms", status_code=201)
    def create(body: CreateBody, request: Request) -> dict:
        check_rate(request)
        name = clean_name(body.name)
        cap = settings.max_members if body.max_members is None else body.max_members
        if not MIN_MEMBERS <= cap <= settings.max_members:
            raise HTTPException(
                422, f"max_members must be {MIN_MEMBERS}-{settings.max_members}"
            )
        try:
            for _ in range(5):
                code = "".join(
                    secrets.choice(CODE_ALPHABET) for _ in range(CODE_LENGTH)
                )
                if api.room(code) is None:
                    api.create_room(code, cap)
                    return ticket(code, name)
        except LiveKitError as e:
            raise HTTPException(503, "call server unavailable") from e
        raise HTTPException(503, "no free code")

    @app.post("/rooms/{code}/join")
    def join(code: str, body: NameBody, request: Request) -> dict:
        check_rate(request)
        name = clean_name(body.name)
        code = code.upper()
        if not CODE_RE.match(code):
            raise HTTPException(404, "no such session")
        try:
            room = api.room(code)
        except LiveKitError as e:
            raise HTTPException(503, "call server unavailable") from e
        if room is None:
            raise HTTPException(404, "no such session")
        if participants_in(room) >= cap_of(room, settings.max_members):
            raise HTTPException(409, "session is full")
        return ticket(code, name)

    @app.exception_handler(HTTPException)
    def _error(_: Request, exc: HTTPException) -> JSONResponse:
        return JSONResponse({"error": exc.detail}, status_code=exc.status_code)

    return app


# uvicorn subac_rooms:app — built on first use, so importing this module for
# the tests needs no environment.
def __getattr__(name: str):
    if name == "app":
        return create_app(Settings.from_env())
    raise AttributeError(name)
