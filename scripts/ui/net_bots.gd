class_name NetBots extends RefCounted

## Online, the Bots page is this machine's alone, like Controls: it opens over the game (which carries
## on) for the player who picked it, steered by their own controller - which sends nothing to the
## others meanwhile (Lockstep.muted), so their player waits - and each change goes to every machine as
## a roster change (Net.roster_event). `host` is the World or the WorldMap.

var host: Node
var page: BotsPage
var device := 0
var _layer: CanvasLayer


func _init(p_host: Node) -> void:
	host = p_host


func is_open() -> bool:
	return page != null


## `on_bot`: the page of the bot with this device, straight away.
func open(slot: int, on_bot := -1) -> void:
	if page != null:
		return
	device = int(host._devices.get(slot, 0))
	page = BotsPage.new(host, slot)
	if on_bot >= 0:
		page.panel.show_bot(RosterEvents.slot_of(1, on_bot))
	_layer = CanvasLayer.new()
	_layer.layer = host.hud.layer + 1
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.add_child(page)
	host.add_child(_layer)
	if host.lockstep != null:
		host.lockstep.muted[device] = true
	host._hub.prime(device)
	Sfx.play(&"ui_confirm")


## Every frame (it's this machine's own page: the controller itself, not the synced input).
func step(dt: float) -> void:
	if page == null:
		return
	if page.step(host._hub.poll(device), dt):
		close()


func close() -> void:
	if page == null:
		return
	_layer.queue_free()
	page = null
	_layer = null
	if host.lockstep != null:
		host.lockstep.muted.erase(device)


## The roster changed: the page shows it (and follows its opener, whose slot may have moved).
func refresh() -> void:
	if page == null:
		return
	var s := RosterEvents.slot_of(Net.my_peer(), device)
	if s < 0:
		close()
		return
	page.me = s
	page.panel.rebuild()
