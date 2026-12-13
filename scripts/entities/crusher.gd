extends Enemy

## A heavy stone block. Waits until a player is underneath, then slams down,
## rests, and slowly rises. Solid, so you can ride on top. Can't be defeated.

enum S { WAIT, SHAKE, FALL, REST, RISE }

var state := S.WAIT
var timer := 0.0
var origin := Vector2.ZERO
var body: AnimatableBody2D


func setup() -> void:
	super()
	size = Vector2(88, 108)
	stompable = false
	spin_kills = false
	throw_kills = false
	harmful = false
	origin = position
	body = AnimatableBody2D.new()
	body.collision_layer = 1
	body.sync_to_physics = true
	body.top_level = true  # moves by its own transform (see mover.gd)
	body.position = position
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(92, 110)
	cs.shape = r
	cs.position = Vector2(0, -55)
	body.add_child(cs)
	add_child(body)
	set_sprite("crusher", "idle")


func tick(dt: float) -> void:
	match state:
		S.WAIT:
			for p in world.players:
				if not p.is_dead() and absf(p.position.x - position.x) < 72.0 \
						and p.position.y > position.y and p.position.y < position.y + 12 * TILE:
					state = S.SHAKE
					timer = 0.25
					play("angry")
					break
		S.SHAKE:
			timer -= dt
			if sprite != null:
				sprite.position.x = 2.0 if int(timer * 40.0) % 2 == 0 else -2.0
			if timer <= 0.0:
				state = S.FALL
				velocity.y = 0.0
				if sprite != null:
					sprite.position.x = 0.0
		S.FALL:
			velocity.y = minf(velocity.y + 3200.0 * dt, 1500.0)
			var floor_y := _floor_below()
			var ny := position.y + velocity.y * dt
			if ny >= floor_y:
				position.y = floor_y
				state = S.REST
				timer = 1.0
				Sfx.play(&"thud", position)
				world.shake(10.0)
			else:
				position.y = ny
		S.REST:
			timer -= dt
			if timer <= 0.0:
				state = S.RISE
		S.RISE:
			position.y = move_toward(position.y, origin.y, 140.0 * dt)
			if position.y <= origin.y:
				state = S.WAIT
				play("idle")
	body.position = position


func _floor_below() -> float:
	var best := world.level.bounds.end.y
	for dx in [-40.0, 0.0, 40.0]:
		var c := Level.cell_of(Vector2(position.x + dx, position.y + 1.0))
		for cy in range(c.y, world.level.height):
			if world.level.is_solid_cell(Vector2i(c.x, cy)):
				best = minf(best, cy * TILE)
				break
	return best


func touch(p: Player) -> void:
	if state == S.FALL and p.position.y + Tuning.FEET_Y > hit_rect().position.y + 12.0:
		p.hurt()


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
