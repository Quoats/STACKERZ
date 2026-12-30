class_name Stickers

## Stickers: little die-cut pictures of the game - the players, enemies, bosses, mounts, things and some
## silly moments - collected as you play (a new one for every level cleared, and a few special ones),
## and stuck round the lobby, behind everything that matters (StickerBoard).
## Each is built from the game's own art at run time: a part is a sprite sheet's frame, or a player
## figure in a colour (with a hat), placed, scaled, tilted and flipped; every part gets the thick white
## border a sticker has, and the whole thing a soft shadow.

## id -> [name, parts]. A part: {sheet, anim, frame} or {player: colour, anim, frame, hat}, with optional
## at (offset, px at scale 1), scale, rot (degrees), flip.
const LIST := {
	"hello": ["Hi There!", [{player = 0, anim = "idle"}]],
	"big_jump": ["Big Jump", [{player = 3, anim = "jump", frame = 1}]],
	"roll": ["Rolling Along", [{player = 6, anim = "roll", frame = 2}]],
	"wall_slide": ["Wall Slide", [{player = 9, anim = "wall_slide"}]],
	"stack": ["Stack Attack", [{player = 0, anim = "idle", at = Vector2(0, 30)}, {player = 3, anim = "idle", at = Vector2(0, -6)},
		{player = 6, anim = "jump", at = Vector2(2, -44)}]],
	"couch": ["Couch Crew", [{player = 1, anim = "idle", at = Vector2(-48, 0), scale = 0.8}, {player = 4, anim = "idle", at = Vector2(-16, 0), scale = 0.8},
		{player = 7, anim = "idle", at = Vector2(16, 0), scale = 0.8}, {player = 10, anim = "idle", at = Vector2(48, 0), scale = 0.8, flip = true}]],
	"party": ["Party Animal", [{player = 2, anim = "idle", hat = "party"}]],
	"royal": ["Royalty", [{player = 5, anim = "idle", hat = "crown_gold"}]],
	"dizzy": ["Seeing Stars", [{player = 8, anim = "stunned"}]],
	"slime": ["Slimy", [{sheet = "walker_slime"}]],
	"goblin": ["Goblin", [{sheet = "walker_goblin"}]],
	"bonk": ["Bonk!", [{sheet = "walker_goblin", anim = "squash", at = Vector2(0, 24)}, {player = 4, anim = "fall", at = Vector2(0, -30)}]],
	"pumpkin": ["Pumpkin Head", [{sheet = "walker_pumpkin"}]],
	"penguin": ["Waddle Waddle", [{sheet = "walker_penguin"}]],
	"crab": ["Snappy", [{sheet = "walker_crab"}]],
	"martian": ["Take Me to Your Leader", [{sheet = "walker_martian"}]],
	"ghost": ["Boo!", [{sheet = "ghost"}]],
	"skeleton": ["Bonehead", [{sheet = "skeleton"}]],
	"bat": ["Night Flyer", [{sheet = "flyer_bat"}]],
	"shark": ["Fin Fan", [{sheet = "shark"}]],
	"mummy": ["Wrapped Up", [{sheet = "mummy"}]],
	"werewolf": ["Awoo", [{sheet = "werewolf"}]],
	"vampire": ["Bleh!", [{sheet = "vampire"}]],
	"plant": ["Chomp", [{sheet = "plant"}]],
	"spider": ["Eight Legs", [{sheet = "spider"}]],
	"cobra": ["Hiss", [{sheet = "cobra"}]],
	"blob_king": ["The Blob King", [{sheet = "blob_king", scale = 0.5}]],
	"golem": ["Frost Golem", [{sheet = "frost_golem", scale = 0.45}]],
	"dragon": ["Sky Dragon", [{sheet = "sky_dragon", scale = 0.35}]],
	"toro": ["El Toro", [{sheet = "el_toro", scale = 0.5}]],
	"yak_ride": ["Yak Back Rider", [{sheet = "mount_yak", anim = "run", at = Vector2(0, 14)}, {player = 0, anim = "idle", at = Vector2(-2, -26), scale = 0.9}]],
	"lizard": ["Speedy Lizard", [{sheet = "mount_lizard", anim = "run"}]],
	"coin": ["Shiny", [{sheet = "coin", scale = 2.2}]],
	"crown": ["Crowned", [{sheet = "medal", scale = 1.6}]],
	"item_box": ["Mystery Box", [{sheet = "item_box", scale = 1.4}]],
	"spring": ["Boing", [{sheet = "spring", scale = 1.6}]],
	"sprout": ["Little Sprout", [{sheet = "sprout_v0", scale = 1.8}]],
	"parade": ["Sprout Parade", [{player = 3, anim = "walk", at = Vector2(-34, -8)}, {sheet = "sprout_v1", at = Vector2(4, 16), scale = 1.3},
		{sheet = "sprout_v18", at = Vector2(28, 16), scale = 1.3}, {sheet = "sprout_v26", at = Vector2(52, 16), scale = 1.3}]],
	"seed": ["Sprouting", [{sheet = "seed_acorn", scale = 1.8}]],
	"cage": ["Set Me Free", [{sheet = "cage", scale = 1.1}]],
	"flag": ["Made It!", [{sheet = "goal", scale = 0.9}, {player = 6, anim = "jump", at = Vector2(26, 4), scale = 0.8}]],
	# special: given for something you did (not at random)
	"gold_rush": ["Hide and Seek", [{sheet = "sprout_v78", scale = 2.0}]],
	"thanks_first": ["Thank You!", [{player = 6, anim = "dance_cheer", frame = 2}]],
	"thanks_pop": ["Bubble Buddy", [{player = 2, anim = "jump", frame = 1, at = Vector2(-16, 8)}, {sheet = "sprout_v2", at = Vector2(26, -22), scale = 1.4}]],
	"thanks_carry": ["I've Got You", [{player = 1, anim = "walk", at = Vector2(0, 26)}, {player = 4, anim = "idle", at = Vector2(0, -12)}]],
	"thanks_catch": ["Nice Catch", [{player = 0, anim = "idle", at = Vector2(-22, 20)}, {player = 3, anim = "fall", at = Vector2(22, -22), rot = 20.0}]],
	"thanks_gift": ["For You", [{player = 7, anim = "idle", at = Vector2(-20, 0)}, {sheet = "item_box", at = Vector2(24, 8), scale = 1.1}]],
	"thanks_25": ["Kind Heart", [{player = 5, anim = "dance_cheer", frame = 1, at = Vector2(-20, 0)}, {player = 8, anim = "dance_cheer", frame = 3, at = Vector2(20, 0), flip = true}]],
	"thanks_75": ["True Friend", [{sheet = "sprout_v0", at = Vector2(-34, 18), scale = 1.3}, {player = 9, anim = "idle", hat = "crown_silver"}, {sheet = "sprout_v3", at = Vector2(34, 18), scale = 1.3}]],
	"thanks_200": ["Heart of Gold", [{player = 18, anim = "dance_cheer", frame = 2, hat = "crown_gold"}]],
	"crown_collector": ["Crown Collector", [{sheet = "medal", at = Vector2(-26, 0), scale = 1.2}, {sheet = "medal_2", at = Vector2(0, -10), scale = 1.2},
		{sheet = "medal_3", at = Vector2(26, 0), scale = 1.2}]],
}
const SPECIAL := ["gold_rush", "crown_collector", "thanks_first", "thanks_pop", "thanks_carry", "thanks_catch", "thanks_gift",
	"thanks_25", "thanks_75", "thanks_200"]
const CELL := 150.0  # a sticker's box at scale 1 (px)
const BORDER := 5.0  # its white edge


static func ids() -> Array:
	return LIST.keys()


static func name_of(id: String) -> String:
	return str((LIST.get(id, ["?"]) as Array)[0])


## A sticker, ready to place: a Control CELL square (pivot in the middle).
static func make(id: String) -> Sticker:
	return Sticker.new(id)


class Sticker extends Control:
	const RIM := """
shader_type canvas_item;
uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	COLOR = vec4(col.rgb, texture(TEXTURE, UV).a * col.a);
}
"""
	static var _rim: Shader
	static var _trimmed: Dictionary = {}  # texture -> the same picture cropped to its visible pixels
	var id := ""

	func _init(p_id: String) -> void:
		id = p_id
		name = "Sticker_" + id
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(CELL, CELL)
		pivot_offset = size * 0.5
		# the parts, laid out together (in the sheets' pixels), then the group scaled to fill the sticker
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pics: Array = []
		var box := Rect2()
		for part: Dictionary in (LIST.get(id, ["", []]) as Array)[1]:
			var p := _picture(part)
			if p.is_empty():
				continue
			var r := Rect2(p.pos, p.size)
			box = r if pics.is_empty() else box.merge(r)
			pics.append(p)
		if pics.is_empty():
			return
		var fit := minf(minf(CELL * 0.78 / maxf(box.size.x, 1.0), CELL * 0.78 / maxf(box.size.y, 1.0)), 3.0)
		holder.scale = Vector2(fit, fit)
		holder.position = size * 0.5 - box.get_center() * fit
		add_child(holder)
		# a soft shadow, then the white border (silhouettes all round: the same thickness whatever the
		# scale), then the pictures themselves
		for layer in [[Color(0, 0, 0, 0.28), BORDER + 3.0, Vector2(4, 6)], [Color.WHITE, BORDER, Vector2.ZERO]]:
			var mat := _rim_mat(layer[0])
			for p: Dictionary in pics:
				for k in 12:
					var off: Vector2 = (Vector2.RIGHT.rotated(k * TAU / 12.0) * float(layer[1]) + layer[2]) / fit
					holder.add_child(_rect(p, off, mat, false))
		for p: Dictionary in pics:
			holder.add_child(_rect(p, Vector2.ZERO, p.mat, true))

	static func _rim_mat(c: Color) -> ShaderMaterial:
		if _rim == null:
			_rim = Shader.new()
			_rim.code = RIM
		var m := ShaderMaterial.new()
		m.shader = _rim
		m.set_shader_parameter(&"col", c)
		return m

	## `tex` cropped to its visible pixels (sprite frames have room round them).
	static func _trim(tex: Texture2D) -> Texture2D:
		if _trimmed.has(tex):
			return _trimmed[tex]
		var img := tex.get_image()
		var out := tex
		if img != null:
			var used := img.get_used_rect()
			if used.size.x > 0 and used.size != img.get_size():
				var at := AtlasTexture.new()
				if tex is AtlasTexture:
					at.atlas = (tex as AtlasTexture).atlas
					at.region = Rect2((tex as AtlasTexture).region.position + Vector2(used.position), Vector2(used.size))
				else:
					at.atlas = tex
					at.region = Rect2(Vector2(used.position), Vector2(used.size))
				out = at
		_trimmed[tex] = out
		return out

	## One part: its picture, where it goes (sheet pixels: 2 to a game pixel) and how big.
	func _picture(part: Dictionary) -> Dictionary:
		var tex: Texture2D = null
		var mat: Material = null
		var hat := -1
		var shift := Vector2.ZERO  # (a player: how far the crop moved, in game pixels: the hat moves with it)
		if part.has("player"):
			var whole := SpriteLibrary.crop(str(part.get("anim", "idle")), int(part.get("frame", 0)), BODY)
			tex = _trim(whole)
			if tex is AtlasTexture and tex != whole:
				shift = ((tex as AtlasTexture).region.position - whole.region.position) / 2.0
			mat = SpriteLibrary.material_for(int(part.player))
			hat = Hats.index_of(str(part.get("hat", "")))
		else:
			var sheet := str(part.get("sheet", ""))
			if not Art.atlas().sprites.has(sheet):
				return {}
			var sf := Art.frames(sheet)
			var anim := str(part.get("anim", ""))
			if anim != "" and sf.has_animation(anim) and sf.get_frame_count(anim) > 0:
				tex = sf.get_frame_texture(anim, mini(int(part.get("frame", 0)), sf.get_frame_count(anim) - 1))
			else:
				tex = Art.icon(sheet)
			if tex != null:
				tex = _trim(tex)
		if tex == null:
			return {}
		var k := float(part.get("scale", 1.0))
		var draw := tex.get_size() * k
		var at: Vector2 = part.get("at", Vector2.ZERO) * 2.0
		return {tex = tex, mat = mat, hat = hat, shift = shift, scale = k, anim = str(part.get("anim", "idle")), frame = int(part.get("frame", 0)),
			pos = at - draw * 0.5, size = draw, rot = float(part.get("rot", 0.0)), flip = bool(part.get("flip", false))}

	func _rect(p: Dictionary, off: Vector2, mat: Material, real: bool) -> TextureRect:
		var t := TextureRect.new()
		t.texture = p.tex
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_SCALE
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size = p.size
		t.pivot_offset = p.size * 0.5
		t.position = p.pos + off
		t.rotation_degrees = p.rot
		t.flip_h = p.flip
		t.material = mat
		if int(p.hat) >= 0:  # (on its head: the hat sits at the frame's head point)
			var h := TextureRect.new()
			h.texture = Hats.texture(int(p.hat))
			h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			h.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var hk: float = 2.0 * float(p.scale)  # (sheet pixels per game pixel, times the part's scale)
			var head := Hats.head_2d(StringName(str(p.anim)), int(p.frame))
			var a := Hats.sprite_anchor(int(p.hat))
			h.size = Hats.cell() * hk
			h.position = (Vector2(head.x, head.y) - BODY.position - p.shift - a) * hk
			h.pivot_offset = a * hk
			h.rotation = deg_to_rad(head.z)
			if not real:
				h.material = mat
			t.add_child(h)
		return t


const BODY := Rect2(34, 30, 60, 98)  # the part of a player frame the figure fills (game pixels)


## The stickers stuck round the lobby: the ones on the wall (collected, not taken off), each where it was
## stuck (Session.sticker_spots) if that's still clear, else somewhere new and clear (and remembered):
## in the empty space round the menus, behind everything (it's the backmost thing but the background),
## never over a menu or off the screen. With the mouse you can drag one somewhere else.
class StickerBoard extends Control:
	var busy: Callable          # () -> Array[Rect2]: where the menus are (global rects)
	var _sig := ""
	var _t := 0.0
	var _drag: Control = null
	var _drag_from := Vector2.ZERO
	const MAX_SHOWN := 24
	const PAD := 14.0

	func _init(p_busy: Callable) -> void:
		busy = p_busy
		name = "StickerBoard"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	## Lay them out again now (after showing, hiding or shuffling).
	func refresh() -> void:
		_sig = ""
		_t = 0.0

	func _process(dt: float) -> void:
		if _drag != null or arranging >= 0:
			return
		_t -= dt
		if _t > 0.0:
			return
		_t = 0.4
		var rects: Array = busy.call()
		var sig := "%s|%s|%s|%d" % [str(get_viewport_rect().size), str(Session.stickers), str(Session.stickers_hidden), Session.sticker_spots.size()]
		for r: Rect2 in rects:
			sig += "|%d,%d,%d,%d" % [roundi(r.position.x / 8.0), roundi(r.position.y / 8.0), roundi(r.size.x / 8.0), roundi(r.size.y / 8.0)]
		if sig == _sig:
			return
		_sig = sig
		_lay_out(rects)

	func _side() -> float:
		return CELL * clampf(get_viewport_rect().size.y / 1080.0, 0.5, 1.4) * 0.9

	func _lay_out(rects: Array) -> void:
		for c in get_children():
			c.queue_free()
		var view := get_viewport_rect().size
		var mine: Array = Session.stickers.filter(func(s: String) -> bool: return not Session.stickers_hidden.has(s))
		mine = mine.slice(maxi(mine.size() - MAX_SHOWN, 0))
		if mine.is_empty():
			return
		var side := _side()
		var k := side / CELL
		var placed: Array[Rect2] = []
		var avoid: Array[Rect2] = []
		var inv := get_global_transform().affine_inverse()
		for r: Rect2 in rects:
			avoid.append(Rect2(inv * r.position, r.size).grow(PAD))
		var clear := func(box: Rect2) -> bool:
			var inner := box.grow(-side * 0.08)
			return box.position.x >= 2.0 and box.position.y >= 2.0 and box.end.x <= view.x - 2.0 and box.end.y <= view.y - 2.0 \
				and not avoid.any(func(a: Rect2) -> bool: return a.intersects(inner)) \
				and not placed.any(func(a: Rect2) -> bool: return a.grow(-side * 0.18).intersects(inner))
		var rng := RandomNumberGenerator.new()
		rng.randomize()  # (a new sticker lands somewhere new; where it lands is then remembered)
		var moved := false
		for id: String in mine:
			var at := Vector2.INF
			var tilt := rng.randf_range(-14.0, 14.0)
			var spot: Array = Session.sticker_spots.get(id, [])
			if spot.size() == 3:
				var was := Vector2(float(spot[0]) * view.x, float(spot[1]) * view.y)
				if clear.call(Rect2(was, Vector2(side, side))):
					at = was
					tilt = float(spot[2])
			if at == Vector2.INF:
				var best_score := -INF
				for tries in 80:  # (random spots that fit; the one furthest from the others)
					var c := Vector2(rng.randf_range(4.0, view.x - side - 4.0), rng.randf_range(4.0, view.y - side - 4.0))
					if not clear.call(Rect2(c, Vector2(side, side))):
						continue
					var score := rng.randf() * 10.0
					for p in placed:
						score += minf(p.get_center().distance_to(c + Vector2(side, side) * 0.5), side * 3.0)
					if score > best_score:
						best_score = score
						at = c
				if at == Vector2.INF:
					continue  # (no room for this one right now)
				Session.sticker_spots[id] = [at.x / view.x, at.y / view.y, tilt]
				moved = true
			var s := Stickers.make(id)
			s.scale = Vector2(k, k)
			s.position = at
			s.rotation_degrees = tilt
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE  # (the wall picks them up itself: _input)
			add_child(s)
			placed.append(Rect2(at, Vector2(side, side)))
		if moved:
			Session.save_stickers()

	## The mouse: press on a sticker to pick it up, move, let go to stick it there. Read here, not as
	## each sticker's own input - the menus' full-screen layout sits over the wall and took the clicks -
	## and never a press on a button, a field or a panel.
	func _input(ev: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		var mb := ev as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _drag == null and arranging < 0 and not _menu_under_mouse():
				var s := _sticker_at(get_local_mouse_position())
				if s != null:
					_pick(s)
					_drag_from = get_local_mouse_position() - s.position
					get_viewport().set_input_as_handled()
			elif not mb.pressed and _drag != null and arranging < 0:
				_drop()
				get_viewport().set_input_as_handled()
		elif ev is InputEventMouseMotion and _drag != null and arranging < 0:
			_drag.position = get_local_mouse_position() - _drag_from

	func _menu_under_mouse() -> bool:
		var c := get_viewport().gui_get_hovered_control()
		while c != null:
			if c is BaseButton or c is LineEdit or c is Range or c is PanelContainer:
				return true
			c = c.get_parent() as Control
		return false

	## The topmost sticker under `at` (they're drawn in child order: the last is on top).
	func _sticker_at(at: Vector2) -> Control:
		var side := _side()
		for i in range(get_child_count() - 1, -1, -1):
			var s := get_child(i) as Control
			if s != null and not s.is_queued_for_deletion() and Rect2(s.position, Vector2(side, side)).has_point(at):
				return s
		return null

	func _pick(s: Control) -> void:
		_drag = s
		move_child(s, -1)
		s.scale *= 1.08
		s.modulate = Color(1.15, 1.15, 1.15)

	## Puts the held sticker down where it is, and remembers the spot.
	func _drop() -> void:
		var s := _drag
		_drag = null
		if s == null or not is_instance_valid(s):
			return
		s.scale /= 1.08
		s.modulate = Color.WHITE
		var view := get_viewport_rect().size
		var side := _side()
		s.position = s.position.clamp(Vector2(2, 2), view - Vector2(side, side) - Vector2(2, 2))
		Session.sticker_spots[(s as Sticker).id] = [s.position.x / view.x, s.position.y / view.y, s.rotation_degrees]
		Session.save_stickers()
		refresh()

	## A controller arranges them: LB / RB (or the stick's left and right while none is held)
	## picks one, the stick moves it, Jump or Back is done. `arranging`: whose device, -1 when not.
	var arranging := -1
	var _pick_i := 0

	func arrange(device: int) -> void:
		if get_child_count() == 0:
			return
		arranging = device
		_pick_i = get_child_count() - 1
		_pick(get_child(_pick_i) as Control)

	## A frame of the arranger's input. True when they're done.
	func pad_step(f: InputFrame, dt: float) -> bool:
		if f.just(InputFrame.JUMP) or f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE):
			_drop()
			arranging = -1
			Sfx.play(&"ui_back")
			return true
		var step := (1 if f.just(InputFrame.NEXT) else 0) - (1 if f.just(InputFrame.PREV) else 0)
		if step != 0 and get_child_count() > 1:
			var keep_id := (_drag as Sticker).id if _drag != null else ""
			_drop()
			var ids: Array = []
			for c in get_children():
				ids.append((c as Sticker).id if c is Sticker else "")
			var at := maxi(ids.find(keep_id), 0)
			_pick_i = posmod(at + step, get_child_count())
			_pick(get_child(_pick_i) as Control)
			Sfx.play(&"ui_move")
			return false
		if _drag != null:
			var view := get_viewport_rect().size
			var side := _side()
			_drag.position = (_drag.position + Vector2(f.move_x, f.move_y) * 900.0 * dt).clamp(Vector2(2, 2), view - Vector2(side, side) - Vector2(2, 2))
		return false
