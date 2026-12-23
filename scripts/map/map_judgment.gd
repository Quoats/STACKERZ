class_name MapJudgment extends Node3D

## The end of the road: the Great White Throne on World 1 (Revelation 20:11). Its gate opens once the Deceiver is
## beaten and the whole Armor of God is found. The party stands before it together; each one's Book is opened and
## their Light and Dark read out. Whatever good was done, every heart ends up burdened and chained ("everyone has
## sinned"), and no good deed can lift it. Then the cross rises: Jesus died for our sins, and we're saved by grace
## through faith, not by works. Each player chooses with their own free will - "I believe" or "Not yet" - and the
## chains of those who believe fall away. Those who say "not yet" may come back any time: the door stays open.
## In the sim (WorldMap._tick: step), so it plays the same on every machine online; words, voice and models are
## presentation.

const GATE_R := 3.4          # the circle in front of the throne the party gathers in
const GATHER := 1.5          # everyone in it together this long: it begins
const FRONT := 4.4           # where the party stands, ahead of the throne
const CHOOSE_GRACE := 6.0    # after the last choice, this long to change a "not yet"
const ALL_SAVED_WAIT := 2.5
const PROMPT := "Do you believe that Jesus died for your sins and rose again?\nJump: I believe          Grab: Not yet"

const OPENED := ["I saw the dead, both great and small, standing before God's throne. And the books were opened, including the Book of Life.", "Revelation 20:12"]
const WAGES := ["For the wages of sin is death, but the free gift of God is eternal life through Christ Jesus our Lord.", "Romans 6:23"]
const FOOLING := ["If we claim we have no sin, we are only fooling ourselves and not living in the truth.", "1 John 1:8"]
const ALL_SINNED := ["For everyone has sinned; we all fall short of God's glorious standard.", "Romans 3:23"]
const SO_LOVED := ["For this is how God loved the world: He gave his one and only Son, so that everyone who believes in him will not perish but have eternal life.", "John 3:16"]
const WHILE_SINNERS := ["But God showed his great love for us by sending Christ to die for us while we were still sinners.", "Romans 5:8"]
const BY_GRACE := ["God saved you by his grace when you believed. And you can't take credit for this; it is a gift from God. Salvation is not a reward for the good things we have done, so none of us can boast about it.", "Ephesians 2:8-9"]
const KNOCK := ["Look! I stand at the door and knock. If you hear my voice and open the door, I will come in, and we will share a meal together as friends.", "Revelation 3:20"]
const THE_WAY := ["I am the way, the truth, and the life. No one can come to the Father except through me.", "John 14:6"]
const NARROW := ["But the gateway to life is very narrow and the road is difficult, and only a few ever find it.", "Matthew 7:14"]

var faith: MapFaith
var world: Node
var map: MapData
var at := Vector3.ZERO       # the throne's foot
var open := false            # the gate: the Deceiver beaten and the whole armor found
var armed := true            # (after it ends: everyone steps out of the circle before it can begin again)
var gather_t := 0.0
var stage := ""              # "" (waiting), "beats", "choose", "end"
var beats: Array = []        # [seconds, words shown, fx ("", "open", "all", "dark", "cross", "free"), slot]
var i := 0
var t := 0.0
var order: Array[int] = []   # the party's slots, as they come before the throne
var chained: Dictionary = {} # slot -> links: the weight they carry
var chose: Dictionary = {}   # slot -> 1 believes, 0 not yet
var since := 0.0             # seconds since the last choice
var _prompt_t := 0.0

var _t := 0.0
var _words: Label3D
var _beam: Node3D            # the scales' beam (tips to the dark as each Book is read)
var _cross: Node3D
var _doors: Array[Node3D] = []
var _glow: Node3D
var _chains: Dictionary = {} # slot -> its chain ring
var _shown := -1             # the beat whose words are showing


func _init(p_faith: MapFaith, p_at: Vector3) -> void:
	faith = p_faith
	world = p_faith.world
	map = p_faith.map
	at = p_at
	name = "Judgment"
	open = open_now()


func _ready() -> void:
	_model()


static func open_now() -> bool:
	return Session.faith_flag("deceiver") and Session.faith_count("armor", 6) == 6


func front() -> Vector3:
	return at + Vector3(0, 0, FRONT)


func active() -> bool:
	return stage != ""


# ============================================================================
# The sim
# ============================================================================

## Waiting (MapFaith.tick): the gate opens with the armor and the Deceiver; the whole party in the circle together a
## moment, and it begins.
func tick(dt: float) -> void:
	open = open_now()
	var party := faith.party()
	var inside := 0
	for p in party:
		if MapFaith._flat(p.global_position, front()) < GATE_R and absf(p.global_position.y - at.y) < 3.0:
			inside += 1
	if inside == 0:
		armed = true
	if not open or not armed or party.is_empty() or inside < party.size():
		gather_t = 0.0
		return
	gather_t += dt
	if gather_t >= GATHER:
		start()


func start() -> void:
	gather_t = 0.0
	armed = false
	stage = "beats"
	i = 0
	t = 0.0
	chained.clear()
	chose.clear()
	order.clear()
	for p in faith.party():
		order.append(p.slot)
	beats = [[7.0, "Before the great white throne, every Book is opened.\n%s" % Scripture.line(OPENED), "", -1]]
	for slot in order:
		var d: Array = Session.faith_deeds(slot)
		var light := int(d[0])
		var dark := int(d[1])
		var head := "%s's Book is opened.   Light: %d     Dark: %d" % [Session.tag_of(slot), light, dark]
		if dark > light:
			beats.append([10.0, "%s\n%s chose the way of the Dark. The scale falls hard.\n%s" % [head, Session.tag_of(slot), Scripture.line(WAGES)], "open", slot])
		elif dark == 0:
			beats.append([7.5, "%s\nNot one dark deed written - and yet:\n%s" % [head, Scripture.line(FOOLING)], "open", slot])
		else:
			beats.append([6.5, "%s\nAll that good - and still the scale falls. Good deeds can't wash away the dark." % head, "open", slot])
	beats.append([7.0, "Every heart is burdened. No one is righteous - not even one.\n%s" % Scripture.line(ALL_SINNED), "all", -1])
	beats.append([5.0, "No good deed was ever enough to lift it. Only One could.", "dark", -1])
	beats.append([9.0, Scripture.line(SO_LOVED), "cross", -1])
	beats.append([7.5, Scripture.line(WHILE_SINNERS), "cross", -1])
	beats.append([11.0, Scripture.line(BY_GRACE), "cross", -1])
	_line_up()
	_begin_beat()


## Before the throne in rows, facing it.
func _line_up() -> void:
	var n := order.size()
	for k in n:
		var p := _player(order[k])
		if p == null:
			continue
		var row := k / 6
		var in_row := mini(n - row * 6, 6)
		var spot := front() + Vector3((float(k % 6) - float(in_row - 1) * 0.5) * 1.1, 0, float(row) * 1.3)
		var c := map.cell_of(spot)
		if map.has_land(c.x, c.y):
			spot.y = map.cell_top(c).y
		else:
			spot = p.global_position - Vector3(0, MapPlayer.FEET, 0)
		p.global_position = spot + Vector3(0, MapPlayer.FEET, 0)
		p.velocity = Vector3.ZERO
		p.face_dir = Vector3(0, 0, -1)


## WorldMap._tick while it plays: the beats in turn, then each one's choice; nobody walks off.
func step(dt: float) -> void:
	if stage == "choose":
		_choose_tick(dt)
	else:
		t += dt
		if i < beats.size() and t >= maxf(float(beats[i][0]), Voice.seconds(str(beats[i][1]))):  # (its words up till they're read)
			i += 1
			t = 0.0
			if i < beats.size():
				_begin_beat()
		if i >= beats.size():
			if stage == "beats":
				stage = "choose"
				since = 0.0
				_prompt_t = 0.0
				Voice.say(PROMPT.get_slice("\n", 0), "throne")
			else:
				_finish()
	for p: MapPlayer in world.players:
		p.input = InputFrame.empty()
		p.velocity = Vector3.ZERO


func _begin_beat() -> void:
	var b: Array = beats[i]
	match str(b[2]):
		"open":
			var slot := int(b[3])
			var d: Array = Session.faith_deeds(slot)
			chained[slot] = clampi(int(d[1]), 1, 8) + (3 if int(d[1]) > int(d[0]) else 0)
			Sfx.play(&"bump", at, 0.6)
		"all":
			for slot in order:
				if not chained.has(slot):
					chained[slot] = 1
			Sfx.play(&"bump", at, 0.5)
		"cross":
			Sfx.play(&"secret", at, 0.8)
	Voice.say(str(b[1]), "throne")


func _choose_tick(dt: float) -> void:
	since += dt
	_prompt_t -= dt
	for slot in order:
		var p := _player(slot)
		if p == null:
			continue
		if p.input.just(InputFrame.JUMP) and int(chose.get(slot, -1)) != 1:
			_believe(slot)
		elif p.input.just(InputFrame.GRAB) and not chose.has(slot):
			chose[slot] = 0
			since = 0.0
			faith._say("%s: not yet.\n%s" % [Session.tag_of(slot), Scripture.line(KNOCK)], 6.0, false,
				"%s: not yet. %s. %s" % [Session.tag_of(slot), KNOCK[1], KNOCK[0]])
	if _prompt_t <= 0.0:
		_prompt_t = 7.0
		faith._say(PROMPT, 7.0)
	var all_chose := true
	var all_saved := true
	for slot in order:
		all_chose = all_chose and chose.has(slot)
		all_saved = all_saved and int(chose.get(slot, -1)) == 1
	if all_chose and (since >= CHOOSE_GRACE or (all_saved and since >= ALL_SAVED_WAIT)):
		_ending()


func _believe(slot: int) -> void:
	chose[slot] = 1
	since = 0.0
	chained.erase(slot)
	(Session.faith.get("burden", {}) as Dictionary).erase(slot)
	var saved: Dictionary = Session.faith.get("saved", {})
	saved[slot] = 1
	Session.faith["saved"] = saved
	Session._save_faith()
	var p := _player(slot)
	if p != null:
		Sfx.play(&"powerup", p.global_position, 1.1)
		Vfx.spawn("sparkle", p.global_position + Vector3.UP, -1, {scale = 2.0})
	SoulLight.lift(slot, SoulLight.LIFT_MAX)
	faith._say("%s believes! The chains fall away.\nForgiven - by grace, through faith in Jesus." % Session.tag_of(slot), 4.0,
		false, "%s believes. The chains fall away." % Session.tag_of(slot))


func _ending() -> void:
	stage = "end"
	i = 0
	t = 0.0
	beats = []
	var any_saved := false
	var waiting: Array[String] = []
	for slot in order:
		if int(chose.get(slot, -1)) == 1:
			any_saved = true
		else:
			waiting.append(Session.tag_of(slot))
	if any_saved:
		beats.append([7.0, "\"It is finished!\" - John 19:30\nThe chains are broken. Jesus saves - because Jesus is love.", "free", -1])
	if not waiting.is_empty():
		beats.append([7.0, "%s: not yet. The door stays open - come back before the throne any time.\n%s" % [", ".join(waiting), Scripture.line(KNOCK)], "", -1])
	beats.append([8.0, Scripture.line(THE_WAY), "free", -1])
	beats.append([10.0, "THE END - and the beginning.\nKeep walking in the Light: pray, read the Bible, and talk with your family about Jesus.", "free", -1])
	_begin_beat()


func _finish() -> void:
	for slot in order:  # (a "not yet" goes on with the burden it came with)
		if int(chose.get(slot, -1)) != 1:
			var burden: Dictionary = Session.faith.get("burden", {})
			burden[slot] = [0, 0]
			Session.faith["burden"] = burden
	Session.faith_set_flag("judged")
	stage = ""
	beats = []
	chained.clear()
	chose.clear()
	order.clear()


func _player(slot: int) -> MapPlayer:
	for p: MapPlayer in world.players:
		if p.slot == slot:
			return p
	return null


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([int(open), int(armed), gather_t, ["", "beats", "choose", "end"].find(stage), i, t, since, beats.size()])
	for d: Dictionary in [chained, chose]:
		var keys := d.keys()
		keys.sort()
		for k in keys:
			v.append_array(PackedFloat64Array([k, d[k]]))
	return v


# ============================================================================
# Presentation
# ============================================================================

func fx() -> String:
	return str(beats[i][2]) if active() and i < beats.size() else ""


func _process(delta: float) -> void:
	_t += delta
	# the gate's doors: shut until it opens; wide while the throne's in session
	for k in _doors.size():
		var want := (0.0 if not open else 1.45) * (1.0 if k == 0 else -1.0)
		_doors[k].rotation.y = lerpf(_doors[k].rotation.y, want, minf(delta * 2.0, 1.0))
	# the words over the throne
	if active() and stage != "choose" and i < beats.size():
		if _shown != i:
			_shown = i
			_words.text = str(beats[i][1])
	elif stage == "choose":
		_words.text = PROMPT
		_shown = -1
	else:
		_shown = -1
		_words.text = "The Great White Throne\n%s" % (("Stand here together to come before it.\n" if open else
			"Its gate opens when the Deceiver is beaten and the whole Armor of God is found.\n") + Scripture.line(NARROW))
	# the scales: they tip further to the dark with each Book opened; level again as the chains fall
	var weight := 0.0
	for slot in chained:
		weight += float(chained[slot])
	_beam.rotation.z = lerpf(_beam.rotation.z, clampf(weight * 0.05, 0.0, 0.42), minf(delta * 2.0, 1.0))
	# the cross rises behind the throne, in light
	var cross_up := stage == "choose" or fx() == "cross" or (stage == "end")
	_cross.position.y = lerpf(_cross.position.y, 0.0 if cross_up else -9.0, minf(delta * 0.8, 1.0))
	_cross.visible = _cross.position.y > -8.5
	_glow.scale = Vector3.ONE * lerpf(_glow.scale.x, 0.35 if fx() in ["all", "dark"] else 1.0, minf(delta * 1.5, 1.0))
	# each one's chains
	for slot in _chains.keys():
		if not chained.has(slot):
			var c: Node3D = _chains[slot]
			Vfx.spawn("sparkle", c.global_position, -1, {scale = 1.2})
			c.queue_free()
			_chains.erase(slot)
	for slot in chained:
		var p := _player(int(slot))
		if p == null:
			continue
		var ring: Node3D = _chains.get(slot)
		if ring == null:
			ring = _chain_ring(int(chained[slot]))
			add_child(ring)
			_chains[slot] = ring
		ring.global_position = p.global_position + Vector3(0, -0.15, 0)
		ring.rotation.y = _t * 0.3


func _chain_ring(links: int) -> Node3D:
	var ring := Node3D.new()
	var rings := clampi(1 + links / 4, 1, 3)
	for r in rings:
		var n := 10
		for k in n:
			var ang := TAU * float(k) / float(n) + float(r) * 0.3
			var link := Node3D.new()
			link.position = Vector3(cos(ang) * 0.5, 0.15 + float(r) * 0.35, sin(ang) * 0.5)
			link.rotation = Vector3(0, -ang, PI * 0.5 * float(k % 2))
			ring.add_child(link)
			faith._part(link, MapBuilder._slab(Vector3(0.16, 0.05, 0.1)), Vector3(0, 0.05, 0), Color(0.22, 0.2, 0.24))
			faith._part(link, MapBuilder._slab(Vector3(0.16, 0.05, 0.1)), Vector3(0, -0.05, 0), Color(0.16, 0.14, 0.18))
	faith._part(ring, MapBuilder._ball(0.16, 0.32), Vector3(0.55, 0.0, 0.0), Color(0.12, 0.1, 0.14))
	return ring


## The Great White Throne: a white dais of three steps; the throne, empty, white and gold, shining; a rainbow over
## it (Revelation 4:3); the Book of Life open on a lectern; the scales; the narrow gate ahead of it; and the cross
## waiting under the ground to rise behind it.
func _model() -> void:
	var white := Color(0.97, 0.96, 0.93)
	var gold := Color(1.0, 0.82, 0.35)
	var root := Node3D.new()
	root.position = at
	add_child(root)
	for k in 3:  # the dais
		var w := 5.2 - float(k) * 0.9
		faith._part(root, MapBuilder._slab(Vector3(w, 0.22, w)), Vector3(0, 0.11 + float(k) * 0.22, 0), white.darkened(0.04 * float(2 - k)))
		faith._part(root, MapBuilder._slab(Vector3(w + 0.04, 0.04, 0.06)), Vector3(0, 0.22 + float(k) * 0.22, w * 0.5), gold)
	var seat := Vector3(0, 0.66, -0.4)  # the throne
	faith._part(root, MapBuilder._slab(Vector3(1.4, 0.5, 1.1)), seat + Vector3(0, 0.25, 0), white, Vector3.ZERO, true)
	faith._part(root, MapBuilder._slab(Vector3(1.4, 2.4, 0.25)), seat + Vector3(0, 1.4, -0.45), white, Vector3.ZERO, true)
	faith._part(root, MapBuilder._slab(Vector3(1.5, 0.1, 0.3)), seat + Vector3(0, 2.62, -0.45), gold, Vector3.ZERO, true)
	faith._part(root, MapBuilder._ball(0.16, 0.32), seat + Vector3(0, 2.8, -0.45), gold, Vector3.ZERO, true)
	for s in [-1.0, 1.0]:
		faith._part(root, MapBuilder._slab(Vector3(0.22, 0.4, 1.0)), seat + Vector3(s * 0.8, 0.7, 0), white, Vector3.ZERO, true)
		faith._part(root, MapBuilder._slab(Vector3(0.26, 0.06, 1.04)), seat + Vector3(s * 0.8, 0.92, 0), gold)
		faith._part(root, MapBuilder._slab(Vector3(0.1, 2.2, 0.1)), seat + Vector3(s * 0.62, 1.4, -0.3), gold)
	var bow := [Color(0.9, 0.25, 0.25), Color(1.0, 0.6, 0.2), Color(1.0, 0.9, 0.3), Color(0.35, 0.8, 0.4),
		Color(0.3, 0.6, 1.0), Color(0.4, 0.35, 0.9), Color(0.7, 0.4, 0.9)]
	for band in bow.size():  # the rainbow, round the throne
		var r := 3.0 - float(band) * 0.16
		for k in 13:
			var ang := PI * float(k) / 12.0
			faith._part(root, MapBuilder._slab(Vector3(0.18, 0.16, 0.14)), Vector3(cos(ang) * r, 0.7 + sin(ang) * r, -1.1),
				bow[band], Vector3(0, 0, ang), true)
	_glow = MapFaith.Glow.new(7.0, Color(1.0, 0.95, 0.8), 0.6)
	_glow.position = Vector3(0, 2.2, -0.6)
	root.add_child(_glow)
	# the Book of Life on its lectern (left) and the scales (right)
	var lect := Vector3(-2.0, 0.66, 1.2)
	faith._part(root, MapBuilder._slab(Vector3(0.14, 0.9, 0.14)), lect + Vector3(0, 0.45, 0), gold.darkened(0.3))
	faith._part(root, MapBuilder._slab(Vector3(0.6, 0.06, 0.45)), lect + Vector3(0, 0.92, 0), gold.darkened(0.2), Vector3(0.35, 0, 0))
	for s in [-1.0, 1.0]:
		faith._part(root, MapBuilder._slab(Vector3(0.27, 0.03, 0.38)), lect + Vector3(s * 0.14, 0.98, 0), Color(0.99, 0.97, 0.9), Vector3(0.35, 0, -s * 0.12))
	faith._part(root, MapBuilder._slab(Vector3(0.03, 0.04, 0.4)), lect + Vector3(0, 0.98, 0), Color(0.75, 0.1, 0.1), Vector3(0.35, 0, 0))
	var sc := Vector3(2.0, 0.66, 1.2)
	faith._part(root, MapBuilder._cyl(0.05, 0.05, 1.5, 8), sc + Vector3(0, 0.75, 0), gold)
	faith._part(root, MapBuilder._cyl(0.25, 0.3, 0.1, 10), sc + Vector3(0, 0.05, 0), gold.darkened(0.2))
	_beam = Node3D.new()
	_beam.position = sc + Vector3(0, 1.5, 0)
	root.add_child(_beam)
	faith._part(_beam, MapBuilder._slab(Vector3(1.4, 0.06, 0.06)), Vector3.ZERO, gold)
	for s in [-1.0, 1.0]:  # (the left pan the Dark's, the right the Light's)
		faith._part(_beam, MapBuilder._slab(Vector3(0.02, 0.5, 0.02)), Vector3(s * 0.66, -0.25, 0), gold)
		faith._part(_beam, MapBuilder._cyl(0.22, 0.16, 0.06, 10), Vector3(s * 0.66, -0.52, 0),
			Color(0.25, 0.15, 0.32) if s < 0.0 else Color(1.0, 0.92, 0.6), Vector3.ZERO, s > 0.0)
	# the narrow gate, ahead of the throne
	var gate := Vector3(0, 0, 2.9)
	for s in [-1.0, 1.0]:
		faith._part(root, MapBuilder._slab(Vector3(0.3, 2.6, 0.3)), gate + Vector3(s * 0.75, 1.3, 0), white)
		faith._part(root, MapBuilder._ball(0.18, 0.36), gate + Vector3(s * 0.75, 2.72, 0), gold, Vector3.ZERO, true)
		var hinge := Node3D.new()
		hinge.position = gate + Vector3(s * 0.6, 0, 0)
		root.add_child(hinge)
		faith._part(hinge, MapBuilder._slab(Vector3(0.6, 2.0, 0.08)), Vector3(-s * 0.3, 1.05, 0), gold.darkened(0.1))
		for b in 3:
			faith._part(hinge, MapBuilder._slab(Vector3(0.04, 1.9, 0.1)), Vector3(-s * (0.12 + 0.18 * float(b)), 1.05, 0), white)
		_doors.append(hinge)
	faith._part(root, MapBuilder._slab(Vector3(1.9, 0.22, 0.34)), gate + Vector3(0, 2.6, 0), white)
	# the cross: rises behind the throne, shining
	_cross = Node3D.new()
	_cross.position = Vector3(0, -9.0, 0)
	_cross.visible = false
	root.add_child(_cross)
	var wood := Color(0.52, 0.34, 0.2)
	faith._part(_cross, MapBuilder._slab(Vector3(0.5, 6.0, 0.4)), Vector3(0, 3.0, -2.6), wood)
	faith._part(_cross, MapBuilder._slab(Vector3(3.0, 0.45, 0.4)), Vector3(0, 4.6, -2.6), wood)
	faith._part(_cross, MapBuilder._slab(Vector3(0.12, 5.6, 0.05)), Vector3(0.12, 3.0, -2.38), wood.darkened(0.2))
	faith._part(_cross, MapBuilder._slab(Vector3(2.8, 0.1, 0.05)), Vector3(0, 4.72, -2.38), wood.darkened(0.2))
	var cg := MapFaith.Glow.new(9.0, Color(1.0, 0.92, 0.7), 0.85)
	cg.position = Vector3(0, 4.2, -2.4)
	_cross.add_child(cg)
	_words = faith._words(root, Vector3(0, 5.6, 0), "", 22)
	MapFaith.merge_parts(root, [_beam, _cross] + _doors)  # (the still parts: two meshes, not 130; what moves stays apart)
