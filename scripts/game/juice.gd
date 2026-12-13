class_name Juice

## Small presentation-only effects: dust puffs at players' feet (landing,
## jumping, skidding, rolling, sliding, sprinting). Driven from _process by
## reading simulation state; nothing here feeds back into the sim, and the
## randomness is a local generator, never the game's.

const DUST := Color(0.92, 0.89, 0.82, 0.85)


## Puffs of dust at `at`. `dir` biases where they drift (-1 left, 1 right,
## 0 both ways); `power` scales how far and how big.
static func dust(parent: Node, at: Vector2, count: int, dir := 0.0, power := 1.0, color := DUST) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var d := Dust.new()
	d.position = at
	d.color = color
	d.rng.seed = hash(Vector2i(at)) ^ count
	for i in count:
		var side := dir if dir != 0.0 else (1.0 if i % 2 == 0 else -1.0)
		var sp := d.rng.randf_range(60.0, 170.0) * power
		d.parts.append({
			"p": Vector2(d.rng.randf_range(-6.0, 6.0), d.rng.randf_range(-3.0, 0.0)),
			"v": Vector2(side * sp, -d.rng.randf_range(20.0, 80.0) * power),
			"r": d.rng.randf_range(4.0, 8.0) * sqrt(power),
			"life": d.rng.randf_range(0.3, 0.5),
		})
	parent.add_child(d)


## A ring of dust for a jump off the air (double jump, stomp bounce).
static func ring(parent: Node, at: Vector2, color := DUST) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var d := Dust.new()
	d.position = at
	d.color = color
	for i in 8:
		var a := TAU * i / 8.0
		d.parts.append({"p": Vector2.ZERO, "v": Vector2(cos(a) * 150.0, sin(a) * 60.0 + 30.0), "r": 4.0, "life": 0.28})
	parent.add_child(d)


## Cutlass: a bright crescent swept around the spinning player.
static func slash(parent: Node, at: Vector2, facing: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var s := Slash.new()
	s.position = at
	s.facing = facing
	parent.add_child(s)


class Slash extends Node2D:
	const LIFE := 0.22
	var facing := 1.0
	var _t := 0.0

	func _ready() -> void:
		z_index = 52
		material = Lighting.unlit()

	func _process(delta: float) -> void:
		_t += delta
		if _t > LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / LIFE, 0.0, 1.0)
		var r := 70.0 + 30.0 * k
		var a0 := -PI * 0.75 + TAU * k * facing
		draw_arc(Vector2.ZERO, r, a0, a0 + PI * 1.1 * facing, 24, Color(1, 1, 1, 0.9 * (1.0 - k)), 10.0 * (1.0 - k) + 2.0)
		draw_arc(Vector2.ZERO, r - 8.0, a0, a0 + PI * 0.9 * facing, 24, Color(0.75, 0.9, 1.0, 0.7 * (1.0 - k)), 4.0)


## Lasso: a rope that whips out to `to` and reels back in.
static func lasso(parent: Node, from: Vector2, to: Vector2) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Lasso.new()
	l.position = from
	l.to = to - from
	parent.add_child(l)


class Lasso extends Node2D:
	const LIFE := 0.32
	var to := Vector2.ZERO
	var _t := 0.0

	func _ready() -> void:
		z_index = 52

	func _process(delta: float) -> void:
		_t += delta
		if _t > LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / LIFE, 0.0, 1.0)
		var reach := sin(k * PI)  # out, then back
		var end := to * reach
		var pts := PackedVector2Array()
		for i in 13:
			var u := i / 12.0
			pts.append(end * u + Vector2(0, sin(u * PI) * -18.0 * (1.0 - reach)))
		draw_polyline(pts, Color(0.25, 0.15, 0.05), 6.0)
		draw_polyline(pts, Color(0.85, 0.65, 0.35), 3.0)
		draw_arc(end, 13.0, 0.0, TAU, 16, Color(0.25, 0.15, 0.05), 6.0)
		draw_arc(end, 13.0, 0.0, TAU, 16, Color(0.85, 0.65, 0.35), 3.0)


## A player's colour as beam light: dark colours (black, brown) are lifted so
## the column still reads as light, everything else stays itself.
static func beam_color(c: Color) -> Color:
	return c.lightened(0.45) if c.get_luminance() < 0.3 else c


## Someone beams in (joining) or out: a column of light down to their feet in
## their colour, sparkles streaming along it, a ring flashing at its foot.
static func beam(parent: Node, feet: Vector2, color: Color, leaving := false) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var b := Beam.new()
	b.position = feet
	b.tint = beam_color(color)
	b.leaving = leaving
	b.rng.seed = hash(Vector2i(feet))
	for i in 26:
		b.specks.append({"x": b.rng.randf_range(-22.0, 22.0), "y": b.rng.randf_range(-900.0, 0.0),
			"v": b.rng.randf_range(500.0, 1100.0), "r": b.rng.randf_range(2.0, 4.5)})
	parent.add_child(b)


## Someone beams out (dropped out mid-level): a copy of their sprite, as it is
## right now, stretches up into a streak of light and fades. The player is gone
## from the game already; this is only the picture of them leaving.
static func ghost_out(parent: Node, sprite: AnimatedSprite2D, color: Color) -> void:
	if parent == null or not parent.is_inside_tree() or sprite == null or not sprite.is_inside_tree():
		return
	var g := Ghost.new()
	g.sprite_frames = sprite.sprite_frames
	g.animation = sprite.animation
	g.frame = sprite.frame
	g.flip_h = sprite.flip_h
	g.offset = sprite.offset
	g.centered = sprite.centered
	g.material = sprite.material  # a player's look (null: unlit)
	parent.add_child(g)
	g.global_transform = sprite.global_transform
	g.base_scale = g.scale
	g.tint = beam_color(color)


class Ghost extends AnimatedSprite2D:
	const LIFE := 0.55
	var base_scale := Vector2.ONE
	var tint := Color.WHITE
	var _t := 0.0

	func _ready() -> void:
		z_index = 54
		if material == null:
			material = Lighting.unlit()
		pause()

	func _process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / LIFE, 0.0, 1.0)
		var e := k * k
		scale = base_scale * Vector2(1.0 - 0.85 * e, 1.0 + 2.4 * e)  # a streak of light...
		position.y -= 900.0 * e * delta                               # ...pulled up the beam
		modulate = Color(1, 1, 1).lerp(tint * 1.7, minf(k * 2.0, 1.0))
		modulate.a = 1.0 - e
		if _t > LIFE:
			queue_free()


class Beam extends Node2D:
	const LIFE := 0.8
	const TALL := 1100.0
	var tint := Color.WHITE
	var leaving := false
	var specks: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	var _t := 0.0

	func _ready() -> void:
		z_index = 55
		material = Lighting.unlit()

	func _process(delta: float) -> void:
		_t += delta
		for s in specks:
			s.y += (-s.v if leaving else s.v) * delta
			if s.y > 0.0:
				s.y -= TALL * 0.8
			elif s.y < -TALL:
				s.y += TALL * 0.8
		if _t > LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / LIFE, 0.0, 1.0)
		var on := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.5, 1.0, k))
		var w := 34.0 * (0.35 + 0.65 * on) * (1.0 + 0.15 * sin(_t * 45.0))
		# the column: soft outer glow, bright core, fading toward the sky
		for band in 6:
			var y0 := -TALL * band / 6.0
			var fade := 1.0 - band / 6.0
			draw_rect(Rect2(-w, y0 - TALL / 6.0, w * 2.0, TALL / 6.0), Color(tint, 0.28 * on * fade))
			draw_rect(Rect2(-w * 0.35, y0 - TALL / 6.0, w * 0.7, TALL / 6.0), Color(1, 1, 1, 0.6 * on * fade))
		for s in specks:
			draw_circle(Vector2(s.x * (0.4 + 0.6 * on), s.y), s.r, Color(1, 1, 1, 0.9 * on))
		# the ring at its foot
		var r := 20.0 + 70.0 * smoothstep(0.0, 0.5, k)
		var ring_a := 0.9 * (1.0 - smoothstep(0.1, 0.6, k))
		var pts := PackedVector2Array()
		for j in 33:
			var a := TAU * j / 32.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.3))
		draw_polyline(pts, Color(tint.lightened(0.3), ring_a), 5.0)


## A synced pound's blast: rings racing out to `radius`, sparks flying off.
static func shockwave(parent: Node, at: Vector2, radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var w := Shockwave.new()
	w.position = at
	w.radius = radius
	w.rng.seed = hash(Vector2i(at)) ^ int(radius)
	for i in 18:
		var a := -PI * w.rng.randf_range(0.05, 0.95)
		w.sparks.append({"v": Vector2(cos(a), sin(a)) * w.rng.randf_range(300.0, 750.0), "p": Vector2.ZERO})
	parent.add_child(w)


class Shockwave extends Node2D:
	const LIFE := 0.55
	var radius := 300.0
	var sparks: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	var _t := 0.0

	func _ready() -> void:
		z_index = 60
		material = Lighting.unlit()

	func _process(delta: float) -> void:
		_t += delta
		for q in sparks:
			q.v.y += 1400.0 * delta
			q.p += q.v * delta
		if _t > LIFE:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var k := clampf(_t / LIFE, 0.0, 1.0)
		var ease := 1.0 - pow(1.0 - k, 3.0)
		var fade := 1.0 - k
		# the floor ring (squashed: it runs along the ground) and a fainter dome
		for i in 3:
			var r := radius * ease * (1.0 - i * 0.18)
			var pts := PackedVector2Array()
			for j in 41:
				var a := TAU * j / 40.0
				pts.append(Vector2(cos(a) * r, sin(a) * r * 0.28))
			draw_polyline(pts, Color(1.0, 0.92 - i * 0.15, 0.5, 0.85 * fade), 10.0 * fade + 2.0)
		draw_arc(Vector2.ZERO, radius * ease, PI, TAU, 40, Color(1.0, 1.0, 0.85, 0.35 * fade), 6.0)
		draw_circle(Vector2.ZERO, 70.0 * (1.0 - k), Color(1.0, 1.0, 0.9, 0.7 * fade))
		for q in sparks:
			draw_line(q.p, q.p - q.v * 0.03, Color(1.0, 0.85, 0.3, fade), 4.0)


## One batch of dust particles, drawn as soft circles that grow and fade.
class Dust extends Node2D:
	var parts: Array[Dictionary] = []
	var color := DUST
	var rng := RandomNumberGenerator.new()
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		var alive := false
		for q in parts:
			q.v *= exp(-5.0 * delta)
			q.v.y -= 30.0 * delta
			q.p += q.v * delta
			if _t < q.life:
				alive = true
		if not alive:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		for q in parts:
			var k: float = _t / q.life
			if k >= 1.0:
				continue
			var r: float = q.r * (1.0 + k * 1.2)
			draw_circle(q.p, r, Color(color, color.a * (1.0 - k) * (1.0 - k)))
