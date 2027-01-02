extends Entity

## Guides (wise old folks with tips) and signs. While any player is close, a
## speech bubble shows, paging through `lines` every few seconds.
## Purely informational: nothing here changes gameplay.

const PAGE_TIME := 3.5

var near := false
var lines: Array = []
var _page_t := 0.0
var _page := -1


func setup() -> void:
	super()
	always_active = true
	if type == "sign":
		lines = [str(prop("text", "..."))]
		size = Vector2(44, 44)
		set_sprite("sign", "idle")
	else:
		var l: Variant = prop("lines", ["Hello there!"])
		lines = l if l is Array else str(l).split("|")
		if lines.is_empty():
			lines = ["..."]
		size = Vector2(40, 56)
		var skin := str(prop("skin", "green"))
		set_sprite("guide_" + (skin if Art.has_sprite("guide_" + skin) else "green"), "idle")


func tick(_dt: float) -> void:
	near = false
	for p in world.players:
		if absf(p.position.x - position.x) < 190.0 and not p.dead and p.position.distance_to(position) < 190.0:
			near = true
			return


func _process(delta: float) -> void:
	if near:
		_page_t += delta
		var page := int(_page_t / PAGE_TIME) % lines.size()
		if page != _page:
			_page = page
			say(str(lines[page]).replace("\\n", "\n"))
			Sfx.play(&"talk", global_position)
		if type == "guide":
			play("talk" if fmod(_page_t, PAGE_TIME) < 1.2 else "idle")
	elif _page != -1:
		_page = -1
		_page_t = 0.0
		say("")
		play("idle")
