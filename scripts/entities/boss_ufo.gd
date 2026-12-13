extends Enemy

## The Planet Zorb boss: the Mothership. Cruises high over the arena dropping
## little martians and goo, then swoops down over a player and switches on its
## tractor beam, lifting anyone under it up into its (painful) hull. While it's
## down low, stomp its glass dome. Blaster bolts hurt it any time.

enum S { SLEEP, CRUISE, DESCEND, BEAM, RISE }

const HIGH := 8.0   # tiles from the floor to its underside while cruising
const LOW := 3.2    # ...and while beaming

var state := S.SLEEP
var timer := 0.0
var hp := 6
var max_hp := 6
var hurt_t := 0.0
var cycles := 0
var floor_y := 0.0
var phase := 0.0
var left_x := 0.0
var right_x := 0.0
var aim_x := 0.0
var goo_t := 1.5


func setup() -> void:
	super()
	always_active = true
	size = Vector2(150, 76)
	set_sprite("mothership", "fly")
	max_hp = maxi(1, int(prop("hp", 6)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false
	floor_y = position.y
	left_x = position.x - 6.0 * TILE
	right_x = position.x + 6.0 * TILE
	position.y = floor_y - HIGH * TILE
	aim_x = position.x
	add_child(Beam.new(self))


func _rage() -> float:
	return float(max_hp - hp)


func beaming() -> bool:
	return state == S.BEAM


## The column the tractor beam lifts players in.
func beam_rect() -> Rect2:
	return Rect2(position.x - 70.0, position.y - 10.0, 140.0, floor_y - position.y + 10.0)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	hurt_t = maxf(hurt_t - dt, 0.0)
	timer -= dt
	var target := nearest_player()
	match state:
		S.SLEEP:
			if world.channel(int(prop("channel", 9))):
				var r: Rect2 = world.arena_rect
				if r.size.x > 0.0:
					left_x = r.position.x + 2.0 * TILE
					right_x = r.end.x - 2.0 * TILE
				state = S.CRUISE
				timer = 3.0
				Sfx.play(&"beam_in", position, 0.5)
		S.CRUISE:
			play("fly")
			phase += dt * (0.6 + _rage() * 0.08)
			var want := Vector2(lerpf(left_x, right_x, 0.5 + 0.5 * DetMath.sin(phase)), floor_y - HIGH * TILE + DetMath.sin(phase * 4.0) * 10.0)
			position = position.move_toward(want, 320.0 * dt)
			goo_t -= dt
			if goo_t <= 0.0:
				goo_t = maxf(0.7, 1.4 - _rage() * 0.12)
				_goo(target)
			if timer <= 0.0:
				cycles += 1
				if cycles % 2 == 0:
					_drop_crew()
				state = S.DESCEND
				aim_x = clampf(target.position.x if target != null else position.x, left_x, right_x)
				Sfx.play(&"beep", position, 0.5)
		S.DESCEND:
			play("fly")
			position = position.move_toward(Vector2(aim_x, floor_y - LOW * TILE), (380.0 + _rage() * 30.0) * dt)
			if position.distance_to(Vector2(aim_x, floor_y - LOW * TILE)) < 2.0:
				state = S.BEAM
				timer = 3.0
				Sfx.play(&"beam_out", position, 0.5)
		S.BEAM:
			play("beam")
			position.x = move_toward(position.x, clampf(target.position.x if target != null else position.x, left_x, right_x),
				(40.0 + _rage() * 12.0) * dt)
			var z := beam_rect()
			for p in world.players:
				if p.dead or p.carrier != null or p.is_warping():
					continue
				if z.intersects(p.body_rect()):
					p.wind = Tuning.FAN_LIFT * 1.2
			if timer <= 0.0:
				state = S.RISE
		S.RISE:
			play("fly")
			position = position.move_toward(Vector2(position.x, floor_y - HIGH * TILE), 300.0 * dt)
			if position.y <= floor_y - HIGH * TILE + 1.0:
				state = S.CRUISE
				phase = DetMath.asin(clampf((position.x - (left_x + right_x) * 0.5) / maxf((right_x - left_x) * 0.5, 1.0), -1.0, 1.0))
				timer = maxf(2.5, 4.5 - _rage() * 0.3)
	if sprite != null:
		sprite.modulate.a = 0.5 if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0 else 1.0
		if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0:
			play("hurt")


func _goo(target: Player) -> void:
	var vx := 0.0
	if target != null:
		vx = clampf((target.position.x - position.x) * 0.6, -300.0, 300.0)
	world.spawn("ball", position + Vector2(0, 4), {"vx": vx, "vy": 0.0, "kind": "venom", "gravity": 900.0})
	Sfx.play(&"bubble", position, 0.5)


func _drop_crew() -> void:
	var out := 0
	for e in world.entities:
		if e.alive and e.type == "walker" and not e.dying:
			out += 1
	for i in mini(2, 3 - out):
		world.spawn("walker", position + Vector2(-50.0 + i * 100.0, 10.0), {"skin": "martian", "speed": 75,
			"dir": -1 if i == 0 else 1})
	Sfx.play(&"pop", position, 0.7)


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top + 20.0)
	if hurt_t <= 0.0 and (p.has_star() or p.thrown or (stomp and state != S.CRUISE) or (stomp and p.pound == Player.Pound.DROP)):
		_take_hit()
		if stomp:
			p.stomp_bounce(-900.0)
		return
	if stomp:
		p.stomp_bounce()
		return
	if hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.3
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -40), type)
		for e in world.entities:
			if e.alive and e.type == "walker":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5
		return
	state = S.RISE


func hit(how: String, _from_x: float) -> void:
	if how == "star" and hurt_t <= 0.0 and state != S.SLEEP and not dying:
		_take_hit()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, cycles, phase, position.x, position.y, aim_x,
		left_x, right_x, goo_t]))


## The tractor beam's glow (presentation only).
class Beam extends Node2D:
	var ufo

	func _init(u) -> void:
		ufo = u
		z_index = -1

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not ufo.beaming():
			return
		var h: float = ufo.floor_y - ufo.position.y
		var t := Time.get_ticks_msec() / 1000.0
		var a := 0.22 + 0.06 * DetMath.sin(t * 9.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(26, 0), Vector2(78, h), Vector2(-78, h)]),
			Color(0.75, 1.0, 0.6, a))
		for i in 4:
			var y := fmod(t * 160.0 + i * h / 4.0, h)
			var w := 26.0 + 52.0 * y / maxf(h, 1.0)
			draw_line(Vector2(-w, y), Vector2(w, y), Color(0.9, 1.0, 0.8, 0.35), 3.0)
