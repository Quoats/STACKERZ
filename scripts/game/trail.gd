class_name Trail extends Node2D

## A cosmetic trail (MapMenus.TRAILS: bought at the shop or found in crystal
## chests, worn from the inventory): little bits left behind a player while
## they move. The bits are drawn by tools/make_trails.py (assets/gen/trails.png);
## how each trail's bits move, fade and are coloured is KINDS, which the world
## map's MapTrail shares, so a trail looks the same in a level and on the map.
## Presentation only: drawn from where the player is, never read by the simulation.

## How a trail's bits behave (anything left out is DEFAULT's):
##   life     seconds a bit lasts           every   px moved between two bits
##   size     times the 16 px art           shrink  its size at the end of its life
##   vel      px/s it drifts (y down)       kick    random extra velocity (+-)
##   grav     px/s^2 pulling it down        sway    px it wobbles side to side
##   fps      its frames loop this fast (0: they play once over its life)
##   fade     when it starts fading (part of its life)   alpha  how solid it is
##   spread   px of jitter where it's dropped
##   ground   only dropped at the feet while on the ground (paint lies flat on the map)
##   tint     "look": in the wearer's look; "hue": a rainbow; or a list of colours, one per bit
##   glow     lit up (HDR), like the glowing effects
const DEFAULT := {life = 0.55, every = 14.0, size = 1.25, vel = Vector2.ZERO, kick = Vector2.ZERO, grav = 0.0,
	sway = 0.0, fps = 0.0, shrink = 1.0, fade = 0.5, alpha = 1.0, spread = 6.0, ground = false, tint = "", glow = false}
const BRIGHT := [Color(1.0, 0.35, 0.54), Color(0.35, 0.85, 1.0), Color(1.0, 0.82, 0.23), Color(0.54, 1.0, 0.35),
	Color(0.75, 0.54, 1.0), Color(1.0, 0.54, 0.23)]
const AURORA := [Color(0.3, 1.0, 0.65), Color(0.3, 0.9, 1.0), Color(0.6, 0.5, 1.0), Color(1.0, 0.5, 0.9)]
const PASTEL := [Color(1.0, 0.75, 0.88), Color(0.75, 0.9, 1.0), Color(1.0, 0.95, 0.7), Color(0.8, 1.0, 0.82), Color(0.88, 0.78, 1.0)]
const KINDS := {
	"sparkle": {glow = true},
	"hearts": {vel = Vector2(0, -15), shrink = 0.75},
	"bubbles": {life = 0.7, vel = Vector2(0, -30), sway = 3.0},
	"fire": {vel = Vector2(0, -40), glow = true},
	"stars": {fps = 8.0, shrink = 0.35},
	"rainbow": {shrink = 0.5, tint = "hue", glow = true},
	"notes": {life = 0.9, every = 26.0, vel = Vector2(0, -28), sway = 5.0, tint = BRIGHT},
	"leaves": {life = 1.0, every = 22.0, vel = Vector2(0, 30), sway = 9.0, fps = 6.0, fade = 0.6},
	"snow": {life = 1.1, every = 22.0, vel = Vector2(0, 18), sway = 6.0, fade = 0.6},
	"coins": {life = 0.75, every = 26.0, vel = Vector2(0, -150), kick = Vector2(60, 30), grav = 520.0, fps = 12.0,
		fade = 0.7},
	"flowers": {life = 1.6, every = 30.0, ground = true, fade = 0.75, spread = 4.0},
	"zap": {life = 0.3, every = 16.0, spread = 10.0, fade = 0.3, glow = true},
	"ghosts": {life = 1.1, every = 34.0, vel = Vector2(0, -22), sway = 8.0, fps = 5.0, alpha = 0.8},
	"confetti": {life = 1.0, every = 12.0, vel = Vector2(0, -60), kick = Vector2(45, 20), grav = 160.0, sway = 4.0,
		fps = 14.0, spread = 8.0, tint = BRIGHT},
	"comet": {life = 0.4, every = 7.0, shrink = 0.25, spread = 2.0, tint = "look", glow = true},
	"bats": {life = 0.9, every = 36.0, vel = Vector2(0, -50), kick = Vector2(35, 10), sway = 4.0, fps = 10.0},
	"paint": {life = 1.8, every = 22.0, ground = true, fade = 0.7, spread = 3.0, tint = "look"},
	"petals": {life = 1.1, every = 22.0, vel = Vector2(0, 24), sway = 10.0, fps = 6.0, fade = 0.6},
	"smoke": {life = 0.8, every = 18.0, vel = Vector2(0, -30), sway = 4.0, shrink = 1.4, fade = 0.4, alpha = 0.8},
	"candy": {life = 0.9, every = 24.0, vel = Vector2(0, -90), kick = Vector2(60, 20), grav = 420.0, fps = 8.0,
		tint = BRIGHT},
	"skulls": {life = 1.0, every = 30.0, vel = Vector2(0, -26), sway = 6.0, fps = 4.0},
	"cash": {life = 1.2, every = 26.0, vel = Vector2(0, 20), sway = 10.0, fps = 8.0, fade = 0.6},
	"feathers": {life = 1.3, every = 26.0, vel = Vector2(0, 16), sway = 12.0, fps = 4.0, fade = 0.6},
	"butterflies": {life = 1.2, every = 34.0, vel = Vector2(0, -34), kick = Vector2(25, 8), sway = 10.0, fps = 12.0,
		tint = BRIGHT},
	"embers": {life = 0.7, every = 8.0, vel = Vector2(0, -50), kick = Vector2(20, 15), sway = 5.0, shrink = 0.5,
		spread = 8.0, glow = true},
	"glitter": {life = 0.5, every = 8.0, spread = 12.0, shrink = 0.6, tint = "look", glow = true},
	"slime": {life = 1.8, every = 22.0, ground = true, fade = 0.7, spread = 3.0},
	"moons": {life = 0.9, every = 28.0, vel = Vector2(0, -20), sway = 5.0, glow = true, shrink = 0.6},
	"diamonds": {life = 0.6, every = 18.0, fps = 10.0, spread = 6.0, shrink = 0.5, glow = true},
	"clovers": {life = 1.1, every = 24.0, vel = Vector2(0, 26), sway = 8.0, fps = 6.0, fade = 0.6},
	"raindrops": {life = 0.6, every = 14.0, vel = Vector2(0, 160), spread = 8.0, fade = 0.5},
	"pixels": {life = 0.6, every = 10.0, spread = 10.0, fps = 6.0, tint = BRIGHT},
	"bubblegum": {life = 0.8, every = 30.0, vel = Vector2(0, -24), sway = 4.0, fps = 5.0},
	"paws": {life = 1.6, every = 24.0, ground = true, fade = 0.7, spread = 2.0},
	"footprints": {life = 1.4, every = 20.0, ground = true, fade = 0.7, spread = 2.0},
	"orbs": {life = 0.6, every = 10.0, spread = 6.0, shrink = 0.4, tint = "look", glow = true},
	"runes": {life = 0.9, every = 26.0, vel = Vector2(0, -20), fps = 3.0, glow = true, fade = 0.5},
	"shards": {life = 0.7, every = 16.0, vel = Vector2(0, -60), kick = Vector2(40, 20), grav = 380.0, fps = 10.0},
	"sand": {life = 0.6, every = 14.0, vel = Vector2(0, -15), shrink = 1.3, fade = 0.3, alpha = 0.85},
	"dice": {life = 0.9, every = 28.0, vel = Vector2(0, -110), kick = Vector2(50, 20), grav = 480.0, fps = 10.0},
	"cards": {life = 1.1, every = 26.0, vel = Vector2(0, 22), sway = 10.0, fps = 8.0, fade = 0.6},
	"donuts": {life = 0.9, every = 30.0, vel = Vector2(0, -100), kick = Vector2(50, 20), grav = 450.0, fps = 8.0},
	"fruit": {life = 0.9, every = 30.0, vel = Vector2(0, -100), kick = Vector2(50, 20), grav = 450.0, fps = 6.0},
	"gems": {life = 0.8, every = 22.0, vel = Vector2(0, -80), kick = Vector2(40, 20), grav = 420.0, fps = 10.0},
	"rings": {life = 0.5, every = 18.0, fps = 8.0, tint = "look", glow = true, fade = 0.3},
	"chevrons": {life = 0.4, every = 16.0, fps = 8.0, tint = "look", glow = true},
	"hexes": {life = 0.6, every = 16.0, fps = 7.0, spread = 6.0, glow = true},
	"binary": {life = 0.8, every = 12.0, vel = Vector2(0, 40), spread = 10.0, fps = 4.0, glow = true},
	"planets": {life = 1.2, every = 34.0, vel = Vector2(0, -16), sway = 5.0, fps = 6.0},
	"fish": {life = 1.0, every = 30.0, vel = Vector2(0, -26), sway = 9.0, fps = 8.0},
	"balloons": {life = 1.4, every = 34.0, vel = Vector2(0, -60), sway = 6.0, fps = 4.0, tint = BRIGHT},
	"popcorn": {life = 0.8, every = 18.0, vel = Vector2(0, -130), kick = Vector2(45, 25), grav = 520.0, fps = 10.0},
	"crowns": {life = 0.9, every = 30.0, vel = Vector2(0, -22), sway = 4.0, fps = 5.0, glow = true},
	"eyes": {life = 1.0, every = 30.0, vel = Vector2(0, -12), sway = 6.0, fps = 5.0, alpha = 0.9},
	"fireworks": {life = 0.5, every = 22.0, spread = 14.0, fps = 9.0, tint = BRIGHT, glow = true},
	"bones": {life = 0.9, every = 26.0, vel = Vector2(0, -100), kick = Vector2(45, 20), grav = 450.0, fps = 10.0},
	"nebula": {life = 1.0, every = 12.0, vel = Vector2(0, -10), sway = 3.0, shrink = 1.3, tint = "hue", glow = true,
		alpha = 0.7},
	"doves": {life = 1.3, every = 34.0, vel = Vector2(0, -42), kick = Vector2(22, 8), sway = 6.0, fps = 7.0, fade = 0.6},
	"crosses": {life = 0.9, every = 28.0, vel = Vector2(0, -24), glow = true, fade = 0.5},
	"suns": {life = 0.9, every = 26.0, vel = Vector2(0, -18), fps = 5.0, shrink = 0.5, glow = true},
	"aurora": {life = 1.1, every = 11.0, vel = Vector2(0, -14), sway = 4.0, fps = 5.0, shrink = 1.3, alpha = 0.75, tint = AURORA, glow = true},
	"magma": {life = 0.9, every = 20.0, vel = Vector2(0, -95), kick = Vector2(40, 20), grav = 430.0, fps = 6.0, shrink = 0.6, glow = true},
	"mint": {life = 0.9, every = 24.0, vel = Vector2(0, -85), kick = Vector2(50, 20), grav = 400.0, fps = 9.0},
	"berries": {life = 0.9, every = 28.0, vel = Vector2(0, -95), kick = Vector2(45, 20), grav = 450.0, fps = 6.0},
	"lemons": {life = 0.9, every = 28.0, vel = Vector2(0, -100), kick = Vector2(50, 20), grav = 450.0, fps = 8.0},
	"melons": {life = 0.9, every = 28.0, vel = Vector2(0, -95), kick = Vector2(50, 20), grav = 440.0, fps = 7.0},
	"jellyfish": {life = 1.4, every = 34.0, vel = Vector2(0, -30), sway = 7.0, fps = 4.0, alpha = 0.9, glow = true},
	"stardust": {life = 0.9, every = 9.0, vel = Vector2(0, 14), sway = 3.0, fps = 8.0, spread = 12.0, tint = PASTEL, glow = true},
	"shells": {life = 1.0, every = 28.0, vel = Vector2(0, -60), kick = Vector2(35, 15), grav = 300.0, fps = 5.0},
	"cupcakes": {life = 1.0, every = 32.0, vel = Vector2(0, -26), sway = 5.0, fps = 5.0},
	"ladybugs": {life = 1.2, every = 32.0, vel = Vector2(0, -34), kick = Vector2(25, 8), sway = 8.0, fps = 12.0},
	"mushrooms": {life = 1.6, every = 30.0, ground = true, fps = 3.0, fade = 0.75, spread = 4.0},
	"puzzle": {life = 0.9, every = 24.0, vel = Vector2(0, -85), kick = Vector2(50, 20), grav = 400.0, tint = BRIGHT},
	"planes": {life = 1.3, every = 34.0, vel = Vector2(0, -30), kick = Vector2(40, 8), sway = 7.0, fps = 3.0, fade = 0.6},
	"pizza": {life = 0.9, every = 30.0, vel = Vector2(0, -100), kick = Vector2(50, 20), grav = 450.0, fps = 7.0},
	"ribbons": {life = 1.0, every = 16.0, vel = Vector2(0, 20), sway = 8.0, fps = 7.0, fade = 0.6, tint = BRIGHT},
	"toxic": {life = 0.9, every = 20.0, vel = Vector2(0, -32), sway = 5.0, fps = 5.0, shrink = 0.6, glow = true},
	# copies of the wearer's own figure, in their colour (no art of its own)
	"afterimage": {life = 0.35, every = 22.0, alpha = 0.6, fade = 0.0, spread = 0.0, tint = "look"},
}
const DROP_Y := -28.0  # px above the feet a bit is dropped (the middle of the body)
## The afterimage: the figure's shape (the sheet's alpha) in one colour.
const SILHOUETTE := """shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * tint.a);
}
"""

var kind := ""
var look := -1               # the wearer's look (a Session colour index)
var preview_speed := 0.0     # a try-on (InventoryView): bits drop as if walking this fast (px/s), drifting back
var frame_source: Callable   # a try-on's afterimage: () -> [texture, region, size, flip, centre from the feet]
var _style: Dictionary
var _dots: Array = []  # [position, age, n, afterimage: [texture, region, size, flip, centre] or null]
var _last := Vector2.INF
var _travel := 0.0
var _n := 0

static var _sheet: Texture2D
static var _styles: Dictionary = {}
static var _silhouette: ShaderMaterial


func _init(p_kind: String, p_look := -1) -> void:
	kind = p_kind
	look = p_look
	_style = style(kind)
	z_index = -1
	name = "Trail"


func _ready() -> void:
	top_level = preview_speed <= 0.0  # (in a level the bits stay where they were dropped)
	_dress()


func _dress() -> void:
	material = silhouette_material() if kind == "afterimage" \
		else Vfx.sheet_material("", bool(_style.glow), look if str(_style.tint) == "look" else -1, Vfx.View.CANVAS)


func _process(delta: float) -> void:
	var p := get_parent() as Player
	if p != null and p.color != look:
		look = p.color
		_dress()
	var ground := bool(_style.ground)
	var every := float(_style.every)
	if preview_speed > 0.0:
		_travel += preview_speed * delta
		if _travel >= every:
			_travel -= every
			_drop(Vector2(0.0, 0.0 if ground else DROP_Y), null)
	elif p != null:
		var at := p.global_position + Vector2(0.0, Tuning.FEET_Y + (0.0 if ground else DROP_Y))
		if p.visible and (not ground or p.grounded) and (_last == Vector2.INF or at.distance_to(_last) > every):
			_last = at
			_drop(at, p)
	for d in _dots:
		d[1] += delta
	while not _dots.is_empty() and _dots[0][1] > float(_style.life):
		_dots.pop_front()
	if not _dots.is_empty() or _drawn:  # (nothing left behind you: nothing to draw, once it's wiped)
		_drawn = not _dots.is_empty()
		queue_redraw()


var _drawn := false


func _drop(at: Vector2, p: Player) -> void:
	_n += 1
	var k := float(_style.spread) / 6.0
	var jitter := Vector2(float((_n * 37) % 13) - 6.0, float((_n * 53) % 11) - 5.0) * k
	var copy: Variant = null
	if kind == "afterimage":
		if p != null:  # the frame the wearer is showing right now
			var tex := SpriteLibrary.frames().get_frame_texture(p.sprite.animation, p.sprite.frame) as AtlasTexture
			if tex == null:
				return
			copy = [tex.atlas, tex.region, tex.region.size * p.sprite.scale.abs(), p.sprite.flip_h,
				p.sprite.global_position - at]
		elif frame_source.is_valid():
			copy = frame_source.call()
			copy[4] -= at
		else:
			return
	_dots.append([at + jitter, 0.0, _n, copy])


func _draw() -> void:
	var sheet := sheet_texture()
	var ground := bool(_style.ground)
	var origin := global_position if top_level else Vector2.ZERO
	for d in _dots:
		var age: float = d[1]
		var n: int = d[2]
		var at: Vector2 = d[0] + drift(_style, age, n) - origin
		if preview_speed > 0.0:
			at.x -= preview_speed * age
		var c := colour(_style, n) if d[3] == null else afterimage_colour(look)
		c.a *= alpha(_style, age)
		if d[3] != null:
			var a: Array = d[3]
			draw_set_transform(at + a[4], 0.0, Vector2(-1.0 if a[3] else 1.0, 1.0))
			draw_texture_rect_region(a[0], Rect2(-a[2] * 0.5, a[2]), a[1], c)
			draw_set_transform(Vector2.ZERO)
			continue
		var r := region(kind, n, age)
		var sz := r.size * scale_at(_style, age)
		draw_texture_rect_region(sheet, Rect2(at - Vector2(sz.x * 0.5, sz.y if ground else sz.y * 0.5), sz), r, c)


# ---- shared with MapTrail and the inventory ----

static func info() -> Dictionary:
	return Art.atlas().get("trails", {})


static func sheet_texture() -> Texture2D:
	if _sheet == null:
		var key := "path_ink" if Art.ink_on() and info().has("path_ink") else "path"
		_sheet = load(str(info().get(key, "res://assets/gen/trails.png")))
	return _sheet


## The "art_style" setting changed (Hats.clear_cache calls this).
static func clear_cache() -> void:
	_sheet = null


static func style(p_kind: String) -> Dictionary:
	if not _styles.has(p_kind):
		var st := DEFAULT.duplicate()
		st.merge(KINDS.get(p_kind, {}), true)
		_styles[p_kind] = st
	return _styles[p_kind]


## Where bit `n` of a trail is in the sheet at `age` (`top`: paint seen from above, on the map).
static func region(p_kind: String, n: int, age: float, top := false) -> Rect2:
	var k: Dictionary = info().get("kinds", {}).get(p_kind, {})
	var cell := float(info().get("cell", 16))
	var frames := maxi(int(k.get("frames", 1)), 1)
	var st := style(p_kind)
	var f := (int(age * float(st.fps)) + n) % frames if float(st.fps) > 0.0 \
		else mini(int(age / float(st.life) * frames), frames - 1)
	var row := int(k.get("top", k.get("row", 0))) if top else int(k.get("row", 0)) + n % maxi(int(k.get("variants", 1)), 1)
	return Rect2(f * cell, row * cell, cell, cell)


## A trail's look in a little picture (its first frame): the inventory's and the shop's.
static func icon(p_kind: String) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = sheet_texture()
	at.region = region(p_kind, 0, 0.0)
	return at


## How far bit `n` has moved from where it was dropped (px, y down).
static func drift(st: Dictionary, age: float, n: int) -> Vector2:
	var kick: Vector2 = st.kick
	var v: Vector2 = st.vel + Vector2(kick.x * _rand(n, 1), kick.y * _rand(n, 2))
	var o := v * age + Vector2(0.0, 0.5 * float(st.grav) * age * age)
	if float(st.sway) > 0.0:
		o.x += float(st.sway) * sin(age * 6.0 + n)
	return o


static func alpha(st: Dictionary, age: float) -> float:
	var t := age / float(st.life)
	var fade := float(st.fade)
	return float(st.alpha) * (1.0 if t < fade else clampf(1.0 - (t - fade) / maxf(1.0 - fade, 0.01), 0.0, 1.0))


static func scale_at(st: Dictionary, age: float) -> float:
	return float(st.size) * lerpf(1.0, float(st.shrink), clampf(age / float(st.life), 0.0, 1.0))


## Bit `n`'s colour (a trail in the wearer's look is tinted by its material instead).
static func colour(st: Dictionary, n: int) -> Color:
	var tint: Variant = st.tint
	if tint is Array and not (tint as Array).is_empty():
		return tint[n % (tint as Array).size()]
	if str(tint) == "hue":
		return Color.from_hsv(fmod(n * 0.08, 1.0), 0.75, 1.0)
	return Color.WHITE


static func afterimage_colour(p_look: int) -> Color:
	return Session.look_color(maxi(p_look, 0)).lightened(0.35)


static func silhouette_material() -> ShaderMaterial:
	if _silhouette == null:
		var sh := Shader.new()
		sh.code = SILHOUETTE
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = sh
	return _silhouette


## A number in -1..1 from bit `n` (the same every time).
static func _rand(n: int, salt: int) -> float:
	return float(absi(hash([n, salt])) % 2001) / 1000.0 - 1.0
