class_name RelayPeer extends MultiplayerPeerExtension

## Online play through the relay on the site (QuoatsSite/relay.js): every machine, the browser
## build and the download alike, connects out over a WebSocket, so nobody opens ports and a
## browser can play with a PC. The host is still peer 1 and runs the game exactly as it does
## over ENet; this only carries Godot's packets. A guest is told about every other machine in
## the room too, so lockstep frames go straight to everyone in one send (Net._send_frames)
## instead of up to the host and back down.
##
## Everything rides one WebSocket (TCP), so it's reliable and ordered, as Lockstep.drop() needs.
## A machine leaving is handed to Godot only once the packets it sent before leaving have been
## read (a marker in the queue): the host then drops it from the same tick every guest does.

signal room_ready(code: String)   # hosting: the relay gave us a room code
signal refused(why: String, host_version: String)  # joining: the relay turned us away
signal raw(from: int, data: PackedByteArray)  # Net's own packets (lockstep frames), handed over at once
signal lost                       # the connection to the relay is gone (or never opened)

## The site's relay. A copy of the download on the PC that runs the site tries it straight
## (no trip out to Cloudflare and back); everyone else falls through to the public address.
const PUBLIC_URL := "wss://quoats.xyz/relay"
const LOCAL_URL := "ws://127.0.0.1:8420/relay"
const LOCAL_TRY_MSEC := 600
const PIECE := 64 * 1024          # big packets (a round's files) go in pieces this size
const OUT_CAP := 1024 * 1024      # bytes queued in the socket before ours wait in _out

enum { HOST = 0x01, JOIN = 0x02, SEND = 0x03, SEND_PART = 0x04, KICK = 0x05, SEND_RAW = 0x06 }
enum { ROOM = 0x81, WELCOME = 0x82, NOPE = 0x83, PEER_IN = 0x84, PEER_OUT = 0x85, DATA = 0x86, DATA_PART = 0x87, RAW = 0x88 }

var room_code := ""
var refusal := ""                 # why the relay turned us away ("" if it didn't)
var host_version := ""            # with refusal "version": the room's version
var url := ""                     # the relay address in use

var _ws := WebSocketPeer.new()
var _urls: Array[String] = []
var _all_urls: Array[String] = []
var _retries := 0               # a connection that drops before the relay answers is tried again (twice)
var _tried_at := 0
var _hello := PackedByteArray()   # HOST / JOIN, sent once the socket opens (again on the next address)
var _said_hello := false
var _server := false
var _id := 0
var _status := CONNECTION_CONNECTING
var _target := 0
var _peers: Dictionary = {}       # id -> true: the other machines in the room
var _in: Array = []               # [from, bytes] or [-id] (that machine left: tell Godot once it's read up to here)
var _parts: Dictionary = {}       # from -> pieces of a big packet still coming
var _out: Array[PackedByteArray] = []
var _refuse := false
var _closing := false


## Host a room. `info`: {build, version, proto, plat}.
static func hosting(info: Dictionary, relay_url := "") -> RelayPeer:
	var p := RelayPeer.new()
	p._server = true
	p._id = 1
	p._start(HOST, info, relay_url)
	return p


## Join the room `code`. `info`: {build, version, proto, plat}.
static func joining(code: String, info: Dictionary, relay_url := "") -> RelayPeer:
	var p := RelayPeer.new()
	var i := info.duplicate()
	i.code = code
	p._id = 2 + randi() % 0x7ffffff0  # (ours from the start, as with ENet: the relay keeps it)
	i.id = p._id
	p._start(JOIN, i, relay_url)
	return p


func _start(kind: int, info: Dictionary, relay_url: String) -> void:
	_hello = PackedByteArray([kind])
	_hello.append_array(JSON.stringify(info).to_utf8_buffer())
	if relay_url != "":
		_urls = [relay_url]
	elif OS.has_feature("web"):
		var page := str(JavaScriptBridge.eval("location.hostname", true))
		_urls = [LOCAL_URL if page in ["localhost", "127.0.0.1"] else PUBLIC_URL]
	else:
		_urls = [LOCAL_URL, PUBLIC_URL]
	_all_urls = _urls.duplicate()
	_next_url()


func _next_url() -> bool:
	if _urls.is_empty():
		return false
	url = _urls.pop_front()
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 4 * 1024 * 1024
	_ws.outbound_buffer_size = 4 * 1024 * 1024
	_ws.max_queued_packets = 8192
	_tried_at = Time.get_ticks_msec()
	_said_hello = false
	if _ws.connect_to_url(url) != OK:
		return _next_url()
	return true


## Leaving: let what's queued go out, then close (Net keeps calling goodbye_done()).
func goodbye() -> void:
	_closing = true
	_flush()
	_ws.close(1000)


func goodbye_done() -> bool:
	_ws.poll()
	_flush()
	while _ws.get_available_packet_count() > 0:
		_ws.get_packet()
	return _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED


# ============================================================================
# MultiplayerPeer
# ============================================================================

func _poll() -> void:
	# Machines that left once everything they sent before it has been read.
	while not _in.is_empty() and _in[0].size() == 1:
		var gone: int = -int(_in.pop_front()[0])
		_peers.erase(gone)
		peer_disconnected.emit(gone)
		if gone == 1:
			_lost()
	if _status == CONNECTION_DISCONNECTED:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_CONNECTING and url == LOCAL_URL and Time.get_ticks_msec() - _tried_at > LOCAL_TRY_MSEC:
		_ws.close()  # (no relay on this PC: the public one)
		_next_url()
		return
	if st == WebSocketPeer.STATE_OPEN and not _said_hello:
		_said_hello = _ws.send(_hello) == OK
	if st == WebSocketPeer.STATE_CLOSED:
		if _status == CONNECTION_CONNECTING and refusal == "" and _next_url():
			return
		if _status == CONNECTION_CONNECTING and refusal == "" and _retries < 2:
			_retries += 1
			_urls = _all_urls.duplicate()
			if _next_url():
				return
		_lost()
		return
	while _ws.get_available_packet_count() > 0:
		_read(_ws.get_packet())
	_flush()


const MAX_BIG := 32 * 1024 * 1024  # the most one packet in pieces may add up to


func _read(m: PackedByteArray) -> void:
	if m.is_empty() or (m[0] in [DATA, DATA_PART, RAW, PEER_IN, PEER_OUT] and m.size() < 5) or (m[0] == WELCOME and m.size() < 9):
		return
	match m[0]:
		DATA, DATA_PART:
			var from := m.decode_u32(1)
			var body := m.slice(5)
			if m[0] == DATA_PART:
				if not _parts.has(from):
					_parts[from] = PackedByteArray()
				_parts[from].append_array(body)
				if _parts[from].size() > MAX_BIG:  # (nothing the game sends comes near it)
					_parts.erase(from)
					_disconnect_peer(from, true)
				return
			if _parts.has(from):
				var whole: PackedByteArray = _parts[from]
				_parts.erase(from)
				whole.append_array(body)
				body = whole
			_in.append([from, body])
		RAW:
			raw.emit(m.decode_u32(1), m.slice(5))
		PEER_IN:
			var id := m.decode_u32(1)
			_peers[id] = true
			peer_connected.emit(id)
		PEER_OUT:
			_in.append([-int(m.decode_u32(1))])
		ROOM:
			room_code = m.slice(5).get_string_from_ascii()
			_status = CONNECTION_CONNECTED
			room_ready.emit(room_code)
		WELCOME:
			_id = m.decode_u32(1)
			_status = CONNECTION_CONNECTED
			var n := m.decode_u32(5)
			for i in n:  # (the host first: Godot's "connected to server" comes from peer 1)
				var id := m.decode_u32(9 + 4 * i)
				_peers[id] = true
				peer_connected.emit(id)
		NOPE:
			var why = JSON.parse_string(m.slice(1).get_string_from_utf8())
			refusal = str(why.get("why", "refused")) if why is Dictionary else "refused"
			host_version = str(why.get("version", "")) if why is Dictionary else ""
			refused.emit(refusal, host_version)


## The connection is gone: every machine with it (Godot reports "connection failed" if it never opened).
func _lost() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	var was := _status
	_status = CONNECTION_DISCONNECTED
	lost.emit()
	if was == CONNECTION_CONNECTED:
		for id in _peers.keys():
			peer_disconnected.emit(id)
	_peers.clear()
	_ws.close()


## One of Net's own packets to `to` (0: everyone else), outside Godot's RPCs: a lockstep
## frame goes to every machine in one send, and is handed over the moment it arrives.
func send_raw(to: int, data: PackedByteArray) -> void:
	if _status != CONNECTION_CONNECTED:
		return
	var b := PackedByteArray([SEND_RAW, 0, 0, 0, 0])
	b.encode_s32(1, to)
	b.append_array(data)
	_out.append(b)
	_flush()


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var at := 0
	while true:
		var last := buffer.size() - at <= PIECE
		var piece := buffer.slice(at, at + PIECE) if not last or at > 0 else buffer
		var b := PackedByteArray([SEND if last else SEND_PART, 0, 0, 0, 0])
		b.encode_s32(1, _target)
		b.append_array(piece)
		_out.append(b)
		if last:
			break
		at += PIECE
	_flush()
	return OK


func _flush() -> void:
	while not _out.is_empty() and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN \
			and _ws.get_current_outbound_buffered_amount() + _out[0].size() <= OUT_CAP:
		if _ws.send(_out[0]) != OK:
			return
		_out.pop_front()


## Out to the socket now (Net.flush_now): a WebSocket writes what's queued only when it's polled.
func flush_now() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	_flush()
	_ws.poll()


func _get_available_packet_count() -> int:
	var n := 0
	for e in _in:
		if e.size() == 1:
			break
		n += 1
	return n


func _get_packet_script() -> PackedByteArray:
	return _in.pop_front()[1] if not _in.is_empty() and _in[0].size() == 2 else PackedByteArray()


func _get_packet_peer() -> int:
	return int(_in[0][0]) if not _in.is_empty() and _in[0].size() == 2 else 0


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE


func _get_max_packet_size() -> int:
	return 1 << 24


func _set_transfer_channel(_channel: int) -> void:
	pass


func _get_transfer_channel() -> int:
	return 0


func _set_transfer_mode(_mode: TransferMode) -> void:
	pass  # (everything is reliable and ordered over one websocket)


func _get_transfer_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE


func _set_target_peer(peer: int) -> void:
	_target = peer


func _is_server() -> bool:
	return _server


func _get_unique_id() -> int:
	return _id


func _close() -> void:
	_status = CONNECTION_DISCONNECTED
	_peers.clear()
	_in.clear()
	_ws.close()


func _disconnect_peer(peer: int, _force: bool) -> void:
	if _server and _peers.has(peer):
		var b := PackedByteArray([KICK, 0, 0, 0, 0])
		b.encode_u32(1, peer)
		_out.append(b)
		_flush()


func _get_connection_status() -> ConnectionStatus:
	return _status


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable


func _is_refusing_new_connections() -> bool:
	return _refuse


func _is_server_relay_supported() -> bool:
	return false  # (the relay itself does that: everyone can reach everyone)
