class_name WiiWeb extends RefCounted

## Wii Remotes in the browser build, over WebHID (Chrome and Edge on a computer). The page asks the
## remote for the same reports the PC download's helper does (tools/wiimote_helper/WiimoteHelper.cs) and
## WiimoteBridge reads them like the helper's packets, so the binds, the Controls page and joining all
## work the same. The remote has to be paired with the computer first (the download's wiimote_pair.exe,
## or the computer's own Bluetooth settings), and the browser asks once, after a click, which remote to
## use (Connect Wii Remote in the lobby's menu); after that the page finds it by itself.
## If the computer won't take the page's setup messages, the remote still sends its buttons: it plays
## held sideways (no Nunchuk).

const JS := """
(function(){
if (window.stackerzWii) return;
var W = {remotes: [], status: '', supported: !!(navigator.hid && window.isSecureContext)};
window.stackerzWii = W;
var FILTERS = [{vendorId: 0x057e, productId: 0x0306}, {vendorId: 0x057e, productId: 0x0330}];
function wait(ms){ return new Promise(function(r){ setTimeout(r, ms); }); }
function send(r, id, bytes){
	return r.dev.sendReport(id, new Uint8Array(bytes)).then(function(){ r.writes++; }).catch(function(){ r.fails++; });
}
function writeReg(r, addr, val){
	var b = [0x04, (addr >> 16) & 255, (addr >> 8) & 255, addr & 255, 1, val];
	while (b.length < 21) b.push(0);
	return send(r, 0x16, b);
}
function mode(r){ return send(r, 0x12, [0x04, 0x35]); }
function setUp(r){
	r.lastSetUp = Date.now();
	send(r, 0x11, [0x10 << Math.min(r.n, 3)]).then(function(){ return send(r, 0x15, [0x00]); }).then(function(){ return mode(r); });
}
function initExt(r){
	writeReg(r, 0xA400F0, 0x55).then(function(){ return wait(30); })
		.then(function(){ return writeReg(r, 0xA400FB, 0x00); }).then(function(){ return wait(30); })
		.then(function(){ return send(r, 0x17, [0x04, 0xA4, 0x00, 0xFA, 0x00, 0x06]); });
}
function onReport(r, e){
	var id = e.reportId, d = e.data;
	if (d.byteLength < 2) return;
	r.buttons = (d.getUint8(0) & 0x1F) | ((d.getUint8(1) & 0x9F) << 8);
	if (id == 0x20 && d.byteLength >= 6){
		r.battery = d.getUint8(5);
		r.ext = 0; r.extReady = false;
		if ((d.getUint8(2) & 0x02) != 0) initExt(r);
		mode(r);
		return;
	}
	if (id == 0x21 && d.byteLength >= 9){
		var failed = (d.getUint8(2) & 0x0F) != 0;
		r.ext = (!failed && d.getUint8(7) == 0xA4 && d.getUint8(8) == 0x20 && d.getUint8(5) == 0 && d.getUint8(6) == 0) ? 1 : 2;
		r.extReady = true;
		return;
	}
	if (id >= 0x30 && id <= 0x37){
		if (id != 0x35 && Date.now() - r.lastSetUp > 1000) setUp(r);
		if (id == 0x35 && d.byteLength >= 11 && r.ext == 1 && r.extReady){
			r.sx = d.getUint8(5); r.sy = d.getUint8(6);
			var nb = d.getUint8(10);
			r.nbtn = ((nb & 1) == 0 ? 2 : 0) | ((nb & 2) == 0 ? 1 : 0);
		} else if (id == 0x35){ r.sx = 128; r.sy = 128; r.nbtn = 0; }
		if (id != 0x30 && d.byteLength >= 5){ r.ax = d.getUint8(2); r.ay = d.getUint8(3); r.az = d.getUint8(4); }
	}
}
function add(dev){
	for (var i = 0; i < W.remotes.length; i++){
		var old = W.remotes[i];
		if (old.dev !== dev) continue;
		if (!dev.opened) dev.open().then(function(){ setUp(old); }).catch(function(){});  // (back after going to sleep)
		return;
	}
	var r = {dev: dev, n: W.remotes.length, buttons: 0, ext: 0, extReady: false, sx: 128, sy: 128, nbtn: 0, battery: 0, ax: 128, ay: 128, az: 154,
		lastSetUp: 0, writes: 0, fails: 0};
	W.remotes.push(r);
	(dev.opened ? Promise.resolve() : dev.open()).then(function(){
		dev.addEventListener('inputreport', function(e){ onReport(r, e); });
		setUp(r);
		W.status = 'Wii Remote ' + (r.n + 1) + ' connected';
	}).catch(function(err){ W.status = 'Could not open the Wii Remote: ' + err; });
}
W.connect = function(){
	if (!W.supported){ W.status = 'Wii Remotes in the browser need Chrome or Edge on a computer'; return; }
	navigator.hid.requestDevice({filters: FILTERS}).then(function(list){
		if (!list.length) W.status = 'No Wii Remote picked';
		list.forEach(add);
	}).catch(function(err){ W.status = 'The browser said no (' + err.name + '): click the button, or press Enter on it'; });
};
W.poll = function(){
	var out = [];
	for (var i = 0; i < W.remotes.length; i++){
		var r = W.remotes[i];
		if (!r.dev.opened) continue;
		out.push([r.n, r.extReady ? r.ext : 0, r.buttons, r.sx, r.sy, r.nbtn, r.battery, r.ax, r.ay, r.az].join(','));
	}
	return out.join(';');
};
W.take_status = function(){ var s = W.status; W.status = ''; return s; };
if (W.supported){
	navigator.hid.getDevices().then(function(list){ list.forEach(function(d){ if (d.vendorId == 0x057e) add(d); }); });
	navigator.hid.addEventListener('connect', function(e){ if (e.device.vendorId == 0x057e) add(e.device); });
}
})();
"""

static var _installed := false
static var _frame := -1


static func active() -> bool:
	return OS.has_feature("web")


## Puts the reader in the page (once).
static func install() -> void:
	if _installed or not active():
		return
	_installed = true
	JavaScriptBridge.eval(JS, true)


## Can this browser read Wii Remotes at all?
static func supported() -> bool:
	install()
	return active() and bool(JavaScriptBridge.eval("!!(window.stackerzWii && window.stackerzWii.supported)", true))


## The browser's "pick a device" box (it needs a click or a key press just before).
static func connect_remote() -> void:
	install()
	JavaScriptBridge.eval("window.stackerzWii && window.stackerzWii.connect()", true)


## What happened since last asked ("" if nothing): connected, or why not.
static func take_status() -> String:
	if not active() or not _installed:
		return ""
	return str(JavaScriptBridge.eval("window.stackerzWii ? window.stackerzWii.take_status() : ''", true))


## The remotes as WiimoteBridge keeps them (once a frame): remote number -> its state.
static func read_into(state: Dictionary) -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	install()
	var now := Time.get_ticks_msec()
	var text := str(JavaScriptBridge.eval("window.stackerzWii ? window.stackerzWii.poll() : ''", true))
	var prev := state.duplicate()
	state.clear()
	for part in text.split(";", false):
		var v := part.split(",")
		if v.size() < 7:
			continue
		var old: Dictionary = prev.get(int(v[0]), {})
		state[int(v[0])] = {ext = int(v[1]), buttons = int(v[2]), sx = int(v[3]), sy = int(v[4]), nbtn = int(v[5]),
			battery = int(v[6]), seen = now}
		if v.size() >= 10:
			WiimoteBridge.take_accel(state[int(v[0])], old, int(v[7]), int(v[8]), int(v[9]))
