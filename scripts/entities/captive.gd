extends Entity

## A little friend locked in a cage. Break the cage with a spin, a ground pound or by throwing a
## player into it - and if it has a channel, solving the puzzle wired to it opens it too.
## `sprout`: which sprout is inside (-1: one picked from where the cage stands).
## Rescues count toward the level's completion and are saved.

var freed := false
var variant := 0             # which sprout (presentation; it follows its rescuer after)
var cage: AnimatedSprite2D
var buddy: AnimatedSprite2D


func setup() -> void:
	super()
	always_active = true
	size = Vector2(56, 60)
	var pick := int(prop("sprout", -1))
	if pick >= 0 and pick < Followers.CAGE_VARIANTS:
		variant = pick
	else:
		variant = posmod(cell().x * 7 + cell().y * 3, Followers.CAGE_VARIANTS)  # (the shop's pets are never in a cage)
	buddy = Art.sprite("sprout_v%d" % variant, "idle")
	buddy.position.y = -4
	add_child(buddy)
	cage = Art.sprite("cage", "closed")
	add_child(cage)
	world.rescue_total += 1
	world.rescue_kinds.append(variant)


func tick(_dt: float) -> void:
	var ch := int(prop("channel", 0))
	if not freed and ch > 0 and world.channel(ch):
		free_it()


func touch(p: Player) -> void:
	if not freed and p.thrown:
		free_it()


func hit(how: String, _from_x: float) -> void:
	if not freed and how in ["spin", "throw", "star", "pound"]:
		free_it()


func free_it() -> void:
	freed = true
	cage.play("broken")
	buddy.visible = false  # it hops out and follows its rescuer (World.followers)
	world.rescue(self)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(freed))
