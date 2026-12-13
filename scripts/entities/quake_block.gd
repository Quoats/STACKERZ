extends Entity

## A cracked stone slab, 2 tiles wide and `h` tall, standing on the cell it's
## placed in (and the one to its right). Nothing breaks it but friends ground
## pounding together right next to it (a synced pound: `need` of them, fewer
## when fewer are playing). A lone pound beside it only knocks dust off.

var h := 3
var broken := false
var body: StaticBody2D
var _hint_t := 0.0


func setup() -> void:
	super()
	always_active = true
	h = clampi(int(prop("h", 3)), 1, 8)
	position.x += TILE * 0.5
	size = Vector2(2 * TILE, h * TILE)
	body = StaticBody2D.new()
	body.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	cs.shape = r
	cs.position = Vector2(0, -size.y * 0.5)
	body.add_child(cs)
	add_child(body)
	for i in h:
		var s := Sprite2D.new()
		s.texture = Art.frames("quake_slab").get_frame_texture(&"idle", 0 if i == 0 else (1 if i < h - 1 else 2))
		s.position = Vector2(0, -TILE * (i + 0.5))
		add_child(s)


func need() -> int:
	return maxi(1, mini(int(prop("need", 2)), world.playing_count()))


func quake(group: Array[Player], center: Vector2) -> void:
	if broken:
		return
	var near := group.filter(func(p: Player) -> bool:
		return absf(p.position.x - position.x) <= Tuning.SLAB_REACH and absf(p.position.y + Tuning.FEET_Y - position.y) <= h * TILE + 8.0)
	if near.is_empty():
		return
	if near.size() >= need():
		broken = true
		body.queue_free()
		for c in get_children():
			if c is Sprite2D:
				c.queue_free()
		for i in h:
			world.effect("poof", position + Vector2(0, -TILE * (i + 0.5)))
		Juice.dust(world._fx, position, 16, 0.0, 1.6, Color(0.7, 0.66, 0.6, 0.9))
		Sfx.play(&"crumble", position, 0.7)
		Sfx.play(&"boom", position, 1.3)
		world.shake(6.0)
	else:
		Juice.dust(world._fx, position + Vector2(0, -h * TILE * 0.5), 5, 0.0, 0.8, Color(0.7, 0.66, 0.6, 0.8))
		Sfx.play(&"thud", position, 1.2)
		_hint_t = 2.0


func hit_rect() -> Rect2:
	return Rect2()


func _process(delta: float) -> void:
	_hint_t = maxf(_hint_t - delta, 0.0)
	say("Pound together! (%d)" % need() if _hint_t > 0.0 and not broken else "")


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(broken))
