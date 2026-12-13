extends Enemy

## Walks back and forth. Stomp it, spin it, throw a friend at it.

const SKINS := {"meadow": "slime", "cave": "beetle", "snow": "penguin", "castle": "goblin", "haunt": "pumpkin", "manor": "pumpkin",
	"west": "cactus", "pirate": "crab", "desert": "scarab", "alien": "martian"}


func setup() -> void:
	super()
	size = Vector2(40, 36)
	speed = float(prop("speed", 60))
	add_body(Vector2(34, 30))
	var skin := str(prop("skin", ""))
	if skin == "" or not Art.has_sprite("walker_" + skin):
		skin = SKINS.get(theme(), "slime")
	set_sprite("walker_" + skin, "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	walk(dt)
