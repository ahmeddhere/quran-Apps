"""Tests for the Subac rooms service.  Run:  python -m unittest test_subac_rooms"""

from __future__ import annotations

import base64
import hashlib
import hmac
import json
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer

from fastapi.testclient import TestClient

import subac_rooms as sr

SETTINGS = sr.Settings(
    api_key="APIkey",
    api_secret="s" * 40,
    public_url="wss://example.org/livekit",
    rate_per_minute=1000,
)


def _unb64(s: str) -> bytes:
    return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))


def decode(token: str, secret: str = SETTINGS.api_secret) -> dict:
    header, body, sig = token.split(".")
    want = hmac.new(secret.encode(), f"{header}.{body}".encode(), hashlib.sha256)
    assert _unb64(sig) == want.digest(), "bad signature"
    assert json.loads(_unb64(header)) == {"alg": "HS256", "typ": "JWT"}
    return json.loads(_unb64(body))


class FakeLiveKit:
    def __init__(self):
        self.rooms: dict[str, dict] = {}
        self.fail = False

    def room(self, code):
        if self.fail:
            raise sr.LiveKitError("down")
        return self.rooms.get(code)

    def create_room(self, code, max_members):
        if self.fail:
            raise sr.LiveKitError("down")
        self.rooms[code] = {"name": code, "max_participants": max_members}


class TokenTest(unittest.TestCase):
    def test_member_token_grants_voice_and_data_in_one_room_only(self):
        claims = decode(sr.member_token(SETTINGS, "K7M2QX", "Axmed"))
        self.assertEqual(claims["iss"], "APIkey")
        self.assertEqual(claims["name"], "Axmed")
        self.assertRegex(claims["sub"], r"^[0-9a-f]{12}$")
        self.assertEqual(claims["exp"] - claims["nbf"], SETTINGS.token_ttl + 10)
        video = claims["video"]
        self.assertEqual(video["room"], "K7M2QX")
        self.assertTrue(video["roomJoin"] and video["canPublishData"])
        self.assertEqual(video["canPublishSources"], ["microphone"])
        self.assertNotIn("roomAdmin", video)

    def test_every_member_gets_their_own_identity(self):
        a = decode(sr.member_token(SETTINGS, "K7M2QX", "A"))["sub"]
        b = decode(sr.member_token(SETTINGS, "K7M2QX", "B"))["sub"]
        self.assertNotEqual(a, b)


class ServiceTest(unittest.TestCase):
    def setUp(self):
        self.lk = FakeLiveKit()
        self.client = TestClient(sr.create_app(SETTINGS, self.lk))

    def test_create_opens_a_room_and_returns_a_ticket(self):
        r = self.client.post("/rooms", json={"name": "  Axmed   Cali "})
        self.assertEqual(r.status_code, 201)
        body = r.json()
        self.assertRegex(body["code"], sr.CODE_RE.pattern)
        self.assertIn(body["code"], self.lk.rooms)
        self.assertEqual(body["url"], "wss://example.org/livekit")
        claims = decode(body["token"])
        self.assertEqual(claims["name"], "Axmed Cali")
        self.assertEqual(claims["video"]["room"], body["code"])

    def test_join_an_open_room(self):
        code = self.client.post("/rooms", json={"name": "Axmed"}).json()["code"]
        self.lk.rooms[code]["num_participants"] = 3
        r = self.client.post(f"/rooms/{code.lower()}/join", json={"name": "Cali"})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["code"], code)
        self.assertEqual(decode(r.json()["token"])["video"]["room"], code)

    def test_join_unknown_or_malformed_code_is_404(self):
        for code in ["ABCDEF", "abc", "O0O0O0", "ABCDEFG"]:
            r = self.client.post(f"/rooms/{code}/join", json={"name": "Cali"})
            self.assertEqual(r.status_code, 404, code)

    def test_join_a_full_room_is_409(self):
        self.lk.rooms["ABCDEF"] = {"name": "ABCDEF", "numParticipants": 10}
        r = self.client.post("/rooms/ABCDEF/join", json={"name": "Cali"})
        self.assertEqual(r.status_code, 409)

    def test_the_creator_caps_the_session(self):
        code = self.client.post(
            "/rooms", json={"name": "Axmed", "max_members": 3}
        ).json()["code"]
        self.assertEqual(self.lk.rooms[code]["max_participants"], 3)
        self.lk.rooms[code]["num_participants"] = 2
        r = self.client.post(f"/rooms/{code}/join", json={"name": "Cali"})
        self.assertEqual(r.status_code, 200)
        self.lk.rooms[code]["num_participants"] = 3
        r = self.client.post(f"/rooms/{code}/join", json={"name": "Faadumo"})
        self.assertEqual(r.status_code, 409)

    def test_no_cap_given_is_the_most_allowed(self):
        code = self.client.post("/rooms", json={"name": "Axmed"}).json()["code"]
        self.assertEqual(self.lk.rooms[code]["max_participants"], 10)

    def test_cap_out_of_range_is_422(self):
        for cap in [0, 1, 11]:
            r = self.client.post("/rooms", json={"name": "Axmed", "max_members": cap})
            self.assertEqual(r.status_code, 422, cap)

    def test_bad_names_are_422(self):
        for name in ["", "   ", "x" * 41]:
            r = self.client.post("/rooms", json={"name": name})
            self.assertEqual(r.status_code, 422, repr(name))

    def test_livekit_down_is_503(self):
        self.lk.fail = True
        self.assertEqual(self.client.post("/rooms", json={"name": "A"}).status_code, 503)
        self.assertEqual(
            self.client.post("/rooms/ABCDEF/join", json={"name": "A"}).status_code,
            503,
        )

    def test_rate_limit(self):
        settings = sr.Settings(api_key="k", api_secret="s", rate_per_minute=2)
        client = TestClient(sr.create_app(settings, self.lk))
        codes = [client.post("/rooms", json={"name": "A"}).status_code for _ in range(3)]
        self.assertEqual(codes, [201, 201, 429])

    def test_rate_limit_keys_on_the_proxy_seen_address_when_trusted(self):
        settings = sr.Settings(
            api_key="k", api_secret="s", rate_per_minute=1, trust_forwarded=True
        )
        client = TestClient(sr.create_app(settings, self.lk))

        def post(xff: str) -> int:
            return client.post(
                "/rooms", json={"name": "A"}, headers={"X-Forwarded-For": xff}
            ).status_code

        self.assertEqual(post("1.1.1.1"), 201)
        self.assertEqual(post("spoofed, 1.1.1.1"), 429)
        self.assertEqual(post("2.2.2.2"), 201)

    def test_healthz(self):
        self.assertEqual(self.client.get("/healthz").json(), {"ok": True})


class LiveKitApiTest(unittest.TestCase):
    """The Twirp calls, against a stand-in HTTP server."""

    def setUp(self):
        seen = self.seen = []
        rooms = {"rooms": [{"name": "ABCDEF", "num_participants": 2}]}

        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                length = int(self.headers["Content-Length"])
                seen.append(
                    (
                        self.path,
                        self.headers["Authorization"],
                        json.loads(self.rfile.read(length)),
                    )
                )
                out = json.dumps(rooms if self.path.endswith("ListRooms") else {})
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                self.wfile.write(out.encode())

            def log_message(self, *_):
                pass

        self.server = HTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        port = self.server.server_address[1]
        self.api = sr.LiveKitApi(
            sr.Settings(
                api_key="APIkey",
                api_secret=SETTINGS.api_secret,
                api_url=f"http://127.0.0.1:{port}",
            )
        )

    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()

    def test_room_lookup(self):
        room = self.api.room("ABCDEF")
        self.assertEqual(sr.participants_in(room), 2)
        path, auth, body = self.seen[-1]
        self.assertEqual(path, "/twirp/livekit.RoomService/ListRooms")
        self.assertEqual(body, {"names": ["ABCDEF"]})
        grant = decode(auth.removeprefix("Bearer "))["video"]
        self.assertEqual(grant, {"roomList": True})
        self.assertIsNone(self.api.room("ZZZZZZ"))

    def test_create_room_sets_the_cap_and_timeouts(self):
        self.api.create_room("K7M2QX", 4)
        path, auth, body = self.seen[-1]
        self.assertEqual(path, "/twirp/livekit.RoomService/CreateRoom")
        self.assertEqual(body["name"], "K7M2QX")
        self.assertEqual(body["max_participants"], 4)
        self.assertEqual(body["departure_timeout"], 120)
        grant = decode(auth.removeprefix("Bearer "))["video"]
        self.assertEqual(grant, {"roomCreate": True})

    def test_unreachable_livekit_is_a_livekit_error(self):
        api = sr.LiveKitApi(
            sr.Settings(api_key="k", api_secret="s", api_url="http://127.0.0.1:9")
        )
        with self.assertRaises(sr.LiveKitError):
            api.room("ABCDEF")


if __name__ == "__main__":
    unittest.main()
