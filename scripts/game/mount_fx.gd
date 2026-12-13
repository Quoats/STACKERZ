class_name MountFx

## Each mount's own sprint and ground-pound effects and sounds (presentation only: the
## simulation never reads any of this). Sounds are tools/make_sfx.py's mount_<kind>_sprint
## and mount_<kind>_pound.

## kind -> [trail colour, impact colour, dust count, shake]
const STYLE := {
	"lizard": [Color(0.45, 0.85, 0.4), Color(0.6, 1.0, 0.5), 5, 4.0],
	"yak": [Color(0.92, 0.95, 1.0), Color(0.85, 0.92, 1.0), 10, 9.0],
	"bat": [Color(0.55, 0.35, 0.8), Color(0.75, 0.5, 1.0), 6, 5.0],
	"horse": [Color(0.8, 0.65, 0.45), Color(1.0, 0.85, 0.4), 8, 6.0],
	"turtle": [Color(0.55, 0.8, 1.0), Color(0.7, 0.9, 1.0), 9, 6.0],
	"camel": [Color(0.95, 0.82, 0.55), Color(1.0, 0.9, 0.6), 12, 7.0],
	"saucer": [Color(0.55, 1.0, 0.45), Color(0.7, 1.0, 0.55), 6, 5.0],
}


static func _style(kind: String) -> Array:
	return STYLE.get(kind, STYLE["horse"])


## Starting a sprint: the mount's call, and a burst behind it.
static func sprint_start(world: World, p: Player) -> void:
	var st := _style(p.mount)
	var feet := p.position + Vector2(-p.facing * 20.0, Tuning.FEET_Y)
	Sfx.play(StringName("mount_%s_sprint" % p.mount), p.position)
	Juice.dust(world._fx, feet, int(st[2]), -p.facing, 1.3, st[0])


## Every so often while sprinting: a trail kicked up behind.
static func sprint_trail(world: World, p: Player) -> void:
	var st := _style(p.mount)
	var feet := p.position + Vector2(-p.facing * 22.0, Tuning.FEET_Y - (14.0 if p.mount in ["bat", "saucer"] else 0.0))
	Juice.dust(world._fx, feet, 2, -p.facing, 0.8, st[0])


## A pound landing on a mount: its own impact on top of the usual shockwave.
static func pound(world: World, p: Player) -> void:
	var st := _style(p.mount)
	var feet := p.position + Vector2(0, Tuning.FEET_Y)
	Sfx.play(StringName("mount_%s_pound" % p.mount), p.position)
	Juice.ring(world._fx, feet, st[1])
	Juice.dust(world._fx, feet, int(st[2]), -1.0, 1.5, st[1])
	Juice.dust(world._fx, feet, int(st[2]), 1.0, 1.5, st[1])
	if p.mount == "yak" or p.mount == "camel":
		Juice.shockwave(world._fx, feet, 120.0)
	world.shake(float(st[3]))
