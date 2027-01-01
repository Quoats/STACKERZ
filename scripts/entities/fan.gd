extends Entity

## A floor fan, `w` tiles wide, blowing everyone above it upward for `h` tiles.
## Players drift up against gravity (Tuning.FAN_LIFT, up to FAN_MAX_RISE).
## channel 0 = always on; otherwise it only runs while that channel is on.

var w := 2
var h := 6
var on := true


func setup() -> void:
	super()
	w = clampi(int(prop("w", 2)), 1, 12)
	h = clampi(int(prop("h", 6)), 1, 30)
	position.x += (w - 1) * TILE * 0.5  # placed at the left cell; centered over all of it
	size = Vector2(w * TILE, 16)
	for i in w:
		var s := Art.sprite("fan", "spin")
		s.position.x = (i - (w - 1) * 0.5) * TILE
		add_child(s)
	add_child(Gusts.new(self))


## The column of air it pushes in.
func zone() -> Rect2:
	return Rect2(position.x - w * TILE * 0.5, position.y - h * TILE, w * TILE, h * TILE)


func tick(_dt: float) -> void:
	var ch := int(prop("channel", 0))
	on = ch <= 0 or world.channel(ch)
	for c in get_children():
		if c is AnimatedSprite2D:
			var want := &"spin" if on else &"off"
			if (c as AnimatedSprite2D).animation != want:
				(c as AnimatedSprite2D).play(want)
	if not on:
		return
	var z := zone()
	for p in world.bodies():
		if p.dead or p.carrier != null or p.is_warping() or p.ladder:
			continue
		if z.intersects(p.body_rect()):
			# strongest near the fan, a little weaker at the top of the column
			var k := clampf((position.y - p.position.y) / z.size.y, 0.0, 1.0)
			p.wind = Tuning.FAN_LIFT * (1.0 - 0.35 * k)


func hit_rect() -> Rect2:
	return Rect2()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(on))


## Streaks of wind rising through the column (presentation only).
class Gusts extends Node2D:
	var fan

	func _init(f) -> void:
		fan = f
		z_index = 4

	var _blew := true

	func _process(_d: float) -> void:
		if fan.on != _blew or (_blew and Entity.in_sight(self, maxf(fan.w, fan.h) * 64.0 + 64.0)):
			_blew = fan.on
			queue_redraw()

	func _draw() -> void:
		if not fan.on:
			return
		var wide: float = fan.w * 64.0
		var tall: float = fan.h * 64.0
		var t := Time.get_ticks_msec() / 1000.0
		for i in int(fan.w) * 3:
			var x: float = -wide * 0.5 + (i + 0.5) * wide / (fan.w * 3)
			var y := -fmod(t * 380.0 + i * 97.0, tall)
			var a := 0.28 * (1.0 + y / tall)
			draw_line(Vector2(x, y), Vector2(x, y - 34.0), Color(1, 1, 1, a), 3.0)
