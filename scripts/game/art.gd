class_name Art

## Loads the generated art (assets/gen/atlas.json, written by tools/make_art.py)
## and turns it into Godot resources: one TileSet per theme, SpriteFrames per
## sprite sheet. Everything is built once and cached.

const ATLAS_PATH := "res://assets/gen/atlas.json"
const TILE := 64
const THEMES: Array[String] = ["meadow", "cave", "snow", "castle", "haunt", "manor", "west", "pirate", "desert", "alien"]

# TileSet physics layers
const PHYS_SOLID := 0     # collision layer 1
const PHYS_ONEWAY := 1    # collision layer 8

static var _atlas: Dictionary = {}
static var _tilesets: Dictionary = {}
static var _frames: Dictionary = {}
static var _textures: Dictionary = {}


## Drop every cached resource (called on shutdown so nothing outlives the engine).
static func clear_cache() -> void:
	_tilesets.clear()
	_frames.clear()
	_textures.clear()


static func atlas() -> Dictionary:
	if _atlas.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(ATLAS_PATH))
		_atlas = data if data is Dictionary else {"themes": {}, "sprites": {}}
	return _atlas


## The "art_style" setting (Graphics' "Everything else"): "3d" (3D wherever there's a 3D version, ink for
## everything else), "ink" (hand-drawn, the default) or "pixel" (the light fallback). Everything with an ink
## version (sprites, tilesets, backdrops, map tiles) is ink unless it's pixel.
static func ink_on() -> bool:
	return str(Session.settings.get("art_style", "ink")) != "pixel"


## A theme's tileset image: the ink one when the setting is on and the theme has one.
static func tiles_path(theme: String) -> String:
	var info := theme_info(theme)
	return str(info.tiles_ink) if ink_on() and info.has("tiles_ink") else str(info.tiles)


## A world-map texture ("tiles", "question_block_3d", "used_block_3d"): its "<key>_ink" twin
## when the setting is ink and there is one.
static func map_path(key := "tiles") -> String:
	var m: Dictionary = atlas().get("map", {})
	return str(m[key + "_ink"]) if ink_on() and m.has(key + "_ink") else str(m.get(key, ""))


## True when this theme's tiles are drawn ink-style: TileMapLayers then filter linearly.
static func theme_smooth(theme: String) -> bool:
	return ink_on() and theme_info(theme).has("tiles_ink")


static func theme_info(theme: String) -> Dictionary:
	var t: Dictionary = atlas().themes
	return t.get(theme, t.get("meadow", {}))


## Atlas coordinates of a named tile in a theme's tileset.
static func tile_coords(theme: String, tile_name: String) -> Vector2i:
	var idx: Dictionary = theme_info(theme).get("index", {})
	var c: Array = idx.get(tile_name, [0, 0])
	return Vector2i(int(c[0]), int(c[1]))


## A single tile as a texture (for blocks, platforms, gates, editor icons).
static func tile_texture(theme: String, tile_name: String) -> AtlasTexture:
	var key := theme + "/" + tile_name
	if _textures.has(key):
		return _textures[key]
	var at := AtlasTexture.new()
	at.atlas = load(tiles_path(theme))
	var c := tile_coords(theme, tile_name)
	at.region = Rect2(c.x * TILE, c.y * TILE, TILE, TILE)
	_textures[key] = at
	return at


## A texture that also carries its normal map (<name>_n.png from
## tools/make_normals.py) when there is one, so 2D lights show its relief.
static func lit_texture(path: String) -> Texture2D:
	var tex: Texture2D = load(path)
	var normal_path := path.get_basename() + "_n.png"
	if not ResourceLoader.exists(normal_path):
		return tex
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex
	ct.normal_texture = load(normal_path)
	return ct


static func tileset(theme: String) -> TileSet:
	if _tilesets.has(theme):
		return _tilesets[theme]
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(PHYS_SOLID, 1)
	ts.set_physics_layer_collision_mask(PHYS_SOLID, 0)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(PHYS_ONEWAY, 8)
	ts.set_physics_layer_collision_mask(PHYS_ONEWAY, 0)

	var src := TileSetAtlasSource.new()
	src.texture = lit_texture(tiles_path(theme))
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)

	var full := PackedVector2Array([Vector2(-32, -32), Vector2(32, -32), Vector2(32, 32), Vector2(-32, 32)])
	var idx: Dictionary = theme_info(theme).index
	for tile_name: String in idx:
		var c := tile_coords(theme, tile_name)
		if tile_name in ["liquid_top_1", "liquid_top_2", "water_top_1", "water_top_2", "conveyor_l_1", "conveyor_l_2",
				"conveyor_r_1", "conveyor_r_2"]:
			continue  # animation frames of liquid_top_0 / water_top_0 / conveyor_*_0
		src.create_tile(c)
		var td := src.get_tile_data(c, 0)
		if tile_name.begins_with("ground_") or tile_name.begins_with("alt_") or tile_name.begins_with("pipe_") \
				or tile_name == "spikes":
			_poly(td, PHYS_SOLID, full, false)
		elif tile_name == "slope_r":
			_poly(td, PHYS_SOLID, PackedVector2Array([Vector2(-32, 32), Vector2(32, -32), Vector2(32, 32)]), false)
		elif tile_name == "slope_l":
			_poly(td, PHYS_SOLID, PackedVector2Array([Vector2(-32, -32), Vector2(32, 32), Vector2(-32, 32)]), false)
		elif tile_name.begins_with("ledge_"):
			_poly(td, PHYS_ONEWAY, PackedVector2Array([Vector2(-32, -32), Vector2(32, -32), Vector2(32, -16), Vector2(-32, -16)]), true)
		elif tile_name in ["liquid_top_0", "water_top_0"] or tile_name.begins_with("conveyor_"):
			src.set_tile_animation_columns(c, 0)
			src.set_tile_animation_frames_count(c, 3)
			for i in 3:
				src.set_tile_animation_frame_duration(c, i, 0.07 if tile_name.begins_with("conveyor_") else 0.25)
	_tilesets[theme] = ts
	return ts


static func _poly(td: TileData, layer: int, pts: PackedVector2Array, one_way: bool) -> void:
	td.add_collision_polygon(layer)
	td.set_collision_polygon_points(layer, 0, pts)
	td.set_collision_polygon_one_way(layer, 0, one_way)


# ============================================================================
# Sprites
# ============================================================================

## The art style changed: every animated sprite under `root` that knows its sheet (meta "sheet") takes that
## sheet's frames in the new style, in the same animation and frame; picture sprites tagged "tile" or "icon" too.
static func refresh_tree(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is GeometryInstance3D and (n as GeometryInstance3D).material_override is ShaderMaterial:
			_restyle_material(n as GeometryInstance3D)
		if (n is AnimatedSprite2D or n is AnimatedSprite3D) and n.has_meta(&"sheet"):
			var anim: StringName = n.animation
			var fr: int = n.frame
			var playing: bool = n.is_playing()
			n.sprite_frames = frames(str(n.get_meta(&"sheet")))
			if n.sprite_frames.has_animation(anim):
				n.animation = anim
				n.frame = mini(fr, n.sprite_frames.get_frame_count(anim) - 1)
				if playing:
					n.play()
		elif n is Sprite3D and n.has_meta(&"tile"):
			var t: Array = n.get_meta(&"tile")
			n.texture = tile_texture(str(t[0]), str(t[1]))
		elif n is Sprite3D and n.has_meta(&"icon"):
			n.texture = icon(str(n.get_meta(&"icon")))
		elif n is Sprite2D or n is Sprite3D or n is TextureRect:  # anything else: by the file its picture is from
			var tex: Texture2D = n.texture
			var fresh := restyle_texture(tex)
			if fresh != tex:
				n.texture = fresh
				if n is Sprite3D:
					(n as Sprite3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if _is_ink_file(fresh) \
						else BaseMaterial3D.TEXTURE_FILTER_NEAREST
				elif n is CanvasItem:
					(n as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _is_ink_file(fresh) \
						else CanvasItem.TEXTURE_FILTER_NEAREST
		elif n is AnimatedSprite2D or n is AnimatedSprite3D:  # an untagged one: its frames by their file
			var sf: SpriteFrames = n.sprite_frames
			var sheet := _sheet_of_frames(sf)
			var fx := _vfx_of_frames(sf)
			if fx != "":  # an effect (a chest's twinkle...): its frames in the new style
				var anim3: StringName = n.animation
				var fr3: int = n.frame
				n.sprite_frames = Vfx._frames_of(fx, Vfx.info(fx))
				if n.sprite_frames.has_animation(anim3):
					n.animation = anim3
					n.frame = mini(fr3, n.sprite_frames.get_frame_count(anim3) - 1)
					n.play()
			elif sheet != "":
				n.set_meta(&"sheet", sheet)
				var anim2: StringName = n.animation
				var fr2: int = n.frame
				var playing2: bool = n.is_playing()
				n.sprite_frames = frames(sheet)
				if n.sprite_frames.has_animation(anim2):
					n.animation = anim2
					n.frame = mini(fr2, n.sprite_frames.get_frame_count(anim2) - 1)
					if playing2:
						n.play()


## The same picture in the style its part is set to now, worked out from the file it comes from: a sprite sheet's
## frame (Styles: by the sheet's part), a theme's tile, a hat, a chest, a HUD icon (Hud.sprite_icon remembers its
## sheet) - or the texture itself when it's in the right style already or isn't one of these.
static var _paths := {}   # a sheet's file -> [kind, key, ink]


static func restyle_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return tex
	if Hud._trim_src.has(tex):
		return Hud.sprite_icon(str(Hud._trim_src[tex]))
	if tex.resource_path.get_file().begins_with("hud_heart"):
		return Hud.heart()
	if not tex is AtlasTexture or (tex as AtlasTexture).atlas == null:
		return tex
	var at := tex as AtlasTexture
	var file := at.atlas.resource_path
	if _paths.is_empty():
		_learn_paths()
	if not _paths.has(file):
		return tex
	var row: Array = _paths[file]
	var kind: String = row[0]
	var key: String = row[1]
	var was_ink: bool = row[2]
	var want_ink := was_ink
	var to := ""
	var k := 1.0
	match kind:
		"sheet":
			want_ink = sheet_ink(key)
			var info: Dictionary = atlas().sprites[key]
			if want_ink == was_ink or not info.has("ink"):
				return tex
			# the frame's number in the old sheet, at its place in the new one (an ink sheet can wrap differently)
			var w := float(info.w)
			var h := float(info.h)
			var old_cols := int(info.get("ink_cols" if was_ink else "cols", 1 << 20))
			var new_cols := int(info.get("ink_cols" if want_ink else "cols", 1 << 20))
			var f := int(at.region.position.y / h) * old_cols + int(at.region.position.x / w)
			var off := at.region.position - Vector2(fmod(at.region.position.x, w), fmod(at.region.position.y, h))
			var inside := at.region.position - off
			var fresh := AtlasTexture.new()
			fresh.atlas = load(str(info.ink if want_ink else info.path))
			fresh.region = Rect2(Vector2((f % new_cols) * w, (f / new_cols) * h) + inside, at.region.size)
			return fresh
		"tiles":
			want_ink = ink_on() and theme_info(key).has("tiles_ink")
			to = str(theme_info(key).tiles_ink if want_ink else theme_info(key).tiles)
		"hats":
			want_ink = Styles.ink("hats") and atlas().hats.has("path_ink")
			to = str(atlas().hats.path_ink if want_ink else atlas().hats.path)
		"chests":
			want_ink = Styles.ink("items") and atlas().has("chests_ink")  # (chests are items)
			to = str(atlas().chests_ink.sheet if want_ink else Vfx.data().chest_sheet)
			k = float(atlas().chests_ink.get("k", 2)) if want_ink else 1.0 / float(atlas().chests_ink.get("k", 2))
	if want_ink == was_ink or to == "":
		return tex
	var out := AtlasTexture.new()
	out.atlas = load(to)
	out.region = Rect2(at.region.position * k, at.region.size * k)
	return out


static func _is_ink_file(tex: Texture2D) -> bool:
	if tex is AtlasTexture and (tex as AtlasTexture).atlas != null:
		var p := (tex as AtlasTexture).atlas.resource_path
		return p.contains("/ink/") or p.get_file().get_basename().ends_with("_ink")
	return false


static func _learn_paths() -> void:
	for s: String in atlas().sprites:
		var info: Dictionary = atlas().sprites[s]
		_paths[str(info.path)] = ["sheet", s, false]
		if info.has("ink"):
			_paths[str(info.ink)] = ["sheet", s, true]
	for t: String in atlas().themes:
		var th: Dictionary = atlas().themes[t]
		_paths[str(th.tiles)] = ["tiles", t, false]
		if th.has("tiles_ink"):
			_paths[str(th.tiles_ink)] = ["tiles", t, true]
	var hats: Dictionary = atlas().get("hats", {})
	if hats.has("path"):
		_paths[str(hats.path)] = ["hats", "", false]
	if hats.has("path_ink"):
		_paths[str(hats.path_ink)] = ["hats", "", true]
	for id: String in Vfx.data().get("effects", {}):  # (the effects: Vfx makes their frames)
		var e: Dictionary = Vfx.data().effects[id]
		_paths[str(e.path)] = ["vfx", id, false]
		if e.has("path_ink"):
			_paths[str(e.path_ink)] = ["vfx", id, true]
	if atlas().has("chests_ink"):
		_paths[str(atlas().chests_ink.sheet)] = ["chests", "", true]
		_paths[str(Vfx.data().get("chest_sheet", ""))] = ["chests", "", false]


## A 3D sprite's material (an effect's, a billboard's) whose sheet is the other style's: a copy with the right one.
static func _restyle_material(g: GeometryInstance3D) -> void:
	var m := g.material_override as ShaderMaterial
	if m.shader == null:
		return
	if _paths.is_empty():
		_learn_paths()
	var copy: ShaderMaterial = null
	for prop: Dictionary in m.shader.get_shader_uniform_list():
		var v: Variant = m.get_shader_parameter(prop.name)
		if not v is Texture2D:
			continue
		var row: Array = _paths.get((v as Texture2D).resource_path, [])
		if row.is_empty():
			continue
		var to := ""
		match str(row[0]):
			"vfx":
				to = Vfx.sheet_path(Vfx.info(str(row[1])))
			"sheet":
				var info: Dictionary = atlas().sprites[str(row[1])]
				to = str(info.ink) if sheet_ink(str(row[1])) and info.has("ink") else str(info.path)
		if to != "" and to != (v as Texture2D).resource_path:
			if copy == null:
				copy = copy_material(m)
			copy.set_shader_parameter(prop.name, load(to))
	if copy != null:
		g.material_override = copy


## A shader material's copy with every parameter carried over (duplicate() leaves them out here).
static func copy_material(m: ShaderMaterial) -> ShaderMaterial:
	var c := ShaderMaterial.new()
	c.shader = m.shader
	if m.shader != null:
		for prop: Dictionary in m.shader.get_shader_uniform_list():
			c.set_shader_parameter(prop.name, m.get_shader_parameter(prop.name))
	c.render_priority = m.render_priority
	c.next_pass = m.next_pass
	return c


## An effect's id, by its frames' file ("" if they aren't an effect's).
static func _vfx_of_frames(sf: SpriteFrames) -> String:
	if sf == null or not sf.has_animation(&"fx") or sf.get_frame_count(&"fx") == 0:
		return ""
	var t := sf.get_frame_texture(&"fx", 0)
	if not t is AtlasTexture or (t as AtlasTexture).atlas == null:
		return ""
	if _paths.is_empty():
		_learn_paths()
	var row: Array = _paths.get((t as AtlasTexture).atlas.resource_path, [])
	return str(row[1]) if not row.is_empty() and row[0] == "vfx" else ""


## An untagged animated sprite's sheet, by its frames' file ("" if it isn't a sheet's).
static func _sheet_of_frames(sf: SpriteFrames) -> String:
	if sf == null:
		return ""
	for anim: StringName in sf.get_animation_names():
		if sf.get_frame_count(anim) > 0:
			var t := sf.get_frame_texture(anim, 0)
			if t is AtlasTexture and (t as AtlasTexture).atlas != null:
				if _paths.is_empty():
					_learn_paths()
				var row: Array = _paths.get((t as AtlasTexture).atlas.resource_path, [])
				return str(row[1]) if not row.is_empty() and row[0] == "sheet" else ""
			return ""
	return ""


## Drop the built SpriteFrames and tilesets (the "art_style" setting changed: ink <-> pixel).
static func forget_frames() -> void:
	_frames.clear()
	_tilesets.clear()
	_textures.clear()
	SpriteLibrary.clear_cache()  # the players' sheets and materials
	Hats.clear_cache()


static func has_sprite(sheet: String) -> bool:
	return atlas().sprites.has(sheet)


## A sheet's ink or pixel: `style` "ink" / "pixel" forces one (the HUD's own style), else the sheet's part's
## (Styles: the pets', the enemies'...), else the art style.
static func sheet_ink(sheet: String, style := "") -> bool:
	if style == "ink":
		return true
	if style == "pixel":
		return false
	return Styles.ink(Styles.part_of_sheet(sheet))


static func frames(sheet: String, style := "") -> SpriteFrames:
	var ink := sheet_ink(sheet, style)
	var fkey := "%s|%s" % [sheet, ink]
	if _frames.has(fkey):
		return _frames[fkey]
	HitchLog.note("sheet " + sheet)
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var info: Dictionary = atlas().sprites.get(sheet, {})
	if info.is_empty():
		push_warning("Art: no sprite sheet '%s'" % sheet)
		_frames[fkey] = sf
		return sf
	var smooth := ink and info.has("ink")
	var tex: Texture2D = load(info.ink if smooth else info.path)
	var w: int = info.w
	var h: int = info.h
	var anims: Dictionary = info.get("ink_anims", info.anims) if smooth else info.anims
	var cols := int(info.get("ink_cols" if smooth else "cols", 1 << 20))  # a wide strip wraps onto rows (tools/tex_fit.py)
	for anim: String in anims:
		var a: Array = anims[anim]
		sf.add_animation(anim)
		sf.set_animation_speed(anim, float(a[2]))
		sf.set_animation_loop(anim, bool(a[3]))
		for i in int(a[1]):
			var at := AtlasTexture.new()
			at.atlas = tex
			var k := int(a[0]) + i
			at.region = Rect2((k % cols) * w, (k / cols) * h, w, h)
			sf.add_frame(anim, at)
	_frames[fkey] = sf
	return sf


## True when this sheet is drawn from its ink-style version (tools/make_ink_enemies.py):
## it has one and the "art_style" setting is "ink" (not the light "pixel" fallback).
## Ink sheets are anti-aliased: show them with a linear filter, not the default nearest.
static func is_smooth(sheet: String, style := "") -> bool:
	return sheet_ink(sheet, style) and atlas().sprites.get(sheet, {}).has("ink")


static func sprite_size(sheet: String) -> Vector2:
	var info: Dictionary = atlas().sprites.get(sheet, {})
	return Vector2(info.get("w", 32), info.get("h", 32))


## A level's crown `n` (1 gold, 2 silver, 3 bronze, 4 the green crown: CoinKinds): its art sheet. (The save, the level files and the
## code still call them medals: crowns replaced them.)
static func crown_sheet(n: int) -> String:
	var name := "medal" if n <= 1 else "medal_%d" % clampi(n, 2, 4)
	return name if atlas().sprites.has(name) else "medal"


static func crown_icon(n: int) -> Texture2D:
	return icon(crown_sheet(n))


## First frame of a sheet's first-listed animation (editor palette, HUD icons).
static func icon(sheet: String, style := "") -> Texture2D:
	var sf := frames(sheet, style)
	var info: Dictionary = atlas().sprites.get(sheet, {})
	for anim: String in info.get("anims", {}):
		if sf.has_animation(anim) and sf.get_frame_count(anim) > 0:
			return sf.get_frame_texture(anim, 0)
	return null


## An AnimatedSprite2D whose bottom-center sits on the node's origin.
static func sprite(sheet: String, anim := "") -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(sheet)
	s.set_meta(&"sheet", sheet)  # (refresh_tree swaps its frames when the art style changes)
	s.centered = true
	s.offset = Vector2(0, -sprite_size(sheet).y * 0.5)
	if is_smooth(sheet):
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var names := s.sprite_frames.get_animation_names()
	if anim == "" and names.size() > 0:
		anim = names[0]
	if s.sprite_frames.has_animation(anim):
		s.play(anim)
	return s


# ============================================================================
# Backdrop
# ============================================================================

## Sky gradient + three parallax scenery layers for a theme. Returns the nodes
## it added under `parent` (so the editor can swap them on a theme change).
static func build_backdrop(parent: Node, theme: String) -> Array[Node]:
	var info := theme_info(theme)
	var made: Array[Node] = []
	var sky_layer := CanvasLayer.new()
	sky_layer.layer = -20
	parent.add_child(sky_layer)
	made.append(sky_layer)
	var grad := Gradient.new()
	var sky: Array = info.get("sky", ["#5aa0f0", "#cfe8ff"])
	grad.set_color(0, Color(sky[0]))
	grad.set_color(1, Color(sky[1]))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(rect)

	var bg := ParallaxBackground.new()
	bg.layer = -10
	bg.scroll_ignore_camera_zoom = true
	parent.add_child(bg)
	made.append(bg)
	var scales := [0.1, 0.25, 0.5]
	var smooth := ink_on() and info.has("bg_ink")
	var paths: Array = info.get("bg_ink" if smooth else "bg", [])
	for i in paths.size():
		var pl := ParallaxLayer.new()
		pl.motion_scale = Vector2(scales[i], 0.04 * (i + 1))
		pl.motion_mirroring = Vector2(1920, 0)
		bg.add_child(pl)
		var s := Sprite2D.new()
		# (kept: read ahead with the world, Preload.world; a browser lets it go with the stage - video memory)
		s.texture = load(paths[i]) if OS.has_feature("web") else Preload.res(paths[i])
		s.centered = false
		if smooth:
			s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		pl.add_child(s)
	return made
