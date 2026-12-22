class_name PowerLooks

## How a power-up shows on whoever has it - worn, as gear (GearModels): a coil spring under each sole (Spring
## Shoes, standing you up on them), winged Speed Boots, cowboy boots with star spurs, chunky glowing Moon Boots,
## dragon wings and a Jetpack on the back (beating, flaming when they fly), a parrot on the shoulder, and in the
## hand the bow, the hammer, the bubble wand, the Fire Flower, the lasso, the Cutlass, the Sun Disc, the Coin
## Magnet, claws on both hands (the Blaster has its own, HeldBlaster); the Ankh wraps you in a gold shimmer and
## the triple jump in sparkles. 3D figures (islands, 3D levels, 3D players in levels) wear the gear on their
## joints (RigModel.set_gear); the 2D sprites get the same gear drawn from the side, on the same joints frame
## by frame (Looks2D). The HUD shows the power-up's picture in its style (icon()). Presentation only.

const HAND := ["blaster", "bubbles", "bow", "hammer", "fire_flower", "lasso", "cutlass", "sun_disc", "magnet", "claws"]
const FEET := ["speed", "spurs", "moon_boots", "jump"]
const BACK := ["wings", "jetpack"]
const SHOULDER := ["parrot"]
const AURA := ["ankh", "triple_jump"]

## Where each sits (2D, game px from the feet, facing right) and how big (px tall it's drawn).
const SPOT_2D := {"hand": Vector2(14, -34), "feet": Vector2(3, -4), "back": Vector2(-11, -36), "shoulder": Vector2(-3, -50)}
const SIZE_2D := {"hand": 18.0, "feet": 12.0, "back": 22.0, "shoulder": 16.0}

static var _blaster: ImageTexture


## A power-up's picture: the one held, carried and shown on the HUD alike (the Blaster's is the hand-held
## design, drawn here; the rest are their sprite sheets').
static func icon(kind: String) -> Texture2D:
	if kind == "blaster":
		return blaster()
	var model := str(GEAR[kind][0]) if GEAR.has(kind) else str(ICON_MODELS.get(kind, ""))
	if model != "" and Styles.models("hud"):  # (a 3D HUD: the gear's own 3D picture, once it's rendered)
		var t := IconStudio.icon("model|" + model)
		if t != null:
			return t
	return Hud.sprite_icon("power_" + kind)  # (cut down to what it draws: it fills its spot)


## The power-ups not worn as gear, with a 3D picture of their own (GearModels, PropModels).
const ICON_MODELS := {"triple_jump": "gear_triple", "star": "power_star", "1up": "power_1up", "ankh": "power_ankh", "twin": "power_twin"}


## Each power-up's gear and where it's worn (feet: both feet, hands: both hands).
const GEAR := {"jump": ["gear_spring", "feet"], "speed": ["gear_speed", "feet"], "spurs": ["gear_spurs", "feet"],
	"moon_boots": ["gear_moon", "feet"], "wings": ["gear_wings", "back"], "jetpack": ["gear_jetpack", "back"],
	"parrot": ["gear_parrot", "shoulder"], "bow": ["gear_bow", "hand"], "hammer": ["gear_hammer", "hand"],
	"bubbles": ["gear_wand", "hand"], "fire_flower": ["gear_flower", "hand"], "lasso": ["gear_lasso", "hand"],
	"cutlass": ["gear_cutlass", "hand"], "sun_disc": ["gear_disc", "hand"], "magnet": ["gear_magnet", "hand"],
	"claws": ["gear_claw", "hands"]}
## How far a pair of boots stands you up (rig units = game pixels): the springs' coils, the moon boots' soles.
const LIFT := {"jump": 7.8, "moon_boots": 4.2, "speed": 1.8, "spurs": 1.6}
## The 2D sprites' boots drawn this much bigger again (seen from the side, a spring's coils are edge-on: thin),
## and stood up on that much more (Player._show_mount).
const FEET_2D := 1.35


## The gear someone with `powers` wears: [[GearModels key, anchor]...] (the newest of each spot).
static func gear_of(powers: Array, weapon: String) -> Array:
	var out: Array = []
	for row: Array in shown(powers, weapon):
		var kind: String = row[0]
		if GEAR.has(kind):
			out.append(GEAR[kind])
	return out


static func lift_of(powers: Array, weapon: String) -> float:
	for row: Array in shown(powers, weapon):
		if str(row[1]) == "feet":
			return float(LIFT.get(str(row[0]), 0.0))
	return 0.0


## Where a power-up shows: "hand", "feet", "back", "shoulder", "aura" or "" (not shown on you).
static func spot(kind: String) -> String:
	if HAND.has(kind):
		return "hand"
	if FEET.has(kind):
		return "feet"
	if BACK.has(kind):
		return "back"
	if SHOULDER.has(kind):
		return "shoulder"
	if AURA.has(kind):
		return "aura"
	return ""


## The looks someone with `powers` shows: [kind, spot], the newest of each spot (and every aura).
static func shown(powers: Array, weapon: String) -> Array:
	var out: Array = []
	if powers.is_empty():
		return out
	var taken := {}
	for i in range(powers.size() - 1, -1, -1):
		var k := str(powers[i])
		var s := spot(k)
		if s == "" or (s == "hand" and k != weapon and HAND.has(weapon)):
			continue
		if s != "aura" and taken.has(s):
			continue
		taken[s] = true
		out.append([k, s])
	return out


## The Blaster as it's held: a little sci-fi pistol (white body, a teal stripe, grey barrel, a pink muzzle and
## a cyan charge light), ink-edged like the rest of the art. 34 x 22 px.
static func blaster() -> ImageTexture:
	if _blaster != null:
		return _blaster
	var img := Image.create(34, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.1, 0.07, 0.12)
	var parts := [  # [rect (x, y, w, h), fill, ink edge]
		[Rect2i(6, 10, 8, 10), Color(0.2, 0.42, 0.48), 2],   # grip
		[Rect2i(3, 5, 22, 8), Color(0.88, 0.92, 0.96), 2],   # body
		[Rect2i(24, 6, 6, 5), Color(0.55, 0.62, 0.7), 2],    # barrel
		[Rect2i(29, 5, 3, 7), Color(1.0, 0.45, 0.65), 1],    # muzzle ring
		[Rect2i(9, 1, 7, 3), Color(0.3, 0.95, 1.0), 1],      # charge light
	]
	for p: Array in parts:
		var r: Rect2i = p[0]
		if int(p[2]) > 0:
			img.fill_rect(r.grow(int(p[2])).intersection(Rect2i(0, 0, 34, 22)), ink)
	for p: Array in parts:
		img.fill_rect(p[0], p[1])
	img.fill_rect(Rect2i(5, 7, 15, 3), Color(0.15, 0.75, 0.75))  # the stripe
	img.fill_rect(Rect2i(4, 6, 20, 1), Color(1, 1, 1))           # a highlight along the top
	_blaster = ImageTexture.create_from_image(img)
	return _blaster


## A level's player wears them (a child of its effects layer, at the feet): the gear's side-on pictures
## (IconStudio "side|", ink or pixel as the players' style) on the joints of the sprite's own frame; till a
## picture is drawn, the power-up's picture stands in. With 3D players (RigStage) the figure wears the real gear.
class Looks2D extends Node2D:
	var player: Player
	var _sprites: Array[Sprite2D] = []
	var _aura := ""
	var _drew := false  # an aura's on the screen (one more redraw takes it off)
	var _t := 0.0

	func _init(p: Player) -> void:
		player = p
		name = "PowerLooks"
		z_index = 1

	func _process(delta: float) -> void:
		_t += delta
		var p := player
		var hide := p.dead or p.is_warping() or p.sprite == null
		var list := PowerLooks.shown(p.powers, p.weapon()) if not hide else []
		_aura = ""
		for row: Array in list:
			if str(row[1]) == "aura":
				_aura = str(row[0]) if _aura == "" or str(row[0]) == "ankh" else _aura
		var gear := PowerLooks.gear_of(p.powers, p.weapon()) if not hide else []
		var three_d := p.sprite != null and p.sprite.get_node_or_null("RigView") != null  # (a 3D figure wears its own)
		if three_d:
			gear = []
		elif p.carried != null or p.ladder:
			gear = gear.filter(func(g: Array) -> bool: return str(g[1]) in ["feet", "back", "shoulder"])
		var used := 0
		if not gear.is_empty():
			var sp := p.sprite
			# (the very frame that's drawn, from the level sheet's own poses: no in-between ones, the sprite has none)
			var j := RigModel.joints(RigModel.ends_of(String(sp.animation), sp.frame, 0.0, 0.0, true))
			var f := -1.0 if sp.flip_h else 1.0
			var pixel := not Styles.ink("players")
			for g: Array in gear:
				var anchor := str(g[1])
				var names: Array = ["foot0", "foot1"] if anchor == "feet" else (["hand0", "hand1"] if anchor == "hands" else [anchor])
				for n: String in names:
					if not j.has(n):
						continue
					var tr: Transform3D = j[n]
					var s := _sprite(used)
					used += 1
					var tex := IconStudio.icon("side|%s|%s" % [g[0], "pixel" if pixel else "ink"])
					var k := 1.0
					if tex == null:  # (till the gear's own picture is drawn: the power-up's, small)
						tex = PowerLooks.icon(_kind_of(str(g[0])))
						k = 12.0 / maxf(float(tex.get_height()) if tex != null else 12.0, 1.0)
					else:
						k = IconStudio.SIDE / float(tex.get_width())
					if anchor == "feet":
						k *= PowerLooks.FEET_2D
					s.texture = tex
					s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR
					s.flip_h = f < 0.0
					s.scale = Vector2(k, k)
					s.position = on_sprite(sp, tr.origin)
					var up := tr.basis.y
					s.rotation = atan2(up.x * f, up.y) + sp.rotation
					s.z_index = 1 if tr.origin.z >= 0.0 and anchor != "back" else -1
					s.visible = true
		for i in range(used, _sprites.size()):
			_sprites[i].visible = false
		if _aura != "" or _drew:  # (nothing to draw without one)
			_drew = _aura != ""
			queue_redraw()

	## Where a point of the figure (rig units, feet at 0) is drawn: moved, raised, spun and flipped with its sprite.
	static func on_sprite(sp: Node2D, at: Vector3) -> Vector2:
		var f := -1.0 if bool(sp.get(&"flip_h")) else 1.0
		var feet := SpriteLibrary.FEET_ROW - SpriteLibrary.FRAME * 0.5
		return sp.position + Vector2(at.x * f, feet - at.y).rotated(sp.rotation)

	static func _kind_of(model: String) -> String:
		for k: String in PowerLooks.GEAR:
			if str(PowerLooks.GEAR[k][0]) == model:
				return k
		return ""

	func _sprite(i: int) -> Sprite2D:
		while _sprites.size() <= i:
			var sp := Sprite2D.new()
			add_child(sp)
			_sprites.append(sp)
		return _sprites[i]

	func _draw() -> void:
		if _aura == "ankh":  # a gold shimmer round you
			var c := Vector2(0, -24)
			for i in 3:
				var r := 22.0 + i * 5.0 + sin(_t * 4.0 + i) * 2.0
				draw_arc(c, r, 0.0, TAU, 28, Color(1.0, 0.82, 0.3, 0.28 - i * 0.07), 3.0)
			for i in 5:
				var a := _t * 1.6 + i * TAU / 5.0
				draw_circle(c + Vector2(cos(a), sin(a) * 1.3) * 24.0, 1.8, Color(1.0, 0.92, 0.5, 0.8))
		elif _aura == "triple_jump":  # sparkles at the feet
			for i in 4:
				var a := _t * 3.0 + i * TAU / 4.0
				draw_circle(Vector2(cos(a) * 10.0, -2.0 + sin(a * 2.0) * 2.0), 1.6, Color(0.8, 0.6, 1.0, 0.85))


## The same on the islands (a child of the MapPlayer): a 3D figure wears the gear on its joints (standing up on
## spring shoes); the 2D figure (models off) gets the power-ups' pictures round it.
class Looks3D extends Node3D:
	var player: MapPlayer
	var _sprites := {}
	var _aura: MeshInstance3D
	var _t := 0.0
	const UNIT := 0.025   # (MapEnemies.PIXEL: a game px)

	func _init(p: MapPlayer) -> void:
		player = p
		name = "PowerLooks"
		# (placed every frame where the figure's drawn: MapPlayer.draw_shift smooths it as the player is)
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _process(delta: float) -> void:
		_t += delta
		var p := player
		var weapon := MapWeapons.weapon_of(p)
		var list := PowerLooks.shown(p.powers, weapon) if p.beam_k < 0.5 else []
		var thrown := weapon == "sun_disc" and bool(p.get_meta(&"disc_out", false))  # (the disc's out: not in the hand)
		if thrown:
			list = list.filter(func(row: Array) -> bool: return str(row[1]) != "hand")
		var aura := ""
		for row: Array in list:
			if str(row[1]) == "aura":
				aura = str(row[0]) if aura == "" or str(row[0]) == "ankh" else aura
		if p.has_star() and p.beam_k < 0.5:
			aura = "star"
			_star_fx(delta)
		var sit := MapPlayer.MOUNT_SIT if p.mount != "" else 0.0
		if p.rig != null:  # the figure wears the gear itself
			var gear := PowerLooks.gear_of(p.powers, weapon) if p.beam_k < 0.5 else []
			if weapon == "blaster" and p.beam_k < 0.5:  # (a level's 2D player has HeldBlaster; a 3D figure holds its model)
				gear.append(["gear_blaster", "hand"])
			if p.carried != null or thrown:
				gear = gear.filter(func(g: Array) -> bool: return str(g[1]) != "hand")
			p.rig.set_gear(gear, PowerLooks.lift_of(p.powers, weapon) if p.mount == "" else 0.0,
				"fly" if p.jet_on or p.gliding() else "idle")
			for s: String in _sprites:
				(_sprites[s] as Sprite3D).visible = false
		else:
			_billboards(list, sit)
		_show_aura(aura, sit)

	func _billboards(list: Array, sit: float) -> void:
		if list.is_empty():
			for s: String in _sprites:
				(_sprites[s] as Sprite3D).visible = false
			return
		var p := player
		var cam := get_viewport().get_camera_3d()
		var right := cam.global_basis.x if cam != null else Vector3.RIGHT
		var f := 1.0 if p.face_dir.dot(right) >= 0.0 else -1.0
		var fwd := Vector3(p.face_dir.x, 0, p.face_dir.z).normalized() if p.face_dir.length() > 0.1 else Vector3(0, 0, 1)
		var pose := p.shown_pose()  # (the frame it shows: the feet are where its feet are)
		if bool(pose[2]) and cam != null:  # (a dance: facing the camera)
			fwd = Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized()
		var across := fwd.cross(Vector3.UP)
		var joints := RigModel.joints(RigModel.ends_of(str(pose[0]), int(pose[1])))
		var seen := {}
		var spots: Array = []  # [kind, spot, its own key]: each foot has its own
		for row: Array in list:
			var kind: String = row[0]
			var s: String = row[1]
			if s == "aura" or (s == "hand" and p.carried != null):
				continue
			if s == "feet":
				spots.append([kind, s, "foot0"])
				spots.append([kind, s, "foot1"])
			else:
				spots.append([kind, s, s])
		for spot: Array in spots:
			var kind: String = spot[0]
			var s: String = spot[1]
			var key: String = spot[2]
			seen[key] = true
			var sp: Sprite3D = _sprites.get(key)
			if sp == null:
				sp = Sprite3D.new()
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				add_child(sp)
				_sprites[key] = sp
			var tex := PowerLooks.icon(kind)
			sp.texture = tex
			sp.visible = true
			sp.pixel_size = float(PowerLooks.SIZE_2D[s]) * 1.6 / maxf(float(tex.get_height()) if tex != null else 1.0, 1.0) * UNIT * 1.25
			sp.flip_h = f < 0.0
			var at: Vector2 = PowerLooks.SPOT_2D[s]
			var up := -at.y * UNIT * 1.25 - MapPlayer.FEET + sit
			match s:
				"hand": sp.position = fwd * 0.34 + right * 0.08 * f + Vector3.UP * up
				"back": sp.position = -fwd * 0.22 + Vector3.UP * up
				"shoulder": sp.position = -fwd * 0.05 + Vector3.UP * (up + sin(_t * 3.0) * 0.03)
				_: sp.position = fwd * 0.08 + Vector3.UP * up
			if joints.has(key) and s == "feet":
				var o: Vector3 = (joints[key] as Transform3D).origin + Vector3(1.5, 3.0, 0.0)
				var tall := MapPlayer.STRETCH * cos(deg_to_rad(MapPlayer.SPRITE_PITCH))
				sp.position = (fwd * o.x + across * o.z) * UNIT + Vector3.UP * (o.y * UNIT * tall - MapPlayer.FEET + sit)
			# (on the figure as drawn, on a slope)
			sp.global_position = p.drawn_point(p.global_position + p.turned(sp.position)) + p.draw_shift
		for s: String in _sprites:
			if not seen.has(s):
				(_sprites[s] as Sprite3D).visible = false

	var _star_t := 0.0

	## Star power (as Player's): sparkles fly off you.
	func _star_fx(delta: float) -> void:
		_star_t -= delta
		if _star_t > 0.0:
			return
		_star_t = 0.12
		var off := Vector3(sin(_t * 7.3) * 0.4, 0.2 + (sin(_t * 5.1) * 0.5 + 0.5) * 0.9 - MapPlayer.FEET, cos(_t * 6.7) * 0.4)
		Vfx.spawn("sparkle_pop", player.global_position + off, -1, {"scale": 0.35})

	func _show_aura(aura: String, sit: float) -> void:
		if aura != "" and _aura == null:
			_aura = MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.42
			torus.outer_radius = 0.5
			_aura.mesh = torus
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_aura.material_override = mat
			_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_aura)
		if _aura != null:
			_aura.visible = aura != ""
			if _aura.visible:
				var gold := aura == "ankh"
				(_aura.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.82, 0.3, 0.45) if gold \
					else Color.from_hsv(fmod(_t * 2.5, 1.0), 0.55, 1.0, 0.55) if aura == "star" else Color(0.8, 0.6, 1.0, 0.5)
				var local := Vector3.UP * ((0.1 + 0.25 * (sin(_t * 2.2) * 0.5 + 0.5)) if gold else -0.42) + Vector3.UP * sit
				var sc := 1.0 + 0.06 * sin(_t * 5.0)
				# (on the figure as it's drawn: lowered onto a slope and leaning with it - MapPlayer.drawn_point)
				var lean := Basis(Quaternion(Vector3.UP, player._lean_up.normalized())) if player._lean_up.length_squared() > 0.5 \
					else Basis.IDENTITY
				_aura.global_transform = Transform3D(lean * Basis(Vector3.UP, _t * 1.5).scaled(Vector3(sc, 1.0, sc) * (1.0 if gold else 0.7)),
					player.drawn_point(player.global_position + local) + player.draw_shift)
