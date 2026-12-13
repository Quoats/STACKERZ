class_name CageBreak extends Node3D
## A pet's cage broken open (MapProps, presentation only): the cage's own pieces - bars, rings, the dome, the lock -
## burst outward and up, tumbling, then shrink away as they fall. The pet's show is CrownGet.start_pet_3d.

const TIME := 0.95
const GRAVITY := 11.0

var _bits: Array = []  # [MeshInstance3D, velocity, spin axis, spin speed, its own basis]
var _t := 0.0


## Takes `model`'s meshes (it's hidden from now on: the cage is gone) and throws them apart under `parent`.
static func burst(model: Node3D, parent: Node) -> void:
	if model == null or parent == null or not model.is_inside_tree():
		return
	var cb := CageBreak.new()
	cb.name = "CageBreak"
	parent.add_child(cb)
	cb.top_level = true
	cb.global_transform = Transform3D.IDENTITY
	var centre := model.global_position + Vector3(0, 0.35, 0)
	var i := 0
	for mi: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := mi as MeshInstance3D
		var g := piece.global_transform
		piece.get_parent().remove_child(piece)
		cb.add_child(piece)
		piece.global_transform = g
		var out := g.origin - centre
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3(cos(i * 2.4), 0.0, sin(i * 2.4))
		var up := 2.4 + 0.6 * float(i % 4) + maxf(g.origin.y - centre.y, 0.0) * 2.0  # (the dome and handle fly highest)
		var v := out * (1.6 + 0.5 * float(i % 3)) + Vector3.UP * up
		var axis := Vector3(cos(i * 1.7), 0.6, sin(i * 1.3)).normalized()
		cb._bits.append([piece, v, axis, 5.0 + float(i % 5) * 2.0, g.basis])
		i += 1


func _process(delta: float) -> void:
	_t += delta
	var shrink := 1.0 - smoothstep(0.45, TIME, _t)
	for b: Array in _bits:
		var piece: MeshInstance3D = b[0]
		if not is_instance_valid(piece):
			continue
		var v: Vector3 = b[1]
		v.y -= GRAVITY * delta
		b[1] = v
		var at := piece.global_position + v * delta
		var turn := Basis(b[2] as Vector3, float(b[3]) * _t)
		piece.global_transform = Transform3D(turn * (b[4] as Basis).scaled(Vector3.ONE * maxf(shrink, 0.01)), at)
	if _t >= TIME:
		queue_free()
