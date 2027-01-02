extends Node

## Autoload "Sfx": fire-and-forget sound effects.
## Presentation only. Gameplay code calls play() and never reads anything back,
## so sounds can't change the simulation or break online sync. Pitch variation
## uses this node's own RNG, never the global one.
##
## World sounds (given a position) pan left/right by where they are on screen, and fade a little with how far
## they are from the middle of it (a level's): something across the stage is quieter than something by you.
## On the 3D world map (a Vector3 position) they're true 3D sounds, heard from the camera: they come from
## their direction and fade with distance. UI sounds (no position) play centered. With 12 players, identical sounds that
## fire on the same frame are merged, and each sound is capped at a few voices.

const DIR := "res://assets/sfx/"
const BUS := &"SFX"
const WORLD_VOICES := 24
const WORLD3D_VOICES := 24
const UI_VOICES := 6
## A level (2D): full volume near the middle of the screen, fading to nothing this far from it (px).
const FAR_2D := 3200.0
const FADE_2D := 0.9
## ...but what's this near one of this machine's own players is never heard from further than NEAR_2D off the middle:
## someone left behind, off the screen, still hears their own steps.
const OWN_2D := 420.0
const NEAR_2D := 1400.0
## The 3D map: full volume within UNIT_3D of the camera (it sits ~14 units from the players), quieter past
## it (inverse distance), silent past FAR_3D.
const UNIT_3D := 11.0
const FAR_3D := 70.0
const SAME_SOUND_GAP_MS := 30   # a repeat within this window is dropped
const MAX_COPIES := 4           # voices one sound may use at once

## name -> [volume dB, pitch jitter]
const MIX := {
	"mount_lizard_sprint": [-6.0, 0.25], "mount_lizard_pound": [-3.0, 0.1],
	"mount_yak_sprint": [-6.0, 0.25], "mount_yak_pound": [-3.0, 0.1],
	"mount_bat_sprint": [-6.0, 0.25], "mount_bat_pound": [-3.0, 0.1],
	"mount_horse_sprint": [-6.0, 0.25], "mount_horse_pound": [-3.0, 0.1],
	"mount_turtle_sprint": [-6.0, 0.25], "mount_turtle_pound": [-3.0, 0.1],
	"mount_camel_sprint": [-6.0, 0.25], "mount_camel_pound": [-3.0, 0.1],
	"mount_saucer_sprint": [-6.0, 0.25], "mount_saucer_pound": [-3.0, 0.1],
	"jump": [-7.0, 0.06], "double_jump": [-6.0, 0.04], "land": [-8.0, 0.1], "land_hard": [-3.0, 0.05],
	"skid": [-6.0, 0.08], "spin": [-6.0, 0.05], "grab": [-4.0, 0.05], "throw": [-3.0, 0.05],
	"bounce": [-5.0, 0.06], "ride": [-5.0, 0.08], "dismount": [-5.0, 0.05], "bump": [-4.0, 0.08],
	"item_appear": [-3.0, 0.0], "powerup": [-2.0, 0.0], "star": [-2.0, 0.0], "checkpoint": [-2.0, 0.0],
	"goal": [-1.0, 0.0], "clear": [-1.0, 0.0], "fall": [-3.0, 0.0], "respawn": [-6.0, 0.0],
	"ui_move": [-6.0, 0.0], "ui_confirm": [-4.0, 0.0], "ui_back": [-4.0, 0.0], "join": [-3.0, 0.0],
	"ready": [-3.0, 0.0], "pause": [-3.0, 0.0], "start": [-2.0, 0.0], "beep": [-5.0, 0.0],
	"stomp": [-3.0, 0.08], "kick": [-3.0, 0.06], "hurt": [-2.0, 0.0], "die": [-2.0, 0.0],
	"coin": [-6.0, 0.0], "medal": [-1.0, 0.0], "rescue": [-1.0, 0.0], "switch": [-3.0, 0.0],
	"gate": [-4.0, 0.0], "spring": [-4.0, 0.05], "cannon": [-5.0, 0.05], "thud": [-2.0, 0.05],
	"boss_hit": [-1.0, 0.0], "boss_down": [0.0, 0.0], "roar": [-2.0, 0.0], "talk": [-9.0, 0.15],
	"pipe": [-3.0, 0.0], "secret": [-2.0, 0.0], "bubble": [-4.0, 0.05], "pop": [-3.0, 0.1],
	"lens_open": [-5.0, 0.03], "lens_tick": [-4.0, 0.0], "lens_break": [-1.0, 0.04],
	"bubble_swoosh": [-7.0, 0.08], "bubble_bonk": [-6.0, 0.08],
	"one_up": [-1.0, 0.0], "lose": [-1.0, 0.0], "game_over": [0.0, 0.0], "pound": [-2.0, 0.05],
	"mount": [-3.0, 0.0], "flutter": [-7.0, 0.1], "cheer": [-8.0, 0.15], "crumble": [-4.0, 0.1],
	"bumper": [-4.0, 0.06], "boom": [-1.0, 0.05], "snort": [-5.0, 0.1], "puff": [-4.0, 0.08],
	"beam_out": [-3.0, 0.0], "beam_in": [-3.0, 0.0], "tp_join": [-3.0, 0.0], "tp_leave": [-3.0, 0.0],
	"wall_slide": [-12.0, 0.12], "wall_jump": [-5.0, 0.05], "fireball": [-6.0, 0.08], "hammer": [-5.0, 0.06],
	"jet": [-10.0, 0.1], "coins_lost": [-3.0, 0.0], "boss_sting": [-2.0, 0.0], "pound_jump": [-4.0, 0.04], "roll_boost": [-7.0, 0.08], "bonk": [-4.0, 0.05], "sprint_on": [-13.0, 0.05], "alarm": [-8.0, 0.2], "zap": [-4.0, 0.08],
	"stump_thwomp": [-1.0, 0.03], "twin_split": [-2.0, 0.0],
	"seed_acorn": [-4.0, 0.02], "seed_pinecone": [-4.0, 0.02], "seed_pip": [-4.0, 0.02], "seed_ember": [-5.0, 0.02],
	"seed_cactus": [-4.0, 0.02], "seed_coconut": [-4.0, 0.02], "seed_date": [-4.0, 0.02], "seed_spore": [-4.0, 0.02],
	"sync_start": [-5.0, 0.03], "sync_up": [-6.0, 0.0], "sync_full": [-3.0, 0.0], "sync_stop": [-6.0, 0.03],
}

var volume_db := 0.0:
	set(v):
		volume_db = v
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS), v)

## Splitscreen in 3D: where each view hears from, the first the listener's own (WorldMap.hear_from; empty: one view).
var ears: Array[Transform3D] = []
## In a level: where this machine's own players are (World, each frame).
var own_2d: Array[Vector2] = []

var _streams: Dictionary = {}   # name -> AudioStream
var _last_ms: Dictionary = {}   # name -> ticks_msec of last play
var _world: Array[AudioStreamPlayer2D] = []
var _world3d: Array[AudioStreamPlayer3D] = []
var _ui: Array[AudioStreamPlayer] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	HitchLog.mark("sfx starts")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, &"Master")
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -0.5
		AudioServer.add_bus_effect(idx, limiter)
	for n in MIX:
		var s := load(DIR + n + ".wav") as AudioStream
		if s != null:
			_streams[n] = s
	for i in WORLD_VOICES:
		var p := AudioStreamPlayer2D.new()
		p.bus = BUS
		p.attenuation = FADE_2D      # shared camera: everyone hears it, panned, softer the further off
		p.max_distance = FAR_2D
		_world.append(p)
		add_child(p)
	for i in WORLD3D_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = BUS
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = UNIT_3D
		p.max_distance = FAR_3D
		p.panning_strength = 1.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		_world3d.append(p)
		add_child(p)
	for i in UI_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		_ui.append(p)
		add_child(p)


func _exit_tree() -> void:
	for p in _world + _ui + _world3d:
		p.stop()
		p.stream = null
	_streams.clear()
	# Static caches would otherwise outlive the engine and print leak warnings.
	Art.clear_cache()
	LuckyArt.clear_cache()
	Catalog.clear_cache()
	SpriteLibrary.clear_cache()
	MapBuilder.clear_cache()
	Lighting.clear_cache()
	EditorStyle.clear_cache()


## Play a sound. Pass a world position for a panned in-game sound, or nothing for UI.
## A positioned sound also plays its effect (Vfx.EVENTS) unless `effect` is false
## (Vfx.sound: a player's own, in their look).
## `db`: louder or softer than its MIX level, this once (an enemy's attack is a little under a player's own).
var hush := false  # (a click's way through a menu: only where it lands is heard - InputFrame.steps)


func play(sound: StringName, at: Variant = null, pitch := 1.0, effect := true, db := 0.0) -> void:
	if hush:
		return
	if effect and at != null:
		Vfx.on_sound(sound, at)
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(sound, -100000)) < SAME_SOUND_GAP_MS:
		return
	_last_ms[sound] = now
	var mix: Array = MIX.get(sound, [0.0, 0.0])
	var jitter: float = mix[1]
	var final_pitch := pitch * (1.0 + _rng.randf_range(-jitter, jitter))
	if at is Vector2:
		var p := _voice(_world, stream) as AudioStreamPlayer2D
		if p == null:
			return
		p.global_position = heard_at_2d(at, get_viewport().get_canvas_transform().affine_inverse() * (get_viewport().get_visible_rect().size * 0.5))
		_start(p, stream, mix[0] + db, final_pitch)
	elif at is Vector3 and get_viewport().get_camera_3d() != null:
		var p := _voice(_world3d, stream) as AudioStreamPlayer3D
		if p == null:
			return
		p.global_position = heard_at(at)
		_start(p, stream, mix[0] + db + 2.0, final_pitch)  # (+2: about where it was, heard from the usual distance)
	else:
		_start(_voice(_ui, stream), stream, mix[0] + db, final_pitch)


## Where to play a 3D sound made at `at`. Godot has one listener; split, a sound is heard by the nearest view's ears:
## put round the listener just as it is round those, so no one goes quiet for being far from the first player.
func heard_at(at: Vector3) -> Vector3:
	var best := 0
	for i in range(1, ears.size()):
		if ears[i].origin.distance_squared_to(at) < ears[best].origin.distance_squared_to(at):
			best = i
	return at if best == 0 else ears[0] * (ears[best].affine_inverse() * at)


## Where to play a level's sound made at `at`, the screen's middle at `middle` (OWN_2D).
func heard_at_2d(at: Vector2, middle: Vector2) -> Vector2:
	if at.distance_squared_to(middle) > NEAR_2D * NEAR_2D:
		for q in own_2d:
			if q.distance_squared_to(at) < OWN_2D * OWN_2D:
				return middle + (at - middle).limit_length(NEAR_2D)
	return at


func _start(p: Node, stream: AudioStream, db: float, pitch: float) -> void:
	if p == null:
		return
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


## A free voice; otherwise steal the one closest to finishing. Returns null when
## this sound already uses MAX_COPIES voices (it would only add mud).
func _voice(pool: Array, stream: AudioStream) -> Node:
	var copies := 0
	var best: Node = null
	var best_left := INF
	for p in pool:
		if not p.playing:
			if best == null or best_left > -1.0:
				best = p
				best_left = -1.0
			continue
		if p.stream == stream:
			copies += 1
		var left: float = p.stream.get_length() - p.get_playback_position()
		if best_left > -1.0 and left < best_left:
			best = p
			best_left = left
	if copies >= MAX_COPIES:
		return null
	return best
