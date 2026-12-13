class_name GhostRunner extends Node2D

## Speedrun mode's ghost: P1's best run of this level, replayed as a see-through
## runner next to you. World records P1's position every RATE ticks while the
## clock runs and saves it when the run beats the best time; this plays it back
## against the run clock (World.elapsed). Presentation only.

const RATE := 2                       # a sample every this many ticks (30 a second)
const DIR := "user://ghosts/"

var world: World
var points := PackedVector2Array()
var sprite: AnimatedSprite2D


static func path_for(level_key: String) -> String:
	return DIR + level_key.get_file().get_basename() + ".ghost"


static func load_points(level_key: String) -> PackedVector2Array:
	var f := FileAccess.open(path_for(level_key), FileAccess.READ)
	if f == null:
		return PackedVector2Array()
	var v: Variant = f.get_var()
	return v if v is PackedVector2Array else PackedVector2Array()


static func save_points(level_key: String, pts: PackedVector2Array) -> void:
	if not Session.persist:
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(path_for(level_key), FileAccess.WRITE)
	if f != null:
		f.store_var(pts)


func _init(p_world: World, pts: PackedVector2Array) -> void:
	world = p_world
	points = pts
	z_index = 3
	name = "Ghost"
	sprite = AnimatedSprite2D.new()
	SpriteLibrary.dress(sprite, 6)  # white
	sprite.modulate = Color(0.75, 0.9, 1.0, 0.45)
	sprite.position = Tuning.SPRITE_OFFSET  # (drawn like a player: the position is their middle)
	sprite.play(&"run")
	add_child(sprite)


func _process(_d: float) -> void:
	if points.is_empty():
		visible = false
		return
	var f := world.elapsed * Engine.physics_ticks_per_second / RATE
	var i := int(f)
	if i >= points.size() - 1:
		position = points[points.size() - 1]
		sprite.play(&"idle")
		return
	visible = true
	var a := points[i]
	var b := points[i + 1]
	position = a.lerp(b, f - i)
	if absf(b.x - a.x) > 0.5:
		sprite.flip_h = b.x < a.x
	var anim := &"run" if absf(b.x - a.x) > 1.0 else (&"jump" if b.y < a.y - 1.0 else &"idle")
	if sprite.sprite_frames.has_animation(anim) and sprite.animation != anim:
		sprite.play(anim)
