class_name MapWeapons extends RefCounted

## The spin-button power-ups on the 3D world map, as in a level (Player._power_spin and its shots), with
## the levels' numbers in map units (MapPlayer.MAP_SCALE): each flies along the way you face.
##   fire_flower  a fireball hops along the ground (FIRE_*), FIRE_MAX out at once
##   blaster      a fast bolt, straight on (BLASTER_*)
##   bow          an arrow on an arc (higher holding up) (ARROW_*)
##   hammer       a high arc (HAMMER_*)
##   sun_disc     flies out, then comes back to you; knocks out everything on the way (DISC_*)
##   bubbles      puffs out, slows, drifts up; an enemy it touches floats inside, harmless, until a player
##                pops it (that beats it) or the bubble lets it go (BUBBLE_*)
##   lasso        the rope: the first enemy in reach is knocked out, or a friend gets yanked over (LASSO_*)
##   cutlass      not a shot: the spin reaches further and beats anything (MapEnemies._contact)
## A hit is the levels' power hit (MapEnemies.power_hit): an enemy is knocked out, a boss takes a chip.
## Simulation, lockstep safe: no randomness, and everything that matters is in state_values().

const S := MapPlayer.MAP_SCALE
const SHEETS := {"fire": "fire_shot", "laser": "laser", "bubble": "bubble_shot", "hammer": "hammer_shot",
	"arrow": "arrow", "sun_disc": "sun_disc"}
const KINDS := ["fire", "laser", "bubble", "hammer", "arrow", "sun_disc"]
## How close a shot has to pass to hit, in map units: wider than a level's (out here a shot has a whole extra
## axis to miss by), and every shot is aimed a little (AIM_CONE) at an enemy ahead of you.
const REACH := {"fire": 0.5, "laser": 0.45, "bubble": 0.65, "hammer": 0.55, "arrow": 0.45, "sun_disc": 0.6}
const AIM_CONE := 0.64       # cos of how far off your facing a shot still turns toward an enemy (about 50 degrees)
const AIM_KEEP := 0.3        # ...and once your shot has locked on, it stays locked this far off (about 72 degrees)
const AIM_RANGE := 11.0      # ...this close (a lock holds a little further: AIM_HOLD)
const AIM_HOLD := 1.25
const AIM_UP := 5.0          # targets this far above or below you still count
const AIM_SIDE := 1.6        # how much being off-centre counts against a target, against being near (the best: both)
const FEW_FOES := 2          # this few enemies in a throw's range: it locks on the nearest, even behind you
const BUBBLE_R := 0.32       # a bubble's size flying (it grows round an enemy it catches)
const ARROW_LIFE := 3.0
const HAMMER_LIFE := 3.0
const PIXEL := MapEnemies.PIXEL
const PIERCE := ["sun_disc", "hammer"]  # shots that keep going through a player they hurt (PvP), as the levels'
const DISC_HOVER := 0.3      # the Sun Disc skims at least this far over the ground (over a hill, not into it)

var world: Node            # the WorldMap
var enemies: MapEnemies
var bolts: Array[Dictionary] = []
var cooldown: Dictionary = {}   # slot -> seconds before their next shot
var lock: Dictionary = {}       # slot -> {foe} or {player}: what their last shot locked onto (it sticks while it stays in reach)
var _parent: Node3D


func _init(p_world: Node, p_enemies: MapEnemies, parent: Node3D) -> void:
	world = p_world
	enemies = p_enemies
	_parent = parent


## The spin-button power-up `p` holds ("" none): the newest one, as Player.weapon().
static func weapon_of(p: MapPlayer) -> String:
	for i in range(p.powers.size() - 1, -1, -1):
		if p.powers[i] in Player.WEAPONS:
			return p.powers[i]
	return ""


## Spin pressed: fire `p`'s weapon. True if it did (or it's cooling down): no spin then. The Cutlass is
## a spin, so false.
func fire(p: MapPlayer) -> bool:
	var w := weapon_of(p)
	if w == "" or w == "cutlass" or p.carried != null or p.mount != "":  # (as Player._power_spin: not riding)
		return false
	if float(cooldown.get(p.body_key(), 0.0)) > 0.0:
		return true
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	fwd = p.turned(fwd)  # (on a steep face: along it)
	var from := p.global_position + p.ground_up * 0.25 + fwd * 0.45
	var target := aim_target(p, fwd, from, pvp_on())
	if target.has("foe"):  # (the next shot sticks to it: AIM_KEEP)
		lock[p.body_key()] = {foe = target.foe}
	elif target.has("player"):
		lock[p.body_key()] = {player = target.player}
	else:
		lock.erase(p.body_key())
	if not target.is_empty():  # (a little help: toward the enemy - or with PvP on, the player - you're facing)
		var aim_at: Vector3 = target.mid
		var to := Vector3(aim_at.x - from.x, 0.0, aim_at.z - from.z)
		if to.length() > 0.05:
			fwd = to.normalized()
	match w:
		"lasso":
			cooldown[p.body_key()] = Tuning.LASSO_COOLDOWN
			_lasso(p, fwd)
		"sun_disc":
			if _count(p, "sun_disc") == 0:
				var throw := fwd * Tuning.DISC_SPEED * S
				if not target.is_empty():  # (level with what it's thrown at: up or down a slope too)
					var rise := clampf((target.mid as Vector3).y - from.y, -2.0, 2.0)
					var flat_d := maxf(Vector2((target.mid as Vector3).x - from.x, (target.mid as Vector3).z - from.z).length(), 0.5)
					throw.y = clampf(rise / flat_d, -0.6, 0.6) * Tuning.DISC_SPEED * S
				_add("sun_disc", p, from, throw, Tuning.DISC_OUT)
				p.throw_t = 0.24  # (presentation: the throw's follow-through)
				Sfx.play(&"throw", from, 1.3)
		"blaster":
			cooldown[p.body_key()] = Tuning.BLASTER_COOLDOWN
			var bolt := fwd
			if not target.is_empty():  # (straight at it, up or down a slope too)
				bolt = ((target.mid as Vector3) - from).normalized()
			_add("laser", p, from, bolt * Tuning.BLASTER_SPEED * S, Tuning.BLASTER_LIFE)
			Sfx.play(&"beep", from, 1.6)
			Vfx.spawn("sparkle", from, -1, {"scale": 0.5})  # (presentation: the muzzle flash, as HeldBlaster's kick)
		"bubbles":
			if _count(p, "bubble") < Tuning.BUBBLE_MAX:
				cooldown[p.body_key()] = Tuning.BUBBLE_COOLDOWN
				_add("bubble", p, from, fwd * Tuning.BUBBLE_SHOT_SPEED * S, Tuning.BUBBLE_LIFE)
				Sfx.play(&"bubble", from, 1.2)
		"fire_flower":
			if _count(p, "fire") < Tuning.FIRE_MAX:
				cooldown[p.body_key()] = Tuning.FIRE_COOLDOWN
				_add("fire", p, from, fwd * Tuning.FIRE_SPEED * S + Vector3.DOWN * Tuning.FIRE_DROP * S, Tuning.FIRE_LIFE)
				Sfx.play(&"fireball", from)
		"hammer":
			if _count(p, "hammer") < Tuning.HAMMER_MAX:
				cooldown[p.body_key()] = Tuning.HAMMER_COOLDOWN
				var carry := Vector3(p.velocity.x, 0.0, p.velocity.z) * 0.3
				_add("hammer", p, from + Vector3.UP * 0.3, fwd * Tuning.HAMMER_VX * S + carry + Vector3.UP * -Tuning.HAMMER_VY * S,
					HAMMER_LIFE)
				p.throw_t = 0.24
				Sfx.play(&"hammer", from)
		"bow":
			cooldown[p.body_key()] = Tuning.BOW_COOLDOWN
			var lift := Tuning.ARROW_LIFT_UP if p.input != null and p.input.move_y < -0.5 else Tuning.ARROW_LIFT
			_add("arrow", p, from, fwd * Tuning.ARROW_SPEED * S + Vector3.UP * -lift * S, ARROW_LIFE)
			Sfx.play(&"throw", from, 1.5)
		_:
			return false
	return true


## Where `p`'s shot would go (for the crosshair, presentation only): {at, locked}, or {} with nothing aimable held.
func aim_point(p: MapPlayer) -> Dictionary:
	var w := weapon_of(p)
	if w == "" or w == "cutlass" or p.carried != null or p.carrier != null or p.mount != "":  # (as fire: nobody shoots from a stack)
		return {}
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	fwd = p.turned(fwd)  # (on a steep face: along it)
	var from := p.global_position + p.ground_up * 0.25 + fwd * 0.45
	var target := aim_target(p, fwd, from, pvp_on())
	if not target.is_empty():
		return {at = target.mid, locked = true}
	return {at = from + fwd * 5.5, locked = false}


## What throwing whoever's on `p`'s head locks on to (MapStacking.lock_hook), or {}. A bot's own throws don't: it has a place in mind.
func throw_target(p: MapPlayer) -> Dictionary:
	if p.carried == null or p.held_item >= 0:
		return {}
	var devices: Dictionary = world.get("_devices")
	if BotBrain.is_bot(int(devices.get(p.slot, 0))):
		var who = StackSync.person(p, devices)
		if who == null or not who.stack_drive:
			return {}
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	return aim_target(p, p.turned(fwd), p.carried.global_position, pvp_on(), MapCarry.AIM_RANGE)


## Players count as targets: PvP on (the rule), or a battle / laser tag game.
func pvp_on() -> bool:
	if bool(Session.rule("pvp")):
		return true
	var game: Variant = world.get("game")
	return game != null and str((game as MapGame).mode) in ["laser_tag", "battle"]


## What a shot or a throw helps itself toward: the nearest live enemy - and with `players_too`, player or bot
## that isn't on your side - within `range` and AIM_CONE of `fwd`. {mid (its middle), vel, foe | player}, or {}.
func aim_target(p: MapPlayer, fwd: Vector3, from: Vector3, players_too: bool, range := AIM_RANGE, any_side := false) -> Dictionary:
	var held := _held_lock(p, fwd, from, players_too, range)
	if not held.is_empty():
		return held
	var out := {}
	var best := INF
	if any_side and enemies != null:  # (a throw: with only one or two enemies about, the nearest, whichever way you face)
		var near: Array = []
		for f in enemies.foes:
			if not f.alive or f.state == MapEnemies.State.DYING or f.state == MapEnemies.State.HIDDEN or f.bubbled:
				continue
			var dist := Vector2(f.at.x - from.x, f.at.z - from.z).length()
			if dist >= 0.05 and dist <= range and _up_off(p, f.at.y) <= AIM_UP:
				near.append([dist, f])
		if near.size() >= 1 and near.size() <= FEW_FOES:
			near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var f0 = near[0][1]
			return {mid = f0.at + Vector3.UP * f0.tall * 0.5, vel = Vector3.ZERO, foe = f0}
	if enemies != null:
		for f in enemies.foes:
			if not f.alive or f.state == MapEnemies.State.DYING or f.state == MapEnemies.State.HIDDEN or f.bubbled:
				continue
			var d := Vector3(f.at.x - from.x, 0.0, f.at.z - from.z)
			var dist := d.length()
			if dist < 0.05 or dist > range or _up_off(p, f.at.y) > AIM_UP:
				continue
			var dot := d.normalized().dot(fwd)
			var score := _aim_score(dist, dot)
			if dot >= AIM_CONE and score < best:
				out = {mid = f.at + Vector3.UP * f.tall * 0.5, vel = Vector3.ZERO, foe = f}
				best = score
	if players_too:
		for q: MapPlayer in world.players:
			if not _player_aimable(p, q):
				continue
			var d := Vector3(q.global_position.x - from.x, 0.0, q.global_position.z - from.z)
			var dist := d.length()
			if dist < 0.05 or dist > range or _up_off(p, q.global_position.y) > AIM_UP:
				continue
			var dot := d.normalized().dot(fwd)
			var score := _aim_score(dist, dot)
			if dot >= AIM_CONE and score < best:
				out = {mid = q.global_position, vel = q.velocity, player = q}
				best = score
	return out


## How far above or below `p` that is: from the foot of their stack when that's nearer (up on a tall one, the ground's in reach too).
static func _up_off(p: MapPlayer, y: float) -> float:
	return minf(absf(y - p.global_position.y), absf(y - MapStacking.bottom_of(p).global_position.y))


## Near and straight ahead beats far, or near but off to the side (lower is better).
static func _aim_score(dist: float, dot: float) -> float:
	return dist * (1.0 + (1.0 - dot) * AIM_SIDE)


static func _foe_aimable(f) -> bool:
	return f.alive and f.state != MapEnemies.State.DYING and f.state != MapEnemies.State.HIDDEN and not f.bubbled


func _player_aimable(p: MapPlayer, q: MapPlayer) -> bool:
	if q == p or q.out or q.bubble or q.carrier != null or q.is_queued_for_deletion() or MapStacking.same_stack(p, q):
		return false
	return not (Session.teams_on() and Session.team_of(p.slot) != 0 and Session.team_of(p.slot) == Session.team_of(q.slot))


## What `p`'s last shot locked onto, while it's still there, in reach and not too far off their facing ({} if not).
func _held_lock(p: MapPlayer, fwd: Vector3, from: Vector3, players_too: bool, range: float) -> Dictionary:
	var l: Dictionary = lock.get(p.body_key(), {})
	if l.is_empty():
		return {}
	var at := Vector3.ZERO
	var out := {}
	if l.has("foe"):
		var f = l.foe
		if enemies == null or not enemies.foes.has(f) or not _foe_aimable(f):
			return {}
		at = f.at
		out = {mid = f.at + Vector3.UP * f.tall * 0.5, vel = Vector3.ZERO, foe = f}
	elif l.has("player"):
		var q: MapPlayer = l.player
		if not players_too or not is_instance_valid(q) or not world.players.has(q) or not _player_aimable(p, q):
			return {}
		at = q.global_position
		out = {mid = q.global_position, vel = q.velocity, player = q}
	var d := Vector3(at.x - from.x, 0.0, at.z - from.z)
	var dist := d.length()
	if dist < 0.05 or dist > range * AIM_HOLD or _up_off(p, at.y) > AIM_UP:
		return {}
	if d.normalized().dot(fwd) < AIM_KEEP:
		return {}
	return out


func _count(p: MapPlayer, kind: String) -> int:
	var n := 0
	for b in bolts:
		if int(b.body) == p.body_key() and b.kind == kind:
			n += 1
	return n


func _add(kind: String, p: MapPlayer, at: Vector3, vel: Vector3, life: float) -> void:
	var node := _shot_node(kind, at, vel)
	_parent.add_child(node)
	bolts.append({"kind": kind, "owner": p.slot, "body": p.body_key(), "at": at, "vel": vel, "life": life, "t": 0.0, "back": false,
		"foe": null, "node": node, "bounces": Tuning.BUBBLE_BOUNCES if kind == "bubble" else 0})
	if kind == "sun_disc":
		p.set_meta(&"disc_out", true)  # (presentation: the disc leaves the hand - PowerLooks)


## A shot's look (presentation): a see-through bubble, a pointed arrow or bolt, a hammer turning end over end,
## the Sun Disc as a spinning 3D disc with a glow and a trail (SunDisc3D), the rest their animated sprites.
func _shot_node(kind: String, at: Vector3, vel: Vector3) -> Node3D:
	if kind == "bubble":  # a real bubble: a see-through ball with a rainbow sheen, not a flat picture
		var ball := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.0
		sph.height = 2.0
		ball.mesh = sph
		ball.material_override = _bubble_material()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.scale = Vector3.ONE * BUBBLE_R
		ball.position = at
		return ball
	if kind == "sun_disc":
		var disc := SunDisc3D.new()
		disc.position = at
		return disc
	if kind in POINTED or kind in SPUN:  # (an arrow or a laser: drawn pointing the way it flies, from every camera;
		var psheet: String = SHEETS[kind]  # a hammer: turning end over end)
		if not Art.has_sprite(psheet):
			psheet = "ball_fire"
		var tex: Texture2D = Art.icon(psheet)
		var quad := QuadMesh.new()
		quad.size = Vector2(tex.get_width(), tex.get_height()) * PIXEL * (1.25 if kind in SPUN else 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = _pointed_shader(Art.is_smooth(psheet))
		mat.set_shader_parameter(&"tex", tex)
		mat.set_shader_parameter(&"dir", vel)
		mat.set_shader_parameter(&"spinning", kind in SPUN)
		mi.material_override = mat
		mi.position = at
		return mi
	var sheet: String = SHEETS[kind]
	if not Art.has_sprite(sheet):
		sheet = "ball_fire"  # (the fireball: as the levels', its turning sprite)
	var s := AnimatedSprite3D.new()
	s.sprite_frames = Art.frames(sheet)
	s.pixel_size = PIXEL * (1.2 if kind == "fire" else 1.0)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if Art.is_smooth(sheet) else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	MapEnemies._play(s, "spin")
	s.position = at
	return s


func _owner(b: Dictionary) -> MapPlayer:
	for p: MapPlayer in world.players:
		if p.slot == int(b.owner):
			return p
	return null


## The rope: the nearest enemy ahead in reach is knocked out (a boss: a chip), else the nearest friend
## ahead gets yanked over (as Player._lasso).
func _lasso(p: MapPlayer, fwd: Vector3) -> void:
	var reach := Tuning.LASSO_REACH * S
	var from := p.global_position
	var best: MapEnemies.Foe = null
	var best_d := reach
	for f in enemies.foes:
		if not f.alive or f.state == MapEnemies.State.DYING or f.state == MapEnemies.State.HIDDEN:
			continue
		# (aimed across the ground, from the body's near edge - a big boss is caught by its side - and up
		# to a flyer overhead: the rope goes up as well as out)
		var d := f.at + Vector3.UP * f.tall * 0.5 - from
		var flat := Vector3(d.x, 0.0, d.z)
		var along := flat.dot(fwd)
		var side := (flat - fwd * along).length()
		var body := maxf(f.reach, f.half_w)
		var near := maxf(along - body, 0.0)
		if along > -body * 0.5 and near < best_d and side < body + 0.6 and absf(d.y) < reach * 0.9:
			best = f
			best_d = near
	Sfx.play(&"throw", from, 0.8)
	var hand := from + Vector3.UP * 0.35 + fwd * 0.3
	if best != null:
		_rope(hand, best.at + Vector3.UP * minf(best.tall * 0.5, 1.6))  # (out to what it caught)
		enemies.power_hit(best, p)
		return
	var pal: MapPlayer = null
	var pal_d := reach
	for q: MapPlayer in world.players:  # (as the levels': not one in a bubble, knocked out, in your own stack, or a ledge up)
		if q == p or q.carrier != null or q.carried != null or q.bubble or q.out or MapStacking.same_stack(p, q):
			continue
		var d := q.global_position - from
		var along := d.dot(fwd)
		if along > 0.0 and along < pal_d and (d - fwd * along).length() < 1.2 and absf(d.y) < reach * 0.9:
			pal = q
			pal_d = along
	if pal != null:
		_rope(hand, pal.global_position)
		if _pvp_foe(p, pal):  # PvP: the rope's a whip (as Player._lasso)
			world.hurt_player(pal, from)
		else:
			pal.velocity = -fwd * Tuning.LASSO_PULL * S + Vector3.UP * 380.0 * S
	else:
		_rope(hand, hand + fwd * reach)  # (nothing there: the full throw)


## PvP on (the rule), and not on the same team: a weapon hurts them instead of helping.
func _pvp_foe(a: MapPlayer, b: MapPlayer) -> bool:
	if not bool(Session.rule("pvp")):
		return false
	return not (Session.teams_on() and Session.team_of(a.slot) != 0 and Session.team_of(a.slot) == Session.team_of(b.slot))


## The rope whipping out to `to` and reeling back (presentation, as the levels' Juice.lasso): a rope and its loop.
func _rope(from: Vector3, to: Vector3) -> void:
	if _parent == null or not _parent.is_inside_tree():
		return
	var r := Rope3D.new()
	r.to = to - from
	r.position = from
	_parent.add_child(r)


class Rope3D extends Node3D:
	const LIFE := 0.32
	var to := Vector3.FORWARD
	var _t := 0.0
	var _line: MeshInstance3D
	var _loop: MeshInstance3D

	func _ready() -> void:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.78, 0.6, 0.34)
		mat.roughness = 0.9
		_line = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.035
		c.height = 1.0
		c.radial_segments = 8
		_line.mesh = c
		_line.material_override = mat
		add_child(_line)
		_loop = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.22
		t.outer_radius = 0.28
		t.rings = 16
		t.ring_segments = 6
		_loop.mesh = t
		_loop.material_override = mat
		add_child(_loop)
		_place(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if _t > LIFE:
			queue_free()
			return
		_place(sin(clampf(_t / LIFE, 0.0, 1.0) * PI))  # out, then back

	func _place(k: float) -> void:
		var tip := to * maxf(k, 0.02)
		var len := tip.length()
		var dir := tip / maxf(len, 0.001)
		var side := dir.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		var b := Basis(side.normalized(), dir, side.normalized().cross(dir).normalized() * -1.0).orthonormalized()
		_line.transform = Transform3D(b.scaled_local(Vector3(1.0, len, 1.0)), tip * 0.5)
		_loop.transform = Transform3D(b, tip)


## The Cutlass's spin (as the levels' Juice.slash): a bright blade arc sweeping round `p` at the slash's reach.
## Presentation only.
static func slash(p: MapPlayer) -> void:
	if p == null or not p.is_inside_tree() or p.get_parent() == null:
		return
	var s := Slash3D.new()
	s.radius = MapEnemies.SPIN_BOX * Tuning.CUTLASS_REACH * 0.8
	s.start = DetMath.atan2(p.face_dir.x, p.face_dir.z)
	p.get_parent().add_child(s)
	s.global_position = p.global_position + Vector3.UP * 0.1


class Slash3D extends Node3D:
	const LIFE := 0.22
	var radius := 1.0
	var start := 0.0
	var _t := 0.0
	var _im: ImmediateMesh
	static var _mat: StandardMaterial3D

	func _ready() -> void:
		_im = ImmediateMesh.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _im
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _mat == null:
			_mat = StandardMaterial3D.new()
			_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_mat.vertex_color_use_as_albedo = true
			_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
			_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mi.material_override = _mat
		add_child(mi)
		_draw(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if _t > LIFE:
			queue_free()
			return
		_draw(_t / LIFE)

	func _draw(k: float) -> void:
		_im.clear_surfaces()
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var r := radius * (0.8 + 0.25 * k)
		var a0 := start - PI * 0.6 + TAU * k
		var n := 20
		for i in n + 1:
			var u := float(i) / float(n)
			var a := a0 + PI * 1.2 * u
			var dir := Vector3(sin(a), 0.0, cos(a))
			var w := (0.22 * (1.0 - k) + 0.04) * sin(u * PI)
			var c := Color(1.0, 1.0, 1.0, 0.9 * (1.0 - k) * (0.3 + 0.7 * u)).lerp(Color(0.75, 0.9, 1.0, 0.0), (1.0 - u) * 0.5)
			_im.surface_set_color(c)
			_im.surface_add_vertex(dir * (r + w) + Vector3.UP * (0.25 * u))
			_im.surface_set_color(c)
			_im.surface_add_vertex(dir * (r - w) + Vector3.UP * (0.25 * u))
		_im.surface_end()


## The Sun Disc in flight (presentation only: MapWeapons moves it, this just shows it). With 3D models (the Items
## style) a gold sun disc model - rays, glowing core, ink lines (GearModels "gear_disc_fly") - spinning flat and
## leaning into its flight; else the levels' turning disc sprite. Either way a warm glow round it and a gold
## light trail behind.
class SunDisc3D extends Node3D:
	const SPIN := 20.0          # radians a second
	const LEAN := 0.26          # leaning into where it flies (radians)
	const TRAIL := 14           # trail points (frames)
	const TRAIL_W := 0.27
	const MODEL_SCALE := 0.05   # model units to map units: rays and all, about the size of its hit reach
	static var _glow_mat: ShaderMaterial
	static var _trail_mat: StandardMaterial3D
	var _spinner: Node3D
	var _trail: MeshInstance3D
	var _im: ImmediateMesh
	var _points: Array[Vector3] = []
	var _last := Vector3.ZERO
	var _t := 0.0

	func _ready() -> void:
		name = "SunDisc3D"
		_spinner = Node3D.new()
		add_child(_spinner)
		if Styles.models("items") and BossModel.has_model("gear_disc_fly"):
			var m := BossModel.new("gear_disc_fly")
			m.scale = Vector3.ONE * MODEL_SCALE
			_spinner.add_child(m)
		else:
			var s := AnimatedSprite3D.new()
			s.sprite_frames = Art.frames("sun_disc")
			s.pixel_size = MapEnemies.PIXEL * 1.35
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if Art.is_smooth("sun_disc") \
				else BaseMaterial3D.TEXTURE_FILTER_NEAREST
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			MapEnemies._play(s, "spin")
			s.speed_scale = 1.6
			add_child(s)
		var halo := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.6, 1.6)
		halo.mesh = q
		halo.material_override = _glow()
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(halo)
		_im = ImmediateMesh.new()
		_trail = MeshInstance3D.new()
		_trail.mesh = _im
		_trail.top_level = true
		_trail.material_override = _trail_material()
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_trail)
		_last = global_position

	func _process(delta: float) -> void:
		_t += delta
		var moved := global_position - _last
		_last = global_position
		var flat := Vector3(moved.x, 0.0, moved.z)
		var lean := Basis.IDENTITY
		if flat.length() > 0.0005:  # (tipped toward where it's going, as a thrown disc)
			lean = Basis(flat.normalized().cross(Vector3.UP).normalized(), -LEAN)
		_spinner.basis = lean * Basis(Vector3.UP, _t * SPIN)
		_points.push_front(global_position)
		if _points.size() > TRAIL:
			_points.pop_back()
		_draw_trail()

	func _draw_trail() -> void:
		_im.clear_surfaces()
		if _points.size() < 3:
			return
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		var eye := cam.global_position if cam != null else global_position + Vector3(0, 6, 6)
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := _points.size()
		for i in n:
			var pt := _points[i]
			var along := _points[maxi(i - 1, 0)] - _points[mini(i + 1, n - 1)]
			if along.length_squared() < 1e-8:
				along = Vector3.RIGHT
			var side := along.cross(eye - pt)
			side = side.normalized() if side.length_squared() > 1e-8 else Vector3.UP
			var k := 1.0 - float(i) / float(n - 1)
			var c := Color(1.0, 0.78 + 0.15 * k, 0.3 + 0.3 * k, 0.8 * k * k)
			_im.surface_set_color(c)
			_im.surface_add_vertex(pt + side * (TRAIL_W * k + 0.015))
			_im.surface_set_color(c)
			_im.surface_add_vertex(pt - side * (TRAIL_W * k + 0.015))
		_im.surface_end()

	static func _glow() -> ShaderMaterial:
		if _glow_mat == null:
			var sh := Shader.new()
			sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz) * (1.0 + 0.12 * sin(TIME * 9.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
	ALBEDO = vec3(1.0, 0.74, 0.28) * a * 1.1;
	ALPHA = a;
}
"""
			_glow_mat = ShaderMaterial.new()
			_glow_mat.shader = sh
		return _glow_mat

	static func _trail_material() -> StandardMaterial3D:
		if _trail_mat == null:
			_trail_mat = StandardMaterial3D.new()
			_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_trail_mat.vertex_color_use_as_albedo = true
			_trail_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
			_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_trail_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		return _trail_mat


## Does a shot at `at` (reach `r`) touch foe `f`?
static func _touches(at: Vector3, r: float, f: MapEnemies.Foe) -> bool:
	return MapEnemies._flat(at - f.at) < f.reach + r and at.y > f.at.y - r and at.y < f.at.y + f.tall + r


func tick(dt: float) -> void:
	for slot in cooldown.keys():
		cooldown[slot] = maxf(float(cooldown[slot]) - dt, 0.0)
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		if not _step(b, dt):
			_release(b)
			match str(b.kind):  # (presentation: how each one ends, as the levels')
				"bubble":
					Vfx.spawn("pop", b.at, -1, {"scale": 1.2})
					Sfx.play(&"pop", b.at)
				"fire":
					Vfx.spawn("poof", b.at)
				"laser", "arrow":
					if bool(b.get("hit", false)):
						Vfx.spawn("sparkle", b.at)
				"hammer":
					if bool(b.get("hit", false)):
						Vfx.spawn("poof", b.at)
				"sun_disc":
					var who := _owner(b)
					if who != null:
						Vfx.spawn("sparkle", b.at, -1, {"scale": 0.7})  # (caught)
						if _count(who, "sun_disc") <= 1:
							who.set_meta(&"disc_out", false)
			(b.node as Node3D).queue_free()
			bolts.remove_at(i)
		else:
			(b.node as Node3D).position = b.at
			if b.kind in POINTED or b.kind in SPUN:
				if (b.vel as Vector3) != Vector3.ZERO:  # (an arrow stuck in the ground keeps its slant)
					((b.node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter(&"dir", b.vel)
			if b.kind == "bubble":  # (presentation) it wobbles, and swells round an enemy it holds
				var held := _held_foe(b)
				var r := maxf(held.tall * 0.62, held.reach * 1.1) if held != null else BUBBLE_R
				var node := b.node as Node3D
				var wob := 1.0 + 0.06 * DetMath.sin(float(b.t) * 9.0)
				var size := lerpf(float(b.get("size", BUBBLE_R)), r, 0.25)
				b["size"] = size
				node.scale = Vector3(size * (2.0 - wob), size * wob, size * (2.0 - wob))
				if held != null:
					node.position = held.at + Vector3.UP * held.tall * 0.5


const POINTED := ["arrow", "laser"]  # shots whose picture points (right, in its sheet) the way they fly
const SPUN := ["hammer"]             # shots drawn turning end over end (the pointed shader, spinning)
static var _pointed: Array[Shader] = [null, null]


## A billboard turned in the screen's plane to point along `dir` (the shot's speed): right in the picture is
## forward. Done per camera in the shader, so every splitscreen view sees it point the right way.
static func _pointed_shader(smooth: bool) -> Shader:
	var i := 1 if smooth else 0
	if _pointed[i] == null:
		var sh := Shader.new()
		sh.code = POINTED_SHADER.replace("FILTER", "filter_linear_mipmap" if smooth else "filter_nearest")
		_pointed[i] = sh
	return _pointed[i]


const POINTED_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, FILTER;
uniform vec3 dir = vec3(1.0, 0.0, 0.0);
uniform bool spinning = false;
void vertex() {
	vec3 r = INV_VIEW_MATRIX[0].xyz;
	vec3 u = INV_VIEW_MATRIX[1].xyz;
	vec2 d = vec2(dot(dir, r), dot(dir, u));
	if (spinning) {  // (a hammer: end over end, forward the way it's going on screen)
		float a = -TIME * 14.0 * (d.x >= 0.0 ? 1.0 : -1.0);
		d = vec2(cos(a), sin(a));
	} else {
		d = length(d) > 0.0001 ? normalize(d) : vec2(1.0, 0.0);
	}
	vec3 along = d.x * r + d.y * u;
	vec3 side = -d.y * r + d.x * u;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(along, 0.0), vec4(side, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
}
"""


static var _bubble_mat: ShaderMaterial


## The dark bubble (out of lives, at a chapel): smoky violet, wisps curling round it, a faint gold seam of hope.
static var _dark_bubble_mat: ShaderMaterial
static func _dark_bubble_material() -> ShaderMaterial:
	if _dark_bubble_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float swirl = sin(UV.x * 18.0 + UV.y * 7.0 + TIME * 1.3) * 0.5 + 0.5;
	float wisp = smoothstep(0.55, 1.0, swirl * (0.6 + 0.4 * sin(UV.y * 11.0 - TIME * 0.8)));
	vec3 c = mix(vec3(0.05, 0.02, 0.09), vec3(0.36, 0.12, 0.52), wisp * 0.8 + pow(rim, 2.0) * 0.5);
	float seam = exp(-pow((UV.y - 0.5 - 0.08 * sin(UV.x * 12.566 + TIME * 0.5)) * 40.0, 2.0)) * (0.35 + 0.25 * sin(TIME * 2.0));
	ALBEDO = mix(c, vec3(1.0, 0.85, 0.45), seam);
	ALPHA = clamp(0.42 + pow(rim, 1.6) * 0.5 + wisp * 0.12 + seam * 0.5, 0.0, 0.97);
}
"""
		_dark_bubble_mat = ShaderMaterial.new()
		_dark_bubble_mat.shader = sh
	return _dark_bubble_mat


static func _bubble_material() -> ShaderMaterial:
	if _bubble_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix;
void fragment() {
	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float band = fract(rim * 2.5 + TIME * 0.25 + UV.y * 0.6);
	vec3 rainbow = 0.55 + 0.45 * cos(6.2831 * (band + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(0.85, 0.95, 1.0), rainbow, 0.55);
	float glint = smoothstep(0.92, 1.0, dot(normalize(NORMAL), normalize(vec3(-0.4, 0.6, 0.7))));
	ALPHA = clamp(0.12 + pow(rim, 2.2) * 0.75 + glint * 0.8, 0.0, 0.95);
}
"""
		_bubble_mat = ShaderMaterial.new()
		_bubble_mat.shader = sh
	return _bubble_mat


## One tick of one shot: false when it's gone.
func _step(b: Dictionary, dt: float) -> bool:
	b.t += dt
	b.life -= dt
	var at: Vector3 = b.at
	var vel: Vector3 = b.vel
	var floor_y := enemies._ground(at)
	match str(b.kind):
		"fire":
			vel.y = maxf(vel.y - Tuning.FIRE_GRAVITY * S * dt, -Tuning.MAX_FALL * S)
			var next := at + vel * dt
			var g := enemies._ground(next)
			if g > at.y + 0.3:
				return false  # (a wall)
			if next.y < g:
				next.y = g
				vel.y = -Tuning.FIRE_BOUNCE * S  # hops off the floor
			at = next
		"laser":
			at += vel * dt
			if enemies._ground(at) > at.y:
				return false
		"hammer", "arrow":
			if b.kind == "arrow" and vel == Vector3.ZERO:
				return b.life > 0.0  # (stuck in the ground a moment: harmless, then gone - as arrow.gd's)
			var grav := Tuning.HAMMER_GRAVITY if b.kind == "hammer" else Tuning.ARROW_GRAVITY
			vel.y = maxf(vel.y - grav * S * dt, -Tuning.MAX_FALL * S)
			var next := at + vel * dt
			if next.y < enemies._ground(next):
				if b.kind == "arrow":  # thunk: it sticks where it hit (ARROW_STICK)
					b.at = at
					b.vel = Vector3.ZERO
					b.life = Tuning.ARROW_STICK
					Sfx.play(&"thud", at, 1.6)
					return true
				return false
			at = next
		"bubble":
			var flat := Vector3(vel.x, 0.0, vel.z)
			flat = flat.move_toward(Vector3.ZERO, Tuning.BUBBLE_DRAG * S * dt)
			vel = Vector3(flat.x, Tuning.BUBBLE_RISE * S if flat.length() < 0.05 else 0.0, flat.z)
			at += vel * dt
			at.y = maxf(at.y, floor_y + 0.2)
			var held := _held_foe(b)
			if held != null:
				held.at = at - Vector3.UP * held.tall * 0.4
				if not held.bubbled:  # (a player popped it: MapEnemies._contact)
					b.foe = null
					return false
		"sun_disc":
			if not b.back:
				at += vel * dt
				if b.life <= 0.0:
					b.back = true
			else:
				var home := _owner(b)
				if home == null or home.out or home.bubble:
					return false  # (as sun_disc.gd: its thrower knocked out, it's gone)
				var to := home.global_position + Vector3.UP * 0.25
				at = at.move_toward(to, Tuning.DISC_SPEED * 1.2 * S * dt)
				if at.distance_to(to) < 0.45:
					return false
			at.y = maxf(at.y, enemies._ground(at) + DISC_HOVER)  # (over a hill, not into it: it skims the ground)
	b.at = at
	b.vel = vel
	if b.life <= 0.0 and b.kind != "sun_disc":
		return false
	return _hits(b)


## What it touches this tick: false when that's the end of it.
func _hits(b: Dictionary) -> bool:
	if b.kind == "bubble" and b.foe != null:
		return true
	var by := _owner(b)
	var game: Variant = world.get("game")
	if game != null and b.kind != "bubble" and (game as MapGame).shot_hits(b.at, by, REACH[b.kind]):
		return false  # (laser tag, battle: it hit a player)
	if game == null and by != null and bool(Session.rule("pvp")):
		for q: MapPlayer in world.players:  # (PvP on the islands and in the levels: it hurts other players too -
			if q == by or q.out or q.bubble or q.invuln > 0.0 or not _pvp_foe(by, q):  # an empty bubble bursts on them)
				continue
			var d: Vector3 = q.global_position - b.at
			if Vector2(d.x, d.z).length() < REACH[b.kind] + 0.35 and absf(d.y) < 0.9:
				world.hurt_player(q, b.at)
				if b.kind in PIERCE:
					continue
				b["hit"] = true
				return false
	if b.kind == "arrow":  # an archery target: it rings, and the arrow stays in it (as target.gd's on_arrow)
		var things: Variant = world.get("things")
		if things != null and (things as MapThings).arrow_hit(b.at, REACH.arrow):
			b.vel = Vector3.ZERO
			b.life = Tuning.ARROW_STICK
			return true
	if b.kind == "bubble":  # an empty bubble: land on it and it bounces you (as bubble_shot.gd's touch)
		for q: MapPlayer in (world.bodies() if world.has_method(&"bodies") else world.players):
			if q.out or q.bubble or q.carrier != null or q.velocity.y >= 0.0:
				continue
			var d: Vector3 = q.global_position - b.at
			var feet := d.y - MapPlayer.FEET
			if Vector2(d.x, d.z).length() < BUBBLE_R + 0.35 and feet > -0.05 and feet < BUBBLE_R + 0.3:
				var held := q.input != null and q.input.is_held(InputFrame.JUMP)
				q.bounce((Tuning.BUBBLE_BOUNCE_HELD if held else Tuning.BUBBLE_BOUNCE) * -S)
				q.jumps_used = 1  # (as Player.launch: an air jump still to come)
				Sfx.play(&"spring", b.at, 1.3)
				b.bounces = int(b.bounces) - 1
				if int(b.bounces) <= 0:
					return false
				break
	for f in enemies.foes:
		if not f.alive or f.state == MapEnemies.State.DYING or f.state == MapEnemies.State.HIDDEN or f.bubbled:
			continue
		if not _touches(b.at, REACH[b.kind], f):
			continue
		if b.kind == "bubble":
			if f.ai == MapEnemies.AI.BOSS:
				enemies.power_hit(f, by)  # too big to trap: it bursts on it, a chip (as bubble_shot.gd's)
				return false
			f.bubbled = true
			f.state = MapEnemies.State.STUNNED
			f.state_t = Tuning.BUBBLE_HOLD
			b.foe = f
			b.life = Tuning.BUBBLE_HOLD
			Sfx.play(&"bubble", b.at, 0.8)
			return true
		var boss := enemies.power_hit(f, by)
		if b.kind == "fire" and not boss:
			Achievements.add("fireball_kos")
		Vfx.spawn("hit_star", b.at, -1, {"scale": 0.8})
		if b.kind == "sun_disc":
			if boss:
				b.back = true  # it bounces off and comes home
			continue  # (it keeps flying through)
		if b.kind == "hammer" and not boss:
			continue  # (it smashes through enemies; a boss stops it - as hammer_shot.gd's)
		b["hit"] = true
		return false
	return true


func _held_foe(b: Dictionary) -> MapEnemies.Foe:
	var f: MapEnemies.Foe = b.foe
	return f if f != null and enemies.foes.has(f) else null


## A bubble going away lets out what it held.
func _release(b: Dictionary) -> void:
	var f := _held_foe(b)
	if f != null and f.bubbled:
		f.bubbled = false
		f.state = MapEnemies.State.NORMAL
		f.state_t = 0.0
		f.node.modulate = Color.WHITE


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([bolts.size()])
	for b in bolts:
		var at: Vector3 = b.at
		var vel: Vector3 = b.vel
		v.append_array(PackedFloat64Array([KINDS.find(b.kind), int(b.owner), at.x, at.y, at.z, vel.x, vel.y, vel.z,
			b.life, b.t, int(b.back), enemies.foes.find(b.foe) if b.foe != null else -1, int(b.get("bounces", 0))]))
	var slots := cooldown.keys()
	slots.sort()
	for slot in slots:
		v.append_array(PackedFloat64Array([slot, cooldown[slot]]))
	var locked := lock.keys()
	locked.sort()
	for slot in locked:
		var l: Dictionary = lock[slot]
		v.append_array(PackedFloat64Array([slot, enemies.foes.find(l.foe) if l.has("foe") else -1,
			(l.player as MapPlayer).slot if l.has("player") and is_instance_valid(l.player) else -1]))
	return v
