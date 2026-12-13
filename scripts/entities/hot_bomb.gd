extends Entity

## Hot Potato's bomb, bobbing over whoever has it (Minigame.it), its fuse
## fizzing faster as it runs down. Presentation only: Minigame owns the rules.

func setup() -> void:
	super()
	always_active = true
	z_index = 6
	set_sprite("bomber", "lit")


func hit_rect() -> Rect2:
	return Rect2()


func tick(_dt: float) -> void:
	var mg: Minigame = world.minigame
	var h: Player = world._player(mg.it) if mg != null else null
	if h == null or h.dead:
		visible = false
		return
	visible = true
	position = h.position + Vector2(0, -64.0 + DetMath.sin(t * 8.0) * 4.0)
	if sprite != null:
		sprite.speed_scale = clampf(3.0 - mg.fuse / 4.0, 1.0, 4.0)
		sprite.modulate = Color(1.0, 0.6, 0.6) if mg.fuse < 3.0 and int(mg.fuse * 6.0) % 2 == 0 else Color.WHITE
