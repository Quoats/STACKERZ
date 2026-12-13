extends Entity

## A Battle item box: a rainbow "?" cube. Touch it for a random power-up from
## any world (or a Star); then it's an empty frame for RESPAWN seconds. The pick
## is a hash of the box and the tick, so every machine picks the same.

const RESPAWN := 8.0
const POOL: Array[String] = ["speed", "jump", "triple_jump", "wings", "lasso", "spurs", "cutlass", "parrot",
	"ankh", "sun_disc", "blaster", "moon_boots", "bubbles", "bow", "fire_flower", "hammer", "claws", "jetpack", "magnet", "star"]

var wait := 0.0
var picks := 0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(52, 52)
	set_sprite("item_box", "spin")
	sprite.material = Rainbow.mix_2d_material()  # (its rim round the rainbow with every ? box)


func hit_rect() -> Rect2:
	return Rect2() if wait > 0.0 else super()


func tick(dt: float) -> void:
	if wait > 0.0:
		wait = maxf(wait - dt, 0.0)
		if wait <= 0.0:
			play("spin")
			world.effect("sparkle", position + Vector2(0, -26))
			Sfx.play(&"item_appear", position, 1.2)
	if sprite != null:
		sprite.position.y = DetMath.sin(t * 3.0 + float(id)) * 4.0  # (a little bob, just for show)


func touch(p: Player) -> void:
	if wait > 0.0 or p.dead:
		return
	picks += 1
	var kind := POOL[absi(hash(Vector2i(id * 7919 + picks * 104729, world.tick_count))) % POOL.size()]
	p.give(kind)
	wait = RESPAWN
	play("empty")
	world.powered_up(p, kind, position)
	world.effect("sparkle", position + Vector2(0, -26))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([wait, picks]))
