# STACKERZ (rebuild)

12-player NSMBW-style co-op platformer, Godot 4.7 / GDScript. This is a ground-up
rewrite of the project in the parent folder. That project is left untouched for reference.
(It moved from Godot 4.3 to 4.7.2 on 2026-10-18. The 4.3 binaries are kept in
`ProjectPlatformer/godot-4.3/` and a 4.3-era copy of the project in
`ProjectPlatformer/rebuild_backup_godot43/`.)

## Run

Double-click `rebuild/play.bat`, or open `rebuild/project.godot` in Godot 4.7 and press F5,
or run:

```
godot --path rebuild
```

**12 local pads:** Windows' XInput only sees 4 Xbox-style pads at once (phone
"virtual controller" apps usually count as Xbox pads too). `play.bat` starts the
game with SDL's raw-input driver (`SDL_JOYSTICK_RAWINPUT=1`), which sees them all,
and exported Windows builds restart themselves once with it switched on
(`Session._relaunch_for_raw_input`). The editor's Run (F5) keeps the 4-pad limit.
The lobby lists every controller it sees and warns when XInput's limit is hit.

**Switch-style pads** (Nintendo's own, or wired PowerA / HORI / PDP ones made for
the Switch) work too, no Steam needed, with every button in the same physical
place as on an Xbox pad. Nintendo prints A / B and X / Y the other way round
(A on the right, B at the bottom), so the game swaps them back for those pads
itself (`InputHub.pad_button`): the bottom button (**B** on a Switch pad) jumps
like Xbox A, the right one (**A**) is Back like Xbox B, the left one (**Y**) runs
like Xbox X and the top one (**X**) spins like Xbox Y. Binds mean positions, so
any bind works the same on either kind of pad. The lobby calls these pads
"Switch pad (PowerA)" and so on, and the Controls page and button prompts use
Nintendo's names: B / A / Y / X, L / R / ZL / ZR, Plus, Minus, Home and Capture
(`InputHub.is_nintendo`, `Bindings.NINTENDO_NAMES`). For a pad that
misbehaves, `godot --path . -s res://tests/pad_probe.gd -- <pad number from 0>`
opens a window that asks for each button in turn and prints what Godot reads.

The game opens on the **title screen** (`scenes/title.tscn`): the STACKERZ logo
over a slow camera drifting across the world maps, with players stacking into a
tower on the logo and getting thrown off. Any key, pad button or click goes to the
lobby with that device already joined (Keyboard 2's keys join as Keyboard 2).
Launching with `--host` / `--join` skips the title.

The canvas expands to the full game window on any aspect ratio. The gameplay
camera keeps its shared simulation framing, while the player HUD wraps at six
cards per row (two rows for a full 12-player roster) and scales down only when
the window is too narrow to fit them.

Saves live in Godot's `user://` folder, which is named after the game
(`%APPDATA%/Godot/app_userdata/STACKERZ` on Windows). The first run under that name
copies progress, editor autosaves and user levels / maps from the old
`Project Platformer` folder.

Run `scenes/world.tscn` directly to skip the lobby. The keyboard becomes P1 and every connected pad joins.

Tests: use the runner. It runs only the suites that cover the files changed since
the last green run, unthrottled (`--fixed-fps 60`: same 60 Hz simulation, no waiting
on the clock), and prints one line per suite plus any failures:

```
python rebuild/tools/run_tests.py           # just what changed
python rebuild/tools/run_tests.py --all     # everything but the soak, about 70 s
python rebuild/tools/run_tests.py sim net   # pick suites (name prefixes)
python rebuild/tools/run_tests.py --list    # show what would run
python rebuild/tools/run_tests.py net_soak  # the online soak (below), about 2-4 min; or --all --soak
python rebuild/tools/run_tests.py net_slow  # a PC with a phone-speed guest on a laggy link, in real time, ~4 min
python rebuild/tools/run_tests.py net_crossplay  # the browser build as a slow phone against the PC build, ~6 min
```

Which files map to which suites is the `RULES` table at the top of the runner. A
single suite by hand:
`godot --headless --fixed-fps 60 --path rebuild res://tests/sim_test.tscn`.

`sim_test` covers gameplay (movement, stacking, enemies, damage, hazards,
puzzles, bosses, the new worlds' mounts, lives and bubbles, followers, determinism). `moveset_test` checks every
move and combo against its intended rules on its own level
(`tests/levels/moveset.json`): speeds, jump buffer and coyote time, double/triple
jump, spin, crouch, crawl (through a low tunnel it adds; pad stick-down too), slide, slide jump, roll
(on flat ground, under a roof, off a ledge, down and up a hill), one-way drops,
riding, head bounce, dismount, throw, stomp bounce, the triple jump, half-block crawl spaces,
roll and slide attacks, the ground pound, wall slides and wall jumps (on walls it builds,
and up a shaft) and the first three mounts. `net_test` plays six online
rounds across two processes: two stages, then the world map, a level picked on it,
back to the map and the lobby, then a forced desync and a disconnect. `map_test` walks the world
map and does a map -> level -> map round trip. `tests/level_smoke.tscn`
loads every shipped level with bots, `tests/editor_flow.tscn` checks the level editor's
edit -> playtest -> back round trip, `tests/world_editor_flow.tscn` builds a map
in the World Editor, saves, reopens and plays it, and `python tools/check_levels.py` checks
that each level's goal, medals and captives are reachable. `net_test` starts a second
Godot as a guest on 127.0.0.1 (see [Online play](#online-play)). `net_soak`
(opt-in: slow) does the same for every shipped stage: each level from its start, each
checkpoint and spots 40 tiles apart, every minigame and every world map, with bots
running, jumping, spinning, grabbing and pounding, half of them at a 9-tick internet
input delay, and fails any stage whose state hashes disagree or that logs a script error.
After adding a script with a new `class_name`, run
`godot --headless --path rebuild --import` once so command-line runs can find it.
The editor does this on its own.

## Online play

Everyone shares one roster of up to 24 players. Each machine can bring any
number of local pads and keyboards, and colors stay unique across machines.

**Menus online play like couch play, each on your own screen.** Pause and Inventory open the
small menus by your card (`MiniPause`) and stop only you; holding Inventory opens the full
inventory, and the pause menu's Shop (or a shop house) opens the shop - each player's own, side
by side, nobody else stopping (`OwnMenus`). Every machine steps every player's menus off that
player's synced input, in slot order, so purchases, gifts and new looks land the same everywhere,
but only your machine draws yours. Settings are yours, changed on your machine only. **Game rules
are the room's and anyone's to change**, as in couch play: in the lobby a guest's change goes to
the host and everyone sees it (`Net.set_rule`); mid-level it's made on every machine on the same
tick, since the small menu runs on everyone's input, and counts at once (`Session.set_round_rule`).
Your colour, hat and team from the small menu change on every machine too (`SettingsRows.game_row`).
The lobby's **Inventory** works online on the host's save (it's everyone's: the host sends what's in
it with the lobby, and a guest's changes go back when they close it), and the host can switch **Save
slots**. A controller unplugged, or a machine leaving, doesn't stop anyone online: their players
stand still and everyone's told. Controls opens over the game on your screen only, your controller
sending nothing meanwhile (`Lockstep.muted`). Restart and Back to map / lobby still move everyone.

**Everything couch play has, online too.** Each machine has its **own camera**: on the 3D map it
follows that machine's players and they turn it with the mouse or right stick (Settings' P1-P4 count
from the machine's first player). The turn goes out with their input (`InputFrame.yaw`, one byte),
so the stick moves them the same way round on every machine. In a level each machine's camera
follows its own players (`World.cams`, one `StageCamera` per machine): every machine runs them all,
since a camera feeds the game (what wakes up, the screen edges in a minigame, who's off on their own
and gets the lens), and draws through its own. Boss arenas and bonus-room pipes still bring everyone
together, as on one screen. **Bots** work online: they're the host's players, the host thinks for
them (`Net.bot_reader`) and sends what they do like anyone's presses, and the moves a bot makes
itself (warping to you, climbing on, turning to throw) travel in its input too
(`InputFrame.BOT_MOVES`, `BotBrain.act`), so they land on the same tick everywhere. Anyone can add
and change bots in the lobby (a guest's change goes to the host) and from the pause menu's **Bots**
(your own page over the game, its changes sent to everyone). **Drop in / drop out** work mid-level
and on the map: a spare controller presses A / Start and the host says when they land
(`Net.roster_event`: the host picks a tick, every machine makes the change at its start,
`RosterEvents`); each player keeps a fixed slot in the lockstep for the round while the game's slots
move up as people leave (`World._wire`). **Toad houses** give each machine's players their turns on
their own screen, every machine at once. The speedrun's instant restart works online too.

Two ways online, the same game on top (`Net.transport`):

**Online by room code (crossplay):** **Host online game** asks the site's relay
(`QuoatsSite/relay.js`, at `wss://quoats.xyz/relay` through the site's Cloudflare tunnel, so it
works while the site's PC is on) for a 5-letter room code. Friends type it under **Join with
code**, or open the invite link (**Copy invite link**: `quoats.github.io/STACKERZ/?join=CODE`).
**On a phone** (`Session.phone_web()`): the menus are two columns of thumb-sized buttons, keyboard hints and
the Wii / Exit entries are left out, the Settings and Graphics pages stay full size and scroll with a finger
(rather than shrinking to fit), the island's button hints show only the pad's buttons (and hide with the phone
held upright), and phones keep the sharp 100% resolution with 3D models (the user's choice). Keyboard keys are left out of the
settings names and fullscreen notes, and holding the phone upright shows a "turn your phone sideways" note.

The browser build (PC or phone) and the download play together, as long as they're the same
build. Nobody opens ports. `RelayPeer` (scripts/net/relay_peer.gd) is a `MultiplayerPeer` over one
WebSocket, so every RPC and lockstep works unchanged; the host is still peer 1 and runs the game.
Speed-ups over the relay:
- Each machine sends its lockstep frames once, raw (not an RPC), and the relay copies them to
  everyone. They don't go up to the host and back down, so a guest sees another guest's input a
  whole hop sooner. Frames that beat a round's start are kept until it begins.
- A machine that leaves is handed to Godot only after everything it sent was read, so every
  machine marks it missing from the same tick.
- The download on the PC that runs the site connects to `ws://127.0.0.1:8420/relay` straight,
  skipping Cloudflare. Everyone else goes through `wss://quoats.xyz/relay`.
- A room with a browser in it gets one more tick of input delay, because a browser's frames
  come in bursts.
- **Each machine's input delay follows its own connection** (`Lockstep.lead`): every second each
  machine tells the others how early their frames came (`Net._margin_hint`); a machine whose frames
  come with three ticks to spare everywhere sends one tick later (a tick less input delay), and one
  that anyone had to wait for sends sooner, by as many ticks as it was short (up to 4 at once).
  Over the site's Cloudflare relay a browser settles at 2-4 ticks where the round picked 5-9. The
  host's lead moves the same way: each correction it sends says which tick it's for (the first one
  past the frames it has sent), so it no longer has to stay within the round's delay. (It did, and
  on a laggy link every guest waited for the host's frames all round.) A round that starts before
  any ping has been measured assumes a 120 ms round trip, not 0.
- **Tempo** (`Net.pace`): a machine can only run a tick once it has everyone's frame for it, and it
  used to run until it had none, then stand still (choppy), and the time it stood still was never
  won back, so the next hiccup anywhere made everyone wait again. Now each machine keeps about 3
  ticks of everyone else's frames in hand by running its ticks a little slower (down to 52 a second)
  when it's about to run out, and faster (up to 65) to win back lost time when it's behind its own
  clock and has the others' frames in hand. So the room as a whole never runs faster than 60. Only
  real time changes: Godot runs `physics_ticks_per_second` = the tempo, and `Engine.time_scale` =
  tempo / 60 keeps every physics step exactly 1/60 s (rates where that rounds exactly, checked in
  `Net._tempo_ok`; if a step ever came out different, the tempo turns itself off). Simulation code
  reads `Net.TICK_HZ`, never `Engine.physics_ticks_per_second`. Physics interpolation keeps the
  picture smooth between ticks.
- **Catching up on a slow machine:** while a machine is behind its clock with everyone's frames in
  hand, it may run up to 6 ticks a drawn frame (`Net.CATCH_UP_STEPS`; project.godot says 3). A phone
  drawing 15 frames a second could only manage 45 ticks a second before, and everyone waited for it.
- Each round's log says how it went: `Net: round N smoothness: ... tempo 52-65 Hz`, `Net: round N
  pace here: ticks a second, frames a second`, and any wait of a second or more names the tick and
  whose frames hadn't come (`waiting a second at tick T for slots [...]`).
- **Long loads don't drop anyone:** the host sends the next round's start (and files) at once
  (`Net.flush_now`), before it builds the stage. Godot only sends on its once-a-frame network poll,
  so the message sat unsent while the host built World 1's map for seconds, and a guest on a direct
  (ENet) link heard nothing and timed out (net_soak's flaky drop going into `map world_1`). ENet's
  own time-out is also raised from 5 s to 20 s (`Net.ENET_TIMEOUT_MIN`).
- About to wait for a frame, the game reads the network first (`Net.pump`): Godot reads it once a
  frame, after the physics, so a frame that arrived just after would wait a frame more.
- **Everyone starts together.** Each machine says when its stage or map has loaded and drawn its first
  frames (`Net.round_loaded`), and the host says go once everyone has (`Net._go`): until then the
  loading screen stays up ("Waiting for everyone to load..."), instead of the game standing frozen
  for whoever loaded first. `Net: round N loaded here in X ms (...)` in the log says where a load's
  time went (`Net.mark`).
- **A whole world is read ahead** (`scripts/core/preload.gd`): the moment a world map has loaded,
  still behind the loading screen, every stage it leads to is read in (tiles, backdrops, music, the
  sprites of everything in it) and kept, so a stage builds from memory. Over the relay a stage now
  starts 0.3-0.5 s after the last one ends (the map 1.3 s); the very first stage of a session takes
  longer in a browser (about 7 s, setting up its graphics), behind the loading screen.
- **The round's input delay comes from the usual ping**, not the worst one (`Net.usual_ping_ms`): a
  machine loading a stage answers a ping late, and that used to stretch the whole next round's
  delay to 9 ticks.
- The sync check reads the state to 1/16 (`Lockstep.coarse`): the browser build and the download
  can round a body one 1/256 px step apart, which the host's corrections even out a few ticks later,
  and a check in between called it a desync. A real desync grows past that at once.
- Measured in real time (the PC test build hosting through the relay here, a browser joining through
  `wss://quoats.xyz/relay`, 2 players, 20 stages and the map): 0-5 frames waited per 15 s stage (it
  was 10-50), no desyncs, input delay 5 ticks settling at 4-5 (it was 7-11).
- The world map snaps its players to a fine grid after every tick and takes the host's corrections,
  like a level (`WorldMap._snap_bodies`, `_correction_values`), and players bumping apart move
  straight apart online (a push stopped part-way by a wall could stop a bit apart in the browser
  build and the download). Checked in real time: the PC test build hosting `net_soak` with
  `--external-guest`, headless Chrome joining through `wss://quoats.xyz/relay`.

The relay turns away a different build before anything starts, with the host's version and
what to do (refresh the page, or get the new download). The browser build also checks
`version.json` and says when there's a newer version.

**Lobby tags:** online, each card shows a gold crown and **HOST** for the host's players, plus
**PC**, **Browser** or **Phone** (`Net.platform_of`, sent in the hello). A browser tab in the
background stops that machine, so it reports it (**tab hidden**), and while the others wait the
game says who they're waiting for and why. Hosting from a browser works, with a warning: the
tab has to stay open and in front. The download hosts better.

**Direct (the download only):** the lowest latency, and no internet needed on a LAN.

**Host:** on the Online page, enter a port (default 7777) and click **Host direct**. The status
line under the buttons shows your LAN IP and each guest's ping. Hosting also asks
the router to forward that **UDP** port (UPnP, on a thread; the mapping is removed
when you stop hosting or quit) and shows the internet address friends join, or why
there isn't one: a router without UPnP (forward the port by hand) or a shared
carrier-grade NAT address (use a LAN VPN such as Radmin VPN, ZeroTier or Tailscale).
`--no-upnp` turns this off; headless runs (the tests) never use it.

**Join:** enter the host's IP and port, then click **Join by address**. Players already joined
on your machine come along. Then join, pick colors (or your own look) and ready up with pads or
keyboards as usual. **Leave** returns to local play and keeps your own players.
The lobby remembers the last port and address.

**Same build only:** the guest's hello carries `BuildInfo.ID`; the host turns away
a different build with a message naming both versions. `tools/export_beta.py`
stamps exported builds with a hash of the scripts, scenes, levels and maps (source
runs are all "dev"), and the title screen shows the version.

From the command line:

```
godot --path rebuild -- --host            # or --host=7777
godot --path rebuild -- --join=127.0.0.1  # or --join=192.168.1.20:7777
godot --path rebuild -- --host --delay=8  # force an input delay (ticks) instead of the measured one
godot --path rebuild -- --host-online     # a room on the relay (--join-code=ABCDE to join one)
godot --path rebuild -- --host-online --relay=ws://127.0.0.1:47124/relay   # another relay (node QuoatsSite/relay.js 47124)
```

`run_tests.py` runs `net_relay` (net_test again, over a relay it starts) next to `net_test`. In
`net_test` the guest runs with `--tempo-shake`: its tempo and ticks a frame jump about all round, and
its state hashes still have to match the host's.

**The slow-peer soak** (`python tools/net_slow_soak.py`, suite `net_slow`): `net_soak` in real time with a
second Godot as the guest that's slow on purpose (`--slow=FRAME_MS,TICK_MS,HICCUP_MS`: a phone's frame
cost, tick cost and garbage-collection stops) and reaches the relay through `tools/lag_proxy.js` (a
TCP proxy that adds lag, jitter and spikes, in order). It prints each machine's stalls, desyncs and
frame pacing (`pace round N: ... hitched, longest freeze`) and fails on a desync or on the host
hitching in more than 8% of its frames. Measured 2026-12-13 (guest 14 ms a frame + 2 ms a tick +
150 ms hiccups, link 60 ms + 40 jitter + 200 ms spikes): the host waited 1639 frames, ran 51.9 ticks a
second, and stood still in 12.4% of its frames; with the lead and tempo fixes 608 frames, 58 ticks a
second and 7.3%.

**The crossplay check** (`python tools/net_crossplay.py`, suite `net_crossplay`): exports the web build
(or `--web DIR`), serves it on 8060 and opens it in a hidden Chrome dressed as an Android phone with its
processor slowed (`tools/web_guest.js`: DevTools CPU throttling, `--cpu 4`) behind the lag proxy; it joins
the PC build's `net_soak --external-guest` and simulates every stage alongside. A stage that comes out
differently in wasm and native fails as a desync.
For a crossplay check between the browser build and the download, export both from the same code
and play every stage online with `net_soak`:

```
STACKERZ_tests.exe --headless -- --scene=res://tests/net_soak.tscn --relay=ws://127.0.0.1:47124/relay --external-guest=room.txt
# then open http://localhost:8060/?join=<code in room.txt>&relay=ws://127.0.0.1:47124/relay
```

To try it on one PC, run both commands in two terminals. The keyboard only reaches
the window that has focus, so join with the keyboard in each window and click
between them. A pad may be read by both windows, so join it in only one of them.

Online plays exactly like the couch: P1 picks a level, anyone can start once
everyone is ready, and the group lands on that level's **world map**. Everyone walks
the map together, and GRAB on a level, minigame or pipe takes the whole group
there. Item houses, ? blocks and map coins work the same, power-ups carry into the
next level, minigame winners take their star along, and clearing a level (or
**Back to map**) returns everyone to the map. It's always the **host's game**: the host's
progress decides what's unlocked, and the host sends the level and map files each
round needs. So guests play the host's own levels and maps from the editors, even
ones they don't have. A pause, the results screen, **Restart level**, **Back to map** and
**Back to lobby** all happen on every machine at the same moment. The pause menu
has no Settings online (those are per machine; use the lobby's Settings). If a machine
disconnects mid-stage, its players are marked missing (the same pause as an
unplugged pad) and the rest can resume without them. On the map they just stand still.
Guests can't join while a round is running: they join from the lobby.

### How the netcode works (`scripts/net/`)

- **Delay-based lockstep** (`lockstep.gd`). Each machine samples its own players
  `delay` ticks ahead, encodes them as `InputFrame`s (4 bytes each), and
  sends them to the host. The host relays them to everyone else. `World` (a stage)
  and the world map only step tick *t* once they have every slot's frame for *t*,
  through `input_provider`. So every machine runs the identical deterministic
  simulation, and during a round nothing but inputs crosses the network.
- **Input delay per round:** the host pings each guest twice a second (`Net._ping_all`,
  on the reliable channel the frames use) and keeps the worst of the last 8 round trips.
  Starting a round, `Net.pick_delay()` takes the two slowest guests' half round trips
  added up (a guest's frames reach the others through the host), in ticks, plus 2,
  clamped to `Lockstep.MIN_DELAY`..`MAX_DELAY` (3..15 ticks, 50..250 ms), and sends it
  with the round so every machine uses the same one. A LAN stays at 3; 100 ms of ping
  gives 6. Each machine logs `Net: round N (...), input delay D ticks`.
- **Rounds:** a round is one world-map visit or one stage. When a level, minigame or
  pipe is picked on the map, or a stage ends, every machine reaches the same point
  on the same tick. The host then starts the next round with `_round_start`, which
  carries what to play (map or level, where to come back to), the host's progress
  (stats, map coins and ? blocks taken, item house use, power-ups waiting) and the
  text of every level / map file the round reads (`MapData.dependencies()` for a
  map). Guests read game data only through `Content` (`scripts/core/content.gd`),
  which serves the host's files while joined, so a guest's own files can never make
  its game differ.
- **Finds out on an island, online** (`Session.add_island_seed`, `add_island_crown`): every machine takes
  them on the same tick. What's still out, the crown doors and the HUD's seed and crown counters read the
  shared game's progress (`Session.progress()`: the host's while joined), never a guest's own save, so
  a guest's find counts on its HUD at once. A guest also keeps it in its own save, as its levels' crowns
  and seeds, so it counts when it plays alone.
- **The host is authoritative** (`net.gd`, autoload `Net`) for the roster (join,
  color, ready, level, start) and for every scene change. Guests send the presses
  from their devices and show the roster the host sends back. When a guest's
  stage ends it waits for the host to say what's next. Offline, the same code runs
  as a host with no guests, so local couch co-op uses the same path.
- **Desync check:** every 30 ticks each machine hashes `World.state_values()`
  (positions, velocities, carry links, modes, timers, platforms, camera), or on the
  map its players, menu, ? blocks and coins. Guests
  send their hash to the host and the host sends its hash to guests. A mismatch prints a
  `DESYNC` banner with the full state on both machines and flashes on the HUD.
- **Disconnects:** frames carry an `OFFLINE` bit. When a guest drops, the host
  sends `OFFLINE` frames for its players from the first tick that guest never sent.
  Every machine then marks them missing on the same tick. A pad unplugged on any
  machine works the same way.
- **Leaving:** `Net.leave()` disconnects only once the other side has acknowledged
  everything sent (up to 2 s). ENet's plain `close()` disconnects at once, and the
  receiver then discards packets it hasn't handed over yet, such as the last RPCs.
- **Waiting is invisible to the sim:** while a machine waits for a remote frame, it
  also holds the physics server, so moving platforms advance exactly once per
  simulated tick. Without the hold, riders on platforms desync (`sim_test` checks this).
  Each stage and online map also gets a fresh physics space, and the camera frames
  the project's base resolution rather than the window, so window size and earlier
  sessions can't change the result. (Godot 4.3 logs a harmless `Parameter "scenario"
  is null` error each time an online map swaps in its fresh 3D world.)
- Everything is sent on one reliable, ordered ENet channel. This is simple and right
  for LAN and ordinary internet play (the delay follows the ping). On lossy links a
  resent packet still stalls everyone for a moment; the usual next step would be
  unreliable sends with redundancy, or rollback.
  Determinism is only checked between identical builds, and is safest on the same OS and CPU family.

### Sharing a build with friends

```
python rebuild/tools/export_beta.py                    # version "beta <today>"
python rebuild/tools/export_beta.py --version "beta 2"
python rebuild/tools/export_beta.py --verify           # and run the online tests with the exported binary
```

This writes `dist/STACKERZ.exe` (next to `rebuild/`, one file with the game packed
in) and `dist/STACKERZ-<version>.zip`, which holds the exe and `HOW TO PLAY.txt`
(from `tools/beta_readme.txt`: running it past SmartScreen and the firewall prompt,
controls, hosting, joining, port forwarding and LAN VPNs, logs). Send everyone the
same zip: a rebuilt exe has a new build ID, and older ones can't join it. It needs
Godot's export templates for this Godot version (Editor > Manage Export Templates).
The `Windows Desktop` preset (`export_presets.cfg`) leaves out `tests/`, `tools/` and
the docs. Exported builds keep editor levels and maps in `user://`, restart once with
SDL raw input for 12 pads, and log to `%APPDATA%/Godot/app_userdata/STACKERZ/logs/`.
`--verify` also exports `dist/verify/STACKERZ_tests.exe` (the same build with `tests/`
packed in; not for sharing) and runs `net_test` and `net_soak` with it, host and guest
both being the exported release binary. Release builds refuse a scene path on the
command line, so the title screen takes `-- --scene=res://...` instead.

**The download updates itself** (from v46, `scripts/core/updater.gd`):
1. At startup the exported Windows game reads the site's `version.json`. When the version number there is higher than its own, it downloads the latest GitHub release's `STACKERZ-windows.zip` in the background.
2. It unpacks the zip into `_update/` beside the exe and checks it against the zip's `update.json` (written by `export_beta.py`: the version, build and file list). A release that hasn't caught up with the site yet is skipped and retried every 15 minutes.
3. The title screen and lobby say "New version (vN) ready: it installs when you close the game".
4. On close, each old file is renamed to `<name>.old` and the new one is moved in. Windows lets a running exe be renamed but not overwritten. The swap never happens mid-game, because the game reads its data out of its own exe by path.
5. The next start deletes the `.old` files (listed in `_update_old.txt`), along with any file the new version no longer ships.
6. Anything that fails leaves the current version in place.

It's off in the editor, the browser, headless runs and the test builds. Players can turn it off with the "Auto-update" setting. `STACKERZ_UPDATE_URL` (an environment variable) points it at a local folder holding `version.json` and the zip for testing. Saves live in AppData and are never touched.

## Controls

**Two players on one keyboard** works on any keyboard, 60% ones included: Keyboard 2
uses IJKL to move, `;` jump, `'` run, `/` grab, `.` crouch / roll, `[` spin, `]`
ground pound, `\\` inventory, `P` pause, `O` back, `U` / `Y` previous / next, and
`7 8 9` for bot signals. The arrows and numpad in the table below work as well, and
the two keyboards share no keys. Press `;` in the lobby to join; rebind from its own
Controls page (open the menu with `P`). Cheap keyboards may drop some keys when many
are held at once; that's the keyboard's limit, not the game's.

**Autorun (debugging):** `0` (the top row's, not the numpad's) on the keyboard turns it on or off, in levels, on the islands and in 3D levels
(`InputHub.autorun_poll`): it holds right in a 2D level, forward on the islands and in 3D, and Run - steering
yourself still steers. It's part of the keyboard's input, so it plays online like any key. `-` and `=`
(or `+`) are the camera zoom.

| Action | Pad (Xbox names) | Keyboard | Keyboard 2 |
|---|---|---|---|
| Move | Stick / D-pad | A D | Left Right |
| Jump | A | Space / W | Up |
| Run | X or B | Shift | Numpad 1 |
| Grab / throw (works in the air too) | RB | F | Numpad 2 |
| Enter a level (world map) | RT (not RB: that's fast travel there); Wii Remote: D-pad down (Grab / throw) | F | Numpad 2 |
| Down: crouch, crawl, slide | Stick / D-pad down | S | Down |
| Crouch (also rolls) | LT | C | Numpad 5 |
| Look editor (lobby) | LT | C | Numpad 5 |
| Spin, 2D levels | Y | E | Numpad 3 |
| Spin, 3D world map | Y | E | Numpad 3 |
| Inventory (world map) | View / Share | Tab | Numpad * |
| Power-up wheel (hold) | Right stick click | V | hold Numpad * |
| Bot command wheel (hold) | D-pad down | B / middle click | Numpad / |
| Emote wheel (hold) | D-pad up | N | Numpad - |
| Menu tabs (left / right) | LB / RB | Q / E | Numpad 4 / 6 |
| Ground pound | Down or RT in 2D; RT in 3D | Ctrl (S in 2D) | Ctrl (Down in 2D) |
| Crouch, crawl (no roll) | RT on the ground | | |
| Air roll (safe fast fall) | LT in the air | C in the air | Numpad 5 in the air |
| Hide in a bubble | LB | Q | Numpad 4 |
| Get off a mount | RB | F | Numpad 2 |
| Pause | Start | Esc / Enter | Numpad Enter |

The **world map is lit like the levels** (`MapBuilder.environment`, Lighting setting on):
a low, warm key light in the theme's sun colour against cool, dim sky light, long soft
shadows falling away from the camera, contact shadows (SSAO), bloom on bright things,
the theme's colour grading and a vignette. With Lighting off it falls back to the plain look.

The **world map moves like the levels**: every movement number in `MapPlayer` is the
level's `Tuning` value times `MAP_SCALE` (0.018 map units per level pixel; run speed
sets it), so acceleration, airtime, jump buffer, chain window, spin, walk vs. run and
the triple jump's steps feel the same, sized to the map. Retune a level number and the
map follows. Map figures face 16 directions, skid when you reverse at speed, slide down
and kick off walls, and squash and stretch on landings and take-offs.

The **world map** players (`scripts/map/map_player.gd`) move the same way as in the
levels, scaled to the map: continuous rolling (the roll button or RUN mid-roll),
crouch + RUN to roll off, the roll jump, the instant high-speed roll out of a pound
(and a sprint held through a pound never rolls), the pound jump (early presses
held through the drop count), the held spin, and bonking a wall with a roll (the
`stunned` pose). A roll on the map steers with the stick instead of braking.

On the **world map**, keyboard directions are fully 3D: **W/A/S/D** move Keyboard 1
and the **arrow keys** move Keyboard 2. W / Up are direction-only there; use
Space / Numpad 0 to jump. S / Down move south (they do not crouch or pound);
use C / Numpad 5 to crouch or roll, Ctrl to ground pound in the air, and the
separate Storage bind (right-stick click / Tab / Numpad *) to open your inventory.

The **inventory** (`MapMenus.Inventory` drawn by `InventoryView`) is framed in
the opener's colour, with their coins in the corner and six tabs (**LB / RB**):
- **Power-ups** (NSMBW style): their stored power-ups along the top with the
  picked one's name, and everyone on the map below as an idle figure showing
  what they'll start the next level with. Pick a power-up, then pick who gets it.
  The cursor starts on you, in a box of your own apart from your Friends, so
  giving one away always takes a deliberate move right. Back steps out of the
  choice and keeps the power-up. Alone on the map, a pick goes straight to you.
  Offline, an empty **Join** card at the end of the Friends row says another
  controller can drop in, and **Spin** (pressed twice: the first asks) drops the
  player whose inventory it is out.
- **Looks**: every colour (one a friend wears is dimmed and theirs), your own
  look from the lobby's look editor, and offline the looks saved on this machine
  (online they're per machine, so only the lobby offers them). Wearing one
  repaints you, your name tag and your card at once.
- **Hats**: every hat. Wear any you have; one you don't is greyed and says how to
  get it (its achievement, the shop's price, or a crystal chest).
- **Costumes**: every costume (50), each shown on your own figure. Wear any you
  have (bought at the shop or found in a crystal chest), or none; the rest say how
  to get them. See **Costumes** below.
- **Trails**: every trail, as its little moving bit. Wear any you have (bought at
  the shop or found in a crystal chest), or none; the rest say how to get them.
- **Pets**: every kind of pet (119), with its icon and name; ones you haven't
  met yet are dark silhouettes. Freeing a sprout from a cage adds its kind to
  your Pets ("P1 met Pip!"); the shop's own twenty (`Followers.shop_pets`) say
  they're sold in the shop, and once bought, that they came from it. **Tiel the
  cockatiel** is everyone's from the start, free, on every save (`Followers.STARTERS`,
  numbered after the hidden pets so saves keep theirs).
  Pick up to 12 to follow you, in levels and on the map; a big hopping one previews
  the kind under the cursor.

Beside Looks, Hats, Costumes and Trails a big figure of you tries on whatever the cursor is
on; on Trails it walks, with the trail under the cursor streaming out behind it.
What you pick stays on for the next levels (and offline, back in the lobby;
online the lobby keeps what you picked there).

**Trails** (`scripts/game/trail.gd` in levels, `scripts/map/map_trail.gd` on the
world map) leave little bits behind you as you move. There are 58 (`MapMenus.TRAILS`:
names and shop prices): Sparkle, Heart, Bubble, Fire, Star, Rainbow, Music,
Autumn, Snowflake, Flower, Confetti, Spooky, Bat, Thunder, Paint, Comet, Coin,
Afterimage, Blossom, Smoke, Candy, Skull, Cash, Feather, Butterfly, Ember, Glitter,
Slime, Moon, Diamond, Lucky Clover, Rain, Pixel, Bubblegum, Paw Print, Footprint,
Orb, Rune, Ice Shard, Sand, Dice, Card, Donut, Fruit, Gem, Ripple, Speed, Hex,
Binary, Planet, Fish, Balloon, Popcorn, Crown, Eyeball, Firework, Bone and Nebula. Their bits are drawn by `tools/make_trails.py` (`assets/gen/trails.png`),
and how each one moves, fades and is coloured is one table, `Trail.KINDS` (rising,
falling, swaying, tumbling, bouncing...), which the map shares, so a trail looks
the same in a level and on the map. There the bits are camera-facing billboards
sized like the map's effects; Paint lies flat on the ground and Flowers grow
where you stand (both only while you're on the ground). Comet and Paint are in
your own look (the effects' palette shader), and Afterimage leaves copies of
your figure in your colour. Presentation only, like the effects.
Grab near a friend to stack them; grab again to throw, hold Grab to catch a
thrown friend, and Jump or Spin while riding to dismount. Hold Up while throwing
for a high arc; a teammate ahead holding Grab receives an aimed pass. Dotted
trajectory markers preview the throw, and grounded full towers launch together.
Stacked players share one nameplate (for example, `P1 + P2 + P3`) in bottom-to-top
control order, above the stack; each player keeps their own color and the plus
separators are neutral. The riders sit flush on the sprite below. Map throws have
a shorter forward range than before. The bottom player keeps their raised carrying
arms while running; riders use the regular directional run animation. Carrying
riders weakens your jumps; Jump mid-throw gets control back. On pads, RB grabs
while moving and keeps its usual fast-travel action when pressed without a
direction. The power-ups held at the end of a level stay on the map HUD and
carry into the next level; map power-ups remain visual there and do not change
3D movement or combat.

In levels, each bound keyboard jump key is tracked separately, so switching
from Space to W (or back) while airborne can trigger a double jump.

Pause menus (stage and map) have a **Controls** page listing all of this
(`scripts/ui/rebind_page.gd`; keep it in step with this table). Options that
throw progress away (Restart level, Back to map / lobby / editor, Drop out) ask
for a second press first. Their Settings (offline) start with **Your colour**: left / right
steps the player who paused through the colours, skipping any another player
has (`Session.cycle_color`); the sprite, name tag, card and beams repaint at once,
and the lobby keeps the new colour.

**Drop in / drop out (online too):** on the world map, a controller that isn't
playing (or the second keyboard) joins by pressing A / Start (any button on an
unrecognised pad). It beams down next to P1 with the first free colour (the same
column of light as fast travel, sound `tp_join`), and the inventory's Power-ups
tab shows a Join card while there's room. Spin twice in that tab drops you out
right there (`WorldMap.drop_in` / `drop_out`). "Drop out" in the map's pause
menu also beams whoever paused up and away (`tp_leave`), then removes them. Everyone after them moves up a
slot, keeping their lives, sprouts and stored power-ups, and the map reloads at
the nearest node. Online the host says when someone lands or leaves, so it happens on the same tick
on every machine (`Net.roster_event`), and the lobby keeps up for next time.

**Fast travel (world map):** P1 **holds** LB / RB (Q / R) for a second - a ring fills
beside the corner's hint (`TRAVEL_HOLD` in world_map.gd) - and the whole group beams to the
previous / next **world** they've got to (its first level unlocked; it wraps round).
A tap does nothing, so RB stays a pad's Grab / throw. On a map of your own (the World
Editor's Play this map, or any map outside the campaign) the hold hops the group to
the previous / next open spot in the map's order instead (levels, houses, minigames,
pipes), so nobody walks it with 12 players. Anyone else pressing it gets "Only P1 can
fast travel" and the tooltip in the corner flashes. The beam runs on map ticks
(out 33, fly 27, in 30: everyone stretches into light and is gone, the camera
glides over, they beam down), so online every machine beams together; the
columns of light, sparkles and rings are `scripts/map/map_beam.gd` (presentation
only) and the sounds are `beam_out` / `beam_in`. Everyone keeps their place
around P1 unless that's over water, past the map's edge or land cut off from the
node: then they come down on the nearest land they can walk from
(`MapData.safe_spot`, which water respawns, spawns, drop-ins and bot warps use
too). Falling in the water puts you back where you last stood; fall straight
back in without landing and it's off to the Start, so a map can't trap anyone in a
loop. `tests/capture.tscn -- <dir>
beam:maps/world_1.json` screenshots it. The map's text (tally, button hints,
tooltip, level card) uses the HUD pixel font, with buttons drawn as keycaps
(`Hud.key_cap`, `Hud.hint_row`). A level's card shows its best time and sprouts rescued out of
how many. The game remembers the node you were last at (`Session.last_spot`, in
the save): the lobby starts on that world, and Start puts everyone back there.

**Mid-level drop in (online too, not minigames):** a controller that isn't playing
can also join during a level with A / Start. It beams down onto the ground beside
a teammate (`Juice.beam`, a 2D column of light in their colour, and `tp_join`).
"Drop out" is in the stage's pause menu too (not minigames, never the
last player): the player beams up and away (`Juice.ghost_out`), their sprouts go
to the nearest teammate, and everyone after them moves up a slot right there,
controllers, lives and sprouts included (`Session.drop_from_roster`, shared with
the map). Joining and leaving each show a notification with the player's portrait
in their colour, like picking up an item. Every beam (fast travel, join, leave)
is tinted the player's own colour (`Juice.beam_color` lifts the darkest ones).

**Rumble:** controllers vibrate when you're hit, knocked out, land a ground pound
(harder for a synced one) and catch or get caught (`scripts/core/rumble.gd`,
presentation only; "Controller rumble" in Settings).

**Passing hints:** anyone holding GRAB with free hands shows a pair of raised
hands over their head. A player carrying a friend sees a dotted arc of where a
pass would fly, ending at the catcher (`scripts/game/pass_hints.gd`, presentation
only). Anything else you carry shows its arc the same way: a rock, pot or barrel
(`prop.gd`'s `throw_path`, traced the way it will fly, with a ring where it lands),
and a minigame's ball (`dodgeball.gd`, out to whoever it's aimed at, in their colour). `tests/capture.tscn -- <dir> passing` screenshots both, plus the Controls page.

Mechanics:
- **Jumping:** variable jump height, double jump, coyote time and jump buffer.
- **Triple jump (Mario style):** on the move, jump again right as you land (within
  `CHAIN_WINDOW`, and the jump buffer lets you press a moment early): the second jump
  goes higher, and the third is a cartwheel that goes highest and adds speed. The
  cartwheel uses up your air jump; a double jump, spin hop, bounce or slowing down
  in between starts the chain over. (Not the same as the Triple Jump power-up, which
  adds an air jump.)
- **Spin:** a short hop; in the air it slows your fall to a float (`SPIN_MAX_FALL`).
- **Crouch:** crouch in place, crawl (crouch plus any real sideways push: on a pad that's past `CRAWL_STICK`, at full speed like a keyboard), slide (run, then crouch), or roll (run plus a direction, then the crouch button). Crouching uses a shorter hitbox, so you can crawl under low gaps. Crouch + jump drops through a one-way platform.
  - "Down" (stick / D-pad down, S, Down arrow: `InputFrame.DOWN`) crouches, crawls, slides, drops through and enters pipes, but never rolls: only the crouch button (LT, C, Numpad 5) does. So down while sprinting is a slide, even holding a direction, and can't roll by accident.
  - A slide keeps going once started, even if you let go of run; jump out of it to keep its speed.
  - **Continuous rolling (Odyssey style):** the roll button again (C / LT / Numpad 5), or RUN (X / Shift), pressed mid-roll boosts it (`ROLL_BOOST`, up to `ROLL_BOOST_MAX` on the flat) and starts the roll over, so mashing it keeps you rolling as long as you like; the extra speed bleeds off slowly (`ROLL_CARRY`). Crouched with the button, RUN also rolls off from a standstill.
  - **Steering:** hold the stick against a roll and it brakes (`ROLL_BRAKE`), then swings round and rolls back the other way (`ROLL_TURN_SPEED`).
  - **Roll jump:** Jump mid-roll is a long, low leap (`ROLL_JUMP_VELOCITY`) that keeps the roll's speed (times `ROLL_JUMP_BOOST`) through the air with no air drag, unless you pull back; the air jump is still there after it. Rolling off a ledge stands you up in the air with the roll's speed and your jumps intact.
  - **Instant high-speed roll:** hold the roll button (C / LT / Numpad 5) as a ground pound lands, or press RUN afresh during the pound (let go and press again: a sprint held straight through a pound lands still sprinting, so it never rolls by accident) and you shoot straight out of it into a top-speed roll (`ROLL_POUND_SPEED`), the way you face or push.
  - Rolling downhill speeds you up (to `ROLL_SLOPE_MAX`), the roll lasts to the bottom, and the extra speed carries onto the flat. Uphill eats the momentum (`ROLL_UPHILL_DRAG`) until the roll gives out.
  - **Carrying:** the bottom of a stack can roll the whole stack along (run + a direction + the roll button, and boost it the same way); riders ride on top and never roll themselves.
  - **What a roll hits** (`Enemy.roll_tier`, by hit box size, with `Enemy.ROLL_TIERS` for exceptions): small enemies are bowled over; medium ones (a charger, a pirate, a mummy, a skeleton...) **bonk** you both: your roll stops, you're knocked back (`BONK_KNOCK`) and sit dazed seeing stars for `BONK_TIME` (the `stunned` animation, `bonk` sound, no control), while the enemy reels, frozen and harmless, just as long. Big ones (the tripod, the crusher) and bosses hurt you like any touch.
  - **Walls:** rolling head-on into a solid wall at speed (`ROLL_WALL_BONK`) bonks you the same way; slopes never do.
  - **Stacks:** when the bottom of a stack is bonked (an enemy or a wall), the stack falls apart (`Stacking.scatter`): everyone on it is thrown clear the way it was rolling, and lands stunned for a moment too. Same on the world map (`MapStacking.scatter`).
  - Rolls start the same on every device: run, push a direction past `CRAWL_STICK`, press the crouch button. LT counts as pressed past 35% and released under 15%, so how hard you squeeze it never matters.
- **Head landing:** fall onto a head to ride it, a friend riding a mount included (you stand on top of them). Hold jump as you land to bounce off instead.
- **Riding:** jump to leap off, or spin to dismount sideways.
- **Grab:** picks up the nearest player, and grab again throws them. It works in mid-air too, with a longer reach there (`AIR_GRAB_RANGE`). Stacks can be any height. If you're at the top of a stack you can still lift players standing next to the base.
- **Passing (the ball game):** holding GRAB puts your hands up. A throw from a friend
  aims at the nearest player ahead with their hands up, in an arc that meets them
  (leading a jumping catcher), and a thrown friend flying within `CATCH_RANGE` of
  raised hands is caught automatically, on the ground or in mid-air. Catch, throw
  on, repeat: you can keep a friend in the air between you like a ball. With nobody's
  hands up a throw is the usual long one; hold up while throwing for a high throw
  (`THROW_UP`), for ledges and dragons.
- **Synced ground pounds (Mario Wonder):** friends close together (`SYNC_POUND_REACH`)
  whose pounds land within `SYNC_POUND_WINDOW` of each other set off a shockwave that
  knocks out every enemy within `SYNC_POUND_RADIUS` (bigger for every extra friend),
  with a blast ring, sparks and a "SYNC xN!". Quake slabs and the Sky Dragon only
  give way to synced pounds.
- **Tower throw:** the player at the bottom of a tower presses grab to throw the whole tower.
- **Carry weight:** each player on your head cuts your jump power to 80%.
- **Blocks and power-ups:** `?` blocks pop power-ups: Speed Boots, Spring Shoes, Triple Jump, Star.
  The item leaves the way the block was hit (`Block.out`): up from a bump below,
  out the bottom (falling) from a ground pound on top, and out the far side
  (sliding off) from a side hit: a spinning shell or a ramming yak. Shells
  smash bricks from the side too (`Level.side_bump`).
  World 4 also hands out **Dragon Wings**: an extra air jump, and holding jump while
  falling glides (`GLIDE_FALL`).
- **The new worlds' power-ups** (two per world; their `?` blocks cycle them with the
  usual ones, `World.THEME_POWERS`, and the editor's `powerup` takes them as `kind`):
  - **Lasso** (Wild West): SPIN throws a rope ahead (`LASSO_REACH`). It knocks out the
    first enemy it reaches, or else yanks a friend over to you.
  - **Spurs** (Wild West): RUN in mid-air dashes straight ahead, once per jump.
  - **Cutlass** (Pirate Cove): your spin becomes a sword slash that reaches further
    and beats anything a Star would.
  - **Parrot** (Pirate Cove): three extra flaps after your jumps (`PARROT_FLAPS`).
  - **Ankh** (Sunscorch Desert): saves you once from a knock-out or a pit, putting
    you back on the last solid ground, blinking.
  - **Sun Disc** (Sunscorch Desert): SPIN throws a spinning disc that flies out and
    comes back, knocking out what it touches (one out at a time).
  - **Blaster** (Planet Zorb): SPIN fires a fast bolt straight ahead
    (`BLASTER_SPEED`) that knocks out the first enemy it hits and hurts bosses.
  - **Moon Boots** (Planet Zorb): half gravity, higher, floatier jumps and a slow fall.
  - **Fire Flower** (castles): SPIN throws a fireball that bounces along the ground
    and knocks out the first enemy it hits.
  - **Hammer** (castles): SPIN tosses a hammer up in an arc. It passes through
    everything, knocking out enemies and smashing bricks on the way.
  - **Climbing Claws** (caves): you grip walls (a slow slide), hold Up to climb, and
    can wall jump off the same wall again and again.
  - **Jetpack** (snow): after your double jump, hold Jump to fly up on a burst of
    fuel (`JET_FUEL`, refilled on the ground).
  - **Coin Magnet** (caves): coins nearby (`MAGNET_REACH`) fly to you.
  - **Bubble Blaster** (`bubbles`): SPIN blows a bubble (3 out at once) that slows,
    then drifts up. An enemy it touches is trapped inside, frozen and harmless, until
    someone pops the bubble (that beats it) or it bursts after 5 s (it's free again).
    Land on an empty bubble to bounce high (3 bounces, then it pops). Bosses just pop it.
  - **Bow** (`bow`): SPIN shoots an arrow in an arc (hold Up for a lob). It knocks out
    the first enemy it reaches, sticks in walls, and rings **targets** (`target`
    entity: powers its channel, for good with `latch`; `move` bobs it up and down).
- **Swimming:** `w` cells are water you can swim in (`~` stays the theme's deadly liquid);
  the level editor's "Water (swim in it)" tile. At the **top** you float with your head out
  (a soft spring holds your chest `SWIM_FLOAT` under the surface), paddling along in a front
  crawl, or treading water standing still; Jump leaps you out. Hold **Down to dive**:
  underwater you swim any way the stick points (up, down, on a slant), the body turned the way
  you're going (breaststroke), and Jump is a stroke that way (up, with the stick let go). Let
  go and you hover where you are: you swim back up yourself (`SWIM_RISE` is 0). A dive in from
  above is braked. You move
  slower in water, and there's no ground pound or air roll in it. The water is drawn
  see-through over everyone. A turtle floats on either liquid (`SWIM_*` in Tuning,
  `Player._swim_physics`). Swimming levels are just levels built of water.
- **Pools on the world map:** the World Editor's **Pool** ground (`w`) is swimmable water
  with a floor: the height you paint is the water's top, level with its rim, and its floor is
  `MapData.POOL_STEPS` steps down (`MapBuilder.pool_water` draws the see-through water over
  the basin). Swim as in a level, in map units (`MapPlayer._swim_physics`): float and paddle
  at the top, hold Crouch (or the pound button) to dive, hold Jump to swim up, Jump at the top
  to leap out; let go underwater and you hover there. The sea (`.`) still sends you back to land: it's what
  keeps the islands apart, so a map decides where swimming goes. Land enemies keep out of
  pools, and no respawn lands in one (`MapData.has_land`).
- **Swim animations** (`tools/make_figures.py`): `swim` (underwater breaststroke),
  `swim_surface` (front crawl) and `tread`, in the levels, the map's 16 directions and the
  live 3D figure. The map's sheet holds 168 frames a direction (`MAX_TEX`), so a few loops
  are shorter on the map than in the levels.
- **Wall slide and wall jump** (Mario style): in the air against a wall, hold toward it.
  Falling, you slide down it slowly (`WALL_SLIDE_SPEED`), facing away from it with a hand
  on it, scraping dust off it in your colour. Jump kicks off it, up and away
  (`WALL_JUMP_X` / `WALL_JUMP_Y`), and for a moment (`WALL_JUMP_LOCK`) holding back toward
  the wall doesn't pull you straight back. Let go or push away and you drop off, with a
  moment (`WALL_COYOTE`) to still kick. Rising against a wall you can kick off it too. A
  wall jump is a jump of its own: an air jump you still had is still there after it. You
  can't kick off the same side twice without landing, so two walls facing each other
  climb (kick back and forth up a shaft) but a lone wall can't be scaled. Not while
  crouched, rolling, pounding, spinning, carrying or riding someone, on a mount,
  swimming or climbing. The world map has it too, on cliffs and blocks.
- **Air roll:** the crouch button (C / LT / Numpad 5) in mid-air curls you up and dives you
  at the ground fast (`AIR_ROLL_FALL`), cutting off any rise. Your sideways speed is kept
  (no air drag; the stick only nudges, `AIR_ROLL_STEER`), it beats enemies like a roll,
  and it always lands safely: no hard-landing stun. Landing while still moving turns it
  into a ground roll so the momentum carries on. A ground pound (Down / RT) cancels it.
- **Ground pound:** Ctrl or S / Down stick / RT in mid-air (S / Down also pound only in 2D; GRAB in the air only grabs). A quick flip, then straight down. It smashes
  bricks under you (and keeps going through them), bumps other blocks from above,
  flattens enemies a stomp or spin would beat, and the landing bumps nearby enemies
  over and bounces nearby friends off their feet. Pound onto a friend's head and
  they're squashed flat for a moment. Pounding a spring launches you extra high.
  **Ground pound jump:** Jump just as a pound lands (`POUND_JUMP_WINDOW`), or press it any
  time during the pound and keep holding it, and the landing springs you
  up much higher than a normal jump (`POUND_JUMP_VELOCITY`, about 390 px) with rings,
  a flash and its own boing (`pound_jump`), and you can still double jump after it.
  The bottom player can also pound while carrying; riders stay attached through
  the drop and landing.
- **Held spin:** keep holding Spin and the spin keeps going, still attacking and still
  floating you down slowly (`SPIN_MAX_FALL`), until you let go (then a short
  `SPIN_HOLD_COOLDOWN`). Only a spin you've held since it started continues; a fresh
  press mid-spin doesn't extend it.
- **Air roll:** C / LT in mid-air. A quick aerial roll that maintains your momentum
  and can attack enemies (just like a ground roll). Perfect for dodge rolls or aerial attacks.
- **Roll and slide attacks:** a roll, or a slide faster than `SLIDE_ATTACK_SPEED`,
  bowls over anything a spin would beat. Spiky things still hurt.
- **Crawl spaces:** half blocks (`-`) are solid only in the top half of their cell,
  so only a crouching player (crawl, roll, slide) fits under. Levels hide coins in
  crawl tunnels and an extra life behind walls you can only crawl through.

### The camera, bots and the magnifier

The camera frames the people: bots never pull it away from you (`World._tracked_players`,
`WorldMap._framed`). A bot (or anyone) off the screen shows in a magnifying lens on the screen's
edge toward them (`OffscreenLens`); in a minigame bots go where they like rather than being held
on screen. The **Offscreen Kill Tick** game rule (`offscreen_ko`, off by default) decides whether
being off screen costs anything: off, the lens only shows where they are; on, off the screen and away
from the group for 10 s in a level or a minigame starts a 10 s countdown, then a knock-out
(never in a boss arena or bonus room).

### Lives and bubbles (NSMBW rules)

The **Infinite lives** game rule (`infinite_lives`, off by default) means a knock-out never costs a
life, for everyone, bots too: you always come back in a bubble.

On by default; Settings > "Lives + bubbles" turns it off for classic instant respawns
(minigames and editor playtests always use those).
- Everyone starts with **5 lives** (`START_LIVES`). A knock-out costs one, and you
  float back in on a **bubble** that drifts toward the nearest teammate. Anyone in
  play touching it pops you free. LB / Q hides you in a bubble on purpose, for free.
- **The whole team down at once:** "Too bad!", then the level restarts at the last
  checkpoint with everyone's lives as they were.
- **Your last life gone:** you sit out the rest of the level (your card says OUT)
  and come back with full lives for the next one. **Everyone out:** game over, back
  to the map (or lobby) with lives reset and all progress kept.
- **Extra lives:** every 100 coins is a 1-up for the whole team (the coin counter is
  the meter), the 8th stomp in a row without landing (and every one after), and
  the green hearts inside hidden blocks.
- Online, the host's setting decides, and lives travel with each round.

### Mounts (one per world)

Land on one (or GRAB next to it) to ride; GRAB again hops off. A mount takes one hit
for you and runs off, so you can catch it again. Riders stand taller, can't crouch,
pound, carry or be carried, and others bounce off their heads.
- **Gecko** (World 1): no double jump, but hold jump while falling to flutter. Its
  feet stomp anything, spikes included.
- **Snow yak** (World 2): faster, grips ice, and at full tilt rams through enemies
  and bricks.
- **Giant bat** (World 3): four extra flaps in the air, and holding jump glides.
- **Mustang** (World 5, the runaway horse in 5-3): the fastest mount, it rams
  enemies at a gallop (not bricks: that's the yak's) and leaps a little higher.
- **Sea turtle** (World 6): swims. Water (any liquid, lava too) can't hurt its
  rider: it floats on the surface, paddling, and you jump off the water like the
  ground. Knocked off it by a hit (a shark's fin), you don't sink at once: you tread
  water for 3 s (slower, lower in the water, still jumping off it, flashing as it
  runs out) while the turtle panics a moment and then swims back for you. Swim into
  it to climb back on, or jump out onto a bank. Anyone else can grab it first.
- **Camel** (World 7): two extra hops in the air (one per hump), and its tough feet
  walk across spikes.
- **Saucer** (World 8): hold jump in the air to hover level for 1.6 s per jump.
- `Mount.KINDS` picks the theme's mount when a level's `mount` has no `kind` (cave
  gets the gecko, castle the yak, manor the bat).

### Friends

Rescued sprouts (58 kinds, randomized in the cages: the first eight plus cats,
foxes, owls, frogs, axolotls, moles, hamsters, pandas, koalas, lions, raccoons,
hedgehogs, otters and more) hop along behind whoever freed them,
retracing their steps, cheer at the goal, and follow you into the next levels of
a run. Every kind you free is kept in the inventory's **Pets** tab, where you pick
up to 12 to follow you from the start of each level and on the map. They're presentation only, so they never affect online sync.

## Worlds, enemies and NPCs

Eight worlds. The last level of each world (and of Spooky Hollow's graveyard) is a
boss fight.

| | World 1: Sunny Meadows | World 2: Frost Peaks | World 3: Spooky Hollow | World 4: Dragon's Roost |
|---|---|---|---|---|
| 1 | Meadow March (meadow) | Snowdrift Slopes (snow, slippery ice) | Graveyard Gate (haunt) | Ember Foothills (castle, passing, embers) |
| 2 | Burrow Caves (cave) | Crystal Depths (cave) | Creaky Manor (manor, co-op puzzles) | Cinder Keep (castle, quake slabs, synced pounds) |
| 3 | Treetop Trail (meadow, sky islands) | Ice Fortress (castle, lava) | Wailing Swamp (haunt, poison water) | Stormcrag Spire (snow, Dragon Wings, the climb) |
| 4 | Blob King's Glade (boss) | Frost Golem's Hall (boss) | Phantom King's Ballroom (boss) | Dragon's Roost (boss) |

**Bonus boss levels** (`tools/make_boss_levels.py` writes them and adds their island nodes): each island with a
single boss fight has a bonus boss level after its boss level's 3D one (the chain: boss level, its 3D boss level,
the bonus). They're on the islands only, not in the lobby's campaign list; their title cards show their island
number. Each one is a short themed run
(a crumbling bridge over a pit, a bounce block up to a crown, a warp pipe to a bonus room with a gold chest past the
end), then a gated arena with walls above its gates and ledges to dodge from:
- **1-6 Clucksworth's Henhouse:** King Clucksworth alone (`boss_chicken.gd`, hp 6). Beaten, his chick follows whoever helped.
- **2-6 The Slush Pit:** the Frost Golem and the Blob King.
- **5-6 Rodeo Roundup:** El Toro and King Clucksworth.
- **6-6 Skeleton Crew:** Cannonbeard and the Skeleton King.
- **7-6 The Cursed Tomb:** the Pharaoh and the Phantom King.
- **8-6 Abduction Zone:** the Mothership and El Toro.

The rematches put two bosses (4 hp each) in a wider arena. `World.boss_defeated` opens the gates only when the last
boss on the channel is down ("One down, one to go!" before that). `tests/level_smoke.gd` plays all of them and the
Crown Vault after the campaign's levels, and `tests/bot_bosses.gd` benches bots against them too (it adds up every
boss's hp in a duo arena). In a duo arena a bot goes for whichever boss is open to a hit, else the nearer one
(`BotBrain._arena_boss`), and the boss book knows King Clucksworth (dazed after his peck rush hits a wall, winded
after a slam; out of his rush's lane; shockwaves jumped).

**The editor's lists:** the Island tab's list is the islands; the 3D tab's (`WorldEditor.section_entries`) is
every level played wholly in 3D ("3D  1-5  Slime Summit"...), then every 2D level's 3D sections ("1-2  Name  >
section"), in island order. Picking one opens that section from its level's file (asking first if the level held
has unsaved changes). The 3D tab opens with no level in the level editor too: the first 3D level of the list.

**Riding in 3D** (`RigModel._add_ride_map`, `MapPlayer`): the figure sits astride in "ride_map" - the levels'
"ride" pose with each leg spread over the mount's side, thigh down along the flank, shin back - so its feet rest
against the mount instead of through it to the ground (the island sheets have no ride frames, so the figure no
longer copies the sprite's standing pose). It bobs with the gait and turns with its mount, never apart.

**Island numbering** (`tools/renumber_islands.py`, run once on 2026-11-27): each island's levels are numbered in
the order they're played, 2D and 3D alike (World 1: 1-1 ... 1-4 Blob King's Glade, 1-5 Slime Summit, 1-6 the
Henhouse, 1-7 The Coop Rumble; World 3 runs to 3-10). The added boss levels sit in a chain after the boss level,
each on open land with the island's path tiles laid to it. A level's number everywhere (title card, lobby,
speedrun splits) is its island node's id (`Session.island_label`); a map spot saved before the renumbering moves
to its node's new name (`Session.NODE_RENAMES`).

**Island polish** (`tools/polish_islands.py`, run once on 2026-11-28): World 3's graveyard chain (3-6 to 3-10)
and Planet Zorb's 8-4 to 8-6 were moved out into the new land in order going away from the Start (no more
doubling back or zig-zag); props in front of levels and mounts touching a pedestal stepped aside; the desert
crown went back into hiding. Every island got two ? blocks and a spring in its new land, World 1 King
Clucksworth's farmyard by 1-6/1-7 (a coop, hay, banners, three clucklings) and the Wild West hay bales. Like
every island tool it only moves and appends (saves key props and entities by list index) and never touches
the Quoats memorial.

**Island spacing** (`tools/space_islands.py`, run once on 2026-11-28): every island's places (levels, houses,
minigames, pipes) were spread out over the whole island together - pushed apart to about 9 cells, pulled back
toward the places their paths join so routes and the order of play keep their shape, held on land and clear of
the memorial - so none is closer than 6 cells to another and the levels still run in order going away from the
Start. Paths were laid again along the new routes, stray path tiles went back to grass, and props stepped aside
(moved, never deleted).

**The DEV save slot** fills every level the islands lead to (the 3D levels too, read from the island maps)
with all crowns and seeds on load, so it stays at 100% as levels are added.

**Guides' speech bubbles** (`SpeechBubble`): a guide near a player talks in a white chat bubble with a dark
outline and a tail down at its head, the words wrapped to a narrow column (drawn once into its own small
SubViewport, shown on a billboard). Each island's guide stands near the Start where its bubble covers no node,
house, sign or label (placed 2026-11-27); World 1's stays clear of the Quoats memorial garden.

**3D boss levels** (`tools/make_3d_boss_levels.py`): every boss has a level played wholly in 3D, the node
after its boss level on its island (1-5 after Blob King's 1-4, opening once that one's cleared). Each is a course in the boss's theme
(a crumbling bridge over the sea, a terrace with the theme's enemies, a ? block, a spring up to a crown, a
checkpoint, a heart and a sign saying how this boss is beaten), then its arena from shore to shore (MapArenas:
the walls of light, the boss's intro, the island fight from `map_bosses.gd`), with four ledges, a crown, and the
goal flag past it. Slime Summit (Blob King), The Coop Rumble (King Clucksworth: rebuilt bigger by
`tools/clucksworth_arena.py` - 30 x 32 cells of royal farmyard with two big hills, a muddy dip, a raised back
terrace, tall ledges, hay bales, hen coops, banners and fences, and his clucklings running about), Frostpeak Arena (Frost Golem),
Phantom Ballroom (Phantom King), Bone Yard Brawl (Skeleton King), Dragon's Spire (Sky Dragon), Stampede Mesa
(El Toro), Cannonbeard's Deck (Cannonbeard), Sunken Pyramid (Pharaoh) and Crash Site (Mothership).
- **Camera:** in a shut arena the course camera leans toward the boss (a flyer high up too), and an arena wall
  the camera looks in through isn't drawn (`MapArenas.present`), so the fight is never behind a curtain of light.
  A level that starts in 3D doesn't say "the exit pipe takes you back".
- **Everyone down:** players come back at the checkpoint, outside the arena; with nobody left inside, the fight
  resets (`MapArenas._reset`: the walls go, the boss is back where it was placed, asleep and fully healed, its
  minions gone), and walking back in starts it again - so the camera never leans at a fight nobody's in.
- **The 3D Pharaoh** floats where a double jump just reaches him, as in his levels (`MapBosses.LIFT`).
- **Bots fight them** (`scripts/game/map_boss_bot.gd`, the 3D boss book): shut in an arena, a bot strikes when
  the boss's rule says it's open (dazed, winded, hat off or a pound for the hat, the pile to pound, the dome
  low), up beside a high one and in over it rather than into its body, and otherwise waits a way off, hopping
  shockwave rings. The Sky Dragon: friends wait on either side of its line, jump as it skims past, steer onto its
  back and pound together. A bubbled bot lets its bubble drift to a friend; a free one pops a friend's bubble;
  one that lands on a head hops off. `tests/bot_bosses3d.tscn` benches them (two bots and an idle player per
  boss): skill 9 beats eight of the ten inside 50 s and hurts the other two.
- `tests/sim_test.gd` boots all ten (each in 3D, its own boss in an arena, no checker problems) and plays one
  through: in, walls up, beaten, walls down, goal.

**Spins, power-ups and hunters:**
- *Spin attacks* are crowd control: a spin gives an ordinary enemy a red damage tick and a hard shove
  (dazed and harmless for a moment, `Tuning.SPIN_SHOVE_*`), and it takes 2 spins to knock out a small
  one, 3 a bigger one (`Tuning.SPIN_HITS`, by `Enemy.roll_tier`). Stomps, throws and rolls are as before.
  The **Spin kills** game rule brings back one spin, one knock-out (`Enemy._spin_tick`).
- *Power-up attacks* (fireballs, hammers, sun discs, arrows, blaster bolts, bubbles, the lasso and the
  cutlass: `Enemy.power_hit`) still knock an ordinary enemy out in one. On a boss they're only a **chip**:
  it flashes red, and `Tuning.BOSS_CHIPS` (8) chips make one real hit - it takes a lot of them, like
  fireballs on Bowser. Chips closer than `BOSS_CHIP_GAP` ticks count once (its damage ticks); a
  sleeping, blinking or vanished boss shrugs them off with a clink. A hammer stops on a boss, a sun disc
  bounces off it home.
- *Hunters* (`Enemy.hunting`, in `Enemy.walk`): they go for the nearest player, hop up onto platforms
  after them, jump walls and gaps, and drop off ledges to get at them below. The **ghoul** and the
  **mummy** always hunt; in **Gladiator Waves** every enemy does (a growing mix of 16 kinds,
  `Minigame.WAVE_POOL`); the **Enemies follow** game rule makes every walking enemy in a level hunt.
- Bots know all this: they fire power-ups at enemies in range, stomp a spin-dazed enemy, step back
  while their spin cools, and in a boss fight still go for the real hit first - chipping with a
  power-up only while they wait for an opening.

Spooky Hollow carries on past 3-4 into its **graveyard**: 3-5 Moonlit Cemetery, 3-6
Bat Belfry (manor), 3-7 Howling Woods and 3-8 Bone King's Crypt (boss).

| | World 5: Wild West | World 6: Pirate Cove | World 7: Sunscorch Desert | World 8: Planet Zorb |
|---|---|---|---|---|
| 1 | Dusty Gulch (bandits, tumbleweeds) | Shipwreck Shore (sharks, crabs) | Dune Sea (cobras, Ankh) | Crash Site (blinkers, Blaster) |
| 2 | Canyon Rails (movers, vultures) | Walk the Plank (planks over the bay) | Pyramid Steps (mummies, the climb) | Goo Lagoon (tripods, goo) |
| 3 | Ghost Town (ride the bull) | Skull Island (Parrot, wide water) | Tomb of Traps (crumbling floors) | Moon Base Zeta (Moon Boots, lift vents) |
| 4 | High Noon Showdown (boss) | Cannonbeard's Galleon (boss) | The Pharaoh's Chamber (boss) | The Mothership (boss) |

Each world has its own theme (tiles, scenery, parallax, lighting, particles, music
and ambience: `west`, `pirate`, `desert`, `alien`) and its own map:
`maps/dragon_roost.json` (`maps/world_4.json` is a separate, hand-made map),
`wild_west.json`, `pirate_cove.json`, `sunscorch_desert.json` and `planet_zorb.json`.
Pipes chain them: Spooky Hollow's opens after 3-4, and each later world's after its
boss, with a pipe back the other way on every map. The Wild West map has the
Dodgeball minigame and the desert The Floor Is Lava. Beating a world's last level
earns its achievement (the `key` in `Session.WORLDS`). Dragon's Roost is
`levels/roost_1..4.json` (first built by `tools/build_roost.py`); the graveyard and
Worlds 5-8 were first built by `tools/build_worlds.py` with the segment kit in
`tools/level_kit.py`.

Every level hides **3 crowns** (gold, silver and bronze) and some **seeds**, and most have
**trapped sprouts** to rescue. All are saved per level once it's cleared. The lobby shows
the crown count for the selected level; the HUD's top-right tally shows the crowns, the
world's seeds you have ("21") and the sprouts ("1/3") of the level you're in.

### Collectibles

- **Crowns** replaced the medals (the save, the level files and the code still call them
  medals, so old saves keep everything). Every level has the same three, gold, silver and
  bronze, and each is a **wearable hat** once you've found one of its colour anywhere
  (`crown_gold`, `crown_silver`, `crown_bronze`). On top of those, **each world's 3D map hides
  its own crown** (flower, ice, bone, dragon-horn, sheriff, pirate, pharaoh and antenna
  crowns), off the paths: walk to it to find it, and everyone playing gets it to wear
  (`tools/place_world_crowns.py`; a `secret_hat` map entity with `hat = crown_<world>`).
  Crowns are found only: never in the shop or a chest.
- **Seeds:** money, one kind per world (acorn, pinecone, pumpkin pip, ember seed,
  cactus seed, coconut, date, glow spore: `Session.SEED_KINDS`), spent in that world's shop on that world's own pets. Each
  one is there once: `Session.seed_finds` keeps which are found, place by place, and `scripts/game/seeds.gd` how many each
  place has and what each pet costs, so an island's pets add up to exactly its seeds. `tools/spread_seeds.py` lays them out
  and writes the counts (run it again after adding a level). Every **25** found hatch a rare sprout (one
  of the caged ones nobody playing has yet, never one a shop sells) for everyone playing, named on the results screen.
- **Coin kinds** (`scripts/game/coin_kinds.gd`, the same in the levels, the 3D levels and on the islands):
  - Every ordinary coin shows **gold, silver or bronze**. It's only a look: each one is still worth 1. The look
    comes from a hash of the coin's cell, never from a random roll, so every machine online sees the same coins.
  - About **1 in 15** of the coins laid out in a level or map file comes up as a **red coin** instead. A red coin is
    worth **5**, a little bigger, with a higher ding and a bigger sparkle. The `red_coin` entity places one by hand.
    Coins spawned during play (a brick's, a minigame's, knocked loose) are never red.
  - **Blue coins** (`blue_coin`, `set`) are dashed see-through outlines nobody can take. Stomping, spinning or
    Grabbing a **Blue Switch** (`blue_switch`, `set`, `time`), or stepping on it out on an island, turns its set
    into real blue coins for `time` seconds. A clock ticks and the HUD counts down. Take the whole set in time to
    win a **1-UP**. When time runs out, the coins left fade back to outlines and the switch pops back up for
    another go. Coins you already took stay taken. There's a set near World 1's Start and in 1-2 and 2-1.
  - **Green coins** (`green_coin`, `n` = 1..10): **ten hidden in every level and on every island**. The tally
    shows how many of the place's ten you've found, and they're saved as you find them (`Session.greens`;
    online, everyone plays with the host's). The tenth brings out a **green crown** right where it was (crown
    `n = 4`, `medal_4`). It's taken like any crown and adds to the crowns count. A save that found all ten but
    left before taking the crown finds it waiting next time. A level's 3D part counts toward its level's ten.
  - The art is in `tools/make_sprites.py` (`COIN_LOOKS`, `coin_sheets`) and `tools/ink_props.py` (`COIN_INK`).
    `python tools/make_coin_sheets.py` draws just these sheets. `python tools/place_coin_kinds.py` places the
    green coins and the blue sets again. Running it again replaces what it placed before.
- **Hidden pets** (`Followers.HIDDEN`): one per world, hidden much harder (high in a middle level's bonus
  room), sparkling in every colour, and it joins whoever finds it (and everyone playing has
  met it) with five treats. They never come in cages or the shop. In saves and levels they
  keep their old name, `golden_sprout`. No pet starts out gold: that's a stage any of them
  grows up to (below).
- **The HUD card's sprout** takes turns through the ones following you, or only those grown up to gold
  when any are.
- **Stickers** (`scripts/game/stickers.gd`): die-cut pictures of the players, enemies,
  bosses, mounts, things and some silly moments, built from the game's own art. A new one
  for every level cleared (plus Hide and Seek for a hidden pet and Crown Collector for all
  three crowns). They go straight onto the **lobby's wall** in a random free spot: behind
  everything, never over a menu or off the screen. The **Stickers** page (lobby menu and
  front page) shows them all: tick which are on the wall, **Shuffle** them, and drag them
  about with the mouse. Where each is stuck is saved.
- `tools/place_collectibles.py` places the seeds and hidden pets (run it again any
  time: it replaces its own).

- **Getting hit (NSMBW rules):** a power-up is your extra hit. Hit with one,
  you lose it and blink for 1.5 s. Hit without one, you're knocked out (see Lives
  and bubbles). Falling into a pit or water/lava works the same way. A mount takes
  the hit before your power-up does.
- **PvP** (a rule in Settings, off by default, the host's online; always on in Battle):
  players' attacks hit each other (`scripts/game/pvp.gd`): rolls, slides and air
  rolls bowling into someone, a ground pound onto a head, spins, thrown friends,
  Stars, rams and weapons. A plain or running jump onto someone's head is never an
  attack in a level: you land on them and stack, as with PvP off. (Battle still
  counts stomps.) **Every minigame** honours it too (`Pvp.on`): a scrap on the hill,
  a shove in the race, knocking a rival off the paint. A jump onto someone's head
  still stacks you on them there (only a ground pound onto a head is an attack, as in
  a level), and Rugby's teammates never hit each other (`Minigame.team_game`).
- **Coin drop** (a rule in Settings beside PvP, off by default, the host's online):
  getting hit by a player, an enemy or a hazard knocks a quarter of your coins
  (3 to 20) out of your wallet in a fan, Sonic style, with their own jingle. They
  bounce, settle and blink away after 5 s; anyone can grab them after a moment,
  you too, so beating up a friend in a Battle is a way to pass coins around.
  Grabbed ones go back in the wallet but don't count toward the 1-up meter again.
- **Beating enemies:** stomp from above; spin next to them; throw a friend into
  them; or touch them with a Star. Spikies can't be stomped or spun. Turtles turn
  into kickable shells that knock out everything in their path.
- **Enemies:** walker, spiky, turtle, flyer, hopper, pipe plant (some spit fire),
  thrower, crusher, cannon, fire bar. Each theme has its own skins.
  - **Ghost:** creeps toward you only while your back is turned, and freezes
    when you look at it. It floats through walls. Spin it away.
  - **Skeleton:** stomps and spins only knock it into a heap that pulls itself
    back together. A thrown friend, a shell or a Star breaks it for good.
- **Newer enemies** (spread through all three worlds, and in the editor's palette):
  - **Charger:** a boar that paws the ground and charges when it sees you on its
    level. A wall leaves it dazed.
  - **Bomber:** stomp it to light the fuse, then kick it like a shell. The blast
    hurts players, knocks out enemies (other lit bombers too) and smashes bricks.
  - **Diver:** a hawk that swoops from its perch at players passing below.
  - **Splitter:** a big slime that splits into two small ones when stomped.
  - **Mole:** tunnels under the floor as a moving mound, pops up beside you, then
    dives. It only bites once it's fully up.
  - **Jelly:** drifts up and down. The tentacles sting, but landing on it is a
    super bounce (spin it to pop it).
  - **Spider:** waits under a ceiling and drops on its thread when you pass below.
  - **Dropper:** rides a cloud over the group and drops spikies on you.
  - **Puffer:** puffs into a spiky ball when you get close: stomp it only while it's small.
  - **Mimic:** looks exactly like a ? block (except it never blinks). Get close at
    its height and it hops after you; bonk it from below while it sleeps.
- **World 4 enemies:**
  - **Drake:** a dragon whelp that hovers on a figure-eight and spits a fireball at
    the nearest player every `period` seconds. Stomp, spin or throw at it.
  - **Shellback:** an armoured beetle. Stomps bounce off its shell with a clang, and
    spins and rolls don't hurt it. A ground pound on it, a thrown friend, a Star or
    a synced pound's shockwave does.
  - **Ember:** a living lava bubble that leaps `height` tiles out of its lava pit
    every `period` seconds. Only a Star or a synced pound puts it out.
- **The graveyard's enemies:**
  - **Vampire:** walks slowly, then turns into a bat and swoops at the nearest player.
  - **Werewolf:** prowls fast, howls, then pounces at a player on its level. A spin
    only shoves it back.
  - **Ghoul:** hides under the soil until you come within `range` tiles, then claws
    its way up and shambles after you.
- **Worlds 5-8 enemies** (the walker, flyer and thrower also get each world's skin:
  cactus, crab, scarab and martian walkers; vulture, gull and saucer flyers):
  - **Bandit** (West): draws, then fires a bullet straight ahead at a player on its
    level. Jump when you see the gun.
  - **Tumbleweed** (West): bounds along in big hops.
  - **Pirate** (Pirate Cove): a peg-legged swashbuckler that lunges with its cutlass.
  - **Shark** (Pirate Cove): cruises a pool with just its fin showing and leaps out
    at players passing over (place it in the pool's top row).
  - **Mummy** (Desert): shambles after you. One stomp only knocks it into a heap that
    wraps itself back up: stomp the heap again (or spin it) to finish it.
  - **Cobra** (Desert): rears up and spits venom in an arc.
  - **Blinker** (Zorb): a one-eyed alien that teleports right next to the nearest
    player every few seconds.
  - **Tripod** (Zorb): a tall walker that drips goo on players under it. Stomp the
    pod on top (from a ledge or a friend's head), or spin its legs to trip it over and
    stomp it while it's down.
- **NPCs:**
  - **Guides and signs** give tips in speech bubbles. Guide skins: green, blue,
    purple robes, plus the sprout elder, the miner mole, the owl sage, a
    friendly ghost (wisp) and a dragon-hunter knight (World 4).
  - **Captives** sit in cages that you break open with a spin, a ground pound or a thrown
    friend - a cage wired to a puzzle too, which also opens it. In the level editor a
    Caged Sprout's **sprout** picks who's inside (by name and picture; left alone, one is
    picked from where the cage stands).
  - **Helpers** power a channel once enough players gather around them.
- **Puzzles:**
  - **Pressure plates** count weight, and a tower of 3 weighs 3. A plate that wants more
    players than are playing stays down once reached, so solo runs never get shut out.
  - **Levers** flip when you spin next to them.
  - **Gates and moving platforms** react to a channel number.
  - **Quake slabs** (World 4): cracked stone 2 tiles wide that only breaks when
    `need` friends land a synced pound right beside it (`SLAB_REACH`). A lone pound
    knocks dust off and shows how many it takes.
  - **Geysers** (World 4): steam vents that rumble, then blast anyone above them `h`
    tiles up every `period` seconds.
  - Requirements shrink to the number of players, so every level is beatable solo.
- **Bosses:**
  - **Blob King:** hops at players, calls in minions, and gets faster as it's hurt.
  - **Frost Golem:** throws snowballs, then charges into a wall. That brings down
    icicles and leaves it dazed, and only then can you hurt it.
  - **Phantom King:** floats out of reach raining ghost fire and summoning ghosts,
    then swoops at a player. If the swoop ends on the floor it's dazed, the only
    moment to hurt it. It speeds up with every hit.
  - **Sky Dragon:** cruises high over the arena breathing fans of fire, and every few
    breaths dives into a low pass across it. Its back is a one-way platform that
    carries whoever stands on it, and its belly, neck and head hurt. Only friends
    landing a synced ground pound on its back hurt it (one pound is enough when
    you're playing alone): throw friends up onto it (hold up + GRAB), or jump on
    during a low pass. Every hit bucks everyone off, and riders who stay too long
    get bucked too (after 7 s). It speeds up with every hit. It's big: its back is
6 tiles across (the sprite is drawn at twice the usual resolution, `Scaled` in
make_sprites.py), and on a low pass its belly skims the floor, so jump onto it as
it comes. Its arena in 4-4 is 64 x 22 tiles (that stage is 30 rows tall, not 18)
with ledges at 4, 7 and 12 tiles up (the top ones are perches to drop onto it from)
and a geyser in the middle. The arena's `fit` makes the camera frame the dragon
along with the players: it zooms out for the dragon only as far as
`StageCamera.BOSS_ZOOM_MIN` (0.62), then leans toward it with everyone still on
screen. Every locked arena keeps `FLOOR_SHOWN` of floor in view under it, so the
players' feet stay clear of the player cards.
  - **Skeleton King** (3-8): stalks the crypt throwing arcs of bones and raising
    skeletons. A stomp knocks him into a pile of bones for a moment, and only then
    can he be hurt: ground pound the pile (1 damage), or land a synced pound by it (2).
  - **El Toro** (5-4): a rodeo bull. He paws the ground and charges across the
    arena; slamming into a wall leaves him dazed, the only time a stomp, pound or
    thrown friend hurts him (any other stomp gets you bucked off). Once he's angry he
    also bucks, and tumbleweeds bound out both ways when he lands.
  - **Captain Cannonbeard** (6-4): fires his hand cannon, leaps at the crew and calls
    in crabs. Stomps bounce off his big hat: knock it off with a thrown friend, a
    ground pound or a Blaster bolt, then stomp him while he runs for a new one.
  - **The Pharaoh** (7-4): floats 4.6 tiles up, out of a jump's reach from the
    floor, raining fire and raising mummies. Drop onto him from the arena's top
    ledge, jump off a friend's head or get thrown at him. Every hit makes him vanish
    and reappear on the far side.
  - **The Mothership** (8-4): cruises high dropping martians and goo, then swoops
    down over a player and switches on its tractor beam, lifting anyone under it up
    into its painful hull. While it's down low, stomp its glass dome. Blaster bolts
    (there's a Blaster before the arena) hurt it any time.
  - In every fight, the arena locks the camera and shuts its doors until the boss
    is beaten.

## Level editor

Open it with **Level Editor** in the lobby. It works with mouse and keyboard or
with a gamepad, and **F1** shows every control.

The level list (and the World Editor's level picker) uses readable names in play order:
"World 1-1  Meadow March", then "Secret: ...", the Battle arenas and "Minigame: ...",
then your own levels (`Editor.friendly_name`).

- **What to place:** pick a terrain tile or an entity on the left. Like the World
  Editor's, the palette shows each one's icon and name in two columns, grouped by
  kind (Enemies, Hazards, Items...) and A-Z within a group (`Catalog.NAMES` holds the
  friendlier names, e.g. Red Flag (Grab)). Recently used
  ones sit at the top, and every palette section folds away (click its header).
  The **search box** matches names, help text and kinds ("enemy", "hazard",
  "item"...): **Enter** takes the first match, **Esc** clears it, and clicking the
  level hands the keyboard back so WASD pans again. Left-click places,
  right-click erases or deletes, and you can drag entities around.
- **How tiles go down (modes):** **B**rush (sizes 1-5 with `[` `]`), **L**ine,
  **R**ect, B**o**x (a hollow rectangle: walls, rooms), **F**ill (flood fill),
  Replace (**T**: every tile like the one you click becomes the current one,
  only inside the Area if there is one), P**i**ck (eyedropper, or Alt+click
  anytime) and Area (**M**). Area selects a box: Ctrl+C copy, Ctrl+X cut, Del
  clear, Ctrl+V paste (Shift pastes empty cells too, H mirrors the paste).
- **Stamps:** ready-made pieces at the bottom of the palette (pipe + plant, block
  row, staircase, crawl mound, coin arc, ladder to a ledge, plate + gate, timer
  gate, warp pair, fan lift). Click one, then click where it goes. Select an Area
  and press **Save as stamp** to add your own (right-click one of yours to
  delete it). Pasted warp pipes get fresh names and stay linked to each other.
- **View switches:** **G** grid, **K** link lines, **V** things (hide them to see
  the terrain alone), **J** the jump reach guide: arcs from the cursor showing how
  far a running jump and a double jump go.
- **Inspector:** the right panel edits the selected entity. Warp pipes pick their
  destination from a list. With nothing selected it shows the **Level** panel:
  name, theme, music, size, minigame rules, and the **problems** the checker
  finds (no goal, a warp to nowhere, a gate nothing powers...). Click a problem
  to jump to it.
- **Undo / Redo:** big buttons at the top of the palette show how many steps
  they can take (Ctrl+Z / Ctrl+Y, hold to repeat; stick clicks on a gamepad).
  Save shows a `*` while there are unsaved changes.
- **Copy and paste:** Ctrl+C / Ctrl+X / Ctrl+V work on the selected thing or on an
  Area (paste shows a ghost, click to place). Ctrl+D duplicates right next to the
  original, Ctrl+A selects the whole level, arrow keys nudge the selected thing,
  E is the eraser, Home fits the level in view, + / - zoom. The same actions
  are buttons in the palette and the right panel. The clipboard survives
  playtests and also lands on the system clipboard as text, so you can paste
  into another game window or send a piece of level to a friend.
- **Links (K):** lines show which plate, lever, helper or arena powers which
  gate, mover, cage or boss, and arrows show where each warp leads.
- **Minimap:** the whole level along the bottom; click or drag to jump.
- **Autosave:** unsaved work is saved every 45 s and offered back next time
  ("Restore autosave").
- **Accessibility:** A- / A+ change the text and button size (remembered, and the
  top bar wraps onto a second row when it has to). The **high contrast** switch
  (half-filled circle) turns the editors black and white with thick borders.
  Every button has an icon, a tooltip with its key, and a name for screen
  readers (Godot 4.7's AccessKit support); status messages are read out as they
  change. Selected tools get a thick border, not just a colour. Every control has
  a keyboard shortcut, and the whole editor runs on a gamepad (stick moves a
  cursor, A paints, B erases, X picks, Y changes mode, LB/RB cycle the palette,
  triggers zoom, Start playtests).
- **Playtest (F5)** or **Play from view** (starts where the camera is). Pausing a
  playtest offers "Back to editor".
- **Where files go:** running from source, levels save into `levels/`. In an
  exported build they go to `user://levels/`.
- **World Editor** (top bar) switches to the map editor below.

Levels are plain JSON, one string per tile row, so they're easy to read and diff:

```
.  empty        #  ground         %  alt ground (ice in snow)   =  one-way ledge
/  slope up     \  slope down     ^  spikes                     ~  water / lava
p  pipe         B  brick          ?  power-up block             o  coin
H  hidden block C  coin brick     -  half block (crawl spaces)  I  ice block
N  bounce block <  > conveyors    X  crumble block              |  ladder
```

The newer tiles: **ice** slides in every theme; **bounce** blocks throw you up
(hold jump for more, pound them for most); **conveyors** carry whoever stands on
them; **crumble** blocks give way a moment after you stand on them (or bump
them); **ladders** climb with up / down (jump lets go, and climbing off the top
hops you onto the ledge beside it). Newer things: **saw** (a hazard on a path,
like a mover), **bumper**, **fan** (blows players up a column, optionally on a
channel), **timer switch** (stomp or spin it: its channel is on for `time`
seconds), **1-up heart**, and **scenery** (decoration only, any size, behind or
in front of the players).

Entities are `{"type", "x", "y", ...props}`. The full list with every prop is in
`scripts/game/catalog.gd`, which is also what the editor's palette reads.
Channels connect puzzles: a plate, lever, helper or arena powers its channel
number, and gates, moving platforms and cages with the same number react to it.

## World editor

Build your own 2.5D world maps out of your levels. Open it with **World Editor**
in the lobby or the level editor's top bar. It has the same layout and controls
as the level editor: the palette and modes on the left, the inspector on the right,
undo / redo, autosave, A- / A+, gamepad support, and **F1** for every control.

**Skyboxes** (`scripts/map/sky_boxes.gd`, `shaders/skybox.gdshader`): every world map has
a sky of its own, all procedural - Sunny Day's puffy clouds, Frost Aurora's northern
lights and snowfall, Haunted Moon, Ember Sky's smoke and rising embers, Golden Dusk,
Tropical Skies, Scorching Sun's heat shimmer, Alien Nebula's ringed planet and second
moon, Crystal Cavern, Stormy Night's lightning, plus Cotton Candy Sunset and Deep Space
for your own worlds. A map takes its theme's (`SkyBoxes.BY_THEME`) unless the World
map panel's **Skybox** picker gives it another (saved as the map's `"skybox"`). The
camera tilts low enough to look out at it, and a world's first-visit fly-in opens on
its sky. (`tests/sky_shots.tscn` photographs them all.)

- **The map** is drawn from above, north up. Brighter ground is higher, and
  numbers show the height. Dark edges are cliffs, and gold rails with arrows are
  paths. **V** (or **3D view**) shows a live 3D preview beside the map, then big:
  left drag turns it, middle drag pans, the wheel zooms, and WASD pans when it's big.
  **Enter** (or **Enter 3D**) flies around inside it, as does holding the right
  button: WASD to move, the mouse to look, Q / E or Ctrl / Space down and up, Shift
  for fast, the wheel for speed. Esc or Enter leaves, with the camera where you left
  it. **F2** (or **Full screen**, or F while flying) puts the 3D view over the whole
  window, and Home shows the whole map again. The map scene builds that preview with the
  same code it plays with (`MapBuilder.build`).
- **Ground:** grass, path, sand, rock, snow, ice, haunted, cave, castle, autumn,
  flowers, swamp, plaza, lava rock, crystal, bridge or water, with the **B**rush
  (`[` `]` size), **L**ine, **R**ect, **F**ill and P**i**ck modes. Right-click
  paints water.
- **Height (-10 to 10, 0 is ground level):** build pits and caves below it and towers above (the sea lies
  under the lowest land; the Set picker has - / + and a 0 for ground level). **Raise** / **Lower** move ground one step per stroke (the
  right button goes the other way). **Smooth** evens out bumpy ground. **Set**
  paints an exact height (`-` / `+` change it). Raising water makes land.
  Players walk up 1 step and jump up 2.
- **Nodes:** Start, Level, Item House, Minigame, Pipe. Drag them around with
  **Select**, and right-click deletes. New levels continue the map's numbering
  ("1-5" after "1-4") and get a level file the map doesn't use yet.
- **Paths:** pick **Paths** and drag from a node to the node it unlocks. Drag the
  same way again to remove the path, or the other way to flip it. Right-click a
  rail to remove it. New paths carve a road under the rail (a bridge over water;
  turn that off in the Map panel). Unlocking works like the shipped maps: clearing
  a level opens every path drawn from it, the Start opens both ways, and houses,
  minigames and pipes don't open anything past them.
- **Props:** tree, pine, palm, bush, rock, hedge, cactus, mushroom, crystals,
  flower, snowman, fence (either way), lamp post (lights its corner), grave, sign
  (with words over it), ? block (with extra height), coin, decor (the theme's
  scenery sprites 0-5), hay bale, hen coop (`turn`) and banner (King Clucksworth's farmyard). A coin can share a ? block's cell. With a brush bigger
  than 1, a prop **scatters** over the free land under the brush (never on nodes
  or roads); right-drag clears that prop again.
- **Entities:** the palette includes every type in `Catalog`, organized by its
  catalog category; search by name, category, or description. Click to place an
  entity on land; use **Select** to move it,
  the inspector to edit its catalog properties and elevation, **Pick** to copy
  its tool, and right-click or **Del** to remove it. Entities are saved in the
  optional map `entities` array and displayed as their catalog sprite in the
  editor, 3D preview, and map scene. Catalog coin entities can be collected and
  credit the collecting player's wallet; Catalog power-up entities queue their
  configured power for the next level. Spring and bumper entities bounce
  players when touched; fan entities lift players through their configured
  column, and geysers periodically lift players above their vent. Fan channels
  are not connected to 3D map switches yet. Every **enemy** and **boss** in the
  palette is alive on the map (`scripts/map/map_enemies.gd`), moving as its level script does, in map
  units: shooters show their tell (the bandit draws, the cobra rears up) and aim a little ahead of you,
  the bandit only at someone on its level; the charger paws at someone ahead of it, charges, is dazed by
  a wall and skids at a drop; the werewolf howls, pounces and lands dazed (a spin only shoves it back);
  hoppers leap at you and a stomped splitter springs apart in two; the dropper drifts over you dropping
  spikies; the plant comes up and goes down, staying down while you camp it. **Bosses** fight with their
  levels' attack patterns and rules (`scripts/map/map_bosses.gd`): asleep until someone comes near, then
  the Blob King hops at players in turn and calls slimes, El Toro and the Frost Golem charge and are hurt
  only while dazed (a wall, or winded at the end of a long charge; the Golem's slam drops icicles), the
  Sky Dragon breathes fire fans and dives low and takes ground pounds on its back landed together, the
  Phantom King rains ghost fire, calls ghosts and swoops, the Captain's hat must be knocked off first, the
  Pharaoh floats out of reach raining fire and vanishes when hit, the Skeleton King falls into a pile of
  bones to be pounded (two pounds together: 2), and the Mothership beams you up into its hull and is
  stomped while it's down low. Their minions go when they do. With **Player and boss models** on 3D (or
  Auto), each boss is a live **3D model** (`scripts/map/boss_model.gd`), built from its ink sprite's own shapes
  and colours in the player figures' style, with more detail: smooth toon light with a soft highlight, ink
  lines round each part and a heavier one round the silhouette, and no flat colour anywhere - a fine grain,
  each part's pattern in a second colour (the Dragon's scales, the Golem's faceted ice and speckled rock, the
  Pharaoh's striped headdress and banded wrappings, mottled slime, hide and robes), undersides sinking toward
  plum, and halftone dots in the shadows like the sprites. Rounded shapes throughout (no hard blocks). Each
  one plays its sprite's animations by name (`BossModel.MODELS`: parts and animation tracks as data),
  blinks pale when hurt, flashes red with a power-up chip, wears dazed stars, and loses the Captain's hat.
  The **regular enemies** are 3D models too (`scripts/map/enemy_models.gd`, one per sprite sheet so each
  world's skin has its own: the slime, beetle, scarab, cactus, crab, goblin, martian, penguin and pumpkin
  walkers, the bunny and frog hoppers, the bird, gull, vulture, bat and saucer flyers, and the rest of the
  cast), in the same style, with the same patterned colours, facing where they move or look, and playing
  their sprites' animations (the ghoul rising from its mound, the vampire turning bat, the mimic's lid and
  tongue, the plant's bite), in step with the sprite: each looping move fits whole cycles into the sprite's own
  loop (steps, flaps and bites land on its beats, only smoothly), attacks ease into the pose the sprite draws
  (the thrower's arm back, the bandit's draw and kick, the cobra rearing and lunging, the dropper's spiky ball,
  the bomber's cap glowing when lit), and one animation crossfades into the next. A thin near-black outline
  about two sprite pixels thick goes round every model, as round the sprites. Each enemy's body is an oval
  footprint worked from its model's shape (`BossModel.footprint`, long the way it looks: a boar is long and
  narrow), used for touching, stomping and spins (`MapEnemies._inside`); it keeps its nose and front corners out
  of walls and props (`_walk`), climbs a step up over a few frames instead of jumping to it, flyers keep above
  the hills under them, enemies don't stand inside each other (`_separate`), and a player pressed into one is
  eased back out, the enemy shoved where it can move (`_push_player`). An enemy far from the camera (`MapEnemies.MODEL_FAR`) shows its billboard, so
  maps full of them stay quick.
  The map's **friends and props** are 3D models in the same style too (`scripts/map/prop_models.gd`):
  **every pet** you can collect (all 119, each built from its sprite's colours and features - ears, horns,
  wings, hats, shells, manes, tentacles, crests - round its round body), **the
  seven mounts** (lizard, yak, bat, horse, turtle, camel and the saucer with its pilot), the **guides** (each
  skin: the three wizards, the onion elder, the mole, the owl, the wisp and the knight), the **helper**, the
  caged sprout's **cage** (with its sprout inside) and **signs**. Pets follow their leaders as models
  (`MapFollowers`), hopping in step with their billboards' frames and turning to look at the camera when they
  stop; guides talk, the helper cheers, a caged sprout smiles and mounts turn to look at players nearby
  (`MapProps`). Each world map has a guide with a tip and the world's mount resting by its start. All of
  them swap to their billboards with **Models** (live) and far from the camera.
  Off (or on a machine too slow for 3D players), they're their animated billboards. Stomps, spins, pounds,
  thrown friends and rolls work as in a level: with the **Spin kills** rule off a spin
  shoves an enemy back, dazed, and takes 2-3 (by size) to knock it out; a spin attacks
  for its first 0.3 s, its reach against the enemy's own size; and a ground pound's
  landing bumps over everything standing close (`MapEnemies._pound_shock`). Enemies face
  the way they're going as your camera sees it, and whoever they're after while they
  attack (`MapEnemies._face`, each machine by its own camera). The movement power-ups
  work on the map too (speed, jump, triple jump, wings and their glide, moon boots,
  parrot: `MapPlayer.speed_mult` and the rest, as Player's), and Spurs (Run in mid-air dashes), the
  Jetpack, Climbing Claws (grab any wall, climb, kick off it again), the Coin Magnet and the Ankh
  (a hit spends it and puts you back on safe ground). A power-up picked up on the map works there
  and comes along to the next level. The spin-button power-ups fire
  on the map (`scripts/map/map_weapons.gd`, the levels' numbers in map units): fireballs hop,
  the blaster's bolt, the bow's arc, the hammer's high arc, the sun disc out and back, bubbles
  that trap an enemy until a player pops it, the lasso (an enemy ahead, or a friend yanked over),
  and the Cutlass's longer spin that beats anything; a boss takes them as chips. Throwers,
  plants and cobras lob their shots as in a level (`MapEnemies.LOBS`). Each enemy's picture
  faces your camera and leans back toward it from its feet, so it keeps its shape under the
  steep camera and with you jumping over it (`MapEnemies.present`). What's still to port is in
  `3D_PARITY_SPEC.md` (swimming and carrying things need a map design decision first). A touch knocks you back, costs
  your newest power-up, or with none sends you to the nearest stop. Bosses take
  `hp` hits (each blinks a moment after one) and stay beaten. Bots go for them on an Attack signal, or by their
  Protector and Hunter traits. Enemies are billboards with the levels' animated
  sprites for now. The other things work too (`scripts/map/map_things.gd`): saws,
  firebars and cannons; movers and falling platforms; plates, levers, timer switches,
  helpers and gates on channels; hearts, medals, item boxes, secrets, signs, guides,
  warps, checkpoints (a hurt player lands at the nearest), goal flags, cages and
  quake blocks. A path's `dx,dy` means cells east and south. Mounts, hills, bonus
  rooms and arenas stay level-only, and the problems list says so.
- **Playing it:** on the map P1's mouse turns the camera when P1 is on the keyboard in
  local play (Esc frees the mouse). Online the camera stays fixed.
- **Everything the level editor has:** **Box** (O), **Replace** (T) and **Area** (M,
  then Ctrl+C / X / D, Del clears; Ctrl+V pastes with a ghost, H mirrors, Shift keeps
  pasting), Ctrl+A, arrow keys nudge the selected thing, **stamps** (Plate + gate, Lever
  + mover, Timer gate, Warp pair, Enemy patrol, Saw lane, or your own from an Area; a
  pasted piece gets fresh channels and warp names), **K** link lines, **J** a jump
  guide, a **minimap**, and **Play from here** (F6).
- **Inspector:** a node's name (its paths follow a rename), its level file
  (with **Edit this level**, which opens the level editor; come back with
  **World Editor** and the map is waiting), boss flag, minigame, and the
  map a pipe leads to. It also lists the node's paths, with Flip and X. With nothing
  selected, the **Map panel** has the name, theme, size, what the map uses, and
  the **problems** `MapCheck` finds. Click a problem to jump to it:
  - errors: no Start, a level that can never be unlocked (with why: no path, a
    path drawn backwards, only reachable past a house), a missing level /
    minigame / map file, a node in the water, two nodes on one spot or with one name
  - warnings: a pipe to nowhere, land players can't walk to, a prop in the way
- **Play this map (F5)** walks the map as it is, saved or not. Every node starts
  open; untick that in the Map panel to unlock from your real progress. Levels
  return to this map, and pausing on the map offers **Back to world editor**.
- **Where files go:** `maps/` from source, `user://maps/` in an exported build.
  Maps keep the `tools/build_maps.py` layout byte for byte (one terrain row per
  line, one node / path / prop per line), so existing maps play unchanged and
  diff nicely. The optional `entities` array stores each entity's `type`, `cell`,
  `elevation`, and Catalog properties. `elevation` is separate from Catalog's
  `h` property (used by entities such as fans and gates). Pipes can lead to any
  map file, and level nodes can point at `user://levels/`.
- **Game packs (next):** `MapData.dependencies()` lists every level, minigame
  and map file a map points at, which is what a pack of maps + levels needs to
  bundle. Keys a map file has that the editor doesn't know are kept when it saves.

Map files are documented at the top of `tools/build_maps.py` (running it **overwrites** maps, including editor changes and everything the island tools added; to redo an island use `make_open_islands.py`, which keeps them):

```
height  rows, one char a cell: 0-9, A = 10, a..j = -1..-10      ground  rows of g p s r n i h c k a f m t l y b, "." = water
nodes   [{id, type: start|level|house|minigame|pipe, cell: [x, z], level / game / to / boss}]
paths   [[from, to], ...]           props   [{type, cell: [x, z], height / pic / text / across}]
entities (optional) [{type, cell: [x, z], elevation, ...Catalog properties}]
```

## Islands, 3D sections and building in 3D

- **The 3D view in the World Editor patches, not rebuilds:** the terrain is built in 12 x 12 chunks
  (`MapBuilder.terrain_chunks`); an edit to the ground (heights, grounds, the hills) rebuilds only the chunks and
  grass it touched (a few hundredths of a second; the whole island takes about one). If ground moved under a
  prop, node or path, the whole view follows once you pause (`PV_PAUSE`). `tests/editor_build_probe.tscn`
  measures it. The 3D tab's list has the 3D Battle arenas and minigames too ("Battle: ..." / "Party: ...").

**Islands** are what the world maps are now called (the 3D hubs you walk between levels): the World Editor
is the **Island Editor**. Its files and code keep their old names (`maps/`, `MapData`, `world_editor.gd`).

**3D sections inside levels** (`scripts/entities/portal3d.gd`, `World.enter_section`): a level can hold 3D
areas of its own, saved inside the level's file (`"sections": {id: an island in MapData's form}`). A **3D
Portal** (Secrets) leads into one. **Portals are always the way between 2D and 3D; tree-stump pipes are for
moving between parts of a level in the same style.** A ring portal (`look` "portal", the default; "pipe" is the
older crouch-on-a-pipe look) stands on the ground: stand in it and push **Up** - a fresh push while standing
(`Player.up_pushed`), so a keyboard's W works but Up held from a jump or a stick aiming high doesn't; Down does
nothing - that's pipes and you're drawn up into its middle, spinning faster and shrinking away (`Player.enter_portal`,
`warp_portal` in the lockstep state), and you come back out spun out of its middle. Inside, the section's way
in and its exits are 3D ring portals too (`MapBuilder.portal`: a dark oval frame round the same turning swirl,
a shader on one quad, turned to face the course camera): everyone spins out of the way-in portal on arriving,
and at an exit (stand in it, press Play) everyone is drawn into its middle before the fade (`WorldMap.leave_by_portal`,
`MapPlayer.portal_k`, presentation only). The 2D level is held exactly as it is, and the section (a `WorldMap` with `section` set) runs on the same ticks of
the same online round - no loading screen, no new round, nothing to sync. Its exits (pipe nodes, drawn as
portals in a section) lead back out of the portal they name (`portal`, else the one you came in by), its goal flag clears the level for everyone, and
drop-ins and drop-outs in there carry over. A level's **Level starts in** can be one of its sections (the
first step toward whole 3D levels). World 1-1 has one: the **King's Coop** (`tools/add_kings_coop.py`).

**Editing them:** the level editor's Level panel lists its 3D sections (Edit in 3D, Delete, New 3D section,
Level starts in), the portal's inspector has Edit its 3D section / New 3D section, and the top bar's **3D**
button jumps straight in. A section opens in the Island Editor (`Session.section_edit`), whose Save writes
the level's file and whose **2D level** button goes back with it.

**Building in 3D** (Island Editor): it opens in the big 3D view (V switches to the 2D map, remembered).
There, left uses the tool on the cell under the mouse (a ray walked over the diorama: `_pick_cell`), right
erases, middle drag (or Alt + left) turns the view, Shift + middle pans; the brush shows as lit cells.
**Edit in 3D** turns it back into a preview.

**Editing together online** (`scripts/ui/editor_share.gd`, `Net.editor_send`): connected online (a hosted
game or a room code), **Share** in either editor sends your level or island to everyone in the room; from
then on each change goes out as a patch of just the rows that changed (tiles, heights, ground) and whatever
else changed (things, nodes, props, name...). Patches merge row by row, so friends painting different parts
never undo each other. Everyone sees the others' cursors in their colour with their name, and saves their own copy.

**Icons** (both editors): every palette icon is trimmed to what it draws and squared (`Catalog.palette_icon`,
`fit_icon`), dark ones get a light ring, and the zones, the portal, the hidden block and the island nodes have
drawn icons of their own (`scripts/ui/drawn_icons.gd`). `tools/check_sprite_edges.py` lists sprite frames
whose drawing runs into the frame's edge; every sheet now has room round it (`make_sprites.PAD`,
`BOSS_PAD`, and `inkstyle.PAD` to match).

**2D hubs** (`scripts/entities/hub_door.gd`, the level editor's **Hubs** group): the islands' nodes as things
in a level, so a side-on level can be a hub. Stand in front of one and press **Up**:
- **Level Entrance** (`level_door`): a little display of a level (its number, its name, the crowns found in
  it, a tick once cleared, a padlock while shut). It plays the level, and clearing it (or the pause menu's
  **Back to hub**) brings everyone back out of the same door (`Session.hubs`, `hub_arrive`; online they go
  with the round).
- **House** (`house_door`): the islands' Item House, Lucky Slots and 1-UP House (once per cleared level), a
  Shop (it sells for the level's island's seeds), or `powers` (a power-up each, there and then). Everyone
  holds still while each takes their turn (`World.hub_menu`, the islands' MapMenus).
- **Minigame Door** and **Hub Pipe** (on to an island, or to another hub level: out of its pipe back).
- Each opens once `needs` (a level) is cleared and `crowns` crowns are found. Their inspector picks levels,
  minigames, islands and house kinds from lists. Only P1 starts levels unless the game rules say anyone can.
- **Fast travel** (`World._tick_hub_travel`): in a hub, P1 **holds** LB / RB (Q / R; touch: the TRAVEL buttons) for a
  second - a ring fills over them - and everyone hops to the previous / next open door (left to right; shut doors
  skipped; it wraps round), as on an island. P1's short LB tap still bubbles them, on letting go; an RB hold that
  picks something or someone up is a grab, not travel. Counted in ticks of synced input: online every machine hops
  together.
- **Place Name** (`hub_place`): a named box (as the Island Editor's Places). Walk into it and the title along the
  top reads "...  -  Sprout Village" (presentation only: the smallest box you're in wins).
- **Island Prop** (Decor): the islands' props (trees, fences, lamps, crystals...) dressing a 2D level, so
  both editors now place the same things: the Island Editor's Nodes and Props are the level editor's Hubs
  and Island Props, and every other Catalog thing is in both.

**Fully 3D levels:** a level whose **Level starts in** is one of its 3D sections is played in
3D from the start. If its 2D part is empty, it's **3D only** (`Level.three_only`). Its file has no `tiles`,
`spawn` or `entities`. Loading makes the little landing the level needs underneath and saving leaves it out
again; paint or place anything on it and the level has a 2D part again. The level editor opens a 3D-only
level straight in its 3D part. Shared editing still passes the whole level (`Level.to_dict(true)`). All the
3D levels (the bosses' and Clover Climb) are 3D only (`tools/make_3d_boss_levels.py`, `build_3d_sample.py`).
`tools/reshape_3d_levels.py` then sets each course in a valley (run it again after either): rocky ridges with rolling
relief, peaks and the theme's woods along both sides, sloping out to a beach; the course's own cells are untouched,
its sea gaps cut across as gorges, and the ridges' inner faces stand `RISE` steps over the course so nobody walks
round a bridge or an arena (`"valley"` in the section lets a re-run crop back to the course).
**Race** and **Speedrun** play them too. The islands' numbered levels that aren't in the campaign list (the 3D
levels, and 2D ones such as 1-6) get level numbers after the campaign's (`Session.island_levels`,
`race_count`, `index_of_path`), so they're picked and played online by number like any other.
Race's level picker shows each world in island order, marking the 3D ones. A world's Speedrun runs its levels
in island order, 3D ones included (`Session.world_run`, `World._speedrun_next`). A 3D race uses its goal flag as
the finish line (`MapGame` "race"). Online rounds carry the Race switch (`info.race`).
`tests/levels3d_test.gd` checks all of it. The level editor's **New 3D level** makes one
(`Level.blank_3d`: a course from the Start up to a goal flag, a checkpoint half way) and opens it in the
Island Editor. What happens in any 3D part of a level is the level's (`World.section_got`, `section_ko`):
crowns, seeds, caged sprouts and hidden pets found there count toward its totals and its save; its clock
runs on in there; its goal flag clears the level; with lives on, a knock-out or a fall into the sea costs
a life (back at the last checkpoint), and everyone out is game over. The HUD in there counts the level's
crowns, seeds and sprouts. `levels/clover_climb_3d.json` (`tools/build_3d_sample.py`) is a sample;
`tools/check_levels.py` skips 3D levels (nothing side-on to check). Every boss has one too (the 3D boss levels).

**The course camera** (a level's 3D parts; `WorldMap._course_camera`, `MapData.camera_mode` / `camera_dir`):
low behind the group (36 degrees), facing the way on - from the Start toward the goal flag, to the nearest
eighth, or the way the Island Editor's **Camera** picker says - looking a little ahead and framing everyone
(barely ahead with one player, so they stay in the middle). It tilts down to 5 degrees, and rides up over the
ground and any hill or ledge between it and the group so it's never stopped in the ground or looking into a
hillside (`WorldMap._clear_of_ground`).
The stick or mouse turns it all the way round, and it stays where it's left (looking ahead the way it faces);
only its tilt keeps to the course camera's range. An island (or a level that picks **Free**) keeps the island's
higher free camera.

**Open islands** (the shipped islands since v67): 3x the size of their hand-made layouts, on **relief** - a
height at every corner of the grid (`MapData.relief`, saved as `"relief"` rows in tenths of a step) added to the
cells' own corners, so the terrain mesh, the exact collision online (`MapCollide`: slopes steeper than
`STEEP_NY` are rock faces you slide down, not walk up) and everything standing on the ground all follow it.
`"blend"` names the island's grounds for the terrain shader (`shaders/terrain.gdshader`: grounds meet in a
ragged edge, steep slopes are drawn rock, the tallest ground snow), with grass tufts and wildflowers over it
(`MapBuilder.grass`), plants sized to the player (`GROW_SIZE`, `TreeModels`), places sized to it
(`NODE_SIZE`), paths that follow their road (a path's third entry: its corners; one unbroken ribbon, mitred at
the bends, in the compass pin colour of the place it leads to - gold levels, green pipes, purple party games,
orange shop... - grey while locked: `MapBuilder.ribbon`, `path_colour`), named `"areas"` the title
shows as you walk in, and lakes that are pools. `tools/make_open_islands.py` built the shipped ones from
`tools/island_sources/`; everything it does, players can do in the Island Editor (`TerrainTools`): the
**Hills** brushes (Raise, Lower, Smooth, Flatten, Roughen, Erase), **Woods** (the theme's own wood under the
brush), **Places**, and the Island panel's **Make it 3x bigger**, **Make the terrain**, **Plant woods**, **Name
places**, **Flatten all**, the **Ground layers** pickers (a ground painted on an island with hills joins a free
patch layer by itself, `TerrainTools.blend_in`) and the **grass** switch (`"grass": false`); a path drawn on an
island with hills lays a winding road (`TerrainTools.road`). **M** on an island opens the full map
(`MapScreen`): every island, its levels, houses, pipes and places, and everyone on it.

**Rebuilding the open islands** (`python tools/make_open_islands.py`): builds each island 3x bigger from its small
layout in `tools/island_sources/`. A rebuild reads the island's current map (from `maps/`, or from another folder
with `--keep-from DIR`) and keeps everything the tool doesn't make itself, so caves and hand-placed content survive:

- the `cave` entry (its pond is found again, so the mouth follows a moved pond; a cave in a small layout is scaled to the big map)
- what `fill_islands.py` placed: seeds, warp pads, coins, enemies
- green and blue coins and blue switches (`place_coin_kinds.py`)
- the world tree and big trees
- island crowns, and the 3D levels' doors and their paths

Single-cell ponds are removed. Names after the script limit it to those islands (default: all eight).

| Flag | Does |
|---|---|
| `--write` | write into `maps/` (without it the result goes to `tools/island_preview/`, so a trial run is safe) |
| `--out DIR` | write into `DIR` instead |
| `--keep-from DIR` | keep things from the maps in `DIR` instead of `maps/` |
| `--no-keep` | keep nothing; build only from `island_sources/` (the old behaviour, which drops caves and added content) |
| `--force` | write even though the rebuild would lose something |
| `--help` | the same list |

When it refuses: if a cave's pond is gone it stops and writes nothing, and `--force` can't override that (move the
cave or restore the pond first). Anything else a rebuild would lose, such as a node moved by hand, is listed, and
nothing is written for any island unless you pass `--force`. Check a rebuild with `python tools/test_islands_keep.py`
(it also checks that World 1 and World 2 each have a cave whose mouth sits in a pond; it writes nothing into `maps/`).

**Slopes and hills** (islands and 3D levels alike; `MapData.corners`, `MapBuilder.terrain`): each cell's top
is four corner heights. With **smooth hills** (every map, unless its Terrain says **Blocky**) the cells round a
corner that are a step or less apart share it at their average, so gentle rises roll into slopes; taller cliffs
(more than 2 steps), coasts, pools and the cells nodes stand on stay sharp. Two cells sharing an edge meet at
both ends of it or at neither: a 2-step rise that a 1-step cell links up rounds along its whole length (until the
sea, a pad, a ramp, a ledge or a taller cliff ends it), and one that nothing links stays a cliff - paint **Sharp**
to keep a rim a ledge. A node's pad and a ramp keep their own corners, and the smooth ground round them meets
those corners; ramps that meet on a corner (an L, a diagonal stair) share its height. No V-shaped wedge step
anywhere (`godot --headless --path . res://tools/wedge_count.tscn` counts them per island: 0 on every shipped
one, and map_test checks it). The Island Editor's Height row adds
**Ramp** (a slope down to the cell's lowest neighbour, however far), **Sharp** (always a flat-topped block,
a ledge to jump) and **Auto** (the map's rule) - saved as `"shape"` rows (`.` auto, `r` ramp, `x` sharp)
and `"smooth": false` for blocky. The 2D map shows them too: sloped cells shaded light on their high corners
and dark on their low ones, cliff lines only where the ground really drops, a ramp's yellow arrow pointing
downhill and a sharp block's bold frame. Sides drop from a cell's edge to its neighbour's a step-tall strip at a
time, so slopes and blocks meet with no gaps; collision is the mesh, so you walk up them, and things placed
on a cell (`cell_top`) and enemies (`surface_y`) stand on the slope.

**Bubbles in 3D** (`scripts/map/map_bubbles.gd`, on the islands and in 3D levels alike): knocked out (hit with
no power-up left; in a level's 3D part, into the sea too) you float in a rainbow bubble where you went down.
Steer it; left alone it drifts to the nearest friend, and a friend touching it pops you back in. A tap of
LB / Q bubbles you on purpose (a tap: P1's hold is fast travel on an island). Everyone bubbled: "Too bad!",
and they pop back at the last checkpoint (on an island, the nearest stop). In a level's 3D part with lives
on, the knock-out costs a life first, and with none left you sit out (in 3D, and back in 2D).

## Bosses, pets, mounts and power-ups on the islands

- **In memory of Quoats:** a memorial in the flower meadow on World 1's south shore, off the path below the Start:
  a marble stone carved with the words, between two lamps and flowers. Any island's grave can carry words
  (`"text"`): a bigger, paler stone with them carved on its face and shown over it (`MapBuilder.grave`).

- **Boss arenas in 3D** (`scripts/map/map_arenas.gd`): an arena placed on an island (w x h cells round its
  cell, 12 x 10 to start) shuts with glowing walls when someone walks in while its boss lives, pulls everyone
  in, plays the boss's intro (banner, theme, roar), and keeps the boss inside, its patterns sized to the box.
  Heavy landings and slams send **shockwave rings** along the ground (jump them), with camera shake. The Sky
  Dragon's back is a platform you ride (carried along, one-way, bucked off after a while), and pounds landed
  there together hurt it.
- **King Clucksworth** (`boss_chicken`): an oversized rooster king. Peck rushes (a wall dazes him), flap
  jumps that slam down a shockwave (it winds him), eggs lobbed at players, and feathers once he's angry.
  Stomp him while he's dazed or winded. 2D and 3D, with a model and both art styles. On the islands hay
  bales, coops and tall ledges stop his peck rush cold (dazed) as his arena's walls do, and each clutch he
  lays hatches two **clucklings** at his feet (up to four about).
- **Clucklings** (`chick`, `scripts/entities/chick.gd`; Enemies): the King's tiny brown hens - his own sheet
  drawn small and tinted in 2D, his own model shrunk, recoloured and without the royal things in 3D
  (`EnemyModels.chick`, `MapEnemies.SMALL`). Quick, and they go for the nearest player. Stomp them.
- **Boss pets:** beating a boss gives everyone playing its own pet (`Session.BOSS_PETS`, `Followers.BOSS_FROM`).
- **Seeds are each island's currency:** its shop sells its own pets for the island's own seeds (found in its levels
  and out on the island itself), and the counter shows how many of them you've found (`Session.island_seeds`, `buy_seed_pet`).
- **Mounts are ridden on the islands** (`scripts/map/map_mounts.gd`): GRAB on and off, each kind's own
  moves (flutter, flaps and glide, hover, camel hops, the turtle swimming over water, yak and horse ramming at
  a sprint, the lizard stomping anything), its sprint and pound sounds and effects; a hit knocks you off and
  it runs off, then wanders home.
- **Power-ups show on you** (`scripts/game/power_looks.gd`): hand-held ones in your hand, boots at your feet,
  wings and the jetpack on your back, the parrot on your shoulder, a gold shimmer for the Ankh - the same
  pictures as the HUD's (the Blaster's HUD icon is its hand-held design now). On the islands the Bubble
  Blaster blows real see-through bubbles that swell round what they catch, and shots aim a little toward the
  enemy you face, with a wider reach.
- **Loose props** (`scripts/map/map_carry.gd`): on the islands and in the 3D levels and arenas, rocks, bushes,
  mushrooms, crystals, cacti, hay, fences, lamps, snowmen and flowers can be picked up (GRAB beside one: you bend
  down, grab it with both hands and lift it overhead, hands on its sides) and thrown (GRAB again). Lighter ones
  fly further; boulders grown big on the open islands stay put (`MapCarry.MAX_HEFT`). A thrown prop knocks
  enemies down and bonks other players, and lands dead where its arc said. At rest it's a box you bump into
  (flowers you walk through). Plain sums on the online grid, in the lockstep checksum. Mushrooms are bouncy: land
  on one at rest and it springs you up (higher with Jump held) and squashes; the 2D islands' mushrooms are red or
  purple to match and bounce the same way (`IslandProp.touch`).
- **Throws carry momentum** (players and props, `MapStacking.momentum`): your own ground speed and part of a
  jump's rise go into the throw, so a sprinting jump throw flies much further than a standing one. The arc
  preview (`MapThrowHints.simulate`) flies the same sums against the same boxes (`MapCollide.flight_hit`) all
  the way to the landing.
- **Crosshair** (`scripts/map/map_crosshair.gd`): holding a power-up that shoots, a ring floats where your shot
  goes, snapping red onto the enemy it would help itself toward (`MapWeapons.aim_target`) - and with PvP on (or
  in battle / laser tag) onto other players and bots too, whom the shots then hurt. Holding a prop shows it too:
  a locked throw flies an arc that lands on the target, leading a moving one (`MapCarry._aimed`).
- **Prop hits and catches:** a prop that hits a player knocks them back the way it flew and dazes them
  (`MapCarry._push`); GRAB just before one reaches you (`MapPlayer.catch_t`, `MapCarry.CATCH_TIME`) catches it
  overhead, ready to throw back.
- **Pointed shots:** arrows and lasers are drawn pointing the way they fly, per camera
  (`MapWeapons.POINTED_SHADER`), not as flat billboards.
- **Riding:** the 3D rider holds the reins, both hands low in front (`RigModel.REINS`, the "ride_map" pose);
  `RigModel.grip` puts the hands on anything (two-bone reach, `grip_arm`).
- **Splitscreen:** on islands and in 3D levels, everyone playing on this machine always has their own window (up to 8),
  in player order, whether they stand together or far apart. Views never join or change places (`MapSplit`). Each is
  its own small viewport, all of them together one screenful, and turns on its own player's stick or mouse
  (`MapSplit.turn`). Cards, compasses, notices, hints and the minimap keep to the free space and scale to fit
  (`Hud.float_cards`, `Hud._notices_in_windows`, `WorldMap._place_hints`). 2D levels share one camera.
- Island enemies and bosses are drawn at their 2D size next to the player (`MapEnemies.PIXEL` 0.025), the
  pets twice as big as before, and the 3D models' colours are the sprites' (converted to linear light).
  Stomped 3D enemies squash flat and sink; anything else knocks them tumbling and they burst into pieces.
- A **roll** into an enemy too big to bowl over shoves it back and stuns it, harder and longer the faster you
  roll (Tuning.ROLL_HIT_*), in levels and on the islands.
- Power-ups pop out of ? blocks on the islands; pets stay with their own player (gone while they're down,
  back when they are); sounds on the islands are positional 3D sounds, and enemies' attack sounds sit under
  the players' own.

## Graphics: each part in its own style, Quality and Performance mode

The pause menus (big and small), the main menu and the lobby's menu have a **Graphics** page (SettingsRows
"graphics", listed under Bots and above Settings): Quality,
then each part's style, then the art style for everything else, the 3D models master switch, Performance
mode, 3D resolution, lighting effects, Shadows, camera zoom, shake, rumble and fullscreen (moved here from
Settings).

- **Each part in its own style** (`scripts/game/styles.gd`): Players, Hats, Pets & mounts, Enemies & bosses
  and the HUD each pick **3D, Ink or Pixel** (`<part>_style`). 3D is the part's models (with ink sprites for
  anything of it with no model yet), and needs the **3D models** master switch (Auto turns 3D off when the game
  runs slow); everything else (levels, items, effects) follows **Everything else** (`art_style`). Art picks each
  sprite sheet's ink or pixel by its part (`Art.frames(sheet, style)`, `Styles.part_of_sheet`), so mixes work
  everywhere, live.
- **Levels have their own style** (`Styles.level_style`, `Level.style` / `play_style`): while a 2D level is
  played, every part set to 3D shows in the level's style instead - players, HUD portraits and the rest drawn
  flat as the level is (Ink, or Pixel when the levels are Pixel, or what the level file's `"style"` says). A part
  set to Ink or Pixel keeps that. A 3D section inside the level, the islands and the lobby are each part's own
  style again (3D models and all); the switch is live, as a Graphics change is. (On the way to levels made
  wholly in 3D, Ink or Pixel - not just a performance setting.)
- **Like a resource pack**: the styles are purely visual and complete - every sprite sheet, tile set, backdrop,
  hat, trail, chest, the players' sheets, the effects (`tools/ink_vfx.py`: soft ink twins of all 46) and the HUD
  heart have an ink and a pixel version - and a switch redraws everything on screen there and then:
  `Art.refresh_tree` swaps tagged sprites, and works out any other picture from the file it comes from
  (`Art.restyle_texture`: a sheet's frame, a tile, a hat, a chest, an effect, a trimmed HUD icon, a 3D sprite's
  material), and the 3D parts rebuild (players, enemies, pets and mounts - ridden ones too -, chests, hats).
  `tests/style_switch_test.tscn` (a run_tests suite) checks it on an island and in a level: all Low leaves
  nothing ink, all Medium nothing pixel that has an ink twin, and a mix keeps each part in its own style
  (`tests/style_audit.gd`).
- **Everything else** can be **3D** too (the default, and what High sets): 3D wherever there's a 3D version,
  ink for everything that has none yet (`Art.ink_on()` is true for 3D and Ink).
- **Quality** sets them all at once: **High** (3D), **Medium** (ink), **Low** (pixel, and no lighting effects,
  ambient bits or 3D shadows); set any one part after and it reads **Custom**. All of it is saved with the
  settings (`user://settings.cfg`) and comes back next time.
- **Zoom keys**: **-** and **+** (or =) step the camera zoom in levels and on the islands, with a moment's
  "Zoom 30%" on screen (`StageCamera.zoom_key`).
- **In a browser** (the Compatibility renderer) the enemies', bosses', mounts' and guides' models skip the
  sRGB-to-linear step they take on desktop: there it made them come out dark next to everything else.
- **Performance mode** (3D: the islands and 3D levels): 3D models only close to the camera (16 units), ink
  sprites further out, and enemies far away (past 30) in pixel (`Styles.model_far`, `pixel_far`).
- **The HUD's pictures in its style**: the players' cards, the pets on them and in the menus, the mounts and the
  power-ups are their 3D models' pictures with a 3D HUD (`scripts/ui/icon_studio.gd`: an offscreen stage renders
  each once, the 2D picture stands in meanwhile), else the sprites in ink or pixel - every one cut down to what it
  draws (`Hud.sprite_icon`), so none shows tiny in its spot.
- **Measured** (`tests/style_bench.tscn`, run in a window: each Quality on the World 1 island, Clover Climb and
  World 1-1 with 8 players, vsync off; it checks High costs more than Medium and Medium more than Low, per scene):

  | quality | island frame / gpu | 3D level frame / gpu | 2D level frame / gpu |
  |---|---|---|---|
  | High (3D) | 6.4 ms / 1.60 ms (2558 draws) | 6.0 ms / 1.55 ms | 8.0 ms / 0.69 ms |
  | Medium (ink) | 3.0 ms / 1.32 ms (316 draws) | 2.7 ms / 1.25 ms | 6.1 ms / 0.67 ms |
  | Low (pixel) | 2.2 ms / 0.61 ms (162 draws) | 2.0 ms / 0.47 ms | 5.8 ms / 0.25 ms |
  | High + Performance | 5.0 ms / 1.37 ms (2020 draws) | 5.1 ms / 1.32 ms | 7.6 ms / 0.70 ms |

  (Before the figure became one mesh: see below. The island on High is now about 850 draws.)

## Performance (and the browser build)

- **A 3D player is one mesh** (`RigModel._body`): its 18 capsules in one ArrayMesh, each rigid on its own bone
  of a `Skeleton3D` (`_capsule_into`, `Skin` binds at identity), so a figure is one draw per pass (body, ink,
  rim, ink style's outer ink) instead of 18. The capsules' places are still `_parts` (empty Node3Ds the costume
  gear and hats ride); which body part a capsule is and its limb group are in UV2, and the limbs behind the body
  are one instance uniform (`far_groups`). The World 1 island on High went from about 2,480 draws to 850, a 2D
  level on High from 830 to 260.
- **In a browser** (`OS.has_feature("web")`): the island sun's shadow has two splits, not four
  (`MapBuilder.LITE_SHADOWS`), and the off-screen lenses redraw every other frame and only two "quiet" ones show
  (`OffscreenLens.HALF_RATE`; each lens draws the level again).
- **Shaders in a browser** (`ShaderWarm`): WebGL builds a shader the first time it's drawn, and a browser that
  has never run the game takes over a second for some of them (a fresh Chrome profile: 170 programs, about 36 s).
  Behind a loading screen, and on the title's island (`ShaderWarm.stage` / `reveal`), things come into view a
  few looks a frame: one look while frames are slow, doubling up to 32 while shaders come from the browser's
  cache, so no frame freezes long enough for Chrome's "Page unresponsive" and a warm load stays quick. The
  title builds only the island it shows (the next one when it switches, the last one taken down), and its menu,
  sky and island each get a first frame of their own. `?hitch` on the address prints `BOOT` steps (ms from the
  engine's start) and every slow frame.
- **Shaders built ahead, off the page** (`tools/web_shaders.js`, put in the page by `export_beta.py`): on a computer
  with a Chromium browser, a worker with a WebGL context of its own builds the shaders in the background, from a list
  of every one the game uses (`tools/web_shaders.json`); the engine then gets each from the browser's cache. The
  engine waits for the ones it starts with (they're built while it downloads, 25 s at most), and the loading screen
  for the ones its island or level draws (`Loading._shaders_coming`, 90 s at most), the page answering all along.
  In batches of 120: Chrome only keeps about the last 300 built, and an island asks for nearly 400. The picked
  island's first batch is built while the title and lobby are up (`Loading.build_ahead`), and nothing is while the
  engine's busy or a game's on: its own work waits behind it.
  `?noshaders` turns it off, to compare. After changing shaders or materials (the export prints a NOTE) make the list
  again: `python tools/web_bench.py --scene=res://tests/shader_tour.tscn`, then `node tools/record_shaders.js`
  (about 15 minutes). An out of date list is safe: a shader that's not in it is built the old way.
- **Nothing 3D drawn before the warming** (`Loading._hold`): a new scene used to be drawn whole in the frame it went
  in, before `ShaderWarm.build` hid its things: 34 s in one frame on an island in a fresh browser.
- **The title in a browser** is the video or, till that plays, a plain sky: never the live islands (it used to build
  them after 5 s without a picture, which froze the page on a slow connection).
- **Ctrl + wheel** doesn't zoom the page: Ctrl is ground pound and the wheel the camera's zoom.
- **No instance uniforms on many things**: WebGL has room for only a few thousand, and a map full of models
  ran out (garbage values: dark, flickering model-to-billboard dissolves). A model's dissolve (`swap_k`) is a
  plain uniform: it shares its look's materials while whole and has copies of its own only while part way
  through its swap (`BossModel.set_swap`).
- **Cheaper ticks**: the bots look through per-kind lists (`World.bot_list`: enemies, hazards, coins, bosses...,
  rebuilt when an entity comes or goes) rather than every entity, every bot, every tick; `_interact` tests each
  entity's box only when its start-of-tick box (grown 64 px) is near the player; GroundTilt rests while its body
  is still and settled; the island's location card has its places' centres worked out once
  (`WorldMap._node_centres`), its player pushes check distance before stacks, and `MapGrounds` skips plain ground.
  With 24 players: a 2D level's tick 5.9 ms -> 4.1 ms, the island's 6.7 ms -> 4.6 ms (on this PC).
- **Island bots** work out once a tick what's the same for all of them (`BotBrain._map_cache`: the human they
  follow, their places in line, the enemy nearest whoever a Protector guards), and look for spike traps in
  `MapThings.spike_traps` rather than every thing: the same choices, 0.70 -> 0.48 ms a tick with 23 bots.
- **Level bots** likewise (`BotBrain._level_cache`: the people and the bots, places in line, who's standing, who's
  bubbled, the hazards' rects, the coins sorted along x; `BotTactics._threats` once a tick; the boss plan made once
  per bot; a dodge's blocked / edge checks once per way). An enemy's route check only runs for one that would
  win, routes are remembered per nav (`BotNav`), and a band's signature is only hashed again once a cell changed
  (`Level.rev`). `tests/bot_equiv.tscn` proves it changes nothing: 23 bots of every trait and skill on six
  levels, every input every tick into a digest - the same before and after (`-- --prof` times each lookup). (v149's
  new ways of getting about change the digests, on purpose.)
- **Islands made ahead**: `tools/bake_islands.gd` (run by every export, into `assets/gen/islands`, not in git) makes
  each island's ground, collision and shores, and the flowers', mushrooms' and level doorways' shapes; `IslandBake`
  reads them in an exported build. Each island's file has the key of what it was made from, so one that's changed
  since is built live. `map_test` checks they're the same to the bit as built live.
- **Measuring**: `tests/perf_probe.tscn` (headless: each tick's parts, `World.laps`), `tests/process_profile.tscn`
  (in a window with `--rendering-method gl_compatibility`, the browser's renderer: frame time, each script group's
  share, each layer's, `--census` for the 3D meshes and their passes, `--web-like` for the browser's trims) and
  `tests/web_bench.tscn` in a real browser (`python tools/web_bench.py` exports it, the "Web (bench)" preset, to
  `dist/web_bench`). Godot's TIME_PROCESS / TIME_PHYSICS_PROCESS monitors are the worst frame of the last
  second, not an average: these tools time frames themselves.

## Players, costumes, mounts and coins in each style

- **Ink players look hand-drawn, pixel players look like classic sprites** (SpriteLibrary's shader, the levels'
  sprites and the islands' billboards alike): ink shades its shadows with pen hatching (crossed in the deepest
  shade) and a faint paper grain; pixel reads the sheet at half its resolution (chunkier pixels) and keeps to a
  sprite's few tones (no shine band). Costumes go through the same, so each looks like the same costume in every
  style.
- **Card portraits show the costume in every style**: the ink and pixel ones are the players' own sprite drawn
  through their look and costume (IconStudio "player2d|", an offscreen 2D stage), the 3D ones the figure - a red
  player in the ninja garb is the black garb with red poking out on every card, not a red player.
  (`Art.copy_material`: a shader material's copy with its parameters - duplicate() leaves them out here.)
- **The Items style** (coins, chests, pickups; Graphics): 3D makes the islands' coins shiny 3D coins (polished
  gold mirroring a sky and a horizon, a bright rim, a sun highlight, a glint sweeping over them as they turn,
  twinkles; `MapBuilder.coin_model`) and the chests 3D chests; ink or pixel, their sprites in that style.
- **3D mounts**: each walks, gallops, jumps with its legs tucked, and the lizard flutters, the bat flaps, the saucer
  hovers and tilts, the turtle swims (PropModels' anims; MapPlayer._show_mount picks them as the 2D mounts' frames
  are picked). Riders sit on them in the ride pose with their hips on the saddle and their legs down either side
  (`MapPlayer._sit_height`). Jump onto one to ride (`MapMounts.LAND_*`: a wider landing window), GRAB hops off and
  you don't fall straight back on (`off`: not till you've landed); only the turtle swims - the rest let you off at
  the water and go home.

## Power-ups worn as gear

`scripts/game/gear_models.gd` (models in BossModel's format, in the players' rig units), `PowerLooks`: a coil
spring under each sole (Spring Shoes stand you up on them, `PowerLooks.LIFT`), winged Speed Boots, cowboy boots
with star spurs, glowing Moon Boots, dragon wings and a Jetpack on the back (beating / flaming while they fly), a
parrot on the shoulder, and in the hand the bow, hammer, bubble wand, Fire Flower, lasso, Cutlass, Sun Disc,
Coin Magnet, and claws on both hands - each worn bigger than life so it reads. 3D figures wear them on their
joints (`RigModel.set_gear`, `RigModel.joints`: the feet's soles, the hands square to the forearms, the back, the
shoulder), on the islands, in 3D levels and in levels with 3D players; the 2D sprites get each piece drawn from
the side once (IconStudio "side|", ink or pixel as the players' style) and placed on the same joints of the
sprite's own frame (`RigModel.ends_of`), in front of or behind the body by its side.

## Pets grow up

`PetGrowth` (`scripts/core/pet_growth.gd`). Nothing in it can be bought, with coins or anything else, and no pet goes
hungry or loses anything while you're away.

- **XP**: the pets following you learn from what everyone playing does together. Everything `Achievements.add` counts comes
  past (`WORTH`: coins, enemies, chests, secrets, levels, bosses, kindness, party games...), on the same tick on every machine.
- **Your buddy** (the Pets tab: Crouch, or its button) earns all of it, the rest of the line a quarter each. None picked, or
  it's at home: the first in line.
- **Levels 1 to 100**, in eight stages (below): a Kid twirls, a Grown one somersaults too. A pet
  at level 1 is the size it always was. 2D coats are a shader (`COAT`);
  the 3D models recolour all but the face (`BossModel.set_coat`).
- **Treats** (chests, secrets, bosses, daily challenges, team goals, golden runaways) are 120 XP each for the pet under the
  cursor (Ground pound, or the Treat button). Freeing a pet you already have gives it 80 XP.
- **The buddy's perk** is the power for its sort (below). Off in party games, Race, Speedrun and with PvP on (`PetGrowth.fair`);
  `give_perk` leaves each one's strength on the player (`pet_pull`, `pet_swim`, ..., 0 for off).
- **Cuddles**: crouch still by your pets and the nearest one hops for joy, hearts and all (`Followers._cuddling`, the
  islands' `MapFollowers._cuddling`). Only shown: no XP, so there's nothing to farm.
- Achievements for a pet's level 10, 35, 50, 65, 80 and 100 (`pet_level`), each with something to wear; the Pets tab counts pets met and how many are at each stage from golden on.
- Kept in `Session.owned[slot]` (`pet_xp` in quarters, `buddy`, `treats`), so it travels with each online round. A guest's own
  pets learn on the guest's own save too, and a guest's lobby can't make XP up (`PetGrowth.keep_grown`).
- Tests: `tests/pets_test.gd`. To look at every stage: `python tools/web_bench.py --scene=res://tests/pets_look.tscn`.

### Stages, powers, treasure and the Pet Sanctuary

- **Eight stages** (`PetGrowth.STAGE_FROM`): Baby, Kid 10, Grown 20, Golden 35, Rainbow 50, **Crystal 65, Starry 80, Heavenly 100**. Levels up to 50
  cost what they did; every one after costs the same. The last three have a coat of their own (`PetGrowth.COAT`) and something round
  them in 2D and 3D (`PetAura`: ice shards, stars, a halo and wings), and more tricks.
- **Twenty-six powers** (`PetGrowth.POWERS`; which pets have which: `KINDS_OF`), a rank stronger each stage. The first six: Coin Pull, Swift Swim,
  Super Sniffer, Lucky Charm (an extra coin in so many), Wise Friend (the rest of the line learns more) and Brave Heart (safe longer after a hit).
  Twenty **skills** (`SKILLS`): Sky Coins, Jackpot, Share the Love, Treasure Hunter, Spring Paws, Zoomies, Feather Fall, Cloud Step, Rolling Star,
  Sticky Paws, Bounty Hunter, Boing Boots, Big Boom, Whirlwind, Mighty Throw, Guardian Bubble, Comeback Kid, Star Glow, Star Student, Snack Finder.
  They're on the player as `skills` {which: rank}, in levels and 3D alike; most are a number made bigger or smaller (`STEP`, `more`, `less`), the
  rest keep a count (`skill_n`, `guard_t`: in the online state hash). Each has a sign in `PetGlyph`. A Golden buddy lends
  you one more power from the line, a Starry one two, a Heavenly one three (`helpers_of`).
- **Good company**: three different powers in the line and the buddy learns 25% faster; five, 50%.
- **Sniffing** (`Followers._sniff`, `MapFollowers._sniff`): a trail of sparkles runs toward the nearest secret or buried treasure, quicker and higher the
  nearer you are. **Buried treasure** (`PetDigs`): 2-5 spots a level and 7 an island, new places every day; crouch on one with a
  sniffer along and it's dug up, for coins, treats and XP. Simulation, in the state online; what's dug is in `Session.map_taken`.
- **The Pet Sanctuary** (`maps/pet_sanctuary.json`, made by `tools/make_sanctuary.py`; `PetSanctuary`): the island in the middle of the sea, always open
  (the full map, or the pipe on World 1's beach). Every pet its visitors have met and haven't got with them lives in one of eight habitats
  (`PetSanctuary.HOMES`). Grab by one: cuddle, fetch, a treat, come along (or swap, with a full line), be my buddy. The Pet Box opens the Pets
  tab, sends everyone home and rings the bell that calls them all to the plaza. It's last in `MapScreen.LAYOUT`, and not one of
  `Session.WORLDS`.

## Pets keep clear, chests in 3D, the ? box

- **Pets never stop inside you**: on the islands a stopped line huddles behind you, two by two, and no sprout's
  goal is closer than `MapFollowers.CLEAR`; in levels a sprout stays `Followers.CLEAR` (and each next one more)
  behind its leader.
- **3D treasure chests** on the islands and in 3D levels (PropModels `chest_wood` / `iron` / `gold` /
  `crystal`; MapBuilder.chest_model): a grained body, metal bands and rivets, a rounded lid on a hinge that swings
  open when it's opened, and gems or crystal shards for the rare ones; with the 3D models off, the sprites. The
  ink chest sheet had lost its bottom rows to a padding setting leaking out of the enemy sheets' build
  (`make_ink_enemies.build` now puts it back); rebuilt, chests stand whole again, in levels too.
- **The map's ? box** (ink): each face square with the crate in its very middle (the eye centred) and the same
  cyan rim on all four sides, the bottom too (`ink_map.block_cubemap`).

## Editor panels and tabs

Both editors start their top bars with the same tabs - **2D Level**, **3D** and **Island** - one creation tool
in three views (`EditorPanels.tabs`): 2D Level is the level editor, 3D the open level's 3D sections (and whole
3D levels) built in the Island Editor and saved in the level's file, Island the islands. Switching carries your
work along: a level going to 3D waits with the section (Session.section_edit), a section going to Island goes
back into its level first, which waits for you in the level editor (Session.editor_stash); from an island, 3D
opens the waiting level's first 3D section (greyed out when no level is waiting).

**One creation tool** (`scripts/ui/creator.gd`, `scenes/creator.tscn`): the lobby's Level Editor and Island
Editor, playtests and island tests all open the Creator, a scene holding both editors.
- The tabs switch at once, with no loading screen.
- The editor you leave is put away as it is (`set_active`: hidden, no input, nothing running), with its file,
  camera, selection and undo, and an editor is only built the first time its tab is used.
- The hand-offs above still carry work between them. Shown again (`on_shown`), an editor opens what was handed
  to it, such as the level back from its 3D section. If nothing changed, it carries on as it was.
- While the Island Editor edits a level's 3D section, the island it had open waits (`_kept`) and comes back on
  the Island tab.
- "Edit this level" asks first when the level editor holds unsaved changes. The Island tab no longer asks
  about discarding the level, since the level just waits.

`editor.tscn` and `world_editor.tscn` still run on their own (tests and captures). With no Creator above
them, a switch loads the other scene as before (`Creator.go_to`). `tests/editor_flow.gd` checks the Creator's
round trips, and `capture.gd creator` shoots its tabs.

Both editors' side panels resize: drag the grip on the palette's right edge or the inspector's left edge
(`scripts/ui/editor_panels.gd`) - a bright line follows the mouse and the panel takes that width when you let
go. The grips keep themselves over anything laid beside the panels, the panels never grow past their width
(what doesn't fit is cut inside them, never pushed off the screen), and the 3D view sits under the top bar
however many rows it wraps onto. The widths are kept and shared by both editors, the palette flows into as many
columns as fit, its entries wrap long names onto two lines with their icons always shown, and the inspector's
pickers fit its width (a long choice ends in "...", whole in its tooltip).

## Level pieces in 3D

On the islands and in 3D levels the level pieces are 3D models when Graphics' **Everything else** is 3D
(`PropModels`: spring, bumper, fan, geyser, checkpoint, goal, saw, cannon, spike trap; `MapProps.PIECES`), and
billboards otherwise. Each plays what it's doing: a spring squashes when it throws you, a bumper pulses, a fan
spins with its draught rising (one model per cell of a wide fan), a geyser rumbles then blasts a column of
steam, a checkpoint's flag runs up and colours in once touched, a saw spins along its path, a cannon turns
to the nearest player, and spikes sink, rattle and pop up. Moving and falling platforms, gates and quake blocks
are drawn in the models' textured surface instead of flat boxes. (Crushers and embers were already 3D enemies.)

**Spike Trap** (`spike_trap`, Hazards; `scripts/entities/spike_trap.gd`): spikes `w` cells wide, in 2D levels
(the theme's spike tile) and in 3D alike (MapThings, by the same rule: `SpikeTrapRule.state_at`). `period` 0
keeps them up - a spike floor you can put anywhere, in 3D too; otherwise they pop up for `up` seconds every
`period`, rattling just before, and `offset` shifts a trap along the cycle so a row of them ripples.

**Course grounds** (the Island Editor's Ground palette; `MapGrounds`, `scripts/map/map_grounds.gd`), as the
levels' tiles: **Crumble** (`q`) is a slab of its own (MapBuilder.crumble_slab) that shakes a moment after you
stand on it, drops away - a pit - and comes back once nobody's there; a **Bounce pad** (`o`) throws you up (hold
Jump for more); **Conveyors** east / west / north / south (`e` `u` `j` `v`, one arrow tile turned its way, the
2D map draws the arrow) carry whoever stands on them; **Molten lava** (`x`) knocks you out like the sea (Lava rock
stays the walkable cooled kind). Molten lava and crumble are never where you come back (MapData.has_land,
MapPlayer.safe_hook). Their tiles are in both styles (`tools/make_map_art.py`, `tools/ink_map.py`). **Ice** (`i`)
is slippery, as in a level (MapPlayer.grip_hook).

**Ladders** (`ladder`, Platforms, islands and 3D levels only - a side-on level has ladder tiles): a wooden
ladder up the cliff beside its cell (`dir`, or the highest side; `h` steps, 0: to that side's top). Push toward it
and you grab it and climb (the figure's own `climb` animation, `tools/make_figures.py` RIG_ONLY), away to go down,
Jump to leap off; over the top you step onto the ledge.

**Lives in 3D**: in a level's 3D part a knock-out costs a life, a player out of lives sits out (back in the 2D
level too), and everyone out is game over. Enemies and cannons never chase a player who's in a bubble or out.

## Lobby cards

Each player's card shows their live 3D figure (`scripts/ui/card_figure.gd`: the RigModel drawn in its own
little view at its on-screen size), in the Players style - 3D, ink outlines, or pixel (one pixel a game
pixel, hard-edged) - with their pets in the Pets style. Side-on while choosing; readied up, they turn to face
you and dance (one of four, picked at random: cheer, disco, shuffle, star jumps - rig-only animations in
`tools/make_figures.py` RIG_ONLY), then spin round slowly to show off the costume and hat, and dance again.
On Medium (Players: Ink) the figure is hand-drawn like the ink sheets: pen hatching across its shadows,
crossed in the deepest, and a paper grain (`RigModel` `ink_hatch`). A card keeps its size when its buttons hide on ready, and with only a few players the cards grow (up to 1.7x)
to fill the screen instead of the background. Clicking a lobby button with the mouse no longer also opens
Achievements (the keyboard's spin is the left mouse button).

## Menus: one way to build them

Menus share their pieces (`scripts/ui/ui_kit.gd`, `UiKit`): `panel`, `heading`, `section`, `text`, `hint` and
`button` give every screen the same gold heading, the same small help line and the same buttons, which are
thumb-sized on a phone. The lobby and the Bots page use them. Lists that redraw as a cursor moves are drawn
by one control each, so a cursor move is one redraw, not a row of labels freed and made again:
- **MenuPanel** (`menu_panel.gd`) draws the big menus: pause, Settings, the Shop, the houses, Course Clear,
  and the lobby's **Controls** page (on a solid frame, with a pad's live deadzone sticks over it).
- **MiniRows** (`mini_rows.gd`) draws a little menu's rows, with the pictures in the inventory's rows.
- **UiText** draws coloured text by itself.

The island's level card keeps its button hint when nothing about it changed.

## Little menus

On the world map and in a level (local play), **Pause** doesn't stop everyone: it pops
a small menu up out of your own HUD card, in your colour, and only you stand still
(`scripts/ui/mini_menu.gd`, `mini_pause.gd`). When everyone playing (bots aside) has one open - one player on
their own, say - the level or island waits for them (`MiniPause.everyone_in_one`), so nothing hits you in a menu. Hold Pause and a ring fills over a
second or so; when it's full the usual full-screen pause menu opens. In the little
menu **Resume**, **Inventory** and **Settings** work right there, and the other rows
(Shop, Controls, Bots, Back to...) open the full menu at that row. In a browser, Esc opens
the little menu too, with a **Full menu** row instead of the hold (holding Esc is how a
browser leaves fullscreen). Its border follows your colour live. **Storage** (Tab)
pops up a little inventory in both places, with Colour, Hat, Costume and Trail
changing on you live (on the map it also has Full inventory, and holding Storage
opens that). When several players have one open, they slide sideways so none covers
another, and shrink together if there's still no room. They scale with the HUD cards
(and stay readable in a group of twelve). It's off in minigames. (There's no setting to turn it off: one
stray press on the old one took both little menus away for good.)

**24 players** can play one online game, each with a colour of their own (24 presets,
plus anyone's own look): up to 23 guests, and the lobby's cards shrink to fit all of them
in view. The HUD splits them 12 and 12, a big group starts a little closer together and
a little to the right so nobody starts inside a wall, and the little menus slide and
shrink to fit twelve open in a row. `python tools/run_tests.py net_soak24` plays a few
stages online with 24 players on two machines.

**HUD cards** are as big as the group allows: a lone player gets a big card, and they
shrink as more join. Up to six sit along the bottom; with more they split as evenly as
they can between the bottom and the top (8 is 4 and 4, 9 is 5 and 4: the bottom gets the
extra one), the top row centred like the bottom and fitting between the title and the
coin tally. When one row would make the cards too small, each side wraps onto more
rows instead (24 players: two rows of six on the top and on the bottom). The top cards' little menus drop down instead of up, and cards move between
rows as people join and leave. Notifications, the goal countdown, the pause menu and the map's
location card all keep clear of whichever rows there are.

**Camera:** in Settings, **3D map camera: P1 ... P4** pick who steers the map's
camera (online: this machine's own camera, P1 being its first player). Any number can, together: the keyboard player's mouse and every pad player's
right stick all turn the same camera.

## Wii Remote + Nunchuk

Windows shows a Wii Remote as a plain Bluetooth device, not a gamepad, so a small helper
(`tools/wiimote_helper`, built by `build.py` with the C# compiler Windows ships; no SDK, no drivers)
reads it over HID and sends its buttons to the game on port 47200. `scripts/core/wiimote_bridge.gd`
turns each remote into an emulated pad (device ids 600+), so binds, the Controls page and joining from
the lobby all work. The game starts `wiimote_helper.exe` itself (beside the exe, or in the source tree)
and the helper quits with it.

- **Pairing:** Windows 11's own Add device dialog asks for a PIN and fails. `wiimote_pair.exe` pairs it
  properly (it gives Windows the PIN, lists the services and turns the controller service on: the way
  WiiPair does). Run it, or the lobby's Pair Wii Remote, and press the red SYNC button under the battery
  cover. **That's a one-time setup:** the remote remembers this PC, so from then on any button connects
  it, even after closing the game. Holding 1 + 2 pairs too, but a remote forgets that when it turns off.
  - A paired remote that's asleep is left alone. Only a blinking one is forgotten and paired again, so
    press SYNC on a remote to redo it. **Forget paired remotes** in the panel clears them all.
  - While it runs, the helper keeps the remotes it reads quiet, so a streaming remote doesn't keep the
    radio busy.
  - Windows can fail the PIN call at once, without touching the radio (code 31, about 60 ms). The tool
    then connects first by turning the service on (Dolphin's way) and offers the PIN on that link.
- **One remote, one controller:** Windows also shows each remote as a pad with no usable buttons. It stays
  out of `InputHub.pads()` while the helper is reading remotes (`WiimoteBridge.is_raw_remote`).
- **Check:** `wiimote_test.exe` prints every button, the Nunchuk's id and stick, and the battery.
- **With a Nunchuk:** stick moves, A jumps, C and 2 run, 1 and Home spin,
  B ground pounds in the air and crouches / crawls on the ground (never rolls), Z crouches / rolls / air rolls
  (no pound), D-pad down grabs / throws, D-pad up (held) the bot command wheel, D-pad left / right previous / next,
  + pause, - storage. The single bot signals aren't bound (rebind them on the Controls page).
  In every menu, including the small pop-ups, the D-pad moves like the stick and B goes back (in play B isn't Back).
  Every pad and keyboard can bind several keys to one action and one key to several actions: pressing a key adds it
  (pressing a bound one removes it), and a shared key shows a red warning row, but is still allowed.
  The settings "Stick / key down in the air ground pounds", "Tap stick / key up to jump" and "Double tap a direction to sprint"
  (off by default) add those to any controller. They only work in play: in menus a stick just moves the cursor.
  A D-pad direction bound to an action does that action and no longer also walks.
- **Without one, held sideways:** the D-pad is the stick; 2 jumps, 1 runs, A spins, B grabs / throws.
- **Tilt look** (setting "Wii Remote: twist to turn the camera...", on by default; `WiimoteBridge.tilt_axis`): the
  remote's accelerometer is the right stick. With a Nunchuk, twist the remote to turn the 3D camera and tip its
  nose up / down to look up / down; held sideways, steer it like a wheel to turn. Held about level (14 degrees)
  does nothing, 42 degrees is full speed, and a swing or shake is ignored. No sensor bar: it knows which way is
  down, not where it points, so it turns like a stick (a true pointer needs the bar's IR lights).
- The packet is 20 bytes to 127.0.0.1:47200 (see the top of `WiimoteHelper.cs`).
- **In the browser build** (Chrome or Edge on a computer): `scripts/core/wii_web.gd` puts a small
  WebHID reader in the page that asks the remote for the same reports the helper does (LED, status,
  reporting mode 0x35, the Nunchuk's setup and id) and `WiimoteBridge` reads it once a frame instead
  of the UDP socket, so everything above works the same. Pair the remote with the computer first, then
  the lobby menu's **Connect Wii Remote** and the browser's own picker (it needs a click or a key just
  before); after that the page finds it by itself. If the computer's Bluetooth stack won't take the
  page's setup messages, the remote still sends its buttons and plays held sideways. A remote's A,
  2 or Plus also starts the game from the title screen (no input event comes from a remote: the title
  polls them).

## Separate keyboards and mice

Godot hears every keyboard as one. With **Separate keyboards** on in Settings, the game starts
`keyboard_helper.exe` (`tools/wiimote_helper/KeyboardHelper.cs`), which reads Windows' Raw Input and tells the
game what's held on each device, on port 47201. `scripts/core/keyboard_bridge.gd` turns that into players.

- **Joining:** the first keyboard typed on is the main one (remembered): it's Keyboard and Keyboard 2 as ever.
  Any other keyboard becomes its own device when it's typed on, so its Jump (Space) joins the lobby. It
  has its own binds on its Controls page, saved under that keyboard's id.
- **What counts as one:** Windows' container id, so a keyboard and the touchpad in one box are one device, and two
  identical keyboards are two.
- **Mice:** a mouse built into a keyboard is that keyboard's. Any other mouse is the main keyboard's until a
  click on another keyboard's Controls page links it there. Reset to defaults gives it back. All mice still move the
  one cursor and turn the same map camera; only their buttons are separate.
- **Privacy:** presses are only passed on while the game's window is in front, only to this PC, and nothing is kept.
  The setting is off by default, and with it off the helper doesn't run.
- **Check:** `keyboard_test.exe` lists the devices and prints every press.
- **Tests:** `tests/ui_nav_test.tscn` drives every menu as each controller type (both keyboard layouts, a separate keyboard, a pad's stick and D-pad, a Wii Remote with Nunchuk by stick and D-pad, and held sideways). Run it with a window and `-- --shots=DIR` to keep a picture of each panel.
- Windows only. With no helper, it's the one keyboard as before.

## What this machine remembers

Each player on this machine gets back their colour or look, hat, name, costume, trail
and team when they join again, even after the game's closed (settings `players`, by
their place among this machine's players). Each **preset colour** remembers the
outfit it last wore, and scrolling onto it puts that back on. **Looks saved** in the
look editor keep the name and cosmetics they were saved with, and sit after the presets
when you scroll through colours in the lobby. Anything you don't own in the current
save slot just isn't put on. Online guests' remembering isn't done yet: only the host's
machine restores players as they join.

## Player looks

Every player is the same figure; what differs is their **look**: a colour plus
how metallic, how rough and how much it glows (`Session.look`). The 21 colours
are built-in looks (Gold, Silver, Bronze and Rose Gold are metal), and anyone can
make their own in the lobby's **look editor** (LT / C, or the Look button on
their card; `scripts/ui/look_editor.gd`):

- a colour wheel (or hue / saturation / brightness sliders for pads and keys),
  **Metallic** (dark shadows, a hard sheen, highlights toward white, a sky-and-
  ground reflection), **Roughness** (a small sharp highlight down to a soft wide
  one) and **Glow** (it lights up, and blooms in the levels);
- a walking preview, and one at the size it plays;
- every preset and every look saved on this machine to browse (taken presets
  are dimmed); name a look and **Save** it (`user://looks.cfg`), or **Delete** one.

Closing the editor puts the look on that player. Online it goes to the host,
which gives each player's own look a colour index past the presets (one per
lobby entry), and every machine shades that index the same way; name tags,
HUD cards, toasts and beams take the look's colour.

How it's drawn: `tools/make_figures.py` renders the rig once, **colour-free**
(per pixel: diffuse light, sheen, which way the surface faces, and whether it is
body, far limb, outline or rim) into one sheet per view: the levels' side view at
**double resolution** (256 px frames drawn at half scale, 4096 x 1536) and the
map's 16 directions. `SpriteLibrary`'s look shader colours that sheet live, the
same code for level sprites (canvas item) and map billboards (spatial), so a look
matches everywhere; drawn smaller than the sheet, it averages the texels under
each pixel instead of dropping them. So every player shares one set of frames and
the 21 per-colour sheets (about 1.3 GB of video memory with all of them loaded)
are gone. HUD portraits are baked from the same shading on the CPU, so they work
anywhere an icon does.

**3D player models.** In play, players are live 3D figures by default
(`scripts/game/rig_model.gd`): the same mannequin, its 18 tapered capsules posed
from `assets/gen/rig.json` (the poses the sprites were rendered from, written by
`make_figures.py`) and blended between frames, shaded with the same look code,
with the ink outline and white rim drawn as inverted hulls (each pushed back, so
the ink only shows where a part passes in front of another). On the world map
they stand in the 3D world (real shadows, any facing angle). In levels
`RigStage` renders every player's rig into a cell of one small off-screen view
(one render for all of them) and shows that cell on the player's sprite, which
keeps running underneath unseen, so flips, spins, squash, tints, the 2D lights
and hats all work as before. Settings' **Player models** picks **Auto** (3D, but
if the first seconds of a level or map average slower than 50 fps, everyone
switches to the sprites for the rest of the session; changing the setting
measures again), **3D** or **Pixel** (the sprites, always). Headless runs and
the menus (lobby, title) use the sprites. 12 players cost about 1.4 ms a frame
more than sprites on an RX 9060 XT.

## Bots


**The bot overhaul (BotTactics):**
- *Boss book:* every boss, state by state - when it can be hurt and how (stomp the dazed Golem or
  El Toro, pound the Captain's hat off, pound the Skeleton King's bone pile, drop onto the Pharaoh
  from a ledge, land on the low Mothership's dome from the side), and what to get out of the way of.
- *Dodge planner:* a bot plays its next fraction of a second out several ways (stay, run either way,
  jump, jump either way, the air jump) against where every projectile and enemy will be, and takes
  the safest that still goes its way. Skill sets how far ahead it looks and how many ways it tries:
  a 1 barely looks (silly), a 9 sees most of a second coming every tick; Cautious looks further.
- *Shared memory:* every hit any bot takes is remembered (where, and what - down to which boss
  attack), in user://bot_memory.cfg: all bots steer clear of those spots and dodge those things
  sooner. The Bots page shows how much they've learned. (Tests start with no memory.)
- Bots no longer chase enemies up on platforms they can't reach, and only pound a boss when a
  pound lands. Boss benchmark: `godot --headless --fixed-fps 60 --path . res://tests/bot_bosses.tscn`.
- The Sky Dragon needs a synced pound on its back: bots ride it and pound together with whoever
  else is up there; two bots alone don't manage it yet.
- **On their own** (`scripts/game/bot_captain.gd`): when everyone real has dropped out, one bot leads and the rest go with it
  as they'd go with a person: on an island it picks the next level, in a level it heads for the finish (holding plates and
  pounding slabs together), and one that gets nowhere lets another lead. Someone drops back in: they're with them again.
- **Friends and teams** (`bot_bonds.gd`): how well any two get on, bots and people alike (rescues, rides, hits), kept by name
  while the game's open. Friends ride on each other to catch up, when scared, or for fun. PvP off: everyone's at peace and
  public bots listen whatever their team. PvP on: a bot may change its own team (`bot_team` with `own`, the same tick
  everywhere; a short truce first) and lets good friends on other teams be. Your own team can never hurt you.
- **Lessons** (`bot_lessons.gd`): near where one went down it plays more carefully, till it has got past a few times.
- **Level 10** (`bot_learn.gd`, `bot_learn` beside `bot_traits`): really stuck, it changes its own traits, never a locked one.
- **Picked up busy** (`bot_busy.gd`, `StackSync.finish`): it stays on your head, lit gold, and finishes what it was at.
- **What moves** (`Entity.bot_hurts`): fire bars and saws tell the bots where each part will be over the next two seconds.

Add AI players from the lobby menu's **Bots** page (online too: they're the host's players and come
along when it hosts; joining someone else's game leaves this machine's bots behind). They count as ready, and play through the same `InputFrame`s as a
controller (`scripts/game/bot_brain.gd`), so they get stacked on, carried and thrown
like anyone. By default a bot goes with whoever manages it (the people share out the public
ones), finds its own way over walls, gaps and hazards, stands at a spot of its own by you,
spins enemies, pops you out of a bubble, warps over if there's no way or it's left behind, and
does the same on the map. It's a real teammate:

- **Lifts:** push against something you can't clear, and the
  nearest bot picks you up and throws you: high over a wall, long over a gap, working
  out where a long throw would land.
- **Switches:** it stands on pressure plates near you, and flips levers.
- **Passes:** a bot carrying anyone throws them to you if you hold Grab (hands up) nearby.
- **Synced pounds:** you ground pound, it pounds with you. It pounds bosses too.
- **Fun:** stand around and it hops, spins or climbs on your head. It cheers at the goal.
- **Getting around:** from Good (7) up, and for Speedrunners of Decent skill or better, a
  bot moves like a good player: rolling and tapping to build speed, roll jumps over
  gaps, air rolls that land rolling, and pounds that shoot out into fast rolls.
- **Minigames:** chases players in Battle, plays Dodgeball and Hot Potato.

**Signals** redirect bots in levels, on top of all that. Over your head a bubble
shows the signal, in the style of the raised hands (`PassHints`), and on the bot that
took it. Pick one from the bot command wheel (hold D-pad down, or B). Each can also have
a button of its own in Controls (none by default, but Numpad 7 8 9 for Keyboard 2):

- **Attack!** every bot you command goes after enemies near you (8 s).
- **Come here:** they drop what they're doing and come, warping if they're far off.
- **Wait here:** they stay where they are till told otherwise (in a level, left far behind they catch up, and wait there).
- **One more on the stack:** the nearest climbs on your head and stays; once they're all on, they hop off.
- **Everyone stack!** the lot of them; again, and they all hop off.
- **Throw me:** the nearest comes, picks you up and throws you (hold up for a high throw).
- **Fetch coins for me:** they go round the coins near you (25 s), and what they pick up is yours.
- **Lead the way:** they go on ahead towards the goal, and wait for you (40 s).
- **Copy me:** they move, jump and spin as you do (15 s).
- **Dance party:** they dance: your dance, if you're at one.

Only bots you manage, or that anyone can, do as you say: never the other team's, nor one you're up against in a fighting
game, nor (PvP on) a public Rival or Aggressive bot.

Signals work on the **world map** too. There are no enemies there, so Attack sends
bots to smash the nearest closed chest, and what's in it is yours. Throw with the
stick held goes long that way; with the stick centred it goes high. Pushing
against a wall asks for a lift, as in a level; holding Grab only calls for a throw.

On the **Bots** page each bot has **owners** (any mix of players; nobody ticked means
it's public, anyone's), a **skill** and **traits**. Skill (1 to 9, Clumsy to Pro) is how good it is: low
ones are slow to notice things and walk into pits, and Expert and up dodge what's
coming. Traits are what it cares about, in any mix (`BotBrain.TRAITS`):

- **Helper:** lifts, plates and levers, synced pounds.
- **Protector:** goes for enemies near the players, and with PvP on, Rival bots too.
- **Hunter:** clears enemies around itself, near you or not.
- **Speedrunner:** heads for the goal, not you. Its finish can start the goal
  countdown on you.
- **Collector:** goes for nearby coins.
- **Clown:** hops, spins, climbs on your head; at low skill it wanders about too.
- **Rival:** with PvP on, fights the players who manage it (nobody ticked: any person),
  in levels and in every minigame too (the minigame comes first: it lands a hit when they're
  right there). In Battle it goes for humans before other bots.
- **Aggressive:** with PvP on, fights anyone not on its team (with Teams on, never a
  teammate), in levels and minigames, the game first.
- **Guide:** goes on ahead towards the goal, and waits for you there with a hop now and then.
- **Sticks close** / **Gives you room:** right beside you, or a few steps back. (One or the other, or Free roaming.)
- **Dancer:** with nothing to do it stands and dances (players start dancing after 7 s of
  standing still, everyone on the same beat; a Dancer bot after 1.5 s). Settings > Idle dances.
- **Free roaming:** wanders about near you and looks around, instead of standing by you.
- **Cautious:** always watching for trouble: it dodges what's coming at any skill.
- **Daredevil:** rolls and boosts its way about even at low skill (from 3).
- **Warps to you:** warps over when it's left behind (the slider: 5 to 40 tiles, 17 by
  default) or stuck for 3 s. Off, it stays where it is, stuck or not. A Speedrunner is
  never pulled back for being ahead of you, only for being stuck.

**Follows** says who it goes with: its managers, one player, whoever's nearest, or nobody (it goes its own way).

New bots are Helpers, Protectors, Clowns and Dancers that warp to you. Signals work whatever the traits.

The page is a list of cards (`scripts/ui/bots_panel.gd`): each bot, what it's like in two words (`BotBrain.title_of`), how good
it is and who it goes with. **Edit** opens its own page: skill, who manages it, who it follows, its toggles under Helping,
Fighting, Fun and Moving (what each does is written by it), **Looks**, **Inventory**, **Name**, **Copy** (the same bot again,
with a numbered name and a colour of its own) and **Remove**. The **dice** give it new toggles, and undo puts the old ones back.

A public bot is anyone's to change; an owned one only its owners', and the rest see it locked. The same
page is in the pause menus of the world map and of a level (`scripts/ui/bots_page.gd`),
where changes apply at once and you can add or remove bots mid-run. During a minigame
the crew stays as it is (scores are per player).

### Teams

**Teams** is a Settings rule, off by default, and the host's decides online. Off, no
team pickers show anywhere and nobody's team does anything. On, each player picks Red,
Blue, Green, Yellow, Orange, Purple, Pink, Cyan, Black or White (or No team) on their lobby card, from the pad's lobby menu, or
under Settings in the pause menu; a bot's is on the Bots page. A team colour shows on
the card's border and under the nametag.

Ownership and teams are separate. **Owners** say who manages a bot and can signal it.
**Teams** say who can fight whom, whatever the toggles (`Pvp.allies`):

- Teammates can't hurt each other, with any attack.
- No team means against everyone, as without the rule.
- A Rival goes only for other teams. With nobody left to fight it tags along instead.
- A Protector fights only other teams' Rivals, and a bot follows a human on its team.

PvP still has to be on for attacks to land between teams, outside Battle.

## Save slots

Three save slots (`Session.SLOTS`), one file each (`user://save_1.cfg`...): levels,
medals, coins, what you own and achievements. Settings are shared
(`user://settings.cfg`, which also remembers the slot last played). The lobby's
**Save** button lists each slot (levels open, medals, coins, achievements) with
**Play** and **Clear** (press twice); offline only. The old one-file save
(`progress.cfg`) becomes slot 1 the first time. A new save starts on World 1 with
a short opening on the map (`WorldMap._start_opening`): letterbox, the world's
name and a fanfare while the camera swoops down to you; Jump skips it.

## Player names

Each player can type a name for their **nametag** (shown over them in the levels
and on the world map, on their lobby card, and in the "... reached the goal!"
messages) instead of "P1". In the lobby press **Name** on their card, or the
**Name** button in the look editor (LT / C, then down to the buttons): a box to
type in with the keyboard or mouse, and an on-screen keyboard for pads (stick to
pick a key, Jump to type, Back to delete, Pause or Done to finish;
`scripts/ui/name_editor.gd`). Names are up to 12 plain characters
(`Session.clean_name`); an empty one goes back to "P1". The name goes in the lobby
entry (`Net.lobby_name`, so online the host hands it to everyone) and each
controller remembers the last name it used on this machine (`Session.saved_name`).

## Costumes

Your lobby card shows your figure in your costume, with up to six of the pets following you
beside it, left and right in turn (`Lobby._animate_previews`, `PETS_SHOWN`).

75 **costumes** (`scripts/game/costumes.gd`) go over your look like an outfit:
Ninja Garb, Space Suit, Knight Armor, Pirate Captain, Super Suit, Skeleton, Zebra,
Tiger, Bumblebee, Ladybug, Cow, Chef Whites, Scrubs, Fire Gear, Police, Robo Suit,
Deep Sea Diver, Mummy Wraps, Sheet Ghost, Snow Suit, Cowpoke, Lumberjack, Sailor,
Tuxedo, Clown, Rainbow, Galaxy, Magma, Frost Armor, Golden, Chrome, Neon Runner,
Camo, Karate Gi, Luchador, Frog, Dino, Penguin, Bunny, Fox, Wizard Robe, Vampire
Cloak, Pajamas, Hoops Jersey, Soccer Kit, Wetsuit, Royal Robes, Shadow Form,
Explorer and Cyber Suit. Buy them at the shop (their own category) or find them in
crystal chests, and wear one from the inventory's Costumes tab.

How they work: `tools/make_figures.py` renders a **parts sheet** beside each
material sheet (`chars/char_parts.png`, `sprites/mapchar_parts.png`): for every
pixel of every frame, which body part it is (head, chest, belly, hips, thigh,
shin, foot, upper arm, forearm, hand), how far along that part, and how much it
faces forward. A costume dresses groups of parts (shirt, pants, boots, gloves,
helmet...) in a colour and a pattern (stripes, cuffs, a front panel, dots, checks,
a belt, zigzags, a fade), optionally metallic or glowing, and the look shader
paints it with the same light bands as a look, so it follows every animation
frame, in the levels and on the map. Parts a costume leaves alone keep your look.
Each player/costume pair has its own material (`SpriteLibrary.material_for(look,
costume)`).

The live 3D figures (the "models" setting) take the sprites' colours and themes much
further. `Costumes.gear()` turns a costume's cuffs, belts, visors, chest plates and
metal into real shapes on the rig, and `Costumes.EXTRAS` adds what makes each one
itself: the knight's pauldrons and plume, the astronaut's pack, capes with cloth
folds, wings, ears, tails, a diving helmet. The pieces ride on the moving body parts
(`RigModel._add_piece`), and costumes there are lit smoothly (`RigModel.SOFT_GLSL`:
soft cool shadows, highlights, a rim, metal that mirrors sky and ground) rather than
in the sprites' flat bands. The sprites themselves are unchanged.

## Lighting

`scripts/game/lighting.gd` lights every stage. It's presentation only: the
simulation never reads it, so online sync can't be affected.

- **Ambient per theme:** caves, castles, haunted and manor levels are darker, and
  meadow and snow get a low sun that brings out the terrain's relief (the
  tilesets carry normal maps from `tools/make_normals.py`).
- **Light sources:** cave crystals, glow mushrooms and lanterns; castle torches and
  candles; jack-o'-lanterns; manor candelabras and chandeliers (torches flicker).
  Lava, poison and goo glow, and every liquid surface shimmers. Players carry a soft
  light in dark levels, and a Star makes it bright and rainbow-coloured anywhere.
  Coins, medals, power-ups, the goal, fireballs, fire bars, ghosts and the Phantom
  King give off light too.
- **Post:** HDR 2D (`rendering/viewport/hdr_2d`) lets bright lights bloom, plus
  per-theme saturation and contrast and a vignette.
- **Lighting effects** in Settings turns it all off for slower PCs (from the next level).
- With HDR 2D, a `CanvasModulate` darkens about squared (0.8 acts like 0.65), which
  is why the ambient colours look high.
- **Halos:** a Light2D only brightens the art it lands on, and dark backdrops stay
  dark, so light sources also draw a soft additive glow in the air behind the
  terrain (`Lighting.halo`). That's what makes a torch read in a black cave.
- **Text stays unlit:** speech bubbles and the P1 tags use `Lighting.unlit()`, an
  unshaded material that ignores both the lights and the ambient darkness. A lit
  white bubble went past 1.0 and bloomed into an unreadable glare.

## Juice

Notifications (rescues, medals, checkpoints, "P2 reached the goal!") are small
cards that drop in at the top middle of the screen, in the generated pixel font,
with an icon and a coloured edge (gold for good news, red for bad, the player's
colour for their own news). Up to 4 stack; they slide away on their own, step
down under the goal countdown, and the same message again keeps its card up
instead of stacking a copy (`Hud.flash(text, seconds, icon, accent)`).
Screen readers read new ones out. The rest of the stage HUD (title, timer, tally,
player cards, title card, pause and level-clear panels) uses the same font through
`Hud.pixel_label`; the editors keep the regular font.

A colour filter over the whole finished frame (`scripts/core/color_grade.gd`, an
autoload on the top layer) gives everything, the HUD included, 20% more
saturation; change `SATURATION` there.

Presentation only, like the lighting (`Player._juice`, `scripts/game/juice.gd`):
players squash on landing and stretch on take-off, and kick up dust when they land,
jump, skid, roll, slide or sprint. Air jumps and stomp bounces leave a dust ring,
and hard landings shake the screen a little. The camera looks further ahead on a
sprint and down on a long drop through `camera.offset`, which leaves
`camera.position` alone: the sim reads that for the play-area edges.

## Effects

On top of that dust, every event has a sprite effect picked from the free asset
packs in `../FreeAssestsLibrary` (`tools/import_vfx.py` copies just the ones used
into `assets/vfx/`; licences in `assets/vfx/CREDITS.md`). `scripts/game/vfx.gd`
holds one table of events (`Vfx.EVENTS`), so the same thing looks the same in a
level and on the world map (there as camera-facing billboards, scaled to the map):

- **Anything with a sound gets its effect.** `Sfx.play` with a position plays
  that sound's event: stomps and kicks burst a star, bumps spark, bombs and
  cannons explode and smoke, bricks crumble into smoke rings, bubbles pop, coins
  sparkle, power-ups and secrets flash, checkpoints and goals set off fireworks,
  boss hits burst and a boss going down is a mushroom cloud with fireworks,
  springs and bumpers flash, shots get a muzzle flash, pipes puff smoke.
- **A player's own effects are in their colour.** Their sounds go through
  `Vfx.sound(...)` with their look, and a palette-ramp shader recolours the
  effect in that look's shades (the same palette their figure uses), so jumps
  (a puff), double jumps (an air ring), landings (dust, and a ground ring when
  hard), skids (spray), spins (a star poof), ground pounds (a ground burst),
  flutters, springs, run dust, air rolls, warps (respawn, joining, leaving, map
  fast travel), power-ups, 1-ups (hearts) and the Ankh's revive all keep that
  player feeling like their colour. Hurt flashes and KO skulls stay as drawn.
- **Things worth getting twinkle** (`Vfx.AMBIENT`): medals, power-ups, hearts,
  secret hats, goal flags, captive sprouts and chests; embers burn. Star power
  throws off sparkles; jumping into water (or out) splashes.
- `world.effect("poof" / "sparkle")`, used by entities all over, now shows the
  library's poof and sparkle.

At most 160 effects run at once (`Vfx.MAX_LIVE`), they use their own random
numbers (never the simulation's), and none of them touch the game state.

## Boss fights

Every boss (`scripts/entities/boss_*.gd`) is drawn by `tools/make_bosses.py` at
**twice the pixel depth** of everything else: one art pixel per game pixel where
enemies use 2x2, with rim light, shadow bands and inner contour lines from a
detail pass and a 2 px outline. Each pose is a function of smooth values (a step,
a squash, an arm raised 0..1) sampled many times, so bosses move with far more
**in-between frames** than regular enemies' two-frame flips: 8-12 frame walks,
idles and wing beats, wind-ups that ease into their attacks, dizzy stars that
circle, and a flicker when hit.

**Intros:** walking into a boss arena shuts its doors as before, then a short
cinematic plays (`World._tick_boss_intro`, `Tuning.BOSS_INTRO`, about 3 s):
letterbox bars close in, a red banner sweeps across with the boss's name and title,
and the boss shows off its signature move with a roar and a screen shake while
everyone is held still. Its **own theme** starts with the intro
(`World.BOSS_INFO`; `tools/make_music.py`: `boss_blob`, `boss_golem`,
`boss_phantom`, `boss_skeleton`, `boss_dragon`, `boss_bull`, `boss_captain`,
`boss_pharaoh`, `boss_ufo`, each in its world's style), over a `boss_sting`. Jump
skips the intro after a moment. It's part of the simulation (players held, the
boss frozen and harmless), so it stays in sync online.

## Treasure chests

Chests (`scripts/entities/chest.gd`, Catalog `chest`, the Secrets group; art from
Pixel Chests, CC0) hold what's fun to find. In a level, **Grab** one or hit it
(a spin, a ground pound, a thrown friend or shell, a bump from below): its lid
pops off and the loot bursts out. On the **world map** a spin or a ground pound
right next to one opens it (MapBuilder.chest, `WorldMap._open_chests`). Once
opened, the whole chest pops away in a puff. Smash the brick a chest sits on and
it falls until it lands, still shut, ready to open.

| Tier | Level | World map |
|---|---|---|
| Wood (the world's own chest: vines in the meadow, a skull in Spooky Hollow, ice, lava rock, sandstone, alien teal...) | 10-20 coins | 10-20 coins |
| Iron | a power-up from any world | a power-up for the next level |
| Gold | an extra life and 25 coins | a power-up and 40 coins |
| Crystal | a hat or a trail to keep and wear (one you don't have yet; else 100 coins) | the same |

A chest's `tier` is `auto` unless set: it's rolled from the level (or map) and
the chest's spot, 50 / 30 / 15 / 5 %, the same on every machine and every time.
`tools/place_chests.py` put two on each campaign level's main route (ledges up
off the ground, checked reachable with `check_levels.py`, which now also reports
an unreachable chest) and one in each bonus room without a secret hat (gold, or
crystal in each world's second level); `tools/place_map_chests.py` put two on
each campaign map, just off a road. Both leave places that already have chests
alone. The editors place more like any other entity.

## The lobby and the editors

**On a lobby card with a pad,** the left stick moves a gold cursor over your card's
buttons (Inventory, Look, Name, Team) and A presses the one it's on (B puts the cursor
away); the D-pad swaps your colour and hat. Once a menu is open the D-pad steers it as
ever. (A keyboard or a Wii Remote moves the colour and hat as before.) The lobby menu
has Inventory too.

After the title comes the **main menu**, all pad-friendly (`scripts/ui/lobby.gd`, its
pages): Local Play, Online Play, Save slots, Settings, Controls, Achievements, Level
Editor, World Editor, and a red **Exit game** (asks twice). On the PC it closes the game; in
a browser it leaves fullscreen, stops the game and leaves a Play button that loads it fresh
(on the website, the page puts its own Play button back: it listens for `{stackerz: "exit"}`). **Online Play** has its own page: host
a game, or join one by address and port. **Local Play** goes to the lobby, which is
just the player cards, the level and one line of hints with the real button names
of the controller in use. There, **Start** (before everyone's ready) or **View /
Minus** (any time) opens the lobby menu: Look, Name, Settings, Save slots, Controls,
Achievements, Main menu, and Leave online game when online.

Every menu and panel works from a pad or the keyboard through `PadNav`
(`scripts/ui/pad_nav.gd`): the stick moves to the nearest control that way, left /
right change sliders and lists, Jump presses, Back steps out one level. Text boxes
open the on-screen keys. On the main menu, whoever touches their controller has the
cursor. Back from a level you land in the lobby, not the main menu.

The lobby wears pixel UI pieces from the library (`scripts/ui/ui_skin.gd`,
`assets/vfx/ui.png`): pill buttons (lighter under the mouse, copper when pressed
or selected, dark when off), glowing frames around its Settings and look editor,
and sliders with a gold fill and a star to drag. The editors' buttons are flat and
easy to read instead (`scripts/ui/editor_style.gd`): dark, with a thin cyan edge
that lights up under the mouse and when selected. The editors' high-contrast theme
keeps its plain bold look, and the in-game HUD is unchanged.

The lobby menu is colour-coded by what each entry is for (your look in pink, the game mode
in gold, Bots in mint, Settings and **Game rules** in lavender, Main menu in light blue,
Drop out in orange under it, Close in red). Settings and Game rules are two pages
(`SettingsRows.SETTING_KEYS` / `RULE_KEYS`): the rules are PvP, Teams, Coin drop,
Collision, Lives, Idle dances and **Anyone can start levels** (off: only P1 starts a level
on the map; the map's level card shows the start button of whoever is standing on it).
Every pause menu has both.

The world map's top-right counter shows **Team coins** (every player's wallet
added up, live) beside **Crowns** and **Seeds**.

## Art and level tools

Everything visual is generated pixel art, which keeps it original and needs no
licensing. Edit a recipe and re-run the script:

| Script | Makes |
|---|---|
| `python tools/make_art.py` | 10 themed tilesets, parallax backgrounds, 133 sprite sheets (with `make_sprites.py`), the world map textures (`make_map_art.py`) into `assets/gen/` |
| `python tools/make_logo.py` | the STACKERZ title logo (`logo.png`, one cell per letter in `logo_letters.png`, `logo.json`) and the title's "PRESS START" / "1-12 PLAYERS" text, drawn from hand-made bitmaps (no font files) |
| `python tools/make_sfx.py` | the sound effects into `assets/sfx/` |
| `python tools/make_ui_icons.py` | the editors' white line icons (`ui_icons.png`; `make_art.py` runs it too) |
| `python tools/make_hud_icons.py` | the HUD's little outlined pixel icons, like the heart by each player's lives (`hud_heart.png`; `make_art.py` runs it too) |
| `python tools/make_font.py` | the HUD's outlined pixel font, every glyph hand-drawn in the script (`hud_font.png` + `hud_font.fnt`, which Godot imports as a font; `make_art.py` runs it too). It's 12 px a line, so use font sizes in multiples of 12. `--preview out.png "text"` draws a sample |
| `python tools/make_normals.py` | normal maps for the tilesets (`tiles_<theme>_n.png`), so terrain catches the 2D lights. Re-run after `make_art.py` |
| `python tools/render_level.py levels/w1_1.json out.png` | a whole-level overview image |
| `python tools/check_levels.py` | reachability check for goal, medals, captives |
| `python tools/remix_maps.py` | the pass that dressed the world 1-3 maps with the newer ground types and props (never on roads, nodes or other props; skips maps it already did; `--dry` only checks) |
| `python tools/remix_levels.py` | the pass that added the newer terrain, things and enemies to the 12 campaign levels (keeps in-editor edits, refuses overlaps, skips levels it already did; `--dry` only checks) |
| `python tools/make_open_islands.py` | rebuilds the open islands from `tools/island_sources/`, keeping caves and added content; see **Rebuilding the open islands**. Check: `python tools/test_islands_keep.py` |
| `python tools/build_levels.py` | the first versions of the 8 shipped levels. Re-running it **overwrites** editor changes. |
| `python tools/build_roost.py` | the first versions of World 4 (its 4 levels, its map, and the pipe to it in world 3). Re-running it **overwrites** editor changes to those files; `roost_2` or `map` builds just one. |
| `python tools/build_worlds.py` | the first versions of Spooky Hollow's graveyard and Worlds 5-8 (levels and maps), laid out with `tools/level_kit.py`. Parts: `graveyard west west_map pirate pirate_map desert desert_map alien alien_map`. Re-running a part **overwrites** its files; nodes it adds to existing maps are only added once |
| `python tools/build_minigames2.py` | The Floor Is Lava and Dodgeball minigame levels |
| `python tools/build_minigames4.py [paint\|paint_walls\|paint_blocks\|paint_bounce\|crumble]` | Paint Party's four maps and Crumble Tumble (re-running **overwrites** editor changes) |
| `python tools/build_lava_tower.py` | The Floor Is Lava's endless shaft (the game builds the tower above it) |
| `python tools/make_mode_icons.py` | the lobby mode picker's icons, `assets/gen/mode_icons/` (one per mode, Battle arena and minigame) |
| `python tools/make_music.py [names]` | the music tracks and ambience loops into `assets/music/` (`west amb_west` and so on for just some) |
| `python tools/make_hats.py` | the 101 hats (`make_art.py` runs it too) |
| `tools/make_bosses.py` | the nine bosses' sheets, at twice the pixel depth, with many in-between frames (`make_sprites.py` runs it) |
| `python tools/make_trails.py` | the trails' bits, `assets/gen/trails.png` (`make_art.py` runs it too) |
| `python tools/import_vfx.py` | the effects, chests and UI pieces the game uses, picked out of `../FreeAssestsLibrary` into `assets/vfx/` (+ `vfx.json`) |
| `python tools/place_chests.py [--dry]` | treasure chests into the campaign levels (skips levels that have some) |
| `python tools/place_map_chests.py [--dry]` | treasure chests onto the campaign world maps (never `world_4`, yours) |

## Architecture

```
scripts/core/   tuning.gd       every gameplay number in one place
                input_frame.gd  one player's input for one tick (4 bytes on the wire)
                input_hub.gd    devices -> InputFrames (pads + 2 keyboard layouts + separate keyboards)
                session.gd      autoload: roster, level index, saved progress
                sfx.gd          autoload: sound effects (voice pool, panning, limiter)
                content.gd      reads levels / maps (online guests: the host's copies)
scripts/game/   world.gd        runs a stage; the ONLY place the simulation is stepped
                level.gd        tile grid -> auto-tiled TileMapLayer + merged collision boxes
                catalog.gd      every entity type: script, editor group/icon/help, props
                art.gd          generated art -> TileSets, SpriteFrames, backdrops
                player.gd       movement/state; visuals only read state in _process
                stacking.gd     ride / carry / throw / tower, and player-vs-player contact
                level.gd        JSON -> collision + single-draw-call terrain, blocks, movers, flags
                stage_camera.gd shared camera that zooms to fit everyone
                sprite_library.gd  the players' shared frames, the look shader and palettes, portraits
                rig_model.gd    a player as a live 3D figure; rig_stage.gd draws a level's into 2D
                vfx.gd          every event's sprite effect (levels and map), players' in their look
scripts/net/    net.gd          autoload: ENet host/join, the lobby roster, rounds, relay, ping, UPnP
                lockstep.gd     one online stage: input buffer, delay, desync hashes
scripts/entities/  entity.gd + enemy.gd (shared rules), one script per type
scripts/map/    map_data.gd     a world map: JSON <-> data, queries, edits, unlock rules
                map_builder.gd  MapData -> the 3D diorama (shared by the map and the editor)
                map_check.gd    the World Editor's problems list (unlock order, files, walking)
                world_map.gd    the map scene; map_player.gd walks it
scripts/ui/     title.gd (main scene), lobby.gd, hud.gd, editor.gd (level editor), world_editor.gd (world maps)
levels/         w1_1..w3_4.json (Worlds 1-3), minigames/
maps/           world_1..world_3.json
assets/gen/     generated tilesets, backgrounds, sprite sheets + atlas.json
assets/sfx/     28 synthesized sound effects (generated by tools/make_sfx.py)
tests/          sim_test (gameplay), moveset_test, map_test, editor_flow, world_editor_flow,
                net_test (two processes online), net_soak (every stage online), capture (screenshots)
```

**Tick order** (`World._physics_process`, players sorted by slot):
inputs → moving platforms → timers → grabs → carried players → free players →
player contacts → stack sync → other entities (by id) → player/entity touches,
spins, shells, spikes, liquid → goal → deaths / respawns → camera.
Entities near the camera run; far ones freeze (deterministically, from the camera).

**Deterministic:** the simulation reads nothing but `InputFrame`s. It has no
randomness, and nothing depends on node processing order or frame timing. That's
what makes the lockstep netcode work. Keep it that way: gameplay code must not read
devices, the clock, the window, or anything else that differs per machine (visuals
in `_process` may). For rollback later, snapshot the "Simulation state" vars in
`player.gd`, the stack links, and the movers.

## Sound effects

All the sounds are synthesized by `tools/make_sfx.py` (Python + numpy). They're
original, so there's no licensing to worry about. To change one, edit its recipe
in that script and run `python tools/make_sfx.py`; Godot re-imports the WAVs the
next time the editor opens. Per-sound volume and pitch variation live in the
`MIX` table in `scripts/core/sfx.gd`.

Volume settings (Volume for everything, then Music, Sound effects, Ambience) go
through a loudness curve (`Music.slider_db`), since ears hear loudness on a log
scale: 100% is full, 50% is -12 dB, 30% is -21 dB, 10% is -40 dB (really quiet),
0 is muted. Before, 10% was only -20 dB and still sounded about a quarter as loud.

Gameplay code triggers sounds with `Sfx.play(&"name", position)` and never reads
anything back, so audio can't affect the simulation or online sync. In-game
sounds pan left/right by where they happen on screen. Identical sounds on the
same frame are merged, each sound is capped at 4 voices, and a limiter on the SFX
bus keeps 12 players from clipping.

## Changes from the old project

- **Code size:** ~2.1k lines of game code instead of ~8k, plus ~90 task/bugfix markdown files removed.
- **Carry logic:** lives in one place (`stacking.gd`). The old project split it across player, carry and collision scripts, with duplicate throw/dismount paths.
- **Player lookups:** players no longer scan sibling nodes every frame to find each other.
- **Player collision:** players don't physically collide (no fighting `move_and_slide`). Contact is handled by one explicit pass: head landing plus a soft side push.
- **Terrain:** drawn in one canvas item instead of one `ColorRect` per tile.
- **Rendering:** physics interpolation is on, so motion stays smooth on high-refresh monitors.
- **Variable jump:** now works. The old 0.35 s "grace" meant almost every jump was full height. If you liked that, raise `JUMP_MIN_HOLD` in `tuning.gd`.
- **Walking off a ledge:** keeps your air jump. Before, you couldn't jump at all.
- **Flow fixed:** lobby → level → results → next level. The old character select went back to the main menu.
- **Not carried over:** in-game color cycling (colors are picked in the lobby), and the NSMBW web font (using Godot's default font avoids shipping Nintendo-derived assets). There's no music yet.

## Secrets, bonus rooms and minigames

- **Characters** are rendered by `tools/make_figures.py` from one 3D mannequin rig: the side view for levels (double resolution), 16 directions for the world map, 12-frame walk and run, a flip double jump, and more. They're colour-free; a shader colours them from each player's look (see Player looks).
- **Hidden blocks** `H` stay invisible until someone jumps into one from below. **Coin bricks** `C` look like bricks and pay up to 8 coins.
- **Warp pipes** (`warp` entity: `id`, `to`): crouch on one to go down. Everyone else gets 3 seconds to follow, then they're pulled along. **Bonus rooms** (`room` entity) sit past the right end of a level, and the camera only shows them from inside. Every level in Worlds 1-3 has one.
- **Red flags** (`goal_interact`): a level with a pipe past its finish uses a red flag instead of the green one. Running past it doesn't finish; press Grab beside the pole to finish, which starts the usual 10-second countdown, so there's time to explore past it first. Green flags (`goal`) still finish on contact.
- **Minigames** (`levels/minigames/*.json`, a level with `"minigame": {"mode", "time"}`):
  - Coin Rush: bounce on heads to knock coins loose.
  - King of the Hill: only the highest player on the lit `hill` scores.
  - Last One Standing: disasters one after another, faster and faster, each warned of
    first: meteor showers and lightning (flashing columns: straight down through any
    roof), a flood over the low ground (a dashed line shows how high), a boulder
    rolling along the floor (arrows show its side) and a laser across at one height
    (a thin sight line first). All dodgeable; after 35 s two can come at once. No
    respawns (World 3's map).
  - The Floor Is Lava: an endless climb. The level is a tall shaft with the first ledges;
    the game builds the tower above the climbers as they go (narrower ledges, more
    crumbling ones higher up) and clears it away under the lava. The lava speeds up
    with no real cap, and the further it falls behind the lowest climber the faster
    it rushes up, so a fast group can't leave it behind. Last one standing wins; the
    score is how high you got (the desert map).
  - Paint Party: floors AND walls take your colour (each side of a wall is its own
    surface: wall slide or run into one). Four maps: Snowfield, Wall Works (pillars to
    slide down), Block Party (floating blocks) and Bounce House (bounce blocks and belts).
  - Laser Tag: everyone holds a Blaster (`scripts/game/held_blaster.gd`: a little pistol in
    your colour that kicks back with a muzzle flash; the Blaster power-up shows it too).
  - Rugby: landing on the carrier's head is a tackle; a tackled carrier can't grab the
    ball straight back, and after a try the team that let it in kicks off.
  - Dodgeball: GRAB picks up a ball and GRAB again throws it; a hit costs the target a
    heart and scores a point. Hold GRAB to catch a ball coming at you. Out of hearts,
    you're out (the Wild West map).
  - The winner takes a star into the next level.
  - Bots play every one by its rules (`BotBrain._minigame`): coins, the hill, dodging
    disasters, climbing from the lava, crumbling floors, painting, waves, laser tag,
    racing, rugby, dodgeball and hot potato.
- **Race mode** (the lobby's Modes, next to Speedrun): any campaign level, locked or not,
  as a race to its goal (the flag, or a red flag you GRAB), or any of the islands' other
  levels, 3D ones too (raced in 3D: their goal flag is the finish line). The lobby menu's **Race
  level** (or LB / RB) picks the level. Places score 10 / 7 / 5 / 3.
- **Party games in 3D** (the Game modes menu's 2D / 3D switch): every Battle arena and minigame has a 3D
  version, each its own little open island world (`tools/make_3d_arenas.py`, rules in
  `scripts/map/map_game.gd`): rolling hills, cliffs and plateaus with slopes up, dressed in its theme, and
  the island camera following everyone. Each plays as its 2D game does, translated to the open ground:
  KOs off the cliffs into the sea, a King of the Hill ring moving between hilltops, paint on every slope,
  four crumble floors stacked over a pit, Survival's meteors and lightning landing on spots all over the
  island (a warning ring first), a boulder rolling across the hills, bluffs to climb out of the flood, a
  hilltop fort for Waves. `--preview DIR` draws a top-down picture of each. The endless lava tower and the
  Race course (`race_3d.json`: moving and falling platforms, a finish flag, a side-on camera following the
  runners) are still built from their 2D levels by `tools/make_3d_modes.py`.

## Achievements and hats

Steam-style achievements (`scripts/core/achievements.gd`, an autoload) track stats
like clears, stomps, coins, throws, catches, synced pounds, rescues, medals, bosses,
the worlds beaten, chests opened, Battles won, party size and fast travels, and 25
of them are about bots: signals, tosses, catches, rescues, Rival fights, what your
bots stomp and collect, and clearing levels with a Clumsy or a Pro crew. Unlocking
one pops a card at the bottom right and gives its **hat** (80 in all, drawn by
`tools/make_hats.py`; the rest come from the shop and crystal chests). A world
cleared before it had an achievement of its own (Sunny Meadows, Frost Peaks,
Spooky Hollow) gets it the next time the game starts. In the
lobby, SPIN opens the achievements screen (progress bars for the ones still locked),
and each player picks a hat from the ones unlocked (pad: up / down; keyboard: W / S,
since W isn't jump / ready in the lobby; keyboard 2: Down, as its Up is join / ready).
Hats sit on your character's
head in levels and on the world map, and travel with the roster online. Achievements
are saved in the progress file's "achievements" section.
- Rebuild the levels with `python tools/build_levels.py`. This overwrites level files, so editor changes to the shipped levels would be lost. Check them with `python tools/check_levels.py`.

### v90 notes
- **2D throw lock-on** (`scripts/game/aim2d.gd`): a held rock/pot/barrel or a thrown friend goes to the nearest enemy ahead (or, with PvP on, the nearest player not on your side) in an arc that lands on them; red brackets mark the target (`PassHints`). Holding up still throws high; a friend with hands up still gets the pass. With PvP on a thrown prop bonks players.
- **2D hold animations**: `pickup`, `carry`, `carry_walk` and `throw` in the level sheet (`tools/make_figures.py` ANIMS; `python tools/make_chars.py` re-renders just the figures and `bones2d.json`).
- **2D costume pieces** (`scripts/game/costume_extras_2d.gd`): capes, ears, tails etc. from `Costumes.gear` drawn on the 2D figures on the rig's bones per frame (`assets/gen/bones2d.json`, `tools/make_bones2d.py`).
- **3D HUD**: with the HUD style on 3D, a smooth coin and a heart in the player's colour (`scripts/ui/hud_art.gd`) and outlined numbers / P tags (`Hud.number_label`).
- **Islands**: the sea is partly see-through (not lava); pool corners rounded off (`MapBuilder.pool_shore`, look only); the camera tilts on past its low limit to look up at the sky (`LOOK_UP_MIN`).

## v91 notes

- **Island content pass** (`tools/fill_islands.py`, rerunnable: its things carry `"src": "fill"`): every island gets hearts on its highest walkable tops, coin caches (seeds) in the thickest woods, three caged sprouts, a coin cache under a quake block (pound it together), a lever-opened cage, item boxes, ? blocks, coin trails and rings, two more chests, more of its own enemies, two hint guides, place signs and a warp-pad pair. The Quoats memorial is found by its text, never moved.
- **Look up like Odyssey / BotW** (`WorldMap.SKY_IN / SKY_DIST / SKY_HEAD`): past the low limit the camera draws in to the player's head as it tilts up (to `LOOK_UP_MIN` -80 deg); figures by the lens hide (`MapPlayer.cam_hide`).
- **Trees, bushes and rocks were inside-out** (`TreeModels`): Godot's front faces wind clockwise; blobs, trunks and pine cones now face out, palm fronds are two-sided.
- **Creator parity**: the Ladder works in side-on levels (rungs up `h` tiles, `Level.ladder_rects`); the Party Hill is the Hill Zone in 2D and a Hill Zone is a party hill in 3D; Island Prop and Scenery pieces build as props in 3D (`MapData.entity_props`); a Place Name names its box on islands (`MapData.places`). Only the bonus Room and the 3D Portal stay side-on only, and the party spawns/gates/blocks/route stay 3D only.
- **3D course levels** (`tools/make_3d_courses.py`): a run up a valley on every island ("X-2 3D": Buttercup Valley, Icicle Ascent, Lantern Hollow, Ember Ramparts, Rattlesnake Ridge, Shipwreck Shoals, Dune Temple Dash, Crater Hop) - stepping stones, a bounce-pad crown ledge, a crumbling bridge or moving platform over a gorge, a checkpoint with the theme's hazard, terraces to a summit goal; three crowns, two seeds and a caged sprout each. In Speedrun and Race too.
- **Browser bench**: `?x=shot-lookup,shot-pool,shot-finds,shot-rocks` (island looks), `shot-turn,turn` (2D turning); the bench clears the title's see-through background itself.

## v92 notes

- **iPhone "WebGL context lost" fixed** (`ShaderWarm.phone`): the loading screen's shader warming drew the whole island from above, every model on and the sun's shadows over all of it, for hundreds of frames (one frame took 4.3 s on a desktop card): an iPhone's GPU gave up. Phones now warm only what their camera sees, as it sees it (0.5 s, slowest frame 62 ms in the bench), and stop after `PHONE_MS`; the rest come into view a few looks a frame while playing (`ShaderWarm.Tail`).
- **No dead popup if the graphics are lost anyway**: the export's head include catches Godot's "context lost" alert, shows "Restarting with lighter graphics..." and reloads; the restart sets `Session.LITE_SETTINGS` (no sun shadows, 85% resolution, still changeable). A second loss in the same tab asks to close other apps and tap Reload.
- Web pack: `docs/` and `assets/ink_test/` reference pictures left out of exports. Browser bench: `?x=mem` (video memory, loaded pictures) and `?x=warm` (the warming timed).

## v93 notes

- **Pets on spawn**: `Session.new_game(roster)` builds the parade from the roster being started (it read the stale one).
- **Island item boxes show their power-up's own 3D model** (`MapProps._attach_power`: the gear model from `PowerLooks.GEAR`, or `power_<kind>` in PropModels), spinning with sparkles; `MapThings.item_kind` decides which (it moves on with each take). The HUD card refreshes on a take.
- **Island music** (`tools/make_music.py`, `Music.island_track`): every island but World 1 has its own exploring theme (`island_<theme>.ogg`); World 1 keeps "map".
- **Windows key / focus lost** (`Session.tap_pause`, `InputHub.pause_taps`): the keyboard player steering with the mouse gets their Pause, so the mini pause opens and the mouse is let go.
- **Stump dive** (`WorldMap._tick_dive`, sim-side so online stays in step): run up, hands on the rim, vault on, land, arms up to the camera, stretched and sucked down the stump (`stump_thwomp` sfx), the pets hopping in after one by one (`MapFollowers._dive`). Bridges cross as before.
- Pets counter on the HUD uses the coins' outlined number font.

## v94 notes

- **Out of the stump** (`WorldMap._start_pop / _tick_pop`, sim-side): arriving by a stump, everyone waits hidden inside it, then is shot out one by one (stretched, spinning, a quadratic curve up and over) and lands on their spot with a squash; their pets fly out after them (`MapFollowers._pop_out`). Going in, the figure isn't drawn once all of it is under the rim (`MapPlayer.dive_gone`, `DIVE_HEIGHT`); the pets spin in after.
- **Pet cages** (`MapThings._breaker / _free_pet`): broken by a spin, Grab, a ground pound by it or jumping up into it. The cage's pieces burst apart (`CageBreak`); the pet bounces out, flies up over its finder in the crown's light (`CrownGet.start_pet_3d`), lands beside them and joins their line; on islands the pet is now theirs (`Session.add_pet`). The pet inside is sized to fill the cage.
- **Windows key / focus lost** (`Session.free_mouse`): only lets the mouse go (no pause menu over screenshots), till a click back in.
- **Fixes**: pets kept their size through the stump animations (sprouts are SIZE 2); an item box's far billboard is its power-up's picture at ITEM_SIZE (`MapThings.item_picture`, set at build); caged pets and the freed-pet show keep the model's own scale.
- **Occlusion culling** (desktop only; the occlusion raster isn't in web builds): `rendering/occlusion_culling/use_occlusion_culling` (off on web) and `MapBuilder.ground_occluder`, a coarse copy of the ground kept under the real surface, so what's behind hills isn't drawn.

## v95 notes

- **Pets on slopes** (`MapFollowers.on_ground / _keep_above`): each pet's spot is put on the island's ground (pulled in toward the leader at cliff edges, the sea, under bridges); never below it while gliding.
- **Freed pets keep their size** (`CrownGet.Show3D.base` = `MapFollowers.SIZE`): through the whole show and after.
- **Under water** (`MapUnderwater`): a camera under the sea or a pool gets depth fog (hides the islands' undersides), a tint, wobble, light shimmer and bubbles (CanvasLayer 3), a muffled Master bus (desktop); the sea's surface from below is a bright rippling ceiling. Hats, costume pieces and worn models ignore occlusion culling, and the ground occluder sits under the sea and pools' floors, so swimmers are never culled.
- **Flowers** (`FlowerModels`, `tools/make_flowers.py` -> `assets/gen/flowers.png`): 12 kinds x 24 colours by cell; ink sprites in 2D and the editor, matching modelled flowers on the islands and in 3D levels.
- **Mushrooms** (`MapBuilder.mushroom`): one smooth mesh, spotted cap, gills, skirt, sometimes a baby; better 2D editor icon (the meadow decor one is redrawn in make_art.py, not regenerated yet).
- **Power-ups in 3D** (`MapWeapons` etc.): the Sun Disc is a spinning 3D disc with glow and trail that leaves your hand and skims over hills; star lasts STAR_TIME; empty bubbles bounce you; the hammer goes through enemies; arrows stick and ring targets; blaster in hand; cutlass slash arc; wings/parrot/ankh/fire flower match 2D. Not in 3D: brick smashing, archery scoring.
- **Ink look** (`InkLines`, `BossModel` OUTER_INK/OUTER_BOTTOM, `RigModel.OUTLINE`): plum ink outlines on props/trees/enemies, heavier at the bottom; desktop full-screen ink line pass (off on web, phones, performance mode). Baked terrain shading in creases and cliff feet (`_ao_field / _bake_ao`, `AO_DEEP`), soft cel step, cooler shade light.
- **Also**: 2D held items rest on the hands (`Prop.HANDS_UP`); bigger, sharper minimap (`MapMinimap.R`, `MapScreen.SUB`); unused functions and constants removed; run_tests gives map_test 1100 s.

## v96 notes

- **Pet bodies** (`MapFollowers._collide`): every pet is a round body (PET_R) that pushes the others apart and steps round the players, over every line on the island (a grid of buckets, two passes a frame); a walking pet isn't pushed up a wall.
- **Pets walk round rocks** (`MapFollowers._look_round / _clear_goal / _steer`, `MapCollide.solids_near`): a pet never walks into a boulder, rock, stump or box at rest taller than `PET_STEP_UP` (pads and low rocks it still steps onto). A spot inside one becomes the nearest clear spot by it, on the pet's side; a step into one slides along its side, or (straight at it) goes round it, keeping to one side a moment. Each pet keeps the solid boxes within `NEAR_R` round it, looked at again every `NEAR_EVERY` frames (staggered) or after `NEAR_MOVE`, so the frame's checks are sums on a short list. Presentation only.
- **Pet gravity** (`MapFollowers._fall`, `PET_GRAVITY`): walking pets sink slowly back to the ground and step up small rises (PET_STEP_UP); their spots are measured from the ground under the leader (`_ground_ref`), so a jump no longer pulls them all into one spot in the air.
- **Flyers** (`MapFollowers.flies`): only winged pets, birds, ghosts and sea creatures float along at their leader's height (FLY_HOVER).
- **HUD card** (`Hud.Chip`): even padding inside its border; portrait, power-ups and counts centred on its middle line, the name and lives pair centred between top and bottom.

## v97 notes

- **Pets follow like the levels' trail** (`MapFollowers`): the trail only grows as the leader walks, so turning round or standing still leaves every pet put; a short trail runs on back the way it came (`_extend_back`), so each pet has a spot of its own. Spots are spread a body apart first (`_spread`), aims ease over (`AIM_EASE`) at a capped speed (`MAX_SPEED`); height is the ground's and gravity's alone, and a pet waits at a wall's foot. Every pet walks (no flyers).
- **Island editor**: the 3D view has no fog (it whitened the whole island from up high); the minimap is a picture baked when the map changes; the 2D map draws its ground and props in chunks (`CanvasChunk`), redrawn only when the map changes; the 3D view beside the 2D map renders only for a moment after something in it changes (`pv_wake`); gentler hill shading.
- **Island audio** is heard from `WorldMap.ears`: through the usual zoom it stays EARS_NEAR off, so zooming out doesn't muffle; only wider shots take it further.
- **Rainbow** (`Rainbow`, one clock for all, CYCLE 14 s): the ? boxes' light-blue border and eye; the shops' eye-roof canopy; the 1-UP crystal hearts' rims; the HUD lives heart's outline.
- **Shops are sprout stalls** (`MapBuilder.shop_stall`): a keeper in a bandana, shelves of power-ups, hats, pets and trails, a zigzag counter, lattice wings, crates, lantern, bunting, the ? box roof.
- **1-UP hearts** on the islands are faceted see-through crystal hearts in a solid rainbow rim, turning (`Rainbow.heart`).

## v98 notes

- **Island editor, fast on the web**: zoomed out, each chunk of the 2D map is one small picture made on the CPU from its tiles, with its shading multiplied over it (`ChunkBaker`, `BakedLayer`; remade only when the chunk's own cells change: `MapCanvas._signature`); zoomed in, the chunks are drawn as they are. The 2D map isn't drawn under the big 3D view. World 1 in the browser: 2D 6 → 60 fps, the 3D view beside it 60, big 3D 5 → 38.
- **The HUD heart's rainbow outline shows on the web** (its shader had an early return, which the web's shaders refuse).
- **The shop stall's sprout is sprout-sized** (`MapBuilder.KEEPER_TALL`: sized from the model's own scale, never set outright).

## v99 notes

- **Realistic water** on the islands and in 3D levels (`MapBuilder.sea_material`, `WAVES_GLSL`): rolling swells and chop summed per pixel into the surface's slope, sun glints, sky reflections at low angles, lighter shallows and lapping shore foam from a soft land mask (`shore_mask`). Pools get the same waves. The castle's lava sea keeps its own look.
- **Splashes and wakes** (`MapWaterFx`, presentation only): jumping or falling in throws up droplets and a foam ring, jumping out a smaller one; players and nearby enemies swimming leave spreading rings behind them, and treading water gives gentle ripples.
- **Hands-up bubble in 3D**: holding GRAB with nothing to pick up shows the levels' raised hands over your head, drawn smooth (`tools/make_grab_hands.py`) on a bubble in your colour.
- **Pick up your own pets in 3D**: on the ground, stood still and crouched, press GRAB - the nearest of your pets hops up into your arms. In the sim it's a light carry prop (`MapCarry.pet_pickup`), so it throws like any prop: aim arc, lock-on, knocks enemies down and bonks players. It lands (or splashes down) and trots back into your line; landed pet props are spent and reused, so other props' indices never shift. `MapFollowers._pet_grab` only draws the sprout.
- **Metal ? boxes**: the ? and used boxes, 2D and 3D, are bolted metal plates with the eye in black and white; opened boxes keep their rainbow rim, and every 2D rainbow piece turns in sync (`Rainbow.mix_2d_material`).
- **Shops**: fronts face land, solid to walk into, glowing rainbow roof rims with a sharp eye plate on top, and each shop has its own keeper (sat on a stool, seen over the counter) and its own wares.
- **Pets keep up** with you at any speed and jump up after you as in 2D. **Triple jump** has its own 3D icon. **2D 1-UPs** are the crystal hearts. **The HUD heart** is smooth, in your colour, with the rainbow outline round its outside.

## v100 notes

- **Coins**: every coin shows gold, silver or bronze (all worth 1); **red coins** are worth 5; **blue coins** are outlines until their Blue Switch is pressed, then a ticking countdown - take the whole set in time for a 1-UP; **10 hidden green coins** in every level and island, and finding all ten summons a new **green crown** that counts toward your crowns. 3D enemies pop coins when beaten (bosses a shower of them).
- **Deeper ponds** you really swim in (walk slowly on the bottom, Jump to stroke up), and a **hidden flooded cave** on World 1 and World 2: a glowing mouth at a pond's floor beams you down to a room of glowing ores with a caged pet to rescue.
- **Pets**: they swim after you (floating, bobbing, one shared wake), sea pets dive after you underwater and winged pets fly after you, each in their own lane. **Throwing a pet** now shows the aim arc, locks on like any prop and knocks enemies out. Pets land on open ground after a stump trip, stay on the ground or the pad you're on, and don't scramble when you change a cosmetic. Spin on the Pets tab sends them all home.
- **Seeds are 3D**: every island's seed (acorns, pinecones and the rest) has its own model and the crown-style "you got it" show.
- **Warp pads** are little spacey START pads with the fast-travel beam. **Bridges** between islands are solid to walk out on. **Lock-on** picks the nearest foe even behind you when only one or two are around, and you turn to face it; a thrown prop can't bounce back into you.
- **Fixes**: no more zooming up hills (uphill slows you), crowns held up in your hands in the find show, the notice card fades after 10 s, smoother coastlines and ground borders (no blocky staircase edges or V notches), PC colours as rich as the browser's, a single-row HUD card, and zoomed costume previews in the inventory.

## v101 notes

- **No more stutters opening the map (M)**: the islands' pictures are made ahead, a little each frame; opening the full map is instant (it froze for seconds).
- **No hitch when someone's bubbled**: the bubble's shader is ready from the start, and in splitscreen a bubbled player keeps their view till they drift back and the views merge (no snapping to one screen and back).
- **Team coins** sit in their own plate just left of the compass, so the compass stays in the middle of the top.
- **Island seeds** count in the seed counter (each island its own, no coins); online, a guest's seeds and crowns show on their HUD at once and save to their own game too.
- **Smooth ground everywhere**: no wedge steps left where slopes meet pads, ramps or each other.
- **Pets walk round** boulders, rocks, stumps and boxes instead of through them.

## v102 notes

- **Smoother online between PC and phone**: the PC no longer stalls waiting on a slower phone every frame; each machine keeps a few frames in hand and gently speeds up or slows down instead of freezing (in tests: 38.7 vs 28.3 ticks a second, under half the stalls). Online needs v102 on every player (new network version).
- **No more drop going into World 1** online after the last 3D minigame.
- **Lighter islands**: trees, rocks and flowers are drawn in 72 regions, so the parts off screen are skipped (they were one huge mesh drawn in full every frame, shadows too). Island scripts cost about half as much per frame, so phones and PCs stutter less.

## v103 notes

- **New top bar**: the island's own spinning globe before "WORLD 1 : Sunny Meadows - Acorn Grove"; the compass always in the middle and bigger; team coins as a rainbow player with a coin behind, crowns fading gold, silver and bronze, both shimmering; green coins under the title; "20 Acorns" with the seed's 3D model. 3D levels read the same, compass and all.
- **Bigger UI on PC**: everything a fifth bigger (Settings still has the sizes).
- **Splitscreen compasses**: each player gets a small compass on their card, turned their own way.
- **Tidier tips**: the fast-travel tip sits above the player cards like the button hints; the minimap no longer covers the shop and other menus.
- **Smoother islands**: the ground and path rails are drawn in regions too, so off-screen parts are skipped.

## v104 notes

- **Achievements belong to the save**: start a fresh save and earn them all again; join a friend online and you play their save's achievements, earning any it hasn't got (your own save is untouched, and your hats stay yours).
- **Shimmering coins** on every player card.
- **Tidier top bar**: thin dividers between the coins, crowns and seeds.

## v105 notes

- **Sprout counters everywhere**: every island now shows its sprouts freed out of its cages, and in 3D levels the sprout icon fades through each sprout you can find there, as 3D models.
- **Card coins**: a little bigger, going gold, silver and bronze in step with the crowns at the top; the coin count shimmers and has a thicker outline.
- **Clearer top bar dividers** between the coins, crowns, seeds and sprouts.

## v106 notes

- **Players lean with the hills** on the islands and in 3D levels, steep mountains included, and stand right on the ground instead of floating over slopes.
- **Sprouts sit snugly on slopes** too, leaning with the ground.
- **Sprouts counter moved** under the title, next to the green coins: "Sprouts : 1/5 | 9/10", every island always shows it, and the icons fade through each sprout there (white outline).
- **Compass always stays along the top**, growing or shrinking to fit between the other boxes (fullscreen too).
- **Card coins**: the count is bigger and drawn as big as the rest of the card.
- **Camera zoom from -100% to 100%** (settings and the - / + keys): below 0% zooms out up to 4x further.

## v107 notes

- **Counts with an x**: team coins, crowns and green coins read like an old 3D platformer's HUD (coin x 103850), and seeds read "Acorns : 21".
- **Every HUD box has a player-coloured border** (player 1's colour, matching their card), the compass too; each split-screen card compass in its own player's colour.
- **Inventory opens any time**: running, jumping or crouched (Tab / the inventory button), not just standing still.
- **Crown icon centred** with the other icons on the top bar.
- **Sharp coin count** on the player cards (no more blurry, stretched digits).

## v108 notes

- **Crosshairs easier to see**: each player's crosshair keeps their colour, now with a black outline and a thinner white one round it.
- **Pets no longer get stuck behind trees**: a pet caught straight behind a trunk walks round it instead of swaying in place.

## v109 notes

- **Crosshairs lighter**: the white edge is thinner and the crosshair is a little see-through.
- **Split screen borders**: every HUD box outline takes the colour of the player whose screen it sits on.
- **Player compasses fixed**: each player's compass stays on their own screen, sitting flush on top of their card with the markers flipped and bigger, easier-to-read text.
- **Bubbles reworked**: players curl up into a ball inside the bubble, stay inside it on hills, slopes, water and solid objects, and spring back up when it pops.

## v110 notes

- **2D level HUD matches the 3D one**: the top right now reads new coins, crowns and seeds in the same layout as the 3D top bar, in the ink pictures.
- **New coins icon**: this level's coins have their own icon, a coin with a green plus and a coin bag poking out behind.
- **Sprouts and green coins** sit in the title plate under the level's name, and the timer has its own plate just below it.

## v111 notes

- **Level name over the clock**: in 2D levels the level's name sits in the timer's plate; the top plate holds the sprouts and green coins.
- **Notices fit the top bar**: messages along the top shrink to fit between the corner plates (or drop in under them) instead of covering them.
- **New coins coin cycles**: the new coins icon's coin turns gold, silver and bronze in step with the player cards' coin.
- **Carrying jumps properly**: holding a player or a prop overhead, your legs now jump and pedal in the air instead of standing stiff.

## v112 notes

- **Land on heads in 3D**: jumping onto a friend's head on the islands now puts you up on it, like in 2D, with a slight magnet that pulls you in when you're clearly aiming for it. Hold Jump to bounce off instead.
- **Stacks lean together**: players riding on someone lean and sit with them on slopes instead of hovering over their hands, and the bottom player's arms no longer stretch.
- **Lighter stacks**: carrying one player costs no jump power at all; each player past that costs 10% (2D and 3D).
- **Throw arcs**: the aim dots are now the thrower's colour (2D and 3D); in 3D they have a thin black outline and glide smoothly instead of flickering.
- **Pets tab**: on islands and in 3D parts the pets show as their 3D models (the grid and a live hopping preview); in 2D levels as their sprites.
- **Notices fit splitscreen**: the island notice card shrinks to fit between the players' HUDs and compasses instead of covering them.

## v113 notes

- **Smooth coasts**: the sea now meets every island along a smooth, rounded shore with foam, instead of square blocks and stray shapes sticking out of the water.
- **Round ponds**: lakes and ponds are round bowls filled to the brim, with soft banks around the top instead of blocky corners.
- **Deeper water looks deeper**: water is clear in the shallows and turns solid blue as it gets deep, so nothing odd shows through underneath.
- **Power rings stay on you**: the coloured ring and icons from power-ups now sit on your character as it leans on slopes and hills.
- **Standing on slopes**: players now stand on the ground right under their feet on hills, instead of floating a little above it.
- **Pixel style fix**: switching to the Pixel style now changes the island ground too.

## v114 notes

- **Coasts match where you can stand**: the dry sand along island shores now ends where swimming starts, so you no longer walk onto beach that turns out to be water. Past the edge the shore slopes down just under the surface as shallow water.

## v115 notes

- **Text chat**: press T to type a message (bottom left). Names show in player colours, lines fade after 10 seconds and you can scroll back through the last 100. Try /help, /me, /list and /clear. Online, it shows who joined and left.
- **Radial wheels**: hold a button to open a wheel to swap power-ups, give your bots orders, or pick a dance.
- **Twin Berry**: a new power-up that makes copies of you that copy your moves.
- **Favourites**: star any colour, hat, costume, trail or pet; the little inventory lists your favourites.
- **Level entrances**: each level door on the islands is now a themed doorway (a stump, an igloo, a crypt, a tower, a mine, a barrel, a tomb, a pod) that you walk into.
- **Busier islands**: thick woods thinning out to bushes and flowers, tree clumps, flower meadows, rocky outcrops, beach clusters, fences along roads, lamps at level doors, farmyards, graveyards and snowmen. Bushes can be walked through.
- **Grab and throw more things**: snail shells and meadow stumps can be picked up and thrown, and stumps break.
- **Host crown**: the online host has a crown by their name tag while playing.
- **Team coins in 2D**: 2D levels show the same team coins counter as the islands.
- **3D courses in order**: each island's 3D course now has its own spot in the level order, and your saves move over.
- **Swimming**: swimmers climb out onto banks, and ponds have proper floors.
- **Pet icon**: the HUD pet icon now takes turns showing your equipped pets.
- **Faster and smoother**: islands draw about half as many things each frame, enemies and bosses are much lighter to draw, and the island's game logic runs faster with lots of players. Coming back to an island from a level is much quicker, and after the first visit islands load faster too.

## v116 notes

- **New wheel keys**: hold V for the power-up wheel and N for the emote wheel. The bot commands moved off 1, 2 and 3 to the bot wheel (B). On a keyboard, Tab now opens the inventory straight away.
- **Power-ups stack from the wheel**: picking one adds it to what you hold instead of swapping. Only a second weapon swaps with your weapon, and with 4 held the oldest goes back to storage.
- **The power-up wheel shows everything**: all 8 storage slots (empty ones too), and everything you're holding in the middle.
- **Camera holds still**: while a wheel is open, moving the mouse or right stick no longer turns your camera.
- **Favourites**: the little inventory now switches only between what you're wearing and your starred favourites. Star or put on more in the full inventory. Lobby hat switching works the same way, and favourites are saved with each player.
- **Chat bubbles**: chat messages pop up in a bubble over the player who sent them and fade away. Turn them off in Graphics.
- **Mouse wheel zoom**: the mouse wheel zooms the camera like + and -.
- **Zoom per player**: each player keeps their own zoom, so in splitscreen P1 zooming doesn't change P2's view.

## v117 notes

- **God bless this game**: the title screen carries a blessing and a verse, every gravestone on the islands is a stone cross, and each island has a wooden cross on its highest hill with a verse from the Bible over it.
- **The word of God on loading screens**: each load shows a verse from the Bible (the standard New Living Translation), and now and then a reminder to go enjoy real life: go outside, touch grass, try something new.
- **Pets in one row**: the little inventory has one Pet row. Left and right go through your favourite pets, and pressing brings that one along or sends it home.
- **Dance and walk**: you can walk while dancing. Jumping, attacking, grabbing or ground pounding stops the dance.
- **Mouse controls**: left click spins and uses power-up weapons, and middle click opens the bot command wheel (the power-up wheel until v157).
- **3D power-up icons**: Star, 1-UP, Ankh and Twin Berry now have 3D icons in the HUD, and power-up icons switch to 3D as soon as they're ready.

## v118 notes

- **Light against darkness**: the story now centres on the battle of Light and Dark. Every island has a chapel (a sanctuary, and solid now: you kneel to pray in it), shadows that whisper lies and only the light drives off, verse scrolls for the Book, the nine Fruit of the Spirit, the six pieces of the Armor of God, and the Deceiver in the desert. Verses are from the standard New Living Translation.
- **Sins are dark deeds**: stealing, hurting a friend, cruelty to pets, leaving a friend in their bubble, and unkind words in chat each leave a burden. Repent at a chapel and do something good to come back to the Light.
- **Read aloud**: finding a verse or committing a sin pauses the game for a second and reads it aloud in the computer's voice (Settings: Read aloud).
- **Light and Dark auras**: each player glows gold in the Light or wears a dark shadow in the Dark, and the light is always the greater.
- **Your own circle of light**: a circle of Light or Dark follows each player on screen, in 2D and 3D. A hit darkens it for a moment; coins, finds and 1-UPs brighten it.
- **Go on together**: to enter a level the whole party must be in the Light or all in the Dark. A Dark party plays the level's Dark version, a Light party its bright, golden Light version.
- **Better 3D aim lock**, clearer chat bubbles, and name tags, bubbles and crosshairs drawn in the 3D world.

## v119 notes

- **The ending: the Great White Throne**: on World 1 stands the Great White Throne. Its narrow gate opens once the Deceiver is beaten and the whole Armor of God is found. Stand before it together: each player's Book is opened and their Light and Dark read out. Every heart ends up burdened, however good, because no good deed can lift it. Then the cross rises: Jesus died for our sins, and we are saved by grace through faith. Each player chooses for themselves, "I believe" or "Not yet", and the chains of those who believe fall away. The door stays open for anyone who isn't ready yet.

## v120 notes

- **Light and Dark move with play**: your circle of Light now grows from what you do: beating enemies and bosses, collecting coins, finds and 1-UPs, and exploring somewhere new. That light stays. Hits, lost lives and sins darken it, and the darkness fades again by itself, because the light is always greater. A sin's burden still keeps you in the Dark until you repent at a chapel and do something good.
- **The dark bubble**: run out of lives and you come back to the island in a dark bubble at the chapel, with 0 lives. A player in the Light with a life to spare can lift you out by touching it, giving you one of their lives. A player in the Dark has to repent first. If no one can come for you, grace lifts you out with your lives back.

## v121 notes

- **Day and night**: a clock now runs on the islands and in levels (a whole day takes 16 minutes of play). At night the islands turn moonlit, and the time shows at the top of the screen. A level's version is picked at its door: the Dark version by sin or by night, the Light version otherwise.
- **Each version's own look**: the Dark version drains and dims the level under a cold violet, its torches and coins still glowing through. The Light version lifts the shadows and turns purples into sky and teal under a warm sun, so the same cave becomes a bright crystal cave. Inside each player's circle their own side shows: a burdened player carries the Dark round them even in a Light level, and a player of Light carries the Light into a Dark one, while everyone still plays together.
- **Light and Dark coins**: three of each in every level, in different places. Light coins show in the Light version (or round a player of Light), Dark coins in the Dark version (or round a burdened player). Find all three of a kind for a 1-UP.
- **More good deeds and sins**: rescuing a friend's bubble, freeing a caged sprout and beating a boss are good deeds in levels too, and so are kind words in chat ("thank you", "sorry", "God bless"). Knocking out a friend in a level is a sin: "Love your neighbor as yourself."
- **The soul orb**: each player's HUD card has a pearl that shifts live between violet dark and orange sun with their Light and Dark.
- **Smaller download**: the GitHub page's pictures no longer go into the game.

## v122 notes

- **Experimental game rule**: everything from the Day and Night and Light and Dark updates is now behind a new "Experimental" toggle in Game rules, off by default while it's being worked on: the day and night clock, each level's Light and Dark versions and their look, the players' circles of Light and Dark and the HUD orb, the auras, Light and Dark coins, the night shadows and the dark bubble. The blessings, verses read aloud, chapels and prayer, deeds and sins, the Book and the Great White Throne all stay for everyone. Online, the host's setting decides.
- **Fixed the broken look**: with Experimental on, bright parts of the screen (the sky, sunlit leaves, the water's shine) no longer turn black, and the Light version's look is much gentler. On the islands only the Dark shows round a burdened player.
- **The shadows come out at night** (Experimental): nightfall brings back every shadow you drove away, and they see further and move faster. Pray at the chapel to carry the Light through the night.
- **Your progress in Light and Dark** (Experimental): each level's card shows its Light and Dark coins and which version it is today, and the Book counts them and tells the time.
- **More deeds in levels**: carrying a friend along is a good deed ("Carry each other's burdens"), and leaving a friend in their bubble with you right there is neglect. A bubble you hide in on purpose never counts, and nor does a dark bubble.
- **Every level has its version** (Experimental): levels from the lobby play their Dark version by night and their Light version by day.

## v123 notes

- **Praying at chapels is now Experimental too**: kneeling to pray, the lantern and repenting at a chapel only happen with the Experimental game rule on, and so do the shadows the lantern drives off. Off, a sin is still written in the Book but never blocks a level, pipe or fast travel, and it reminds you "If we confess our sins, he is faithful and just to forgive us." Crosses, verses, scrolls, fruit, the Armor of God, the Deceiver and the Great White Throne stay for everyone, and chapels are still a safe place.
- **Faster islands**: the Great White Throne, chapels and shop stalls are each drawn as one or two pieces instead of dozens, a few hundred fewer draw calls on World 1 (most felt in the browser and on phones).

## v124 notes

- **Stacks are powerful now**: the more players on a stack, the faster it runs and rolls and the higher it jumps (it used to jump lower). In levels and on the islands.
- **Move as one**: riders who hold the same way as the player at the bottom, and press the same jumps, rolls, spins and pounds at about the same moment, build up the stack's sync. A glow in the stack's mixed colours grows round everyone, and the whole stack gets faster and jumps higher. A jump or roll pressed together gets an extra kick. A rider's own jump off the stack now waits about an eighth of a second, so jumping together keeps you on.
- **Towers that bend**: riders run in step with the bottom and jump when it does, and they sway: thrown back as it sprints off, forward as it brakes, and leaning whichever way they hold.
- **A warm voice reads aloud**: verses, finds and the Great White Throne are read by a recorded natural voice, the same on every computer and phone, instead of the computer's own.
- **Collectables**: a new inventory tab with everything there is to find: crowns, seeds, green coins, green crowns, verse scrolls, the fruit of the Spirit and the Armor of God. Each has its name, description and count, greyed out until you find it, with a bar for the whole game.
- **Finds held up high**: scrolls, fruit and armor are held overhead like crowns and seeds.
- **Splitscreen zoom**: zooming your own view no longer nudges anyone else's, and players zoomed very differently each keep their own part of the screen, even side by side. When it's too packed for another part, a magnifying lens shows whoever's left out.
- **The inventory button in the lobby** (Tab, View, Minus) opens your little inventory; hold it for the full one.
- **Hats and costumes look the same in 2D and 3D**: the same colours, size and angle, with brighter gold and chrome. Outlines are the same width in all three art styles.
- **Experimental off hides everything**: Light and Dark coins no longer show in the editors, and the Book counts good deeds and sins.

## v125 notes

- **Stacks in sync catch fire**: when everyone on a stack moves together, each player burns with a flame in their own colour, growing as the sync builds. In levels and on the islands.
- **You can hear the sync**: sounds as it starts, grows, reaches full and stops, with a crackle while it burns.
- **Walk up mountains**: on the islands and in 3D levels, start up a steep hill and just keep going. Gravity and the camera turn with you as if the hillside were flat ground, so a whole stack can stand straight out from the side of a mountain, and jumps land back on it.
- **Name tags you can always find**: names on the islands show through hills, trees and buildings in each player's colour, brighter when you look their way and a little darker when you look away. (In party games they stay hidden behind walls.)
- **Compasses follow your friends**: every other player is a numbered marker in their own colour, tracked live.
- **Splitscreen looks straight ahead**: a player far off in front of you is now in the middle of your part of the screen, not off by the dividing line.

## v126 notes

- **The Good News**: a new page in the island pause menu tells how Jesus saves us, in 8 short steps, each with a verse and read aloud.
- **Praise at the finish**: Course Clear gives praise and a short verse, and white doves fly up the sides. Party game results have a verse and doves too.
- **Blessed checkpoints**: every checkpoint gives a short blessing, like "Do not be afraid!", and has a small cross on its pole. In levels and on the islands.
- **More verses**: 17 new ones for the loading screen, the verse of the day and results.
- **Faster islands**: the first visit to an island loads quicker, with the far-off islands drawn just as before, and walking around takes a little less work.
- **Flags face you**: checkpoint and goal flags in 3D stood edge-on and were hard to see. Now they face the camera.

## v127 notes

- **AntiGrav**: walking up steep hills and mountains is now a game rule, on by default. Turn it off and steep faces are walls again.
- **Pets climb with you**: on a steep face your pets stand, hop and fly straight out from it, just like you do.
- **Solid roofs and banks**: house, chapel and hen house roofs, giant mushroom caps, and the sloped sides of lakes, ponds and beaches are now solid where you see them.
- **Better 3D rolling**: a roll turns with your stick, each tap goes where you aim, and pulling back brakes and swings you round. You always face the way you're rolling, and lean into turns.
- **Two secret pets**: say the right name in chat and everyone playing gets one. Psst: LazyLlama and AnnaBanana.
- **Finds are for everyone**: a hidden hat, or a caged pet out on an island, now goes to everyone playing. Online guests also keep the scrolls, fruit, armor, green coins, hats and secret pets found while they play.
- **Controller wheels**: hold D-pad down for bot commands, D-pad up for emotes, and click and hold the right stick for power-ups. The single bot command buttons are off the D-pad, and View / Share opens the inventory straight away.

## v128 notes

- **Cleaner lakes**: the jagged white patches in the corners of lakes and ponds are gone. The whole lake bed is now stone, matching its banks.

## v129 notes

- **No more getting stuck in houses**: fast travel, respawns and coming back from a minigame now put you in front of the door (or the shop's counter), never inside the walls. If you ever do end up inside a building, you're moved straight out.
- **Solid house walls**: houses and minigame buildings are solid exactly where they're drawn, on every side.

## v130 notes

- **Your colour updates live again.** Switching from one of your own saved looks to another changes your name tag, HUD card, portrait and minimap arrow right away, on the islands and in 2D levels (stacked names too).
- **Hats and costumes show on your card at once.** Changing them on an island refreshes your HUD card straight away.
- **Steadier 3D props.** Some island props stopped partway through a repaint; they finish now.

## v131 notes

- **Tidier mini inventory.** Each row now shows its picture first, then the name and what you have on: icon : Colour < Purple >. The same on the islands, in levels and in the lobby.

## v132 notes

- The emote wheel's Cheer, Disco, Shuffle and Jumping Jacks now play their real dances in 2D, facing you, on the levels and on the islands. Before, they all played the same small bounce.
- Finding a Heart now plays the collection animation in 2D and 3D: it's held up overhead, then goes into you. A note at the top says which player found it.
- Worn power-ups such as the speed shoes and spring shoes stay on the feet when you move fast, spin, lean or carry something, in 2D and 3D.
- Six more teams to pick from: Orange, Purple, Pink, Cyan, Black and White, ten in all.
- In 3D, the glowing team ring stays at your feet when you jump, climb or fly, instead of staying down on the ground.
- Roll together: riders on a stack can press the roll with the bottom player (or any time while it rolls) and curl up too. The more of you rolling in step, the faster the stack goes, well past a run. Hold it to keep rolling; keep pressing it together to go faster still. In 2D and 3D, and bots on a stack join in.
- Stacks on slopes and slanted roofs stay together, each player's feet on the head below, bending up straight instead of drifting apart. In 2D and 3D.
- The Purple and Pink teams are easier to tell apart: purple is deeper, pink is paler and warmer.
- Safer online play: the host checks what a guest's game sends before using or saving it, a guest can only change their own things, and a machine that floods the room with messages is ignored.
- Safer saves: a save file or save code that carries anything but plain game data isn't opened.
- Safer updates: from this version on, the Windows game checks that a downloaded update is exactly the one released before installing it.
- Less work each frame on the islands: menu counters, worn power-ups and mounts are only updated when they need to be.
- The islands' chapel sign only mentions praying when the experimental update is on.

## v133 notes

- **Lucky Slots** are casinos now: a giant slot machine, a neon tower, a gold palace or a saloon, by the world's theme. Inside is a real slot machine: pull the lever, stop three reels of symbols, and see what each match pays.
- **Item Houses** are eight themed stands, each with its own keeper. Look inside nine mystery chests, watch them shuffle, then pick three.
- **1-UP Houses** are heart cottages and card pavilions. Turn over heart cards: the first three alike win that many lives.
- The house doors in 2D levels have matching new fronts and the same new screens.
- The islands' paths are a glowing, drifting haze that follows the ground, and their colours blend where they cross.
- Names and signs in the 3D world use a sharper, bolder font.
- Shopkeepers, guides and stand keepers turn a little toward the nearest player.

## v134 notes

- Achievements and Collectables are one menu now, in the pause menu and the little pause menu, with tabs for crowns, seeds, green coins, scrolls and more.
- 28 new achievements. Costumes and trails can be earned from them too, not only hats.
- Controller players can chat: open it from the pause menu and type on the on-screen keys. Several players can type at once.
- Item houses, 1-Up houses and Lucky Slots are only for the player who walks in, in their own part of the screen. Everyone else plays on.
- All of these menus fit with 3 to 8 players in split screen and on one shared screen. Level cards stay clear of open menus.
- Locked levels, houses and paths are grey until they open, with a short scene when they do: the camera goes to the new level and its colour comes back. A locked level still shows its title.
- Every minigame hut has its own look, matching its game.
- The maps screen is rebuilt: smooth zoom and drag, clearer names, buttons for touch, double-click to travel.
- Read-aloud words stay up until the voice has finished, and voices wait their turn instead of talking over each other.
- Pets in 2D levels have three lanes, as in 3D: flying pets overhead, the rest on the ground, and sea pets swim under the water.
- The big bushes can be walked through.
- The inventory key in the lobby opens the full inventory. The little inventory goes through everything you own if you have no favourites.
- Either stick works on the wheels.
- Player stacks bounce on mushrooms. Spring Shoes are red in every art style.
- With PvP on, a ground pound knocks back and stuns players right next to it.
- In split screen, sounds no longer fade as players move apart, and players in bubbles no longer slow the game at the edge of the screen.
- A person's text box in 2D no longer flashes up big before it opens.
- A fix for the ground flashing white while moving.
- Faster: a level's clock no longer makes the whole HUD draw again ten times a second.

## v135 notes

- Daily challenges: three small goals a day, the same three for everyone. Each pays every player coins. A missed day costs nothing.
- Team goals: bigger goals the whole group fills together. Each pays everyone and gives a sticker, then the next one starts.
- Both are on the new Goals tab in the Achievements menu. Arriving on an island shows what's left for today.
- Remix mode in the lobby: play a level you've cleared again with a twist, for a badge. The twists are low gravity, giants, all in a stack, double speed, hunted and slippery.
- Party Night in the lobby: 3, 5 or 8 random party games in a row, in 2D, 3D or a mix. Every game gives points. The night ends on a podium with a trophy and a winner's dance.
- Visitors: each day a golden runaway is loose on two of the islands, and a travelling shopkeeper sells a few things at half price on another.
- Kindness: popping a friend's bubble, carrying them, catching them or giving them a power-up gets a thank-you and adds up to thank-you stickers.
- 12 new achievements, each with a new costume.
- A fix for the "Add to Home Screen" hint on iPhone, which never showed.

## v136 notes
- Split screen on islands, in 3D levels and in 3D party games: everyone playing on the same screen always has their own window, up to 8. Views no longer join and split as you move, which caused the freezes.
- The HUD fits split screen for 1 to 8 players, on computers and phones. Cards, compasses, hints, notices and the minimap scale to fit and no longer cover each other.
- Players in the top row of windows are seen clear of their own card and compass.
- Fire Flower in 2D levels: fireballs lock on to the target you're shown, including enemies above and below you.
- The lobby plays a shuffled mix of music.

## v137 notes
- In Chrome and similar browsers on a computer, loading no longer freezes the page for long stretches. Graphics are prepared in the background while the loading screen keeps moving, and the first island opens in about half the time.
- The title screen in a browser shows a plain sky until its video plays, instead of loading real islands behind it.
- Ctrl with the mouse wheel no longer zooms the web page by accident while you play.
- The Christmas verse and blessings on the title screen no longer run into the buttons.

## v138 notes
- Pets grow up. Pets following you earn XP from what everyone playing does together: coins, enemies, chests, levels, bosses, kind acts and party games.
- There are 50 levels and five stages: Baby, Kid at 10, Grown at 20, Golden at 35 and Rainbow at 50. Pets get bigger, learn a twirl and a somersault, then earn a gold coat and a moving rainbow coat.
- Make one pet your buddy. It gets full XP, the others get a quarter each, and it helps you: flying pets pull in nearby coins, sea pets help you swim faster, and all the others sniff out secrets. Buddy help is off in party games, Race, Battle and Speedrun, and whenever players can hurt each other.
- Treats give a pet of your choice extra XP. Find them in chests and secrets, or earn them from bosses, daily challenges, team goals and golden runaways. Nothing is for sale.
- Freeing a pet you already have now gives that pet XP.
- The Pets tab shows each pet's level, stage and XP bar, with Treat and Buddy buttons.
- The player cards, the top bars and the menus are sharp at every window size: no more blurry letters and icons.

## v139 notes

- 3D loads far quicker in every browser, phones most of all: the engine built a heavy version of every 3D material that nothing was ever drawn with, and now that one's built light. On a slowed-down phone the longest freeze went from 8.7 s to 1.9 s, and it plays almost twice as fast.
- Cuddles: crouch still by your pets and the nearest one hops for joy, hearts and all.
- A Golden or Rainbow buddy lends you a second perk, from the next pet in line with a different one.
- Three outfits to earn by growing pets up: Pet Keeper (level 10), Heart of Gold (level 35), Rainbow Friend (level 50).
- The Pets tab counts the pets you've met, and how many are Golden or Rainbow.
- The first round starts sooner: the HUD's pictures come ready painted.
- Picking up coins on an island no longer writes the whole save each time.

## v140 notes

- **Islands load faster.** Each island's ground and shores, and the shapes of its flowers, mushrooms and level doorways, now come ready made with the game instead of being worked out on your device the first time you visit.
- Joining an island's props together takes less work too.
- Islands look and play exactly the same as before, and phones, browsers and PCs still play together.
- The browser version's download is about 7 MB bigger for it.

## v141 notes

- **Tab and Esc work the same way every time.** One press opens the little inventory or pause menu; holding opens the full one. The "Mini pause" setting that could switch this off by accident is gone, and if yours was off, it's fixed by itself.
- **No more freeze as an island begins.** The island got its ground ready a second time just as play started, over a second on a slow phone. Now it's done once, behind the loading screen.
- **Joining a friend's game shows the far islands again**, on the horizon and on the full map.

## v142 notes

- **Gold is earned now.** No pet starts out gold any more. The eight that did are pets of their own, in their own colours: Posy, Flurry, Pippin, Cobalt, Tex, Pearl, Sahara and Nova, one hidden in each world. If you'd found some, they're still yours. Any pet turns gold at level 35 and rainbow at 50. Finding a hidden pet gives you five treats. Midas, from the shop, is emerald.
- **Better gold and rainbow coats.** Only a pet's body changes, in 2D and 3D. Its flowers, scarf, horns and cheeks keep their own colours, so it still looks like itself.
- **Growing up is a party.** A pet that levels up throws confetti in its own colours, more for a new stage. Grown-up pets do it with their tricks too.
- **A clearer Pets tab.** Every stage has its own colour, a row of beads shows how far a pet has grown, and it says what's next, like "Golden in 6 levels".
- **Your card shows off your best pets**: the ones you've grown to gold or rainbow come first, in their coats.
- **Smoother houses and shop.** The Item House, Lucky Slots and the 1-UP House only redraw what moves, ease in as they open, and chests and cards lift smoothly under your cursor. The shop only works out the rows you can see.
- **The button hints keep clear of the player cards' team colours**, as do the little compasses in splitscreen.

## v143 notes

- **Pets follow you into boss arenas.** When a fight started, the arena's walls shut your pets out and they piled up against them. Now they walk straight through after you, in and out, on the islands and in 3D levels. The walls still hold players and bosses.
- **Islands load faster in the browser.** Each island's trees, rocks, fences and flowers are put together with much less work, and more of it is done before you download the game. Wild West gains the most. The islands look just the same.

## v144 notes

Mostly for phones, in the browser.

- **Island arrivals play as a film on phones.** The sweep over each island when you first land is a ready-made video now, so it stays smooth while the game gets the island ready behind it. Tap anywhere to skip it.
- **Pinch to zoom.** Two fingers bring the camera in and out. One thumb on the stick and one looking around still works as before.
- **Far fewer freezes on the islands.** The game used to stop for a moment each time something new came into view: a level's door, a lamp, an enemy. It now gets those ready while the film plays. Coming back from a level to see what you've unlocked, and a boss's entrance, are much smoother too.
- **Less work for a phone's graphics.** Water, lamps, portals, the touch buttons and the colour settings are all drawn in lighter ways, with nothing made blurrier. Phones that can't keep up run at a steady 30 frames a second instead of a jumpy rate.
- **Less to get ready in any browser.** The game skips building hundreds of effects it never uses.

## v153 notes

- **Stacks:** one dotted throw line per stack in everyone's colours (`StackSync.thrower / colours / blend`, `PassHints`,
  `MapThrowHints`), throws lock on in 2D and 3D (`MapStacking.lock_of`, `Aim2D`), a smooth sync flame (`SyncFlame`), and a
  bot with someone on its head stays under them when it lands on another (`StackSync.under_person`): three high and up.
- **Bubbles and stacks (islands):** whoever's knocked out leaves the stack altogether (`MapStacking.leave`), nobody can
  climb on a bubble (`attach`), and bots told to stack on someone who's out give it up (`BotBrain._keep_orders`).
- **Bot commands:** ten on the wheel (`WheelInput.BOT_KINDS`, `BotBrain.take_command`), sent as `InputFrame.COMMAND` with
  the number in the wheel's bits. `BotBrain.obeys` says who listens. Orders that are a way of being (come here, fetch
  coins, lead the way) lend the bot traits while they last (`SOFT`, `_told`). Coins it's sent for are yours (`fetched`).
  Pictures: `tools/make_bot_says.py` -> `bot_commands.png`.
- **Teams and stacks:** a stack of more than one team shows a band of each team's colour round its card and under its names
  (`Session.teams_in`). The **Team Stack** rule (off by default): with Teams on, you only stack with your own team
  (`Session.may_stack`).
- **Who's P1:** `Session.lead_slot()`, the first person (not a bot): fast travel, starting levels, the tips and the camera go by it.
- **Tips:** an island's button tips sit at the very bottom, the cards above them (`Hud.set_floor`).
- **Rows:** the list down the side joins stacks up as the cards do (`Hud.set_stacks`).
- **Cards:** heads line up and tall hats poke out (`IconStudio._bust`, `Hud.Face`), the "+3" in the stack's colours
  (`HudGlint.hues_over`), 2D / 3D on the level name card (`LevelCard._dims`), one of each pet per line (`Followers.once`).

## v152 notes

**Stacking with bots**
- **Stack as many as you like.** Each press of Stack brings one more bot up, and they all move in step. Press it again with everyone up and they hop off.
- **Drive the whole stack.** Stood on top of bots, every move is theirs: jump, ground pound, spin and roll, standing still or running, and you stay on.
- **Tap Grab to throw, hold it to unstack.** A ring fills over your card while you hold it.
- **Power-ups and items work from up there.** Whatever the stack touches is yours, wings included.
- **One card for the stack.** Your faces side by side, your lives, coins, pets and power-ups added together, and the card in everyone's colours. It grows with the stack and comes apart when you do.

**The players list**
- **The bots' list is now the Players list.** Online it has the other players in it too, so the big cards are only for who's playing on your screen.
- **Tidier rows,** just as wide as the longest name, all the same size.

**Menus**
- **Click something and you're there.** The cursor no longer runs past everything in between.
- **Esc goes back a page** on the Bots menus.
- **Close on the Bots menu closes everything** and puts you back in the game.
- **The bin on a bot removes it straight away.** There's a new **Delete all** button, and that one asks first.
- **Each group of traits has its own symbol.**

**On the islands**
- **New level name cards,** with a boss symbol, colours and clearer spacing.

How it's done: a click is one frame (`InputFrame.BURST`, packed by `packed()`, unpacked by `steps()` in each menu) with every press in it, so online
it lands on one tick. Who drives a stack of bots: `StackSync.drive`; the bottom bot's presses: `bot_carry`; what it touches: `BotBrain.finder`. The
shared card: `Hud.set_stacks` and `Chip.merge` (drawing only; nobody's coins move). Who's in the list: `Hud.listed`. The ring: `StackHints`.

## v151 notes

The last of three bot updates: personality, teamwork, the bots' list, and everyone going in the door.

- **Traits** (`BotBrain.TRAITS`, `GROUPS`, `TRAIT_HELP`, `SIGNS`, `ALSO`): 35 of them in five groups, up to bit 40. The All traits page
  searches names, help and groups (`BotBrain.find_traits`). `BotMind` holds what a bot is up to: joining in, claims on a rescue, grudges.
- **Saved bots** (`scripts/game/bot_presets.gd`): kept in the settings; `clean` puts any broken one right, `put_on` dresses a bot in one.
- **The bots' list** (`scripts/ui/bot_list.gd`): down the left, its own drawer (binding and setting `bot_list`). People's cards stay
  where they were. Rows are slim `Hud.Chip`s.
- **In step** (`StackSync.bot_ride`, `bot_carry`): a riding bot copies the bottom one's moves as well as its skill allows; a bot with a
  person on its head goes where they point.
- **3D party games** (`scripts/game/map_party_bot.gd`, called from `MapGame.bot_think`): one plan per game; skills 1 to 9 matter.
  `tests/bot_party.gd` plays them headless and prints the scores. 2D: `_nearest_rival` leans a different way for each bot.
- **Doors and stumps** (`WorldMap._gather`, `_tick_crowd`): whoever's near comes along. Same on every machine.
- **Unlock scenes** (`WorldMap._unlock_skipped`): only a person holding Jump (`UNLOCK_HOLD` ticks) skips one.
- **Tests**: `tests/bots_test.gd`.

## v150 notes

The second of three bot updates: the Bots page, bots' looks and inventories, and the achievements screen with The Book in it.

- **The Bots page** (`scripts/ui/bots_panel.gd`, `bots_page.gd`): a card for every bot, and **Edit** opens a page of its
  own, a few settings at a time under tabs (Basics, Helping, Fighting, Fun, Moving: `BotBrain.GROUPS`). The **dice** roll its
  toggles (`BotBrain.roll`: a handful that go together, never two that don't, `BotBrain.EITHER`), with an undo till the page
  is closed. **Looks** is the players' own looks screen. LB / RB change tabs, B goes
  back a page at a time (`PadNav.nav_tab`, `nav_back`).
- **Bots' inventories**: from the Bots page, or from your own inventory's Friends cards (the pencil's on the bots you manage).
  `MapMenus.Inventory` takes whose it is and who's driving; what a bot has is kept by seat and moves along when someone
  leaves (`Session.move_things`).
- **More toggles**: Guide (on ahead, and waits for you: `BotRun.lead_on`, `BotWalk.lead_on`), Sticks close, Gives you room. A
  guide with no whole way to the goal goes as far as it knows (`BotNav._furthest`).
- **Nobody's left behind in 3D**: the nearest free bot goes back for anyone in a bubble, two for a person
  (`BotBrain._map_mate_in_bubble`); only from close by while you're running off, or it'd be left behind too.
- **Warps land on ground with room** (`BotBrain._by`): never inside a wall (it could stick there for ten seconds), over a pit
  or on spikes. No bot picks a spot on a geyser, a fan, a mushroom, a belt or a bounce block to stand on (`BotRun.stays`).
  And one that ran on past its landing in 3D goes on from there, not over the same gap for ever (`BotWalk._advance`).
- **One achievements screen** (`scripts/ui/awards.gd`, `awards_view.gd`): Goals, Achievements, Collection and Faith. The Faith
  tab is The Book's: a verse, good deeds and sins, the Armor of God, the fruit of the Spirit and the scrolls, each readable again, with
  the translation's credit. What isn't found yet is a dark shape with a hint. The Book itself is gone; The Good News stays in
  the pause menu.
- **Menus in a split screen keep to their own part** (`OwnMenus.area_of`, `MenuPanel`'s top lines fold): the shop was up to
  1.4 times as wide as a fifth of the screen, and the first player's made room for a minimap that wasn't in their part.
- `tests/bots_look.tscn` draws all of these for a look in a browser (`python tools/web_bench.py --scene=res://tests/bots_look.tscn`).

## v149 notes

The first of three bot updates: finding their way, keeping you company, and who they go with.

- **Bots know the way** (`BotNav` and `BotRun` in a level, `MapNav` and `BotWalk` on an island and in 3D levels). A bot
  tries each jump out in its head first, with the player's own sums (`BotRun.fly`): the smallest one that gets it onto
  the next ledge and clear of the spikes, the saws and people's heads; single or double, up the side of a wall, off an
  enemy's back, across a wide gap with a run-up, or onto a moving platform where it'll be by then. The sums know what
  it's riding, its power-ups, and that the third quick jump in a row is the high one with no other after it
  (`BotRun.body`). In the air it looks again every few ticks and mends it: steer, its other jump, a kick off the wall.
  In 3D the ways between every two cells
  (walk, drop, hop, double jump, ride) are worked out a few cells a tick from the players outwards, and it picks up ways
  it sees people take. Warping to you is for when there's really no way.
- **A place of its own by you** (`_pick_spot`): a free bit of ground round you, clear of everyone else's, never in a goal,
  on a platform that falls or by something that hurts. It stays there till you've gone a few steps, notices a moment later
  (a 9 hardly, a 1 most of a second), eases its stick in and out, and looks about while it stands. Bots share out the
  people there are, walk round each other and wait their turn at a jump.
- **Who it goes with** is yours to say (**Follows** on the Bots page; `Player.bot_follow`, kept in `bot_traits` from bit
  16): whoever manages it, one player you pick, whoever's nearest, or nobody. Also a **Free roaming** toggle: it pokes
  about near you instead of standing by you.
- **It's the people who finish a 3D level**: a bot that lands on the goal doesn't end it for you (`BotBrain.leaves_goal`).
- Calm bots think every other tick: five of them take 0.9 ms a tick in a level and 0.9 in 3D.
- `tests/bot_follow.tscn` measures it: someone runs a level or an island start to finish, stopping now and then, with five
  bots (skill 5) along. v148 to v149, on 18 levels from the side, 6 in 3D and 6 islands:

  | | from the side | 3D levels | islands |
  |---|---|---|---|
  | near you while you stand | 84% to 93% | 34% to 97% | 10% to 92% |
  | far behind | 4.0% to 3.6% | 28% to 7% | 57% to 4% |
  | bunched up while you stand | 25% to 6% | 5% to 1% | 1% to 3% |
  | with you at the end, never having warped | 53% to 59% | 27% to 47% | 7% to 70% |
  | knocked out (a bot, a minute) | 2.6 to 0.9 | 1.8 to 0.4 | 0 to 0.1 |

## v148 notes

- **Seeds are limited, and add up** (`scripts/game/seeds.gd`, `tools/spread_seeds.py`): 6 to 12 in a level, 20 to 30 on an
  island, spread out (on the islands never closer than 12 squares), each one there once. Every island's shop sells only its
  own pets, and their prices add up to exactly the seeds on it and in its levels: find them all and you can buy them all,
  with none left over (`sim_test` checks the sums). Counters read "7/9". A bought pet joins everyone playing; someone who
  joins later gets the ones already paid for. The hunt starts fresh; every pet and sprout you have stays yours.
- **Pets, enemies and mounts are one mesh each** (`BossModel.one_mesh`): a joint for each part that moves, the colours and
  patterns in the mesh's own data, so a model is three draws in a view instead of about thirty-three. Small round parts are
  made of fewer triangles. 8 players with 32 pets, a browser: World 1 with 8 views 19,586 draws to 5,307 (graphics 13.1 ms
  to 8.6), a 3D level 23,664 to 5,774 (16.3 ms to 8.1). Props, chests and icons keep their pieces (others repaint them).
- **The pets' own code** (`MapFollowers`): spacing them apart is one sweep along x, the ground under one is kept while it
  stands, and one on its spot only breathes (`Sprout.stand`): 32 pets stood about, 8.2 ms a frame to 2.3 (on a PC). With the
  meshes, one view of World 1 in a browser: 36 ms of script and engine a frame to 18.
- **Pets don't jostle**: one that can't get to its spot waits where it is till its leader moves (`GIVE_UP`).

## v147 notes

Lighter frames (nothing plays differently; measured with `tests/perf_probe.tscn -- --dressed --direct`, 8 players):

- **The HUD's shimmering icons** (`hud_glint.gd`) look up what they are once, lay a label out only when its slot moves,
  and leave a cross-fade alone while it's holding. Per-frame scripts in the 2D levels: 0.59-0.71 ms down to 0.41-0.43 ms.
- **Name tags** compare a number, not a text built for every player every frame.
- **Trails**, a party game's **disaster layer** and **hub doors** redraw only with something to show, or on screen.
- **Island coins** over 40 units from the camera turn every 4th frame (not in splitscreen): half the cost of turning them.
- **Island pickups** (seeds, hearts...) with nobody in the squares round them are skipped (`MapThings._hot`).
- **Moving in 3D** (`MapCollide.move`) looks up only the boxes on the way, and everything round about only when someone
  starts inside something. Checked against the old sums over 550,000 moves on 5 islands, 4 levels and 2 party games:
  the same to the last bit, 16-33% quicker.
- **Models out of view** (enemies, props, pets) keep their clock but aren't posed (`BossModel.unseen`, `MapSplit.unseen`),
  and ones too far off for a model take turns being looked at. In a browser, 8 players on World 1: the island's own frame
  code 0.75-0.99 ms down to 0.53 ms, its tick 6.0-6.1 ms down to 4.8 ms.
- `perf_probe --direct` times an island's things kind by kind, and no longer counts the map's own script twice.

## v146 notes

- **A new end screen.** Clearing a level brings up a card with your crowns, a picture for everything you collected, what's new, everyone in order with their own face, and a verse. Party games, speedruns and Game Over match.
- **3D levels end in 3D.** The results come up over the level while everyone cheers, instead of jumping to an empty 2D one first.
- **Seeds are money now.** Acorns, pinecones, pumpkin pips and the rest go straight into your purse like coins: a little message with how many you have, no stopping to hold one up, in 2D and 3D. Every kind has its own pickup sound.
- **Seeds come back.** They're there again every time you play a level or return to an island, so you can collect as many as you like. Every place has a different number of them: 3 to 14 in a level, 12 to 24 on an island. All the seeds you'd already found are still yours. Every 25 seeds hatch a rare sprout.
- **3D levels match the islands**: the level's name is on top in the corner, with the sprouts and green coins under it. 2D levels are unchanged.
- **The Twin Berry works in 3D now.** On the islands and in 3D levels it makes real copies of you: they run, jump, spin, fight and collect with you, a hit pops one, and if you'd be knocked out a copy takes your place. They come along into levels and back out.
- **3D levels pay the right seeds**: theirs used to count as World 1's acorns on every island. The ones you've found in them move to the right island.
- **Smoother 2D levels:** hills, fans, lava, spikes, spiders and portals are only redrawn when something about them changes.

## v145 notes

- **A new island in the middle of the sea: the Pet Sanctuary.** Every pet you've ever met lives there, in eight habitats. Walk up to one, look at it and hold Grab till the ring fills: cuddle it, play fetch, give it a treat, bring it along or make it your buddy. It's always open: pick it on the map, or take the new pipe on World 1's beach.
- **The Pet Box** in the plaza: choose who comes with you, send everyone home, or ring the bell and call all the pets to the plaza.
- **Three new growth stages:** Crystal (level 65), Starry (80) and Heavenly (100), each with its own coat and something round it, in 2D and 3D.
- **26 pet powers,** stronger every stage. The first six are Coin Pull, Swift Swim, Super Sniffer, Lucky Charm, Wise Friend and Brave Heart. The other twenty: Sky Coins, Jackpot, Share the Love, Treasure Hunter, Spring Paws, Zoomies, Feather Fall, Cloud Step, Rolling Star, Sticky Paws, Bounty Hunter, Boing Boots, Big Boom, Whirlwind, Mighty Throw, Guardian Bubble, Comeback Kid, Star Glow, Star Student and Snack Finder. Each pet's card says what its power does. Golden and later buddies lend you more powers from your line, and a mix of powers helps your buddy learn faster.
- **Buried treasure:** pets with a good nose lead you with a trail of sparkles. Crouch on the spot to dig it up. There's new treasure every day, in the levels and on the islands.
- Seven new achievements.
- **20 new pets, wild ones.** Up to two a day visit each home of the Pet Sanctuary that was short of pets: snow, sky, farm, sea and garden. They're shy until you bring a treat; then they're yours for good. Snowball the polar bear, Flutter the butterfly, Pegs the pegasus and 17 more.
- **20 new trails** (doves, shining crosses, aurora, magma, jellyfish, paper planes...), **10 new hats** (taco, shark, cactus, rainbow cloud...) and **10 new outfits** (Samurai Armor, Phoenix Plumage, Merfolk, Psalm Singer...), from the shop and crystal chests.
- **Search your inventory.** Type a bit of a name and everything that matches is there to put on. Press F, tap the search bar, or go up from the top row. On a controller you type on on-screen keys, then go up to what it found.
- **Swap teams from the inventory.** The small inventory has a Team row with your team's shield, and the Looks tab has a team button. The big picture of you wears a border in your team's colour.
- **Cleaner menus.** No more tinted box behind them: every menu is a clear, solid card in the middle of its part of the screen. Key hints get out of the way while the shop's open.
- **Pets have nameplates** with their name, stage and level, fading in as you walk up, and the pet menus are all pictures and colours. Growing up looks the same in the sanctuary and in the inventory.
- **Long chats come a page at a time,** instead of one huge bubble.
- **The top right corner has two rows now**, like the left: the team's coins, crowns and seeds on top, and the fruit, armor and scrolls under them, in 2D and on the islands. On the left of a level, the sprouts and green coins are on top, with the name and clock under them.
- The coin in the inventory is bigger and turns gold, silver and bronze in step with the ones on the player cards.
- **Verse scrolls are everywhere now.** Every island hides six (it was three), and every level hides two. Whoever finds one holds it up and its Bible verse is read out, and it's kept in the Book. A new scroll counter at the top right shows how many you've found on the island or in the level you're on.
- **A fruit and armor counter** sits next to the scrolls: how many of the nine fruit of the Spirit and six pieces of the Armor of God you've found, all together. World 1's two fruit are out where you can find them now, too.
- Green coins and green crowns share one tab in the Achievements menu, world by world.
- **Smoother on PC:** the game keeps to your screen's own speed instead of running a little ahead of it and dropping frames.
- **Smoother in the browser:** the first burst of sparkles in a level no longer makes it pause.
- **The shop's list stays a list.** Scrolling through the power-ups no longer leaves only the one you're on.
- Clicking in a menu (Cuddle, say) no longer makes you spin.
- **Online:** a new friend joining you on World 1 no longer drops out of step with you because the opening played for them and not for you.

## Lighter ticks (v155)

Nothing plays differently: 15 recorded games (8, 12 and 24 players, levels and islands, PvP) hash the same before and
after. With 8 players, level ticks are 10-13% cheaper and island frames 13-17% (headless). In a browser slowed down 4x,
v154 against v155 in turn: a 2D level 78 -> 65 ms a frame (4 runs each), a 3D level 79 -> 71 (2 each). Single runs of
that bench differ by 20% and more: only ever compare builds run alternately, several times.

- `Level`: each character's place in the tile sets is looked up once (`tile_set_of`); `World` builds the lists of what's
  awake once a tick (`_awake`, `_early`, `_shells`) for every loop that needs them. Coins only look for a magnet when
  someone has one (`World.pulls`).
- Islands: the throw preview looks its boxes up 8 steps at a time and skips the test above all of them; the minimap moves
  a whole path at once; `MapNav._link` reads its grid straight.
- The full map's pictures are baked with the islands (`tools/bake_islands.gd -- --pictures`, run by every export).
- `Bindings.get_binds` keeps each pad's list (`_pads`): anything that writes `_custom` must clear it.
- HUD glints and `UiCache` look less often while nothing changes.

## Input delay (v156)

- **Measuring**: `tests/input_lag.tscn`, from a key going down to the player being drawn most of a tick further. Headless as
  it is; in a browser, `python tools/web_bench.py --scene=res://tests/input_lag.tscn`, serve `dist/web_bench`, then
  `node tools/input_lag.js 1 - URL` presses real keys (`--nophase` in the page's args: without the fix). The screen and the
  graphics driver come on top.
- **Phase** (`Net.phase_tick`): frames are drawn between two ticks, so a tick that fell just before a frame's time was only
  seen a whole frame later. On screens whose frames keep step with the ticks the tick rate is nudged by 1 Hz for a
  moment (each tick is still exactly 1/60 s: the online tempo's own way) till ticks fall where they're seen at once. Browser
  at 60 frames a second: 32 -> 10 ms in a 2D level, 27 -> 10 in a 3D one. Nothing to gain on a computer too slow for 60.
  Off with no screen, so tests keep their own timing.
- **Quick taps** (`InputHub._tapped`): a key, mouse or pad button down and up again between two ticks counts for one tick;
  it used to be missed.

## Player-bar compass, calling for a throw (v157)
- **The compass** is on the player's own card in one view too (`WorldMap._card_compasses`: one, on this machine's first
  player's; splitscreen: one each). Nothing is along the top middle any more. `Hud.set_compass_room` keeps whatever goes over the cards clear of it.
- **Notices** hang from the very top edge, between the corner plates, their words wrapped to that gap (`Hud._toast_wide`).
- **One set of notices**: what chests, power-ups, goals and locked places say in 3D (a second box at the bottom before), and
  the achievement cards (the bottom right corner before), are in with them (`Hud.flash`, `Hud.award`).
- **Holding Grab with free hands calls for a throw**, nothing else: bots don't lift you for it. A friend, a rock, a pot or a
  barrel thrown by someone facing you locks on to you (`Stacking.pass_target`, `Aim2D.calls`, `MapCarry._caller`) and you
  catch it (`Prop._caught`, `MapCarry._catch`). A whole tower isn't a pass.
- **Middle click** opens the bot commands (as B); V the power-ups.
- **Stacks of bots get out of the water**: the bottom one swims up, over to a bank it can get up and out (`BotRun.ashore` in the
  levels, `BotWalk.ashore` in 3D). Whoever rides it steers; left alone for about 0.7 s, they are brought ashore.

## The browser build has its own engine (v158)

- Godot's ready-made web engine is built to be small. Ours is the same version and source built for speed
  (`tools/engine/web_speed_4.7.2.zip`, made by `tools/engine/build_web.sh`; both "Web" presets use it through `custom_template/release`).
- Measured with the two taking turns on a slowed-down browser: frames about 9% shorter in 2D levels, 3-4% in 3D; 2.6 MB more to download.
- Another Godot version needs a new one made, or that setting put back to empty.
