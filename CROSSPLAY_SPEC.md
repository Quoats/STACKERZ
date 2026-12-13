# Crossplay spec: browser + download, one online mode

Goal: anyone can play online with anyone, whether they're in the browser (PC or phone, at
quoats.github.io/STACKERZ) or on the downloaded game, as long as they're on the same version.

Status: spec only, nothing built yet. One decision is open (see "Open question").

---

## Where things stand today

- **The download** goes online with ENet (UDP) through `Net.host(port)` / `Net.join(ip, port)`.
  The host opens port 7777 with UPnP, and friends type the host's IP.
- **The browser has no online mode at all.** `lobby.gd:281` hides Online Play on web, because a
  browser page can't open or reach raw UDP ports. A page served over https can't use plain `ws://`
  to someone's home IP either.
- Above the transport, everything already works on both: the lobby roster, lockstep, the round
  file transfer, desync hashes, and the 24-player roster all go through Godot's `MultiplayerPeer`
  and `@rpc`. None of it is ENet-specific, except `_say_goodbye()` and the ping readout.
- **Versions are already checked.** `_hello` sends `PROTOCOL` + `BuildInfo.ID`, and the host
  refuses a mismatch (`net.gd:326`). `export_beta.py` exports the download and the web build in
  one run, so both carry the same build ID. "Same version" therefore already means
  "same build", which is what lockstep needs.

So crossplay is mainly a **new transport that both builds can use**, plus a check that the
simulation comes out bit-identical in the browser and the download.

---

## 1. Transport: a relay with room codes

Every copy connects **out** to one relay over secure WebSocket:
`wss://quoats.xyz/play`. That goes through the Cloudflare tunnel that already serves the site,
and Cloudflare tunnels carry WebSockets.

- **Host:** "Host online", and the relay hands back a room code (5 letters, no look-alike
  letters: `KQ7MX`). The code shows big in the lobby.
- **Join:** "Join online", type the code, and you're in.
- Nobody opens ports, nobody types IPs, and UPnP isn't needed. It works behind any router, on
  school/phone networks, and from a browser.
- **The relay only forwards bytes.** The host's game is still peer 1 and still decides
  everything, exactly as now. The relay never runs game logic, so it can't desync anything.

### Why a relay, not WebRTC peer-to-peer

- WebRTC still needs a signalling server and STUN.
- It also needs a TURN relay for the many networks where peer-to-peer fails, so we'd need a
  relay anyway.
- The download would need the `webrtc-native` GDExtension added on top.
- Peer-to-peer could come later as an upgrade, using the same room codes.

### Game side (`scripts/net/`)

- **New `relay_peer.gd`:** a `MultiplayerPeerExtension` built on `WebSocketPeer`.
  `WebSocketPeer` is built into every Godot export, including web.
  - It frames each packet as `[u8 kind][u32 peer id][payload]`.
  - It reports peer connects and disconnects from relay messages.
  - Because it is a MultiplayerPeer, **every existing `@rpc` and `Lockstep` call works
    unchanged.**
  - The channel stays reliable and ordered: WebSocket is TCP, which `Lockstep.drop()` relies on.
- **`net.gd`:**
  - Add `host_online()` and `join_code(code)` next to `host()` and `join()`. They set
    `multiplayer.multiplayer_peer` to a RelayPeer.
  - Add `Mode` info for "online via code" vs "direct".
  - Generalise `_say_goodbye()`: for a RelayPeer, send a LEAVE and wait for the socket to
    flush, instead of waiting on ENet links.
  - The ping readout uses the host's own ping RPCs (`_pings` already exists), not ENet
    statistics.
- **Keep ENet direct-IP on the download** as "LAN / direct" for same-house play: lowest
  latency, and no internet needed. The browser gets only the code mode.
- **`lobby.gd`:**
  - Show Online Play on web.
  - The page becomes: Host online · Join with code · (download only) Direct IP / LAN.
  - The room code shows in the lobby header while hosting, and phones get a tap-to-copy button.
  - Typing a code with a controller or on a phone uses the existing name-editor letter picker.

### Relay server (`QuoatsSite/relay.js`, started from `server.js`)

- **The WebSocket upgrade** is handled by hand on the existing `http` server, so there are no
  new npm dependencies (the site has none today). The path is `/play`.
- **Messages (binary):**

  | Message | Direction | Meaning |
  |---|---|---|
  | `HOST build` | client → relay | Open a room. The relay replies `ROOM code`. |
  | `JOIN code build` | client → relay | Join a room. The relay replies `WELCOME id`, or `NOPE reason`. |
  | `TO id data` | client → relay | Forward data to one peer. |
  | `FROM id data` | relay → client | Data forwarded from a peer. |
  | `PEER+ id` / `PEER- id` | relay → host | A guest arrived or left. |

- **Version check up front:** the relay compares the joiner's build to the room's and answers
  something like "That room is on v13, you're on v12: refresh the page / download the update",
  before anything starts. The in-game `_hello` check stays as the final word.
- **Rooms and limits:**
  - 24 players a room.
  - Messages up to 1 MB, with level files chunked if needed.
  - Per-connection rate limits.
  - A room closes when its host leaves, and an empty room expires after 2 minutes.
  - A ping every 25 s, because the Cloudflare tunnel drops sockets idle for 100 s.
- **Nothing is stored:** no accounts, no logs of who played. A room is just sockets in memory.
- **Optional:** a public "open rooms" list later. Not in v1: codes only.

---

## 2. Same version, everywhere

- **Publishing:** `export_beta.py --publish-web` already builds the zip and the web build
  together. Rule from now on: **never publish one without the other.** The script already does
  this, so keep it that way.
- **Browser caching:** the web build has a service worker that can keep serving an old copy.
  - On load, the page compares its build ID with a tiny `version.json` published alongside it.
  - If they differ, it shows "New version: tap to update" and clears the cache.
  - The relay's "you're on v12" message also tells browser players to refresh.
- **The download:** the version mismatch message says where to get the new zip. An in-game
  update check is a possible later step, not part of this.

---

## 3. The big risk: will the browser and the download simulate identically?

Lockstep only works if every machine computes the exact same numbers.

- **Same compiler (fine):** all machines run the same GDScript, so plain `+ - * /` on floats is
  IEEE and identical.
- **Different maths libraries (the risk):** the download uses Windows' maths library, and the
  browser (WebAssembly) uses Emscripten's. `sin`, `cos`, `pow`, `exp` and `atan2` *can* differ
  in the last bit.
  - `scripts/game` has about 75 such calls, plus some in `scripts/entities`.
  - Many are visual only (juice, camera, lighting), and those don't matter.
  - The ones inside the simulation do matter, because one bit snowballs into a desync.
- **Physics:** the World steps in `_physics_process` at 60 ticks, and bodies use
  `move_and_slide`. It's the same engine code compiled for two targets, so it should match, but
  it has to be proven, not assumed.

### Plan

- **Cross-build replay test (new):**
  - Record a few minutes of inputs on several levels: stacking, throws, bosses, swimming, mounts.
  - Replay them headless on the download build and in the web build (headless Chrome through
    the local preview).
  - Compare the lockstep state hash every 30 ticks.
  - This becomes part of `tools/run_tests.py`.
- **If hashes differ:** add a small `DetMath` (deterministic `sin`, `cos`, `atan2` and `pow`,
  written with plain arithmetic). Swap it in **only** in simulation code, not visuals. Repeat
  until the test is green.
  - The existing desync detector (`Lockstep.desync`, with state dumps) shows exactly which value
    split first, which makes this quick to chase.
- Crossplay doesn't ship until this test is green on every level.

---

## 4. Browsers and phones as players (and hosts)

- **Any device can join.** Touch, keyboard, controller and Wii inputs already become the same
  `InputFrame`, so nothing changes there.
- **A slow phone slows the whole room.** With lockstep, everyone waits for the slowest machine.
  - The sim stays at 60 ticks even when a phone draws at 30. Godot runs two physics steps per
    drawn frame, so the steady-30 cap from v12 is fine *if* the phone's processor keeps up with
    the sim.
  - If a phone can't keep up, the lobby shows that player as "lagging" (from `Lockstep.stalls`),
    so everyone knows why.
- **Browser hosts are allowed, with a warning.** A browser freezes a tab you switch away from,
  and the host's game freezing would freeze everyone.
  - When hosting in a browser, a note says "Keep this tab open and in front".
  - If the host's tab is hidden for more than a few seconds, guests see "Host paused", not a
    mystery freeze.
  - The download is the better host and the menu says so, but it's not enforced.
- **A phone that locks or switches apps** loses its socket. That counts as leaving, and the
  existing drop-out handling covers it. The v12 wake lock keeps the screen on while playing.

---

## 5. Latency

- **The path:** player → Cloudflare → the relay → Cloudflare → host.
- **Friends in the same region:** usually 40–120 ms round trip. Lockstep already picks the input
  delay from ping (`pick_delay`, up to 15 ticks / 250 ms), so it adapts by itself.
- **Players far away** feel more input delay than direct ENet. That's the cost of "works for
  everyone".
- Direct IP stays available on the download for anyone who wants the lowest latency.

---

## Open question

**Where the relay runs.**

- **On this PC, inside the QuoatsSite server (recommended to start).**
  - It's free and quick to build, and it reuses the tunnel.
  - Online play only works while this PC and the site are running, just like the site itself.
- **On an always-on host** (a Cloudflare Worker with Durable Objects, or a small VPS).
  - Online play works even when this PC is off.
  - It may cost a few dollars a month at most, and takes an account to set up.
  - The relay code is small enough to move there later without touching the game.

---

## Build order

1. **Relay** in QuoatsSite, plus a tiny test client (node), checked through the tunnel.
2. **`RelayPeer`** in the game. Run `net_test` over a local relay as well as ENet, so every
   existing online test also covers relay play.
3. **Lobby UI:** Online Play on web, host/join by code, the code in the lobby, the browser-host
   warning, and "lagging" tags.
4. **Cross-build replay test**, and `DetMath` fixes until green.
5. **Version handling:** `version.json`, the "new version" prompt, and the relay's mismatch
   messages.
6. **Real test:** the download hosting, with a PC browser and an Android phone joining. Then a
   browser hosting.
7. **Publish both builds together** (`export_beta.py --publish-web`), and update the README's
   online section.
