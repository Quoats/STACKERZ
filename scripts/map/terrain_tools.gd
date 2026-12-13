class_name TerrainTools extends RefCounted

## The open islands' terrain, made in the game: what tools/make_open_islands.py does to the shipped islands, for
## any island in the Island Editor (WorldEditor) - so a player can build one just like them.
##   sculpt() ...... a round brush over the relief: raise, lower, smooth, flatten, roughen, erase
##   generate() .... the whole island at once: hills and mountains away from what's placed, beaches, ground
##                   patches, rock and snow on the heights, woods, the named areas - keeping every node, road,
##                   pool, prop and entity where it is
##   road() ........ a winding road between two places, round cliffs and water, ramps where it crosses a step;
##                   returns the corners its rail follows (stored with the path: MapBuilder draws it along them)
##   ensure_blend() the terrain shader's ground layers for the island's theme
## Editing only: what it makes is saved as the map's data, so nothing here runs while anyone plays.

const SCULPT_OPS := ["raise", "lower", "smooth", "flatten", "rough", "erase"]
const OP_NAMES := {"raise": "Raise hills", "lower": "Lower", "smooth": "Smooth", "flatten": "Flatten", "rough": "Roughen", "erase": "Erase hills"}
const OP_HELP := {
	"raise": "Pushes the land up under the brush, most in the middle (right button: down)",
	"lower": "Pushes the land down under the brush (right button: up)",
	"smooth": "Rounds off bumps and ridges under the brush",
	"flatten": "Levels the land under the brush to the height where the stroke began",
	"rough": "Adds bumps and crags: rocky ground (right button: smooths)",
	"erase": "Takes the hills away under the brush, back to the cells' own heights",
}

## Per theme, as the generator's THEMES: mountain height and count, hills, its coast, rock and cap grounds, its
## road, ground patches [ground, noise scale, cut], what woods / open ground / beaches grow, which grounds flower.
const THEMES := {
	"meadow": {"peak": 58.0, "hills": 9.0, "peaks": 5, "coast": "s", "rock": "r", "cap": "n", "road": "p",
		"patches": [["f", 0.05, 0.22], ["a", 0.035, 0.42]], "forest": ["tree", "tree", "tree", "bush", "mushroom", "tree"],
		"wild": ["tree", "bush", "rock", "flower", "hedge"], "shore": ["palm", "rock"], "flowers_on": "gf"},
	"snow": {"peak": 66.0, "hills": 10.0, "peaks": 6, "coast": "n", "rock": "r", "cap": "", "road": "t",
		"patches": [["i", 0.05, 0.38], ["y", 0.08, 0.6]], "forest": ["pine", "pine", "pine", "pine", "rock"],
		"wild": ["pine", "rock", "crystal"], "shore": ["rock"], "flowers_on": ""},
	"haunt": {"peak": 46.0, "hills": 8.0, "peaks": 5, "coast": "m", "rock": "r", "cap": "", "road": "p",
		"patches": [["m", 0.05, 0.28], ["a", 0.04, 0.4]], "forest": ["tree", "tree", "mushroom", "tree", "bush"],
		"wild": ["mushroom", "rock", "grave", "tree"], "shore": ["rock", "mushroom"], "flowers_on": ""},
	"castle": {"peak": 60.0, "hills": 9.0, "peaks": 5, "coast": "r", "rock": "r", "cap": "", "road": "t",
		"patches": [["r", 0.05, 0.3], ["l", 0.07, 0.62]], "forest": ["pine", "rock", "pine", "crystal"],
		"wild": ["rock", "crystal", "pine"], "shore": ["rock"], "flowers_on": ""},
	"west": {"peak": 50.0, "hills": 8.0, "peaks": 6, "coast": "s", "rock": "d", "cap": "", "road": "p",
		"patches": [["s", 0.05, 0.3], ["r", 0.06, 0.5]], "forest": ["cactus", "cactus", "bush", "rock"],
		"wild": ["cactus", "rock", "bush"], "shore": ["rock"], "flowers_on": ""},
	"pirate": {"peak": 44.0, "hills": 8.0, "peaks": 4, "coast": "s", "rock": "r", "cap": "", "road": "p",
		"patches": [["g", 0.045, 0.05], ["f", 0.07, 0.45]], "forest": ["palm", "palm", "palm", "bush", "tree"],
		"wild": ["palm", "bush", "rock", "flower"], "shore": ["palm", "rock"], "flowers_on": "gf"},
	"desert": {"peak": 48.0, "hills": 9.0, "peaks": 5, "coast": "s", "rock": "d", "cap": "", "road": "t",
		"patches": [["d", 0.04, 0.32], ["t", 0.08, 0.62]], "forest": ["palm", "cactus", "palm", "bush"],
		"wild": ["cactus", "rock", "cactus", "palm"], "shore": ["palm"], "flowers_on": ""},
	"alien": {"peak": 56.0, "hills": 10.0, "peaks": 6, "coast": "y", "rock": "y", "cap": "", "road": "t",
		"patches": [["y", 0.05, 0.38]], "forest": ["crystal", "mushroom", "crystal", "mushroom"],
		"wild": ["crystal", "mushroom", "rock"], "shore": ["crystal"], "flowers_on": ""},
}
const AREA_NAMES := {
	"meadow": {"town": "Sproutvale", "woods": ["Whispering Woods", "Acorn Grove", "Mossy Thicket"],
		"peaks": ["Mount Clover", "Breezy Peak", "Bramble Crag", "Sunny Summit", "Pebble Peak"],
		"lakes": ["Lily Lake", "Duck Pond", "Frog Pool"], "shores": ["Seashell Shore", "Sunny Cove", "Driftwood Beach"]},
	"snow": {"town": "Frostford", "woods": ["Pinewhisper Forest", "Icicle Woods", "Snowberry Grove"],
		"peaks": ["Mount Shiver", "Frostfang Peak", "Glacier Crown", "Yeti's Tooth", "Snowcap Ridge", "Hailstone Peak"],
		"lakes": ["Frozen Mere", "Ice Pond", "Skate Lake"], "shores": ["Ice Floe Shore", "Penguin Bay", "Frostbite Beach"]},
	"haunt": {"town": "Gloomhaven", "woods": ["Creepy Copse", "Hollow Woods", "Witchwood"],
		"peaks": ["Bonepeak", "Crow's Crag", "Moonlit Tor", "Grim Ridge", "Gallows Hill"],
		"lakes": ["Murky Mere", "Bog Pool", "Ghostlight Lake"], "shores": ["Mist Shore", "Shipwreck Strand", "Ghostly Bay"]},
	"castle": {"town": "Emberkeep", "woods": ["Charred Pines", "Ashwood", "Cinder Thicket"],
		"peaks": ["Dragon's Spine", "Cinder Peak", "Obsidian Crag", "Scorch Summit", "Ember Ridge"],
		"lakes": ["Magma Moat", "Smoke Pool", "Ash Lake"], "shores": ["Basalt Shore", "Ember Bay", "Soot Strand"]},
	"west": {"town": "Dustwater", "woods": ["Cactus Flats", "Tumbleweed Patch", "Scrub Gulch"],
		"peaks": ["Buzzard Butte", "Red Rock Mesa", "Coyote Crag", "Sundown Peak", "Rattler Ridge", "Gold Gulch Hill"],
		"lakes": ["Oasis Pond", "Watering Hole", "Mule Lake"], "shores": ["Dusty Shore", "Horseshoe Bay", "Prospector's Beach"]},
	"pirate": {"town": "Port Plunder", "woods": ["Palm Grove", "Parrot Jungle", "Coconut Thicket"],
		"peaks": ["Skull Rock", "Cannon Hill", "Lookout Peak", "Parrot Perch"],
		"lakes": ["Blue Lagoon", "Rum Pool", "Mermaid Pond"], "shores": ["Treasure Beach", "Smuggler's Cove", "Coconut Shore"]},
	"desert": {"town": "Mirage Town", "woods": ["Oasis Palms", "Scrubland", "Thorny Patch"],
		"peaks": ["Sphinx Dune", "Sunscorch Mesa", "Scorpion Ridge", "Sandstorm Peak", "Pharaoh's Tor"],
		"lakes": ["The Oasis", "Mirage Pool", "Camel Spring"], "shores": ["Glass Shore", "Salt Flats", "Sunbaked Beach"]},
	"alien": {"town": "Zorb City", "woods": ["Crystal Thicket", "Spore Garden", "Glowshroom Grove"],
		"peaks": ["Mount Zorb", "Crater Rim", "Beacon Peak", "Glowcap Ridge", "Quasar Crag", "Nebula Spire"],
		"lakes": ["Goo Lake", "Plasma Pool", "Slime Springs"], "shores": ["Starlight Shore", "Meteor Bay", "Comet Beach"]},
}
const GROW := ["tree", "pine", "palm", "bush", "rock", "flower", "mushroom", "crystal", "cactus", "hedge"]


static func theme_of(m: MapData) -> Dictionary:
	return THEMES.get(m.theme, THEMES["meadow"])


static func base_ground(m: MapData) -> String:
	return MapData.THEME_GROUND.get(m.theme, "g")


## The terrain shader's layers for this island's theme (main, two patches, road, coast, rock, cap), unless it has its
## own; and an empty relief, so the island counts as an open one (MapData.has_relief).
static func ensure_blend(m: MapData, cap_y := 1000.0) -> void:
	var t := theme_of(m)
	var pat: Array = (t.patches as Array).map(func(p: Array) -> String: return str(p[0])) + [" ", " "]
	var b: Dictionary = m.extra.get("blend", {}) if m.extra.get("blend") is Dictionary else {}
	b["layers"] = "".join([base_ground(m), pat[0], pat[1], str(t.road), str(t.coast), str(t.rock), str(t.cap) if str(t.cap) != "" else " "])
	b["cap"] = cap_y
	m.extra["blend"] = b
	if not m.has_relief():
		m.set_relief(0, 0, 0.0)


# --- the brush ---------------------------------------------------------------------

## One dab of a sculpt brush at `at` (in cells, fractions allowed), `radius` cells across its soft edge.
## `strength` is how far (in height steps) the middle moves this dab. `target` is the flatten height.
## Returns whether anything changed.
static func sculpt(m: MapData, op: String, at: Vector2, radius: float, strength: float, target := 0.0, erase := false) -> bool:
	ensure_blend(m, float((m.extra.get("blend", {}) as Dictionary).get("cap", 1000.0)))
	var r := maxf(radius, 0.8)
	var lo := Vector2i(maxi(floori(at.x - r), 0), maxi(floori(at.y - r), 0))
	var hi := Vector2i(mini(ceili(at.x + r), m.width), mini(ceili(at.y + r), m.depth))
	var before := {}
	for vz in range(lo.y, hi.y + 1):
		for vx in range(lo.x, hi.x + 1):
			before[Vector2i(vx, vz)] = m.relief_at(vx, vz)
	var changed := false
	for c: Vector2i in before:
		var d := Vector2(c).distance_to(at) / r
		if d >= 1.0:
			continue
		var w := (1.0 - d * d) * (1.0 - d * d)  # (soft: most in the middle, nothing at the edge)
		var v: float = before[c]
		var nv := v
		match op:
			"raise":
				nv = v + strength * w * (-1.0 if erase else 1.0)
			"lower":
				nv = v - strength * w * (-1.0 if erase else 1.0)
			"smooth", "rough":
				var sum := 0.0
				var n := 0
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var k: Vector2i = c + Vector2i(dx, dz)
						if before.has(k):
							sum += float(before[k])
						else:
							sum += m.relief_at(k.x, k.y)
						n += 1
				var avg := sum / n
				if op == "smooth" or erase:
					nv = lerpf(v, avg, clampf(w * 0.6, 0.0, 1.0))
				else:
					var bump := (float(absi(hash(c * 31 + Vector2i(7, 3))) % 1000) / 1000.0 - 0.5) * 2.0
					nv = v + bump * strength * w * 1.2
			"flatten":
				nv = lerpf(v, target, clampf(w * 0.7, 0.0, 1.0))
			"erase":
				nv = lerpf(v, 0.0, clampf(w * 0.7, 0.0, 1.0))
		nv = clampf(nv, -12.0, 120.0)
		if absf(nv - v) > 0.001:
			m.set_relief(c.x, c.y, nv)
			changed = true
	return changed


## The relief at a point (in cells), for flatten's target: the corners round it averaged.
static func relief_near(m: MapData, at: Vector2) -> float:
	var c := Vector2i(roundi(at.x), roundi(at.y))
	return m.relief_at(c.x, c.y)


# --- the whole island ---------------------------------------------------------------

## Builds the island's terrain from what's on it (see the top). `seed` picks the landscape; `hills` and `peaks`
## scale the theme's (1 = as the shipped islands); `plant` grows woods and the rest; `areas` names the places.
static func generate(m: MapData, seed: int, hills := 1.0, peaks := 1.0, plant := true, areas := true) -> void:
	var t := theme_of(m)
	var base := base_ground(m)
	var road := str(t.road)
	var W := m.width
	var D := m.depth
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# what's placed: nodes (with their pads), roads, pools and bridges, and every prop or entity that isn't a plant
	var land := PackedByteArray()
	land.resize(W * D)
	var placed := PackedByteArray()
	placed.resize(W * D)
	for z in D:
		for x in W:
			var g := m.ground_at(x, z)
			land[z * W + x] = 1 if g != "." else 0
			if g == road or g == "p" or g == "b" or g == MapData.POOL:
				placed[z * W + x] = 1
	for n in m.nodes:
		var c := m.node_cell(n)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if m.in_bounds(c.x + dx, c.y + dz):
					placed[(c.y + dz) * W + c.x + dx] = 1
	for list: Array in [m.props, m.entities]:
		for e: Dictionary in list:
			if not GROW.has(str(e.get("type", ""))):
				var c := m.node_cell(e)
				if m.in_bounds(c.x, c.y):
					placed[c.y * W + c.x] = 1
	var d_flat := _distance(W, D, placed, 1)
	var d_sea := _distance(W, D, land, 0)
	var wild := PackedFloat32Array()
	wild.resize(W * D)
	for i in W * D:
		wild[i] = _smooth((d_flat[i] - 2.0) / 10.0) * _smooth((d_sea[i] - 2.0) / 9.0)
	# mountains: the wildest spots, well apart
	var sep := maxf(10.0, minf(W, D) * 0.27)
	var size_k := clampf(minf(W, D) / 90.0, 0.3, 1.0)  # (a small island: smaller mountains, so they don't swamp it)
	var cand: Array = []
	for z in D:
		for x in W:
			if land[z * W + x] == 1:
				var s := wild[z * W + x] * minf(d_flat[z * W + x], 30.0) + noise.get_noise_2d(x * 0.21, z * 0.21) * 3.0
				if s > 5.0:
					cand.append([s, x, z])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var tops: Array = []
	var want := roundi(float(t.peaks) * peaks)
	for cnd: Array in cand:
		if tops.size() >= want:
			break
		var ok := true
		for p: Array in tops:
			if Vector2(cnd[1] - p[0], cnd[2] - p[1]).length() < sep:
				ok = false
				break
		if ok:
			var i: int = cnd[2] * W + cnd[1]
			tops.append([cnd[1], cnd[2], (minf(minf(d_flat[i] + 8.0, d_sea[i] + 4.0), 26.0) * 1.25 + 6.0) * size_k])
	var hamp := float(t.hills) * hills
	var VW := W + 1
	var raw := PackedFloat32Array()
	raw.resize(VW * (D + 1))
	for vz in D + 1:
		for vx in VW:
			var sea := _smooth((_corner_min(d_sea, W, D, vx, vz) - 1.0) / 12.0)
			var broad := (noise.get_noise_2d(vx * 0.028, vz * 0.028) * 0.5 + 0.5) * hamp * 2.0
			var roll := noise.get_noise_2d(vx * 0.075 + 900.0, vz * 0.075 + 900.0) * hamp * 0.8
			var bump := noise.get_noise_2d(vx * 0.33 + 300.0, vz * 0.33) * 0.9
			var mount := 0.0
			for p: Array in tops:
				var dd := Vector2(vx - p[0], vz - p[1]).length() / float(p[2])
				if dd < 1.0:
					var ridge := 1.0 - absf(noise.get_noise_2d(vx * 0.09 + 7000.0, vz * 0.09))
					var crag := maxf(0.0, noise.get_noise_2d(vx * 0.25 + 500.0, vz * 0.25)) * 6.0
					mount = maxf(mount, pow(1.0 - dd, 1.5) * float(t.peak) * peaks * size_k * (0.6 + 0.4 * ridge) + crag * (1.0 - dd))
			raw[vz * VW + vx] = maxf(0.0, broad + roll + bump) * sea + mount * _corner_min(wild, W, D, vx, vz)
	# under roads and pads: the landscape blurred (gentle slopes you can walk along), eased into the rest
	var blur := raw.duplicate()
	for pass_i in 4:
		blur = _box_blur(blur, VW, D + 1, 2)
	for vz in D + 1:
		for vx in VW:
			var k := _smooth((_corner_min(d_flat, W, D, vx, vz) - 0.5) / 4.0)
			m.set_relief(vx, vz, blur[vz * VW + vx] * (1.0 - k) * 0.85 + raw[vz * VW + vx] * k)
	for n in m.nodes:  # (each pad level)
		var c := m.node_cell(n)
		_level(m, c.x - 1, c.y - 1, c.x + 2, c.y + 2)
	for list: Array in [m.props, m.entities]:
		for e: Dictionary in list:
			if not GROW.has(str(e.get("type", ""))):
				var c := m.node_cell(e)
				_level(m, c.x, c.y, c.x + 1, c.y + 1)
	for z in D:  # (pools and bridges level, at their lowest corner)
		for x in W:
			var g := m.ground_at(x, z)
			if g == "b" or g == MapData.POOL:
				var lv := minf(minf(m.relief_at(x, z), m.relief_at(x + 1, z)), minf(m.relief_at(x, z + 1), m.relief_at(x + 1, z + 1)))
				for vv: Vector2i in [Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x, z + 1), Vector2i(x + 1, z + 1)]:
					m.set_relief(vv.x, vv.y, minf(m.relief_at(vv.x, vv.y), lv))
	# the beach: corners touching the sea dip under the water
	for vz in D + 1:
		for vx in VW:
			var sea_side := false
			var keep := false
			var hmax := 0
			for c: Vector2i in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
				var g := m.ground_at(c.x, c.y)
				if g == ".":
					sea_side = true
				elif g == "b" or g == MapData.POOL:
					keep = true
				else:
					hmax = maxi(hmax, m.height_at(c.x, c.y))
			if sea_side and not keep:
				m.set_relief(vx, vz, -1.0 - hmax)
	# the ground: coast, the cap and rock up high, patches on the theme's own ground
	var top := 1.0
	for z in D:
		for x in W:
			if land[z * W + x] == 1:
				top = maxf(top, m.level_at(x, z))
	var cap_y := 1000.0
	if str(t.cap) != "":
		cap_y = snappedf(top * 0.8 * MapData.STEP, 0.01)
	for z in D:
		for x in W:
			var g := m.ground_at(x, z)
			if g == "." or g == "b" or g == MapData.POOL or placed[z * W + x] == 1:
				continue
			var near_sea := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if m.ground_at(x + dx, z + dz) == ".":
						near_sea = true
			var h := m.level_at(x, z)
			if near_sea or (d_sea[z * W + x] < 3.5 and h < 2.0 and noise.get_noise_2d(x * 0.3, z * 0.3) > -0.4):
				m.set_ground(x, z, str(t.coast))
			elif str(t.cap) != "" and h > top * 0.8 + noise.get_noise_2d(x * 0.4, z * 0.4) * 2.0:
				m.set_ground(x, z, str(t.cap))
			elif h > top * 0.5 + noise.get_noise_2d(x * 0.3 + 40.0, z * 0.3) * 3.0 or _slope(m, x, z) > 4.0:
				m.set_ground(x, z, str(t.rock))
			elif g == base:
				var i := 0
				for p: Array in t.patches:
					if noise.get_noise_2d(x * float(p[1]) + 100.0 + i * 37.0, z * float(p[1]) + 50.0 + i * 11.0) > float(p[2]):
						m.set_ground(x, z, str(p[0]))
						break
					i += 1
	ensure_blend(m, cap_y)
	if plant:
		plant_wilds(m, seed, d_flat, wild, top)
	if areas:
		name_areas(m, seed, tops, d_flat)
	m.forget_corners()


## Woods where the noise says so, the odd plant in the open, flowers on the flowery grounds, boulders up high, the
## shore's own on the beach - never on a road, a pad, a slope, rock, or anything already there.
static func plant_wilds(m: MapData, seed: int, d_flat := PackedFloat32Array(), wild := PackedFloat32Array(), top := -1.0) -> int:
	var t := theme_of(m)
	var W := m.width
	var D := m.depth
	var noise := FastNoiseLite.new()
	noise.seed = seed + 3
	noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	noise.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 5
	var taken := {}
	for list: Array in [m.props, m.entities, m.nodes]:
		for e: Dictionary in list:
			taken[m.node_cell(e)] = true
	for n in m.nodes:
		var c := m.node_cell(n)
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				taken[c + Vector2i(dx, dz)] = true
	if top < 0.0:
		top = 1.0
		for z in D:
			for x in W:
				if m.has_land(x, z):
					top = maxf(top, m.level_at(x, z))
	var n_put := 0
	for z in D:
		for x in W:
			var c := Vector2i(x, z)
			var g := m.ground_at(x, z)
			if taken.has(c) or not m.has_land(x, z) or g == str(t.road) or g == "p" or g == "b" or _slope(m, x, z) >= 1.8:
				continue
			if not d_flat.is_empty() and d_flat[z * W + x] < 1.5:
				continue
			var w := wild[z * W + x] if not wild.is_empty() else 0.5
			var put := ""
			if g == str(t.cap):
				continue
			elif m.level_at(x, z) > top * 0.42:
				put = "rock" if rng.randf() < 0.05 else ""
			elif g == str(t.rock):
				continue
			elif g == str(t.coast):
				if (t.shore as Array).size() > 0 and rng.randf() < 0.04:
					put = (t.shore as Array)[rng.randi() % (t.shore as Array).size()]
			else:
				var forest := noise.get_noise_2d(x * 0.06 + 200.0, z * 0.06 + 200.0)
				if forest > 0.15:
					if rng.randf() < 0.3 + forest * 0.6:
						put = (t.forest as Array)[rng.randi() % (t.forest as Array).size()]
				elif rng.randf() < 0.03 + 0.05 * w:
					put = (t.wild as Array)[rng.randi() % (t.wild as Array).size()]
				elif str(t.flowers_on).contains(g) and rng.randf() < 0.07:
					put = "flower"
			if put != "":
				m.props.append({"type": put, "cell": [x, z]})
				taken[c] = true
				n_put += 1
	return n_put


## The named places the title shows as you walk about (WorldMap._area_title): the town round the Start and its
## houses, each mountain, the biggest woods, every lake, a few stretches of shore. Replaces the island's areas.
static func name_areas(m: MapData, seed: int, tops: Array, d_flat := PackedFloat32Array()) -> void:
	var names: Dictionary = AREA_NAMES.get(m.theme, AREA_NAMES["meadow"])
	var t := theme_of(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 9
	var pool := {}
	for k: String in names:
		if k != "town":
			var lst: Array = (names[k] as Array).duplicate()
			for i in range(lst.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var tmp: Variant = lst[i]
				lst[i] = lst[j]
				lst[j] = tmp
			pool[k] = lst
	var out: Array = []
	var start := Vector2(m.width * 0.5, m.depth * 0.5)
	var near: Array[Vector2] = []
	for n in m.nodes:
		if str(n.get("type", "")) == "start":
			start = Vector2(m.node_cell(n))
	for n in m.nodes:
		if str(n.get("type", "")) in ["house", "minigame"] and Vector2(m.node_cell(n)).distance_to(start) < 30.0:
			near.append(Vector2(m.node_cell(n)))
	var mid := start
	var rad := 8.0
	for h in near:
		mid += h
		rad = maxf(rad, h.distance_to(start))
	mid /= 1 + near.size()
	out.append([str(names.town), snappedf(mid.x, 0.1), snappedf(mid.y, 0.1), snappedf(minf(rad + 5.0, 22.0), 0.1)])
	for p: Array in tops:
		var nm := _take(pool, "peaks")
		if nm != "":
			out.append([nm, p[0], p[1], snappedf(float(p[2]) * 0.45, 0.1)])
	# woods and lakes: the props' woods, the island's water that isn't the sea
	var wood := {}
	for p: Dictionary in m.props:
		if str(p.get("type", "")) in (t.forest as Array):
			wood[m.node_cell(p)] = true
	for blob: Array in _blobs(m, func(c: Vector2i) -> bool: return wood.has(c) or wood.has(c + Vector2i(1, 0)) or wood.has(c + Vector2i(0, 1)), 40).slice(0, 3):
		var nm := _take(pool, "woods")
		if nm != "":
			out.append(_area_of(nm, blob, 3.0))
	for blob: Array in _blobs(m, func(c: Vector2i) -> bool: return m.ground_at(c.x, c.y) == MapData.POOL or (m.ground_at(c.x, c.y) == "." and not _edge_sea(m, c)), 8):
		var nm := _take(pool, "lakes")
		if nm != "":
			out.append(_area_of(nm, blob, 4.0))
	var picked: Array[Vector2i] = []
	for z in m.depth:
		for x in m.width:
			if picked.size() >= 3:
				break
			if m.ground_at(x, z) != str(t.coast) or (x * 7 + z * 13 + seed) % 23 != 0:
				continue
			var c := Vector2i(x, z)
			var far := true
			for p in picked:
				far = far and Vector2(c - p).length() > 35.0
			for a: Array in out:
				far = far and Vector2(x - float(a[1]), z - float(a[2])).length() > float(a[3])
			if far:
				picked.append(c)
				var nm := _take(pool, "shores")
				if nm != "":
					out.append([nm, x, z, 12])
	m.extra["areas"] = out


# --- roads -------------------------------------------------------------------------

## A road from cell a to cell b: the cheapest way over the island (8 ways; water's out, a step of two or more is
## out, a step of one costs more, a little noise makes it wander), painted in the theme's road ground, with a ramp
## where it crosses a step. Returns its corners (for the path's rail: [] for a straight road), or null when there's
## no way.
static func road(m: MapData, a: Vector2i, b: Vector2i, seed := 1) -> Variant:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, m.width, m.depth)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.35
	for z in m.depth:
		for x in m.width:
			var g := m.ground_at(x, z)
			if g == "." or g == MapData.POOL:
				grid.set_point_solid(Vector2i(x, z), true)
				continue
			var step := 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if m.in_bounds(x + d.x, z + d.y) and m.has_ground(x + d.x, z + d.y):
					step = maxi(step, absi(m.height_at(x + d.x, z + d.y) - m.height_at(x, z)))
			grid.set_point_weight_scale(Vector2i(x, z), 1.0 + step * 3.0 + _slope(m, x, z) * 0.8 + (noise.get_noise_2d(x, z) + 1.0) * 0.4)
	grid.set_point_solid(a, false)
	grid.set_point_solid(b, false)
	var cells := grid.get_id_path(a, b)
	if cells.is_empty():
		return null
	var t := theme_of(m)
	var road_g := str(t.road)
	for c in cells:
		var g := m.ground_at(c.x, c.y)
		if g != "b" and m.node_at(c).is_empty():
			m.set_ground(c.x, c.y, road_g)
	for i in cells.size():  # (a ramp where it steps down to the next cell of the road)
		var c := cells[i]
		for j in [i - 1, i + 1]:
			if j >= 0 and j < cells.size() and m.height_at(cells[j].x, cells[j].y) < m.height_at(c.x, c.y):
				m.set_shape(c.x, c.y, MapData.SHAPE_RAMP)
	var pts: Array[Vector2i] = []
	for c in cells:
		pts.append(c)
	var corners: Array = []
	for c in _simplify(pts, 1.1).slice(1, -1):
		corners.append([c.x, c.y])
	return corners


# --- helpers -----------------------------------------------------------------------

static func _smooth(v: float) -> float:
	v = clampf(v, 0.0, 1.0)
	return v * v * (3.0 - 2.0 * v)


## Distance (8 ways, diagonals 1.4) from each cell to the nearest cell whose `mask` value is `want` (and from the map's
## edge too when looking for the sea): two passes of a chamfer.
static func _distance(W: int, D: int, mask: PackedByteArray, want: int) -> PackedFloat32Array:
	var d := PackedFloat32Array()
	d.resize(W * D)
	for i in W * D:
		d[i] = 0.0 if mask[i] == want else 1e6
	if want == 0:  # (the sea: beyond the edge too)
		for z in D:
			for x in W:
				if x == 0 or z == 0 or x == W - 1 or z == D - 1:
					d[z * W + x] = minf(d[z * W + x], 1.0)
	for z in D:
		for x in W:
			var i := z * W + x
			var v := d[i]
			if x > 0: v = minf(v, d[i - 1] + 1.0)
			if z > 0:
				v = minf(v, d[i - W] + 1.0)
				if x > 0: v = minf(v, d[i - W - 1] + 1.4)
				if x < W - 1: v = minf(v, d[i - W + 1] + 1.4)
			d[i] = v
	for z in range(D - 1, -1, -1):
		for x in range(W - 1, -1, -1):
			var i := z * W + x
			var v := d[i]
			if x < W - 1: v = minf(v, d[i + 1] + 1.0)
			if z < D - 1:
				v = minf(v, d[i + W] + 1.0)
				if x < W - 1: v = minf(v, d[i + W + 1] + 1.4)
				if x > 0: v = minf(v, d[i + W - 1] + 1.4)
			d[i] = v
	return d


static func _corner_min(f: PackedFloat32Array, W: int, D: int, vx: int, vz: int) -> float:
	var best := INF
	for c: Vector2i in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
		if c.x >= 0 and c.y >= 0 and c.x < W and c.y < D:
			best = minf(best, f[c.y * W + c.x])
	return 0.0 if best == INF else best


static func _box_blur(a: PackedFloat32Array, W: int, D: int, r: int) -> PackedFloat32Array:
	var tmp := a.duplicate()
	for z in D:  # (across, then down)
		for x in W:
			var s := 0.0
			var n := 0
			for k in range(-r, r + 1):
				if x + k >= 0 and x + k < W:
					s += a[z * W + x + k]
					n += 1
			tmp[z * W + x] = s / n
	var out := tmp.duplicate()
	for z in D:
		for x in W:
			var s := 0.0
			var n := 0
			for k in range(-r, r + 1):
				if z + k >= 0 and z + k < D:
					s += tmp[(z + k) * W + x]
					n += 1
			out[z * W + x] = s / n
	return out


## The corners from (x0, z0) to (x1, z1) all at their average: standing level.
static func _level(m: MapData, x0: int, z0: int, x1: int, z1: int) -> void:
	var s := 0.0
	var n := 0
	for vz in range(z0, z1 + 1):
		for vx in range(x0, x1 + 1):
			s += m.relief_at(vx, vz)
			n += 1
	for vz in range(z0, z1 + 1):
		for vx in range(x0, x1 + 1):
			m.set_relief(vx, vz, s / maxi(n, 1))


static func _slope(m: MapData, x: int, z: int) -> float:
	var a := m.relief_at(x, z)
	var b := m.relief_at(x + 1, z)
	var c := m.relief_at(x, z + 1)
	var d := m.relief_at(x + 1, z + 1)
	return maxf(maxf(a, b), maxf(c, d)) - minf(minf(a, b), minf(c, d))


static func _take(pool: Dictionary, kind: String) -> String:
	var lst: Array = pool.get(kind, [])
	return str(lst.pop_back()) if not lst.is_empty() else ""


static func _area_of(nm: String, blob: Array, pad: float) -> Array:
	var s := Vector2.ZERO
	for c: Vector2i in blob:
		s += Vector2(c)
	s /= blob.size()
	return [nm, snappedf(s.x, 0.1), snappedf(s.y, 0.1), snappedf(sqrt(blob.size() / PI) + pad, 0.1)]


static func _edge_sea(m: MapData, c: Vector2i) -> bool:
	# (water touching the map's edge through water: the open sea)
	var seen := {c: true}
	var stack: Array[Vector2i] = [c]
	while not stack.is_empty():
		var q: Vector2i = stack.pop_back()
		if q.x <= 0 or q.y <= 0 or q.x >= m.width - 1 or q.y >= m.depth - 1:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := q + d
			if not seen.has(n) and m.ground_at(n.x, n.y) == ".":
				seen[n] = true
				stack.append(n)
	return false


static func _blobs(m: MapData, test: Callable, min_size: int) -> Array:
	var seen := {}
	var out: Array = []
	for z in m.depth:
		for x in m.width:
			var c := Vector2i(x, z)
			if seen.has(c) or not test.call(c):
				continue
			var cells: Array[Vector2i] = []
			var stack: Array[Vector2i] = [c]
			seen[c] = true
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				cells.append(q)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n := q + d
					if m.in_bounds(n.x, n.y) and not seen.has(n) and test.call(n):
						seen[n] = true
						stack.append(n)
			if cells.size() >= min_size:
				out.append(cells)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return out


static func _simplify(pts: Array[Vector2i], tol: float) -> Array[Vector2i]:
	if pts.size() < 3:
		return pts.duplicate()
	var a := Vector2(pts[0])
	var b := Vector2(pts[pts.size() - 1])
	var L := maxf(a.distance_to(b), 1e-6)
	var far := 0.0
	var at := 0
	for i in range(1, pts.size() - 1):
		var p := Vector2(pts[i])
		var d := absf((b.x - a.x) * (a.y - p.y) - (a.x - p.x) * (b.y - a.y)) / L
		if d > far:
			far = d
			at = i
	if far <= tol:
		return [pts[0], pts[pts.size() - 1]]
	var left := _simplify(pts.slice(0, at + 1), tol)
	left.pop_back()
	left.append_array(_simplify(pts.slice(at), tol))
	return left


# --- growing a small island --------------------------------------------------------

## The island `k` times as wide and deep (3: as the shipped islands were made from their small layouts): each cell
## becomes k x k, the coast and the edges between grounds wander a little (noise, by `seed`), each node stands in
## the middle of its old cell on a level pad, props and entities keep their places (a fence runs on across its
## stretch, an enemy's beat grows), water inside the island becomes a pool you can swim in, and every path's road is
## laid again, winding (road). Its hills aren't made here: generate() after, or sculpt them.
static func grow(m: MapData, k := 3, seed := 1) -> void:
	var w0 := m.width
	var d0 := m.depth
	var W := mini(w0 * k, MapData.MAX_SIZE.x)
	var D := mini(d0 * k, MapData.MAX_SIZE.y)
	var g0: Array[String] = m.ground.duplicate()
	var h0: Array[PackedInt32Array] = []
	for row in m.heights:
		h0.append(row.duplicate())
	var warp := FastNoiseLite.new()
	warp.seed = seed
	warp.frequency = 0.09
	var base := base_ground(m)
	var road_g := str(theme_of(m).road)
	var ground: Array[String] = []
	var heights: Array[PackedInt32Array] = []
	for z in D:
		var grow_row := ""
		var hrow := PackedInt32Array()
		hrow.resize(W)
		for x in W:
			var fx := (x + 0.5) / k + warp.get_noise_2d(x, z) * 0.75
			var fz := (z + 0.5) / k + warp.get_noise_2d(x + 400.0, z + 400.0) * 0.75
			var sx := clampi(floori(fx), 0, w0 - 1)
			var sz := clampi(floori(fz), 0, d0 - 1)
			var g: String = g0[sz][sx] if sx < g0[sz].length() else "."
			var ox := clampi(x / k, 0, w0 - 1)
			var oz := clampi(z / k, 0, d0 - 1)
			var og: String = g0[oz][ox] if ox < g0[oz].length() else "."
			if og == "b" or og == MapData.POOL:  # (bridges and pools stay exactly where they were)
				g = og
				sx = ox
				sz = oz
			if g == "p" or g == road_g:
				g = base  # (roads are laid again below)
			grow_row += g
			hrow[x] = h0[sz][sx]
		ground.append(grow_row)
		heights.append(hrow)
	var mid := func(c: Vector2i) -> Vector2i: return Vector2i(mini(c.x * k + k / 2, W - 1), mini(c.y * k + k / 2, D - 1))
	for n in m.nodes:  # each on a level pad of its old cell's ground and height
		var c0 := m.node_cell(n)
		var c: Vector2i = mid.call(c0)
		n["cell"] = [c.x, c.y]
		var og: String = g0[c0.y][c0.x] if c0.x < g0[c0.y].length() else base
		var pad: String = base if og == "p" or og == "." else og
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var q := c + Vector2i(dx, dz)
				if q.x >= 0 and q.y >= 0 and q.x < W and q.y < D:
					ground[q.y] = ground[q.y].substr(0, q.x) + pad + ground[q.y].substr(q.x + 1)
					heights[q.y][q.x] = h0[c0.y][c0.x]
	var props: Array = []
	for p: Dictionary in m.props:
		var c: Vector2i = mid.call(m.node_cell(p))
		if str(p.get("type", "")) == "fence":
			for i in range(-1, 2):
				var q := p.duplicate()
				q["cell"] = [c.x, c.y + i] if bool(p.get("across", false)) else [c.x + i, c.y]
				props.append(q)
		else:
			p["cell"] = [c.x, c.y]
			props.append(p)
	m.props = props
	for e: Dictionary in m.entities:
		var c: Vector2i = mid.call(m.node_cell(e))
		e["cell"] = [c.x, c.y]
		if e.has("range"):
			e["range"] = int(e.range) * k
	var areas: Variant = m.extra.get("areas")
	if areas is Array:
		for a: Variant in areas:
			if a is Array and (a as Array).size() >= 4:
				a[1] = float(a[1]) * k
				a[2] = float(a[2]) * k
				a[3] = float(a[3]) * k
	m.extra.erase("shape")
	m.width = W
	m.depth = D
	m.ground = ground
	m.heights = heights
	m.relief = PackedFloat32Array()
	m.forget_corners()
	_lakes_to_pools(m)
	ensure_blend(m)
	for i in m.paths.size():  # (each path's road again, winding)
		var pr: Array = m.paths[i]
		var na := m.node(str(pr[0]))
		var nb := m.node(str(pr[1]))
		if na.is_empty() or nb.is_empty():
			continue
		var corners: Variant = road(m, m.node_cell(na), m.node_cell(nb), seed)
		m.paths[i] = [pr[0], pr[1], corners] if corners != null else [pr[0], pr[1]]
	m.refresh_shape()


## Water inside the island (not joined to the open sea round it) becomes a pool, its rim at the land round it.
static func _lakes_to_pools(m: MapData) -> void:
	for blob: Array in _blobs(m, func(c: Vector2i) -> bool: return m.ground_at(c.x, c.y) == ".", 1):
		var sea := false
		for c: Vector2i in blob:
			if c.x == 0 or c.y == 0 or c.x == m.width - 1 or c.y == m.depth - 1:
				sea = true
				break
		if sea:
			continue
		var rim := 99
		for c: Vector2i in blob:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if m.has_ground(c.x + d.x, c.y + d.y) and m.ground_at(c.x + d.x, c.y + d.y) != MapData.POOL:
					rim = mini(rim, m.height_at(c.x + d.x, c.y + d.y))
		for c: Vector2i in blob:
			m.set_ground(c.x, c.y, MapData.POOL)
			m.set_height(c.x, c.y, 0 if rim == 99 else rim)


# --- the ground's layers ------------------------------------------------------------

const LAYER_NAMES := ["Main ground", "Patches", "More patches", "Road", "Coast", "Rock", "Snow cap"]


## The island's seven blend layers as a string (a space: none).
static func layers(m: MapData) -> String:
	var b: Variant = m.extra.get("blend")
	return str((b as Dictionary).get("layers", "")).rpad(7, " ") if b is Dictionary else "       "


static func set_layer(m: MapData, i: int, g: String) -> void:
	if not m.extra.get("blend") is Dictionary:
		ensure_blend(m)
	var l := layers(m)
	l = l.substr(0, i) + (g if g != "" else " ") + l.substr(i + 1)
	(m.extra["blend"] as Dictionary)["layers"] = l
	m.forget_corners()


## A ground painted on an island with hills that none of its layers is: it takes a patch layer that's free (or
## whose ground is nowhere on the island any more), so it blends in like the rest instead of standing in squares.
## Returns whether it found one.
static func blend_in(m: MapData, g: String) -> bool:
	if not m.has_relief() or g == "." or g == MapData.POOL or g == "b" or MapData.CONVEYORS.has(g) \
			or g == MapData.CRUMBLE or g == MapData.BOUNCE or g == MapData.MOLTEN:
		return false
	var l := layers(m)
	if l.contains(g):
		return true
	for i in [1, 2]:
		var was := l[i]
		var used := false
		if was != " ":
			for z in m.depth:
				if m.ground[z].contains(was):
					used = true
					break
		if not used:
			set_layer(m, i, g)
			return true
	return false
