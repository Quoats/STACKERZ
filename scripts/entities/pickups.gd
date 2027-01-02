extends Entity

## Small things you touch once: spring, coin, medal, power-up, 1-up heart, checkpoint, goal.
## One script, switched on `type`, keeps the catalog compact.

const POWER_KINDS := ["speed", "jump", "triple_jump", "star", "1up", "wings",
	"lasso", "spurs", "cutlass", "parrot", "ankh", "sun_disc", "blaster", "moon_boots", "bubbles", "bow",
	"fire_flower", "hammer", "claws", "jetpack", "magnet", "twin"]

var kind := ""
var n := 1
var look := ""                 # a coin's look (CoinKinds: gold, silver, bronze, red, green); its worth is `n`
var reached := false
var boing := 0.0
var rise := 0.0
var pop := Vector2.ZERO        # a power-up knocked out the bottom or side of a block: moving (falls, slides to a stop)
var popping := false
var base_y := 0.0
## A checkpoint: whose flag it is (the last player to run past it: it takes their colour), -1 nobody
## yet; who's on its far side now (each one passing it spins it); and the spin, presentation only.
var flag_slot := -1
var _past: Dictionary = {}     # slot -> true while that player is past the pole
var _spin := 0.0
const SPIN_TIME := 0.55
const FLAG_SHADER := """
shader_type canvas_item;
render_mode unshaded;  // (bright in a dark level, like the players: it's where you come back)
// The checkpoint's flag cloth in its owner's colour: the pixels near the cloth's own hue (green in
// the hand-drawn art, yellow in the pixel art) take the new colour, keeping their shading.
uniform vec4 tint : source_color = vec4(1.0);
uniform float src_hue = 0.38;
uniform float on = 0.0;
vec3 hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 h = hsv(c.rgb);
	float dh = abs(fract(h.x - src_hue + 0.5) - 0.5);
	float m = on * step(dh, 0.17) * step(0.1, h.y);  // (wide enough for the cloth's soft edge by the pole: no green left)
	// (COLOR comes in already multiplied by the texture: keep only its alpha, or the art goes dark twice)
	COLOR = vec4(mix(c.rgb, tint.rgb * clamp(h.z / 0.6, 0.55, 1.0), m), COLOR.a);  // (its main face at the full colour: white reads white)
}
"""
static var _flag_shader: Shader
static var _rim_shader: Shader
const RIM_SHADER := """
shader_type canvas_item;
render_mode unshaded;
// a silhouette of the flag in one colour (its outline rings: see _outline_flag)
uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	COLOR = vec4(col.rgb, step(0.5, texture(TEXTURE, UV).a) * col.a);
}
"""


## The players' outline on the flag too (white, then a thin ink edge round that), so it stands out
## against a dark level: silhouettes of it behind it, nudged out all round. Children of the sprite,
## so they spin with it, and they follow its frame (off / on). Presentation only.
## The small gold cross a checkpoint's pole is topped with.
func _flag_cross() -> void:
	var art := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	if art == null:
		return
	var sz := art.get_size()
	var top := Vector2(0.36, 0.12) if Art.is_smooth("checkpoint") else Vector2(0.3, 0.13)  # (the pole's top in its picture)
	var c := Node2D.new()
	c.position = sprite.offset + sz * top - (sz * 0.5 if sprite.centered else Vector2.ZERO)
	c.scale = Vector2.ONE * sz.y / 112.0
	c.draw.connect(func() -> void:
		for ring: Array in [[3.5, Color(0.1, 0.07, 0.12)], [2.0, Color.WHITE], [0.0, Color(1.0, 0.8, 0.25)]]:
			var g: float = ring[0]
			c.draw_rect(Rect2(-2.0, -20.0, 4.0, 22.0).grow(g), ring[1])
			c.draw_rect(Rect2(-7.5, -14.5, 15.0, 4.0).grow(g), ring[1]))
	sprite.add_child(c)


func _outline_flag() -> void:
	if _rim_shader == null:
		_rim_shader = Shader.new()
		_rim_shader.code = RIM_SHADER
	var rims: Array[AnimatedSprite2D] = []
	for ring in [[3.5, Color(0.1, 0.07, 0.12)], [2.0, Color(1.0, 1.0, 1.0)]]:
		var mat := ShaderMaterial.new()
		mat.shader = _rim_shader
		mat.set_shader_parameter(&"col", ring[1])
		for k in 8:
			var r := AnimatedSprite2D.new()
			r.sprite_frames = sprite.sprite_frames
			r.centered = sprite.centered
			r.offset = sprite.offset + Vector2.RIGHT.rotated(k * TAU / 8.0) * float(ring[0])
			r.material = mat
			r.show_behind_parent = true
			r.animation = sprite.animation
			r.frame = sprite.frame
			sprite.add_child(r)
			rims.append(r)
	var follow := func() -> void:
		for r in rims:
			r.animation = sprite.animation
			r.frame = sprite.frame
	sprite.animation_changed.connect(follow)
	sprite.frame_changed.connect(follow)


func setup() -> void:
	super()
	set_process(type == "light_coin" or type == "dark_coin")  # (only those look round for whose side they're on)
	if (type == "light_coin" or type == "dark_coin") and not Session.experimental():
		alive = false  # (the experimental update's: not there without it)
		visible = false
	match type:
		"spring":
			size = Vector2(36, 30)
			set_sprite("spring", "idle")
		"coin", "red_coin", "green_coin":
			if def.has("px"):
				position = Vector2(float(def.px), float(def.py))
			else:
				position = Level.cell_rect(cell()).get_center() + Vector2(0, 12)
			size = Vector2(30, 30)
			look = _coin_look()
			n = CoinKinds.value(look)
			set_sprite(look, "spin")
			if look == CoinKinds.RED:
				sprite.scale = Vector2.ONE * 1.2  # (a bit bigger: worth five)
			if type == "green_coin":
				n = clampi(int(prop("n", 1)), 1, CoinKinds.GREEN_PER_PLACE)
				world.greens_total += 1
				sprite.scale = Vector2.ONE * 1.15
				if world.has_green(n):
					sprite.modulate.a = 0.45  # already found on an earlier visit
		"light_coin", "dark_coin":
			if def.has("px"):
				position = Vector2(float(def.px), float(def.py))
			else:
				position = Level.cell_rect(cell()).get_center() + Vector2(0, 12)
			size = Vector2(34, 34)
			n = clampi(int(prop("n", 1)), 1, 3)
			look = "coin" if type == "light_coin" else "coin_silver"
			set_sprite(look, "spin")
			sprite.scale = Vector2.ONE * 1.2
			sprite.self_modulate = Color(1.25, 1.05, 0.7) if type == "light_coin" else Color(0.62, 0.42, 1.15)
			set_process(true)
		"seed":
			position.y -= 8.0
			size = Vector2(34, 34)
			set_sprite(Session.seed_sheet(world.level_key), "idle")
			world.seeds_total += 1
			n = clampi(int(prop("n", world.seeds_total)), 1, Seeds.MOST)
			if world.has_seed(n):
				sprite.modulate.a = 0.4  # already found: there's one of each
		"scroll":
			position.y -= 4.0
			size = Vector2(40, 42)
			n = clampi(int(prop("n", 1)), 1, 8)
			set_sprite("scroll", VerseWax.anim(MapFaith.level_place(world.level_key, n)))  # (its verse's own stamp)
			world.scrolls_total += 1
			if world.has_scroll(n):
				sprite.modulate.a = 0.45  # already found on an earlier visit
		"golden_sprout":
			position.y -= 6.0
			size = Vector2(40, 40)
			var v := Followers.hidden_of_world(int(prop("world", maxi(Session.world_index_of(world.level_key), 0))))
			set_sprite("sprout_v%d" % v, "idle")
			sprite.scale = Vector2.ONE * 1.25  # (a little bigger, and sparkling in every colour: something to spot)
			sprite.add_child(Followers.glitter(1.0, PetGrowth.Stage.RAINBOW))
			if Session.roster.any(func(e: Dictionary) -> bool: return Session.pets_of(int(e.slot)).has(v)):
				sprite.modulate.a = 0.5  # (met already: it can still join you again)
		"medal":
			position.y -= 12.0
			size = Vector2(44, 44)
			n = clampi(int(prop("n", 1)), 1, CoinKinds.GREEN_CROWN)  # (4: the green crown, ten green coins' prize)
			set_sprite(Art.crown_sheet(n), "spin")
			if n < CoinKinds.GREEN_CROWN and Session.has_medal(world.level_key, n):
				sprite.modulate.a = 0.45  # already collected on an earlier run
		"powerup", "heart":
			if def.has("px"):
				position = Vector2(float(def.px), float(def.py))
			kind = "1up" if type == "heart" else str(prop("kind", "speed"))
			if not kind in POWER_KINDS:
				kind = "speed"
			size = Vector2(36, 36)
			set_sprite("power_" + kind, "glow")
			if kind == "1up":  # (a crystal heart: its rim in the colour of the moment, as the islands')
				sprite.material = Rainbow.mix_2d_material()
			rise = 0.4 if bool(prop("from_block", false)) else 0.0
			base_y = position.y
			if prop("pop_y", null) != null:
				pop = Vector2(float(prop("pop_x", 0.0)), float(prop("pop_y", 0.0)))
				popping = true
		"checkpoint":
			always_active = true
			set_sprite("checkpoint", "off")
			if _flag_shader == null:
				_flag_shader = Shader.new()
				_flag_shader.code = FLAG_SHADER
			var mat := ShaderMaterial.new()
			mat.shader = _flag_shader
			mat.set_shader_parameter(&"src_hue", 0.38 if Art.is_smooth("checkpoint") else 0.11)
			sprite.material = mat
			_outline_flag()
			_flag_cross()
		"goal":
			always_active = true
			set_sprite("goal", "wave")
			world.goal_x = position.x
		"goal_interact":
			always_active = true
			size = Vector2(104, 168)
			set_sprite("goal_red", "wave")


func tick(dt: float) -> void:
	match type:
		"coin", "red_coin", "green_coin":
			if world.pulls:
				_magnet(dt)
		"spring":
			boing = maxf(boing - dt, 0.0)
			play("boing" if boing > 0.0 else "idle")
		"powerup", "heart":
			if rise > 0.0:
				rise = maxf(rise - dt, 0.0)
				position.y = base_y + rise / 0.4 * 48.0
			if popping:
				_pop_move(dt)
		"checkpoint":
			_checkpoint_tick(dt)


## What bots leave for the people to find (BotBrain.leaves), besides hearts.
const THEIRS := ["green_coin", "light_coin", "dark_coin", "medal", "seed", "scroll", "golden_sprout"]


## Each player running past the pole (left to right) spins the flag round with a ding, and it takes
## their colour. The first one also makes it this level's checkpoint (World.reach_checkpoint).
func _checkpoint_tick(dt: float) -> void:
	for p in world.players:
		if p.is_dead():
			continue
		var past := p.position.x >= position.x - 8.0
		if past and not _past.get(p.slot, false):
			_past[p.slot] = true
			if p.slot != flag_slot:
				flag_slot = p.slot
				_spin = SPIN_TIME
				play("on")
				var mat := sprite.material as ShaderMaterial
				if mat != null:
					mat.set_shader_parameter(&"on", 1.0)
					mat.set_shader_parameter(&"tint", Session.look_color(p.color))
				if reached:
					Sfx.play(&"checkpoint", position, 1.15 + 0.05 * (p.slot % 4))  # (a lighter ding: someone else's now)
			if not reached:
				reached = true
				world.reach_checkpoint(self)
		elif not past and p.position.x < position.x - 60.0:
			_past.erase(p.slot)  # (well back behind it: running past again spins it again)
	if _spin > 0.0:
		_spin = maxf(_spin - dt, 0.0)
		var k := 1.0 - _spin / SPIN_TIME
		# two full turns, fast then settling (presentation only)
		sprite.scale.x = cos(k * k * TAU * 2.0)
		if _spin == 0.0:
			sprite.scale.x = 1.0


## A power-up knocked out the bottom or side of a block: it falls, bounces off
## walls and slides to a stop on the ground.
func _pop_move(dt: float) -> void:
	pop.y = minf(pop.y + Tuning.GRAVITY * 0.8 * dt, Tuning.MAX_FALL)
	var next := position + pop * dt
	if pop.x != 0.0 and world.level.is_solid_cell(Level.cell_of(next + Vector2(signf(pop.x) * 18.0, -18.0))):
		pop.x = -pop.x
		next.x = position.x
	var below := Level.cell_of(next)
	if pop.y > 0.0 and world.level.is_solid_cell(below):
		next.y = below.y * Level.TILE
		pop.y = 0.0
		pop.x *= 0.85
		if absf(pop.x) < 10.0:
			popping = false
	position = next
	if position.y > world.level.bounds.end.y + 100.0:
		alive = false


## A coin's look: a red coin's red; one the level's maker gave a look keeps it; else one picked by its cell
## (CoinKinds.ordinary: gold, silver or bronze, now and then red). One spawned mid-game (a brick's, a
## minigame's) or any in a minigame is never red: their worth stays one.
func _coin_look() -> String:
	match type:
		"red_coin":
			return CoinKinds.RED
		"green_coin":
			return CoinKinds.GREEN
	var want := str(prop("look", ""))
	if want in CoinKinds.LOOKS or want == CoinKinds.RED:
		return want
	var c := Level.cell_of(position) if def.has("px") else cell()
	return CoinKinds.ordinary(c.x, c.y, not def.has("px") and world.level != null and world.level.minigame.is_empty())


## Coin Magnet: a coin near someone wearing one flies to them (and is caught
## by touching them, as usual). The nearest one wins; ties go to the lower slot.
func _magnet(dt: float) -> void:
	var best: Player = null
	var best_d := Tuning.MAGNET_REACH
	for p in world.players:
		if p.powers.has("magnet") and not p.is_dead():
			var d := (p.position + Vector2(0, -20)).distance_to(position)
			if d < best_d:
				best = p
				best_d = d
	if best == null:
		_pet_pull(dt)
		return
	var to := best.position + Vector2(0, -20) - position
	position += to.normalized() * minf(Tuning.MAGNET_SPEED * dt, to.length())


## A flying buddy's perk (PetGrowth): the same, from nearer by and gentler.
func _pet_pull(dt: float) -> void:
	var best: Player = null
	var best_d := INF
	for p in world.players:
		if p.pet_pull > 0 and not p.is_dead():
			var d := (p.position + Vector2(0, -20)).distance_to(position)
			if d < best_d and d < PetGrowth.pull_reach(p.pet_pull):
				best = p
				best_d = d
	if best != null:
		var to := best.position + Vector2(0, -20) - position
		position += to.normalized() * minf(PetGrowth.PULL_SPEED * dt, to.length())


func touch(p: Player) -> void:
	if type in THEIRS or type in ["coin", "red_coin", "powerup", "heart"]:
		var gets = BotBrain.finder(p, world, (type in THEIRS or kind == "1up") and BotBrain.leaves(p, world) or type == "powerup" and BotBrain.leaves_power(p, world))
		if gets == null:
			return  # (a bot: that's for the people)
		p = BotBrain.fetched(gets, world) if type in ["coin", "red_coin"] else gets
	match type:
		"goal_interact":
			if p.input.just(InputFrame.GRAB) and not p.finished and not p.dead and world.room.size.x == 0.0:
				world.finish_player(p)
		"spring":
			if p.can_stomp(hit_rect().position.y):
				var pounded := p.pound == Player.Pound.DROP
				p.launch(-1900.0 if pounded else (-1600.0 if p.input.is_held(InputFrame.JUMP) else -1300.0))
				boing = 0.25
				Achievements.add("bounces")
				Sfx.play(&"spring", position)
		"coin", "red_coin":
			alive = false
			world.add_coins(n, position + Vector2(0, -16), p, look)
		"green_coin":
			alive = false
			world.collect_green(n, position + Vector2(0, -16), p)
		"light_coin", "dark_coin":
			if world.realm_coin_for(p, type == "dark_coin"):
				alive = false
				world.collect_realm_coin(type == "dark_coin", n, position + Vector2(0, -16), p)
		"medal":
			alive = false
			world.collect_medal(n, position + Vector2(0, -22), p)
		"seed":
			alive = false
			world.collect_seed(n, position + Vector2(0, -16))
		"scroll":
			alive = false
			world.collect_scroll(n, position + Vector2(0, -22), p)
		"golden_sprout":
			alive = false
			world.collect_golden(self, p)
		"powerup", "heart":
			if rise > 0.0:
				return
			alive = false
			if kind == "1up":
				world.collect_heart(p, position + Vector2(0, -30))
			else:
				p.give(kind)
				world.powered_up(p, kind, position)


## A Light or Dark coin shows in its own version of the level, and round the players on its side (presentation).
func _process(_delta: float) -> void:
	if type != "light_coin" and type != "dark_coin" or sprite == null or world == null:
		return
	var dark := type == "dark_coin"
	var a := 1.0 if world.realm_coin_shown(dark) else 0.0
	for p in world.players:
		if is_instance_valid(p) and not p.dead and (SoulLight.side(p.slot) < 0.0) == dark:
			a = maxf(a, 1.0 - smoothstep(220.0, 340.0, p.position.distance_to(position)))
	var found := Session.realm_coin(world.green_place(), dark, n)
	sprite.modulate.a = a * (0.45 if found else 1.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([int(reached), boing, rise, pop.x, pop.y, int(popping), flag_slot]))
