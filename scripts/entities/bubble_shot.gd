extends Entity

## A Bubble Blaster bubble (spin button): it puffs out ahead, slows down, then
## drifts up. An enemy it touches gets trapped inside, floating along harmless
## until a player pops the bubble (that beats it) or the bubble bursts (it's
## free again). An empty bubble is a bouncy platform: land on it to bounce up
## (BUBBLE_BOUNCES times, then it pops). Bosses are too big: it just pops.

var dir := 1.0
var vx := 0.0
var life := 0.0
var held := -1  # id of the enemy trapped inside (-1: empty)
var bounces := 0


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(46, 46)
	dir = signf(float(prop("dir", 1.0))) if float(prop("dir", 1.0)) != 0.0 else 1.0
	vx = dir * Tuning.BUBBLE_SHOT_SPEED
	life = Tuning.BUBBLE_LIFE
	bounces = Tuning.BUBBLE_BOUNCES
	set_sprite("bubble", "idle")
	sprite.offset = Vector2.ZERO
	sprite.scale = Vector2(1.15, 1.15)


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func _held() -> Entity:
	if held < 0:
		return null
	for e in world.entities:
		if e.id == held:
			return e if e.alive else null
	return null


func tick(dt: float) -> void:
	vx = move_toward(vx, 0.0, Tuning.BUBBLE_DRAG * dt)
	var vy := -Tuning.BUBBLE_RISE * (1.0 - absf(vx) / Tuning.BUBBLE_SHOT_SPEED)  # rises as it slows
	var lvl := world.level
	if vx != 0.0 and lvl.is_solid_cell(Level.cell_of(position + Vector2(signf(vx) * size.x * 0.5, 0.0))):
		vx = 0.0
	if lvl.is_solid_cell(Level.cell_of(position + Vector2(0.0, -size.y * 0.5))):
		vy = 0.0
	position += Vector2(vx, vy) * dt
	sprite.scale = Vector2.ONE * (1.15 + 0.05 * DetMath.sin(t * 6.0))
	life -= dt
	var e := _held()
	if e != null:
		e.position = position + Vector2(0.0, e.size.y * 0.5)  # (an enemy's box stands on its position)
		e.velocity = Vector2.ZERO
		e.trapped = true
		if life <= 0.0:
			e.trapped = false  # it struggles free
			_pop()
		return
	held = -1
	if life <= 0.0:
		_pop()
		return
	var r := hit_rect()
	for other in world.entities:
		if other is Enemy and other.alive and other.active and not other.dying and r.intersects(other.hit_rect()):
			if other.type.begins_with("boss_"):
				other.chip()  # (too big to trap: it bursts on it)
				_pop()
				return
			held = other.id
			other.trapped = true
			other.active = false
			life = Tuning.BUBBLE_HOLD
			vx = 0.0
			Sfx.play(&"bubble", position)
			return
	if Pvp.weapon_hits(world, int(prop("owner", -1)), r) != null:  # PvP: it bursts on a rival
		_pop()


func touch(p: Player) -> void:
	if not alive:
		return
	var e := _held()
	if e != null:  # popping it beats whatever is inside
		e.trapped = false
		e.active = true
		e.hit("star", p.position.x)
		world.credit_kill(p, e)
		_pop()
		return
	if p.velocity.y > 0.0 and p.position.y + Tuning.FEET_Y < position.y:  # landed on top: boing
		p.launch(Tuning.BUBBLE_BOUNCE_HELD if p.input.is_held(InputFrame.JUMP) else Tuning.BUBBLE_BOUNCE)
		Sfx.play(&"spring", position, 1.3)
		bounces -= 1
		if bounces <= 0:
			_pop()


func _pop() -> void:
	alive = false
	world.effect("sparkle", position)
	Sfx.play(&"pop", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([dir, vx, life, held, bounces]))
