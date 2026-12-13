class_name SeedModels extends RefCounted

## Each island's seed (Session.SEED_KINDS: the acorn, the pinecone, the pumpkin pip...) as a 3D model for the
## island maps and the levels' 3D parts, built and posed by BossModel (its header has the format; PropModels.raw
## hands these over as "seed_<kind>"). Each matches its sprite (tools/make_sprites.py seed_frames): a fat little
## seed with a face, a blush and a two-leaf sprout on top, plus its kind's own look (the acorn's scaly cap, the
## pinecone's tiers of scales, the pip's ribs, the ember's glowing cracks and flame...). Every part has a second
## colour and a pattern, all of it rounded. Units: about one sprite pixel, feet on y = 0, its face toward +x.
## The billboards stay as the fallback and far off (MapProps). Presentation only.

const INK := "#1f1420"
const SHADE := "#3a2244"
const LEAF := "#5fc04a"
const LEAF_DARK := "#2f7d25"
const STEM := "#3f7a2a"
const SCALE := 1.45  # (about pet-sized next to a player: a little bigger than its billboard)

## kind -> [body, accent / detail, body radii [x, y, z], body pattern, pattern cell]
const LOOKS := {
	"acorn": ["#c8843a", "#7a4a20", [4.9, 5.0, 4.9], "grain", 1.2],
	"pinecone": ["#9a6a44", "#5a3a22", [4.5, 5.8, 4.5], "scales", 1.1],
	"pip": ["#ff9a2a", "#c8641a", [5.2, 4.6, 5.2], "mottle", 1.6],
	"ember": ["#e2453c", "#ffd23a", [5.0, 5.0, 5.0], "speckle", 0.8],
	"cactus": ["#7ac85a", "#3f8a3a", [4.8, 5.2, 4.8], "mottle", 1.4],
	"coconut": ["#8a5a3a", "#f4ead8", [5.2, 5.0, 5.2], "speckle", 0.55],
	"date": ["#b0642a", "#6a3a18", [4.2, 6.0, 4.2], "bands", 0.75],
	"spore": ["#b07aff", "#e8d4ff", [4.9, 5.6, 4.9], "mottle", 1.3],
}

static var _made := {}


static func has(key: String) -> bool:
	return key.begins_with("seed_") and LOOKS.has(key.substr(5))


## The seed kind of an island map (by its file, else its name), else of its theme (each theme's world tree grows
## its world's seed: WorldTrees.THEME_KIND, in world order).
static func kind_for(m: MapData) -> String:
	var w := Session.island_of_map(m.path, m.name) if m != null else -1
	if w >= 0 and w < Session.SEED_KINDS.size():
		return str(Session.SEED_KINDS[w])
	return kind_for_theme(m.theme if m != null else "meadow")


static func kind_for_theme(theme: String) -> String:
	var i := WorldTrees.KINDS.keys().find(WorldTrees.kind_of(theme))
	return str(Session.SEED_KINDS[clampi(i, 0, Session.SEED_KINDS.size() - 1)])


static func mix(a: String, b: String, t: float) -> String:
	return "#" + Color(a).lerp(Color(b), t).to_html(false)


## A part on the body (at: from the body's middle; +x its face, +y up, +z its right).
static func _p(name: String, shape: String, size: Array, at: Vector3, color: String, more := {}) -> Dictionary:
	var d := {"name": name, "parent": "body", "shape": shape, "size": size,
		"at": [snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01)], "color": color}
	d.merge(more, true)
	return d


## The point on an ellipsoid body (radii r) in a direction: az round from the face toward +z, el up (degrees).
static func _dir(r: Vector3, az: float, el: float, out := 0.0) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	var p := Vector3(r.x * cos(e) * cos(a), r.y * sin(e), r.z * cos(e) * sin(a))
	return p + _normal(r, p) * out


static func _normal(r: Vector3, p: Vector3) -> Vector3:
	return Vector3(p.x / (r.x * r.x), p.y / (r.y * r.y), p.z / (r.z * r.z)).normalized()


## The turn (degrees, BossModel's order) that stands a part's +y along `n`.
static func _rot_to(n: Vector3) -> Array:
	var u := n.normalized()
	if u.dot(Vector3.UP) < -0.999:
		return [180, 0, 0]
	var e := Basis(Quaternion(Vector3.UP, u)).get_euler()
	return [snappedf(rad_to_deg(e.x), 0.1), snappedf(rad_to_deg(e.y), 0.1), snappedf(rad_to_deg(e.z), 0.1)]


## A seed's model ("seed_acorn"...): {} for no such kind.
static func raw(key: String) -> Dictionary:
	if not has(key):
		return {}
	if _made.has(key):
		return _made[key]
	var kind := key.substr(5)
	var look: Array = LOOKS[kind]
	var body := str(look[0])
	var det := str(look[1])
	var r := Vector3(float(look[2][0]), float(look[2][1]), float(look[2][2]))
	var base_y := r.y + 0.2
	var parts: Array = [{"name": "body", "shape": "sphere", "size": [r.x, r.y, r.z], "at": [0, base_y, 0], "color": body,
		"accent": mix(body, SHADE, 0.38), "pattern": str(look[3]), "cell": float(look[4]), "amount": 0.38}]
	# its belly: lighter, as the sprite's lower half
	parts.append(_p("belly", "sphere", [r.x * 0.78, r.y * 0.5, r.z * 0.8], Vector3(r.x * 0.24, -r.y * 0.4, 0),
		mix(body, "#fff4dc", 0.18), {"accent": mix(body, SHADE, 0.2), "pattern": "mottle", "cell": 1.0, "amount": 0.3}))
	var top := r.y  # (where its sprout grows: the top of whatever crowns it)
	match kind:
		"acorn":  # a scaly cap with a rim, a little stalk; a point underneath
			parts.append(_p("cap", "sphere", [r.x * 1.1, 2.5, r.z * 1.1], Vector3(-0.2, r.y * 0.72, 0), det,
				{"accent": "#3a2010", "pattern": "scales", "cell": 0.85, "amount": 0.55}))
			parts.append(_p("cap_rim", "ring", [r.x * 0.98, 0.55, r.z * 0.98], Vector3(-0.2, r.y * 0.72 - 1.5, 0), mix(det, "#c8843a", 0.35),
				{"accent": "#4a2a12", "pattern": "grain", "cell": 0.5, "amount": 0.45}))
			parts.append(_p("tip", "cone", [1.1, 1.6, 1.1], Vector3(0, -r.y * 0.92, 0), mix(body, SHADE, 0.3),
				{"rot": [180, 0, 0], "accent": "#5a3418", "pattern": "grain", "cell": 0.5, "amount": 0.4}))
			top = r.y * 0.72 + 2.2
		"pinecone":  # tiers of scales round it, below and above its face; a tuft on top
			for tier: Array in [[-62.0, 8, 0.0], [-36.0, 9, 20.0], [42.0, 9, 0.0], [66.0, 7, 25.0]]:
				for i in int(tier[1]):
					var az := float(tier[2]) + 360.0 * i / float(tier[1])
					if absf(el_face_gap(az)) < 1.0 and absf(float(tier[0])) < 40.0:
						continue  # (its face stays clear)
					var at := _dir(r, az, float(tier[0]), -0.35)
					parts.append(_p("scale_%d_%d" % [int(tier[0]) + 90, i], "sphere", [1.5, 0.45, 1.25], at, mix(body, det, 0.4),
						{"rot": _rot_to(_normal(r, at).lerp(Vector3.DOWN, 0.35)), "accent": "#3a2414", "pattern": "bands", "cell": 0.35, "amount": 0.45}))
			parts.append(_p("tuft", "sphere", [1.8, 1.1, 1.8], Vector3(0, r.y * 0.92, 0), det,
				{"accent": "#2a1a10", "pattern": "scales", "cell": 0.6, "amount": 0.5}))
			top = r.y + 0.6
		"pip":  # a pumpkin: deep ribs round it, a stubby stalk
			for i in 8:
				var az := 22.5 + 45.0 * i
				var at := _dir(r, az, 0.0, -0.9)
				parts.append(_p("rib%d" % i, "sphere", [1.0, r.y * 0.96, 1.0], at, mix(body, det, 0.55),
					{"rot": [0, -az, 0], "accent": "#8a3a0a", "pattern": "bands", "cell": 0.6, "amount": 0.4}))
			parts.append(_p("stalk", "cyl", [0.8, 1.6, 0.8], Vector3(-0.3, r.y + 0.4, 0), "#6a8a2a",
				{"rot": [0, 0, 12], "accent": "#3a5a1a", "pattern": "grain", "cell": 0.4, "amount": 0.5}))
			top = r.y + 0.8
		"ember":  # glowing cracks round it and a little flame on top
			for i in 7:
				var az := 50.0 + 45.0 * i
				var el := -20.0 + 22.0 * float(i % 3)
				var at := _dir(r, az, el, -0.25)
				parts.append(_p("crack%d" % i, "sphere", [0.45, 1.5, 0.45], at, det,
					{"rot": _rot_to(_normal(r, at)), "glow": true, "accent": "#ff7a1a", "pattern": "bands", "cell": 0.35, "amount": 0.5}))
			parts.append(_p("flame", "cone", [1.7, 3.6, 1.7], Vector3(-0.6, r.y * 0.82, 0), "#ff7a1a",
				{"glow": true, "accent": "#d8261e", "pattern": "bands", "cell": 0.7, "amount": 0.5}))
			parts.append(_p("flame_in", "cone", [0.95, 2.6, 0.95], Vector3(-0.3, r.y * 0.86, 0), det,
				{"glow": true, "accent": "#fff1c8", "pattern": "bands", "cell": 0.5, "amount": 0.4}))
			top = r.y * 0.86
		"cactus":  # ribs, little white spines, a pink bloom on its head
			for i in 6:
				var az := 30.0 + 60.0 * i
				parts.append(_p("rib%d" % i, "sphere", [0.8, r.y * 0.95, 0.8], _dir(r, az, 0.0, -0.6), det,
					{"rot": [0, -az, 0], "accent": "#245a20", "pattern": "bands", "cell": 0.5, "amount": 0.35}))
			for sp: Array in [[-70.0, -5.0], [70.0, -5.0], [-55.0, 30.0], [55.0, 30.0], [130.0, 10.0], [-130.0, 10.0], [180.0, -25.0], [180.0, 35.0]]:
				var at := _dir(r, float(sp[0]), float(sp[1]), -0.1)
				parts.append(_p("spine_%d_%d" % [int(sp[0]) + 180, int(sp[1]) + 90], "cone", [0.32, 1.3, 0.32], at, "#fffbe8",
					{"rot": _rot_to(_normal(r, at)), "accent": "#c8c0a0", "pattern": "bands", "cell": 0.3, "amount": 0.3}))
			for i in 5:
				var a := TAU * i / 5.0
				parts.append(_p("bloom%d" % i, "sphere", [0.85, 0.4, 0.55], Vector3(-1.8 + cos(a) * 0.8, r.y + 0.1, 2.0 + sin(a) * 0.8), "#ff8ab8",
					{"rot": [0, -rad_to_deg(a), 18], "accent": "#c84a7a", "pattern": "bands", "cell": 0.3, "amount": 0.35}))
			parts.append(_p("bloom_mid", "sphere", [0.45, 0.4, 0.45], Vector3(-1.8, r.y + 0.35, 2.0), "#ffd23a", {"accent": "#c8901a", "pattern": "speckle", "cell": 0.2}))
		"coconut":  # hairy, a darker crown with its three 'eyes', a cream nick of its flesh
			parts.append(_p("crown", "sphere", [r.x * 0.9, 2.2, r.z * 0.9], Vector3(0, r.y * 0.72, 0), mix(body, SHADE, 0.4),
				{"accent": "#2a1a10", "pattern": "speckle", "cell": 0.45, "amount": 0.55}))
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				parts.append(_p("pore%d" % i, "sphere", [0.55, 0.3, 0.55], Vector3(-0.6 + cos(a) * 1.2, r.y * 0.72 + 1.9, sin(a) * 1.2), "#2a1a12", {"accent": "#120a08"}))
			parts.append(_p("flesh", "sphere", [1.0, 2.1, 2.6], _dir(r, 0.0, -24.0, -0.55), det,
				{"rot": _rot_to(_normal(r, _dir(r, 0.0, -24.0))), "accent": "#c8b898", "pattern": "mottle", "cell": 0.5, "amount": 0.3}))
			for i in 6:  # (tufts of its hair)
				var at := _dir(r, 60.0 + 48.0 * i, 10.0 - 18.0 * float(i % 2), -0.2)
				parts.append(_p("hair%d" % i, "cone", [0.45, 1.0, 0.45], at, "#6a4228",
					{"rot": _rot_to(_normal(r, at)), "accent": "#3a2414", "pattern": "grain", "cell": 0.3, "amount": 0.5}))
		"date":  # long and wrinkled, glossy, a little dark cap where it hung
			for i in 4:
				var az := 135.0 + 30.0 * i
				var at := _dir(r, az, 8.0 - 12.0 * float(i % 2), -0.35)
				parts.append(_p("wrinkle%d" % i, "sphere", [0.4, 2.4, 0.5], at, mix(body, det, 0.6),
					{"rot": [0, -az, 8.0 * (i - 1.5)], "accent": "#3a1a08", "pattern": "bands", "cell": 0.4, "amount": 0.4}))
			parts.append(_p("sheen", "sphere", [0.4, 1.8, 0.9], _dir(r, -40.0, 30.0, -0.25), mix(body, "#ffffff", 0.45),
				{"rot": _rot_to(_normal(r, _dir(r, -40.0, 30.0))), "accent": body, "pattern": "mottle", "cell": 0.4, "amount": 0.3}))
			parts.append(_p("calyx", "sphere", [1.7, 0.8, 1.7], Vector3(0, r.y * 0.94, 0), det,
				{"accent": "#2a1408", "pattern": "scales", "cell": 0.5, "amount": 0.5}))
			top = r.y + 0.4
		"spore":  # glowing dots, and a tiny cap of gills on its head
			for sp: Array in [[70.0, 25.0, 0.9], [-70.0, 20.0, 0.8], [140.0, -10.0, 1.1], [-140.0, 15.0, 0.9], [180.0, 40.0, 0.8],
					[100.0, -40.0, 0.7], [-100.0, -35.0, 0.75], [30.0, 55.0, 0.6]]:
				var at := _dir(r, float(sp[0]), float(sp[1]), -0.2)
				var s := float(sp[2])
				parts.append(_p("dot_%d_%d" % [int(sp[0]) + 180, int(sp[1]) + 90], "sphere", [s, s * 0.45, s], at, det,
					{"rot": _rot_to(_normal(r, at)), "glow": true, "accent": "#a8f0ff", "pattern": "mottle", "cell": 0.3, "amount": 0.4}))
			parts.append(_p("cap", "sphere", [2.4, 1.1, 2.4], Vector3(0, r.y * 0.9, 0), "#7a4ae0",
				{"accent": "#3a1a7a", "pattern": "bands", "cell": 0.35, "amount": 0.5}))
			parts.append(_p("cap_glow", "sphere", [1.0, 0.5, 1.0], Vector3(0, r.y * 0.9 + 0.8, 0), "#a8f0ff",
				{"glow": true, "accent": "#5ad8c8", "pattern": "mottle", "cell": 0.3}))
			top = r.y * 0.9 + 0.8
	# its face: two ink eyes with a glint, a blush, a little mouth
	var eye_at := _dir(r, 24.0, 8.0, -0.3)
	parts.append(_p("blush", "sphere", [0.75, 0.3, 0.95], _dir(r, 42.0, -14.0, -0.1), "#ff9aa0",
		{"mirror": true, "rot": _rot_to(_normal(r, _dir(r, 42.0, -14.0))), "accent": "#ffd0d4", "amount": 0.3, "cell": 0.5}))
	if kind != "coconut":
		parts.append(_p("mouth", "sphere", [0.3, 0.24, 0.65], _dir(r, 0.0, -14.0, -0.12), "#3a2a2a", {"hide": ["happy"], "accent": "#1a1014"}))
	else:  # (on its flesh, as the sprite's)
		parts.append(_p("mouth", "sphere", [0.3, 0.24, 0.6], _dir(r, 0.0, -24.0, 0.25), "#5a3a22", {"hide": ["happy"], "accent": "#2a1a10"}))
	# the sprout: a stalk and two leaves (the sprite's), lifting from the top of whatever crowns it
	parts.append(_p("stem", "limb", [0.4, 0.3, 2.6], Vector3(0, top - 0.3, 0), STEM,
		{"rot": [180, 0, 6], "accent": "#2a5a1a", "pattern": "grain", "cell": 0.6, "amount": 0.4}))
	parts.append(_p("leaf", "sphere", [1.2, 0.4, 2.3], Vector3(0.2, top + 2.3, 2.0), LEAF,
		{"rot": [-26, 0, 0], "accent": LEAF_DARK, "pattern": "bands", "cell": 0.7, "amount": 0.35}))
	parts.append(_p("leaf_b", "sphere", [1.0, 0.36, 1.8], Vector3(-0.2, top + 2.0, -1.6), "#4caf3a",
		{"rot": [24, 0, 0], "accent": LEAF_DARK, "pattern": "bands", "cell": 0.7, "amount": 0.35}))
	var idle: Array = [["root", "sy", 0.0, 0.04, 1.4, 0.0], ["root", "sx", 0.0, -0.02, 1.4, 0.0], ["root", "sz", 0.0, -0.02, 1.4, 0.0],
		["leaf", "rx", 0.0, 9.0, 1.4, 0.2], ["leaf_b", "rx", 0.0, -9.0, 1.4, 0.45]]
	if kind == "ember":
		idle.append(["flame", "sy", 0.0, 0.16, 3.0, 0.0])
		idle.append(["flame_in", "sy", 0.0, 0.22, 3.0, 0.4])
	var happy: Array = idle.duplicate()
	happy.append(["eye", "sy", -0.7, 0.0, 1.0, 0.0])
	happy.append(["root", "rz", 0.0, 6.0, 2.5, 0.0])
	var d := {"scale": SCALE, "ink": 0.6,
		"eyes": [{"parent": "body", "at": [snappedf(eye_at.x, 0.01), snappedf(eye_at.y, 0.01), snappedf(eye_at.z, 0.01)], "size": 0.95,
			"white": INK, "pupil": false}],
		"parts": parts, "anims": {"idle": idle, "happy": happy}}
	_made[key] = d
	return d


## How far round from its face (in 40-degree steps) an azimuth is: under 1 is in front of its face.
static func el_face_gap(az: float) -> float:
	return wrapf(az, -180.0, 180.0) / 40.0


## A seed model for the show and the islands: in a holder (whatever moves or sizes it moves the holder, never the
## model's own pose), centred on its middle, about `across` world units at its widest.
static func holder(kind: String, across := 0.0) -> Node3D:
	var h := Node3D.new()
	h.name = "Seed3D"
	var key := "seed_" + kind
	if not has(key):
		return h
	var m := BossModel.new(key)
	m.face_now(Vector3(0.4, 0, 1))
	h.add_child(m)
	var box := MapProps._bounds(m)
	if across > 0.0:
		m.scale = Vector3.ONE * across / maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))
	m.position = -(m.basis * box.get_center())  # (turned and sized as it is: its middle on the holder's)
	return h
