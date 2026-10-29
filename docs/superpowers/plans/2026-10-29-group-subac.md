# Group Subac — design and plan

Subac today is one reader and a recorded reciter on one phone
(`lib/features/subac/`). Group Subac lets **2–10 people in different places**
recite one range together over a **live voice call**, taking **one ayah each in
a fixed rotation**, from memory, with the reciting phone's AI listening exactly
as in solo Subac.

## Agreed requirements

| Decision | Choice |
|---|---|
| Voice | Live: everyone hears everyone |
| Group size | 2–10 |
| Turns | Round-robin, one ayah per person, in join order |
| Mode | Memorisation: the turn's ayah is hidden; the reciter's phone listens (AI) and every phone sees words appear as they are said right |
| Joining | 6-character code or link + a display name, no accounts |
| Transport | LiveKit (voice + data channel), self-hosted on `212.47.78.160` |

Defaults chosen (change if wrong): the creator is the **host** — picks the
range, starts, and can skip a member. A member who leaves or drops is removed
from the rotation and their turn passes on.

**If the host drops, the session carries on.** Every phone holds the last
state, which names the host and the member order. When the transport reports
the host gone, the next member after the host in that order takes over: it
builds its own `GroupSubacHost` from the last state, removes the old host from
the rotation, and publishes the state with itself as host and the version
bumped. No vote or extra message is needed — every phone picks the same
successor from the same order. A host who comes back rejoins as an ordinary
member. Should two phones briefly both act as host (a split network), the
state with the higher version wins and the other phone steps down.

## Architecture

```
 server 212.47.78.160                     every phone
 ┌────────────────────────┐   token   ┌─────────────────────────────────┐
 │ subac-rooms (HTTP)     │──────────▶│ GroupSubacRoom (LiveKit)        │
 │  POST /subac/rooms     │           │   implements GroupSubacTransport│
 │  POST /subac/rooms/    │           └──────────────┬──────────────────┘
 │       {code}/join      │                          │ messages
 ├────────────────────────┤  voice+data  ┌───────────▼──────────────────┐
 │ LiveKit server         │◀────────────▶│ GroupSubacController         │
 └────────────────────────┘              │  (+ GroupSubacHost on host)  │
                                         └───────────┬──────────────────┘
                                                     │ SubacView
                                         reader page: curtain, word marks
```

* **The host's phone is the referee.** `GroupSubacHost` is a pure turn engine
  that runs only there and publishes `GroupSubacState` (range, member order,
  current ayah, whose turn, what is revealed) with a rising `version`. Every
  phone, the host's included, renders only what the last state says, so all
  screens agree.
* **The reciting phone owns its turn.** It runs `SubacRecall` + the ear,
  broadcasts word marks while listening (`words`), and ends the turn with
  `turnDone` (grade). Only the host advances.
* **Transport is an interface** (`GroupSubacTransport`) so everything above it
  is tested with an in-memory hub; LiveKit is one implementation.

### Messages (JSON over the LiveKit data channel, field `t` = type)

| `t` | From | Body |
|---|---|---|
| `state` | host | the full `GroupSubacState` |
| `words` | reciter | ayah index + one status per word |
| `turnDone` | reciter | ayah index + grade (none for a timed turn) |

A host skipping a silent member needs no message of its own: the host's
engine moves on and the next `state` says so.

Full state on every change (not deltas): it is small (≤10 members, two
positions, a few ints) and a phone that missed one message is corrected by
the next.

### Reuse of the reader page

The reader reads `isRevealed`, `hiddenWordsOf`, `marks`, `grades`,
`currentAyah` and `phase` from `SubacController`. Phase 3 extracts these into
a `SubacView` interface that both controllers implement, so the curtain, the
word covers and the rings work unchanged for a group session.

## Known risk: one microphone, two users

On the reciting phone the mic must feed both the voice call and the AI ear.
The spike on 2026-10-29 confirmed `record` alone works on the SM-A145P but
could not test LiveKit (phone on mobile data, no shared network) — **still
open**. Mitigation already in the code: `SubacController` falls back to a
timed turn whenever the ear cannot start, and group turns do the same, so a
group session never blocks on it. Phase 5 tries the proper fix (feed the
WebRTC capture to the ear, `setSamplesReadyCallback` on Android).

## Phases

1. **Domain (pure Dart, no new dependencies)** — new files only, in
   `lib/features/subac/group/`:
   * `group_subac_state.dart` — `GroupMember`, `GroupSubacPhase`,
     `GroupSubacState` (including `hostId`) with JSON.
   * `group_subac_message.dart` — the three messages, encode/decode.
   * `group_subac_transport.dart` — the transport interface.
   * `group_subac_host.dart` — the turn engine: start, turn done, skip,
     member left/joined, completion, and resuming from a received state
     (for host handover).
   * `group_subac_controller.dart` — per-phone `ChangeNotifier`: mirrors
     state, says whose turn it is, reveal rules, word marks, grades; owns the
     host engine on the host's phone, and takes it over when it is next in
     line after a host who dropped.
   * Tests in `test/subac/group/` with an in-memory hub of several phones.
2. **Server** — `subac-rooms` endpoints (code generation, LiveKit token
   minting with the API secret kept on the server, room cap 10, expiry) next
   to the existing FastAPI service; LiveKit server with TURN on the same host.

   *Built 2026-10-29, not yet deployed:* `tool/subac_deploy/` (see its
   README). The rooms service is its own small FastAPI app rather than part
   of quran-image, so installing it never touches the deployed `server.py`.
   It keeps no state: a session is a LiveKit room named by its code, and
   LiveKit counts who is in and closes it once empty. `install.sh` is run by
   hand on the server (SSH there takes a password). No TURN yet: phones that
   cannot reach UDP fall back to TCP 7881; add TURN/TLS if a carrier blocks
   both.
3. **Reader integration** — `SubacView` interface; reader provides whichever
   controller is active. Touches `subac_controller.dart` and
   `quran_reader_screen.dart`, which currently carry uncommitted work from
   another branch of effort: do this after that work is committed.

   *Done 2026-10-29* (that work committed first, as its own WIP commit):
   `SubacView` (`subac/domain/`), answered by both controllers; the
   curtain (`AyahHighlightLayer`) and the page tracker read it, so the
   reader shows a group session exactly as a solo one.
   `QuranReaderScreen(groupSubac:)` provides the group controller, floats
   `GroupSubacReaderCard` in the Subac slot, and runs `GroupSubacReciter`:
   this phone's ear on its own turns, with solo Subac's tries, hints and
   silence rules, publishing words and ending the turn with its grade; no
   mic or model means the turn ends by hand (✓ / Done). The session screen
   opens the Mushaf by itself when the host starts. Entry point: a "Subac
   together" card in Adawaat. Left over:
   * UI text still in `group_subac_strings.dart`, not yet in the ARB files.
   * Untested on phones: whether the ear and the LiveKit call can share the
     mic is Phase 5's question.
4. **LiveKit transport + UI** — add `livekit_client`; `GroupSubacRoom`;
   create/join sheet (code, name), lobby (member list, host's Start), turn
   banner ("Cali's turn", "Your turn"), share link.

   *Done 2026-10-29:* `GroupSubacRoom` (LiveKit, topic `subac`),
   `GroupSubacRoomsClient` (`SUBAC_ROOMS_URL`, default
   `https://212.47.78.160/subac`), `GroupSubacStartScreen` (name, Surah,
   create / join by code) and `GroupSubacSessionScreen` (lobby with code,
   copy and share; turn banner; Done for the reciter, Skip for the host;
   summary). The microphone opens on this phone's turn and closes after it;
   the app-bar button overrides until the next turn. Until Phase 3, the
   reciter taps Done instead of the AI ending the turn. Left over:
   * No entry point yet — it goes in with Phase 3, since the reader and the
     Tools screen both carry other uncommitted work.
   * UI text lives in `group_subac_strings.dart` (en/so/ar) while the ARB
     files carry other uncommitted work; move it to `app_*.arb` after.
   * `BLUETOOTH_CONNECT` is not in the merged manifest; add it if Bluetooth
     headsets misroute on Android 12+.
   * Untested against a real server — needs Phase 2.
5. **Mic** — feed the call's capture to the ear; keep the timed fallback.

Each phase ends with `flutter analyze` and `flutter test` green.
