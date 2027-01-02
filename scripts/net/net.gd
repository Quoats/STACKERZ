extends Node

## Autoload "Net": ENet host/join, the shared lobby roster, and online rounds.
##
## The lobby roster lives here, so it survives scene changes and local and online
## play share one code path: offline, this machine is simply a host with no guests.
## The host decides every roster change (join, color, ready, level, start) and
## every scene change; guests send their devices' presses and show what comes back.
## A round is one world map visit or one stage, online the same as locally: the
## lobby's Start opens the chosen level's world map, a level picked there is the
## next round, and clearing it goes back to the map. Lockstep keeps every machine's
## simulation identical. Each round the host also sends its progress (what's
## unlocked, map coins and blocks taken, item house use, power-ups waiting) and
## every level / map file the round reads, so guests play exactly the host's game.
##
## Two ways online, the same game on top: DIRECT (ENet: a LAN, or an address and an open
## port; the download only, lowest latency) and RELAY (a room code through the site's relay,
## RelayPeer: the browser build and the download play together, no ports). Over the relay a
## machine's lockstep frames go straight to every other machine in one send instead of up
## to the host and back down (_send_frames).
##
## Everything goes over one reliable, ordered channel. Lockstep.drop() relies on that ordering.

signal changed                       # connection status or lobby roster changed
signal desync_detected(tick: int)
signal editor_message(from: int, msg: Dictionary)   # shared editing (EditorShare): someone else's change

enum Mode { OFFLINE, HOSTING, CONNECTING, JOINED }
enum { JOIN, READY, BACK, COLOR, LEVEL, START, HAT, MODE, TEAM, LEAVE }   # lobby actions (HAT: arg = Hats index, -1 none;
                                                             # MODE: P1 steps campaign -> each Battle arena)

const PROTOCOL := 12
const DEFAULT_PORT := 7777
const MAX_GUESTS := 23
const WORLD_SCENE := "res://scenes/world.tscn"
const MAP_SCENE := "res://scenes/map.tscn"
## Tests set this to start rounds straight in the level instead of on the world map.
var skip_map := false
var _continued := false  # the lobby has picked up where the last session left off
const LOBBY_SCENE := "res://scenes/lobby.tscn"
const GOODBYE_MSEC := 2000           # longest leave() waits for its last packets to be acknowledged
const PING_EVERY := 0.5              # seconds between the host's pings to each guest
const PING_KEEP := 8                 # round trips remembered per guest (the worst one counts)

var mode := Mode.OFFLINE
## Lobby roster in slot order: {peer: int, device: int, color: int, ready: bool, hat: int,
## look: Dictionary (their own look, at a colour index past the presets; absent for a preset),
## name: String (their nametag; "" or absent: "P1")}
var lobby: Array[Dictionary] = []
var in_round := false
## The running online round, or null (always null in local play).
var lockstep: Lockstep = null
var desyncs := 0
## Tests: func(device: int, tick: int) -> Vector3 used instead of real devices.
var device_reader := Callable()
## The running World or WorldMap, online: func(device: int) -> Vector3, a bot's input for the next frame.
## Only the host thinks for the bots (they're its players), and sends what they do like anyone's presses.
var bot_reader := Callable()
## Roster changes mid-round (someone drops in or out, a bot joins or changes): the host picks the tick
## and tells everyone, and every machine makes the change at the start of that tick (events_at).
const EVENT_MARGIN := 8          # ticks past the last frame the host has made: everyone hears in time
const EVENT_OPS := ["join", "leave", "bot_add", "bot_dup", "bot_remove", "bot_set", "bot_team", "bot_name", "bot_things", "bot_preset", "travel"]
var _events: Dictionary = {}     # tick -> [event]
## > 0: every round uses this input delay in ticks, not one picked from the ping (tests, --delay=N).
var delay_override := 0
## Hosting asks the router to forward the port (UPnP), so friends can join over the
## internet. Off when headless (the tests) or with --no-upnp.
var upnp_enabled := DisplayServer.get_name() != "headless"
## What the router said: the address friends use over the internet, or why there isn't one.
var internet_note := ""

enum Transport { DIRECT, RELAY }
var transport := Transport.DIRECT
## --relay=URL (and tests): this relay instead of the site's.
var relay_url := ""
## Over the relay: the room's code (hosting: "" until the relay hands it out).
var room_code := ""
## The web build: what the site says is the newest version, when this page is older ("" if it isn't).
var update_note := ""
## Machines whose browser tab is in the background (a browser stops a hidden tab, so everyone waits).
var away: Dictionary = {}            # peer -> true
const PLATFORMS := ["pc", "web", "phone"]
const PLATFORM_NAMES := {"pc": "PC", "web": "Browser", "phone": "Phone"}
const RAW_FRAMES := 1                # RelayPeer raw packet: [1][round u32][tick u32][bundle]
const RAW_CORRECTION := 2            # ...and [2][round u32][tick u32][apply at u32][the host's World.correction_values()]
## Every this many ticks the host sends where every body is (World.correction_values) and every machine
## puts tiny differences right on the same tick: see correction_for().
const CORR_EVERY := 10
## The simulation's rate. Always this: the tempo (pace()) changes how often a tick comes in real time,
## never the length of one (the physics step stays exactly 1 / TICK_HZ). Simulation code reads this,
## not Engine.physics_ticks_per_second.
const TICK_HZ := 60

var _round := 0
var _slot_peer: Dictionary = {}      # slot -> peer, for the running round
var _host_unlocked := 1
var _address := ""
var _note := ""                      # last error / goodbye, shown while offline
var _up_jumps := true                # false on the world map: W / Up walk forward there
var _goodbyes: Array[Dictionary] = []  # connections leave() is closing: {peer, links, hosting, until}
var _pings: Dictionary = {}          # host: guest peer -> its recent round trips in ms
var _ping_timer: Timer
var _upnp_thread: Thread             # asking the router for a port (it takes a second or two)
var _upnp: UPNP                      # the router that forwards _upnp_port for us, or null
var _upnp_port := 0
var _plats: Dictionary = {}          # host: peer -> "pc" | "web" | "phone"
var _my_ping := 0                    # guest: the host's last measure of our round trip
var _early: Dictionary = {}          # round -> [[from, tick, bundle]]: frames that beat the round's start here
var _corr_host: Dictionary = {}      # guest: tick to apply it on -> [the tick it's from, the host's correction values]
var _corr_mine: Dictionary = {}      # tick -> this machine's own values for that tick
var _tab_hidden := false
var _js_visibility: JavaScriptObject  # (kept: the browser calls it when the tab hides or shows)


func _ready() -> void:
	HitchLog.mark("net starts")
	process_mode = Node.PROCESS_MODE_ALWAYS  # goodbyes go on while a stage is paused
	set_process(false)
	multiplayer.peer_connected.connect(func(id: int) -> void:
		_patient(id)
		changed.emit())
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: leave("Could not connect to %s" % _address))
	multiplayer.server_disconnected.connect(func() -> void: leave("Lost connection to the host"))
	_ping_timer = Timer.new()
	_ping_timer.wait_time = PING_EVERY
	_ping_timer.timeout.connect(_ping_all)
	add_child(_ping_timer)
	_parse_args.call_deferred()
	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		_js_visibility = JavaScriptBridge.create_callback(func(_args: Array) -> void:
			_set_tab_hidden(str(JavaScriptBridge.eval("document.visibilityState", true)) != "visible"))
		JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _js_visibility)
		_check_web_version.call_deferred()


## `godot --path rebuild -- --host[=PORT]` or `-- --join=IP[:PORT]`, and `--delay=TICKS`.
## Over the relay: `--host-online`, `--join-code=CODE`, `--relay=URL`. The browser build
## joins from its address too: quoats.github.io/STACKERZ/?join=CODE (an invite link).
func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var q := str(JavaScriptBridge.eval("location.search", true))
		for part in q.trim_prefix("?").split("&", false):
			var kv := part.split("=")
			if kv.size() == 2 and kv[0] in ["join", "relay"]:
				args.append("--%s=%s" % ["join-code" if kv[0] == "join" else "relay", kv[1].uri_decode()])
	for arg in args:
		if arg.begins_with("--relay="):
			relay_url = arg.get_slice("=", 1)
	for arg in args:
		if arg == "--host-online":
			host_online()
		elif arg.begins_with("--join-code="):
			join_code(arg.get_slice("=", 1))
		elif arg.begins_with("--delay="):
			delay_override = int(arg.get_slice("=", 1))
		elif arg == "--no-upnp":
			upnp_enabled = false
		elif arg == "--tempo-shake":
			tempo_shake = true
		elif arg == "--host":
			host(DEFAULT_PORT)
		elif arg.begins_with("--host="):
			host(int(arg.get_slice("=", 1)))
		elif arg.begins_with("--join="):
			var addr := arg.get_slice("=", 1)
			join(addr.get_slice(":", 0), int(addr.get_slice(":", 1)) if ":" in addr else DEFAULT_PORT)


# ============================================================================
# Connection
# ============================================================================

func host(port: int) -> Error:
	leave()
	_end_goodbyes(true)  # a server still saying goodbye holds the port
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_GUESTS)
	if err != OK:
		_note = "Could not host on port %d (%s)" % [port, error_string(err)]
		changed.emit()
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.server_relay = false   # guests only ever talk to the host
	mode = Mode.HOSTING
	transport = Transport.DIRECT
	room_code = ""
	_address = str(port)
	_pings.clear()
	_ping_timer.start()
	_open_router_port(port)
	changed.emit()
	return OK


## Host a room on the site's relay: friends join with its code, from a browser or the download.
func host_online() -> Error:
	leave()
	var peer := RelayPeer.hosting(_relay_info(), relay_url)
	peer.room_ready.connect(func(code: String) -> void:
		if multiplayer.multiplayer_peer == peer:
			room_code = code
			_address = code
			print("Net: online room %s (%s)" % [code, peer.url])
			changed.emit())
	_use_relay(peer)
	mode = Mode.HOSTING
	room_code = ""
	_address = ""
	_pings.clear()
	_ping_timer.start()
	changed.emit()
	return OK


## Join a room on the site's relay by its code.
func join_code(code: String) -> Error:
	leave()
	code = code.strip_edges().to_upper()
	var peer := RelayPeer.joining(code, _relay_info(), relay_url)
	_use_relay(peer)
	mode = Mode.CONNECTING
	room_code = code
	_address = code
	changed.emit()
	return OK


func _use_relay(peer: RelayPeer) -> void:
	peer.raw.connect(_on_raw)
	peer.lost.connect(func() -> void: _relay_lost.call_deferred(peer))
	multiplayer.multiplayer_peer = peer
	multiplayer.server_relay = false
	transport = Transport.RELAY


func _relay_info() -> Dictionary:
	return {build = BuildInfo.ID, version = BuildInfo.VERSION, proto = PROTOCOL, plat = my_platform()}


## The relay connection ended. (Deferred: never swap the peer from inside its own poll.)
func _relay_lost(peer: RelayPeer) -> void:
	if multiplayer.multiplayer_peer != peer or mode == Mode.OFFLINE:
		return
	if mode == Mode.CONNECTING:
		leave(_relay_refusal(peer))
	else:
		leave("Lost the connection to the online server" if mode == Mode.HOSTING else "Lost connection to the host")


## Why the relay didn't let us in, in words.
func _relay_refusal(peer: RelayPeer) -> String:
	match peer.refusal:
		"no room":
			return "No game with the code %s - check the code (the host's lobby shows it)" % room_code
		"version":
			var fix := "refresh this page to update" if OS.has_feature("web") else "get the newest download at quoats.xyz/game"
			return "That game is on %s and you're on %s - everyone needs the same version: %s" % [
				peer.host_version if peer.host_version != "" else "another version", BuildInfo.VERSION, fix]
		"full":
			return "That game is full"
		"busy", "slow down":
			return "The online server is busy - try again in a minute"
		"":
			return "Couldn't reach the online server - check your internet connection (or the server may be down)"
	return "Couldn't join %s - try again" % room_code


## The connection is up (hosting over the relay, it isn't until the room code comes back).
func _reachable() -> bool:
	return multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## "pc" (the download), "web" (a browser on a computer) or "phone" (a browser on a phone or tablet).
func my_platform() -> String:
	if not OS.has_feature("web"):
		return "pc"
	return "phone" if Session.phone_web() else "web"


## A lobby entry's machine: "pc", "web" or "phone".
func platform_of(e: Dictionary) -> String:
	if e.has("plat"):
		return str(e.plat)
	return my_platform() if int(e.get("peer", 1)) == my_peer() else "pc"


## Any machine in this game is a browser (theirs stall more, and send in bursts).
func browser_in_game() -> bool:
	if my_platform() != "pc":
		return true
	for p in _plats.values():
		if p != "pc":
			return true
	return false


func join(address: String, port: int) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		_note = "Could not connect to %s:%d (%s)" % [address, port, error_string(err)]
		changed.emit()
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CONNECTING
	transport = Transport.DIRECT
	room_code = ""
	_address = "%s:%d" % [address, port]
	changed.emit()
	return OK


## Go back to local play, keeping this machine's players in the lobby.
func leave(reason := "") -> void:
	if mode == Mode.OFFLINE:
		return
	var me := my_peer()
	_say_goodbye(multiplayer.multiplayer_peer)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	room_code = ""
	_ping_timer.stop()
	_pings.clear()
	_plats.clear()
	away.clear()
	_early.clear()
	_my_ping = 0
	_close_router_port()
	Session.host_stats = null  # our own progress and files again
	if Goals.borrowed:
		Goals.load_save()
	if Achievements.borrowed:
		Achievements.reload()  # (and our own achievements)
	Session.host_rules = null
	Session.round_rules = null
	Session.restore_own_economy()
	Session.restore_own_greens()
	Session.restore_own_seeds()
	Session.use_host_remixes(null)
	Session.restore_own_faith()
	Content.reset()
	Session.round_level = ""
	_note = reason
	_tempo_reset()
	if reason != "":
		print("Net: offline: ", reason)
	var mine: Array[Dictionary] = []
	for e in lobby:
		if e.peer == me:  # (all of it kept - a bot's skill, traits, warp, owners, team - only now this machine's own)
			var kept: Dictionary = e.duplicate(true)
			kept.peer = 1
			kept.ready = false
			mine.append(kept)
	lobby = mine
	if in_round:
		Session.roster.clear()
		_goto_lobby()
	changed.emit()


## True while a connection left by leave() is still delivering its last packets.
func is_closing() -> bool:
	return not _goodbyes.is_empty()


## ENetMultiplayerPeer.close() disconnects on the spot: packets still queued here
## are dropped, and the other machine throws away those it has received but not yet
## handed over, so the last RPCs sent before leaving can vanish. Instead, ENet
## disconnects once everything sent is acknowledged, and the old connection is
## serviced until then. What it still receives is ignored: we're offline already.
## Over the relay the same: what's queued goes out, then the socket closes.
func _say_goodbye(any: MultiplayerPeer) -> void:
	if any == null or any is OfflineMultiplayerPeer:
		return
	if any.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		any.close()  # still connecting, or already gone
		return
	if any is RelayPeer:
		(any as RelayPeer).goodbye()
		_goodbyes.append({peer = any, links = [], hosting = mode == Mode.HOSTING,
			until = Time.get_ticks_msec() + GOODBYE_MSEC})
		set_process(true)
		return
	var peer := any as ENetMultiplayerPeer
	peer.refuse_new_connections = true
	var links: Array[ENetPacketPeer] = []
	for link in peer.host.get_peers():
		if link.get_state() == ENetPacketPeer.STATE_CONNECTED:
			link.peer_disconnect_later()
			links.append(link)
	_goodbyes.append({peer = peer, links = links, hosting = mode == Mode.HOSTING,
		until = Time.get_ticks_msec() + GOODBYE_MSEC})
	set_process(true)


## Send what's queued now, not at the next network poll. Godot sends ENet's packets only when it polls,
## once a frame: an RPC sent just before this machine builds a stage (seconds, blocking) sat here all
## that while, and the other end - hearing nothing - timed the link out (net_soak's map world_1 drop).
func flush_now() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer and (peer as ENetMultiplayerPeer).host != null:
		(peer as ENetMultiplayerPeer).host.flush()
	elif peer is RelayPeer:
		(peer as RelayPeer).flush_now()


## A link mustn't drop just because the other machine is busy a few seconds (building a stage, a phone
## pausing a background tab): ENet's own limit (5 s with nothing back) is raised to ENET_TIMEOUT_MIN.
const ENET_TIMEOUT_MIN := 20000
const ENET_TIMEOUT_MAX := 45000


func _patient(id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var link := enet.get_peer(id)
	if link != null:
		link.set_timeout(0, ENET_TIMEOUT_MIN, ENET_TIMEOUT_MAX)


func _process(_delta: float) -> void:
	for g in _goodbyes.duplicate():
		if g.peer is RelayPeer:
			if (g.peer as RelayPeer).goodbye_done() or Time.get_ticks_msec() > g.until:
				g.peer.close()
				_goodbyes.erase(g)
			continue
		var peer: ENetMultiplayerPeer = g.peer
		if peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			peer.poll()
			while peer.get_available_packet_count() > 0:
				peer.get_packet()
		var done: bool = g.links.all(func(l: ENetPacketPeer) -> bool:
			return l.get_state() == ENetPacketPeer.STATE_DISCONNECTED)
		if done or Time.get_ticks_msec() > g.until:
			peer.close()
			_goodbyes.erase(g)
	set_process(not _goodbyes.is_empty())


## Close goodbyes now (only a server's when `hosting_only`).
func _end_goodbyes(hosting_only := false) -> void:
	for g in _goodbyes.duplicate():
		if g.hosting or not hosting_only:
			g.peer.close()
			_goodbyes.erase(g)
	set_process(not _goodbyes.is_empty())


# --- The router port (UPnP), so friends can join over the internet ---

func _open_router_port(port: int) -> void:
	internet_note = ""
	if not upnp_enabled or _upnp_thread != null:
		return
	internet_note = "asking the router to open port %d..." % port
	_upnp_thread = Thread.new()
	_upnp_thread.start(_upnp_open.bind(port))


## (On _upnp_thread.) Find the router, have it forward `port` to us and ask it for
## our internet address. Returns [the UPNP holding the mapping or null, port, note].
func _upnp_open(port: int) -> Array:
	var u := UPNP.new()
	var out := [null, port, "the router didn't open UDP port %d: forward it by hand, or use a LAN VPN (see README)" % port]
	if u.discover(2000, 2) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway() \
			and u.add_port_mapping(port, port, "STACKERZ", "UDP") == UPNP.UPNP_RESULT_SUCCESS:
		var ip := u.query_external_address()
		out = [u, port, "internet: friends join %s port %d" % [ip, port]]
		if _shared_address(ip):
			out[2] = "the internet address %s is shared (CGNAT), friends can't reach it: use a LAN VPN (see README)" % ip
	_finish_upnp.call_deferred()
	return out


func _finish_upnp() -> void:
	if _upnp_thread == null:
		return
	var r: Array = _upnp_thread.wait_to_finish()
	_upnp_thread = null
	_upnp = r[0]
	_upnp_port = r[1]
	if mode != Mode.HOSTING or _address != str(_upnp_port):
		_close_router_port()  # stopped hosting meanwhile
		return
	internet_note = r[2]
	changed.emit()


func _close_router_port() -> void:
	internet_note = ""
	if _upnp != null:
		_upnp.delete_port_mapping(_upnp_port, "UDP")
		_upnp = null


## A private or carrier-grade NAT (100.64.0.0/10) address: not reachable from the internet.
static func _shared_address(ip: String) -> bool:
	var n := Array(ip.split(".")).map(func(s: String) -> int: return int(s))
	if n.size() != 4:
		return true  # (the router didn't say)
	return n[0] == 10 or (n[0] == 100 and n[1] >= 64 and n[1] < 128) or (n[0] == 172 and n[1] >= 16 and n[1] < 32) \
		or (n[0] == 192 and n[1] == 168)


func _exit_tree() -> void:
	_finish_upnp()  # (waits for a router still being asked)
	_close_router_port()


func is_online() -> bool:
	return mode != Mode.OFFLINE


## This machine's id in lobby entries (1 when hosting or offline).
func my_peer() -> int:
	return multiplayer.get_unique_id() if mode == Mode.JOINED else 1


## Is this player (a slot in Session.roster) on this machine? Always, in local play.
func slot_is_mine(slot: int) -> bool:
	if lockstep == null:
		return true
	for e in Session.roster:
		if int(e.get("slot", -1)) == slot:
			return int(e.get("peer", 1)) == my_peer()
	return false


## A bot's device is the host's, whoever asks about it (anyone may manage a bot they answer to).
func _owner_of(peer: int, device: int) -> int:
	return 1 if BotBrain.is_bot(device) else peer


func status_text() -> String:
	match mode:
		Mode.HOSTING:
			var peers := multiplayer.get_peers()
			var text := "Hosting on port %s - %d guest%s connected" % [_address, peers.size(), "" if peers.size() == 1 else "s"]
			if transport == Transport.RELAY:
				if room_code == "":
					return "Getting a room code from the online server..."
				text = "Room code %s - %d guest%s connected" % [room_code, peers.size(), "" if peers.size() == 1 else "s"]
			if not peers.is_empty():
				text += " (ping %s ms)" % ", ".join(Array(peers).map(func(id: int) -> String: return str(ping_ms(id))))
			return text
		Mode.CONNECTING:
			if transport == Transport.RELAY:
				return "Joining room %s..." % room_code
			return "Connecting to %s..." % _address
		Mode.JOINED:
			if transport == Transport.RELAY:
				return "In room %s (ping %d ms)" % [room_code, _my_ping] if _my_ping > 0 else "In room %s" % room_code
			var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
			var link := enet.get_peer(1) if enet != null else null
			if link != null:
				return "Joined %s (ping %d ms)" % [_address, int(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))]
			return "Joined %s" % _address
	return _note


func _on_connected() -> void:
	mode = Mode.JOINED
	Content.reset()
	Session.round_level = ""
	Content.use_remote = true  # from now on we play the files the host sends
	# Bring the players already joined on this machine along.
	var mine := []
	for e in lobby:
		mine.append([e.device, e.color, e.get("look", {}), str(e.get("name", ""))])
	lobby.clear()
	_hello.rpc_id(1, PROTOCOL, BuildInfo.ID, BuildInfo.VERSION, mine, my_platform())
	changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _hello(protocol: int, build: String, version: String, players: Array, plat := "pc") -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server():
		return
	_plats[id] = plat if plat in PLATFORMS else "pc"
	if protocol != PROTOCOL or build != BuildInfo.ID:
		_kick(id, "Different game versions (host %s, you %s): everyone needs the same STACKERZ build"
			% [version_name(BuildInfo.VERSION, BuildInfo.ID), version_name(version, build)])
		return
	if in_round:
		_kick(id, "A game is in progress - try again from the lobby")
		return
	for p: Variant in players.slice(0, Session.MAX_PLAYERS):
		if not p is Array or p.size() < 2 or not p[0] is int or not p[1] is int or BotBrain.is_bot(p[0]):
			continue
		if lobby.size() < Session.MAX_PLAYERS and slot_of(id, int(p[0])) < 0:
			_add_player(id, int(p[0]), int(p[1]), p[2] if p.size() > 2 and p[2] is Dictionary else {},
				str(p[3]) if p.size() > 3 else "")
	_sync_lobby()


static func version_name(version: String, build: String) -> String:
	return version if build == version else "%s (%s)" % [version, build.left(8)]


func _kick(id: int, reason: String) -> void:
	_kicked.rpc_id(id, reason)
	# The guest leaves on its own; this is the backstop if it doesn't.
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if mode == Mode.HOSTING and multiplayer.get_peers().has(id):
			multiplayer.multiplayer_peer.disconnect_peer(id))


@rpc("authority", "call_remote", "reliable")
func _kicked(reason: String) -> void:
	leave(reason)


func _on_peer_disconnected(id: int) -> void:
	if mode == Mode.HOSTING:
		_check_go.call_deferred()  # (nobody waits to start for a machine that's gone)
	if not multiplayer.is_server():
		return
	_plats.erase(id)
	_asks.erase(id)
	if away.erase(id):
		_away_state.rpc(away.keys())
	for i in range(lobby.size() - 1, -1, -1):
		if int(lobby[i].peer) == id:
			_take_out(i)
	if lockstep != null:
		var slots: Array[int] = []
		for slot in _slot_peer:
			if _slot_peer[slot] == id:
				slots.append(slot)
		lockstep.drop(slots)
	_sync_lobby()


# --- Ping: the host times a round trip to each guest every PING_EVERY seconds ---

func _ping_all() -> void:
	if mode != Mode.HOSTING:
		return
	for id in multiplayer.get_peers():
		_ping.rpc_id(id, Time.get_ticks_msec(), ping_ms(id))


@rpc("authority", "call_remote", "reliable")
func _ping(sent: int, last := 0) -> void:
	if last != _my_ping:
		_my_ping = last
		changed.emit()
	_pong.rpc_id(1, sent)


@rpc("any_peer", "call_remote", "reliable")
func _pong(sent: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var trips: Array = _pings.get(id, [])
	trips.append(clampi(Time.get_ticks_msec() - sent, 0, 10000))
	if trips.size() > PING_KEEP:
		trips.pop_front()
	_pings[id] = trips


## Host: whether the guest whose message this is has sent a sensible number lately (each is answered to the whole room,
## so one machine sending thousands would drown it). More than ASKS_MAX in ASKS_MSEC are dropped.
const ASKS_MAX := 200
const ASKS_MSEC := 2000
var _asks: Dictionary = {}  # peer -> [when this count began, how many]


func _room_for_one() -> bool:
	return room_for_ask(multiplayer.get_remote_sender_id())


func room_for_ask(id: int) -> bool:
	var now := Time.get_ticks_msec()
	var a: Array = _asks.get(id, [now, 0])
	if now - int(a[0]) > ASKS_MSEC:
		a = [now, 0]
	a[1] += 1
	_asks[id] = a
	return int(a[1]) <= ASKS_MAX


## Host: a guest's worst recent round trip in ms (0 until measured).
func ping_ms(peer: int) -> int:
	var trips: Array = _pings.get(peer, [])
	return int(trips.max()) if not trips.is_empty() else 0


## Host: a guest's usual round trip (the middle of the recent ones). A machine loading a stage answers
## a ping late, and the worst one then made the whole next round's input delay a lot longer.
func usual_ping_ms(peer: int) -> int:
	var trips: Array = _pings.get(peer, []).duplicate()
	if trips.is_empty():
		return 0
	trips.sort()
	return int(trips[trips.size() / 2])


const UNKNOWN_PING_MS := 120

## Host: the input delay for the next round, in ticks. A guest's frames reach the
## host half a round trip after they're made, and the other guests half of their
## round trip after that, so the slowest path is the two slowest guests' halves
## added up. Plus a tick for frame timing and a spare one; a LAN gets MIN_DELAY.
func pick_delay() -> int:
	if delay_override > 0:
		return clampi(delay_override, Lockstep.MIN_DELAY, Lockstep.MAX_DELAY)
	var halves: Array[float] = []
	for id in multiplayer.get_peers():  # (not measured yet - a round started the moment they joined: a typical internet trip)
		halves.append((usual_ping_ms(id) if _pings.has(id) else UNKNOWN_PING_MS) * 0.5)
	halves.sort()
	var worst := 0.0
	if halves.size() > 0:
		worst += halves[-1]
	if halves.size() > 1:
		worst += halves[-2]
	# (a browser machine's frames come in bursts: it runs on the page's frame timer, and it
	# pauses for garbage collection. One more tick of room keeps the rest from stalling on it.)
	var spare := 3 if browser_in_game() else 2
	return clampi(ceili(worst * TICK_HZ / 1000.0) + spare, Lockstep.MIN_DELAY, Lockstep.MAX_DELAY)


# ============================================================================
# Lobby
# ============================================================================

## One local device's press in the lobby. The host applies it; a guest forwards it.
func lobby_input(device: int, action: int, arg := 0) -> void:
	match mode:
		Mode.CONNECTING:
			return
		Mode.JOINED:
			_lobby_request.rpc_id(1, device, action, arg)
		_:
			_apply(1, device, action, arg)


@rpc("any_peer", "call_remote", "reliable")
func _lobby_request(device: int, action: int, arg: int) -> void:
	if multiplayer.is_server() and _room_for_one() and not (action == JOIN and BotBrain.is_bot(device)):
		_apply(multiplayer.get_remote_sender_id(), device, action, arg)


func _apply(peer: int, device: int, action: int, arg: int) -> void:
	if in_round:
		return
	peer = _owner_of(peer, device)
	var i := slot_of(peer, device)
	if action == JOIN:
		if i >= 0 or lobby.size() >= Session.MAX_PLAYERS:
			return
		_add_player(peer, device)
	elif i < 0:
		return
	else:
		var s := lobby[i]
		match action:
			READY:
				s.ready = true
			BACK:
				if s.ready:
					s.ready = false
				else:
					_take_out(i)
			LEAVE:  # (the menu's Drop out: gone, ready or not)
				_take_out(i)
			COLOR:
				if s.ready:
					return
				var n := Session.COLORS.size()  # (from their own look: back to the first / last preset)
				s.color = _free_color(int(s.color) + arg if int(s.color) < n else (0 if arg > 0 else n - 1), arg)
				s.erase("look")
			HAT:
				if s.ready:
					return
				s.hat = clampi(arg, -1, Hats.count() - 1)
			TEAM:
				if s.ready:
					return
				s.team = wrapi(int(s.get("team", 0)) + arg, 0, Session.TEAMS.size())
			LEVEL:
				if i != 0:
					return  # P1 picks the level
				if Session.remix:
					_step_remix(arg)
				else:
					Session.level_index = wrapi(Session.level_index + arg, 0, Session.race_count() if Session.race else Session.unlocked)  # (a race: any level, the islands' 3D ones too)
			MODE:
				if i != 0:
					return  # P1 picks the mode too
				# campaign -> speedrun -> race -> each Battle arena and minigame -> campaign
				var m := Session.mode_index()
				m = wrapi(m + arg, 0, Session.party_levels().size() + Session.PARTY_BASE)
				Session.speedrun = m == 1
				Session.race = m == 2
				Session.remix = m == 3
				Session.party_night = m == 4
				Session.party = m - Session.PARTY_BASE if m >= Session.PARTY_BASE else -1
				if Session.remix:
					_step_remix(0)
				elif not Session.race and Session.level_index >= Session.unlocked:
					Session.level_index = maxi(Session.unlocked - 1, 0)  # (a race's pick may be a locked one)
			START:
				if all_ready():
					var roster: Array[Dictionary] = []
					for k in lobby.size():
						roster.append({slot = k, peer = lobby[k].peer, device = lobby[k].device, color = lobby[k].color,
							hat = int(lobby[k].get("hat", -1)), look = lobby[k].get("look", {}),
							name = str(lobby[k].get("name", "")), team = int(lobby[k].get("team", 0)),
							bot_owners = int(lobby[k].get("bot_owners", 0)),
							bot_skill = int(lobby[k].get("bot_skill", 5)),
							bot_traits = int(lobby[k].get("bot_traits", BotBrain.DEFAULT_TRAITS)),
							bot_warp = int(lobby[k].get("bot_warp", BotBrain.WARP_DEFAULT)),
							bot_learn = str(lobby[k].get("bot_learn", ""))})
					Session.new_game(roster)
					_start_round(roster, _first_round())
				return
	_sync_lobby()


## Remix mode's level: `arg` on in the list of every level (as the picker asks), or one on or back among the cleared ones.
func _step_remix(arg: int) -> void:
	var can := Session.remix_levels()
	if can.is_empty():
		Session.level_index = 0
		return
	var to := wrapi(Session.level_index + arg, 0, Session.race_count())
	if not can.has(to):
		var dir := -1 if arg < 0 else 1
		while not can.has(to):
			to = wrapi(to + dir, 0, Session.race_count())
	Session.level_index = to


## The lobby's other picks (Remix's twist, Party Night's games and rounds): the host's to change. Everyone sees them.
func lobby_pick(key: String, value: Variant) -> void:
	if mode == Mode.JOINED:
		return
	Session.set(key, value)
	_sync_lobby()


func _add_player(peer: int, device: int, color := 0, look := {}, player_name := "") -> void:
	if look.is_empty():
		lobby.append({peer = peer, device = device, color = _free_color(color, 1), ready = false, hat = -1})
	else:
		lobby.append({peer = peer, device = device, color = _free_look_index(), ready = false, hat = -1,
			look = Session.clean_look(look)})
	var n := Session.clean_name(player_name)
	if n == "" and peer == my_peer():
		n = Session.saved_name(device)  # this machine's controller: the name it used last
	lobby[-1].name = n
	if peer == my_peer() and not BotBrain.is_bot(device):
		_restore_player(lobby.size() - 1)


## A local player joining: back in what they last had on here, if the colour's free.
func _restore_player(i: int) -> void:
	var local := -1
	for k in i + 1:
		if int(lobby[k].peer) == my_peer() and not BotBrain.is_bot(int(lobby[k].device)):
			local += 1
	var mem := Session.remembered_player(local)
	if mem.is_empty():
		return
	var s := lobby[i]
	var color := int(mem.get("color", 0))
	var taken := false
	for k in lobby.size():
		taken = taken or (k != i and int(lobby[k].color) == color)
	if (mem.get("look", {}) as Dictionary).is_empty():  # (a preset: the list of them has grown before)
		if color < Session.COLORS.size() and not taken:
			s.color = color
			s.erase("look")
	else:
		s.color = _free_look_index()
		s.look = Session.clean_look(mem.look)
	var hat := int(mem.get("hat", -1))
	if hat < 0 or Session.hats_for(i).has(hat):
		s.hat = hat
	if str(mem.get("name", "")) != "":
		s.name = Session.clean_name(str(mem.name))
	s.team = int(mem.get("team", 0))
	Session.put_on(i, mem)


## A bot joins (only while there's room): an ordinary roster entry whose device BotBrain plays.
## Online bots are the host's players (it thinks for them); a guest's request goes to the host.
## True if it joined (a guest: if it asked).
func add_bot() -> bool:
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "add", -1, [])
		return lobby.size() < Session.MAX_PLAYERS
	if mode == Mode.CONNECTING or in_round or lobby.size() >= Session.MAX_PLAYERS:
		return false
	var device := BotBrain.DEVICE
	while slot_of(1, device) >= 0:
		device += 1
	_add_player(1, device)
	lobby[-1].name = "Bot %d" % (device - BotBrain.DEVICE + 1)
	lobby[-1].bot_owners = 0
	lobby[-1].bot_skill = 5
	lobby[-1].bot_traits = BotBrain.DEFAULT_TRAITS
	lobby[-1].bot_warp = BotBrain.WARP_DEFAULT
	lobby[-1].bot_learn = ""
	_sync_lobby()
	return true


## A bot's owners (BotBrain.answers_to), skill (1-9), traits (BotBrain.TRAITS), warp distance (tiles) and what level 10
## keeps about it (BotLearn; null: as it was).
func set_bot(i: int, bot_owners: int, skill: int, traits: int, warp: int, learn: Variant = null) -> void:
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "set", i, [bot_owners, skill, traits, warp] + ([] if learn == null else [str(learn)]))
		return
	if i >= 0 and i < lobby.size() and BotBrain.is_bot(int(lobby[i].device)):
		lobby[i].bot_owners = bot_owners
		lobby[i].bot_skill = clampi(skill, 1, 9)
		lobby[i].bot_traits = traits
		lobby[i].bot_warp = clampi(warp, BotBrain.WARP_MIN, BotBrain.WARP_MAX)
		lobby[i].bot_learn = BotLearn.fit(str(lobby[i].get("bot_learn", "") if learn == null else learn), traits, int(lobby[i].bot_skill))
		_sync_lobby()


func set_bot_team(i: int, team: int) -> void:
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "team", i, [team])
		return
	if i >= 0 and i < lobby.size() and BotBrain.is_bot(int(lobby[i].device)):
		lobby[i].team = clampi(team, 0, Session.TEAMS.size() - 1)
		_sync_lobby()


## A copy of bot `i` (the lobby): its owners, skill, traits, warp, team, hat and a numbered name,
## in a colour of its own. Returns where the copy is, or -1 if there was no room.
func duplicate_bot(i: int) -> int:
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "dup", i, [])
		return lobby.size() if lobby.size() < Session.MAX_PLAYERS else -1
	if i < 0 or i >= lobby.size() or not BotBrain.is_bot(int(lobby[i].device)) or not add_bot():
		return -1
	var src := lobby[i]
	var dst := lobby[-1]
	for k in ["bot_owners", "bot_skill", "bot_traits", "bot_warp", "bot_learn", "team", "hat"]:
		if src.has(k):
			dst[k] = src[k]
	dst.name = Session.copy_name(str(src.get("name", "")), lobby.map(func(e: Dictionary) -> String: return str(e.get("name", ""))))
	_sync_lobby()
	return lobby.size() - 1


## Bot `i` becomes this saved one (BotPresets); -1: it joins as a new bot. True if it did (a guest: if it asked).
func bot_preset(i: int, one: Dictionary) -> bool:
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "preset", i, [one])
		return i >= 0 or lobby.size() < Session.MAX_PLAYERS
	if i < 0:
		if not add_bot():
			return false
		i = lobby.size() - 1
	if i >= lobby.size() or in_round or not BotBrain.is_bot(int(lobby[i].device)):
		return false
	BotPresets.put_on(i, lobby[i], one, lobby)
	_sync_lobby()
	return true


## Bot `i` leaves (-1: the newest one). True if there was one to go.
func remove_bot(i := -1) -> bool:
	if i < 0:
		i = Session.seats_of(lobby).rfind(true)
	if i < 0 or i >= lobby.size() or not BotBrain.is_bot(int(lobby[i].device)):
		return false
	if mode == Mode.JOINED:
		_bot_request.rpc_id(1, "remove", i, [])
		return true
	_take_out(i)
	_sync_lobby()
	return true


## Entry `i` leaves the lobby's list: everyone after it moves up a slot, and what the bots know by slot
## (who manages them, who they follow) moves with them.
func _take_out(i: int) -> void:
	if not in_round:  # (mid-round the roster does it, on every machine on the same tick: Session.drop_from_roster)
		Session.move_things(i, Session.seats_of(lobby))
	lobby.remove_at(i)
	var remap := {}
	for k in lobby.size() + 1:
		if k != i:
			remap[k] = k if k < i else k - 1
	for e: Dictionary in lobby:
		if e.has("bot_owners"):
			e.bot_owners = Session.remap_owners(int(e.bot_owners), remap)
		if e.has("bot_traits"):
			e.bot_traits = BotBrain.moved_follow(int(e.bot_traits), remap)


## Joining someone else's game: this machine's bots stay behind (the host's are everyone's).
func drop_bots() -> void:
	while remove_bot():
		pass


## A guest's change to the lobby's bots, made on the host (bots are its players).
@rpc("any_peer", "call_remote", "reliable")
func _bot_request(op: String, i: int, args: Array) -> void:
	if not multiplayer.is_server() or in_round or not _room_for_one():
		return
	match op:
		"add": add_bot()
		"remove": remove_bot(i)
		"dup": duplicate_bot(i)
		"set":
			if args.size() == 4 or args.size() == 5:
				var learn: Variant = null
				if args.size() == 5:
					learn = str(args[4]).left(200)
				set_bot(i, int(args[0]), int(args[1]), int(args[2]), int(args[3]), learn)
		"team":
			if args.size() == 1:
				set_bot_team(i, int(args[0]))
		"preset":
			if args.size() == 1 and args[0] is Dictionary:
				bot_preset(i, args[0])


# --- Roster changes mid-round ---

## Any machine: a change to the roster mid-round (see EVENT_OPS). The host decides when it happens.
func roster_event(ev: Dictionary) -> void:
	if lockstep == null or not EVENT_OPS.has(str(ev.get("op", ""))):
		return
	if mode == Mode.HOSTING:
		_host_event(1, ev)
	elif mode == Mode.JOINED:
		_event_up.rpc_id(1, lockstep.round_id, ev)


@rpc("any_peer", "call_remote", "reliable")
func _event_up(round_id: int, ev: Dictionary) -> void:
	if multiplayer.is_server() and lockstep != null and round_id == lockstep.round_id and _room_for_one():
		var clean := clean_event(ev)
		if not clean.is_empty():
			_host_event(multiplayer.get_remote_sender_id(), clean)


## A guest's roster change as the game sends them: one of EVENT_OPS (never the host's own: a sin, a pet), plain numbers
## and words, and without what only the host decides (which slot it is on the wire, whose it is).
static func clean_event(ev: Dictionary) -> Dictionary:
	if not EVENT_OPS.has(str(ev.get("op", ""))):
		return {}
	var out := {}
	for k: Variant in ev:
		if typeof(k) in [TYPE_STRING, TYPE_STRING_NAME] and out.size() < 24 and not str(k) in ["wire", "peer"] \
				and typeof(ev[k]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME]:
			out[str(k)] = Session.plain(ev[k])
	return out


# --- How early each machine's frames come: its lead follows (Lockstep.lead) ---

## Off: every machine sends its frames `delay` ahead all round (net_test: its scripted players
## then play the same game every run, whatever the timing).
var adaptive_lead := true
var _calm := 0                       # reports in a row that our frames came with time to spare
## The most a late report moves the lead in one go. (It used to be one tick a second, so a phone on a
## bad link spent the first half minute of every round with everyone waiting for it.)
const LEAD_JUMP := 4
var _hinted: Dictionary = {}         # peers that have told us this round


## Every Lockstep.MARGIN_EVERY ticks: tell each machine how early its frames came here.
func _report_margins(margins: Dictionary) -> void:
	if lockstep == null:
		return
	var per_peer := {}
	for slot: int in margins:
		var peer := int(_slot_peer.get(slot, 0))
		if peer <= 0 or peer == my_peer():
			continue
		per_peer[peer] = mini(int(per_peer.get(peer, 1 << 20)), int(margins[slot]))
	for peer: int in per_peer:
		if peer == 1 or multiplayer.get_peers().has(peer) or mode == Mode.HOSTING:
			_margin_hint.rpc_id(peer, lockstep.round_id, int(per_peer[peer]))


@rpc("any_peer", "call_remote", "reliable")
func _margin_hint(round_id: int, margin: int) -> void:
	if lockstep == null or round_id != lockstep.round_id or not adaptive_lead:
		return
	_hinted[multiplayer.get_remote_sender_id()] = true
	if margin < 1:  # someone waited (or nearly): send further ahead - by as much as they were short, at once
		lockstep.lead = mini(lockstep.lead + clampi(2 - margin, 1, LEAD_JUMP), lockstep.lead_cap)
		_calm = 0
	elif margin >= 3:
		_calm += 1
		if _calm >= 2 * maxi(_hinted.size(), 1):  # everyone, twice over: a tick less input delay
			lockstep.lead = maxi(lockstep.lead - 1, Lockstep.LEAD_MIN)
			_calm = 0
	else:
		_calm = 0


## The World or the map, about to wait for a frame: read what's come in since the last frame first.
## (Godot reads the network once a frame, after the physics: a frame that arrived just after waits
## a whole frame more.) Over the relay the frames are handed over the moment they're read.
func pump() -> void:
	if transport == Transport.RELAY and multiplayer.multiplayer_peer is RelayPeer:
		(multiplayer.multiplayer_peer as RelayPeer).poll()


# --- Tempo: each machine keeps a few ticks of everyone's frames in hand, by running a little faster or slower ---
# A lockstep machine can only run a tick once it has every player's frame for it. Without this, a machine
# that got ahead (a PC playing with a phone) ran until it had nothing, then stood still for a frame or
# several - the choppiness - and every tick a machine lost waiting (or to a hiccup: a phone's garbage
# collection) was gone for good, so the next hiccup anywhere made everyone wait again.
# Now each machine eases its tick rate down (to TEMPO_MIN) when it's about to run out of the others'
# frames, and up (to TEMPO_MAX) to win back time it lost - but only while it has the others' frames in
# hand (they're ahead of it) and it's behind its own clock, so the room as a whole never runs faster
# than TICK_HZ. Only real time changes: Godot runs physics steps TEMPO Hz in real time, and
# Engine.time_scale = TEMPO / TICK_HZ keeps every step exactly 1 / TICK_HZ long (checked: _tempo_ok).
# Every machine still simulates the same ticks with the same inputs.

const TEMPO_TARGET := 3.0            # ticks of everyone else's frames to keep in hand
const TEMPO_MIN := 52
const TEMPO_MAX := 65
const TEMPO_DEBT_MAX := 30           # ticks behind its own clock a machine still tries to win back
var tempo_on := true                 # (tests, and a machine whose physics step came out wrong, turn it off)
var tempo := TICK_HZ                 # the rate now
## Tests (--tempo-shake, net_test's guest): the tempo and the ticks a frame jump about on a fixed pattern
## whatever the timing, to show they can't change what's simulated (the state hashes still match).
var tempo_shake := false
var _depth_avg := -1.0
var _sched_msec := -1                # the clock the round runs against: tick _sched_tick at _sched_msec
var _sched_tick := 0
## A machine drawing slowly (a phone at 15 frames a second) gets only max_physics_steps_per_frame ticks a frame
## (3 in project.godot: 45 a second), and everyone had to wait for it. While it's behind its clock with
## everyone's frames in hand it may run up to this many a frame instead: the same ticks, fewer frames drawn.
const CATCH_UP_STEPS := 6
var _steps_normal := -1
var _tempo_lo := TICK_HZ             # the slowest and fastest this round (the round's log line)
var _tempo_hi := TICK_HZ


## The World or the map, every physics step of an online round, once it knows whether it can run
## (`tick`: the tick it's at now). Sets the tempo for the steps that come next.
func pace(tick: int) -> void:
	if lockstep == null or not lockstep.started or not tempo_on or not lockstep.has_remote():
		_set_tempo(TICK_HZ)
		_set_steps(-1)
		return
	if get_physics_process_delta_time() != 1.0 / TICK_HZ:  # (never seen: Godot's step came out a hair off)
		push_warning("Net: the physics step isn't exactly 1/%d s at %d Hz: tempo off" % [TICK_HZ, tempo])
		tempo_on = false
		_set_tempo(TICK_HZ)
		_set_steps(-1)
		return
	var now := Time.get_ticks_msec()
	if _sched_msec < 0:
		_sched_msec = now
		_sched_tick = tick
	var behind := (now - _sched_msec) * TICK_HZ / 1000.0 - (tick - _sched_tick)
	if behind > TEMPO_DEBT_MAX or behind < -2.0:  # (old debt let go; ahead of the clock: the clock moves up)
		var keep := clampf(behind, -2.0, float(TEMPO_DEBT_MAX))
		_sched_tick = tick
		_sched_msec = now - int((keep * 1000.0) / TICK_HZ)
		behind = keep
	if tempo_shake:
		_set_tempo(TEMPO_MIN + (tick * 5) % (TEMPO_MAX - TEMPO_MIN + 1))
		_set_steps(CATCH_UP_STEPS if (tick / 45) % 2 == 1 else -1)
		return
	var d := float(lockstep.depth(tick, 16))
	_depth_avg = d if _depth_avg < 0.0 else lerpf(_depth_avg, d, 0.08)
	_set_steps(CATCH_UP_STEPS if behind > 4.0 and d > TEMPO_TARGET else -1)
	var want := TICK_HZ
	var low := minf(_depth_avg, d + 0.5)  # (running dry right now counts at once)
	if low < TEMPO_TARGET - 0.5:
		want = TICK_HZ - roundi((TEMPO_TARGET - low) * 3.0)
	elif behind > 1.5 and _depth_avg > TEMPO_TARGET + 0.5:
		want = TICK_HZ + mini(roundi(minf(behind, _depth_avg - TEMPO_TARGET) * 2.0), TEMPO_MAX - TICK_HZ)
	_set_tempo(clampi(want if want != TICK_HZ else TICK_HZ + _nudge, TEMPO_MIN, TEMPO_MAX))


# --- Phase: each tick runs just before a frame is drawn, not just after one ---
# Frames are drawn between two ticks (physics interpolation), so a press isn't fully seen till a whole tick
# after the one that used it. How much of that wait there is depends only on where in the frame the tick happens
# to fall: due just after a frame, it runs in the next one and is drawn nearly whole (fraction near 1); due just
# before, it's drawn at fraction 0 and only seen a frame later. It falls anywhere by chance, and stays there.
# So on a screen whose frames keep step with the ticks (60 Hz, 30, 120) the tick rate is nudged a hair till it
# falls where it's seen soonest: up to a whole tick (17 ms) off the input delay, the same ticks, drawn as smoothly.

const PHASE_AT := 0.88               # the fraction to draw at (a little short of 1: a late frame mustn't tip over into the next)
const PHASE_SLACK := 0.05            # near enough
const PHASE_FRAMES := 16             # frames looked at before each nudge
var phase_on := true
var phase_headless := false          # (tests/input_lag.gd: with no screen it's off, or it would move the tests' ticks about)
var _nudge := 0
var _nudge_left := 0                 # frames more of it
var _frame_s := 1.0 / 60.0           # a frame, in real seconds
var _ph1 := Vector2.ZERO
var _ph2 := Vector2.ZERO
var _ph_n := 0


## Every frame (Session), `dt` its length in real seconds.
func phase_tick(dt: float) -> void:
	if not phase_on or tempo_shake or (DisplayServer.get_name() == "headless" and not phase_headless):
		return
	_frame_s = lerpf(_frame_s, clampf(dt, 0.002, 0.1), 0.1)
	if _nudge_left > 0:
		_nudge_left -= 1
		if _nudge_left == 0:
			_nudge = 0
	else:
		var f := Engine.get_physics_interpolation_fraction()
		_ph1 += Vector2.from_angle(f * TAU)
		_ph2 += Vector2.from_angle(f * TAU * 2.0)
		_ph_n += 1
		if _ph_n >= PHASE_FRAMES:
			var off := phase_off(_ph1 / _ph_n, _ph2 / _ph_n)
			_ph1 = Vector2.ZERO
			_ph2 = Vector2.ZERO
			_ph_n = 0
			if absf(off) > PHASE_SLACK:
				_nudge = _tempo_ok(TICK_HZ + (1 if off > 0.0 else -1)) - TICK_HZ
				if _nudge == 0:
					_nudge = _tempo_ok(TICK_HZ - 1) - TICK_HZ  # (the other way round, then)
					off -= signf(off)
				# (each frame drawn moves it along by how much further the clock goes in one)
				_nudge_left = clampi(roundi(off / (_nudge * _frame_s)), 1, 240) if _nudge != 0 else 0
	if lockstep == null or not lockstep.started or not tempo_on or not lockstep.has_remote():
		_set_tempo(TICK_HZ + _nudge)  # (online play's own tempo comes first: pace() adds this when it wants nothing itself)


## How far off the best place the last frames fell, in ticks (over 0: later in the tick is better). `one` is the average
## of the fraction as an angle, `two` of twice it (a 120 Hz screen: two frames a tick, half a tick apart).
static func phase_off(one: Vector2, two: Vector2) -> float:
	if one.length() > 0.8:
		return wrapf(PHASE_AT - one.angle() / TAU, -0.5, 0.5)
	if two.length() > 0.8:
		return wrapf(PHASE_AT * 2.0 - two.angle() / TAU, -0.5, 0.5) * 0.5
	return 0.0  # (frames that don't keep step with the ticks: nothing to gain)


static var _exact := {}


## A rate whose step Godot works out as exactly 1 / TICK_HZ: (1 / hz) * (hz / TICK_HZ) has to round
## back to the same double (most do; 66 doesn't). Otherwise the nearest one that does.
static func _tempo_ok(hz: int) -> int:
	if not _exact.has(hz):
		_exact[hz] = (1.0 / hz) * (float(hz) / TICK_HZ) == 1.0 / TICK_HZ
	if _exact[hz]:
		return hz
	return _tempo_ok(hz - 1 if hz > TICK_HZ else hz + 1)


func _set_tempo(hz: int) -> void:
	hz = _tempo_ok(hz)
	if hz == tempo and Engine.physics_ticks_per_second == hz:
		return
	tempo = hz
	Engine.physics_ticks_per_second = hz
	Engine.time_scale = float(hz) / TICK_HZ
	_tempo_lo = mini(_tempo_lo, hz)
	_tempo_hi = maxi(_tempo_hi, hz)


## Physics steps a frame may run: `n`, or -1 for project.godot's own.
func _set_steps(n: int) -> void:
	if _steps_normal < 0:
		_steps_normal = Engine.max_physics_steps_per_frame
	n = _steps_normal if n < 0 else maxi(n, _steps_normal)
	if Engine.max_physics_steps_per_frame != n:
		Engine.max_physics_steps_per_frame = n
		if n > _steps_normal:
			_caught_up += 1


var _caught_up := 0                  # times this round a machine ran extra ticks a frame to catch up


func _tempo_reset() -> void:
	_set_tempo(TICK_HZ)
	_set_steps(-1)
	_caught_up = 0
	_depth_avg = -1.0
	_sched_msec = -1
	_tempo_lo = TICK_HZ
	_tempo_hi = TICK_HZ


# --- Everyone starts together: each machine says when its round has loaded, the host says go ---

## Off: each machine plays as soon as it has loaded, as before (tests can turn it off).
var sync_start := true
var _loaded: Dictionary = {}         # host: peer -> true, machines whose round has loaded
var _round_msec := 0                 # when this machine began loading the round
var _go_msec := 0                    # ...and when it started playing it, and the frames drawn by then
var _go_frames := 0
var _marks: Array = []               # [what, ms since the round began loading]: where a load's time goes


## A step of loading this round done (printed with round_loaded: the scene read, the stage built...).
func mark(what: String) -> void:
	if lockstep != null:
		_marks.append([what, Time.get_ticks_msec() - _round_msec])


## The World or the map has loaded and drawn its first frames.
func round_loaded() -> void:
	if lockstep == null:
		return
	print("Net: round %d loaded here in %d ms (%s)" % [lockstep.round_id, Time.get_ticks_msec() - _round_msec,
		", ".join(_marks.map(func(m: Array) -> String: return "%s %d" % m))])
	_marks.clear()
	if mode == Mode.HOSTING:
		_loaded[1] = true
		_check_go()
	elif mode == Mode.JOINED:
		_loaded_up.rpc_id(1, lockstep.round_id)


@rpc("any_peer", "call_remote", "reliable")
func _loaded_up(round_id: int) -> void:
	if not multiplayer.is_server() or lockstep == null or round_id != lockstep.round_id:
		return
	_loaded[multiplayer.get_remote_sender_id()] = true
	_check_go()


## Host: everyone in this round who's still here has loaded -> go, everywhere.
func _check_go() -> void:
	if lockstep == null or lockstep.started or not _loaded.has(1):
		return
	var here := multiplayer.get_peers()
	for slot: int in _slot_peer:
		var peer := int(_slot_peer[slot])
		if peer != 1 and here.has(peer) and not _loaded.has(peer):
			return
	_go.rpc(lockstep.round_id)
	_go(lockstep.round_id)


@rpc("authority", "call_remote", "reliable")
func _go(round_id: int) -> void:
	if lockstep != null and round_id == lockstep.round_id and not lockstep.started:
		lockstep.started = true
		_go_msec = Time.get_ticks_msec()
		_go_frames = Engine.get_frames_drawn()
		print("Net: round %d starts here %d ms after it began loading" % [round_id, Time.get_ticks_msec() - _round_msec])


## Is this machine's round still waiting for someone to load (the loading screen stays up)?
func waiting_to_start() -> bool:
	return lockstep != null and not lockstep.started


var _pending_joins := 0   # host: drop-ins told to everyone, not made yet
var _pending_bots: Array[int] = []  # host: bot devices handed out, not in the roster yet


func _host_event(from: int, ev: Dictionary) -> void:
	var op := str(ev.op)
	if op == "leave" or op == "bot_things":
		ev.peer = from  # (a machine only takes its own players out, never someone else's; and opens a bot's things for its own)
	if op == "join" or op == "bot_add" or op == "bot_dup":
		if Session.roster.size() + _pending_joins >= Session.MAX_PLAYERS:
			return
		if op == "join":
			ev.peer = from  # (a machine adds only its own players)
			ev.device = int(ev.get("device", 0))
			if BotBrain.is_bot(int(ev.device)):
				return
			for e in Session.roster:
				if int(e.get("peer", 1)) == from and int(e.device) == int(ev.device):
					return  # (already playing)
		else:
			ev.peer = 1  # (bots are the host's)
			var device := BotBrain.DEVICE
			while Session.roster.any(func(e: Dictionary) -> bool: return int(e.device) == device) or _pending_bots.has(device):
				device += 1
			ev.device = device
			_pending_bots.append(device)
		ev.wire = lockstep.slot_total() + _pending_joins
		_pending_joins += 1
	var at := lockstep.made + EVENT_MARGIN
	_event_down.rpc(lockstep.round_id, at, ev)
	_take_event(lockstep.round_id, at, ev)


## A sin from chat (host or offline): online, a lockstep event everyone takes on the same tick; offline, at once.
var _kind_next := {}  # slot -> when kind words count as a good deed again (the host's: it sends the event)

func sin_event(slot: int, why: String, light := false) -> void:
	var ev := {op = "sin", slot = slot, why = why, light = light}
	if lockstep != null and mode == Mode.HOSTING:
		var at := lockstep.made + EVENT_MARGIN
		_event_down.rpc(lockstep.round_id, at, ev)
		_take_event(lockstep.round_id, at, ev)
	elif lockstep == null:
		if MapFaith.current != null:
			MapFaith.pending.append(ev)  # (the island's next tick)
		else:
			MapFaith.sin_event(get_tree().current_scene if is_inside_tree() else null, slot, why, light)


## A level 10 bot changes a trait of its own (BotLearn.tick, on the host): on the same tick everywhere. Not one of
## EVENT_OPS: it's never a guest's to ask for.
func bot_learns(ev: Dictionary) -> void:
	if lockstep != null and mode == Mode.HOSTING:
		_host_event(1, ev)


signal pet_met(v: int, fresh: bool)   # a secret pet's name said in chat (fresh: new to someone here)

## A secret pet's name said in chat (host or offline; Followers.CODE_PETS): everyone playing gets it. In an online
## round it's a lockstep event, on the same tick everywhere; in the lobby, the host's save and each guest's own.
func pet_code(v: int) -> void:
	var ev := {op = "pet", v = v}
	if lockstep != null:
		if mode == Mode.HOSTING:
			var at := lockstep.made + EVENT_MARGIN
			_event_down.rpc(lockstep.round_id, at, ev)
			_take_event(lockstep.round_id, at, ev)
		return
	var slots := []
	for list: Array in [lobby, Session.roster]:
		for i in list.size():
			var s := int(list[i].get("slot", i))
			if not BotBrain.is_bot(int(list[i].get("device", 0))) and not slots.has(s):
				slots.append(s)
	pet_met.emit(v, Session.find_for_all("pets", v, slots))
	if mode == Mode.HOSTING:
		_pet_down.rpc(v)
		_sync_lobby()


@rpc("authority", "call_remote", "reliable")
func _pet_down(v: int) -> void:
	if Followers.code_pet(v):
		Session.keep_own("pets", v)
		pet_met.emit(v, true)


@rpc("authority", "call_remote", "reliable")
func _event_down(round_id: int, at: int, ev: Dictionary) -> void:
	_take_event(round_id, at, ev)


func _take_event(round_id: int, at: int, ev: Dictionary) -> void:
	if lockstep == null or round_id != lockstep.round_id:
		return
	if ev.has("wire"):  # someone joining: their frames count from `at` (and start here, if they're ours)
		var wire := int(ev.wire)
		var peer := int(ev.peer)
		_slot_peer[wire] = peer
		lockstep.add_slot(wire, at, int(ev.device) if peer == my_peer() else -1)
	if not _events.has(at):
		_events[at] = []
	(_events[at] as Array).append(ev)


## The World or the map, at the start of simulating `tick`: the roster changes due now (the same on
## every machine). Taken out as they're read.
func events_at(tick: int) -> Array:
	if _events.is_empty():
		return []
	var out: Array = _events.get(tick, [])
	_events.erase(tick)
	for t: int in _events.keys():
		if t < tick:
			push_error("Net: a roster change for tick %d came after it was simulated (now %d)" % [t, tick])
			_events.erase(t)
	if mode == Mode.HOSTING:
		for ev: Dictionary in out:
			if ev.has("wire"):
				_pending_joins = maxi(_pending_joins - 1, 0)
				_pending_bots.erase(int(ev.device))
	return out


## Someone dropped in or out mid-round: the lobby keeps up (it's what the next lobby shows).
func roster_joined(entry: Dictionary) -> void:
	var peer := int(entry.get("peer", 1))
	if slot_of(peer, int(entry.device)) >= 0:
		return
	var e := {peer = peer, device = int(entry.device), color = int(entry.get("color", 0)), ready = false,
		hat = int(entry.get("hat", -1)), name = str(entry.get("name", ""))}
	for k in ["bot_owners", "bot_skill", "bot_traits", "bot_warp", "bot_learn", "team", "look"]:
		if entry.has(k):
			e[k] = entry[k]
	lobby.append(e)


func roster_left(peer: int, device: int) -> void:
	var i := slot_of(peer, device)
	if i >= 0:
		_take_out(i)


## One local device's name (NameEditor; "" for "P1"). The host applies it; a guest forwards it.
func lobby_name(device: int, player_name: String) -> void:
	match mode:
		Mode.CONNECTING:
			return
		Mode.JOINED:
			_lobby_name.rpc_id(1, device, player_name)
		_:
			_apply_name(1, device, player_name)


@rpc("any_peer", "call_remote", "reliable")
func _lobby_name(device: int, player_name: String) -> void:
	if multiplayer.is_server() and _room_for_one():
		_apply_name(multiplayer.get_remote_sender_id(), device, player_name)


func _apply_name(peer: int, device: int, player_name: String) -> void:
	var i := slot_of(_owner_of(peer, device), device)
	if in_round or i < 0:
		return
	lobby[i].name = Session.clean_name(player_name)
	_sync_lobby()


## One local device's pick in the look editor: a preset ({preset = index}) or
## their own look. The host applies it; a guest forwards it.
func lobby_look(device: int, look: Dictionary) -> void:
	match mode:
		Mode.CONNECTING:
			return
		Mode.JOINED:
			_lobby_look.rpc_id(1, device, look)
		_:
			_apply_look(1, device, look)


@rpc("any_peer", "call_remote", "reliable")
func _lobby_look(device: int, look: Dictionary) -> void:
	if multiplayer.is_server() and _room_for_one():
		_apply_look(multiplayer.get_remote_sender_id(), device, look)


func _apply_look(peer: int, device: int, look: Dictionary) -> void:
	var i := slot_of(_owner_of(peer, device), device)
	if in_round or i < 0 or lobby[i].ready:
		return
	var s := lobby[i]
	if look.has("preset"):
		var p := int(look.preset)
		if p < 0 or p >= Session.COLORS.size():
			return
		for k in lobby.size():
			if k != i and int(lobby[k].color) == p:
				return  # someone has it
		s.color = p
		s.erase("look")
	else:
		if int(s.color) < Session.COLORS.size():
			s.color = _free_look_index()
		s.look = Session.clean_look(look)
	_sync_lobby()


## A colour index for someone's own look: the first one after the presets nobody has.
func _free_look_index() -> int:
	var n := Session.COLORS.size()
	for k in Session.MAX_PLAYERS:
		var used := false
		for s in lobby:
			used = used or int(s.color) == n + k
		if not used:
			return n + k
	return n


## Next color (searching in `dir`) that nobody on any machine is using.
func _free_color(start: int, dir: int) -> int:
	var taken: Array[int] = []
	for s in lobby:
		taken.append(s.color)
	var n := Session.COLORS.size()
	for k in n:
		var c := wrapi(start + k * dir, 0, n)
		if not taken.has(c):
			return c
	return wrapi(start, 0, n)


func _sync_lobby() -> void:
	Session.sync_looks(lobby)
	if mode == Mode.HOSTING:
		for e in lobby:  # (which machine each player is on: the lobby tags them PC / Browser / Phone)
			e.plat = my_platform() if int(e.peer) == 1 else str(_plats.get(int(e.peer), "pc"))
	if mode == Mode.HOSTING and _reachable():
		_lobby_state.rpc(lobby, Session.level_index, Session.unlocked, Session.party, Session.speedrun, Session.teams_on(), Session.race,
			Session.rules(), {remix = Session.remix, remix_pick = Session.remix_pick, party_night = Session.party_night,
			night_kind = Session.night_kind, night_rounds = Session.night_rounds})
		_economy_state.rpc({wallets = Session.wallets, storage = Session.storage, owned = Session.owned,
			next_powers = Session.next_powers, map_powers = Session.map_powers})
	changed.emit()


## A rule the lobby shows changed: everyone redraws (guests see the host's).
func share_rules() -> void:
	_sync_lobby()


## A game rule changed (Game rules, anyone's): offline this machine's setting. Online the room's: in
## the lobby the host keeps it and everyone sees it (a guest's change goes to the host); mid-round
## it's made on every machine on the same tick (the menus run on everyone's input) and counts at once.
func set_rule(key: String, value: Variant) -> void:
	if not Session.RULES.has(key) or mode == Mode.OFFLINE or mode == Mode.CONNECTING:
		Session.set_setting(key, value)
		return
	if in_round:
		Session.set_round_rule(key, value)
		return
	if mode == Mode.HOSTING:
		Session.set_setting(key, value)
		_sync_lobby()
	else:
		if Session.host_rules is Dictionary:
			Session.host_rules[key] = value  # (shown at once; the host's word comes back with the lobby)
		_rule_request.rpc_id(1, key, value)


@rpc("any_peer", "call_remote", "reliable")
func _rule_request(key: String, value: Variant) -> void:
	if multiplayer.is_server() and not in_round and Session.RULES.has(key) and _room_for_one() \
			and typeof(value) == typeof(Session.DEFAULT_SETTINGS.get(key)):  # (it goes in the host's settings file)
		Session.set_setting(key, value)
		_sync_lobby()


## The lobby's Inventory works on the host's save online (it's everyone's): the host sends what's in
## it with the lobby, and a guest's changes come back when they close it (economy_edit).
@rpc("authority", "call_remote", "reliable")
func _economy_state(e: Dictionary) -> void:
	if in_round:
		return
	Session.use_host_economy(e.get("wallets", {}), e.get("storage", {}), e.get("owned", {}))
	Session.next_powers = e.get("next_powers", {})
	Session.map_powers = e.get("map_powers", {})
	changed.emit()


## A guest closed the lobby's Inventory for lobby entry `i`: what it wore and handed out goes to the host.
func economy_edit(i: int) -> void:
	if mode != Mode.JOINED or in_round:
		return
	_economy_request.rpc_id(1, i, Session.owned.get(i, {}), Session.storage, Session.next_powers, Session.map_powers)


@rpc("any_peer", "call_remote", "reliable")
func _economy_request(i: int, owned_one: Dictionary, storage: Dictionary, next_powers: Dictionary, map_powers: Dictionary) -> void:
	if not multiplayer.is_server() or in_round or i < 0 or i >= lobby.size() or not _room_for_one():
		return
	if int(lobby[i].peer) != multiplayer.get_remote_sender_id() and not BotBrain.is_bot(int(lobby[i].device)):
		return  # (their own players' things, or a bot's: never someone else's)
	# (it's written into the host's save: only what belongs there)
	var was: Dictionary = Session.owned_of(i)
	Session.owned[i] = Session.clean_owned(owned_one)
	PetGrowth.keep_grown(was, Session.owned[i])  # (how far their pets have grown is this save's word)
	Session.storage = Session.clean_powers(storage)
	Session.next_powers = Session.clean_powers(next_powers)
	Session.map_powers = Session.clean_powers(map_powers)
	Session.save_economy()
	_sync_lobby()


@rpc("authority", "call_remote", "reliable")
func _lobby_state(roster: Array, level: int, unlocked: int, party := -1, speedrun := false, teams := false, race := false,
		rules := {}, picks := {}) -> void:
	lobby.assign(roster)
	Session.host_rules = rules.duplicate()  # (the room's rules: what the lobby's Game rules show, and change)
	Session.host_rules.teams = teams
	Session.sync_looks(lobby)
	Session.level_index = level
	Session.party = party
	Session.speedrun = speedrun
	Session.race = race
	Session.remix = bool(picks.get("remix", false))
	Session.remix_pick = str(picks.get("remix_pick", "moon"))
	Session.party_night = bool(picks.get("party_night", false))
	Session.night_kind = str(picks.get("night_kind", "mix"))
	Session.night_rounds = int(picks.get("night_rounds", 5))
	_host_unlocked = unlocked
	changed.emit()


## Called by the lobby screen when it opens (first launch or back from a stage).
func enter_lobby() -> void:
	Session.twist = ""
	Session.night = {}
	Goals.new_day()
	in_round = false
	lockstep = null
	if mode == Mode.OFFLINE and not Session.roster.is_empty():
		# Back from a stage or the map: keep that group, including anyone who
		# dropped in or out along the way (or World's fallback roster, run directly).
		lobby.clear()
		for e in Session.roster:
			lobby.append({peer = 1, device = e.device, color = e.color, ready = false, hat = int(e.get("hat", -1)),
				look = e.get("look", {}), name = str(e.get("name", "")), team = int(e.get("team", 0)),
				bot_owners = int(e.get("bot_owners", 0)),
				bot_skill = int(e.get("bot_skill", 5)), bot_traits = int(e.get("bot_traits", BotBrain.DEFAULT_TRAITS)),
				bot_warp = int(e.get("bot_warp", BotBrain.WARP_DEFAULT)), bot_learn = str(e.get("bot_learn", ""))})
	Session.roster.clear()
	if not _continued and mode != Mode.JOINED:
		_continued = true  # first time in the lobby: start on the world you were last on
		Session.level_index = Session.continue_level()
	if mode != Mode.JOINED:
		_sync_lobby()  # ready flags were already cleared when the round began


func slot_of(peer: int, device: int) -> int:
	for i in lobby.size():
		if lobby[i].peer == peer and lobby[i].device == device:
			return i
	return -1


func all_ready() -> bool:
	var humans := 0
	for s in lobby:
		if BotBrain.is_bot(int(s.device)):
			continue  # (bots are always ready)
		humans += 1
		if not s.ready:
			return false
	return humans > 0


## Levels the lobby may pick from (the host's progress when joined).
func unlocked() -> int:
	return _host_unlocked if mode == Mode.JOINED else Session.unlocked


## "you" / "host" / "guest" for a lobby card ("" when playing locally).
func machine_name(peer: int) -> String:
	if mode == Mode.OFFLINE:
		return ""
	if peer == my_peer():
		return "you"
	return "host" if peer == 1 else "guest"


# ============================================================================
# Rounds (one stage each)
# ============================================================================

## What the lobby's Start plays: the chosen level's world map (or, when tests
## set skip_map, the level itself).
func _first_round() -> Dictionary:
	if Session.party >= 0 and Session.party < Session.party_levels().size():
		return {"scene": "level", "level_index": Session.level_index, "play_path": Session.party_path(),
			"from_map": false}
	if Session.speedrun:
		Session.speedrun_run = {"world": Session.world_of_level(Session.level_index), "splits": []}
		return {"scene": "level", "level_index": Session.level_index, "play_path": "", "from_map": false}
	if Session.race:
		return {"scene": "level", "level_index": Session.level_index, "play_path": "", "from_map": false, "race": true}
	if Session.remix and not Session.remix_levels().is_empty():
		return {"scene": "level", "level_index": Session.level_index, "play_path": "", "from_map": false, "twist": Session.remix_pick}
	if Session.party_night:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var night := Session.pick_night(rng)
		return {"scene": "level", "level_index": Session.level_index, "play_path": night.games[0], "from_map": false, "night": night}
	if skip_map:
		return {"scene": "level", "level_index": Session.level_index, "play_path": "", "from_map": false}
	var map := Session.map_for_level(Session.level_index)
	return {"scene": "map", "level_index": Session.level_index, "map": map,  # (the campaign starts on the island's cinematic)
		"map_return": Session.continue_return(map), "map_arrive": "" if Session.skip_intros else "#cine"}


## `info`: {"scene": "map" | "level", "level_index", and for a map "map",
## "map_return", "map_arrive", for a level "play_path" ("" = the lobby's pick),
## "from_map", "map_return"}. Online the host adds its progress and the files.
func _start_round(roster: Array[Dictionary], info: Dictionary) -> void:
	_round += 1
	Goals.new_day()
	if mode == Mode.HOSTING:
		Session.round_rules = null
		Session.round_rules = Session.rules()  # (what this round plays by, here as on every guest)
		info["progress"] = {"stats": Session.stats, "map_taken": Session.map_taken,
			"house_used": Session.house_used, "next_powers": Session.next_powers, "map_powers": Session.map_powers,
			"lives": Session.lives,
			"wallets": Session.wallets, "storage": Session.storage, "owned": Session.owned, "seen_maps": Session.seen_maps,
			"coin_meter": Session.coin_meter, "retry": Session.retry, "rules": Session.rules(),
			"parade": Session.parade, "seed_finds": Session.seed_finds, "seed_pets": Session.seed_pets, "seed_hatches": Session.seeds_hatched, "greens": Session.greens, "faith": Session.faith, "remixes": Session.remixes,
			"achievements": {"stats": Achievements.stats, "done": Achievements.done}, "goals": Goals.state()}  # (the save's own: guests earn them on it)
		if info.scene == "level" and str(info.get("play_path", "")) == "" and int(info.level_index) >= Session.LEVELS.size():
			var k := int(info.level_index) - Session.LEVELS.size()  # (an island level past the campaign's: by name)
			if k < Session.island_levels().size():
				info["level_path"] = Session.island_levels()[k]
		info["files"] = Content.bundle(_round_files(info))
		info["delay"] = pick_delay()
		_round_start.rpc(_round, info, roster)
		flush_now()  # (out before this machine builds the round: that can hold it up for seconds)
	_begin_round(_round, info, roster)


## Every file a round reads: its level, or its map and everything the map points at.
func _round_files(info: Dictionary) -> Array:
	var files: Array = []
	if info.scene == "level":
		var p := str(info.get("play_path", ""))
		files.append(p if p != "" else Session.level_path(int(info.level_index)))
	else:
		files.append(info.map)
		var m := MapData.load_file(info.map)
		if m != null:
			var deps := m.dependencies()
			files.append_array(deps.levels + deps.minigames + deps.maps)
	for f: Variant in files.duplicate():  # (and the 3D sections the levels' portals lead into)
		if str(f).ends_with(".json") and not str(f).contains("/maps/"):
			for s: String in Level.sections_of(str(f)):
				if not files.has(s):
					files.append(s)
	return files


@rpc("authority", "call_remote", "reliable")
func _round_start(id: int, info: Dictionary, roster: Array) -> void:
	# Play the host's game: its progress, its power-ups, its files.
	var pr: Dictionary = info.get("progress", {})
	Session.host_stats = pr.get("stats", {})
	Session.map_taken = pr.get("map_taken", {})
	Session.house_used = pr.get("house_used", {})
	Session.next_powers = pr.get("next_powers", {})
	Session.map_powers = pr.get("map_powers", {})
	Session.lives = pr.get("lives", {})
	Session.coin_meter = int(pr.get("coin_meter", 0))
	Session.retry = pr.get("retry", {})
	Session.host_rules = pr.get("rules", {})
	Session.parade = pr.get("parade", {})
	Session.use_host_seeds(pr.get("seed_finds", {}), pr.get("seed_pets", []), int(pr.get("seed_hatches", 0)))  # (the host's: the same ones out, and the same prices, everywhere)
	Session.use_host_greens(pr.get("greens", {}))  # (the host's green coins: the same ones out everywhere)
	Session.use_host_faith(pr.get("faith", {}))  # (the host's: the armor and the burdens change the game)
	var ach: Dictionary = pr.get("achievements", {})
	Achievements.use_host(ach.get("stats", {}), ach.get("done", {}))  # (the host's save's achievements: earned on it)
	Goals.use_host(pr.get("goals", {}))
	Session.use_host_remixes(pr.get("remixes", {}))
	Session.use_host_economy(pr.get("wallets", {}), pr.get("storage", {}), pr.get("owned", {}))
	Session.seen_maps = pr.get("seen_maps", {})  # (so every machine plays the same arrival cutscene)
	Content.remote.merge(info.get("files", {}), true)
	Content.use_remote = true
	_begin_round(id, info, roster)


func _begin_round(id: int, info: Dictionary, roster: Array) -> void:
	_log_round_end()
	_tempo_reset()
	_corr_host.clear()
	_corr_mine.clear()
	_events.clear()
	_pending_joins = 0
	_pending_bots.clear()
	Goals.round_starts()
	PetGrowth.round_starts()
	Session.roster.assign(roster)
	Session.sync_looks(roster)
	Session.level_index = int(info.get("level_index", 0))
	Session.round_level = str(info.get("level_path", ""))
	Session.twist = str(info.get("twist", ""))
	Session.night = (info.get("night", {}) as Dictionary).duplicate(true)
	if info.has("race"):  # (Race mode: every machine plays the level as a race, or doesn't)
		Session.race = bool(info.race)
	in_round = true
	lockstep = null
	_slot_peer.clear()
	for s in lobby:
		s.ready = false  # everyone readies up again when back in the lobby
	if mode != Mode.OFFLINE:
		var mine := {}
		for e in roster:
			_slot_peer[e.slot] = e.peer
			if e.peer == my_peer():
				mine[e.slot] = e.device
		lockstep = Lockstep.new(id, roster.size(), mine, int(info.get("delay", Lockstep.MIN_DELAY)))
		print("Net: round %d (%s), %d players, input delay %d ticks" % [id, info.scene, roster.size(), lockstep.delay])
		lockstep.send_frames = _send_frames.bind(id)
		lockstep.send_hash = _send_hash.bind(id)
		lockstep.read_device = _read_any
		lockstep.desync.connect(_on_desync.bind(id))
		lockstep.report_margins = _report_margins
		lockstep.started = not sync_start
		_loaded.clear()
		_round_msec = Time.get_ticks_msec()
		_calm = 0
		_hinted.clear()
		for r in _early.keys():  # (over the relay a guest's frames can beat the host's word that the round began)
			if r == id:
				for f in _early[r]:
					_take_frames(f[0], id, f[1], f[2])
			if r <= id:
				_early.erase(r)
	get_tree().paused = false
	_up_jumps = info.scene != "map"
	if info.scene == "map":
		Session.map_path = str(info.map)
		Session.map_return = info.get("map_return", {})
		Session.map_arrive = str(info.get("map_arrive", ""))
		Session.map_stacks = (info.get("map_stacks", []) as Array).duplicate(true)
		Session.hubs = []
		Session.hub_arrive = ""
		Loading.go(MAP_SCENE)
	else:
		Session.hubs = (info.get("hubs", []) as Array).duplicate(true)  # (a 2D hub's doors: where to come back to)
		Session.hub_arrive = str(info.get("hub_arrive", ""))
		Session.from_map = bool(info.get("from_map", false))
		Session.play_path = str(info.get("play_path", ""))
		if info.has("map_return"):
			Session.map_return = info.map_return
		Loading.go(WORLD_SCENE)
	changed.emit()


## Online, the World and the world map call this instead of changing scene
## themselves (a level or pipe picked, results over, restart, back to the map or
## the lobby). Every machine gets here on the same tick; the host moves everyone
## on, building the next round from its Session (the same on every machine).
func world_finished(path: String) -> void:
	if mode == Mode.JOINED:
		return
	var info := {}
	match path:
		WORLD_SCENE:
			info = {"scene": "level", "level_index": Session.level_index, "play_path": Session.play_path,
				"from_map": Session.from_map, "map_return": Session.map_return,
				"hubs": Session.hubs, "hub_arrive": Session.hub_arrive, "race": Session.race,
				"twist": Session.twist, "night": Session.night}
		MAP_SCENE:
			info = {"scene": "map", "level_index": Session.level_index, "map": Session.map_path,
				"map_return": Session.map_return, "map_arrive": Session.map_arrive, "map_stacks": Session.map_stacks}
	if not info.is_empty():
		# (whoever went offline meanwhile leaves the roster for good, and everyone after them moves up a slot -
		# with their lives, sprouts and power-ups - so the next round's slots have no hole in them: a gap was a
		# slot nobody sends frames for, and the round waited for it forever)
		var gone: Array[int] = []
		for e in Session.roster:
			if not (e.peer == 1 or multiplayer.get_peers().has(e.peer)):
				gone.append(int(e.slot))
		gone.sort()
		gone.reverse()
		for s in gone:
			Session.drop_from_roster(s)
		var next: Array[Dictionary] = []
		for e in Session.roster:
			next.append(e)
		if not next.is_empty():
			_start_round(next, info)
			return
	if mode == Mode.HOSTING:
		_to_lobby.rpc()
	_goto_lobby()


@rpc("authority", "call_remote", "reliable")
func _to_lobby() -> void:
	_goto_lobby()


func _goto_lobby() -> void:
	_log_round_end()
	_tempo_reset()
	in_round = false
	lockstep = null
	get_tree().paused = false
	Loading.go(LOBBY_SCENE)


## How the round that's ending went on this machine (state hashes compared here, desyncs seen).
func _log_round_end() -> void:
	if lockstep != null:
		print("Net: round %d over here: %d state hashes compared, %d desyncs so far, waited %d frames, lead %d (delay %d)" % [
			lockstep.round_id, lockstep.hashes_checked, desyncs, lockstep.stalls, lockstep.lead, lockstep.delay])
		print("Net: round %d smoothness: %d waits (longest %d frames), %d frames waiting for everyone to load, tempo %d-%d Hz" % [
			lockstep.round_id, lockstep.waits, lockstep.longest, lockstep.start_wait, _tempo_lo, _tempo_hi])
		if _caught_up > 0:
			print("Net: round %d: ran up to %d ticks a frame %d times to keep up" % [lockstep.round_id, CATCH_UP_STEPS, _caught_up])
		if lockstep.started and _go_msec > 0:
			var secs := maxf((Time.get_ticks_msec() - _go_msec) / 1000.0, 0.001)
			print("Net: round %d pace here: %d ticks in %.1f s (%.1f a second), %.1f frames a second" % [lockstep.round_id,
				lockstep.simulated_last(), secs, lockstep.simulated_last() / secs, (Engine.get_frames_drawn() - _go_frames) / secs])
		_go_msec = 0


## A local player's input for the lockstep: a bot's from the running scene (only the host has bots),
## anyone else's from their controller (or the tests' device_reader).
func _read_any(device: int, tick: int) -> Vector3:
	if BotBrain.is_bot(device):  # (the host's bots: what they'll do, from how things are now)
		return bot_reader.call(device) if bot_reader.is_valid() else Vector3.ZERO
	return device_reader.call(device, tick) if device_reader.is_valid() else _read_device(device, tick)


## Editing together (EditorShare): a message to everyone else in the room. Guests send theirs to the host,
## who passes it on to the rest.
func editor_send(msg: Dictionary) -> void:
	if mode == Mode.HOSTING:
		_editor_down.rpc(my_peer(), msg)
	elif mode == Mode.JOINED:
		_editor_up.rpc_id(1, msg)


@rpc("any_peer", "call_remote", "reliable")
func _editor_up(msg: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var from := multiplayer.get_remote_sender_id()
	editor_message.emit(from, msg)
	_editor_down.rpc(from, msg)


@rpc("authority", "call_remote", "reliable")
func _editor_down(from: int, msg: Dictionary) -> void:
	if from == my_peer():
		return
	editor_message.emit(from, msg)


# --- Text chat (the Chat autoload): not part of the game, so never in the lockstep frames. Its own reliable
# message: a guest's goes up to the host, which names and colours it from its roster and sends it to everyone.

signal chat_heard(who: String, colour: int, text: String, kind: String)   # kind: "say" or "me"
signal chat_from(slot: int, text: String, kind: String)   # ...and whose it was (-1: nobody playing): ChatBubbles
const CHAT_MAX := 120
const CHAT_RATE := 6           # lines a machine may send...
const CHAT_RATE_MSEC := 8000   # ...in this long (more are dropped: no flooding)
var _chat_times: Dictionary = {}   # peer (-1: this machine's own Chat) -> [msec of its recent lines]


## Printable characters only, at most CHAT_MAX.
static func chat_clean(s: String) -> String:
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 32 and c != 127 and not (c >= 0x80 and c < 0xA0) and not (c >= 0x2028 and c <= 0x202E):
			out += ch
	return out.strip_edges().left(CHAT_MAX)


## Room for one more line from `peer` (and counts it).
func chat_room(peer: int) -> bool:
	var now := Time.get_ticks_msec()
	var times: Array = _chat_times.get(peer, [])
	times = times.filter(func(t: int) -> bool: return now - t < CHAT_RATE_MSEC)
	_chat_times[peer] = times
	if times.size() >= CHAT_RATE:
		return false
	times.append(now)
	return true


## A line from one of this machine's players (`device`). Offline it's simply heard here.
func chat_send(device: int, text: String, kind := "say") -> void:
	text = chat_clean(text)
	if text == "":
		return
	match mode:
		Mode.CONNECTING:
			return
		Mode.JOINED:
			_chat_up.rpc_id(1, device, text, kind)
		_:
			_chat_host(my_peer(), device, text, kind)


@rpc("any_peer", "call_remote", "reliable")
func _chat_up(device: int, text: String, kind: String) -> void:
	if multiplayer.is_server():
		_chat_host(multiplayer.get_remote_sender_id(), device, text, kind)


func _chat_host(peer: int, device: int, text: String, kind: String) -> void:
	text = chat_clean(text)
	if text == "" or not chat_room(peer):
		return
	var i := slot_of(peer, device)
	if i < 0 or BotBrain.is_bot(device):
		i = -1
		for j in lobby.size():
			if lobby[j].peer == peer and not BotBrain.is_bot(int(lobby[j].device)):
				i = j
				break
	if i < 0 and mode == Mode.OFFLINE:  # (a level or island started without the lobby: the roster says who)
		for e in Session.roster:
			if int(e.get("device", -999999)) == device:
				i = int(e.slot)
	var who := "Player" if mode == Mode.OFFLINE else machine_name(peer).capitalize()
	var colour := -1
	if i >= 0:
		var e: Dictionary = lobby[i] if i < lobby.size() else {}
		if e.is_empty():
			for r in Session.roster:
				if int(r.slot) == i:
					e = r
		var n := Session.clean_name(str(e.get("name", "")))
		who = n if n != "" else "P%d" % (i + 1)
		colour = int(e.get("color", -1))
	kind = "me" if kind == "me" else "say"
	if Sins.unkind(text):  # (unkind words: hidden, and a sin for whoever said them)
		text = Sins.censor(text)
		if i >= 0:
			sin_event(i, "%s: %s" % [who, Sins.WHY])
	elif i >= 0 and Sins.kind(text) and Time.get_ticks_msec() >= int(_kind_next.get(i, 0)):  # (kind words: a good deed, once a minute)
		_kind_next[i] = Time.get_ticks_msec() + 60000
		sin_event(i, "%s: %s" % [who, Sins.KIND_WHY], true)
	chat_heard.emit(who, colour, text, kind)
	chat_from.emit(i, text, kind)
	if mode == Mode.HOSTING:
		_chat_down.rpc(who, colour, text, kind, i)
	var pet := Followers.pet_of_code(text) if i >= 0 else -1
	if pet >= 0:
		pet_code(pet)


@rpc("authority", "call_remote", "reliable")
func _chat_down(who: String, colour: int, text: String, kind: String, slot: int) -> void:
	text = chat_clean(text)
	if text != "":
		chat_heard.emit(Session.clean_name(who), colour, text, "me" if kind == "me" else "say")
		chat_from.emit(slot, text, "me" if kind == "me" else "say")


## A level's 3D section (World.enter_section) reads Up as walk forward, like the map, until it hands back.
func set_up_jumps(on: bool) -> void:
	_up_jumps = on


func _read_device(device: int, _tick: int) -> Vector3:
	var v := InputHub.read(device, _up_jumps)
	if device >= 0 and not InputHub.pads().has(device):
		v.z = int(v.z) | InputFrame.OFFLINE
	return v


# --- Input frames: guests -> host -> everyone else ---

func _send_frames(tick: int, bundle: PackedByteArray, round_id: int) -> void:
	if transport == Transport.RELAY and (mode == Mode.HOSTING or mode == Mode.JOINED):
		# Straight to every machine in one send (the relay fans it out).
		var b := PackedByteArray([RAW_FRAMES, 0, 0, 0, 0, 0, 0, 0, 0])
		b.encode_u32(1, round_id)
		b.encode_u32(5, tick)
		b.append_array(bundle)
		(multiplayer.multiplayer_peer as RelayPeer).send_raw(0, b)
		return
	if mode == Mode.HOSTING:
		_frames_down.rpc(round_id, tick, bundle)
	elif mode == Mode.JOINED:
		_frames_up.rpc_id(1, round_id, tick, bundle)


@rpc("any_peer", "call_remote", "reliable")
func _frames_up(round_id: int, tick: int, bundle: PackedByteArray) -> void:
	if not multiplayer.is_server() or lockstep == null or round_id != lockstep.round_id:
		return
	var from := multiplayer.get_remote_sender_id()
	for slot in lockstep.slots_in(bundle):
		if _slot_peer.get(slot, 0) != from:
			push_warning("Net: peer %d sent frames for slot %d it doesn't own" % [from, slot])
			return
	lockstep.receive(tick, bundle)
	for id in multiplayer.get_peers():
		if id != from:
			_frames_down.rpc_id(id, round_id, tick, bundle)


@rpc("authority", "call_remote", "reliable")
func _frames_down(round_id: int, tick: int, bundle: PackedByteArray) -> void:
	if lockstep != null and round_id == lockstep.round_id:
		lockstep.receive(tick, bundle)


## Over the relay: a machine's frames, straight from it (and the host's corrections).
func _on_raw(from: int, b: PackedByteArray) -> void:
	if b.size() < 9:
		return
	if b[0] == RAW_FRAMES:
		_take_frames(from, b.decode_u32(1), b.decode_u32(5), b.slice(9))
	elif b[0] == RAW_CORRECTION and from == 1 and b.size() >= 13:
		_take_correction(b.decode_u32(1), b.decode_u32(5), b.decode_u32(9), b.slice(13).to_int32_array())


# --- Corrections: the host's word on where every body is ---
# The physics engine can round a contact one bit differently in the browser build and the download,
# and World's 1/256 px grid only catches most of it. So every CORR_EVERY ticks the host sends its
# bodies' places (World.correction_values) and every machine compares them with its own for that
# tick; a body a step or two off is moved by the difference, on the same tick everywhere (the tick
# after the host's frames for it are due, so the correction has always arrived: it was sent first, on
# the same ordered channel). Anything further off is left alone: that's a real desync, and it shows.

## World, after each simulated tick: this machine's values for `tick` (the host sends its own).
## The host says which tick it's to be applied on: the first one past the frames it has sent, so the
## correction always arrives first (same ordered channel) and every guest applies it on that tick.
## (It was `delay` ticks on, which held the host's own input lead to the round's delay: on a bad link
## every guest waited for the host's frames all round.)
func correction_point(tick: int, values: PackedInt32Array) -> void:
	if lockstep == null or tick % CORR_EVERY != 0:
		return
	_corr_mine[tick] = values
	_corr_mine.erase(tick - CORR_EVERY * 8)
	if mode != Mode.HOSTING:
		return
	var at := maxi(lockstep.made, tick) + 1
	if transport == Transport.RELAY:
		var b := PackedByteArray([RAW_CORRECTION, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
		b.encode_u32(1, lockstep.round_id)
		b.encode_u32(5, tick)
		b.encode_u32(9, at)
		b.append_array(values.to_byte_array())
		(multiplayer.multiplayer_peer as RelayPeer).send_raw(0, b)
	else:
		_correction_down.rpc(lockstep.round_id, tick, at, values)


@rpc("authority", "call_remote", "reliable")
func _correction_down(round_id: int, tick: int, at: int, values: PackedInt32Array) -> void:
	_take_correction(round_id, tick, at, values)


func _take_correction(round_id: int, tick: int, at: int, values: PackedInt32Array) -> void:
	if lockstep != null and round_id == lockstep.round_id and at > tick:
		_corr_host[at] = [tick, values]


## World, before simulating tick `now`: [this machine's values, the host's] when a correction is due
## now (a guest's), else [].
func correction_for(now: int) -> Array:
	if lockstep == null or mode != Mode.JOINED or _corr_host.is_empty():
		return []
	for at: int in _corr_host.keys():
		if at < now:
			_corr_host.erase(at)  # (one for a tick already gone: none should be)
	if not _corr_host.has(now):
		return []
	var e: Array = _corr_host[now]
	_corr_host.erase(now)
	var t: int = e[0]
	if not _corr_mine.has(t):
		return []
	var out := [_corr_mine[t], e[1]]
	_corr_mine.erase(t)
	return out


func _take_frames(from: int, round_id: int, tick: int, bundle: PackedByteArray) -> void:
	if lockstep == null or round_id > lockstep.round_id:
		if mode == Mode.JOINED or mode == Mode.HOSTING:
			var list: Array = _early.get(round_id, [])
			if list.size() < 20000 and (_early.has(round_id) or _early.size() < 8):
				list.append([from, tick, bundle])
				_early[round_id] = list
		return
	if round_id != lockstep.round_id:
		return
	if from != 1:  # (the host also sends the "missing" frames of a machine that left)
		for slot in lockstep.slots_in(bundle):
			if _slot_peer.get(slot, 0) != from:
				push_warning("Net: peer %d sent frames for slot %d it doesn't own" % [from, slot])
				return
	lockstep.receive(tick, bundle)


# --- A browser tab in the background: everyone hears why the game is waiting ---

func _set_tab_hidden(hidden: bool) -> void:
	if hidden == _tab_hidden:
		return
	_tab_hidden = hidden
	match mode:
		Mode.JOINED:
			_away_report.rpc_id(1, hidden)  # (goes out at once: the page stops when hidden)
		Mode.HOSTING:
			_apply_away(1, hidden)


@rpc("any_peer", "call_remote", "reliable")
func _away_report(hidden: bool) -> void:
	if multiplayer.is_server() and _room_for_one():
		_apply_away(multiplayer.get_remote_sender_id(), hidden)


func _apply_away(peer: int, hidden: bool) -> void:
	if hidden:
		away[peer] = true
	else:
		away.erase(peer)
	if _reachable():
		_away_state.rpc(away.keys())
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _away_state(peers: Array) -> void:
	away.clear()
	for p in peers:
		away[int(p)] = true
	changed.emit()


## What the World shows while it waits for `slots`' frames: who, and why when it's known.
func waiting_text(slots: Array[int]) -> String:
	var names: Array[String] = []
	var hidden := false
	for e in Session.roster:
		if slots.has(int(e.slot)) and int(e.peer) != my_peer():
			var n := Session.clean_name(str(e.get("name", "")))
			n = "P%d" % (int(e.slot) + 1) if n == "" else n
			if not names.has(n):
				names.append(n)
			hidden = hidden or away.has(int(e.peer))
	if names.is_empty():
		return "Waiting for other players..."
	var who := ", ".join(names.slice(0, 3)) + ("..." if names.size() > 3 else "")
	if hidden:
		return "Waiting for %s - their browser tab is in the background" % who
	return "Waiting for %s..." % who


# --- The browser build: is there a newer one? ---

## The site publishes version.json beside the game (tools/export_beta.py). An older copy of the
## page (the browser kept it) can't play online with the newer one, so the lobby says to refresh.
func _check_web_version() -> void:
	if BuildInfo.ID == "dev":
		return
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var v = JSON.parse_string(body.get_string_from_utf8())
		if v is Dictionary and str(v.get("build", "")) != "" and not BuildInfo.ID.begins_with(str(v.build)):
			update_note = "A new version (%s) is out - refresh this page to update" % str(v.get("version", "?"))
			changed.emit())
	var base := str(JavaScriptBridge.eval("location.href.split('?')[0].replace(/[^/]*$/, '')", true))
	req.request(base + "version.json?t=%d" % Time.get_unix_time_from_system())


# --- Desync check: guests send hashes to the host, the host sends its own to guests ---

func _send_hash(tick: int, h: int, round_id: int) -> void:
	if mode == Mode.HOSTING:
		_hash_down.rpc(round_id, tick, h)
	elif mode == Mode.JOINED:
		_hash_up.rpc_id(1, round_id, tick, h)


@rpc("any_peer", "call_remote", "reliable")
func _hash_up(round_id: int, tick: int, h: int) -> void:
	if multiplayer.is_server() and lockstep != null and round_id == lockstep.round_id:
		lockstep.remote_hash(multiplayer.get_remote_sender_id(), tick, h)


@rpc("authority", "call_remote", "reliable")
func _hash_down(round_id: int, tick: int, h: int) -> void:
	if lockstep != null and round_id == lockstep.round_id:
		lockstep.remote_hash(1, tick, h)


func _on_desync(tick: int, peer: int, mine: int, theirs: int, state: PackedFloat64Array, round_id: int) -> void:
	desyncs += 1
	var who := "the host" if peer == 1 else "guest %d" % peer
	var msg := "DESYNC in round %d at tick %d: this machine hashed %08x, %s hashed %08x" \
		% [round_id, tick, mine, who, theirs]
	var bar := "!".repeat(90)
	push_error(msg)
	printerr("\n%s\n!! %s\n!! state here (World.state_values): %s\n%s" % [bar, msg, state, bar])
	desync_detected.emit(tick)
