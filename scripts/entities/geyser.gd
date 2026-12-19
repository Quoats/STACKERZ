extends Entity

## A steam vent (World 4) on the ground. Every `period` seconds it rumbles,
## then blasts a column of steam `h` tiles high for a moment: anyone standing
## in it gets launched up (the stronger the higher `h`). Ride it to high ledges.

enum S { IDLE, RUMBLE, BLAST }

const RUMBLE := 0.7
const BLAST := 0.9

var state := S.IDLE
var timer := 0.0
var h := 8
var power := 1000.0


func setup() -> void:
	super()
	always_active = true
	h = clampi(int(prop("h", 8)), 2, 16)
	power = sqrt(2.0 * Tuning.GRAVITY * h * TILE)
	size = Vector2(56, h * TILE)
	timer = float(prop("period", 3.0)) * (0.5 + float(id % 3) * 0.25)
	set_sprite("geyser", "idle")
	z_index = -1


func column() -> Rect2:
	return Rect2(position.x - 34.0, position.y - h * TILE, 68.0, h * TILE)


func tick(dt: float) -> void:
	timer -= dt
	match state:
		S.IDLE:
			play("idle")
			if timer <= 0.0:
				state = S.RUMBLE
				timer = RUMBLE
		S.RUMBLE:
			play("rumble")
			if timer <= 0.0:
				state = S.BLAST
				timer = BLAST
				Sfx.play(&"puff", position, 0.6)
		S.BLAST:
			play("blast")
			var col := column()
			for p in world.bodies():
				if p.dead or p.carrier != null or p.is_warping():
					continue
				if col.has_point(p.position + Vector2(0, Tuning.FEET_Y - 2.0)) and p.velocity.y > -power * 0.6:
					p.launch(-power)
			if timer <= 0.0:
				state = S.IDLE
				timer = float(prop("period", 3.0))
	queue_redraw()


func hit_rect() -> Rect2:
	return Rect2()


## The steam (presentation only).
func _draw() -> void:
	if state == S.RUMBLE:
		for i in 3:
			var k := fmod(t * 3.0 + i * 0.33, 1.0)
			draw_circle(Vector2(DetMath.sin(t * 20.0 + i) * 8.0, -12.0 - k * 40.0), 7.0 + k * 6.0, Color(1, 1, 1, 0.5 * (1.0 - k)))
	elif state == S.BLAST:
		var top := -h * TILE * clampf((BLAST - timer) / 0.15, 0.0, 1.0)
		var fade := clampf(timer / 0.3, 0.0, 1.0)
		for i in 10:
			var y := lerpf(-10.0, top, i / 9.0)
			var w := 22.0 + i * 3.0 + DetMath.sin(t * 25.0 + i) * 5.0
			draw_circle(Vector2(DetMath.sin(t * 9.0 + i * 1.7) * 6.0, y), w * 0.6, Color(1, 1, 1, 0.45 * fade))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
