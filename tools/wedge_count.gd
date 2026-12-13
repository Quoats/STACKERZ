extends Node

## Counts V-shaped wedge steps in the island maps' ground: two neighbouring land cells whose shared edge meets at
## one end and not the other (or crosses over), so the side strip between them is a triangle, not a flat step.
## Run: godot --headless --path . res://tools/wedge_count.tscn   (-- --list: print where each one is)
## Each map's count is split by what the cell pair holds: a node's cell, a ramp, a ledge ("x"), or two plain cells.

const EPS := 0.01


func _ready() -> void:
	var total := 0
	for f in DirAccess.get_files_at("res://maps"):
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://maps/" + f))
		if not d is Dictionary:
			continue
		var m := MapData.from_dict(d, "res://maps/" + f)
		m.refresh_shape()
		var r := count(m, "--list" in OS.get_cmdline_user_args())
		total += int(r.total)
		print("%-24s wedges %4d   (node %d, ramp %d, ledge %d, plain %d)" % [f, r.total, r.node, r.ramp, r.ledge, r.plain])
	print("TOTAL wedges %d" % total)
	get_tree().quit()


## {total, node, ramp, ledge, plain}: the wedge edges on `m` (each shared edge counted once).
static func count(m: MapData, list := false) -> Dictionary:
	var r := {total = 0, node = 0, ramp = 0, ledge = 0, plain = 0}
	var nodes := {}
	for n in m.nodes:
		nodes[m.node_cell(n)] = true
	for z in m.depth:
		for x in m.width:
			if not m.has_land(x, z):
				continue
			var k := m.corners(x, z)
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var o := Vector2i(x, z) + dir
				if not m.has_land(o.x, o.y):
					continue
				var nk := m.corners(o.x, o.y)
				var da: float
				var db: float
				if dir.x == 1:  # this cell's east edge (NE, SE) against the neighbour's west edge (NW, SW)
					da = k[1] - nk[0]
					db = k[2] - nk[3]
				else:  # this cell's south edge (SW, SE) against the neighbour's north edge (NW, NE)
					da = k[3] - nk[0]
					db = k[2] - nk[1]
				if not wedge(da, db):
					continue
				r.total += 1
				if list:
					print("  %s|%s  h %d|%d  shape %s|%s  %s | %s" % [Vector2i(x, z), o, m.height_at(x, z), m.height_at(o.x, o.y),
						m.shape_at(x, z), m.shape_at(o.x, o.y), k, nk])
				var cells := [Vector2i(x, z), o]
				var kinds := cells.map(func(c: Vector2i) -> String: return "node" if nodes.has(c) else m.shape_at(c.x, c.y))
				if "node" in kinds:
					r.node += 1
				elif MapData.SHAPE_RAMP in kinds:
					r.ramp += 1
				elif MapData.SHAPE_SHARP in kinds:
					r.ledge += 1
				else:
					r.plain += 1
	return r


## One end meets and the other doesn't, or the edge crosses over (one side higher at one end, lower at the other).
static func wedge(da: float, db: float) -> bool:
	var ma := absf(da) > EPS
	var mb := absf(db) > EPS
	return ma != mb or (ma and mb and signf(da) != signf(db))
