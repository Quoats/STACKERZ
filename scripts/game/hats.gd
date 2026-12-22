class_name Hats

## Cosmetic hats (tools/make_hats.py), unlocked by achievements and worn in the
## levels and on the world map. A hat is an index into the generated list
## (-1 = none). Each hat has an anchor, the pixel that sits on top of the head,
## and make_figures.py exports where the top of the head is (and its tilt) for
## every character frame, so the hat follows the head through every animation.

static var _tex: Texture2D
static var _frames: Dictionary = {}   # index -> AtlasTexture


static func info() -> Dictionary:
	return Art.atlas().get("hats", {})


static func count() -> int:
	return (info().get("ids", []) as Array).size()


static func id_of(i: int) -> String:
	var ids: Array = info().get("ids", [])
	return str(ids[i]) if i >= 0 and i < ids.size() else ""


static func index_of(id: String) -> int:
	return (info().get("ids", []) as Array).find(id)


## The "art_style" setting changed: the next hat texture loads the other sheet.
static func clear_cache() -> void:
	_tex = null
	_frames.clear()
	Trail.clear_cache()


## The crowns are found, never bought or won from a chest: a level's gold, silver and bronze
## (crown_gold...), and each world's own (crown_meadow...), hidden on its 3D map.
const WORLD_CROWNS := {"crown_meadow": "Sunny Meadows", "crown_frost": "Frost Peaks", "crown_spooky": "Spooky Hollow",
	"crown_roost": "Dragon's Roost", "crown_west": "the Wild West", "crown_pirate": "Pirate Cove",
	"crown_desert": "Sunscorch Desert", "crown_alien": "Planet Zorb"}


static func found_only(i: int) -> bool:
	return id_of(i).begins_with("crown_")


## How to find a crown (found_only).
static func where_found(i: int) -> String:
	var id := id_of(i)
	if WORLD_CROWNS.has(id):
		return "Hidden somewhere off the paths on %s's island..." % WORLD_CROWNS[id]
	return "Find a %s crown in any level" % id.trim_prefix("crown_")


static func name_of(i: int) -> String:
	var names: Array = info().get("names", [])
	return str(names[i]) if i >= 0 and i < names.size() else "No hat"


static func texture(i: int) -> Texture2D:
	if i < 0 or i >= count():
		return null
	if _frames.has(i):
		return _frames[i]
	if _tex == null:  # (an outlined sheet's margin, rim_pad, if one's ever listed: none today)
		var ink := Styles.ink("hats") and info().has("path_ink")
		var rim := "path_ink_rim" if ink else "path_rim"
		_tex = load(str(info().get(rim, info().get("path_ink" if ink else "path", ""))))
		_pad = int(info().get("rim_pad", 0)) if info().has(rim) else 0
	var at := AtlasTexture.new()
	at.atlas = _tex
	var c := cell()
	at.region = Rect2(i * c.x, 0, c.x, c.y)
	_frames[i] = at
	return at


static var _pad := 0


## A hat picture's size (the outline rings make it a little bigger than the art).
static func cell() -> Vector2:
	if _tex == null:
		texture(0)
	return Vector2(int(info().get("w", 24)) + _pad * 2, int(info().get("h", 24)) + _pad * 2)


## Where the top of the head goes in texture()'s picture (anchor(), moved by the outline's margin).
static func sprite_anchor(i: int) -> Vector2:
	if _tex == null:
		texture(0)
	return anchor(i) + Vector2(_pad, _pad)


## The pixel of hat `i` that rests on the top of the head.
## Hand-tuned nudges for hats that don't sit quite right from their drawn anchor, in the hat's own
## pixels (+y is down onto the head): "map" on the world map's figures, "level" in the levels.
const TWEAKS := {
	"propeller": {"map": Vector2(0, 2), "level": Vector2(0, 1)},
	"chef": {"map": Vector2(0, 2)},
	"bow": {"map": Vector2(0, 2)},
}


static func tweak(i: int, where: String) -> Vector2:
	var t: Dictionary = TWEAKS.get(id_of(i), {})
	return t.get(where, Vector2.ZERO)


static var _parts3d: Dictionary = {}   # hat -> Array of [ArrayMesh, Color] (parts_3d)
static var _sheet: Image

const RING := 18  # sides round each turned piece


## Hat `i` as smooth 3D pieces for the live 3D figures (RigModel), in the same toon-shaded, ink-lined
## style as the costumes' gear (RigModel.gear_material, its tint white). Each vertex takes the colour of the 2D
## art's pixel it sits over (seen side-on, as the levels show it), so the 3D hat shows the same stripes, spots,
## gems and faces as the 2D one, not one colour a piece; [mesh, the piece's main colour]. Made from its pixel art: the
## art is read as stacked rows, each run of rows of one colour (and one blob: two horns stay two) is
## turned round its own middle into a rounded piece. A brim becomes a disc, a crown a ring, a party hat
## a cone. Rig units (one game pixel), +x the way the figure faces, +y up, the head's top at the origin.
static func parts_3d(i: int) -> Array:
	if i < 0 or i >= count():
		return []
	if _parts3d.has(i):
		return _parts3d[i]
	if _sheet == null:
		var t := load(str(info().get("path", ""))) as Texture2D
		if t == null:
			return []
		_sheet = t.get_image()
		if _sheet.is_compressed():
			_sheet.decompress()
	var w := int(info().get("w", 24))
	var h := int(info().get("h", 24))
	var a := anchor(i) - tweak(i, "map")
	# 1. each row's runs of solid pixels, with the run's main colour
	var rows: Array = []
	for y in h:
		var runs: Array = []
		var x := 0
		while x < w:
			if not _solid(_sheet.get_pixel(i * w + x, y)):
				x += 1
				continue
			var x0 := x
			var colours := {}
			while x < w and _solid(_sheet.get_pixel(i * w + x, y)):
				var c := _sheet.get_pixel(i * w + x, y)
				var key := Color(snappedf(c.r, 0.125), snappedf(c.g, 0.125), snappedf(c.b, 0.125))
				colours[key] = int(colours.get(key, 0)) + 1
				x += 1
			var main := Color.WHITE
			var most := -1
			for k: Color in colours:
				if int(colours[k]) > most:
					most = colours[k]
					main = k
			runs.append({x0 = x0, x1 = x, colour = main})
		rows.append(runs)
	# 2. pieces: a run joins the piece above it if they overlap and are the same colour
	var pieces: Array = []   # {colour, rows: [[y, x0, x1], ...]}
	var open: Array = []     # the pieces the row above ended in, with their last run
	for y in h:
		var now: Array = []
		for r: Dictionary in rows[y]:
			var into: Dictionary = {}
			for o: Dictionary in open:
				var last: Array = o.piece.rows.back()
				if int(r.x0) < int(last[2]) and int(r.x1) > int(last[1]) and (o.piece.colour as Color).is_equal_approx(r.colour):
					into = o.piece
					break
			if into.is_empty():
				into = {colour = r.colour, rows = []}
				pieces.append(into)
			into.rows.append([y, r.x0, r.x1])
			now.append({piece = into})
		open = now
	# 3. each piece turned into a smooth rounded mesh
	var out: Array = []
	for pc: Dictionary in pieces:
		var m := _lathe(pc.rows, a, _sheet, i * w)
		if m != null:
			out.append([m, pc.colour])
	_parts3d[i] = out
	return out


## A piece's rows (top to bottom: [y, x0, x1]) turned round their middles: rings at the top edge,
## through each row, and at the bottom edge, joined smoothly and capped.
static func _lathe(piece_rows: Array, a: Vector2, img: Image = null, left := 0) -> ArrayMesh:
	if piece_rows.is_empty():
		return null
	var rings: Array = []  # [centre x, y, radius]
	var first: Array = piece_rows[0]
	var last: Array = piece_rows.back()
	var round_r := func(row: Array) -> float: return maxf((float(row[2]) - float(row[1])) * 0.5, 0.45)
	var centre := func(row: Array) -> float: return (float(row[1]) + float(row[2])) * 0.5 - a.x
	rings.append([centre.call(first), a.y - float(first[0]), round_r.call(first) * 0.82])
	for row: Array in piece_rows:
		rings.append([centre.call(row), a.y - float(row[0]) - 0.5, round_r.call(row)])
	rings.append([centre.call(last), a.y - float(last[0]) - 1.0, round_r.call(last) * 0.88])
	var ring_rows: Array = [first] + piece_rows + [last]  # (each ring's row of the art: its colours)
	# the art's colour under a point, side-on: its row's pixel at that x (kept inside the row's run, so never the
	# outline or the empty round it)
	var colour := func(row: Array, x: float) -> Color:
		if img == null:
			return Color.WHITE
		var px := clampi(floori(x + a.x), int(row[1]), int(row[2]) - 1)
		return img.get_pixel(left + px, int(row[0]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rings.size():
		var ring: Array = rings[k]
		for j in RING:
			var t := TAU * j / RING
			var x := float(ring[0]) + cos(t) * float(ring[2])
			st.set_color(colour.call(ring_rows[k], x))
			st.add_vertex(Vector3(x, float(ring[1]), sin(t) * float(ring[2])))
	var top_c := rings.size() * RING
	st.set_color(colour.call(first, float(rings[0][0])))
	st.add_vertex(Vector3(float(rings[0][0]), float(rings[0][1]) + 0.15, 0.0))
	st.set_color(colour.call(last, float(rings.back()[0])))
	st.add_vertex(Vector3(float(rings.back()[0]), float(rings.back()[1]) - 0.15, 0.0))
	for k in rings.size() - 1:
		for j in RING:
			var a0 := k * RING + j
			var a1 := k * RING + (j + 1) % RING
			var b0 := a0 + RING
			var b1 := a1 + RING
			for n in [a0, b0, a1, a1, b0, b1]:
				st.add_index(n)
	for j in RING:  # caps
		for n in [top_c, j, (j + 1) % RING]:
			st.add_index(n)
		var base := (rings.size() - 1) * RING
		for n in [top_c + 1, base + (j + 1) % RING, base + j]:
			st.add_index(n)
	st.generate_normals()
	return st.commit()


## A pixel the model keeps: solid, and not the art's black outline (the gear's ink line draws that).
static func _solid(c: Color) -> bool:
	return c.a >= 0.5 and c.get_luminance() > 0.115


## Are 3D hats wanted (Settings), for the 3D figures?
static func three_d() -> bool:
	return Styles.of("hats") == "3d"


static func anchor(i: int) -> Vector2:
	var a: Array = info().get("anchors", [])
	return Vector2(a[i][0], a[i][1]) if i >= 0 and i < a.size() else Vector2(12, 19)


## Top of the head in a level frame: (x, y) in the 128 px frame, z = tilt in degrees.
static func head_2d(anim: StringName, frame: int) -> Vector3:
	var info2d: Dictionary = Art.atlas().get("chars2d", {})
	var heads: Array = info2d.get("heads", [])
	var a: Array = info2d.get("anims", {}).get(String(anim), [0, 1])
	var k := int(a[0]) + clampi(frame, 0, int(a[1]) - 1)
	if k < 0 or k >= heads.size():
		return Vector3(64, 58, 0)
	return Vector3(heads[k][0], heads[k][1], heads[k][2])


## Top of the head in a world-map frame (`dir`: S, SE, E, NE, N; `anim` without the direction).
static func head_map(dir: String, anim: String, frame: int) -> Vector3:
	var m: Dictionary = Art.atlas().get("mapchars", {})
	var row := (m.get("dirs", []) as Array).find(dir)
	var heads: Array = m.get("heads", [])
	var a: Array = m.get("anims", {}).get(anim, [0, 1])
	var k := int(a[0]) + clampi(frame, 0, int(a[1]) - 1)
	if row < 0 or row >= heads.size() or k >= (heads[row] as Array).size():
		return Vector3(36, 30, 0)
	return Vector3(heads[row][k][0], heads[row][k][1], heads[row][k][2])
