extends Node

## World map test: walking, jumping, head bounces, ? blocks, water respawn,
## and the map -> level -> map round trip.
## Run: godot --headless --path . res://tests/map_test.tscn

const J := InputFrame.JUMP
const WORLD_MAP := preload("res://scripts/map/world_map.gd")
const WedgeCount := preload("res://tools/wedge_count.gd")
var failed := 0
var cur: Dictionary = {}
var map_node


## The islands' pieces made ahead of time (IslandBake): read back, they're what building them live gives, to the bit -
## the ground players stand on is one of them, and a phone and a PC in the same game may each have got theirs differently.
func _bake_tests() -> void:
	var tool: GDScript = load("res://tools/bake_islands.gd")
	var was := [IslandBake.dir, IslandBake.on]
	IslandBake.dir = "user://bake_test"
	var fresh := func(p: String) -> MapData:
		MapBuilder._whole.clear()
		MapShores._made.clear()
		MapShores._banks.clear()
		IslandBake._asked.clear()
		var m := MapData.load_file(p)
		m.ensure_ground()
		return m
	for id: String in ["world_1", "wild_west"]:
		var path := "res://maps/%s.json" % id
		var parts := func(m: MapData) -> Array:
			var made := MapBuilder.terrain(m, true, Rect2i(), true, MapBuilder.SHORES)
			var shore := MapShores.build(m, MapBuilder._chunk_sea[2])
			var land := MapBuilder.land_regions(made)
			var out: Array = [(made.body.get_child(0) as CollisionShape3D).shape.get_faces(), m._kstore, m._vval, MapShores.banks(m),
				shore.mesh.surface_get_arrays(0)]
			for r: MeshInstance3D in land.get_children():
				for i in r.mesh.get_surface_count():
					out.append([r.name, r.mesh.surface_get_arrays(i), r.mesh.surface_get_material(i) is ShaderMaterial])
			for n: Node in [land, made.body, shore]:
				n.free()
			return out
		IslandBake.on = false
		var live: Array = parts.call(fresh.call(path))
		fresh.call(path)
		tool.call(&"_island", id)
		var m: MapData = fresh.call(path)
		m.refresh_shape()
		IslandBake.on = true
		var found := IslandBake.ground(m, MapBuilder.whole_key_of(m, [true, MapBuilder.SHORES]))
		IslandBake._asked.clear()
		m = fresh.call(path)
		var read: Array = parts.call(m)
		var plain: MapData = fresh.call(path)
		var job := MapScreen._new_job(plain)
		MapScreen._job_rows(job, 1 << 62)
		check(m.ready_made.get("picture") == (job.img as Image).get_data() and plain.ready_made.is_empty()
			and m.ready_made.get("field") == MapBuilder.blend_bytes(plain, MapBuilder.blend_layers(plain)), "...its picture and its grounds' blend too")
		check(_same_free_cells(plain), "...and its landmarks go on the free cells a plain search finds, in the same order")
		check(found and read == live, "%s's ground, collision and shores made ahead are what's built live" % id)
		m.keep_shape()
		var kept: Array = []
		for z in m.depth:
			for x in m.width:
				kept.append(m.corners(x, z))
		var held := not m._kstore.is_empty()
		m.refresh_shape()
		var anew: Array = []
		for z in m.depth:
			for x in m.width:
				anew.append(m.corners(x, z))
		check(held and var_to_bytes(kept) == var_to_bytes(anew), "...and the corners its collision keeps are what working them out again gives")
		m.nodes.append({"type": "house", "x": 3, "z": 3})
		m.keep_shape()
		check(m._sharp.has(m.node_cell(m.nodes[-1])), "...a place put on it since: worked out again")
		m = fresh.call(path)
		m.heights[m.heights.size() / 2][m.width / 2] += 1
		check(not IslandBake.ground(m, MapBuilder.whole_key_of(m, [true, MapBuilder.SHORES])), "...and an island changed since is built live")
	var sky := "res://maps/world_1.json"
	IslandBake.write("pictures", tool.call(&"pictures_of", [sky]))
	IslandBake._asked.clear()
	var seen := MapData.load_file(sky)
	var drawn_live := MapScreen._new_job(seen)
	MapScreen._job_rows(drawn_live, 1 << 62)
	var ready_pic := IslandBake.picture(seen)
	seen.heights[seen.heights.size() / 2][seen.width / 2] += 1
	check(not ready_pic.is_empty() and ready_pic == (drawn_live.img as Image).get_data() and IslandBake.picture(seen).is_empty(),
		"the full map's picture of an island made ahead is the one drawn live, and an island changed since is drawn again")
	IslandBake._pictures = {}
	var shapes := {}
	FlowerModels.clear_cache()
	EntranceModels.clear_cache()
	var d: Dictionary = tool.call(&"props_of", PackedStringArray(["world_1.json"]))
	for k: Vector3i in FlowerModels._cache:
		shapes[k] = (FlowerModels._cache[k] as ArrayMesh).surface_get_arrays(0)
	for k: String in EntranceModels._cache:
		shapes[k] = [(EntranceModels._cache[k][0] as ArrayMesh).surface_get_arrays(0), (EntranceModels._cache[k][1] as ArrayMesh).surface_get_arrays(0), EntranceModels._cache[k][2]]
	IslandBake.write("props", d)
	FlowerModels.clear_cache()
	EntranceModels.clear_cache()
	IslandBake._asked.clear()
	IslandBake.props()
	var same := shapes.size() > 100 and not EntranceModels.ready.is_empty() and FlowerModels._cache.is_empty()
	var state_of := func(k: String) -> Array:
		var w := k.split("|")
		EntranceModels.instance(w[0], w[1] == "1", w[2] == "1", int(w[3])).free()
		return EntranceModels._cache[k]
	for k: Variant in shapes:
		if k is Vector3i:
			same = same and FlowerModels.ready_colours.has(k) and [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX].all(func(slot: int) -> bool:
				return MapBuilder._read_arrays(FlowerModels.mesh_of(k), 0)[slot] == shapes[k][slot])
			var drawn: Array = FlowerModels.mesh_of(k).surface_get_arrays(0)
			same = same and drawn[Mesh.ARRAY_VERTEX] == shapes[k][Mesh.ARRAY_VERTEX] and drawn[Mesh.ARRAY_COLOR] == shapes[k][Mesh.ARRAY_COLOR] \
				and drawn[Mesh.ARRAY_INDEX] == shapes[k][Mesh.ARRAY_INDEX]
			for i in (drawn[Mesh.ARRAY_NORMAL] as PackedVector3Array).size():  # (packed a second time: the same but for the last digit)
				same = same and drawn[Mesh.ARRAY_NORMAL][i].dot(shapes[k][Mesh.ARRAY_NORMAL][i]) > 0.9999
		else:
			var e: Array = state_of.call(k) if EntranceModels.ready.has(k) else []
			same = same and e.size() == 3 and (e[0] as ArrayMesh).surface_get_arrays(0) == shapes[k][0] and (e[1] as ArrayMesh).surface_get_arrays(0) == shapes[k][1] and e[2] == shapes[k][2]
	check(same, "%d flowers and doorways made ahead are what's built live" % shapes.size())
	for f in DirAccess.get_files_at(IslandBake.dir):
		DirAccess.remove_absolute(IslandBake.dir + "/" + f)
	IslandBake.dir = was[0]
	IslandBake.on = was[1]
	IslandBake._asked.clear()


## MapFaith._free_cells against looking at every cell round each one.
func _same_free_cells(m: MapData) -> bool:
	var used := {}
	for p: Dictionary in m.props + m.entity_props() + m.nodes + m.entities:
		used[m.node_cell(p)] = true
	var hill := MapBuilder.hilltop(m)
	var want: Array = []
	for z in range(2, m.depth - 2):
		for x in range(2, m.width - 2):
			var free := absi(x - hill.x) > 3 or absi(z - hill.y) > 3
			for i in 25:
				var c := Vector2i(x + i % 5 - 2, z + i / 5 - 2)
				free = free and m.has_land(c.x, c.y) and not used.has(c)
			var k := Array(m.corners(x, z))
			if free and k.max() - k.min() <= 0.4:
				want.append([hash("%s|%d|%d" % [m.path, x, z]), z, x])
	want.sort()
	var faith := MapFaith.new(self, m)
	var got := faith._free_cells()
	faith.free()
	return want.size() > 5 and Array(got) == want.map(func(a: Array) -> Vector2i: return Vector2i(a[2], a[1]))


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failed += 1


func _provider(slot: int, _t: int) -> Vector3:
	return cur.get(slot, Vector3.ZERO)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	if name != "MapTestRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "MapTestRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.settings["experimental"] = true  # (the Day and Night, Light and Dark update's own checks too)
	MiniPause.big_only = true  # (the little menus have their own tests)
	Session.skip_intros = true
	Session.stats.clear()
	Session.map_taken.clear()
	Session.next_powers.clear()
	Session.map_powers = {0: ["jump"]}
	# (World 1's small hand-made layout, flat and fixed: the moves and enemies below are measured on its ground. The
	# open islands' relief has its own checks - _relief_tests - and the shipped islands are walked further down.)
	Session.map_path = "res://tools/island_sources/world_1.json"
	Session.map_return = {}
	Session.parade = {0: [2, 4]}  # P1 has two rescued sprouts following
	Session.roster.clear()
	for i in 2:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	WORLD_MAP.head_rides = false  # (the checks below put players down on top of each other; the head ones turn it on)
	await ticks(30)
	var p0: MapPlayer = map_node.players[0]
	check(p0.grounded(), "players stand on the map")
	await _hint_tests()
	await _moveset_tests(p0)
	await _new_moves_tests(p0)
	await _wall_tests(p0)
	await _stacking_tests(p0, map_node.players[1])
	await _enemy_tests()
	await _twin_tests()
	await _ai_tests()
	await _boss_model_tests()
	await _collision_tests()
	await _prop_model_tests()
	await _mount_tests()
	await _slope_tests()
	await _mount_anim_tests()
	await _chest_model_tests()
	await _bubble_tests()
	await _full_map_tests()
	await _live_setting_tests()
	await _thing_tests()
	await _coin_kinds_tests()
	await _swim_tests()
	_underwater_tests()
	await _course_ground_tests()
	_region_split_tests()
	_bake_tests()
	await _ladder_tests()

	map_node.players[1].global_position += Vector3(0, 0, 3.0)  # out of the way
	p0.global_position.y += 3.5
	p0.velocity = Vector3.ZERO
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.POUND)
	await ticks(2)
	check(p0.pound != MapPlayer.Pound.NONE, "ground pound starts while airborne")
	cur[0] = Vector3.ZERO
	await ticks(45)
	check(p0.pound == MapPlayer.Pound.NONE and p0.grounded(), "ground pound dives and finishes on landing")
	await ticks(10)
	var start := p0.global_position
	cur[0] = Vector3(1, 0, 0)
	await ticks(40)
	cur[0] = Vector3.ZERO
	check(p0.global_position.x > start.x + 2.0, "walking moves the player (%.1f units)" % (p0.global_position.x - start.x))
	await ticks(30)
	var pals: Array = map_node.find_child("MapFollowers", false, false).get_children()
	check(pals.size() == 2 and pals.all(func(s: Node3D) -> bool:
		return s.global_position.x < p0.global_position.x and s.global_position.distance_to(p0.global_position) < 3.0),
		"rescued sprouts follow their rescuer on the map")

	var y0 := p0.global_position.y
	cur[0] = Vector3(0, 0, J)
	var top := y0
	for i in 40:
		await ticks(1)
		top = maxf(top, p0.global_position.y)
	cur[0] = Vector3.ZERO
	await ticks(30)
	check(top - y0 > 1.0, "jumping goes up (%.2f units)" % (top - y0))

	# landing on a friend's head: you ride on it, as in a level; a near miss is pulled in; holding Jump bounces
	var p1: MapPlayer = map_node.players[1]
	WORLD_MAP.head_rides = true
	for off: Vector3 in [Vector3.ZERO, Vector3(0.9, 0, 0.3)]:
		p1.global_position = p0.global_position + Vector3(0, 3.0, 0) + off
		p1.velocity = Vector3.ZERO
		for i in 60:
			await ticks(1)
			if p1.carrier != null:
				break
		check(p1.carrier == p0 and p0.carried == p1,
			"landing %s a friend's head puts you up on it (%s)" % ["on" if off == Vector3.ZERO else "just off", str(p1.carrier)])
		MapStacking.detach(p1, Vector3.ZERO)
		p1.global_position = p0.global_position + Vector3(2.5, 0, 0)
		await ticks(30)
	p1.global_position = p0.global_position + Vector3(0, 3.0, 0)
	p1.velocity = Vector3.ZERO
	cur[1] = Vector3(0, 0, J)
	var bounced := false
	for i in 60:
		await ticks(1)
		bounced = bounced or (p1.bounce_t > 0.0)
	cur[1] = Vector3.ZERO
	check(bounced and p1.carrier == null, "holding Jump, landing on a friend's head bounces you off instead")
	await ticks(60)
	if p1.carrier != null:
		MapStacking.detach(p1, Vector3.ZERO)
	WORLD_MAP.head_rides = false
	await _park(p1, p0.global_position)

	var blk: Dictionary = map_node._blocks[1]
	var bnode: MeshInstance3D = blk.node
	p0.global_position = Vector3(bnode.position.x, blk.base_y - 2.0 + 0.6, bnode.position.z)
	p0.velocity = Vector3.ZERO
	await ticks(15)
	cur[0] = Vector3(0, 0, J)
	for i in 40:
		await ticks(1)
		if blk.used:
			break
	cur[0] = Vector3.ZERO
	var popped: bool = map_node._coins.filter(func(c: Dictionary) -> bool: return c.has("pop")).size() == 1
	check(blk.used and popped and not Session.next_powers.has(0), "hitting a ? block pops a power-up out of it (not straight into your pocket)")
	await _grab_popped(p0)
	check(Session.next_powers.has(0), "...and picking it up stores it for the next level")
	# one the map's maker filled gives exactly that
	var keep_powers: Dictionary = Session.map_powers.duplicate(true)
	var keep_next: Dictionary = Session.next_powers.duplicate(true)
	var blk2: Dictionary = map_node._blocks[0]
	var bnode2: MeshInstance3D = blk2.node
	blk2.used = false
	blk2["power"] = "claws"
	Session.map_taken.erase(blk2.key)
	var had: Array = Session.map_powers_for(0).duplicate()
	p0.global_position = Vector3(bnode2.position.x, blk2.base_y - 2.0 + 0.6, bnode2.position.z)
	p0.velocity = Vector3.ZERO
	await ticks(15)
	cur[0] = Vector3(0, 0, J)
	for i in 40:
		await ticks(1)
		if blk2.used:
			break
	cur[0] = Vector3.ZERO
	await _grab_popped(p0)
	check(blk2.used and Session.map_powers_for(0).has("claws") and not had.has("claws"), "a map ? block filled with Climbing Claws gives them")
	Session.map_powers = keep_powers
	Session.next_powers = keep_next
	p0.set_powers(Session.map_powers_for(0))

	p0.global_position = Vector3(1.0, 2.0, 1.0)  # over the sea
	p0.velocity = Vector3.ZERO
	await ticks(90)
	check(p0.global_position.y > -1.0 and p0.grounded(), "falling in the water puts you back on land")

	var n: Dictionary = map_node.map.node("1-1")
	p0.global_position = map_node.map.cell_top(map_node.map.node_cell(n)) + Vector3(0, 1.2, 0)
	p0.velocity = Vector3.ZERO
	await ticks(30)
	check(map_node._card_for.begins_with("1-1#"), "standing on 1-1 shows its card")
	cur[0] = Vector3(0, 0, InputFrame.GRAB)  # RB: that's fast travel's button here, not "play"
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(10)
	check(get_tree().current_scene == map_node and not map_node._leaving, "RB on a level doesn't enter it (RB is fast travel)")
	check(map_node.grab_enters(WiimoteBridge.BASE) and map_node.grab_enters(InputHub.KB_A) and not map_node.grab_enters(0),
		"a Wii Remote's grab (D-pad down) enters a level, like a keyboard's")
	cur[0] = Vector3(0, 0, InputFrame.POUND)  # RT (a keyboard F sends it too on the map)
	await ticks(2)
	cur[0] = Vector3.ZERO
	for i in 120 + int((map_node.DOOR_TIME + 2.5) * 60.0):  # (in through its door first: WorldMap._tick_door)
		await get_tree().process_frame
		if get_tree().current_scene is World:
			break
	var world := get_tree().current_scene as World
	check(world != null and world.level_key == "res://levels/w1_1.json", "JUMP on 1-1 starts Meadow March")
	if world == null:
		_done()
		return
	await ticks(5)
	check(world.players[0].power != "", "the ? block's power-up carried into the level")
	var powers_at_clear: Array[String] = world.players[0].powers.duplicate()
	if world.players[0].star_t > 0.0:
		powers_at_clear.append("star")
	world._show_results()
	world._results_t = 0.01
	for i in 120:
		await get_tree().process_frame
		if get_tree().current_scene != null and get_tree().current_scene.has_method("_node_under"):
			break
	map_node = get_tree().current_scene
	var back: bool = map_node != null and map_node.has_method("_node_under")
	check(back, "clearing the level returns to the map")
	if back:
		await ticks(10)
		var pos: Vector3 = map_node.players[0].global_position
		var c: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node("1-1")))
		check(Vector2(pos.x - c.x, pos.z - c.z).length() < 4.0, "players come back at 1-1")
		var card: Hud.Chip = map_node.hud._chips_by_slot[0]
		check(map_node.players[0].powers == powers_at_clear and card._power.visible,
			"the cleared level's power-ups persist on the map and in its HUD")
		check(map_node.map.is_unlocked(map_node.map.node("1-2")), "clearing 1-1 unlocks 1-2")
	if back:
		await _qol_tests()
		await _drop_in_tests()
		await _economy_tests()
		await _bot_signal_tests()
		await _opening_tests()
		await _unlock_tests()
		await _voice_tests()
		await _bridge_tests()
		await _dais_tests()
		await _island_seed_tests()
		await _faith_tests()
		await _cave_tests()
		_swap_fade_tests()
		await _water_tests()
		await _carry_tests()
		await _mushroom_tests()
		await _wet_stack_tests()
	_done()


## The map players use the shared bindings for the full platforming movement set.
func _moveset_tests(p: MapPlayer) -> void:
	var needed := ["idle", "walk", "run", "jump", "double_jump", "triple_jump", "fall", "land", "land_hard", "crouch",
		"crawl", "slide", "roll", "recover", "pickup", "carry", "ride", "throw", "spin", "pound_windup", "pound_drop", "skid"]
	check(MapPlayer.DIR_NAMES.size() == 16 and MapPlayer.DIR_NAMES.all(func(d: String) -> bool:
		return needed.all(func(a: String) -> bool: return p.sprite.sprite_frames.has_animation(a + "_" + d))),
		"each move (skid too) has generated animation frames in all 16 directions")
	check(is_equal_approx(MapPlayer.RUN / MapPlayer.WALK, Tuning.RUN_SPEED / Tuning.WALK_SPEED)
		and is_equal_approx(2.0 * MapPlayer.JUMP / MapPlayer.GRAVITY, 2.0 * Tuning.JUMP_VELOCITY / -Tuning.GRAVITY)
		and MapPlayer.BUFFER == Tuning.JUMP_BUFFER and MapPlayer.CHAIN_WINDOW == Tuning.CHAIN_WINDOW
		and MapPlayer.SPIN_TIME == Tuning.SPIN_TIME,
		"map movement is the levels' scaled to the map: same walk/run ratio, airtime and timings")
	var spot: Dictionary = map_node.map.node("start")
	await _park(map_node.players[1], map_node.map.cell_top(map_node.map.node_cell(spot)))  # (P1 jumps about at the Start)
	p.global_position = map_node.map.cell_top(map_node.map.node_cell(spot)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(30)
	cur[0] = Vector3(-1, 0, InputFrame.RUN)
	await ticks(1)
	p._process(0.0)
	var skidded := String(p.sprite.animation).begins_with("skid_")
	cur[0] = Vector3.ZERO
	await ticks(30)
	check(skidded, "reversing at a run skids, like in the levels")

	var start: Dictionary = map_node.map.node("start")
	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(2)
	check(p.mode == MapPlayer.Mode.CROUCH and (p.shape.shape as CapsuleShape3D).height < MapPlayer.BODY_HEIGHT,
		"crouch lowers the player hitbox")
	cur[0] = Vector3(0.7, 0, InputFrame.CROUCH)
	await ticks(12)
	check(p.mode == MapPlayer.Mode.CRAWL and Vector2(p.velocity.x, p.velocity.z).length() <= MapPlayer.CRAWL_SPEED + 0.2,
		"crouch plus movement crawls")

	cur[0] = Vector3(0, 0, 0)
	await ticks(5)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(35)
	check(Vector2(p.velocity.x, p.velocity.z).length() > MapPlayer.RUN - 0.5,
		"run reaches the bound run speed (%.2f, floor=%s, mode=%s, pos=%s, input=%s/%d, paused=%s, menu=%s, leaving=%s)"
		% [Vector2(p.velocity.x, p.velocity.z).length(), p.grounded(), MapPlayer.Mode.keys()[p.mode],
			p.global_position, Vector2(p.input.move_x, p.input.move_y), p.input.held,
			map_node._paused, map_node._menu != null, map_node._leaving])
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.CROUCH)
	await ticks(2)
	check(p.mode == MapPlayer.Mode.ROLL, "run plus crouch commits to a roll (%s, speed=%.2f)"
		% [MapPlayer.Mode.keys()[p.mode], Vector2(p.velocity.x, p.velocity.z).length()])
	cur[0] = Vector3.ZERO
	await ticks(65)
	check(p.mode == MapPlayer.Mode.NORMAL, "roll recovers back to normal movement")
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(6)
	cur[0] = Vector3(0.8, 0, InputFrame.CROUCH | InputFrame.RUN)
	await ticks(150)
	check(p.mode == MapPlayer.Mode.ROLL, "sprint + crouch + a direction keeps rolling, not a slow crawl (%s)" % MapPlayer.Mode.keys()[p.mode])
	cur[0] = Vector3.ZERO
	await ticks(65)
	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	# A Wii Remote's C + B (RT on a pad): sprint + duck slides, then crawls. It used to stick in the slide's pose, creeping.
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(40)
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.DOWN)
	await ticks(6)
	check(p.mode == MapPlayer.Mode.SLIDE, "sprint + duck slides (%s)" % MapPlayer.Mode.keys()[p.mode])
	await ticks(150)
	check(p.mode == MapPlayer.Mode.CRAWL and Vector2(p.velocity.x, p.velocity.z).length() <= MapPlayer.CRAWL_SPEED + 0.2,
		"...and the slide ends in a crawl instead of sticking (%s, speed=%.2f)" % [MapPlayer.Mode.keys()[p.mode], Vector2(p.velocity.x, p.velocity.z).length()])
	cur[0] = Vector3.ZERO
	await ticks(65)

	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(30)
	cur[0] = Vector3(0, 0, InputFrame.RUN | InputFrame.DOWN)
	await ticks(2)
	check(p.mode == MapPlayer.Mode.SLIDE, "running into crouch starts a slide (%s, speed=%.2f, floor=%s)"
		% [MapPlayer.Mode.keys()[p.mode], Vector2(p.velocity.x, p.velocity.z).length(), p.grounded()])
	cur[0] = Vector3.ZERO
	await ticks(5)
	check(p.mode == MapPlayer.Mode.SLIDE and Vector2(p.velocity.x, p.velocity.z).length() > MapPlayer.SLIDE_ENTRY_SPEED,
		"slide momentum persists after releasing the controls (%s, speed=%.2f, floor=%s)"
		% [MapPlayer.Mode.keys()[p.mode], Vector2(p.velocity.x, p.velocity.z).length(), p.grounded()])
	await ticks(60)
	check(p.mode == MapPlayer.Mode.NORMAL, "a slide naturally recovers")

	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(20)
	for chain in range(1, 4):
		cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.JUMP)
		await ticks(1)
		check(p.jump_chain == chain, "consecutive running jumps build a triple-jump chain (%d)" % chain)
		if chain == 3:
			check(p.jumps_used == 2, "the triple jump uses the air jump slot")
			await get_tree().process_frame
			check(p.sprite.animation == &"triple_jump_E", "the triple jump gets its own directional animation")
		cur[0] = Vector3(1, 0, InputFrame.RUN)
		var landed := false
		for i in 150:  # (the islands' sprint is faster: the third jump carries further)
			await ticks(1)
			if p.grounded():
				landed = true
				break
		check(landed, "triple-jump chain %d lands before the next jump" % chain)
	cur[0] = Vector3.ZERO
	await ticks(90)

	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	cur[0] = Vector3.ZERO
	await ticks(2)
	check(p.jumps_used == 1 and p.velocity.y > 0.0, "ground jump launches")
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	check(p.jumps_used == 2 and p.velocity.y > 0.0, "jump again in the air performs a double jump")
	cur[0] = Vector3.ZERO
	await ticks(100)

	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(20)
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.SPIN)
	await ticks(1)
	check(p.spin_t > 0.0 and p.velocity.y > 0.0, "spin triggers its bound move while moving")
	cur[0] = Vector3.ZERO
	await ticks(60)

	p.global_position = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, 1.0, 0)
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	cur[0] = Vector3.ZERO
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(1)
	check(p.air_roll, "crouch in the air starts the air roll")
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	check(not p.air_roll and p.jumps_used == 2 and p.velocity.y > 0.0, "jumping out of an air roll performs an air dodge")
	cur[0] = Vector3.ZERO
	await ticks(100)


func _stacking_tests(base: MapPlayer, rider: MapPlayer) -> void:
	var start: Dictionary = map_node.map.node("start")
	var ground: Vector3 = map_node.map.cell_top(map_node.map.node_cell(start))
	base.global_position = ground + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	rider.global_position = base.global_position + Vector3(0.8, 0.0, 0.0)
	base.velocity = Vector3.ZERO
	rider.velocity = Vector3.ZERO
	base.face_dir = Vector3(1, 0, 0)
	await ticks(8)

	cur[base.slot] = Vector3(1, 0, InputFrame.GRAB | InputFrame.NEXT)
	await ticks(1)
	cur[base.slot] = Vector3.ZERO
	await ticks(1)
	check(base.carried == rider and rider.carrier == base and rider.shape.disabled
		and rider.climb_t > 0.0 and rider.global_position.y - base.global_position.y < MapStacking.HEAD_OFFSET,
		"grab starts a visible climb onto the stack")
	check(base.tag.text == "P1 + P2" and not base.tag.visible and not rider.tag.visible
		and base.stack_names.size() == 3
		and base.stack_names[0].color == Session.look_color(base.color)
		and base.stack_names[1].color == Color.BLACK
		and base.stack_names[1].outline == Color.WHITE
		and base.stack_names[1].outline_size == 4
		and base.stack_names[2].color == Session.look_color(rider.color)
		and base.tag.position.y > 1.8,
		"a stack shows ordered, player-colored names with a neutral outlined plus")
	check(MapStacking.power_factor(base) > 1.0 and is_equal_approx(MapStacking.power_factor(base), StackSync.jump_power(base))
		and base.speed_mult() > rider.speed_mult(),
		"STACKERZ: a rider makes the stack stronger (jump and speed), as in 2D")
	await get_tree().process_frame
	check(String(base.sprite.animation).begins_with("pickup_")
		and String(rider.sprite.animation).begins_with("pickup_"),
		"both players animate the pickup")
	await ticks(15)
	check(is_equal_approx(rider.global_position.y - base.global_position.y, MapStacking.HEAD_OFFSET),
		"the climber reaches the top of the stack")
	check(is_equal_approx(MapStacking.HEAD_OFFSET,
		MapPlayer.PX * MapPlayer.STRETCH * MapPlayer.STACK_HEAD_ROW)
		and is_equal_approx(MapPlayer.STACK_HEAD_ROW, MapPlayer.FEET_ROW - 28.0)
		and MapStacking.HEAD_OFFSET < MapPlayer.PX * MapPlayer.STRETCH * MapPlayer.FEET_ROW,
		"the carried player sits into the carrier's head with legs hanging lower")
	base.face_dir = Vector3(1, 0, 0)
	MapStacking.sync(map_node.players)
	await get_tree().process_frame
	var rider_turns_with_base := rider.face_dir == base.face_dir \
		and String(rider.sprite.animation).ends_with("_E")
	await get_tree().process_frame
	var faces_away_depth := base.sprite.position.z > rider.sprite.position.z
	base.face_dir = Vector3(0, 0, 1)
	MapStacking.sync(map_node.players)
	await get_tree().process_frame
	check(faces_away_depth and base.sprite.position.z > rider.sprite.position.z,
		"the carrier stays in front of the rider regardless of facing direction")
	check(rider_turns_with_base and rider.face_dir == base.face_dir
		and String(rider.sprite.animation).ends_with("_S"),
		"the riding player turns in sync with the bottom player's direction")
	await get_tree().process_frame
	check(String(base.sprite.animation).begins_with("idle_")
		and String(rider.sprite.animation).begins_with("idle_"),
		"the carrier and rider settle into their directional idle poses")
	base.velocity = Vector3(MapPlayer.RUN, 0.0, 0.0)
	MapStacking.sync(map_node.players)
	await get_tree().process_frame
	check(String(base.sprite.animation).begins_with("run_")
		and String(rider.sprite.animation).begins_with("run_"),
		"the carrier and rider use the same directional run cycle")
	base.velocity = Vector3.ZERO
	MapStacking.sync(map_node.players)
	await get_tree().process_frame
	check(String(base.sprite.animation).begins_with("idle_")
		and String(rider.sprite.animation).begins_with("idle_"),
		"the stack returns to its directional idle poses when it stops")
	cur[base.slot] = Vector3(1, 0, 0)
	await ticks(8)
	cur[base.slot] = Vector3.ZERO
	check(base.global_position.x > ground.x + 0.05
		and is_equal_approx(rider.global_position.x, base.global_position.x)
		and is_equal_approx(rider.global_position.y - base.global_position.y, MapStacking.HEAD_OFFSET),
		"the carried player follows the stack base as it moves")

	var path: PackedVector3Array = map_node.throw_hints.trajectory_for(base)
	var has_arch := false
	for point in path:
		if point.y > rider.global_position.y + 0.1:
			has_arch = true
			break
	check(path.size() > 2 and has_arch,
		"throw preview produces a visible ballistic arc")
	map_node.throw_hints._refresh()
	var visible_dots := 0
	for dot: MeshInstance3D in map_node.throw_hints._dot_groups[base.slot]:
		visible_dots += int(dot.visible)
	check(visible_dots == MapThrowHints.DOT_COUNT
		and map_node.throw_hints._rings[base.slot].visible,
		"the map renders the trajectory dots and landing marker")
	var dot0: MeshInstance3D = map_node.throw_hints._dot_groups[base.slot][0]
	var both := StackSync.colours(base)
	check(both.size() == 2 and StackSync.blend(both, 0.0) == both[0] and StackSync.blend(both, 1.0) == both[1]
		and dot0.material_override == map_node.throw_hints._stack_dots[base.slot][0] and dot0.get_child_count() == 1,
		"a stack's arc is in both its colours, outlined in black")
	check(map_node.throw_hints._shown.size() == 1, "...and there's one arc for the stack")
	var normal_throw := MapStacking.throw_velocity(base, rider, map_node.players)
	check(normal_throw.x > 0.0 and normal_throw.y > 0.0
		and is_equal_approx(normal_throw.x - MapStacking.momentum(base).x, MapStacking.THROW_SPEED)
		and is_equal_approx(normal_throw.y - MapStacking.momentum(base).y, MapStacking.THROW_LIFT)
		and MapStacking.THROW_SPEED <= MapPlayer.RUN * 1.6
		and MapStacking.THROW_LIFT < MapPlayer.RUN * 1.75 * MapStacking.LIFT_K,
		"ordinary throws use a shorter forward launch")
	base.input = InputFrame.make(0, 0.0, -1.0, 0)
	var keep_v := base.velocity
	base.velocity = Vector3.ZERO  # (standing: no momentum in it)
	var high_throw := MapStacking.throw_velocity(base, rider, map_node.players)
	check(high_throw.y > normal_throw.y
		and Vector2(high_throw.x, high_throw.z).length() <= MapPlayer.RUN * 0.3 + 0.01,
		"holding up produces a higher arc with less forward travel")
	base.input = InputFrame.empty()
	var mark := _foe("walker", rider.global_position + base.face_dir * 4.0 + Vector3.DOWN * 1.2)
	mark.speed = 0.0
	map_node.weapons.lock.clear()
	check(MapStacking.lock_of(base).get("foe") == mark, "a throw off your head locks on to an enemy ahead")
	var near := INF
	for point in map_node.throw_hints.trajectory_for(base):
		near = minf(near, point.distance_to(mark.at + Vector3.UP * mark.tall * 0.5))
	check(near < 0.9, "...its path comes down on them (%.2f off)" % near)
	rider.powers.append("blaster")
	check(map_node.weapons.aim_point(rider).is_empty(), "...and nobody on a stack has a crosshair for a shot they can't fire")
	rider.powers.erase("blaster")
	map_node.enemies.foes.erase(mark)
	mark.node.queue_free()
	check(MapStacking.lock_of(base).is_empty(), "...nobody there: no lock")
	var third := MapPlayer.new()
	map_node.add_child(third)
	third.setup(98, 0)
	third.slot = 98
	check(base.stack_names.size() == 3, "two up: their names over the bottom one")
	check(base.stack_names[0].text == Session.tag_of(base.slot) and base.stack_names[2].text == Session.tag_of(rider.slot),
		"...their own names, as on their cards (Bot 3, not P4)")
	var spot := base.global_position
	MapStacking.attach(base, third)
	check(third.stack_names.size() == 5 and base.stack_names.is_empty(), "...up on a third together: one set of names, over the new bottom")
	MapStacking.detach(base, Vector3.ZERO)
	base.global_position = spot
	third.queue_free()
	base.velocity = keep_v
	var catcher := MapPlayer.new()
	map_node.add_child(catcher)
	catcher.setup(99, 0)
	catcher.slot = 99
	catcher.global_position = base.global_position + Vector3(4.0, 0.0, 0.0)
	catcher.input = InputFrame.make(0, 0.0, 0.0, InputFrame.GRAB)
	var throwers: Array[MapPlayer] = [base, rider, catcher]
	var pass_velocity := MapStacking.throw_velocity(base, rider, throwers)
	check(MapStacking.pass_target(base, rider, throwers) == catcher and pass_velocity.x > 0.0,
		"holding Grab ahead of the carrier creates an aimed catchable pass")

	cur[base.slot] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(1)
	cur[base.slot] = Vector3.ZERO
	await ticks(2)
	check(base.carried == null and rider.carrier == null and not rider.shape.disabled
		and base.tag.text == "P1" and base.tag.visible and base.stack_names.is_empty()
		and rider.tag.text == "P2" and rider.tag.visible
		and rider.thrown and rider.velocity.x > 0.0 and rider.velocity.y > 0.0,
		"grabbing again throws the rider forward and upward")
	cur[rider.slot] = Vector3(-1, 0, 0)
	await ticks(12)
	check(rider.thrown and rider.velocity.x > 0.0,
		"throw momentum stays committed while airborne steering is disabled")
	cur[rider.slot] = Vector3.ZERO
	await ticks(1)
	cur[rider.slot] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	check(not rider.thrown and rider.velocity.y > 0.0,
		"jumping out of a throw returns control to the player")
	cur[rider.slot] = Vector3.ZERO
	await ticks(1)

	base.global_position = ground + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	rider.global_position = base.global_position + Vector3(0.4, 0.0, 0.0)
	base.velocity = Vector3.ZERO
	rider.velocity = Vector3.ZERO
	rider.thrown = true
	base.grab_cd = 0.0
	base.input = InputFrame.make(0, 0.0, 0.0, InputFrame.GRAB)
	MapStacking.catches(map_node.players)
	check(base.carried == rider and rider.carrier == base, "holding Grab catches a thrown player")

	cur[rider.slot] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	cur[rider.slot] = Vector3.ZERO
	await ticks(StackSync.WINDOW + 1)  # (it waits that long for the bottom to jump with it)
	check(base.carried == null and rider.carrier == null and rider.velocity.y > 0.0,
		"Jump dismounts a rider with an upward hop")
	base.global_position = ground + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	rider.global_position = base.global_position + Vector3(0, 0.0, 3.0)
	base.velocity = Vector3.ZERO
	rider.velocity = Vector3.ZERO
	await ticks(8)

	MapStacking.attach(rider, base, 0.0)
	MapStacking.attach(catcher, rider, 0.0)
	await get_tree().process_frame
	check(base.sprite.position.z > rider.sprite.position.z
		and rider.sprite.position.z > catcher.sprite.position.z
		and base.tag.text == "P1 + P2 + P100"
		and base.stack_names.size() == 5
		and base.stack_names[0].color == Session.look_color(base.color)
		and base.stack_names[2].color == Session.look_color(rider.color)
		and base.stack_names[4].color == Session.look_color(catcher.color)
		and base.stack_names[1].color == Color.BLACK
		and base.stack_names[1].outline == Color.WHITE
		and base.stack_names[1].outline_size == 4
		and not base.tag.visible and not rider.tag.visible and not catcher.tag.visible,
		"tower names preserve player colors and outlined neutral separators")
	MapStacking.throw(base, throwers)
	check(base.carried == null and rider.carrier == null and rider.carried == null
		and catcher.carrier == null and rider.thrown and catcher.thrown
		and catcher.velocity.y > rider.velocity.y
		and is_equal_approx(absf(rider.velocity.x), MapStacking.TOWER_THROW_SPEED)
		and MapStacking.TOWER_THROW_SPEED <= MapPlayer.RUN * 0.9
		and base.tag.text == "P1" and rider.tag.text == "P2" and catcher.tag.text == "P100"
		and base.stack_names.is_empty()
		and base.tag.visible and rider.tag.visible and catcher.tag.visible
		and MapStacking.TOWER_THROW_LIFT < MapPlayer.RUN * 2.0 * MapStacking.LIFT_K,
		"a grounded tower throw launches every rider with reduced lift per level")
	await ticks(8)
	catcher.queue_free()
	base.global_position = ground + Vector3(2.0, MapPlayer.FEET + 0.1, 1.6)
	rider.global_position = ground + Vector3(0.0, MapPlayer.FEET + 0.01, 1.6)
	rider.velocity = Vector3(0.0, -0.1, 0.0)
	rider.was_on_floor = false
	rider.thrown = true
	await ticks(2)
	check(rider.grounded() and not rider.thrown,
		"a soft landing clears the thrown state so later catches are intentional")

	MapStacking.attach(rider, base, 0.0)
	await ticks(30)
	# a stack stood on a slope that leans north or south: each on the head below, not beside it
	base.set_process(false)
	var made := base.rig == null  # (headless there are no 3D figures: one to lean)
	if made:
		base.rig = RigModel.new(RigModel.Context.MAP, 1.0)
		base.sprite.add_child(base.rig)
		base.rig.position = MapPlayer.RIG_AT
	for lean: Vector3 in [Vector3(0.0, 0.85, 0.5), Vector3(0.5, 0.85, 0.0)]:
		base._lean_up = lean.normalized()
		var local := Basis(Vector3.UP, base.rig.rotation.y).inverse() * base._lean_up  # (as _lean_rig turns it)
		base.rig.rotation.x = atan2(local.z, local.y)
		base.rig.rotation.z = -asin(clampf(local.x, -1.0, 1.0))
		for i in 3:
			MapStacking.sync(map_node.players)
			await get_tree().process_frame
		var feet := rider.global_position - Vector3(0.0, MapPlayer.FEET, 0.0)
		var want := base.drawn_point(feet) - feet
		var off := rider.sprite.position - Vector3(0.0, rider.sprite.position.y, 0.0)
		var spine := base.rig.global_transform.basis.y.normalized()  # (the way the figure's really drawn standing)
		var up_to := base.drawn_point(feet) - base.rig.global_position
		check(up_to.normalized().angle_to(spine) < 0.12, "...and that's right up the figure as drawn (%s, along %s)" % [up_to, spine])
		check(want.length() > 0.2 and absf(off.x - want.x) < 0.06 and absf(off.z - want.z) < 0.06,
			"a stack on a slope: the rider's picture is on the leaning head (%s, wants %s)" % [off, want])
	if made:
		base.rig.free()
		base.rig = null
	base.set_process(true)
	# rolling in step: the rider curls up with the bottom, close on it
	base.mode = MapPlayer.Mode.ROLL
	base.sync_press[1] = StackSync.now
	rider.sync_press[1] = StackSync.now
	StackSync.after(map_node.players)
	check(rider.sync_roll and StackSync.rollers(base) == 1 and StackSync.roll_cruise(base, MapPlayer.ROLL_SPEED, MapPlayer.RUN) > MapPlayer.RUN
		and StackSync.roll_top(base) > 1.1, "a rider pressing the roll with the bottom rolls along: faster than a run")
	base._process(0.1)
	rider._process(0.1)
	check(String(rider.sprite.animation).begins_with("roll_") and rider.sprite.frame == base.sprite.frame and rider._stack_shift.y < -0.3,
		"...tumbling turn for turn with it, close on it (%s, %.2f)" % [rider.sprite.animation, rider._stack_shift.y])
	base.mode = MapPlayer.Mode.NORMAL
	StackSync.after(map_node.players)
	check(not rider.sync_roll, "...until the roll is over")
	for i in 4:
		await get_tree().process_frame
	MapStacking.detach(rider, Vector3(0.0, 1.0, 0.0))
	await ticks(8)


## Each player's wallet, Storage bind, the shop (pause menu) and the Toad houses.
func _economy_tests() -> void:
	map_node.input_provider = _provider
	var keep := [Session.wallets.duplicate(true), Session.storage.duplicate(true), Session.owned.duplicate(true),
		Session.next_powers.duplicate(true)]
	Session.wallets = {0: 100, 1: 5}
	Session.storage = {0: ["speed", "star"]}
	Session.next_powers.clear()
	if not map_node._coins.is_empty():
		var coin: Dictionary = map_node._coins[0]
		var coin_sprite: Sprite3D = coin.node
		map_node.players[0].global_position = coin_sprite.global_position
		var coins_before := Session.coins_of(0)
		map_node._blocks_and_coins(0.0)
		check(Session.coins_of(0) == coins_before + 1 and Session.map_taken.has(coin.key)
			and not map_node._coins.has(coin), "map coins credit the collecting player's wallet")
	else:
		check(false, "the test map has a collectible map coin")
	check(map_node._chests.size() >= 2 and map_node.find_child("MapEntity_chest", true, false) != null,
		"world 1's map has its treasure chests (%d: the first two, and the new land's)" % map_node._chests.size())
	if not map_node._chests.is_empty():
		var chest: Dictionary = map_node._chests[0]
		var p0: MapPlayer = map_node.players[0]
		p0.global_position = chest.at + Vector3(0.9, MapPlayer.FEET, 0)
		map_node._open_chests()
		check(not chest.opened, "walking up to a map chest doesn't open it")
		var before := [Session.coins_of(0), Session.map_powers_for(0).size(), (Session.owned_of(0).hats as Array).size()]
		p0.spin_t = 0.3
		map_node._open_chests()
		p0.spin_t = 0.0
		var after := [Session.coins_of(0), Session.map_powers_for(0).size(), (Session.owned_of(0).hats as Array).size()]
		check(chest.opened and Session.map_taken.has(chest.key) and after != before,
			"a spin beside it opens it, and what's inside goes to the spinner (%s chest)" % chest.tier)
		var keys := []
		for c: Dictionary in map_node._chests:
			keys.append([c.key, c.tier])
		check(keys.all(func(k: Array) -> bool: return Chest.tier_of("auto", hash(k[0])) == k[1]),
			"an \"auto\" map chest's tier comes from its place on the map: the same on every machine")
	await ticks(5)
	var runner: MapPlayer = map_node.players[0]
	var was_move := runner.input
	runner.input = InputFrame.empty()
	runner.input.move_x = 1.0
	check(map_node.mini_can_open(runner, "inv"), "the inventory opens any time: running, jumping, crouched")
	runner.input = was_move
	await _press(0, InputFrame.STORAGE)
	check(map_node._menu is MapMenus.Inventory, "the dedicated Storage bind opens the inventory")
	var view := map_node._menu_view as InventoryView
	check(view != null and view._figures.size() == 2 and int(view._figures[0].slot) == 0
		and not map_node.hud._panel.visible, "...as its own screen: everyone's figure, the opener's first and apart")
	var store := map_node._menu as MapMenus.Inventory
	await _press(0, J)
	check(store.stage == MapMenus.Inventory.Stage.GIVE and store.target == 0 and Session.queued(0).is_empty(),
		"picking a power-up asks who gets it, starting on yourself")
	await _press(0, J)
	check(Session.queued(0) == ["speed"] and Session.stored(0) == ["star"], "...confirming queues it for your next level")
	await _press(0, J)
	cur[0] = Vector3(1, 0, 0)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(2)
	check(store.target == 1 and view._figures[1].aimed, "...moving over picks a friend")
	await _press(0, J)
	check(Session.queued(1) == ["star"] and Session.stored(0).is_empty() and Session.queued(0) == ["speed"],
		"...and gives them your power-up for their next level")
	Session.storage[0] = ["star"]
	await _press(0, J)
	await _press(0, InputFrame.BACK)
	check(map_node._menu == store and store.stage == MapMenus.Inventory.Stage.PICK and Session.stored(0) == ["star"],
		"Back while choosing who gets it goes back a step and keeps the power-up")
	await ticks(2)
	var card: Hud.Chip = map_node.hud._chips_by_slot[0]
	check(map_node.players[0].powers == ["jump", "speed"] and card._power.visible
		and card._power.texture == PowerLooks.icon("speed") and card._more[0].texture == PowerLooks.icon("jump"),
		"power-ups from the previous level persist on the map HUD alongside next-level selections")
	await _press(0, InputFrame.BACK)
	check(map_node._menu == null, "...and Back closes it")
	await _inventory_tests()
	await _press(0, InputFrame.SPIN)
	check(map_node._menu == null and map_node.players[0].spin_t > 0.0,
		"Spin remains a gameplay action and no longer opens storage")
	map_node._open_pause(0)
	map_node._pause_sel = map_node._pause_options().find("Shop")
	await _press(0, J)
	check(map_node._menu is MapMenus.Shop, "the map's pause menu has a Shop")
	cur[0] = Vector3(1, 0, 0)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(2)
	check((map_node._menu as MapMenus.Shop)._category == 1, "shop menu accepts horizontal category navigation")
	cur[0] = Vector3(-1, 0, 0)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(2)
	var shop := map_node._menu as MapMenus.Shop
	var every_icon := true
	for cat in shop._category_ids.size():
		shop._category = cat
		shop.sel = 0
		for it in shop._current_items():
			if (shop.item_icon(it).get("texture") as Texture2D) == null:
				every_icon = false
				print("  no icon for ", it)
	shop._category = 0
	shop.sel = 0
	map_node._draw_map_menu()
	await ticks(2)
	var drawn := 0
	for r: Dictionary in map_node.hud._panel.shown_rows():
		if r.has("icon"):
			drawn += 1
	check(every_icon and drawn >= 3, "every shop item has a picture, drawn by its row (%d on screen)" % drawn)
	# the shop's own pets: a Pets tab, never in a cage; buying one puts it in your collection
	var pet_tab := shop._category_ids.find("pets")
	check(pet_tab >= 0 and not shop._category_ids.has("lives") and Followers.shop_pets().size() == 20
		and (shop._category_items["pets"].items as Array).all(func(it: Array) -> bool: return Seeds.home(int(it[1])) == shop.island() and int(it[3]) == Seeds.price(int(it[1])))
		and Followers.NAMES.size() == Followers.VARIANTS, "the shop has a Pets tab with its own island's pets, at their prices (and no Lives tab)")
	var tiel := Followers.STARTERS[0]  # (the bosses' pets come after it)
	check(Followers.starter(tiel) and Followers.NAMES[tiel] == "Tiel" and Session.pets_of(0).has(tiel) and Session.pets_of(5).has(tiel)
		and not Followers.shop_only(tiel)
		and not (shop._category_items["pets"].items as Array).any(func(it: Array) -> bool: return int(it[1]) == tiel),
		"Tiel the cockatiel is everyone's from the start, free (not in the shop)")
	var inv_menu := MapMenus.Inventory.new(map_node, 0)
	var inv_view: Control = inv_menu.make_view()
	map_node.hud.add_child(inv_view)
	inv_menu.tab = MapMenus.Inventory.Tab.PETS
	var shop_list := Followers.shop_pets()
	var unmet_shop := shop_list.filter(func(v: int) -> bool: return not Session.pets_of(0).has(v))
	inv_menu.sel = int(unmet_shop.back()) if not unmet_shop.is_empty() else Followers.VARIANTS - 1
	inv_view.call("refresh")
	check(inv_menu.pets().size() == Followers.VARIANTS and str(inv_view.get("_info").text).begins_with("Sold in the shop in "),
		"the inventory shows every shop pet, and an unbought one says it's sold in the shop (%s)" % inv_view.get("_info").text)
	inv_view.queue_free()
	shop._category = pet_tab
	shop.sel = 0
	var first_pet: Array = shop._current_items()[0]
	var coins_before := Session.coins_of(0)
	var island: int = shop.island()  # (sprouts cost this island's seeds, not coins)
	var purse := [Session.seed_finds.duplicate(), Session.seed_pets.duplicate()]
	Session.seed_finds.clear()
	await _press(0, J)
	check(not Session.pets_of(0).has(int(first_pet[1])), "a pet can't be had without the seeds for it")
	for place: String in Seeds.COUNTS[island]:
		Session.seed_finds[place] = (1 << int(Seeds.COUNTS[island][place])) - 1
	var seeds_before := Session.island_seeds(island)
	await _press(0, J)
	check(Session.pets_of(0).has(int(first_pet[1])) and Session.pets_of(1).has(int(first_pet[1])) and Followers.shop_only(int(first_pet[1]))
		and Session.coins_of(0) == coins_before and seeds_before == Seeds.total(island) and Session.island_seeds(island) == seeds_before - Seeds.price(int(first_pet[1])),
		"buying one gives it to everyone playing for its price in the island's seeds (coins untouched) (%d->%d coins %d->%d island %d)" % [seeds_before, Session.island_seeds(island), coins_before, Session.coins_of(0), island])
	Session.seed_finds = purse[0]
	Session.seed_pets = purse[1]
	shop._category = 0
	shop.sel = 0
	var speed_index := -1
	for i in shop._current_items().size():
		if str(shop._current_items()[i][1]) == "speed":
			speed_index = i
			break
	check(speed_index >= 0, "the shop lists Speed Boots")
	if speed_index >= 0:
		shop.sel = speed_index
	var wallet_before_buy := Session.coins_of(0)
	if speed_index >= 0:
		await _press(0, J)
	check(Session.coins_of(0) == wallet_before_buy - MapMenus.POWER_PRICES["speed"]
		and Session.stored(0).count("speed") == 1, "buying a power-up pays from your own wallet into your storage")
	check(Session.coins_of(1) == 5, "...nobody else's")
	Session.wallets[0] = 0
	var had := Session.stored(0).size()
	await _press(0, J)
	check(Session.stored(0).size() == had and Session.coins_of(0) == 0, "no coins, no sale")
	await _press(0, InputFrame.BACK)
	map_node._open_menu(MapMenus.Chests.new(map_node, [0] as Array[int]))
	await _house_games()
	Session.wallets = keep[0]
	Session.storage = keep[1]
	Session.owned = keep[2]
	Session.next_powers = keep[3]
	Session.storage = {0: []}


## A steep mountainside is walked on as if it were flat: up it without a slip, a jump back onto it, a stack standing
## straight out from it, and upright again once off it.
func _steep_walk(q: MapPlayer, md: MapData) -> void:
	print("== steep faces")
	var mc: MapCollide = q.box_world
	var easy := 0
	var wrong := 0
	for cell: Vector2i in mc._corners:  # (the shortcut for gentle ground says just what the sums would)
		if mc._is_gentle(cell):
			easy += 1
			for o: Vector2 in [Vector2(0.01, 0.01), Vector2(1.99, 0.3), Vector2(0.3, 1.99), Vector2(1.0, 0.9)]:
				if mc._up_at(Vector3(cell.x * MapData.CELL + o.x, 0.0, cell.y * MapData.CELL + o.y)) != Vector3.UP:
					wrong += 1
	check(easy > 100 and wrong == 0, "gentle ground tilts nobody (%d of %d cells, %d wrong)" % [easy, mc._corners.size(), wrong])
	var c := Vector2i(-1, -1)
	var way := Vector2i.ZERO
	var best := 0.0
	for z in range(4, md.depth - 4):  # (the longest steep climb along one axis)
		for x in range(4, md.width - 4):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var rise := md.cell_top(Vector2i(x, z) + d * 3).y - md.cell_top(Vector2i(x, z)).y
				if md.has_land(x, z) and md.has_land(x + d.x * 3, z + d.y * 3) and rise > best:
					best = rise
					c = Vector2i(x, z)
					way = d
	var keep_at := q.global_position
	var keep_yaw: float = map_node.cam_yaw
	map_node.cam_yaw = 0.0
	Session.parade.erase(q.slot)
	map_node.followers.rebuild(q)
	q.stand_up()
	q.velocity = Vector3.ZERO
	q.global_position = md.cell_top(c - way) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	cur[q.slot] = Vector3.ZERO
	await ticks(20)
	var y0 := q.global_position.y
	var tilt := 1.0
	var air := 0
	var moved := 0.0
	cur[q.slot] = Vector3(way.x, way.y, 0)
	var n := 0
	while n < 240 and q.global_position.y - y0 < best * 0.6:
		var was := q.global_position
		await ticks(1)
		n += 1
		moved += was.distance_to(q.global_position)
		tilt = minf(tilt, q.ground_up.y)
		air += int(not q.grounded())
	cur[q.slot] = Vector3.ZERO
	check(q.global_position.y - y0 >= best * 0.6 and air == 0 and tilt < 0.75,
		"walked up a steep face without a slip (%.1f up of %.1f in %d steps, %d in the air, up.y %.2f, %s)" % [q.global_position.y - y0, best, n, air, tilt, c])
	check(moved / maxf(n, 1) * 60.0 > MapPlayer.WALK * 0.75, "...about as fast as on flat ground (%.2f of %.2f)" % [moved / maxf(n, 1) * 60.0, MapPlayer.WALK])
	await ticks(30)
	var at := q.global_position
	await ticks(60)
	check(q.grounded() and at.distance_to(q.global_position) < 0.02, "...and stood still on it (%.3f)" % at.distance_to(q.global_position))
	check((-map_node.camera.global_basis.z).dot(q.ground_up) < -0.05 and map_node.camera.global_basis.y.dot(q.ground_up) > 0.4,
		"the camera turned with them")
	cur[q.slot] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(1)
	cur[q.slot] = Vector3.ZERO
	var out := 0.0
	var landed := -1
	for i in 120:
		await ticks(1)
		out = maxf(out, (q.global_position - at).dot(q.ground_up))
		if i > 3 and q.grounded():
			landed = i
			break
	check(out > 0.5 and landed > 0 and at.distance_to(q.global_position) < 2.0,
		"a jump goes out from the face and comes back to it (%.2f out, landed %d, %.2f away)" % [out, landed, at.distance_to(q.global_position)])
	if map_node.players.size() > 1:
		var r: MapPlayer = map_node.players[1] if map_node.players[0] == q else map_node.players[0]
		if r.carrier == null and r.carried == null and q.carried == null and q.carrier == null:
			var r_at := r.global_position
			MapStacking.attach(r, q, 0.0)
			await ticks(5)
			var over := r.global_position - q.global_position
			check(r.carrier == q and over.normalized().dot(q.ground_up) > 0.999 and r.ground_up == q.ground_up and Vector2(over.x, over.z).length() > 0.5,
				"a stack stands straight out from the face (%s)" % over)
			MapStacking.detach(r, Vector3.ZERO)
			r.stand_up()
			r.velocity = Vector3.ZERO
			r.global_position = r_at
	# their pets, up the same face: standing the way it looks, as they do, right on it
	q.velocity = Vector3.ZERO
	q.stand_up()
	q.global_position = md.cell_top(c - way) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	var bee: int = PropModels.PETS.map(func(e: Array) -> String: return str(e[2])).find("bee")
	Session.parade[q.slot] = [1, 2, 3, bee]
	map_node.followers.rebuild(q)
	await ticks(20)
	y0 = q.global_position.y
	cur[q.slot] = Vector3(way.x, way.y, 0)
	n = 0
	while n < 240 and q.global_position.y - y0 < best * 0.6:
		await ticks(1)
		n += 1
	cur[q.slot] = Vector3.ZERO
	await ticks(90)
	var tilted := 0
	var bad := []
	for s: Node3D in map_node.followers._lines[q]:
		var up: Vector3 = mc._up_at(s.global_position)
		tilted += int(up.y < 0.9)
		if s.global_basis.y.normalized().dot(up) < 0.98 and up.y < 0.9 or absf(s.global_position.y - md.surface_y(s.global_position)) > 0.1 and up.y < 0.9 \
				or s.global_position.distance_to(q.global_position) > 9.0:
			bad.append([s.global_position - q.global_position, s.global_basis.y.normalized(), up])
	check(tilted >= 2 and bad.is_empty(), "their pets stand on the face the way they do (%d of 4 on it, %s)" % [tilted, bad])
	# the AntiGrav rule off: straight up again, and the face is a rock wall you slide off
	check(bool(Session.DEFAULT_SETTINGS.anti_grav) and SettingsRows.RULE_KEYS.has("anti_grav") and Session.RULES.has("anti_grav"), "AntiGrav is a game rule, on unless it's turned off")
	Session.settings["anti_grav"] = false
	await ticks(2)
	check(q.ground_up == Vector3.UP, "AntiGrav off: they stand straight up at once")
	q.velocity = Vector3.ZERO
	q.global_position = md.cell_top(c - way) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	await ticks(20)
	y0 = q.global_position.y
	cur[q.slot] = Vector3(way.x, way.y, 0)
	var never := true
	for i in 180:
		await ticks(1)
		never = never and q.ground_up == Vector3.UP
	cur[q.slot] = Vector3.ZERO
	check(never and q.global_position.y - y0 < best * 0.6, "...and nobody walks up a steep face (%.1f up of %.1f)" % [q.global_position.y - y0, best])
	Session.settings["anti_grav"] = true
	Session.parade.erase(q.slot)
	map_node.followers.rebuild(q)
	q.velocity = Vector3.ZERO
	q.stand_up()
	q.global_position = keep_at
	map_node.cam_yaw = keep_yaw
	await ticks(10)


## A tap on a house's screen, as the presses it stands for (InputHub.touch_menu plays them in on a real machine).
func _tap_house(at: Vector2) -> void:
	for st: Vector3 in (map_node._menu_view as HouseView).steps_at(at):
		cur[0] = st
		await ticks(2)
		cur[0] = Vector3.ZERO
		await ticks(2)


## The three houses' games: the chests shuffled and picked, the reels pulled and stopped, the cards matched - and each
## one's screen, drawn and tapped.
func _house_games() -> void:
	print("== the houses' games")
	map_node._open_menu(MapMenus.Chests.new(map_node, [0] as Array[int]))
	var ch: MapMenus.Chests = map_node._menu
	check(map_node._menu_view is HouseView, "a house's game has a screen of its own")
	var inside: Array = ch.prizes.duplicate()
	var follow := 0   # (one chest, watched all the way round)
	var kind := str(ch.prizes[0])
	for s: Vector2i in ch.swaps:
		follow = s.y if follow == s.x else (s.x if follow == s.y else follow)
	await ticks(14)
	await _press(0, J)
	check(ch.opened.is_empty() and not ch.picking(), "the chests are looked into, then they shuffle: no picking yet")
	await ticks(ch.SHUT + ch.SWAP * ch.SWAPS + 4)
	inside.sort()
	var after: Array = ch.prizes.duplicate()
	after.sort()
	check(ch.picking() and inside == after and ch.prizes[follow] == kind, "nine chests change places, and what's in each goes with it")
	var had := Session.stored(0).size() + Session.queued(0).size()
	var coins := Session.coins_of(0)
	var lives := Session.lives_of(0)
	await _tap_house((map_node._menu_view as HouseView)._spot(0))
	check(ch.opened == ([0] as Array[int]), "tapping a chest walks there and opens it (%s)" % [ch.opened])
	await _press(0, J)
	check(ch.opened.size() == 1, "...and an open one can't be picked again")
	for k in 2:
		cur[0] = Vector3(1, 0, 0)
		await ticks(2)
		cur[0] = Vector3.ZERO
		await ticks(2)
		await _press(0, J)
	check(ch.opened == ([0, 1, 2] as Array[int]) and ch.won.size() == 3 and ch.message != "", "three picks, three prizes (%s)" % [ch.won])
	var powers := ch.won.filter(func(w: String) -> bool: return not w.begins_with("coins") and w != "1up").size()
	var gold := 0
	for w: String in ch.won:
		gold += int(w.get_slice(":", 1)) if w.begins_with("coins") else 0
	check(Session.stored(0).size() + Session.queued(0).size() == had + powers and Session.coins_of(0) == coins + gold
		and Session.lives_of(0) == lives + ch.won.count("1up"), "...all of them really theirs")
	await _press(0, J)
	check(map_node._menu == null and map_node._menu_view == null, "...and the house closes after everyone's turn")
	map_node._open_menu(MapMenus.Slots.new(map_node, [0] as Array[int]))
	var sl: MapMenus.Slots = map_node._menu
	await ticks(7)
	check(not sl.spinning(), "the slot machine waits for its lever")
	var hv := map_node._menu_view as HouseView
	await ticks(20)
	var drew := hv.redrawn
	var frames := Engine.get_process_frames()
	await ticks(60)
	var each := float(hv.redrawn - drew) / maxi(Engine.get_process_frames() - frames, 1)
	check(hv._layers.size() >= 9 and each < 2.0, "...only its moving parts drawn again meanwhile (%.1f of %d layers a frame)" % [each, hv._layers.size()])
	await _press(0, J)
	await ticks(sl.PULL + 3)
	check(sl.spinning() and sl.stopped.is_empty(), "...pulled, its reels run")
	for i in 3:
		await ticks(7)
		await _press(0, J)
	check(sl.message != "" and sl.won.size() > 0, "Lucky Slots: three presses stop the reels and pay out (%s)" % sl.message)
	await _press(0, J)
	check(map_node._menu == null, "...then it closes")
	for want: Array in [[["seven", "seven", "seven"], 3, 3], [["bell", "star", "bell"], 2, 1], [["cherry", "star", "bell"], 1, 1]]:
		var m := MapMenus.Slots.new(map_node, [0] as Array[int])
		for r in 3:
			m.stopped.append((m.STRIPS[r] as Array).find(want[0][r]))
		m._pay()
		check(m.same == int(want[1]) and m.won.size() == int(want[2]), "%s pays as %d alike (%s)" % [want[0], want[1], m.won])
	map_node._open_menu(MapMenus.Lives.new(map_node, [0] as Array[int]))
	var li: MapMenus.Lives = map_node._menu
	for i in 12:
		if li.message != "":
			break
		await _tap_house((map_node._menu_view as HouseView)._card_at(i))
	check(li.message != "" and li.opened.size() >= 3 and li.found(li.deck[li.opened[-1]]) == 3 and li.won.size() == 1,
		"the 1-UP house: cards turned over till three match, and that's the prize (%d cards, %s)" % [li.opened.size(), li.won])
	await _press(0, J)
	check(map_node._menu == null, "...then it closes")


## The islands' places and trails: every casino, stand and heart house builds, looks its own way and has a keeper who looks
## round at you; the trails keep to the roads and off the water, and blend where they meet.
func _places_and_trails(q: MapPlayer) -> void:
	print("== places and trails")
	var shapes := {}
	for spec: Array in [["slots", 4], ["items", 8], ["lives", 2], ["games", 13]]:
		for look in int(spec[1]):
			var pl := PlaceModels.build(spec[0], "meadow", look, 5)
			var merged := pl.find_child("Merged", false, false) as MeshInstance3D
			var box := merged.get_aabb() if merged != null else AABB()
			var n: int = (merged.mesh as ArrayMesh).surface_get_array_len(0) if merged != null else 0
			shapes["%s %d" % [spec[0], look]] = n
			var top := 0.0
			for so: Array in PlaceModels.solids(spec[0], look):
				top = maxf(top, float(so[2].y) if str(so[0]) == "box" else float(so[3]))
			check(n > 1500 and box.size.x < 2.4 and box.size.z < 2.2 and absf(box.end.y - top) < 1.1 and pl.get_child_count() < 9,
				"%s look %d: built, a house's size, in a few pieces (%d points, %s, %d nodes)" % [spec[0], look, n, box.size, pl.get_child_count()])
			pl.free()
	check(shapes.values().all(func(v: int) -> bool: return shapes.values().count(v) == 1), "...and no two alike")
	var keeper := PlaceModels.Keeper.new("guide_green", 0.8)
	map_node.add_child(keeper)
	keeper.global_position = q.global_position + Vector3(-3, 0, -3)
	for i in 60:
		map_node.props._keepers(1.0 / 60.0)
	check(absf(keeper.turn - PI * 0.25) < 0.1, "a keeper looks round at the nearest player (%.2f)" % keeper.turn)
	keeper.global_position = q.global_position + Vector3(0, 0, 4)
	for i in 90:
		map_node.props._keepers(1.0 / 60.0)
	check(absf(absf(keeper.turn) - PlaceModels.Keeper.TURN) < 0.1, "...only so far: they're minding the counter (%.2f)" % keeper.turn)
	keeper.free()
	for file: String in DirAccess.get_files_at("res://maps"):
		if not file.ends_with(".json"):
			continue
		var m := MapData.load_file("res://maps/" + file)
		if m == null or not m.has_relief():
			continue
		var lines := MapTrails.routes(m)
		check(not MapTrails._baked(m, MapTrails.key_of(m)).is_empty(), "%s: its trails are planned ahead (else run tools/bake_trails.tscn)" % file)
		var wet := 0
		var on_road := 0
		var total := 0
		var through := []
		for ln: Array in lines:
			var pts: PackedVector2Array = ln[0]
			for p: Vector2 in pts:
				var c := Vector2i(p)
				total += 1
				wet += int(not m.has_land(c.x, c.y) or m.is_pool(c.x, c.y))
				on_road += int(MapTrails.ROAD.contains(m.ground_at(c.x, c.y)))
				for n: Dictionary in m.nodes:
					if n != ln[1] and n != ln[2] and (Vector2(m.node_cell(n)) + Vector2(0.5, 0.5)).distance_to(p) < 1.0:
						through.append([(ln[1] as Dictionary).id, (ln[2] as Dictionary).id, n.id])
			check(pts.size() > 2 and Vector2i(pts[0]) == m.node_cell(ln[1]) and Vector2i(pts[-1]) == m.node_cell(ln[2]), "%s: a trail runs from %s to %s" % [file, ln[1].id, ln[2].id])
		check(lines.size() == m.paths.size() and wet <= total / 50 and on_road > total * 0.6 and through.is_empty(),
			"%s: the trails keep to its roads (%d of %d), out of the water (%d) and round its other places (%s)" % [file, on_road, total, wet, through])
	var haze: Node = map_node.find_child("Trails", true, false)
	check(haze != null and haze.get_child_count() > 0 and map_node.find_child("RailRims", true, false) == null, "they're one haze over the ground")


## Sloped things are as solid as they look: a house's roof is stood on, its walls stop you, and a lake's banks are
## swum up to and climbed out on, never through.
func _solid_slopes(q: MapPlayer, md: MapData) -> void:
	print("== roofs and banks")
	var mc: MapCollide = q.box_world
	var keep_at := q.global_position
	var keep_yaw: float = map_node.cam_yaw
	map_node.cam_yaw = 0.0
	check(md.nodes.any(func(h: Dictionary) -> bool: return str(h.get("type", "")) == "minigame"), "there's a minigame's hut on this island")
	for h: Dictionary in md.nodes:  # (the casino, the stand: stood on wherever they're flat on top)
		if not str(h.get("type", "")) in ["house", "minigame"] or str(h.get("kind", "")) == "shop":
			continue
		var hk := PlaceModels.kind_of(h)
		var hc := md.node_cell(h)
		var htop := md.cell_top(hc)
		var hns := MapBuilder.node_scale(md, "house")
		var parts := PlaceModels.solids(hk, PlaceModels.look_at(md, h))
		var peak := 0.0
		for so: Array in parts:
			peak = maxf(peak, float(so[2].y) if str(so[0]) == "box" else float(so[3]))
		q.velocity = Vector3.ZERO
		q.global_position = htop + Vector3(0.03, peak + 0.5, 0.03) * hns
		await ticks(80)
		var on := (q.global_position.y - MapPlayer.FEET - htop.y) / hns
		check(q.grounded() and absf(on - peak) < 0.12, "the %s at %s is solid right up to its top (stood at %.2f of %.2f)" % [hk, hc, on, peak])
	# nobody's ever left inside a house, a minigame's or the shop: put down in one, they're straight out and can walk off
	var held_in := []
	var bad_spots := []
	var through := []
	for hn: Dictionary in md.nodes:
		if not str(hn.get("type", "")) in ["house", "minigame"]:
			continue
		var ht := md.cell_top(md.node_cell(hn))
		var hs := MapBuilder.node_scale(md, "house")
		var shop := str(hn.get("kind", "")) == "shop"
		for off: Vector2 in [Vector2.ZERO, Vector2(0.4, 0.2), Vector2(-0.5, -0.3), Vector2(0.1, 0.45), Vector2(-0.6, 0.0)]:
			q.stand_up()
			q.velocity = Vector3.ZERO
			q.global_position = ht + Vector3(off.x * hs, MapPlayer.FEET + 0.1, off.y * hs)
			await ticks(12)
			var was := q.global_position
			var free := mc.clear_at(was.x, was.y - MapPlayer.FEET + 0.05, was.z, 0.9)
			var walked := 0.0
			for way: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
				cur[q.slot] = Vector3(way.x, way.y, 0)
				await ticks(12)
				walked = maxf(walked, Vector2(q.global_position.x - was.x, q.global_position.z - was.z).length())
			cur[q.slot] = Vector3.ZERO
			if not free or walked < 0.4:
				held_in.append([str(hn.id), off, was - ht, walked])
		var stand := MapBuilder.stand_spot(md, hn)
		var back: Vector3 = map_node.respawn_point(stand)
		for s: Vector3 in [stand, back]:
			if not mc.clear_at(s.x, s.y + 0.1, s.z, 0.9):
				bad_spots.append([str(hn.id), s - ht])
		if shop:
			continue
		var wide := Vector2(0.95, 0.95)
		for way: Vector2 in [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]:  # (at each wall, sprinting, jumping, rolling)
			for b: int in [InputFrame.RUN, InputFrame.RUN | InputFrame.CROUCH, InputFrame.SPIN]:
				q.velocity = Vector3.ZERO
				q.bonk_t = 0.0
				q.global_position = ht + Vector3(-way.x * (wide.x * hs + 0.6), MapPlayer.FEET + 0.1, -way.y * (wide.y * hs + 0.6))
				cur[q.slot] = Vector3(way.x, way.y, b)
				for i in 30:
					await ticks(1)
					var in_it := q.global_position - ht
					if absf(in_it.x) < 0.45 * hs + 0.2 and absf(in_it.z) < 0.45 * hs + 0.2 and in_it.y - MapPlayer.FEET < hs * 0.9:
						through.append([str(hn.id), way, b, in_it])
						break
				cur[q.slot] = Vector3.ZERO
	check(held_in.is_empty(), "nobody's left stuck inside a house: straight out of it, free to walk (%s)" % [held_in])
	check(bad_spots.is_empty(), "coming back by a house puts you out in front of it, clear of its walls (%s)" % [bad_spots])
	check(through.is_empty(), "a house's walls hold on every side, sprinting, rolling and spinning (%s)" % [through])
	q.bonk_t = 0.0
	# a lake's bowl is rock all through: no sand from the coast in its corners
	var lake_f := MapBuilder.blend_field(md, MapBuilder.blend_layers(md))
	var lake_a := lake_f[0].get_image()
	var lake_b := lake_f[1].get_image()
	var sandy := 0
	var pond_n := 0
	for z in md.depth:
		for x in md.width:
			if md.is_pool(x, z):
				pond_n += 1
				var px := Vector2i((x + 1) * MapBuilder.FIELD_RES + 2, (z + 1) * MapBuilder.FIELD_RES + 2)
				sandy += int(lake_a.get_pixelv(px).a > 0.2 or lake_b.get_pixelv(px).r < 0.7)
	check(pond_n > 100 and sandy == 0, "a lake's bowl is rock, no beach sand in its corners (%d of %d cells)" % [sandy, pond_n])
	# the banks: solid just where they're drawn
	var shores: MeshInstance3D = map_node.find_child("Shores", true, false)
	var far := 0.0
	var seen := 0
	if shores != null:
		var verts: PackedVector3Array = shores.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, verts.size() - 2, 3 * 7):
			var mid := (verts[i] + verts[i + 1] + verts[i + 2]) / 3.0
			var y := mc.bank_y(mid.x, mid.z)
			if y > -INF and md.cell_of(mid) != mc._mouth:
				seen += 1
				far = maxf(far, absf(y - mid.y))
	check(seen > 200 and far < 0.02, "the banks are solid just where they're drawn (%d spots, %.3f off at most)" % [seen, far])
	# out of every lake, every way: up the bank, never inside it
	var lakes := 0
	var under := 0.0
	var stuck := []
	var tried := {}
	for z in md.depth:
		for x in md.width:
			var c := Vector2i(x, z)
			var open := true
			for oz in range(-1, 2):
				for ox in range(-1, 2):
					open = open and md.is_pool(x + ox, z + oz)
			if not open or lakes >= 8 or tried.has(Vector2i(x / 8, z / 8)):
				continue
			tried[Vector2i(x / 8, z / 8)] = true
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				lakes += 1
				q.stand_up()
				q.velocity = Vector3.ZERO
				q.global_position = Vector3((x + 0.5) * MapData.CELL, md.pool_surface(c) - 0.4, (z + 0.5) * MapData.CELL)
				await ticks(10)
				cur[q.slot] = Vector3(d.x, d.y, 0)
				var out := false
				for i in 1500:  # (a high bank's top: a leap out)
					cur[q.slot] = Vector3(d.x, d.y, InputFrame.JUMP if i % 60 < 15 and i > 200 else 0)
					await ticks(1)
					var f := q.feet_at()
					var b := mc.bank_y(f.x, f.z)
					if b > -INF:
						under = maxf(under, b - f.y)
					var on := md.cell_of(f)
					if md.has_land(on.x, on.y) and not q.in_water:
						out = true
						break
				cur[q.slot] = Vector3.ZERO
				if not out:
					stuck.append([c, d, q.global_position, md.cell_of(q.global_position)])
	check(lakes > 0 and under < 0.05, "nobody swims through a lake's bank (%d swims, %.3f inside at most)" % [lakes, under])
	var hung := []
	for bc: Vector2i in mc._banks:  # (let go of right by a bank: it comes down, never hangs there)
		if hung.size() > 5 or (bc.x + bc.y * 7) % 23 != 0:
			continue
		var at := Vector3((bc.x + 0.45) * MapData.CELL, mc.bank_y((bc.x + 0.45) * MapData.CELL, (bc.y + 0.55) * MapData.CELL) + 0.6, (bc.y + 0.55) * MapData.CELL)
		var v := 0.0
		var down := false
		for i in 90:
			v -= MapPlayer.GRAVITY / 60.0
			var to := at + Vector3(0, v / 60.0, 0)
			var hit: Variant = mc.flight_hit(at, to, 0.7, 1)
			at = to if hit == null else hit.at
			if hit != null and bool(hit.floor):
				down = true
				break
		if not down:
			hung.append([bc, at])
	check(hung.is_empty(), "a prop let go of by a bank comes down on it (%s)" % [hung])
	check(stuck.is_empty(), "...and every way out of a lake is climbed out of (%s)" % [stuck])
	q.stand_up()
	q.velocity = Vector3.ZERO
	q.global_position = keep_at
	map_node.cam_yaw = keep_yaw
	await ticks(10)


## The levels' wall slide and wall jump on the map, on a wall put up beside the start.
func _wall_tests(p: MapPlayer) -> void:
	var start: Dictionary = map_node.map.node("start")
	var stand: Vector3 = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	await _park(map_node.players[1], stand)
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 10.0, 4.0)
	col.shape = box
	wall.add_child(col)
	map_node.add_child(wall)
	wall.global_position = stand + Vector3(1.0, 4.5, 0.0)
	p.global_position = stand + Vector3(0.0, 4.0, 0.0)
	p.velocity = Vector3.ZERO
	cur[0] = Vector3(1, 0, 0)  # in the air, pushing east into the wall
	var grabbed := false
	for i in 90:
		await ticks(1)
		if p.wall_normal != Vector3.ZERO:
			grabbed = true
			break
	await ticks(12)
	p._process(0.0)
	check(grabbed and p.wall_normal.x < -0.9 and absf(p.velocity.y + MapPlayer.WALL_SLIDE) < 0.01
		and String(p.sprite.animation).begins_with("wall_slide_") and p.face_dir.x < -0.9
		and p.sprite.sprite_frames.has_animation(&"wall_slide_W"),
		"falling against a wall pushing into it slides down it, facing away (as the levels)")
	cur[0] = Vector3(1, 0, InputFrame.JUMP)
	await ticks(1)
	check(p.velocity.x < -0.9 * MapPlayer.WALL_JUMP_X and p.velocity.y > 0.8 * MapPlayer.WALL_JUMP_Y,
		"Jump kicks off it, up and away")
	cur[0] = Vector3(1, 0, 0)
	var back := false
	for i in 90:
		await ticks(1)
		if p.wall_t > 0.0:
			back = true
			break
	check(back and not p.can_wall_jump(), "...and not off the same wall again before landing")
	cur[0] = Vector3.ZERO
	wall.queue_free()
	p.global_position = stand
	p.velocity = Vector3.ZERO
	await ticks(20)


## `q` put down on dry land 6 to 9 units from `away` (and from the Start), standing still: out of the way of moves
## that drop P1 in near there (landing on a head now puts you up on it).
func _park(q: MapPlayer, away: Vector3) -> void:
	var m: MapData = map_node.map
	var start: Vector3 = m.cell_top(m.node_cell(m.node("start")))
	for z in m.depth:
		for x in m.width:
			if not m.has_land(x, z) or m.is_pool(x, z):
				continue
			var at := m.cell_top(Vector2i(x, z))
			var d := Vector2(at.x - away.x, at.z - away.z).length()
			var ds := Vector2(at.x - start.x, at.z - start.z).length()
			if d > 6.0 and d < 9.0 and ds > 6.0:
				q.global_position = at + Vector3(0, MapPlayer.FEET + 0.1, 0)
				q.velocity = Vector3.ZERO
				await ticks(20)
				return


## The levels' newer moves, 1:1 on the map: continuous rolling, the roll jump,
## the pound jump, rolling out of a pound, the held spin, bonking a wall.
func _new_moves_tests(p: MapPlayer) -> void:
	var start: Dictionary = map_node.map.node("start")
	var home: Vector3 = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	await _park(map_node.players[1], home)
	p.global_position = home
	p.velocity = Vector3.ZERO
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(30)
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.CROUCH)
	await ticks(2)
	var sp := Vector2(p.velocity.x, p.velocity.z).length()
	cur[0] = Vector3(1, 0, 0)
	await ticks(1)
	cur[0] = Vector3(1, 0, InputFrame.CROUCH)
	await ticks(2)
	check(p.mode == MapPlayer.Mode.ROLL and Vector2(p.velocity.x, p.velocity.z).length() > sp + MapPlayer.ROLL_BOOST * 0.5,
		"map: the roll button again mid-roll boosts it (%.2f -> %.2f)" % [sp, Vector2(p.velocity.x, p.velocity.z).length()])
	var roll_home := p.global_position
	var first := p.roll_dir
	var faced := true
	var took := -1
	cur[0] = Vector3(0, 1, InputFrame.RUN | InputFrame.CROUCH)
	await ticks(1)
	check(p.roll_dir.dot(first) < 0.6, "map: tapping the roll on turns it where you aim, at once (%.2f)" % p.roll_dir.dot(first))
	for i in 20:
		await ticks(1)
		faced = faced and p.mode == MapPlayer.Mode.ROLL and p.face_dir.dot(p.roll_dir) > 0.999 \
			and Vector3(p.velocity.x, 0, p.velocity.z).normalized().dot(p.roll_dir) > 0.98
		if took < 0 and absf(p.roll_dir.dot(first)) < 0.05:
			took = i
	check(took >= 0 and took < 12, "map: a roll turns a corner with the stick (90 degrees in %d ticks)" % took)
	check(faced, "map: ...facing and going the way it rolls all along")
	var side := p.roll_dir
	p.global_position = roll_home
	cur[0] = Vector3(0, -1, InputFrame.RUN | InputFrame.CROUCH)
	took = -1
	for i in 40:
		await ticks(1)
		if took < 0 and p.roll_dir.dot(side) < -0.98:
			took = i
	check(took > 0 and p.mode == MapPlayer.Mode.ROLL and Vector3(p.velocity.x, 0, p.velocity.z).dot(side) < 0.0 and p.face_dir.dot(side) < -0.9,
		"map: the stick against a roll brakes it, then it rolls back the other way (%d ticks)" % took)
	var tt := MapPlayer.turn_toward(Vector3(1, 0, 0), Vector3(0, 0, 1), 0.5)
	check(absf(tt.x - cos(0.5)) < 0.001 and absf(tt.z - sin(0.5)) < 0.001 and MapPlayer.turn_toward(tt, Vector3(0, 0, 1), 2.0) == Vector3(0, 0, 1),
		"map: a turn goes the short way round, no further than asked")
	p.global_position = roll_home
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.CROUCH)
	await ticks(16)
	cur[0] = Vector3(1, 0, InputFrame.CROUCH | InputFrame.JUMP)
	await ticks(2)
	var hs := Vector2(p.velocity.x, p.velocity.z).length()
	check(p.mode == MapPlayer.Mode.NORMAL and p.velocity.y > 0.0 and p.velocity.y < MapPlayer.JUMP * 0.9 and p.roll_jump_t > 0.0,
		"map: Jump mid-roll is a long, low roll jump")
	cur[0] = Vector3.ZERO
	await ticks(15)
	check(Vector2(p.velocity.x, p.velocity.z).length() > hs * 0.9, "map: ...that keeps the roll's speed in the air")
	await ticks(60)

	p.global_position = home + Vector3(0, 3.5, 0)
	p.velocity = Vector3.ZERO
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.POUND)
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)  # pressed during the pound, held to the ground
	var sprung := false
	for i in 80:
		await ticks(1)
		if p.velocity.y > MapPlayer.JUMP * 1.2:
			sprung = true
			break
	check(sprung, "map: Jump pressed during a pound and held springs you up off the landing")
	cur[0] = Vector3.ZERO
	await ticks(90)

	p.global_position = home + Vector3(0, 3.5, 0)
	p.velocity = Vector3.ZERO
	await ticks(2)
	cur[0] = Vector3(1, 0, InputFrame.POUND)
	await ticks(2)
	cur[0] = Vector3(1, 0, InputFrame.CROUCH)
	var rolled := false
	for i in 80:
		await ticks(1)
		if p.mode == MapPlayer.Mode.ROLL and Vector2(p.velocity.x, p.velocity.z).length() >= MapPlayer.ROLL_POUND_SPEED * 0.9:
			rolled = true
			break
	check(rolled, "map: the roll button held through a pound's landing shoots you into a fast roll")
	cur[0] = Vector3.ZERO
	await ticks(60)

	p.global_position = home + Vector3(0, 6.0, 0)
	p.velocity = Vector3.ZERO
	p.jumps_used = 2
	await ticks(4)
	cur[0] = Vector3(0, 0, InputFrame.SPIN)
	await ticks(60)
	check(p.spin_t > 0.0 and not p.grounded() and p.velocity.y >= -MapPlayer.SPIN_MAX_FALL - 0.1,
		"map: holding Spin keeps spinning and floating down")
	cur[0] = Vector3.ZERO
	await ticks(120)

	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 3.0, 4.0)
	cs.shape = box
	wall.add_child(cs)
	map_node.add_child(wall)
	p.global_position = home
	p.velocity = Vector3.ZERO
	wall.global_position = home + Vector3(2.6, 1.0, 0)
	await ticks(4)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.CROUCH)
	var bonked := false
	for i in 60:
		await ticks(1)
		if p.bonk_t > 0.0:
			bonked = true
			break
	check(bonked and p.mode != MapPlayer.Mode.ROLL, "map: rolling head-on into a wall bonks you")
	await ticks(4)
	check(String(p.sprite.animation).begins_with("stunned"), "map: ...sitting there seeing stars")
	cur[0] = Vector3.ZERO
	await ticks(70)
	check(p.bonk_t == 0.0, "map: ...then you get up")
	var r: MapPlayer = map_node.players[1]
	var r_home := r.global_position
	p.global_position = home
	p.velocity = Vector3.ZERO
	await ticks(4)
	MapStacking.attach(r, p, 0.0)
	await ticks(4)
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(8)
	cur[0] = Vector3(1, 0, InputFrame.RUN | InputFrame.CROUCH)
	for i in 60:
		await ticks(1)
		if p.bonk_t > 0.0:
			break
	check(p.bonk_t > 0.0 and r.carrier == null and p.carried == null, "map: a stack rolling into a wall falls apart")
	cur[0] = Vector3.ZERO
	for i in 120:
		await ticks(1)
		if r.grounded() and r.bonk_t > 0.0:
			break
	check(r.bonk_t > 0.0, "map: ...and the rider lands stunned too")
	wall.queue_free()
	await ticks(80)
	r.global_position = r_home
	r.velocity = Vector3.ZERO
	p.global_position = home
	p.velocity = Vector3.ZERO
	await ticks(10)


func _hold(slot: int, buttons: int, n: int) -> void:
	cur[slot] = Vector3(0, 0, buttons)
	await ticks(n)
	cur[slot] = Vector3.ZERO
	await ticks(2)


func _press(slot: int, buttons: int, y := 0.0) -> void:
	cur[slot] = Vector3(0, y, buttons)
	await ticks(2)
	cur[slot] = Vector3.ZERO
	await ticks(2)


## The inventory's other tabs: looks, hats and trails.
func _inventory_tests() -> void:
	var keep := [Session.roster[0].duplicate(true), Session.owned.duplicate(true)]
	await _press(0, InputFrame.STORAGE)
	var inv := map_node._menu as MapMenus.Inventory
	await _press(0, InputFrame.NEXT)
	var view := map_node._menu_view as InventoryView
	check(inv.tab == MapMenus.Inventory.Tab.LOOKS and inv.wearing_look(inv.sel) and view._pages[1].visible
		and view._preview_box.visible, "RB turns to Looks, with the cursor on the look you're wearing")
	var p0: MapPlayer = map_node.players[0]
	var friend := Session.color_index_of(1)
	inv.sel = friend
	await _press(0, J)
	check(Session.color_index_of(0) != friend, "a colour a friend wears is theirs")
	inv.sel = 18  # Silver
	await _press(0, J)
	var card: Hud.Chip = map_node.hud._chips_by_slot[0]
	check(Session.color_index_of(0) == 18 and p0.color == 18 and p0.sprite.material_override == SpriteLibrary.material_3d(18, p0.costume)
		and card._color == Session.look_color(18), "wearing Silver repaints you on the map and on your card")
	var own := {color = Color(0.2, 0.9, 0.5), metallic = 1.0, roughness = 0.2, emissive = 0.0, name = "Mint Chrome"}
	inv._wear_look({look = own, saved = true})
	check(Session.color_index_of(0) >= Session.COLORS.size() and Session.look_name(p0.color) == "Mint Chrome"
		and Session.roster[0].look.name == "Mint Chrome", "a saved look gets its own colour index past the presets")
	await _press(0, InputFrame.NEXT)
	check(inv.tab == MapMenus.Inventory.Tab.HATS, "...then Hats")
	var o: Dictionary = Session.owned_of(0).duplicate(true)
	o.hats = ["cone"]
	Session.set_owned(0, o)
	var cone := Hats.index_of("cone")
	inv.sel = inv.hats().find(cone)
	await _press(0, J)
	check(Session.hat_of(0) == cone and p0.hat == cone, "wearing a hat you own puts it on")
	var locked := -1
	for h in Hats.count():
		if not inv.can_wear(h):
			locked = h
			break
	if locked >= 0:
		inv.sel = inv.hats().find(locked)
		await _press(0, J)
		check(Session.hat_of(0) == cone and inv.how_to_get(locked).begins_with("Get it from"),
			"a hat you don't have stays off, and says how to get it")
	await _press(0, InputFrame.NEXT)
	o = Session.owned_of(0).duplicate(true)
	o.costumes = ["ninja"]
	Session.set_owned(0, o)
	inv.sel = inv.costumes().find("ninja")
	await _press(0, J)
	check(inv.tab == MapMenus.Inventory.Tab.COSTUMES and Session.costume_of(0) == "ninja" and p0.costume == "ninja"
		and (p0.sprite.material_override as ShaderMaterial).get_shader_parameter(&"costume_on") == true,
		"...then Costumes: wear one you own, on the map")
	inv.sel = inv.costumes().find("knight")
	await _press(0, J)
	check(Session.costume_of(0) == "ninja" and inv.how_to_get_costume("knight").begins_with("Get it from"),
		"...but not one still at the shop")
	inv.sel = 0
	await _press(0, J)
	check(Session.costume_of(0) == "" and p0.costume == "", "...and none takes it off")
	await _press(0, InputFrame.NEXT)
	o = Session.owned_of(0).duplicate(true)
	o.trails = ["hearts"]
	Session.set_owned(0, o)
	inv.sel = inv.trails().find("hearts")
	await _press(0, J)
	check(inv.tab == MapMenus.Inventory.Tab.TRAILS and Session.trail_of(0) == "hearts", "...and Trails: wear one you've bought")
	inv.sel = inv.trails().find("rainbow")
	await _press(0, J)
	check(Session.trail_of(0) == "hearts", "...but not one still at the shop")
	var trail := p0.get_node_or_null(^"Trail") as MapTrail
	check(trail != null and trail.kind == "hearts" and view._preview_trail != null and view._preview_trail.kind == "rainbow"
		and view._preview_trail.preview_speed > 0.0,
		"you wear it on the map too, and the try-on figure trails the one under the cursor")
	var home := p0.global_position
	trail._last = home + Vector3(0.0, -MapPlayer.FEET + MapTrail.DROP_Y, 0.0)
	var n: int = trail._dots.size()
	p0.global_position = home + Vector3(0.8, 0.0, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame  # (emitted before the frame's _process calls)
	check(trail._dots.size() > n and (trail._dots.back()[3] as Sprite3D).visible
		and (trail._dots.back()[3] as Sprite3D).material_override == Vfx.sheet_material(str(Trail.info().path), false, -1,
		Vfx.View.BILLBOARD), "walking the map drops the same bits, as billboards")
	p0.global_position = home
	p0.set_trail("paint")
	var paint := p0.get_node(^"Trail") as MapTrail
	paint._drop(home, p0)
	var splat := paint._dots.back()[3] as Sprite3D
	check(paint.kind == "paint" and splat.axis == Vector3.AXIS_Y and splat.material_override
		== Vfx.sheet_material(str(Trail.info().path), false, p0.color, Vfx.View.FLAT),
		"paint lies flat on the map's ground, in your look")
	p0.set_trail("afterimage")
	var ghost := p0.get_node(^"Trail") as MapTrail
	ghost._drop(home, p0)
	check((ghost._dots.back()[3] as Sprite3D).texture is AtlasTexture
		and (ghost._dots.back()[3] as Sprite3D).material_override == MapTrail._silhouette_material(),
		"the afterimage copies your figure's billboard")
	await _press(0, InputFrame.NEXT)
	var keep_parade: Dictionary = Session.parade.duplicate(true)
	Session.parade.erase(0)
	o = Session.owned_of(0).duplicate(true)
	o.pets = [3, 20]
	Session.set_owned(0, o)
	inv.sel = 20
	await _press(0, J)
	check(inv.tab == MapMenus.Inventory.Tab.PETS and Session.parade.get(0, []) == [20]
		and Session.pets_of(0).size() == 2 + Followers.STARTERS.size() and map_node.followers._lines.has(p0)
		and view._pet_view != null and view._pet_view.visible and not view._preview.visible,
		"...then Pets: bring a sprout you've met along, and it follows you on the map")
	inv.sel = 7
	await _press(0, J)
	check(Session.parade.get(0, []) == [20] and inv.pet_name(7) == Followers.NAMES[7] and not inv.owns_pet(7), "one you haven't met shows its name, but isn't yours")
	inv.sel = 20
	await _press(0, J)
	check(Session.parade.get(0, []).is_empty() and not map_node.followers._lines.has(p0)
		and (Session.owned_of(0).pets_on as Array).is_empty(), "...and Jump again sends it home")
	Session.parade = {0: range(3, 3 + Followers.MAX_PER_PLAYER)}
	inv.sel = 20
	await _press(0, J)
	check((Session.parade[0] as Array).size() == Followers.MAX_PER_PLAYER, "twelve follow you at most")
	Session.parade = keep_parade
	await _press(0, InputFrame.NEXT)
	check(inv.tab == MapMenus.Inventory.Tab.FAVS, "after Pets: Favourites")
	_awards_tests()
	var col := Collectables.list(0)
	var named := true
	for e in col:
		var fine: bool = str(e.name) != "" and (str(e.desc) != "" or e.has("pay")) and e.icon is Texture2D
		named = named and fine
		if not fine:
			print("  (no picture or words: %s)" % e.name)
	check(named, "...each with its name, description and picture, found or not")
	var amounts := {}
	var seeds_right: bool = MapScreen.LAYOUT.size() == Session.WORLDS.size() + 1 and MapScreen.LAYOUT.keys()[-1] == MapScreen.SANCTUARY
	for w in Session.WORLDS.size():
		var isle: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MapScreen.LAYOUT.keys()[w]))
		var there := (isle.entities as Array).filter(func(e) -> bool: return e is Dictionary and str(e.get("type", "")) == "seed").size()
		seeds_right = seeds_right and there >= 20 and there <= 30
		amounts[there] = true
	check(seeds_right and amounts.size() >= 4, "every island has its own number of seeds, 20 to 30 (%s)" % str(amounts.keys()))
	var fv: Array = MapFaith.FORGIVEN
	var said := Voice.clips("Ann is forgiven. %s. %s" % [fv[1], fv[0]], ["Ann"])
	var all_there := not said.is_empty()
	for c in said:
		all_there = all_there and ResourceLoader.exists(Voice.DIR + c)
	check(all_there and said.size() >= 3 and Voice.clips("zebra quantum pancake", ["Ann"]).is_empty(),
		"the read-aloud voice has a recording for every sentence of a line (%d clips), and none for words it never says" % said.size())
	await _press(0, InputFrame.NEXT)
	check(inv.tab == MapMenus.Inventory.Tab.POWERS, "the tabs wrap round to Power-ups")
	await _press(0, InputFrame.BACK)
	Session.roster[0] = keep[0]
	Session.owned = keep[1]
	map_node.on_cosmetics_changed(0)


## The Achievements menu: goals, achievements, everything to find, and faith (what The Book had), a tab each.
func _awards_tests() -> void:
	var aw := Awards.new(map_node, 0)
	var col := Collectables.list(0)
	var goals := col.filter(func(e: Dictionary) -> bool: return e.has("pay")).size()
	check(map_node._pause_options().has("Achievements") and map_node._pause_options().has("The Good News") == (map_node.faith != null) and not map_node._pause_options().has("The Book")
		and not MapMenus.Inventory.TAB_NAMES.has("Collectables"), "the Achievements menu is in the pause menu, and The Book's in it now")
	var view: AwardsView = aw.make_view()
	map_node.hud.add_child(view)
	var seen := {}
	var parts := Vector2i.ZERO
	for t in Awards.TABS.size():
		check(aw.tab == t and aw.count() > 0, "...its %s tab" % Awards.TABS[t][0])
		for k: int in aw.items():
			check(not seen.has(k), "(%s is under two tabs)" % col[k].name) if seen.has(k) else seen.set(k, true)
		for r: Rect2 in [Rect2(0, 0, 1920, 1080), Rect2(960, 0, 960, 540), Rect2(0, 540, 640, 540)]:
			view.fit(r)
			aw.sel = aw.count() - 1
			view._jump = true
			view.refresh()
			await ticks(3)
			view._process(0.0)
			var card := Rect2(view.position + view._card.position, view._card.size * view._card.scale)
			check(r.encloses(card) and card.size.x > r.size.x * 0.4, "...%s: all of it inside its player's part of the screen (%s in %s)" % [Awards.TABS[t][0], card, r])
			if t != Awards.GOALS:
				var page: Dictionary = view._pages[t]
				var box: Control = page.cells[aw.items()[aw.sel]].box
				check((page.scroll as Control).get_global_rect().grow(1.0).encloses(box.get_global_rect()), "...%s: the one under the cursor is in view (%s in %s)"
					% [Awards.TABS[t][0], box.get_global_rect(), (page.scroll as Control).get_global_rect()])
		aw.step(InputFrame.make(0, 0, 0, InputFrame.NEXT))
	var back := aw.tab  # (round to the first again)
	for t in Awards.TABS.size():  # (all in one go: the checks running alongside get things too)
		aw.tab = t
		if t != Awards.GOALS:
			parts += aw.progress()
	aw.tab = back
	check(back == 0 and seen.size() == col.size() and goals == 6 and parts == Collectables.progress(0),
		"...they share everything out between them: %d things, %d goals, %d of %d" % [seen.size(), goals, parts.x, parts.y])
	# up, down and along: a section starts a new line, and a tap goes where it's tapped
	aw.tab = Awards.FAITH
	aw.sel = 1
	aw.step(InputFrame.make(0, 0, 1, 0))
	check(col[aw.items()[aw.sel]].group == "Fruit of the Spirit" and str(col[aw.items()[aw.sel]].name) == "Fruit: " + str(MapFaith.FRUITS[1][0]), "down from the Armor of God is the fruit under it")
	var all_there := true
	for to: int in [0, 5, 6, 14, 15, aw.count() - 1]:
		var at := aw.sel
		for s: Vector3 in aw.way_to(to):
			at = aw.moved(at, int(s.x), 0) if s.x != 0.0 else aw.moved(at, 0, int(s.y))
		all_there = all_there and at == to
	check(all_there, "...and the presses a tap makes end on what's tapped")
	check(aw.step(InputFrame.make(0, 0, 0, InputFrame.BACK)), "...and Back closes it")
	view.free()
	# what's only earned: costumes and trails too
	var kinds := {}
	var real := true
	for a: Array in Achievements.LIST:
		var w := Achievements.reward(a)
		kinds[w[0]] = int(kinds.get(w[0], 0)) + 1
		real = real and Achievements.reward_icon(a).get("texture") is Texture2D and (w[0] == "hat" or Achievements.gives(w[0], w[1]) == a) \
			and (w[0] != "costume" or Costumes.ids().has(w[1])) and (w[0] != "trail" or MapMenus.TRAILS.has(w[1]))
	check(real and int(kinds.get("costume", 0)) >= 12 and int(kinds.get("trail", 0)) >= 12, "achievements unlock costumes and trails too, each just one's (%s)" % kinds)
	var shop := MapMenus.Shop.new(map_node, 0)
	var sold := false
	for k: String in shop._category_items:
		for it: Array in shop._category_items[k].items:
			sold = sold or not Achievements.gives(str(it[0]), str(it[1])).is_empty()
	check(not sold, "...and the shop doesn't sell those")
	var same := true
	for c in shop._category_ids.size():
		shop._category = c
		for at in shop._current_items().size():
			shop.sel = at
			same = same and shop._window(shop._rows()) == shop._window(shop._current_items().map(func(it: Array) -> String: return shop._row(it)))
	check(same, "...its rows on screen are the same worked out alone as with all the rest")
	var keep := Achievements.done.duplicate()
	Achievements.done.erase("clear_10")
	var had := Session.owns_costume(0, "explorer")
	Achievements.done["clear_10"] = true
	check(not had and Session.owns_costume(0, "explorer") and Session.owns_costume(1, "explorer") and Session.costumes_of(0).has("explorer"),
		"...earned, everyone playing can wear it")
	Achievements.done = keep


## Read aloud: one line at a time, in turn, its words up till it's been read.
func _voice_tests() -> void:
	print("== read aloud, in turn")
	Voice.stop()
	var was: Variant = Session.settings.get("read_aloud", true)
	Session.settings["read_aloud"] = true
	var fv: Array = MapFaith.FORGIVEN
	var a := Voice.say("%s. %s" % [fv[1], fv[0]])
	var b := Voice.say(GoodNews.spoken(0))
	check(a > 0 and b > a and not Voice.done(a) and not Voice.done(b) and Voice._lines[0].id == a and not Voice._lines[1].started,
		"two things to read: the second waits for the first")
	check(Voice.say(GoodNews.spoken(0)) == b, "...the same words again aren't read twice")
	var hud: Hud = map_node.hud
	hud.flash_read("Read me", GoodNews.spoken(0), 0.5)
	for i in 5:
		hud.flash("note %d" % i, 1.0)
	for i in 90:
		await get_tree().process_frame
	var up := func() -> Array: return hud._toasts.get_children().filter(func(t: Node) -> bool: return t.get("text") == "Read me" and not t.leaving)
	check(up.call().size() == 1, "...its words stay up while it waits its turn, whatever else pops up")
	Voice._finish()
	check(Voice.done(a) and not Voice.done(b) and Voice._lines[0].id == b and Voice._lines[0].started, "...the first is read: the next begins")
	Voice._finish()
	for i in 100:
		await get_tree().process_frame
	check(Voice.done(b) and up.call().is_empty(), "...and once it's been read they go")
	var p1 := Voice.say(GoodNews.spoken(0), "book")
	var p2 := Voice.say(GoodNews.spoken(1), "book")
	check(Voice.done(p1) and not Voice.done(p2) and Voice._lines.size() == 1, "a page turned is read at once, not after the last one")
	Voice.stop("book")
	check(Voice._lines.is_empty(), "...and the book shut, it stops")
	Session.settings["read_aloud"] = false
	check(Voice.say("Hello.") == 0 and Voice.done(0), "read-aloud off: nothing waits on it")
	Session.settings["read_aloud"] = was


## A level cleared for the first time: what it opened starts grey and locked, its trail and colours come back in a scene.
func _unlock_tests() -> void:
	print("== places locked and unlocked")
	var keep := [Session.stats.duplicate(true), Session.seen_maps.duplicate(true), Session.map_path, Session.map_return.duplicate(true)]
	Session.map_path = "res://maps/world_1.json"
	Session.stats.clear()
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	Session.map_return = {}
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(10)
	var md: MapData = map_node.map
	var hedges := md.props.filter(func(pr: Dictionary) -> bool: return pr.type == "hedge")
	var stuck := hedges.filter(func(pr: Dictionary) -> bool:
		var at := md.cell_top(Vector2i(int(pr.cell[0]), int(pr.cell[1])))
		return not map_node.collide.clear_at(at.x, at.y + 0.4, at.z, 0.7))
	check(hedges.size() > 10 and stuck.is_empty(), "the big hedges are leaves: walked through (%d, %d solid)" % [hedges.size(), stuck.size()])
	var first := {}
	var next := {}
	for n: Dictionary in md.nodes:
		if str(n.get("type", "")) == "level" and md.is_unlocked(n) and not md.is_cleared(n):
			Session.stats[str(n.level)] = {"clears": 1}  # (what it would open, cleared)
			var op: Array = md.opened_by(str(n.id)).filter(func(o: Dictionary) -> bool: return str(o.get("type", "")) == "level")
			Session.stats.erase(str(n.level))
			if not op.is_empty():
				first = n
				next = op[0]
				break
	check(not first.is_empty() and not md.is_unlocked(next), "World 1 has a level that opens another (%s, %s)" % [first.get("id"), next.get("id")])
	if first.is_empty():
		return
	var grey := func(id: String) -> int:
		var n := 0
		for part: Node3D in map_node._places[id].parts:
			for mi: Node in [part] + part.find_children("*", "MeshInstance3D", true, false):
				n += int(mi.has_meta(&"lit"))
		return n
	check(grey.call(str(next.id)) > 0 and grey.call(str(first.id)) == 0 and (map_node._places[str(next.id)].label as Label3D).text == "?",
		"a level not open yet is all grey, its name a ? (%d parts); an open one's in colour" % grey.call(str(next.id)))
	var lp: MapPlayer = map_node.players[0]
	var lp_at := lp.global_position
	lp.global_position = md.cell_top(md.node_cell(next)) + Vector3(0, MapPlayer.FEET, 0)
	lp.velocity = Vector3.ZERO
	await ticks(8)
	var its_name := str((Content.json(str(next.level)) as Dictionary).get("name", ""))
	check(its_name != "" and map_node._card_level.visible and map_node._card_level.words().contains(its_name) and map_node._card_level.words().contains("Locked"),
		"a locked level's card still says its title (%s)" % map_node._card_level.words())
	lp.global_position = lp_at
	await ticks(3)
	check(MapBuilder.path_colour(next, false).s < 0.12 and MapBuilder.path_colour(next, true).s > 0.2, "...and so is the way to it")
	Session.stats[str(first.level)] = {"clears": 1}
	Session.map_return = {"map": "res://maps/world_1.json", "node": str(first.id), "first": true}
	Session.skip_intros = false
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(5)
	md = map_node.map
	check(map_node._opening_t > 0.0 and map_node._fresh.has(str(next.id)) and md.is_unlocked(md.node(str(next.id))) and grey.call(str(next.id)) > 0,
		"the level cleared: a scene shows what it opened, grey still as it starts")
	var at: Vector3 = map_node.players[0].global_position
	cur[0] = Vector3(1, 0, 0)
	var long := int(map_node._opening_t * 60.0) + 20
	await ticks(60)
	for i in 6:  # (mashing Jump doesn't skip it)
		cur[0] = Vector3(1, 0, InputFrame.JUMP if i % 2 == 0 else 0)
		await ticks(6)
	check(map_node._opening_t > 0.0, "...that tapping Jump doesn't skip")
	cur[0] = Vector3(1, 0, 0)
	await ticks(long / 2 - 96)
	check(map_node.players[0].global_position.distance_to(at) < 0.3, "...everyone holds still for it")
	cur[0] = Vector3.ZERO
	await ticks(long - long / 2)
	var door: Dictionary = map_node._node_vis.get(str(next.id), {})
	check(map_node._opening_t == 0.0 and grey.call(str(next.id)) == 0 and (map_node._places[str(next.id)].label as Label3D).text != "?"
		and (door.get("door") as Node3D).visible, "...and ends with its door open, in colour, with its name")
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(5)
	check(map_node._opening_t == 0.0 and grey.call(str(next.id)) == 0, "...once only")
	Session.skip_intros = true
	Session.stats = keep[0]
	Session.seen_maps = keep[1]
	Session.map_path = keep[2]
	Session.map_return = keep[3]


## Pause Settings, fast travel, and map cards.
## The bottom-left button hints never run under the player cards: on a phone's narrow screen with three
## players they lift above the bottom row (and only that row: never up to the top one, with ten).
func _hint_tests() -> void:
	var root := get_tree().root
	var was_size := root.size
	var was_k := root.content_scale_factor
	root.size = Vector2i(1480, 684)
	root.content_scale_factor = 1.5
	for n in [3, 10]:
		var roster: Array = []
		for i in n:
			roster.append({slot = i, color = i})
		map_node.hud.roster_cards(roster)
		await ticks(8)
		var hint: Control = map_node._hint_plate
		var r := hint.get_global_rect()
		var clear := true
		for c: Variant in map_node.hud._chips_by_slot.values():
			clear = clear and not (c as Control).get_global_rect().grow(-1.0).intersects(r)
		var view := hint.get_viewport_rect().size
		check(clear and r.position.y > view.y * 0.5, "the island's button hints clear of %d players' cards, still at the bottom (%s)" % [n, str(r)])
	root.size = was_size
	root.content_scale_factor = was_k
	map_node.hud.roster_cards(Session.roster)
	await ticks(8)


func _qol_tests() -> void:
	map_node.input_provider = _provider
	map_node._open_pause(0)
	check(map_node._pause_options().has("Controls"), "the map pause menu includes rebindable controls")
	map_node._pause_sel = map_node._pause_options().find("Controls")
	await _press(0, J)
	check(map_node._controls_open and map_node._rebind != null
		and map_node._rebind.lines().has("Map directions are movement-only; jump, crouch and pound use separate bindings."),
		"the map Controls page explains its directional-only movement")
	check(map_node._rebind.lines().has("Hold Grab to call for a throw: teammates' throws lock on to you, and you catch them."),
		"the map Controls page documents catching, passing and the throw preview")
	await _press(0, InputFrame.BACK)
	check(not map_node._controls_open and map_node._paused, "Back returns from Controls to the map pause menu")
	check(map_node._pause_options().has("The Good News") == (map_node.faith != null), "an island's pause menu has the Good News")
	map_node._pause_run("The Good News")
	await ticks(2)
	var gn: Variant = map_node._menu
	check(gn is GoodNews and str(gn.lines()[0]).begins_with("God loves you"), "the pause menu opens the Good News")
	for i in GoodNews.PAGES.size():
		var said := Voice.clips(GoodNews.spoken(i))
		check(not said.is_empty(), "...page %d is read in the recorded voice (%d lines)" % [i + 1, said.size()])
		map_node._draw_map_menu()
		var pn: MenuPanel = map_node.hud._panel
		check(not pn.scrolled and pn.row_text(2) != "" and pn.row_text(4) != "", "...page %d's words and verse are all shown" % (i + 1))
		if i < GoodNews.PAGES.size() - 1:
			await _press(0, J)
	check(gn.sel == GoodNews.PAGES.size() - 1, "...a button turns its pages, to the last")
	await _press(0, J)
	check(map_node._menu == null, "...and Amen closes it")
	if not map_node._paused:
		map_node._open_pause(0)
	map_node._pause_sel = map_node._pause_options().find("Settings")
	await _press(0, J)
	check(map_node._settings_open, "the map's pause menu opens Settings")
	await _press(0, InputFrame.BACK)
	check(not map_node._settings_open and map_node._paused, "...and Back goes back to the pause menu")
	map_node._pause_sel = map_node._pause_options().find("Resume")
	await _press(0, J)
	check(not map_node._paused, "...and Resume closes the menu")

	# Fast travel: P1 HOLDS LB / RB (a ring fills) - a tap's nothing, RB being a pad's Grab too
	var at_1: String = map_node._nearest_node(map_node.players[0].global_position)
	await _press(0, InputFrame.NEXT)
	await ticks(10)
	check(map_node._beam == 0 and map_node._nearest_node(map_node.players[0].global_position) == at_1 and map_node._travel_t == 0.0,
		"a tap of RB doesn't fast travel (it's a pad's Grab too)")
	await _hold(1, InputFrame.NEXT, 70)
	check(map_node._beam == 0 and map_node._nearest_node(map_node.players[0].global_position) == at_1,
		"only P1 can fast travel (P2 holding RB does nothing)")
	var keep_unl := Session.unlocked
	var keep_path: String = map_node.map.path
	map_node.map.path = "res://maps/world_1.json"  # (the fixture plays World 1's part in the campaign here)
	Session.unlocked = 1
	await _hold(0, InputFrame.NEXT, 70)
	check(map_node._beam == 0 and get_tree().current_scene == map_node, "with only World 1 open, holding RB goes nowhere (it says to clear it)")
	Session.unlocked = 8  # (World 2's first level open)
	cur[0] = Vector3(0, 0, InputFrame.NEXT)
	await ticks(30)
	check(map_node._travel_ring.modulate.a > 0.5 and map_node._travel_ring.value > 0.2 and map_node._travel_ring.value < 0.9,
		"holding RB fills the ring on the HUD (%.2f)" % map_node._travel_ring.value)
	await ticks(32)
	check(map_node._beam == map_node.Beam.UP and map_node._beam_world == "res://maps/world_2.json",
		"...and when it's full, everyone beams off to the next world (%s)" % map_node._beam_world)
	map_node._beam = map_node.Beam.NONE  # (the test stays on this map)
	map_node._beam_world = ""
	for q: MapPlayer in map_node.players:
		q.beam_k = 0.0
	cur[0] = Vector3.ZERO
	await ticks(3)
	check(map_node._travel_ring.modulate.a == 0.0, "...and letting go hides the ring")
	check(map_node.open_worlds() == [0, 1], "the open worlds: the ones whose first level's unlocked")
	Session.unlocked = keep_unl
	map_node.map.path = keep_path

	# a map of your own (not the campaign's): the hold hops the group between its open spots, as ever
	Session.map_test = true
	await _hold(0, InputFrame.NEXT, 62)
	await ticks(34)
	check(map_node._beam == map_node.Beam.FLY and map_node.players.all(func(q: MapPlayer) -> bool: return q.beam_k > 0.99),
		"P1's RB beams everyone out...")
	await ticks(70)
	check(map_node._beam == 0 and map_node.players.all(func(q: MapPlayer) -> bool: return q.beam_k == 0.0),
		"...and back down at the next spot")
	var to_id: String = map_node._nearest_node(map_node.players[0].global_position)
	var to_c: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node(to_id)))
	check(to_id != at_1 and map_node.map.is_unlocked(map_node.map.node(to_id)) and map_node.players.all(func(q: MapPlayer) -> bool:
		return q.grounded() and Vector2(q.global_position.x - to_c.x, q.global_position.z - to_c.z).length() < 5.0),
		"RB hops everyone to the next open node (%s -> %s)" % [at_1, to_id])
	var pals: Array = map_node.find_child("MapFollowers", false, false).get_children()
	check(pals.size() == 2 and pals.all(func(s: Node3D) -> bool:
		return Vector2(s.global_position.x - map_node.players[0].global_position.x, s.global_position.z - map_node.players[0].global_position.z).length() < 2.0),  # (flat: the pad they hop to is raised, its huddle may be round its foot)
		"rescued sprouts travel with their leader")
	await _hold(0, InputFrame.PREV, 62)
	await ticks(100)
	check(map_node._nearest_node(map_node.players[0].global_position) == at_1, "LB hops back")
	Session.map_test = false

	# the level card counts sprouts
	map_node._card_for = ""
	var n11: Dictionary = map_node.map.node("1-1")
	map_node.players[0].global_position = map_node.map.cell_top(map_node.map.node_cell(n11)) + Vector3(0, 1.2, 0)
	await ticks(30)
	check(map_node._card_level.visible and map_node._card_level.words().contains("SPROUTS"),
		"a level's card shows its sprouts rescued (%s)" % map_node._card_level.words())
	check(map_node._card_level.find_child("Boss", true, false) == null, "...and no boss's sign on one without")
	check(map_node._card_level.find_child("Flat", true, false) != null and not Session.is_three_d_level("res://levels/w1_1.json") and Session.is_three_d_level("res://levels/west_run_3d.json"), "a 2D level's card says 2D")
	map_node._card_level.set_place("Blob King's Glade", {number = "1-5", boss = true, solid = true})
	check(map_node._card_level.find_child("Solid", true, false) != null, "...and a 3D one's 3D")
	check(map_node._card_level.find_child("Boss", true, false) != null and not map_node._card_level.words().contains("BOSS"), "a boss's has its sign instead of the word")

	# continue where you left off (reads only: nothing is saved while testing)
	Session.persist = true
	Session.last_spot = {"map": "res://maps/world_1.json", "node": "1-2"}
	var keep_unlocked := Session.unlocked
	Session.unlocked = 4
	check(Session.continue_level() == 1 and Session.continue_return("res://maps/world_1.json").get("node", "") == "1-2"
		and Session.continue_return("res://maps/world_2.json").is_empty(), "the lobby starts on the last level played, the map at its node")
	Session.unlocked = 1
	check(Session.continue_level() == 0, "...unless that level isn't unlocked")
	Session.unlocked = keep_unlocked
	Session.last_spot = {}
	Session.persist = false


## Couch drop in / out on the map: a new controller beams in beside P1 (the
## Power-ups tab shows a Join card meanwhile), and Spin twice there drops out.
func _drop_in_tests() -> void:
	check(not map_node.can_drop_in(), "no drop in while inputs come from elsewhere (online, tests)")
	map_node.input_provider = Callable()
	check(map_node.can_drop_in(), "...but offline couch play can")
	var p0: MapPlayer = map_node.players[0]
	var n: int = map_node.players.size()
	var p2: MapPlayer = map_node.drop_in(102)
	map_node.input_provider = _provider
	check(map_node.players.size() == n + 1 and Session.roster.size() == n + 1 and p2.slot == n,
		"a new controller drops in as the next player")
	check(p2.global_position.distance_to(p0.global_position) < 2.0, "...popping up beside P1")
	var colours := {}
	for e in Session.roster:
		colours[int(e.color)] = true
	check(colours.size() == Session.roster.size(), "...in a colour nobody else is wearing")
	await ticks(45)  # (landed)
	await _press(n, InputFrame.STORAGE)
	var inv := map_node._menu as MapMenus.Inventory
	check(inv != null and inv.owner_slot() == n, "the new player opens their own inventory")
	inv.tab = MapMenus.Inventory.Tab.POWERS
	await _press(n, InputFrame.SPIN)
	check(map_node.players.size() == n + 1 and inv.drop_ask > 0, "Spin once in the Power-ups tab asks first")
	await _press(n, InputFrame.SPIN)
	check(map_node.players.size() == n and Session.roster.size() == n and map_node._menu == null, "...twice drops them out")
	check(not is_instance_valid(p2) or p2.is_queued_for_deletion(), "...and they leave the map")


## Bots on the map: signals, and a lift when you ask.
func _foe(type: String, at: Vector3, entity := {}) -> MapEnemies.Foe:
	var node := MapEnemies.make_sprite(type, map_node.map.theme)
	map_node.add_child(node)
	return map_node.enemies.spawn(type, at, node, entity, "test#%s" % type)


## The Twin Berry in 3D (MapTwins): copies that do what you do, fight and collect for you, pop at a hit, and stand in for you.
func _twin_tests() -> void:
	print("== Twin Berry on the map")
	var p: MapPlayer = map_node.players[0]
	var tw: MapTwins = map_node.twins
	var keep := [Session.map_powers.duplicate(true), Session.next_powers.duplicate(true), p.global_position]
	var home := p.global_position
	Session.map_powers = {}
	Session.next_powers = {}
	p.invuln = 0.0
	p.bubble = false
	await ticks(30)
	_map_coin("powerup", p.global_position, {"power": "twin"})
	await ticks(3)
	check(tw.all.size() == 1 and not p.has_power("twin") and not Session.queued(0).has("twin"), "a Twin Berry makes a copy, not a held power-up (%d)" % tw.all.size())
	if tw.all.is_empty():
		return
	var t := tw.all[0]
	check(t.twin_of == p and t.tag.text == "" and t.global_position.distance_to(p.global_position) < 2.0 and not map_node.players.has(t),
		"...beside you, without your name tag (%.2f away)" % t.global_position.distance_to(p.global_position))
	await ticks(40)
	var a := p.global_position
	var b := t.global_position
	cur[0] = Vector3(0, 1, 0)
	await ticks(25)
	cur[0] = Vector3.ZERO
	var went := p.global_position - a
	check(went.length() > 0.5 and (t.global_position - b - went).length() < 0.6, "it runs as you run (%s, %s)" % [went, t.global_position - b])
	await ticks(20)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(4)
	check(not p.grounded() and not t.grounded() and t.velocity.y > 0.0, "...jumps as you jump")
	cur[0] = Vector3.ZERO
	await ticks(70)
	Session.queue_power(0, "speed")
	await ticks(2)
	check(t.has_power("speed"), "...and has your power-ups")
	for i in 5:
		Session.queue_power(0, "twin")
	await ticks(2)
	check(tw.of(p).size() == Tuning.MAX_TWINS, "up to %d copies (%d)" % [Tuning.MAX_TWINS, tw.of(p).size()])
	Session.next_powers[0] = ["speed"]
	await ticks(45)
	var coins := Session.coins_of(0)
	_map_coin("coin", t.global_position)
	await ticks(2)
	check(Session.coins_of(0) > coins, "a copy's coin goes in your wallet")
	var w := _foe("walker", t.global_position + Vector3(0, -MapPlayer.FEET, 0))
	t.global_position = w.at + Vector3(0, 2.4, 0)
	t.velocity = Vector3.ZERO
	t.invuln = 1.0
	for i in 60:
		await ticks(1)
		if not w.alive or w.state == MapEnemies.State.DYING:
			break
	check(not w.alive or w.state == MapEnemies.State.DYING, "a copy stomps an enemy")
	for f in map_node.enemies.foes:
		f.node.queue_free()
	map_node.enemies.foes.clear()
	await ticks(40)
	var n := tw.all.size()
	t = tw.all[0]
	t.invuln = 0.0
	map_node.hurt_player(t, t.global_position + Vector3.RIGHT)
	check(tw.all.size() == n - 1 and not tw.all.has(t) and not p.bubble and p.has_power("speed"), "a hit pops just that copy")
	Session.map_powers = {}
	Session.next_powers = {}
	await ticks(2)
	p.invuln = 0.0
	n = tw.all.size()
	map_node.hurt_player(p, p.global_position + Vector3.RIGHT)
	check(not p.bubble and tw.all.size() == n - 1, "knocked out, a copy stands in for you (%d left)" % tw.all.size())
	p.bonk_t = 0.0
	await ticks(2)
	n = tw.all.size()
	p.global_position += Vector3(9, 0, 0)
	await ticks(2)
	check(n > 0 and tw.all.size() == n and tw.all.all(func(q: MapPlayer) -> bool: return q.global_position.distance_to(p.global_position) < 3.0), "taken somewhere, they come too")
	tw.keep()
	check((Session.map_powers.get(0, []) as Array).count("twin") == n, "...and along to the next level (%d)" % n)
	Session.map_powers = {}
	p.bubble = true
	await ticks(2)
	check(tw.all.is_empty(), "in a bubble, no copies")
	p.bubble = false
	p.global_position = home
	p.velocity = Vector3.ZERO
	p.invuln = 0.0
	Session.map_powers = keep[0]
	Session.next_powers = keep[1]
	await ticks(20)


## The Catalog's enemies, alive on the map.
func _enemy_tests() -> void:
	print("== enemies on the map")
	var missing: Array = []
	for type: String in Catalog.TYPES:
		var group := str(Catalog.TYPES[type].get("group", ""))
		if (group == "Enemies" or type.begins_with("boss_")) and not MapEnemies.is_enemy(type) and not type in ["ball", "arena"]:
			missing.append(type)
	check(missing.is_empty(), "every enemy in the Catalog has a brain on the map (missing %s)" % str(missing))
	var no_art: Array = []
	for type: String in MapEnemies.KINDS:
		if not Art.has_sprite(MapEnemies.sheet_of(type, "meadow")):
			no_art.append(type)
	check(no_art.is_empty(), "...and its sprite sheet (%s)" % str(no_art))

	var p: MapPlayer = map_node.players[0]
	var ground := p.global_position
	var near := func(off: Vector3) -> Vector3:
		var at := ground + off
		at.y = map_node.map.height_at(map_node.map.cell_of(at).x, map_node.map.cell_of(at).y) * MapData.STEP
		return at
	var reset := func() -> void:
		for f in map_node.enemies.foes:
			f.node.queue_free()
		map_node.enemies.foes.clear()
		for s in map_node.enemies.shots:
			s.node.queue_free()
		map_node.enemies.shots.clear()
		p.invuln = 0.0
		p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
		p.bonk_t = 0.0
		p.global_position = ground
		p.velocity = Vector3.ZERO
	var w := _foe("walker", near.call(Vector3(5, 0, 0)))
	var x0 := w.at.x
	await ticks(30)
	check(absf(w.at.x - x0) > 0.2, "a walker walks")
	reset.call()

	# a stomp
	var s0 := float(Achievements.stats.get("stomps", 0))
	w = _foe("walker", near.call(Vector3.ZERO))
	w.speed = 0.0
	p.global_position = w.at + Vector3(0, w.tall + MapPlayer.FEET + 0.1, 0)
	p.velocity = Vector3(0, -2.0, 0)
	await ticks(4)
	check(not w.alive, "a stomp beats it")
	check(p.velocity.y > 0.0, "...and bounces you off")
	check(float(Achievements.stats.get("stomps", 0)) > s0, "...and counts as a stomp")
	await ticks(50)
	reset.call()

	# a touch hurts, and costs the newest power-up first
	Session.map_powers[0] = ["speed", "jump"]
	Session.next_powers.erase(0)
	var sp := _foe("spiky", near.call(Vector3(0.4, 0, 0)))
	sp.speed = 0.0
	await ticks(3)
	check(p.invuln > 0.0 and p.bonk_t > 0.0, "touching it hurts: knocked back, dazed")
	check(Session.map_powers[0] == ["speed"], "...and costs your newest power-up (%s)" % str(Session.map_powers[0]))
	Session.map_powers.erase(0)
	var was := p.invuln
	await ticks(5)
	check(p.invuln < was and p.invuln > 0.0, "...then you blink for a moment")
	reset.call()

	# a spin, and what it can't beat: as in a level, with the "spin_kills" rule off a spin knocks it back and
	# takes SPIN_HITS of them (a small one: two)
	w = _foe("walker", near.call(Vector3(1.2, 0, 0)))
	w.speed = 0.0
	var tough := _foe("spiky", near.call(Vector3(-1.2, 0, 0)))
	tough.speed = 0.0
	var w_at := w.at
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(w.alive and w.chips == 1 and w.state == MapEnemies.State.STUNNED and tough.alive,
		"a spin knocks a walker back, dazed (one of its two), not a spiky")
	await ticks(10)
	check(MapEnemies._flat(w.at - w_at) > 0.2, "...shoved away from you")
	await ticks(20)
	w.at = w_at
	p.global_position = ground
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(not w.alive, "...and the second spin knocks it out")
	await ticks(40)
	reset.call()
	Session.settings["spin_kills"] = true
	w = _foe("walker", near.call(Vector3(1.2, 0, 0)))
	w.speed = 0.0
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(not w.alive, "with the spin_kills rule on, one spin does")
	Session.settings["spin_kills"] = false
	await ticks(40)
	reset.call()

	# a ground pound landing bumps over what stands close (World._pound_shock), not what flies
	w = _foe("walker", near.call(Vector3(1.5, 0, 0)))
	w.speed = 0.0
	var bird := _foe("flyer", near.call(Vector3(-1.5, 0, 0)))
	map_node.enemies._pound_shock(p)
	check(not w.alive and bird.alive, "a pound's landing knocks over a walker nearby, not a flyer")
	await ticks(40)
	reset.call()

	# they face you (as this machine's camera sees it) when they come for you
	var cr: Vector3 = map_node.enemies._camera_right()
	var chaser := _foe("mummy", near.call(cr * 3.0))
	chaser.speed = 0.0
	await ticks(2)
	var faced_left: bool = not chaser.node.flip_h
	chaser.at = near.call(-cr * 3.0)
	await ticks(2)
	check(faced_left and chaser.node.flip_h, "an enemy faces you, by the camera: from your right and from your left")
	reset.call()

	# the movement power-ups work on the map too (as Player's)
	p.powers.assign(["moon_boots", "wings", "triple_jump", "speed"])
	check(p.max_jumps() == Tuning.MAX_JUMPS + 2 and is_equal_approx(p.grav_mult(), Tuning.MOON_GRAVITY)
		and p.speed_mult() > 1.0 and p.jump_mult() > 0.0, "power-ups: extra jumps, moon gravity, speed (as in a level)")
	p.powers.clear()

	# the rest of the power-ups work on the map too (as Player's)
	reset.call()
	Session.map_powers[0] = ["spurs"]
	p.global_position = ground + Vector3(0, 3.0, 0)
	p.velocity = Vector3.ZERO
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.RUN)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(p.dash_t > 0.0 and Vector2(p.velocity.x, p.velocity.z).length() > Tuning.SPURS_SPEED * MapPlayer.MAP_SCALE * 0.9,
		"Spurs: Run in mid-air dashes")
	await ticks(60)
	Session.map_powers[0] = ["jetpack"]
	p.global_position = ground + Vector3(0, 3.0, 0)
	p.velocity = Vector3.ZERO
	await ticks(12)  # (well off the ground: past the late-jump grace)
	p.jumps_used = p.max_jumps()
	p.jump_t = -1.0
	p.coyote_t = 0.0
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(40)
	check(p.velocity.y > 0.0 and p.jet_fuel < Tuning.JET_FUEL, "Jetpack: jumps spent, holding Jump flies you up")
	cur[0] = Vector3.ZERO
	await ticks(90)
	p.global_position = ground + Vector3(0, 3.0, 0)
	p.velocity = Vector3.ZERO
	await ticks(2)  # (in the air, as far as the physics knows)
	p.powers.assign(["claws"])
	p.wall_t = 0.1
	p.wall_away = Vector3.RIGHT
	p.kicked_away = Vector3.RIGHT
	var with_claws: bool = p.can_wall_jump()
	p.powers.clear()
	var without: bool = p.can_wall_jump()
	check(with_claws and not without, "Climbing Claws: kick off the same wall again")
	p.wall_t = 0.0
	Session.map_powers[0] = ["ankh"]
	p.global_position = ground
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	map_node.hurt_player(p, ground + Vector3(1, 0, 0))
	check(not Session.map_powers_for(0).has("ankh") and p.invuln > 0.0, "the Ankh: a hit spends it and puts you back on safe ground")
	Session.map_powers.erase(0)
	var coin: Variant = null
	for c in map_node._coins:
		if str(c.get("kind", "coin")) == "coin":
			coin = c
			break
	if coin != null:
		Session.map_powers[0] = ["magnet"]
		var cpos: Vector3 = (coin.node as Sprite3D).position
		p.global_position = cpos + Vector3(2.5, 0.3, 0)
		p.velocity = Vector3.ZERO
		await ticks(30)
		check(Session.map_taken.has(coin.key), "the Coin Magnet: a coin nearby flies to you")
		Session.map_powers.erase(0)
		Session.map_taken.erase(coin.key)
	await ticks(20)
	reset.call()

	# the spin-button power-ups fire on the map too (MapWeapons), with the levels' numbers
	var wp: MapWeapons = map_node.weapons
	var aim := Vector3(p.face_dir.x, 0, p.face_dir.z).normalized()
	var shoot := func(kind: String, foe_type: String, dist: float, wait: int) -> MapEnemies.Foe:
		reset.call()
		wp.cooldown.clear()
		var target := _foe(foe_type, near.call(aim * dist))
		target.at.y = ground.y - MapPlayer.FEET  # (on your own level: a shot's flight is what's tested)
		target.speed = 0.0
		p.powers.assign([kind])
		p.spin_cd = 0.0
		var fired: bool = wp.fire(p)
		await ticks(wait)
		check(fired, "%s fires" % kind)
		return target
	var hit_by_fire: MapEnemies.Foe = await shoot.call("fire_flower", "walker", 2.5, 40)
	check(not hit_by_fire.alive, "a fireball knocks out a walker ahead")
	var hit_by_bolt: MapEnemies.Foe = await shoot.call("blaster", "walker", 4.0, 20)
	check(not hit_by_bolt.alive, "a blaster bolt does")
	var hit_by_arrow: MapEnemies.Foe = await shoot.call("bow", "walker", 6.5, 40)  # (an arc: it comes down further on)
	check(not hit_by_arrow.alive, "an arrow does")
	var in_bubble: MapEnemies.Foe = await shoot.call("bubbles", "walker", 2.0, 30)
	check(in_bubble.alive and in_bubble.bubbled, "a bubble traps a walker, harmless")
	p.global_position = in_bubble.at + Vector3(0, in_bubble.tall * 0.5, 0)
	await ticks(3)
	check(not in_bubble.alive, "...and touching the bubble pops it, beating it")
	var roped: MapEnemies.Foe = await shoot.call("lasso", "walker", 4.0, 2)
	check(not roped.alive, "the lasso knocks out the first enemy in reach")
	reset.call()
	wp.cooldown.clear()
	p.powers.assign(["sun_disc"])
	wp.fire(p)
	await ticks(int((Tuning.DISC_OUT + 1.2) * 60.0))
	check(wp.bolts.is_empty(), "the sun disc flies out and comes back to you")
	var disc_foe: MapEnemies.Foe = await shoot.call("sun_disc", "walker", 3.0, 25)
	check(not disc_foe.alive, "the sun disc knocks out a walker in its path")
	reset.call()
	wp.cooldown.clear()
	await ticks(int((Tuning.DISC_OUT + 1.2) * 60.0))
	Session.map_powers[0] = ["sun_disc"]  # (as in play: the power held on the map, Spin pressed)
	await ticks(3)
	p.spin_cd = 0.0
	cur[0] = Vector3(0, 0, InputFrame.SPIN)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(wp.bolts.any(func(bb: Dictionary) -> bool: return bb.kind == "sun_disc"),
		"pressing Spin with the Sun Disc throws it (powers %s)" % [p.powers])
	await ticks(int((Tuning.DISC_OUT + 1.2) * 60.0))
	Session.map_powers.erase(0)
	p.powers.clear()
	# the power-ups as the levels' have them: the disc's look, and what each shot does besides
	reset.call()
	wp.cooldown.clear()
	p.powers.assign(["sun_disc"])
	wp.fire(p)
	var pw_disc: Dictionary = wp.bolts[0] if not wp.bolts.is_empty() else {}
	check(not pw_disc.is_empty() and pw_disc.node is MapWeapons.SunDisc3D and bool(p.get_meta(&"disc_out", false))
		and p.throw_t > 0.0, "the thrown sun disc is its own spinning 3D disc, it leaves the hand, and you throw it")
	await ticks(3)
	if not pw_disc.is_empty():
		var pw_dground: float = map_node.enemies._ground(pw_disc.at)
		pw_disc.at = Vector3((pw_disc.at as Vector3).x, pw_dground - 1.0, (pw_disc.at as Vector3).z)
		wp._step(pw_disc, 1.0 / 60.0)
		check((pw_disc.at as Vector3).y >= map_node.enemies._ground(pw_disc.at) + MapWeapons.DISC_HOVER - 0.01,
			"...it skims over a hill, never into it")
		pw_disc.back = true
		p.bubble = true
		check(not wp._step(pw_disc, 1.0 / 60.0), "...and is gone when its thrower is knocked out (as the levels')")
		p.bubble = false
	await ticks(int((Tuning.DISC_OUT + 1.2) * 60.0))
	check(wp.bolts.is_empty() and not bool(p.get_meta(&"disc_out", false)), "...back in the hand once it's home")
	reset.call()
	p.powers.assign(["hammer"])
	var pw_ham1 := _foe("walker", near.call(aim * 2.0))
	var pw_ham2 := _foe("walker", near.call(aim * 2.0))
	pw_ham1.speed = 0.0
	pw_ham2.speed = 0.0
	wp._add("hammer", p, pw_ham1.at + Vector3.UP * pw_ham1.tall * 0.5, Vector3.ZERO, 1.0)
	var pw_hb: Dictionary = wp.bolts[-1]
	check(wp._hits(pw_hb) and not pw_ham1.alive and not pw_ham2.alive, "a hammer smashes through enemies (it keeps going)")
	var pw_hboss := _foe("boss_blob", near.call(aim * 2.0), {"hp": 3})
	pw_hboss.speed = 0.0
	pw_hboss.phase = MapBosses.Blob.IDLE
	pw_hboss.hurt_t = 0.0
	pw_hboss.chip_tick = -1000
	pw_hb.at = pw_hboss.at + Vector3.UP * 0.5
	check(not wp._hits(pw_hb) and pw_hboss.chips == 1, "...but a boss stops it (a chip)")
	reset.call()
	wp._add("bubble", p, pw_hboss.at + Vector3.UP * 0.5, Vector3.ZERO, 1.0)
	var pw_bossb: Dictionary = wp.bolts[-1]
	pw_hboss = _foe("boss_blob", near.call(aim * 2.0), {"hp": 3})
	pw_hboss.speed = 0.0
	pw_hboss.phase = MapBosses.Blob.IDLE
	pw_hboss.hurt_t = 0.0
	pw_hboss.chip_tick = -1000
	pw_bossb.at = pw_hboss.at + Vector3.UP * 0.5
	check(not wp._hits(pw_bossb) and pw_hboss.chips == 1, "a bubble bursts on a boss, chipping it (too big to trap)")
	reset.call()
	var pw_bub_at := ground + aim * 1.5 + Vector3.UP * 1.0
	wp._add("bubble", p, pw_bub_at, Vector3.ZERO, Tuning.BUBBLE_LIFE)
	var pw_bub: Dictionary = wp.bolts[-1]
	p.global_position = pw_bub_at + Vector3.UP * (MapPlayer.FEET + MapWeapons.BUBBLE_R * 0.6)
	p.velocity = Vector3(0, -3.0, 0)
	var pw_bub_kept: bool = wp._hits(pw_bub)
	check(pw_bub_kept and p.velocity.y > 20.0 and int(pw_bub.bounces) == Tuning.BUBBLE_BOUNCES - 1,
		"landing on an empty bubble bounces you high (%.1f), %d times before it pops" % [p.velocity.y, Tuning.BUBBLE_BOUNCES])
	reset.call()
	await ticks(2)
	for pw_bb in wp.bolts:
		(pw_bb.node as Node3D).queue_free()
	wp.bolts.clear()
	wp._add("arrow", p, ground + aim * 1.0 + Vector3.UP * 0.3, aim * 4.0 + Vector3.DOWN * 8.0, MapWeapons.ARROW_LIFE)
	var pw_arrow: Dictionary = wp.bolts[-1]
	for pw_i in 30:
		if (pw_arrow.vel as Vector3) == Vector3.ZERO:
			break
		wp._step(pw_arrow, 1.0 / 60.0)
	check((pw_arrow.vel as Vector3) == Vector3.ZERO and wp.bolts.has(pw_arrow) and float(pw_arrow.life) <= Tuning.ARROW_STICK,
		"an arrow that hits the ground sticks in it a moment (as the levels')")
	await ticks(int(Tuning.ARROW_STICK * 60.0) + 4)
	check(not wp.bolts.has(pw_arrow), "...then it's gone")
	var pw_target := {"type": "target", "at": ground + aim * 3.0, "entity": {"channel": 7}, "cd": 0.0, "on": false}
	map_node.things.things.append(pw_target)
	var pw_rang: bool = map_node.things.arrow_hit(ground + aim * 3.0 + Vector3.UP * 1.0, MapWeapons.REACH.arrow)
	map_node.things.things.erase(pw_target)
	check(pw_rang and float(pw_target.cd) > 100.0, "an arrow rings an archery target (latched on, as the levels')")
	p.powers.assign(["blaster"])
	p.mount = "yak"
	var pw_rode: bool = wp.fire(p)
	p.mount = ""
	check(not pw_rode, "riding a mount, Spin is a spin, not the weapon (as the levels')")
	p.powers.assign(["parrot"])
	p.jumps_used = Tuning.MAX_JUMPS
	p._jump(Vector3.ZERO, false, p.input)
	check(absf(p.velocity.y - (-Tuning.PARROT_FLAP) * MapPlayer.MAP_SCALE * MapStacking.power_factor(p) * p.jump_mult()) < 0.01,
		"the parrot's flaps past your double jump are its own, lighter (as the levels')")
	p.powers.assign(["cutlass"])
	p._start_spin(false)
	check(p.get_parent().get_children().any(func(n: Node) -> bool: return n is MapWeapons.Slash3D),
		"the Cutlass's spin shows its blade's arc")
	p.powers.clear()
	p.spin_t = 0.0
	reset.call()
	await ticks(30)
	Session.map_powers[0] = ["star"]
	await ticks(2)
	check(p.has_star() and p.star_t > Tuning.STAR_TIME - 0.2, "a star: star power for STAR_TIME")
	map_node.hurt_player(p, p.global_position + Vector3(1, 0, 0))
	check(p.invuln == 0.0 and Session.map_powers_for(0).has("star"), "...nothing hurts you meanwhile (as the levels')")
	p.star_t = 0.02
	await ticks(3)
	check(not p.has_star() and p.speed_mult() == 1.0, "...and it runs out (spent out here, as the levels')")
	Session.map_powers.erase(0)
	await ticks(2)
	reset.call()
	var boss2 := _foe("boss_blob", near.call(aim * 2.0), {"hp": 3})
	boss2.speed = 0.0
	boss2.phase = MapBosses.Blob.IDLE  # (awake: asleep, power-ups clink off)
	for k in Tuning.BOSS_CHIPS:
		boss2.hurt_t = 0.0
		boss2.chip_tick = -1000
		map_node.enemies.power_hit(boss2, p)
	check(boss2.alive and boss2.hp == 2, "a boss takes power-up hits as chips: %d make one hit" % Tuning.BOSS_CHIPS)
	reset.call()
	var spiky := _foe("spiky", near.call(aim * 1.6))
	spiky.speed = 0.0
	p.powers.assign(["cutlass"])
	Session.map_powers[0] = ["cutlass"]  # (the map keeps a player's power-ups in step with these)
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(not spiky.alive, "the Cutlass's spin reaches further and beats even a spiky")
	Session.map_powers.erase(0)
	p.powers.clear()
	p.spin_t = 0.0
	await ticks(40)
	reset.call()
	check(map_node.state_values().size() > 0, "the shots are in the lockstep state")

	# a roll, by size
	var big := _foe("tripod", near.call(Vector3(0.5, 0, 0)))
	big.speed = 0.0
	p.mode = MapPlayer.Mode.ROLL
	map_node.enemies._contact(big, p)
	check(big.state == MapEnemies.State.STUNNED and p.bonk_t > 0.0, "a roll into something big shoves it a little, and you bounce off it")
	p.mode = MapPlayer.Mode.NORMAL
	reset.call()
	var mid := _foe("thrower", near.call(Vector3(0.5, 0, 0)))
	p.mode = MapPlayer.Mode.ROLL
	map_node.enemies._contact(mid, p)
	check(mid.state == MapEnemies.State.STUNNED and mid.shove != Vector3.ZERO and p.bonk_t == 0.0 and p.invuln == 0.0,
		"a medium one is shoved back and stunned (you keep rolling, unhurt)")
	var slow_shove := mid.shove.length()
	mid.at += Vector3(6, 0, 0)
	var mid2 := _foe("thrower", near.call(Vector3(0.5, 0, 0)))
	p.velocity = Vector3(Tuning.ROLL_SPEED * MapPlayer.MAP_SCALE * 2.4, 0.0, 0.0)
	map_node.enemies._contact(mid2, p)
	check(mid2.shove.length() > slow_shove * 1.5 and mid2.state_t > mid.state_t, "...harder and longer the faster you roll (%.3f vs %.3f, %.2f vs %.2f)" % [mid2.shove.length(), slow_shove, mid2.state_t, mid.state_t])
	p.mode = MapPlayer.Mode.NORMAL
	reset.call()

	# shots, bombs, and what comes back
	var thrower := _foe("thrower", near.call(Vector3(4, 0, 0)))
	await ticks(100)
	check(p.invuln > 0.0 or map_node.enemies.shots.size() > 0, "a thrower shoots at you")
	reset.call()
	var bomb := _foe("bomber", near.call(Vector3(3, 0, 0)))
	bomb.state = MapEnemies.State.FUSE
	bomb.state_t = 0.05
	await ticks(6)
	check(not bomb.alive and p.invuln > 0.0, "a lit bomber blows up and catches you")
	await ticks(50)
	reset.call()
	var bones := _foe("skeleton", near.call(Vector3(5, 0, 0)))
	bones.state = MapEnemies.State.PILE
	bones.state_t = 0.1
	await ticks(10)
	check(bones.state == MapEnemies.State.NORMAL, "a skeleton gets back up")
	reset.call()

	# a boss takes several hits, then stays beaten
	var boss := _foe("boss_blob", near.call(Vector3(8, 0, 0)), {"hp": 2})
	boss.speed = 0.0
	map_node.enemies._boss_hit(boss)
	check(boss.alive and boss.hp == 1, "a boss takes more than one hit")
	check(boss.hurt_t > 0.0, "...blinking a moment after each")
	boss.hurt_t = 0.0
	map_node.enemies._boss_hit(boss)
	check(not boss.alive and Session.map_taken.has("test#boss_blob"), "...and stays beaten")
	Session.map_taken.erase("test#boss_blob")
	await ticks(50)
	reset.call()
	check(map_node.state_values().size() > 0, "they're in the lockstep state")


## Each type's own moves, and the bosses' attack patterns and rules (MapBosses), as their level scripts.
func _ai_tests() -> void:
	print("== enemy AI and bosses on the map")
	var e: MapEnemies = map_node.enemies
	var p: MapPlayer = map_node.players[0]
	var other: MapPlayer = map_node.players[1]
	var other_was := other.global_position
	other.global_position += Vector3(0, 0, 60.0)  # (out of every brain's reach: this is P1's fight)
	var ground := p.global_position
	var near := func(off: Vector3) -> Vector3:
		var at := ground + off
		at.y = map_node.map.height_at(map_node.map.cell_of(at).x, map_node.map.cell_of(at).y) * MapData.STEP
		return at
	var reset := func() -> void:
		for f in e.foes:
			f.node.queue_free()
			if f.extra != null:
				f.extra.queue_free()
		e.foes.clear()
		for s in e.shots:
			s.node.queue_free()
		e.shots.clear()
		p.invuln = 0.0
		p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
		p.bonk_t = 0.0
		p.global_position = ground
		p.velocity = Vector3.ZERO
		p.pound = MapPlayer.Pound.NONE
		p.thrown = false
		p.spin_t = 0.0
	reset.call()

	# shooters: the tell first, then the shot, led a little ahead of you
	var bandit := _foe("bandit", near.call(Vector3(4, 0, 0)))
	bandit.shot_t = 0.0
	await ticks(2)
	check(bandit.state == MapEnemies.State.WINDUP and bandit.node.animation == "aim" and e.shots.is_empty(),
		"a bandit draws first (its tell), facing you")
	await ticks(40)
	check(e.shots.size() > 0 or p.invuln > 0.0, "...then fires")
	if e.shots.size() > 0:
		check(absf(float(e.shots[0].vel.y)) < 0.01, "...straight (a bandit's shot doesn't arc)")
	p.velocity = Vector3(3.0, 0, 0)
	check(MapEnemies._lead(p).x > p.global_position.x + 0.5, "shooters aim where you're going")
	reset.call()
	var cobra := _foe("cobra", near.call(Vector3(4, 0, 0)))
	await ticks(2)
	check(cobra.state == MapEnemies.State.WINDUP and cobra.node.animation == "rise", "a cobra rears up before it spits")
	await ticks(30)
	check(e.shots.size() > 0 and float(e.shots[0].get("grav", 0.0)) > 0.0, "...an arc of venom")
	reset.call()
	var plant := _foe("plant", near.call(Vector3(4, 0, 0)))
	plant.cycle = 0.0
	await ticks(2)
	check(plant.state == MapEnemies.State.HIDDEN, "a plant starts down in its pipe (it can't bite, or be hit)")
	plant.cycle = MapEnemies.PLANT_HIDE + MapEnemies.PLANT_RISE + 0.1
	await ticks(2)
	check(plant.state == MapEnemies.State.NORMAL, "...and comes up")
	await ticks(60)
	check(e.shots.size() > 0 or p.invuln > 0.0, "...spitting a fireball while it's up")
	reset.call()

	# the charger: paws (facing you), charges, a wall dazes it
	var boar := _foe("charger", near.call(Vector3(3, 0, 0)))
	boar.dir = Vector3.LEFT  # (facing P1)
	await ticks(2)
	check(boar.state == MapEnemies.State.WINDUP and boar.node.animation == "windup", "a charger paws the ground when it sees you ahead")
	var b0 := boar.at
	await ticks(40)
	check(boar.state == MapEnemies.State.RUSH or MapEnemies._flat(boar.at - b0) > 1.0, "...then charges")
	reset.call()
	boar = _foe("charger", near.call(Vector3(3, 0, 0)))
	boar.dir = Vector3.RIGHT  # (its back to P1)
	await ticks(3)
	check(boar.state == MapEnemies.State.NORMAL, "...but not at someone behind it")
	reset.call()

	# the werewolf: howls, pounces, lands dazed; a spin shoves it back
	var wolf := _foe("werewolf", near.call(Vector3(4, 0, 0)))
	wolf.speed = 0.0
	await ticks(2)
	check(wolf.state == MapEnemies.State.WINDUP and wolf.node.animation == "howl", "a werewolf howls first")
	await ticks(32)
	check(wolf.state == MapEnemies.State.RUSH and (wolf.vy > 0.0 or not wolf.on_floor), "...then pounces in a long leap")
	for k in 90:
		await ticks(1)
		if wolf.state != MapEnemies.State.RUSH:
			break
	check(wolf.state == MapEnemies.State.STUNNED or p.invuln > 0.0, "...and lands dazed")
	reset.call()
	wolf = _foe("werewolf", near.call(Vector3(1.0, 0, 0)))
	wolf.speed = 0.0
	wolf.timer = 9.0
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(wolf.alive and wolf.state == MapEnemies.State.RUSH and wolf.vel.x > 0.0, "a spin only shoves a werewolf back")
	reset.call()
	# the spin shoves back everything on the ground round you, even what it can't beat (a spiky), and reaches a bit further
	var sp1 := _foe("spiky", near.call(Vector3(1.4, 0, 0)))
	var sp2 := _foe("spiky", near.call(Vector3(-1.4, 0, 0.3)))
	sp1.speed = 0.0
	sp2.speed = 0.0
	var s1 := sp1.at
	var s2 := sp2.at
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(sp1.alive and sp2.alive and sp1.state == MapEnemies.State.STUNNED and sp2.state == MapEnemies.State.STUNNED,
		"a spin shoves back spikies on both sides of you (dazed, not beaten)")
	await ticks(12)
	check(sp1.at.x > s1.x + 0.2 and sp2.at.x < s2.x - 0.2 and p.invuln == 0.0, "...away from you, and they don't hurt you meanwhile")
	reset.call()

	# hoppers hop at you; a stomped splitter springs apart in two
	var frog := _foe("hopper", near.call(Vector3(4, 0, 0.5)))
	frog.state_t = 0.0
	var f0 := MapEnemies._flat(frog.at - p.global_position)
	await ticks(30)
	check(MapEnemies._flat(frog.at - p.global_position) < f0 - 0.5, "a hopper leaps at you")
	reset.call()
	var slime := _foe("splitter", near.call(Vector3(0, 0, 0)))
	slime.speed = 0.0
	slime.state_t = 9.0
	e._stomp(slime, p)
	var halves := e.foes.filter(func(o: MapEnemies.Foe) -> bool: return o.type == "splitter" and o.small)
	check(halves.size() == 2 and not slime.alive, "a stomped splitter splits in two small ones")
	check(halves.size() == 2 and halves[0].grace > 0.0 and halves[0].vy > 0.0, "...that spring apart, safe for a moment")
	reset.call()
	# the dropper drops spikies on you, three at most
	var cloud := _foe("dropper", near.call(Vector3(1, 0, 0)))
	cloud.shot_t = 0.0
	await ticks(3)
	check(e.minions(cloud, "spiky") == 1, "a dropper drops a spiky on whoever's under it")
	for k in 3:
		cloud.shot_t = 0.0
		await ticks(2)
	check(e.minions(cloud, "spiky") == 3, "...three at most")
	reset.call()

	# bosses: asleep until someone's near, then their patterns
	var blob := _foe("boss_blob", near.call(Vector3(30, 0, 0)), {"hp": 3})
	await ticks(2)
	check(blob.phase == MapBosses.Blob.SLEEP, "a boss sleeps until someone comes near")
	blob.at = near.call(Vector3(5, 0, 0))
	blob.home = blob.at
	await ticks(2)
	check(blob.phase != MapBosses.Blob.SLEEP, "...and wakes when they do")
	blob.timer = 0.0
	await ticks(3)
	check(blob.phase == MapBosses.Blob.AIR and blob.vel.x < 0.0, "the Blob King hops at you")
	blob.count = 2
	for k in 150:
		await ticks(1)
		if blob.phase == MapBosses.Blob.IDLE:
			break
	check(e.minions(blob, "walker") == 2, "...and every third landing calls in two slimes")
	blob.hurt_t = 0.0
	MapBosses.touch(e, blob, p, true, false)
	check(blob.hp == 2 and p.velocity.y > 0.0, "...a stomp hurts it, and bounces you high")
	blob.hurt_t = 0.0
	blob.hp = 1
	MapBosses.touch(e, blob, p, false, false)
	check(blob.hp == 1 and p.invuln > 0.0, "...touching it otherwise hurts you")
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	p.thrown = true
	MapBosses.touch(e, blob, p, false, false)
	p.thrown = false
	check(not blob.alive and Session.map_taken.has("test#boss_blob"), "...a thrown friend lands the last hit, and it stays beaten")
	await ticks(1)
	check(e.minions(blob, "walker") == 0, "...its slimes go with it")
	Session.map_taken.erase("test#boss_blob")
	await ticks(40)
	reset.call()

	var bull := _foe("boss_bull", near.call(Vector3(5, 0, 0)), {"hp": 3})
	bull.phase = MapBosses.Bull.PAW
	bull.timer = 0.0
	await ticks(2)
	check(bull.phase == MapBosses.Bull.CHARGE and bull.dir.x < 0.0, "El Toro charges at you after pawing")
	MapBosses.touch(e, bull, p, true, false)
	check(bull.hp == 3, "...a stomp while it's charging just bucks you off")
	bull.phase = MapBosses.Bull.CHARGE
	bull.timer = 0.0
	await ticks(2)
	check(bull.phase == MapBosses.Bull.DAZED, "...a long charge winds it (dazed)")
	MapBosses.touch(e, bull, p, true, false)
	check(bull.hp == 2 and bull.phase == MapBosses.Bull.TROT, "...stomp it while it's dazed")
	reset.call()

	var golem := _foe("boss_golem", near.call(Vector3(5, 0, 0)), {"hp": 3})
	golem.phase = MapBosses.Golem.IDLE
	golem.timer = 0.0
	await ticks(60)
	check(e.shots.size() > 0 or p.invuln > 0.0, "the Frost Golem throws snowballs at you")
	reset.call()

	var dragon := _foe("boss_dragon", near.call(Vector3(5, 0, 0)), {"hp": 3})
	dragon.phase = MapBosses.Dragon.BREATHE
	dragon.timer = 0.0
	await ticks(2)
	check(e.shots.size() >= 3, "the Sky Dragon breathes a fan of fire")
	dragon.hurt_t = 0.0
	map_node.players.erase(other)  # (just P1 playing: one pound on its back does)
	MapBosses._pound_back(e, dragon, p)
	check(dragon.hp == 2 and dragon.phase == MapBosses.Dragon.HURT, "...playing alone, a pound on its back hurts it")
	map_node.players.append(other)
	dragon.hurt_t = 0.0
	dragon.phase = MapBosses.Dragon.CRUISE
	dragon.pound_tick = -1000
	MapBosses._pound_back(e, dragon, p)
	check(dragon.hp == 2 and dragon.state_t > 0.0, "...with friends, a lone pound only makes it flinch")
	MapBosses._pound_back(e, dragon, other)
	check(dragon.hp == 1, "...pounds landed together hurt it")
	reset.call()

	var ghost := _foe("boss_phantom", near.call(Vector3(5, 0, 0)), {"hp": 3})
	ghost.phase = MapBosses.Phantom.SUMMON
	ghost.timer = 0.0
	await ticks(2)
	check(e.minions(ghost, "ghost") == 2 and ghost.phase == MapBosses.Phantom.AIM, "the Phantom King calls ghosts, then aims")
	ghost.timer = 0.0
	await ticks(70)
	check(ghost.phase == MapBosses.Phantom.DAZED, "...swoops at you and lies dazed")
	MapBosses.touch(e, ghost, p, true, false)
	check(ghost.hp == 2, "...stomp it then")
	reset.call()

	var cap := _foe("boss_captain", near.call(Vector3(5, 0, 0)), {"hp": 3})
	cap.phase = MapBosses.Captain.WALK
	MapBosses.touch(e, cap, p, true, false)
	check(cap.hp == 3 and cap.hat_on and p.velocity.y > 0.0, "a stomp clangs off the Captain's hat")
	MapBosses.touch(e, cap, p, true, true)
	check(not cap.hat_on and cap.phase == MapBosses.Captain.DAZED, "...a pound knocks it off")
	MapBosses.touch(e, cap, p, true, false)
	check(cap.hp == 2 and cap.hat_on, "...and a stomp hatless hurts him (he gets it back)")
	cap.hurt_t = 0.0
	cap.chip_tick = -1000
	cap.chips = Tuning.BOSS_CHIPS - 1
	e.power_hit(cap, p)
	check(cap.hp == 2 and not cap.hat_on, "...power-up chips knock his hat off first")
	cap.phase = MapBosses.Captain.AIM
	cap.hat_on = true
	cap.count2 = 1
	cap.timer = 0.0
	await ticks(2)
	check(e.shots.size() > 0 and float(e.shots[0].get("grav", 0.0)) > 0.0, "...he lobs cannonballs")
	reset.call()

	var king := _foe("boss_pharaoh", near.call(Vector3(5, 0, 0)), {"hp": 3})
	king.phase = MapBosses.Pharaoh.FLOAT
	for k in 120:
		await ticks(1)
	check(king.at.y > e._ground(king.home) + MapBosses.TILE * 3.2, "the Pharaoh floats out of a jump's reach (a double jump just gets there)")
	MapBosses.touch(e, king, p, true, false)
	check(king.hp == 2 and king.phase == MapBosses.Pharaoh.VANISH and not king.node.visible, "...a hit makes him vanish")
	check(not MapBosses.can_chip(king), "...power-up shots pass through him then")
	await ticks(50)
	check(king.phase == MapBosses.Pharaoh.FLOAT and king.node.visible, "...and he's back")
	king.phase = MapBosses.Pharaoh.CAST
	king.count = 0
	king.timer = 0.0
	await ticks(2)
	check(e.shots.size() >= 5, "...raining fire")
	reset.call()

	var bones := _foe("boss_skeleton", near.call(Vector3(5, 0, 0)), {"hp": 3})
	bones.phase = MapBosses.Skeleton.WALK
	MapBosses.touch(e, bones, p, false, false)
	check(p.invuln > 0.0, "the Skeleton King hurts")
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	MapBosses.touch(e, bones, p, true, false)
	check(bones.hp == 3 and bones.phase == MapBosses.Skeleton.PILE, "...a stomp drops him in a pile of bones")
	MapBosses.touch(e, bones, p, false, false)
	check(p.invuln == 0.0, "...a pile doesn't hurt")
	MapBosses.touch(e, bones, p, true, true)
	check(bones.hp == 2, "...pound the pile")
	bones.hurt_t = 0.0
	MapBosses._collapse(e, bones)
	bones.pound_tick = -1000
	MapBosses._pound_pile(e, bones, p)
	MapBosses._pound_pile(e, bones, other)
	check(bones.hp == 0 and not bones.alive, "...two pounds together: two")
	Session.map_taken.erase("test#boss_skeleton")
	await ticks(40)
	reset.call()

	var ufo := _foe("boss_ufo", near.call(Vector3(0.3, 0, 0)), {"hp": 3})
	ufo.phase = MapBosses.Ufo.BEAM
	ufo.timer = 3.0
	ufo.at = ground + Vector3(0.3, 3.5, 0)
	p.velocity = Vector3.ZERO
	await ticks(20)
	check(p.global_position.y > ground.y + 0.3, "the Mothership's tractor beam lifts you up")
	check(ufo.extra != null and ufo.extra.visible, "...glowing under it")
	MapBosses.touch(e, ufo, p, true, false)
	check(ufo.hp == 2 and ufo.phase == MapBosses.Ufo.RISE, "...stomp its dome while it's down low")
	ufo.hurt_t = 0.0
	ufo.phase = MapBosses.Ufo.CRUISE
	MapBosses.touch(e, ufo, p, true, false)
	check(ufo.hp == 2, "...but not while it cruises high (bounce)")
	reset.call()
	var n0: int = map_node.state_values().size()
	_foe("boss_ufo", near.call(Vector3(5, 0, 0)))
	check(map_node.state_values().size() > n0, "the bosses' states are in the lockstep state")
	reset.call()
	other.global_position = other_was


## The bosses' 3D models (BossModel): one for every boss, built from many parts, an animation for each of its
## sprite's, mirrored parts truly mirrored, and swapped in and out with the setting (the billboard underneath).
func _boss_model_tests() -> void:
	print("== boss 3D models")
	var missing: Array = []
	var thin: Array = []
	var no_anim: Array = []
	for t: String in MapEnemies.KINDS:
		if not t.begins_with("boss_"):
			continue
		if not BossModel.has_model(t):
			missing.append(t)
			continue
		var bm := BossModel.new(t)
		if bm.mesh_count() < 30:
			thin.append("%s %d" % [t, bm.mesh_count()])
		var frames := Art.frames(MapEnemies.sheet_of(t, "meadow"))
		for an in frames.get_animation_names():
			if not bm.anims().has(str(an)):
				no_anim.append("%s.%s" % [t, an])
			bm.play(str(an), 0.0)
			bm.play(str(an), 0.4)
		bm.free()
	check(missing.is_empty(), "every boss has a 3D model (missing %s)" % str(missing))
	# and every regular enemy, by sheet (each world's skin its own)
	var sheets: Array = []
	for t: String in MapEnemies.KINDS:
		if t.begins_with("boss_"):
			continue
		if MapEnemies.SKINS.has(t):
			for k in Art.atlas().sprites:
				if str(k).begins_with(str(MapEnemies.SKINS[t][1])):
					sheets.append(str(k))
		elif BossModel.has_model(t):
			sheets.append(t)  # (its own model by type, on a borrowed sheet: the King's clucklings)
		else:
			sheets.append(MapEnemies.sheet_of(t, "meadow"))
	var e_missing: Array = []
	var e_thin: Array = []
	var e_anim: Array = []
	for sh: String in sheets:
		if not BossModel.has_model(sh):
			e_missing.append(sh)
			continue
		var em := BossModel.new(sh)
		if em.mesh_count() < 8:
			e_thin.append("%s %d" % [sh, em.mesh_count()])
		var frames_of := MapEnemies.sheet_of(sh, "meadow") if MapEnemies.KINDS.has(sh) else sh
		for an in Art.frames(frames_of).get_animation_names():
			if not em.anims().has(str(an)):
				e_anim.append("%s.%s" % [sh, an])
			em.play(str(an), 0.0)
			em.play(str(an), 0.4)
		em.free()
	check(e_missing.is_empty() and sheets.size() >= 45, "every enemy has a 3D model, each world's skin its own (%d; missing %s)" % [sheets.size(), str(e_missing)])
	check(e_thin.is_empty(), "...built from plenty of parts (%s)" % str(e_thin))
	check(e_anim.is_empty(), "...with an animation for each of its sprite's (missing %s)" % str(e_anim))
	# an animation's turns are offsets from the part's resting turn: one that repeats the rest turns it twice
	var doubled: Array = []
	var keys: Array = BossModel.MODELS.keys() + EnemyModels.MODELS.keys()
	for key: String in keys:
		var d := BossModel.def_of(key)
		var rest := {}
		for part: Dictionary in d.get("parts", []):
			rest[str(part.name)] = part.get("rot", [0, 0, 0])
		for an: String in (d.get("anims", {}) as Dictionary):
			for tr: Array in d.anims[an]:
				var axis := ["rx", "ry", "rz"].find(str(tr[1]))
				if axis < 0 or not rest.has(str(tr[0])):
					continue
				var r := float(rest[str(tr[0])][axis])
				if absf(r) > 5.0 and absf(float(tr[2]) - r) < 0.5:
					doubled.append("%s.%s.%s" % [key, an, tr[0]])
	check(doubled.is_empty(), "no animation turns a part by its resting turn again (%s)" % str(doubled))
	check(thin.is_empty(), "...built from plenty of parts (%s)" % str(thin))
	check(no_anim.is_empty(), "...with an animation for each of its sprite's (missing %s)" % str(no_anim))

	var bull := BossModel.new("boss_bull")
	map_node.add_child(bull)
	var tips: Array = bull._pivots["horn_tip"]
	var t0: Node3D = tips[0]
	var t1: Node3D = tips[1]
	var y0 := t0.global_basis.y.normalized()
	var y1 := t1.global_basis.y.normalized()
	check(tips.size() == 2 and absf(y0.y - y1.y) < 0.01 and absf(y0.z + y1.z) < 0.01 and y0.y > 0.5,
		"a mirrored part is the true mirror image (both horn tips curl up: %s, %s)" % [y0, y1])
	var before: Material = (bull._paint[0][0] as MeshInstance3D).material_override
	bull.set_tone(BossModel.Tone.PALE)
	check((bull._paint[0][0] as MeshInstance3D).material_override != before, "a hurt boss's model flashes pale")
	bull.set_tone(BossModel.Tone.NORMAL)
	check((bull._paint[0][0] as MeshInstance3D).material_override == before, "...and back")
	bull.play("dazed", 0.0)
	check(bull._stars != null and bull._stars.visible, "...dazed, stars circle its head")
	bull.play("walk", 0.0)
	check(not bull._stars.visible, "...not otherwise")
	bull.queue_free()
	var cap := BossModel.new("boss_captain")
	cap.play("hatless", 0.0)
	var hat: Node3D = cap._pivots["hat"][0]
	check(not hat.visible, "the Captain's model loses its hat with his sprite's")
	cap.play("walk", 0.0)
	check(hat.visible, "...and gets it back")
	cap.free()

	# on the map: the setting swaps them in and out
	var e: MapEnemies = map_node.enemies
	var p: MapPlayer = map_node.players[0]
	var was_on := MapEnemies.models_on
	MapEnemies.models_on = true
	var at := p.global_position + Vector3(8, 0, 0)
	at.y = map_node.map.height_at(map_node.map.cell_of(at).x, map_node.map.cell_of(at).y) * MapData.STEP
	var boss := _foe("boss_golem", at, {"hp": 3})
	check(boss.model != null and boss.node.layers == 0, "with 3D models on, a boss is its model (its billboard unseen)")
	e.present(1.0 / 60.0)
	check(boss.model.position.is_equal_approx(boss.node.position) and boss.model.anim == str(boss.node.animation),
		"...standing where its billboard is, playing its animation")
	boss.hurt_t = 1.0
	e.present(1.0 / 60.0)
	check(boss.model._tone == BossModel.Tone.PALE, "...pale while it's hurt")
	boss.hurt_t = 0.0
	e.set_models(false)
	check(boss.model == null and boss.node.layers == 1, "the setting off (or a slow machine): back to the billboard")
	e.set_models(true)
	check(boss.model != null and boss.node.layers == 0, "...and on again")
	var gone := boss.model
	MapBosses._beaten(e, boss)
	await ticks(int(MapEnemies.DIE_TIME * 2.0 * 60.0) + 10)
	check(not is_instance_valid(gone), "a beaten boss's model goes with it")
	Session.map_taken.erase("test#boss_golem")
	var crab_node := MapEnemies.make_sprite("walker", map_node.map.theme, "crab")
	map_node.add_child(crab_node)
	var crab := e.spawn("walker", at + Vector3(0, 0, 3), crab_node, {})
	check(crab.model != null and crab.model.type == "walker_crab", "an enemy gets its own skin's model (%s)" % (crab.model.type if crab.model != null else "none"))
	e.present(1.0 / 60.0)
	var cam: Camera3D = map_node.get_viewport().get_camera_3d()
	if cam != null:
		var far_at: Vector3 = map_node.players[0].global_position + Vector3(0, 0, -(Styles.model_far() + 40.0))
		crab.node.global_position = far_at
		e.present(1.0 / 60.0)
		check(not crab.model.visible and crab.node.layers == 1, "...and far off, its billboard stands in (lots of enemies stay cheap)")
	MapEnemies.models_on = was_on
	e.set_models(was_on)


## Enemies' bodies on the map: an oval footprint from the model, kept out of walls by their size, steps climbed
## smoothly, solid to each other and to players. (The map's cells are reshaped for this, in its data only.)
func _collision_tests() -> void:
	print("== enemy bodies on the map")
	var e: MapEnemies = map_node.enemies
	var md: MapData = map_node.map
	var p: MapPlayer = map_node.players[0]
	var other: MapPlayer = map_node.players[1]
	var other_was := other.global_position
	other.global_position += Vector3(0, 0, 60.0)
	var ground := p.global_position
	var c0 := md.cell_of(ground)
	var h0 := md.height_at(c0.x, c0.y)
	var g0 := md.ground_at(c0.x, c0.y)
	var saved := {}
	for x in range(c0.x + 2, c0.x + 9):
		for z in range(c0.y - 1, c0.y + 2):
			if md.in_bounds(x, z):
				saved[Vector2i(x, z)] = [md.height_at(x, z), md.ground_at(x, z)]
				md.set_ground(x, z, g0)
				md.set_height(x, z, h0)
	var wall := Vector2i(c0.x + 7, c0.y)
	for z in range(c0.y - 1, c0.y + 2):
		md.set_height(wall.x, z, h0 + 3)
	var lane := func(cx: int) -> Vector3:
		var t := md.cell_top(Vector2i(cx, c0.y))
		return Vector3(t.x, h0 * MapData.STEP, t.z)
	var reset := func() -> void:
		for f in e.foes:
			f.node.queue_free()
		e.foes.clear()
		p.invuln = 0.0
		p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
		p.bonk_t = 0.0
		p.global_position = ground
		p.velocity = Vector3.ZERO

	# a footprint from the model: a long boar is longer than it is wide
	var fp := BossModel.footprint("charger")
	check(fp.x > fp.y and fp.y > 0.0, "an enemy's body comes from its model's shape: a boar is long and narrow (%s)" % fp)

	# walls: its nose stays out of them
	var spike := _foe("spiky", lane.call(c0.x + 5))
	spike.dir = Vector3.RIGHT
	spike.speed = 2.0
	var poked := false
	for i in 200:
		await ticks(1)
		if md.cell_of(spike.at + Vector3.RIGHT * spike.reach * 0.9) == wall:
			poked = true
	check(not poked, "an enemy walking at a wall stops with its body outside it")
	check(spike.dir.x < 0.0, "...and turns round")
	reset.call()

	# a step up: climbed over several frames, not jumped to (a blocky step: smooth hills make it a slope)
	var was_smooth: bool = md.smooth()
	md.set_smooth(false)
	for x in [c0.x + 6, c0.x + 7]:  # (a step up onto a little plateau, the wall out of the way)
		for z in range(c0.y - 1, c0.y + 2):
			md.set_height(x, z, h0 + 1)
	var climber := _foe("spiky", lane.call(c0.x + 5))
	climber.dir = Vector3.RIGHT
	climber.speed = 1.6
	var ys: Array[float] = []
	for i in 90:
		await ticks(1)
		ys.append(climber.at.y)
	var top := (h0 + 1) * MapData.STEP
	var first_up := ys.find(ys.filter(func(y: float) -> bool: return y > h0 * MapData.STEP + 0.01)[0]) if ys.any(func(y: float) -> bool: return y > h0 * MapData.STEP + 0.01) else -1
	var reached := -1
	for i in ys.size():
		if absf(ys[i] - top) < 0.001:
			reached = i
			break
	check(first_up >= 0 and reached > first_up + 2, "a step up is climbed over a few frames, not jumped to (%d -> %d)" % [first_up, reached])
	md.set_smooth(was_smooth)
	for x in [c0.x + 6, c0.x + 7]:
		for z in range(c0.y - 1, c0.y + 2):
			md.set_height(x, z, h0 if x == c0.x + 6 else h0 + 3)
	reset.call()

	# each other: two dropped on one spot end up side by side
	var a1 := _foe("walker", lane.call(c0.x + 4))
	var a2 := _foe("walker", lane.call(c0.x + 4) + Vector3(0.05, 0, 0.02))
	a1.speed = 0.0
	a2.speed = 0.0
	await ticks(30)
	var need := (minf(a1.reach, a1.half_w) + minf(a2.reach, a2.half_w)) * 0.85
	check(MapEnemies._flat(a1.at - a2.at) >= need, "enemies don't stand inside each other (%.2f apart, %.2f needed)" % [MapEnemies._flat(a1.at - a2.at), need])
	reset.call()

	# players: pressed into one, they're eased apart
	p.invuln = 99.0
	var bump := _foe("walker", ground + Vector3(0.15, -MapPlayer.FEET, 0))
	bump.at.y = md.height_at(md.cell_of(bump.at).x, md.cell_of(bump.at).y) * MapData.STEP
	bump.speed = 0.0
	await ticks(20)
	check(e._oval(bump, p.global_position, MapEnemies.PLAYER_R) >= 0.95, "a player and an enemy don't stand inside each other")
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	reset.call()

	# the oval: in front of a long one you touch it, beside it at the same distance you don't
	var boar := _foe("charger", lane.call(c0.x + 4))
	boar.speed = 0.0
	boar.look = Vector3.RIGHT
	var gap := boar.half_w + MapEnemies.PLAYER_R + 0.15
	check(boar.reach > boar.half_w + 0.1, "...its footprint is an oval, long the way it looks")
	check(e._inside(boar, boar.at + Vector3(gap, 0, 0), MapEnemies.PLAYER_R) and not e._inside(boar, boar.at + Vector3(0, 0, gap), MapEnemies.PLAYER_R),
		"close in front of a boar you touch it; as close beside it, you don't")
	reset.call()

	for c: Vector2i in saved:
		md.set_height(c.x, c.y, saved[c][0])
		md.set_ground(c.x, c.y, saved[c][1])
	other.global_position = other_was


## Pools: swimmable water with a floor (MapData "w"), and swimming in one (MapPlayer._swim_physics).
## A 3D ladder (MapThings "ladder"): push toward it and you climb; at its top you step off onto the ledge.
func _ladder_tests() -> void:
	print("== ladders")
	var p: MapPlayer = map_node.players[0]
	var other: MapPlayer = map_node.players[1]
	other.global_position += Vector3(0, 0, 6.0)
	cur[0] = Vector3.ZERO
	await ticks(20)
	var m: MapData = map_node.map
	var c := m.cell_of(p.global_position)
	var top := Vector3((c.x + 0.5) * MapData.CELL, p.global_position.y - MapPlayer.FEET, (c.y + 0.5) * MapData.CELL)
	var th: Dictionary = map_node.things.add("ladder", top, Node3D.new(), {"type": "ladder", "dir": "n", "h": 3})
	check(is_equal_approx(float(th.top_y), top.y + 3 * MapData.STEP) and th.toward == Vector3(0, 0, -1),
		"a ladder stands against its side, as tall as it's set")
	p.global_position = Vector3(th.at.x, p.global_position.y, th.at.z + 0.5)
	cur[0] = Vector3(0, -1, 0)  # (pushing north: toward it)
	await ticks(12)
	check(not p.ladder.is_empty(), "pushing toward a ladder grabs it")
	var y0 := p.global_position.y
	await ticks(20)
	check(p.global_position.y > y0 + 0.5 and p.velocity == Vector3.ZERO, "...and climbs it (%.2f up)" % (p.global_position.y - y0))
	for i in 120:
		await ticks(1)
		if p.ladder.is_empty():
			break
	check(p.ladder.is_empty() and p.global_position.y - MapPlayer.FEET >= float(th.top_y) - 0.1,
		"...and at its top you step off onto the ledge")
	cur[0] = Vector3.ZERO
	map_node.things.things.erase(th)
	if th.node_extra != null:
		(th.node_extra as Node).queue_free()
	p.global_position = top + Vector3(0, MapPlayer.FEET + 0.2, 0)
	p.velocity = Vector3.ZERO
	await ticks(40)
	other.global_position -= Vector3(0, 0, 6.0)


## The course grounds (MapGrounds): conveyors carry you, a bounce pad throws you up, molten lava knocks you out,
## crumble gives way under you - painted under P1 on the live map (its looks don't matter here, only its cells).
## The island's land and path rails are drawn in regions (MapBuilder.split_regions): the same triangles, every
## vertex as it was (so no crack or seam where regions meet), each region small enough to be culled.
func _region_split_tests() -> void:
	print("== island meshes cut into regions")
	check(MapBuilder._cyl(0.1, 0.2, 1.0) == MapBuilder._cyl(0.1, 0.2, 1.0) and MapBuilder._cyl(0.1, 0.2, 1.0) != MapBuilder._cyl(0.1, 0.2, 1.1),
		"props' plain shapes of the same size are one mesh, shared")
	var yard := Node3D.new()
	for i in 3:
		MapBuilder.cactus(yard, Vector3(i, 0, 0))
		MapBuilder.fence(yard, Vector3(i, 0, 2), i == 1)
	var kinds := {}
	for mi: MeshInstance3D in yard.get_children():
		kinds[mi.mesh] = true
	check(yard.get_child_count() == 6 and kinds.size() == 3, "a cactus or a fence is one mesh, the same for each")
	yard.free()
	var m := MapData.load_file("res://maps/world_1.json")
	var whole: MeshInstance3D = MapBuilder.terrain(m, false).mesh
	var before := _mesh_sums(whole.mesh)
	var cut := MapBuilder.split_regions(whole)
	var after := PackedFloat64Array()
	after.resize(before.size())
	var small := true
	for r in cut.get_children():
		var part := _mesh_sums((r as MeshInstance3D).mesh)
		for i in part.size():
			after[i] += part[i]
		var size := (r as MeshInstance3D).get_aabb().size
		small = small and size.x <= MapBuilder.MERGE_REGION + 2.0 * MapData.CELL and size.z <= MapBuilder.MERGE_REGION + 2.0 * MapData.CELL
	var same := before.size() == after.size()
	for i in before.size():
		same = same and absf(before[i] - after[i]) <= 1e-3 * maxf(1.0, absf(before[i]))
	check(cut.get_child_count() > 20 and small, "World 1's land is cut into %d regions, each about a region across" % cut.get_child_count())
	check(same, "...holding the very same triangles, every vertex's place, normal, colour and UVs as they were")
	cut.free()


## Order-free sums of a mesh's vertex data, all its surfaces together: [triangles, then sums of position, normal,
## colour, uv, uv2 and their squares].
func _mesh_sums(mesh: Mesh) -> PackedFloat64Array:
	var sums := PackedFloat64Array()
	sums.resize(29)
	for surf in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(surf)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var u: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2] if arr[Mesh.ARRAY_TEX_UV2] != null else PackedVector2Array()
		var count := idx.size() if idx.size() > 0 else v.size()
		sums[0] += count / 3
		for t in count:
			var i := idx[t] if idx.size() > 0 else t
			var vals: Array[float] = [v[i].x, v[i].y, v[i].z]
			vals.append_array([n[i].x, n[i].y, n[i].z] if n.size() > 0 else [0.0, 0.0, 0.0])
			vals.append_array([c[i].r, c[i].g, c[i].b, c[i].a] if c.size() > 0 else [0.0, 0.0, 0.0, 0.0])
			vals.append_array([u[i].x, u[i].y] if u.size() > 0 else [0.0, 0.0])
			vals.append_array([u2[i].x, u2[i].y] if u2.size() > 0 else [0.0, 0.0])
			for k in 14:
				sums[1 + k] += vals[k]
				sums[15 + k] += vals[k] * vals[k]
	return sums


func _course_ground_tests() -> void:
	print("== course grounds")
	var md := MapData.new()
	md.load_dict({"format": 1, "size": [4, 1], "ground": ["gxqo"], "height": ["1111"], "nodes": [], "paths": []})
	check(md.has_ground(1, 0) and not md.has_land(1, 0) and not md.has_land(2, 0) and md.has_land(3, 0),
		"molten lava and crumble are ground, but never where you come back")
	var built: Dictionary = MapBuilder.terrain(md, false)
	var slab := MapBuilder.crumble_slab(Node3D.new(), md, Vector2i(2, 0), true)
	check(slab.body != null and is_equal_approx(float(slab.top), MapData.STEP), "a crumble cell is its own slab, at its height")
	(built.mesh as Node).free()
	(slab.node as Node).get_parent().free()
	var p: MapPlayer = map_node.players[0]
	var m: MapData = map_node.map
	var other: MapPlayer = map_node.players[1]
	other.global_position += Vector3(0, 0, 6.0)
	cur[0] = Vector3.ZERO
	await ticks(20)
	var c := m.cell_of(p.global_position)
	var was := m.ground_at(c.x, c.y)
	var safe := p.last_safe
	# a conveyor east
	m.set_ground(c.x, c.y, "e")
	var x0 := p.global_position.x
	await ticks(15)
	check(p.global_position.x > x0 + 0.4, "a conveyor carries you its way (%.2f east)" % (p.global_position.x - x0))
	m.set_ground(c.x, c.y, was)
	await ticks(30)
	# a bounce pad
	c = m.cell_of(p.global_position)
	was = m.ground_at(c.x, c.y)
	m.set_ground(c.x, c.y, "o")
	var top := p.global_position.y
	var y0 := top
	for i in 30:
		await ticks(1)
		top = maxf(top, p.global_position.y)
	m.set_ground(c.x, c.y, was)
	check(top - y0 > 1.5, "a bounce pad throws you up (%.2f)" % (top - y0))
	await ticks(90)
	# crumble: it shakes, then drops away, and comes back
	c = m.cell_of(p.global_position)
	was = m.ground_at(c.x, c.y)
	var slab2 := MapBuilder.crumble_slab(map_node, m, c, true)
	map_node.grounds.crumbles.append(slab2)
	slab2["state"] = 0
	slab2["t"] = 0.0
	map_node.grounds._by_cell[c] = slab2
	m.set_ground(c.x, c.y, "q")
	await ticks(roundi((MapGrounds.WAIT + MapGrounds.SHAKE) * 60.0) + 6)
	check(int(slab2.state) == 2, "crumble shakes a moment after you stand on it, then drops away")
	m.set_ground(c.x, c.y, was)
	map_node.grounds.crumbles.erase(slab2)
	map_node.grounds._by_cell.erase(c)
	(slab2.node as Node).queue_free()
	await ticks(60)
	# molten lava: knocked out as by the sea (on an island: back where it was safe)
	p.last_safe = safe
	c = m.cell_of(p.global_position)
	was = m.ground_at(c.x, c.y)
	m.set_ground(c.x, c.y, "x")
	await ticks(3)
	m.set_ground(c.x, c.y, was)
	check(p.splashed, "molten lava knocks you out (back on safe ground)")
	await ticks(30)
	other.global_position -= Vector3(0, 0, 6.0)


## The underwater look (presentation): a camera put under the water fogs over and gets the underwater picture,
## and comes back as it was once it's out. (No frames pass in between: the map's own camera stays put.)
func _underwater_tests() -> void:
	print("== underwater look")
	var uw_node: MapUnderwater = map_node.underwater
	check(uw_node != null, "the island has an underwater look")
	if uw_node == null:
		return
	var uw_cam: Camera3D = map_node.split.camera_of(0)
	var uw_keep_hook: Callable = MapPlayer.water_hook
	var uw_keep_env: Environment = uw_cam.environment
	var uw_surface := uw_cam.global_position.y + 3.0
	MapPlayer.water_hook = func(_at: Vector3) -> float: return uw_surface
	for uw_i in 10:
		uw_node.step(0.1)
	check(uw_node.is_under(uw_cam) and uw_node.any_under() and uw_cam.environment != null
		and uw_cam.environment != uw_keep_env and uw_cam.environment.fog_enabled,
		"a camera under the water is under, in the water's fog")
	check(uw_node._layer != null and uw_node._layer.visible, "...with the underwater picture over its view")
	MapPlayer.water_hook = func(_at: Vector3) -> float: return -INF
	for uw_i in 10:
		uw_node.step(0.1)
	check(not uw_node.is_under(uw_cam) and uw_cam.environment == uw_keep_env and not uw_node._layer.visible,
		"out of the water: the camera and the picture as they were")
	MapPlayer.water_hook = uw_keep_hook
	_water_fx_tests()


## Splashes and wakes (presentation): falling in throws up a splash, swimming along leaves rings behind,
## and they all spread and fade away. Driven straight through _watch (no frames pass, the hook faked).
func _water_fx_tests() -> void:
	print("== splashes and wakes")
	var fx: MapWaterFx = map_node.water_fx
	check(fx != null, "the island has splashes and wakes")
	if fx == null:
		return
	var fx_keep: Callable = MapPlayer.water_hook
	MapPlayer.water_hook = func(_at: Vector3) -> float: return 0.0
	fx._rings.clear()
	fx._drops.clear()
	fx._seen.clear()
	fx._watch(-7, Vector3(0, 1.0, 0), 1.0, 1.0 / 60.0)
	fx._watch(-7, Vector3(0, -0.2, 0), 1.0, 1.0 / 60.0)  # (in, fast: 72 units/s down)
	check(fx._drops.size() >= 8 and fx._rings.size() >= 2, "falling in throws up a splash (%d drops, %d rings)" % [fx._drops.size(), fx._rings.size()])
	var fx_before := fx._rings.size()
	for fx_i in 30:  # swimming along at the top, 6 units/s
		fx._watch(-7, Vector3(0.1 * (fx_i + 1), -0.4, 0), 1.0, 1.0 / 60.0)
	check(fx._rings.size() >= fx_before + 3, "swimming along leaves a wake of rings (%d new)" % (fx._rings.size() - fx_before))
	fx._draw()
	check(fx._ring_mm.visible_instance_count == fx._rings.size() and fx._drop_mm.visible_instance_count == fx._drops.size(),
		"...all of them drawn")
	for fx_i in 40:
		fx._age(0.1)
	check(fx._rings.is_empty() and fx._drops.is_empty(), "...and they spread, fall back and fade away")
	var fx_sea := false
	for fx_n: Node in map_node.find_children("*", "MeshInstance3D", true, false):
		var fx_m := (fx_n as MeshInstance3D).material_override as ShaderMaterial
		if fx_m != null and fx_m.shader != null and fx_m.shader.code.contains("wave_slope") and fx_n.name != "PoolWater":
			fx_sea = true
	check(map_node.map.theme == "castle" or fx_sea, "the sea has rolling waves, glints and shore foam")
	MapPlayer.water_hook = fx_keep


## Picking up your own pet: only from a crouch, stood still on the ground - a GRAB standing or on the move takes
## nothing. In the game it's a light prop (MapCarry.pet_pickup): its sprout hops up into your arms, GRAB throws it
## as any prop, it lands and trots back into the line. And the hands-up bubble: holding GRAB with nothing to pick up.
## Pets walk round boulders, rocks and stumps, never through them: a big rock beside their leader's way, the leader
## walking past it and round it (the rock between them and their line), and no pet ever inside it; and they keep up.
func _pet_rock_tests(q: MapPlayer) -> void:
	print("== pets and rocks")
	var fol: MapFollowers = map_node.followers
	var col: MapCollide = map_node.collide
	var md: MapData = map_node.map
	if col == null:
		check(false, "the island's collision, for the pets to walk round")
		return
	# The flattest, most open patch of land, 5 each way (fewest spots off the land, steep, or with something on them).
	var pr_at := Vector3.INF
	var pr_bad := 1 << 30
	var pr_why := {}
	for cz in range(2, md.depth - 2):
		for cx in range(2, md.width - 2):
			if not md.has_land(cx, cz) or md.ground_at(cx, cz) == "w":
				continue
			var mid := md.cell_top(Vector2i(cx, cz))
			var bad := 0
			var why := {}
			for oz in range(-5, 6):
				for ox in range(-5, 6):
					var at := mid + Vector3(ox, 0, oz)
					var c := md.cell_of(at)
					var no := ""
					if not md.has_land(c.x, c.y) or md.ground_at(c.x, c.y) == "w":
						no = "sea"
					elif absf(md.surface_y(at) - mid.y) > 0.6:
						no = "steep"
					elif not col.clear_at(at.x, md.surface_y(at) + 0.3, at.z, 1.0):
						no = "solid"
					if no != "":
						bad += 1
						why[no] = int(why.get(no, 0)) + 1
					if bad >= pr_bad:
						break
				if bad >= pr_bad:
					break
			if bad < pr_bad:
				pr_bad = bad
				pr_at = mid
				pr_why = why
			if pr_bad == 0:
				break
		if pr_bad == 0:
			break
	print("  (pets-and-rocks patch %s: %d spots off %s)" % [pr_at, pr_bad, pr_why])
	if pr_at == Vector3.INF or pr_bad > 6:
		check(false, "a flat open patch of the island for the pets-and-rocks test (%d spots off: %s)" % [pr_bad, pr_why])
		return
	var keep_parade: Array = Session.parade.get(q.slot, [])
	var keep_got := [Session.map_powers.duplicate(true), Session.map_taken.duplicate(true), Session.next_powers.duplicate(true)]  # (walking about, the leader may pick something up)
	Session.parade[q.slot] = [0, 1, 2, 3, 4, 5]
	fol.rebuild(q)
	var line: Array = fol._lines.get(q, [])
	var y0 := pr_at.y
	var put := func(x: float, z: float) -> void:  # (the leader put there, still - nothing left over to carry them off,
		q.global_position = Vector3(pr_at.x + x, y0 + MapPlayer.FEET + 0.02, pr_at.z + z)  # and no enemy wandering
		q.velocity = Vector3.ZERO                                                         # by knocks them into a bubble)
		q.invuln = maxf(q.invuln, 1.0)
	# Their leader stands west of where the rock will go, their line behind them.
	q.face_dir = Vector3(1, 0, 0)
	put.call(-4.5, -1.25)
	fol.teleport()
	for t in 90:
		put.call(-4.5, -1.25)
		await ticks(1)
	# The rock: 1.4 wide, 2.5 tall (far over a pet's step up).
	var rock := StaticBody3D.new()
	rock.name = "PetTestRock"
	var rock_shape := CollisionShape3D.new()
	var rock_box := BoxShape3D.new()
	rock_box.size = Vector3(1.4, 2.5, 1.4)
	rock_shape.shape = rock_box
	rock.add_child(rock_shape)
	map_node.add_child(rock)
	rock.global_position = pr_at + Vector3(0, 1.25 - 0.1, 0)
	var lo := pr_at + Vector3(-0.7, -0.1, -0.7)
	var hi := pr_at + Vector3(0.7, 2.4, 0.7)
	await ticks(2)
	check(not col.clear_at(pr_at.x, y0 + 0.05, pr_at.z, 0.6), "the test rock is solid to the island's collision")
	# Their goal in the rock: they wait by it instead.
	var probe: MapFollowers.Sprout = line[0]
	var keep_pos := probe.global_position
	probe.global_position = pr_at + Vector3(-2.0, 0, 0)
	probe.near_at = Vector3.INF
	probe.goal_raw = Vector3.INF
	fol._look_round(probe, col, 0)
	probe.goal = pr_at + Vector3(-0.3, 0, 0.1)
	var fixed: Vector3 = fol._clear_goal(probe, col, 1)
	check(not MapFollowers._in_solid(probe.near, fixed) and fixed.x < pr_at.x - 0.7,
		"a pet's spot inside a rock moves to the nearest clear spot by it, on its own side (%s)" % [fixed - pr_at])
	# ...and its step into the rock slides along it, or stops: never in.
	probe.global_position = pr_at + Vector3(-1.05, 0, 0.0)
	var into := probe.global_position
	probe.global_position = into + Vector3(0.2, 0, 0.05)
	fol._steer(probe, into, 1.0 / 60.0)
	check(probe.global_position.x <= pr_at.x - 0.7 - MapFollowers.BODY_R + 0.001,
		"a pet stepping into a rock goes along it instead (%s)" % [probe.global_position - pr_at])
	probe.global_position = keep_pos
	probe.near_at = Vector3.INF
	probe.goal_raw = Vector3.INF
	probe.aim = Vector3.INF
	# The walk: east past the rock's south side, a tight turn round its east end, back west along its north side (the
	# rock between them and their line), round its west end and off east again past its south side.
	var path: Array[Vector3] = [Vector3(-4.5, 0, -1.25), Vector3(1.25, 0, -1.25), Vector3(1.25, 0, 1.25),
		Vector3(-1.25, 0, 1.25), Vector3(-1.25, 0, -1.25), Vector3(4.0, 0, -1.25)]
	var inside := []
	var worst_far := 0.0
	var speed := 4.0 / 60.0
	for seg in range(1, path.size()):
		var a: Vector3 = path[seg - 1]
		var b: Vector3 = path[seg]
		var steps := maxi(ceili(a.distance_to(b) / speed), 1)
		q.face_dir = (b - a).normalized()
		for st in steps:
			var u := float(st + 1) / float(steps)
			var p := a.lerp(b, u)
			put.call(p.x, p.z)
			await ticks(1)
			for i in line.size():
				var s: Node3D = line[i]
				var sp := s.global_position
				if sp.x > lo.x and sp.x < hi.x and sp.z > lo.z and sp.z < hi.z and sp.y < hi.y and sp.y > lo.y - 0.5:
					inside.append("%d@%d:%s" % [i, seg, (sp - pr_at).snapped(Vector3.ONE * 0.01)])
	check(inside.is_empty(), "walking past and round a big rock, no pet is ever inside it (%d times: %s)" % [inside.size(), inside.slice(0, 6)])
	for t in 150:
		put.call(path[path.size() - 1].x, path[path.size() - 1].z)
		await ticks(1)
	var lead := MapFollowers._feet(q)
	for i in line.size():
		var sp: Vector3 = (line[i] as Node3D).global_position
		worst_far = maxf(worst_far, Vector2(sp.x - lead.x, sp.z - lead.z).length() - float(i + 1) * MapFollowers.STEP * MapFollowers.GAP)
	check(worst_far < 2.0, "...and they keep up with their leader all the same (the furthest %.2f past its place in line)" % worst_far)
	rock.queue_free()
	await ticks(2)
	# A tree trunk on their trail, between two pets of the line (their leader stood ahead): their leader walks on,
	# and the pets behind it go round it, not through it.
	var walkers := range(PropModels.PETS.size()).filter(func(v: int) -> bool:
		return not str(PropModels.PETS[v][2]) in MapFollowers.FLY_KINDS + MapFollowers.SEA_KINDS)
	Session.parade[q.slot] = walkers.slice(0, 5)  # (walkers all: one lane, one file)
	fol.rebuild(q)
	line = fol._lines.get(q, [])
	q.face_dir = Vector3(1, 0, 0)
	var lead_x := -4.0
	put.call(lead_x, 0.0)
	fol.teleport()
	for t in 30:
		put.call(lead_x, 0.0)
		await ticks(1)
	while lead_x < 0.0:
		lead_x = minf(lead_x + speed, 0.0)
		put.call(lead_x, 0.0)
		await ticks(1)
	for t in 90:
		put.call(lead_x, 0.0)
		await ticks(1)
	var mid: Vector3 = ((line[1] as Node3D).global_position + (line[2] as Node3D).global_position) * 0.5
	var trunk := StaticBody3D.new()
	trunk.name = "PetTestTrunk"
	var trunk_shape := CollisionShape3D.new()
	var trunk_box := BoxShape3D.new()
	trunk_box.size = Vector3(0.5, 2.5, 0.5)
	trunk_shape.shape = trunk_box
	trunk.add_child(trunk_shape)
	map_node.add_child(trunk)
	trunk.global_position = Vector3(mid.x, y0 + 1.25 - 0.1, mid.z)
	var t_lo := Vector3(mid.x - 0.25, y0 - 0.1, mid.z - 0.25)
	var t_hi := Vector3(mid.x + 0.25, y0 + 2.4, mid.z + 0.25)
	var in_trunk := func(sp: Vector3) -> bool:
		return sp.x > t_lo.x and sp.x < t_hi.x and sp.z > t_lo.z and sp.z < t_hi.z and sp.y < t_hi.y and sp.y > t_lo.y - 0.5
	var t_start: Array = line.filter(func(s: Node3D) -> bool: return in_trunk.call(s.global_position))
	var t_on_trail := false
	for tp: Vector3 in fol._trails.get(q, PackedVector3Array()):
		t_on_trail = t_on_trail or in_trunk.call(tp)
	var t_lead := MapFollowers._feet(q) - pr_at
	check(t_start.is_empty() and t_on_trail and Vector2(t_lead.x, t_lead.z).length() < 0.5,
		"a tree trunk stands on the pets' trail, between two of them, their leader ahead (%s; leader %s)" % [mid - pr_at, t_lead])
	var t_in := []
	while lead_x < 4.0:
		lead_x = minf(lead_x + speed, 4.0)
		put.call(lead_x, 0.0)
		await ticks(1)
		for i in line.size():
			var sp: Vector3 = (line[i] as Node3D).global_position
			if in_trunk.call(sp):
				t_in.append("%d:%s" % [i, (sp - mid).snapped(Vector3.ONE * 0.01)])
	for t in 150:
		put.call(lead_x, 0.0)
		await ticks(1)
	check(t_in.is_empty(), "their leader walks on: the pets behind the trunk go round it, never in it (%d times: %s)" % [t_in.size(), t_in.slice(0, 6)])
	var t_far := INF
	for t in 150:  # (round the trunk and back in line: give them up to as long again, done as soon as they are)
		t_far = 0.0
		lead = MapFollowers._feet(q)
		for i in line.size():
			var sp: Vector3 = (line[i] as Node3D).global_position
			t_far = maxf(t_far, Vector2(sp.x - lead.x, sp.z - lead.z).length() - float(i + 1) * MapFollowers.STEP * MapFollowers.GAP)
		if t_far < 2.0:
			break
		put.call(lead_x, 0.0)
		await ticks(1)
	var t_where := []
	for i in line.size():
		t_where.append("%d:%s" % [i, ((line[i] as Node3D).global_position - lead).snapped(Vector3.ONE * 0.01)])
	check(t_far < 2.0, "...and catch up with their leader past it (the furthest %.2f past its place in line; trunk at %s; %s)" % [t_far, (mid - lead).snapped(Vector3.ONE * 0.01), t_where])
	trunk.queue_free()
	await ticks(2)
	# A boss arena shuts with their leader inside and them outside: they come in through its wall.
	var gate := {"rect": Rect2(pr_at.x + 3.0, pr_at.z - 4.0, 8.0, 8.0), "bodies": []}
	map_node.arenas._build_walls(gate)
	await ticks(2)
	var left_out := line.filter(func(s: Node3D) -> bool: return s.global_position.x < pr_at.x + 3.0).size()
	check(left_out >= 3 and not col.clear_at(pr_at.x + 3.0, y0 + 0.05, pr_at.z, 0.6), "an arena's wall shuts players in, %d of the pets outside" % left_out)
	var gz := 0.0
	for to_z: float in [-1.25, 1.25, -1.25, 1.25, 0.0]:
		while gz != to_z:
			gz = move_toward(gz, to_z, speed)
			put.call(4.0, gz)
			await ticks(1)
	var still_out := line.filter(func(s: Node3D) -> bool: return s.global_position.x < pr_at.x + 3.0).size()
	check(still_out == 0, "...and the pets follow their leader through it (%d left outside)" % still_out)
	for n: Node in gate.bodies + [gate.walls]:
		n.queue_free()
	await ticks(2)
	Session.map_powers = keep_got[0]
	Session.map_taken = keep_got[1]
	Session.next_powers = keep_got[2]
	q.set_powers(Session.map_powers_for(q.slot))
	Session.parade[q.slot] = keep_parade
	fol.rebuild(q)


func _pet_grab_tests(q: MapPlayer) -> void:
	print("== picking up pets")
	var fol: MapFollowers = map_node.followers
	var c: MapCarry = map_node.carry
	var pg_line: Array = fol._lines.get(q, [])
	if pg_line.is_empty():
		check(false, "a pet line to test with")
		return
	q.global_position = map_node.map.cell_top(map_node.map.nearest_ground(map_node.map.cell_of(q.global_position), {})) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	await ticks(60)  # (settled on the ground)
	var pg_keep_in := q.input
	var pg_keep_mode := q.mode
	var pg_keep_vel := q.velocity
	var pg_dt := 1.0 / 60.0
	var pg_none := InputFrame.new()
	var pg_grab := InputFrame.new()
	pg_grab.held = InputFrame.GRAB
	pg_grab.pressed = InputFrame.GRAB
	# (the conditions, straight through pet_pickup: no frames pass, the pose put back after)
	q.velocity = Vector3.ZERO
	q.mode = MapPlayer.Mode.NORMAL
	check(not c.pet_pickup(q) and q.held_item < 0, "GRAB standing up next to a pet doesn't pick it up")
	q.mode = MapPlayer.Mode.CROUCH
	q.velocity = Vector3(5.0, 0.0, 0.0)
	check(not c.pet_pickup(q) and q.held_item < 0, "...nor crouched on the move")
	q.mode = pg_keep_mode
	q.velocity = pg_keep_vel
	# the real thing, frame by frame: crouch, Grab
	var pg_count := c.items.size()
	cur[q.slot] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(10)
	check(q.grounded() and q.mode == MapPlayer.Mode.CROUCH, "(crouched on the ground)")
	cur[q.slot] = Vector3(0, 0, InputFrame.CROUCH | InputFrame.GRAB)
	await ticks(2)
	cur[q.slot] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(1)
	var pg_it := c.held_by(q)
	var pg_idx := q.held_item
	check(not pg_it.is_empty() and bool(pg_it.get("pet", false)) and pg_it.state == MapCarry.State.LIFT,
		"crouched, still, on the ground: GRAB picks up your pet (a light prop in the game)")
	var pg_pet: MapFollowers.Sprout = fol.holding(q)
	check(pg_pet != null and pg_pet in pg_line and pg_pet.item == pg_idx, "...one of your sprouts, bound to it")
	await ticks(roundi(MapCarry.LIFT_TIME * 60.0) + 4)
	cur[q.slot] = Vector3.ZERO
	await ticks(6)
	if pg_pet != null and not pg_it.is_empty():
		check(pg_it.state == MapCarry.State.HELD and pg_pet.hop >= 1.0 and q.pet_held == pg_pet
			and pg_pet.global_position.distance_to(fol._arms(q)) < 0.05, "it hops up into your arms")
		check(not q.hands_up(), "...no hands-up bubble then")
		check(map_node.throw_hints.trajectory_for(q).size() > 2, "...and the throw's arc shows, as for any prop")
		await _press(q.slot, InputFrame.GRAB)
		check(pg_it.state == MapCarry.State.FLY and pg_pet.flying and q.pet_held == null and q.held_item < 0,
			"GRAB again throws it")
		for pg_i in 300:
			await ticks(1)
			if pg_it.state == MapCarry.State.REST:
				break
		await ticks(2)
		var pg_land: Vector3 = pg_it.at
		var pg_off := Vector2(pg_pet.global_position.x - pg_land.x, pg_pet.global_position.z - pg_land.z).length()
		var pg_home := pg_pet.global_position.distance_to(q.global_position)  # (lost off the edge: back by its leader)
		check(pg_it.state == MapCarry.State.REST and not pg_pet.flying and not pg_pet.held and pg_pet.item < 0
			and (pg_off < 1.0 or pg_home < 3.0), "...it comes down again and goes back into the line (%s, %s, %s, %s, %.2f off, %.2f from you)" % [
				pg_it.state, pg_pet.flying, pg_pet.held, pg_pet.item, pg_off, pg_home])
		if map_node.faith != null:
			map_node.faith.hold = 0.0  # (lost off the edge: a sin, and the island held still a moment)
		await ticks(30)
		cur[q.slot] = Vector3(0, 0, InputFrame.CROUCH)
		await ticks(10)
		cur[q.slot] = Vector3(0, 0, InputFrame.CROUCH | InputFrame.GRAB)
		await ticks(2)
		cur[q.slot] = Vector3.ZERO
		check(q.held_item == pg_idx and c.items.size() == pg_count + (1 if pg_idx == pg_count else 0),
			"picking up a pet again reuses its spent prop (%d, %d props)" % [q.held_item, c.items.size()])
		c.drop_by(q)
		for pg_i in 120:
			await ticks(1)
			if pg_it.state == MapCarry.State.REST:
				break
		await ticks(2)
		check(fol.holding(q) == null and q.pet_held == null and q.held_item < 0, "knocked out of your arms: it's let go of")
	q.mode = MapPlayer.Mode.NORMAL
	q.input = pg_grab
	check(q.hands_up(), "holding GRAB with nothing to pick up: hands up")
	q._show_hands(pg_dt)
	check(q.hands_sprite != null and q.hands_sprite.visible and q.hands_sprite.texture != null, "...the hands bubble shows over them")
	q.input = pg_none
	q._show_hands(pg_dt)
	check(not q.hands_sprite.visible, "...and goes when they let go")
	q.input = pg_keep_in
	q.mode = pg_keep_mode
	q.velocity = pg_keep_vel
	# Pets swim: over the water they float at the top, bobbing, and leave a wake.
	var sw_keep: Callable = MapPlayer.water_hook
	MapPlayer.water_hook = func(_at: Vector3) -> float: return 0.0
	var sw_pet: MapFollowers.Sprout = pg_line[0]
	var sw_keep_at := sw_pet.global_position
	sw_pet.global_position = Vector3(-60.0, 3.0, -60.0)  # (off the island: open water)
	sw_pet.lift = 0.0
	for sw_i in 120:
		fol._fall(sw_pet, 1.0 / 30.0)
	var sw_y := sw_pet.global_position.y
	check(sw_pet.swimming and absf(sw_y + MapFollowers.FLOAT_SINK) <= MapFollowers.BOB + 0.02,
		"a pet over the water floats at the top, bobbing (feet %.2f under)" % -sw_y)
	var sw_fx: MapWaterFx = map_node.water_fx
	if sw_fx != null:
		sw_fx._rings.clear()
		sw_fx._seen.clear()
		for sw_i in 40:
			sw_pet.global_position.x += 0.08
			sw_fx._watch(-9, sw_pet.global_position, MapWaterFx.PET_SIZE, 1.0 / 60.0)
		check(sw_fx._rings.size() >= 2, "...and paddling along leaves a little wake (%d rings)" % sw_fx._rings.size())
	# A sea pet dives after its leader under the water; a winged one hovers over it, and flies up high after them.
	var sw_kinds: Array = PropModels.PETS.map(func(e: Array) -> String: return str(e[2]))
	var sw_sea := MapFollowers.Sprout.new(sw_kinds.find("shark"))
	var sw_fly := MapFollowers.Sprout.new(sw_kinds.find("dragon"))
	var sw_walk := MapFollowers.Sprout.new(sw_kinds.find("pig"))
	for sw_s: MapFollowers.Sprout in [sw_sea, sw_fly, sw_walk]:
		fol.add_child(sw_s)
		sw_s.global_position = Vector3(-60.0, 0.0, -60.0)
		sw_s.lead_y = -3.0  # (their leader 3 under)
		sw_s.lift = 0.0
	check(sw_sea.sea and not sw_sea.flier and sw_fly.flier and not sw_walk.sea and not sw_walk.flier, "sea, winged and walking pets known apart")
	sw_sea.lane = MapFollowers.Lane.UNDER
	sw_fly.lane = MapFollowers.Lane.SKY
	sw_walk.lane = MapFollowers.Lane.GROUND
	for sw_i in 150:
		for sw_s: MapFollowers.Sprout in [sw_sea, sw_fly, sw_walk]:
			fol._fall(sw_s, 1.0 / 30.0)
	check(sw_sea.diving and sw_sea.global_position.y < -2.0, "a sea pet dives down after its leader (%.2f)" % sw_sea.global_position.y)
	check(not sw_fly.diving and absf(sw_fly.global_position.y - MapFollowers.SKY_H) < 0.15, "a winged pet flies in the sky lane over the water (%.2f)" % sw_fly.global_position.y)
	check(sw_walk.swimming and absf(sw_walk.global_position.y + MapFollowers.FLOAT_SINK) < 0.1, "...a walking one floats on top")
	for sw_s: MapFollowers.Sprout in [sw_sea, sw_fly, sw_walk]:
		sw_s.queue_free()
	var sw_spot := fol.on_ground(Vector3(-60.0, 0.0, -58.0), Vector3(-60.0, 0.0, -60.0))
	check(Vector2(sw_spot.x + 60.0, sw_spot.z + 58.0).length() < 0.01, "a spot out on the water stays on the trail (not pulled in on its leader)")
	var wp := MapBuilder.warp_pad("meadow")
	check(wp.get_child_count() >= 2, "a warp pad: a little Start pad with a glowing ring")
	wp.free()
	var rb_line: Array = fol._lines.get(q, [])
	if rb_line.size() >= 2:
		var rb_at: Array = rb_line.map(func(e: Node3D) -> Vector3: return e.global_position)
		fol.rebuild(q)
		var rb_new: Array = fol._lines.get(q, [])
		var rb_same := rb_new.size() == rb_at.size()
		for rb_i in mini(rb_new.size(), rb_at.size()):
			rb_same = rb_same and (rb_new[rb_i] as Node3D).global_position.distance_to(rb_at[rb_i]) < 0.001
		check(rb_same, "changing a hat or costume leaves the pets where they are")
	var spot_area := Rect2(960, 0, 960, 1080)
	for n in range(2, 9):  # (the menus' tiles, and each split view's: apart, on the screen, none a sliver)
		var full := Rect2(0, 0, 1600, 900)
		var tiles: Array = range(n).map(func(i: int) -> Rect2: return OwnMenus.tile(full, n, i))
		var parts: Array = range(n).map(func(i: int) -> Rect2: return MapSplit.cell(n, i, full.size))
		for set_: Array in [tiles, parts]:
			var ok := set_.all(func(r: Rect2) -> bool: return full.grow(0.5).encloses(r) and minf(r.size.x / 1240.0, r.size.y / 880.0) > 0.3)
			for i in n:
				for j in i:
					ok = ok and not (set_[i] as Rect2).grow(-0.5).intersects(set_[j])
			check(ok, "%d players: a fair part of the screen each (%s)" % [n, set_[n - 1]])
	var spot_menu: Array[Rect2] = [Rect2(1150, 560, 600, 430)]
	var clear_spot: Vector3 = WORLD_MAP.card_spot(Vector2(420, 150), spot_area, [] as Array[Rect2], 90.0)
	var spot: Vector3 = WORLD_MAP.card_spot(Vector2(420, 150), spot_area, spot_menu, 90.0)
	var spot_r := Rect2(spot.x, spot.y, 420 * spot.z, 150 * spot.z)
	check(clear_spot.z == 1.0 and absf(clear_spot.x + 210.0 - 1440.0) < 1.0 and spot_area.encloses(spot_r) and not spot_r.intersects(spot_menu[0]) and spot.z > 0.6,
		"a level's card sits in its player's part, clear of a menu open there (%s)" % spot_r)
	var nt_chest := {tier = "wood", key = "zz_chest", at = map_node.players[0].global_position, node = Node3D.new(), opened = false, lid_t = 0.0}
	var nt_card: bool = map_node._card.visible
	map_node._open_chest(nt_chest, map_node.players[0])
	(nt_chest.node as Node).free()
	Session.map_taken.erase("zz_chest")
	check(map_node._card.visible == nt_card and (map_node.hud as Hud)._toasts.get_children().any(func(t: Hud.Toast) -> bool: return "in a chest" in t.text),
		"what a chest held pops up along the top, not in a box at the bottom")
	(map_node.hud as Hud).award([["ACHIEVEMENT UNLOCKED", Color.GOLD], ["Test", Color.WHITE], ["New hat: Test", Color.WHITE]],
		Achievements.medallion({texture = Art.icon("coin")}, 56, true), 1.0)
	for i in 30:
		await get_tree().process_frame
	check((map_node.hud as Hud)._toasts.get_children().any(func(t: Hud.Toast) -> bool: return t.award and t._card.size.y > 50.0 and t.size.y > 50.0),
		"an achievement's card comes up in with them")
	sw_pet.global_position = sw_keep_at
	sw_pet.swimming = false
	MapPlayer.water_hook = sw_keep


func _swim_tests() -> void:
	print("== pools and swimming")
	var md := MapData.new()
	md.load_dict({"format": 1, "size": [3, 1], "ground": ["gwg"], "height": ["222"], "nodes": [], "paths": []})
	check(md.is_pool(1, 0) and not md.has_land(1, 0) and md.has_ground(1, 0) and md.has_land(0, 0),
		"a Pool is ground but not land (no respawning in it, no walking enemies)")
	check(md.floor_height(1, 0) == 2 - MapData.POOL_STEPS and md.floor_height(0, 0) == 2
		and is_equal_approx(md.pool_surface(Vector2i(1, 0)), 2 * MapData.STEP - MapData.POOL_SINK)
		and md.pool_surface(Vector2i(0, 0)) == -INF, "...its floor sits POOL_STEPS under its water")
	# deep enough to swim in: from its floor, a stroke up (and drifting on after it) never reaches the top
	var deep := MapData.POOL_STEPS * MapData.STEP - MapData.POOL_SINK  # (water over the floor)
	var stroke := absf(Tuning.SWIM_STROKE) * MapPlayer.MAP_SCALE
	var rise := stroke * stroke / (2.0 * Tuning.SWIM_ACCEL * MapPlayer.MAP_SCALE)
	var chest_deep := deep - MapPlayer.FEET - MapPlayer.CHEST  # (stood on the floor: their chest this far under)
	check(MapData.POOL_STEPS >= 8 and chest_deep - rise > MapPlayer.SWIM_BAND * 3.0,
		"a pond is deep: %.1f units of water, a jump off its floor rises %.1f of the %.1f to the top" % [deep, rise, chest_deep - MapPlayer.SWIM_BAND])
	var built: Dictionary = MapBuilder.terrain(md, false)
	var low: float = (built.mesh as MeshInstance3D).mesh.get_aabb().position.y
	check(low <= (2 - MapData.POOL_STEPS) * MapData.STEP + 0.01, "the terrain goes down to the pool's floor (%.1f)" % low)
	check(MapBuilder.pool_water(md) != null, "...and there's water over it")
	(built.mesh as Node).free()
	# swimming: water over where P1 stands
	var p: MapPlayer = map_node.players[0]
	var keep: Callable = MapPlayer.water_hook
	var floor_y := p.global_position.y
	var surface := floor_y + 1.6
	MapPlayer.water_hook = func(_at: Vector3) -> float: return surface
	cur[0] = Vector3.ZERO
	await ticks(60)
	check(p.in_water and not p.surfaced and absf(p.velocity.y) < 0.05, "down in a pool, let go and you stay down (no floating up)")
	var under_x := p.global_position.x
	cur[0] = Vector3(1, 0, 0)
	await ticks(30)
	print("  (underwater, holding right: moved %.2f)" % (p.global_position.x - under_x))
	check(p.global_position.x - under_x > 0.35, "underwater, the stick swims you along (%.2f)" % (p.global_position.x - under_x))
	cur[0] = Vector3.ZERO
	p.global_position.x = under_x
	p.velocity = Vector3.ZERO
	await ticks(10)
	p.global_position.y = surface - MapPlayer.CHEST - MapPlayer.SWIM_FLOAT - 0.1
	p.velocity = Vector3.ZERO
	await ticks(90)
	var chest := surface - (p.global_position.y + MapPlayer.CHEST)
	check(p.in_water and p.surfaced and absf(chest - MapPlayer.SWIM_FLOAT) < 0.15,
		"at a pool's top you float (chest %.2f under)" % chest)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(9)
	check(not p.surfaced and p.velocity.y < -Tuning.SWIM_DIVE_SPEED * MapPlayer.MAP_SCALE * 0.5,
		"hold Crouch to dive (%.2f)" % p.velocity.y)
	await ticks(60)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(20)
	check(p.velocity.y > 0.0, "hold Jump underwater to swim up")
	for i in 120:  # (keep holding it: all the way back up to the top)
		if p.surfaced:
			break
		await ticks(1)
	check(p.surfaced, "...back up to the top")
	cur[0] = Vector3.ZERO
	await ticks(4)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	await ticks(2)
	check(p.velocity.y > Tuning.SWIM_STROKE * -1.5 * MapPlayer.MAP_SCALE, "at the top, Jump leaps out (%.2f)" % p.velocity.y)
	cur[0] = Vector3.ZERO
	MapPlayer.water_hook = keep
	await ticks(90)
	check(not p.in_water, "out of the water, you're out of it")


func _load_map(path: String) -> void:
	Session.map_path = path
	Session.map_arrive = ""
	Session.map_return = {}
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	cur.clear()
	map_node._opening_t = 0.0
	await ticks(10)


## A seed picked up out on a real island: one more of that island's seeds (the HUD's count, its shop's), no coins, a word of
## it and no show; and it's gone for good.
func _island_seed_tests() -> void:
	print("== the islands' own seeds")
	var keep := [Session.map_path, Session.map_arrive, Session.map_return, Session.map_taken.duplicate(true)]
	await _load_map("res://maps/world_1.json")
	var seed_th := {}
	for th: Dictionary in map_node.things.things:
		if str(th.type) == "seed" and str(th.key) != "" and not th.on \
				and not map_node.things.things.any(func(o: Dictionary) -> bool:  # (one out in the open, not shut in a quake block)
					return str(o.type) == "quake_block" and Vector2(o.at.x - th.at.x, o.at.z - th.at.z).length() < 2.0):
			seed_th = th
			break
	check(not seed_th.is_empty(), "World 1 has a seed out on the island")
	if seed_th.is_empty():
		return
	var key := str(seed_th.key)
	var finds_was: Dictionary = Session.seed_finds.duplicate()
	var w := Session.island_of_map(map_node.map.path, map_node.map.name)
	var count_was := Session.island_seeds(w)
	var total_was := Session.seeds_total()
	var coins_was: int = map_node.team_coins()
	var p: MapPlayer = map_node.players[0]
	p.global_position = (seed_th.at as Vector3) + Vector3(0, MapPlayer.FEET + 0.1, 0)
	p.velocity = Vector3.ZERO
	for i in 30:
		await ticks(1)
		if seed_th.on:
			break
	await ticks(12)  # (the counters are looked at ten times a second)
	var label: Label = map_node._seed_label
	check(w == 0 and seed_th.on and Session.island_seeds(w) == count_was + 1 and Session.seeds_total() == total_was + 1
		and label != null and label.text == "%d/%d" % [Session.seed_count("isle:res://maps/world_1.json"), int(Seeds.COUNTS[0]["isle:res://maps/world_1.json"])],
		"picking up an island's seed adds one to its seed count, and the HUD counter shows it (%d -> %d, HUD %s)"
		% [count_was, Session.island_seeds(w), label.text if label != null else "-"])
	check(p.cheer_t <= 0.0 and _toast_says(Session.seed_words(0, map_node.seed_found(), map_node._seeds_total)), "...with a word of it, and nobody stops to hold it up")
	check(map_node.team_coins() == coins_was, "...and pays no coins (%d -> %d)" % [coins_was, map_node.team_coins()])
	await _load_map("res://maps/world_1.json")
	var back := {}
	for th: Dictionary in map_node.things.things:
		if str(th.key) == key:
			back = th
	check(back.is_empty() and Session.island_seeds(w) == count_was + 1,
		"...it's gone when you come back, and the count stays (%s, %d)" % [str(back.is_empty()), Session.island_seeds(w)])
	Session.seed_finds = finds_was
	Session.map_path = keep[0]
	Session.map_arrive = keep[1]
	Session.map_return = keep[2]
	Session.map_taken = keep[3]


func _toast_says(text: String) -> bool:
	return (map_node.hud as Hud)._toasts.get_children().any(func(t: Node) -> bool: return str(t.get(&"text")) == text)


## Light against darkness (MapFaith) on real islands: the chapel, scrolls, a dark deed's burden and repenting,
## shadows only the light drives off, the Armor of God, and the Deceiver in the desert with his chest.
func _faith_tests() -> void:
	print("== light against darkness")
	var keep := [Session.map_path, Session.map_arrive, Session.map_return, Session.map_taken.duplicate(true), Session.faith.duplicate(true),
		Session.map_powers.duplicate(true), Session.next_powers.duplicate(true), Session.wallets.duplicate(true)]
	Session.faith = {}
	await _load_map("res://maps/world_2.json")
	var f: MapFaith = map_node.faith
	check(f != null and f.chapel != Vector3.INF, "an island has its chapel")
	if f == null or f.chapel == Vector3.INF:
		return
	var kinds := {}
	for u in f.pickups:
		kinds[str(u.kind)] = int(kinds.get(str(u.kind), 0)) + 1
	check(int(kinds.get("scroll", 0)) == Session.ISLE_SCROLLS and f.scrolls_here() == Vector2i(0, Session.ISLE_SCROLLS) and int(kinds.get("fruit", 0)) == 1 and int(kinds.get("armor", 0)) == 1 and f.shadows.size() >= 3,
		"...six verse scrolls, a fruit, a piece of armor and shadows on World 2 (%s, %d shadows)" % [str(kinds), f.shadows.size()])
	# every island has room for everything to find on it (World 1's full: its finds go in small clearings)
	var short := ""
	for i in Session.WORLDS.size():
		var g := MapFaith.new(map_node, MapData.load_file(str(MapScreen.LAYOUT.keys()[i])))
		g._place()
		var n := {}
		for u in g.pickups:
			n[str(u.kind)] = int(n.get(str(u.kind), 0)) + 1
		if n != ({scroll = Session.ISLE_SCROLLS, fruit = 2 if i == 0 else 1, armor = 1} if i >= 1 and i <= MapFaith.ARMOR.size()
				else {scroll = Session.ISLE_SCROLLS, fruit = 2 if i == 0 else 1}):
			short += " %d: %s" % [i + 1, n]
		g.free()
	MapFaith.current = f
	check(short == "", "every island has all its scrolls, fruit and armor out%s" % short)
	var p: MapPlayer = map_node.players[0]
	for q in map_node.players:
		if q != p:
			_park(q, Vector3(0, 0, 400))
	var take := func(u: Dictionary) -> void:
		p.global_position = (u.at as Vector3) + Vector3(0, MapPlayer.FEET - 0.85, 0)
		p.velocity = Vector3.ZERO
	var scrolls: Array = f.pickups.filter(func(u: Dictionary) -> bool: return str(u.kind) == "scroll")
	take.call(scrolls[0])
	await ticks(3)
	check(bool(scrolls[0].taken) and Session.faith_scrolls() == 1 and int(Session.faith_deeds(0)[0]) == 1,
		"a scroll picked up: kept, and a good deed (%d scrolls, %s)" % [Session.faith_scrolls(), str(Session.faith_deeds(0))])
	map_node._tally_finds()
	check(map_node._scroll_label != null and map_node._scroll_label.text == "1/%d" % Session.ISLE_SCROLLS,
		"...and one more on the corner's count of this island's scrolls (%s)" % (map_node._scroll_label.text if map_node._scroll_label != null else "none"))
	var gifts: String = map_node._gift_label.text
	var faith_was: Dictionary = Session.faith.duplicate(true)
	Session.faith_set_bit("fruit", 1)
	Session.faith_set_bit("armor", 0)
	map_node._tally_finds()
	check(gifts == "0/15" and map_node._gift_label.text == "2/15", "the fruit and the armor count together, by the scrolls (%s, %s)" % [gifts, map_node._gift_label.text])
	Session.faith = faith_was
	f.hold = 0.0
	# a dark deed: a burden - no levels, no fast travel - until you repent and do something good
	f._dark(0, "")
	check(Session.faith_burdened(0) and f.blocked(p) == (map_node.players.size() > 1),
		"a dark deed leaves a burden: the party, split between the Light and the Dark, can't go on")
	check(MapFaith.soul(0) < 0.0, "...that soul's in the Dark on the scale (%.2f)" % MapFaith.soul(0))
	p.global_position = f.chapel + Vector3(0, MapPlayer.FEET + 0.1, 0)
	p.velocity = Vector3.ZERO
	await ticks(130)
	check(Session.faith_repented(0) and Session.faith_burdened(0) and float(f.light_t.get(0, 0.0)) > 0.0,
		"standing still in the chapel is a prayer: repented, and the light (repented %s, light %.1f)" % [str(Session.faith_repented(0)), float(f.light_t.get(0, 0.0))])
	check(f.on_hurt(p), "...and no harm comes to you in the sanctuary")
	check(p.praying and RigModel.data().anims.has("pray"), "...on your knees, hands together (praying %s)" % str(p.praying))
	check(f.find_child("ChapelSolid", true, false) != null and map_node.collide != null
		and not map_node.collide.clear_at(f.chapel.x + 2.0, f.chapel.y + 0.5, f.chapel.z + 2.0, 1.0)
		and map_node.collide.clear_at(f.chapel.x, f.chapel.y + 0.3, f.chapel.z - 0.4, 1.0),
		"the chapel's posts, pews and altar are solid; its aisle's open")
	take.call(scrolls[1])
	await ticks(3)
	check(not Session.faith_burdened(0) and not f.blocked(p), "...then a good deed: forgiven, free to carry on")
	check(float(f.hold) > 0.0 and MapFaith.soul(0) > 0.0, "a verse found: the island holds still a moment while it's read aloud")
	var held := p.global_position
	cur[0] = Vector3(1, 0, 0)
	await ticks(10)
	cur[0] = Vector3.ZERO
	check(p.global_position.distance_to(held) < 0.01, "...nobody moves while it holds")
	f.hold = 0.0
	check(Voice.spoken("\"For God so loved the world\"  - John 3:16") == "For God so loved the world. John chapter 3, verse 16",
		"verses are read as words (%s)" % Voice.spoken("\"For God so loved the world\"  - John 3:16"))
	SoulLight._glow.clear()
	SoulLight._hurt.clear()
	var rest := SoulLight.level(0)
	SoulLight.hurt(0)
	var hurt_lv := SoulLight.level(0)
	SoulLight._hurt.clear()
	Session.add_coins(0, 1)
	Session.add_coins(0, 1)
	var coin_lv := SoulLight.level(0)
	Session.add_coins(0, -2)
	SoulLight._glow.clear()
	check(map_node.find_child("SoulLight", false, false) != null and hurt_lv < rest - 0.5 and coin_lv > rest,
		"each player's circle of Light or Dark: a hit darkens it, coins brighten it (%.2f rest, %.2f hurt, %.2f coins)" % [rest, hurt_lv, coin_lv])
	SoulLight.kill(0)
	var kill_lv := SoulLight.level(0)
	SoulLight._glow.clear()
	SoulLight.boss([0])
	var boss_lv := SoulLight.level(0)
	SoulLight._glow.clear()
	SoulLight.explore(0, Vector2i(900, 900))
	SoulLight.explore(0, Vector2i(901, 900))
	var far_lv := SoulLight.level(0)
	SoulLight._glow.clear()
	SoulLight.lost_life(0)
	var lost := float(SoulLight._glow.get(0, 0.0))
	var sl: SoulLight = map_node.find_child("SoulLight", false, false)
	sl._process(10.0)
	var faded := float(SoulLight._glow.get(0, 0.0))
	SoulLight._glow.clear()
	check(kill_lv > rest and boss_lv > kill_lv and far_lv > rest and lost < 0.0 and faded > lost,
		"...beating an enemy, a boss and going somewhere new light it, and a life lost darkens it - fading by itself (%.2f %.2f %.2f; %.2f -> %.2f)"
		% [kill_lv, boss_lv, far_lv, lost, faded])
	Session.faith["burden"] = {0: [0, 0]}
	SoulLight.lift(0, 5.0)
	var dark_lit := SoulLight.level(0)
	Session.faith["burden"] = {}
	SoulLight._glow.clear()
	check(dark_lit < 0.0, "...but light earned never takes a burden away: that's a chapel's (%.2f)" % dark_lit)
	await _dark_bubble_tests()
	check(map_node.find_child("DayNight", false, false) != null, "an island has its day and night")
	if not f.shadows.is_empty():
		Session.faith["clock"] = 0.5
		f._shadows_tick(0.0, [])
		f.shadows[0].alive = false
		Session.faith["clock"] = 0.9
		f._shadows_tick(0.0, [])
		check(bool(f.shadows[0].alive), "nightfall brings the shadows back")
		f.hold = 0.0
	var keep_clock := Session.day_clock()
	Session.faith["clock"] = 0.95
	check(Session.is_night() and DayNight.darkness(0.95) == 1.0 and DayNight.darkness(0.5) == 0.0, "...night at 10:48 PM, day at noon")
	Session.faith["clock"] = keep_clock
	if map_node.players.size() > 1:
		for q in map_node.players:
			Session.faith_deed(q.slot, false)
		check(not f.blocked(p) and f.party_dark(), "all in the Dark together: on they go, into the level's Dark version")
		Session.faith["burden"] = {}
		check(not f.party_dark(), "...all in the Light: its Light version")
	# shadows: a spin passes through; the light drives them off
	var s: Dictionary = f.shadows[0]
	f.light_t.clear()
	p.global_position = (s.at as Vector3) + Vector3(1.0, MapPlayer.FEET - MapFaith.SHADOW_HOVER, 0)
	p.velocity = Vector3.ZERO
	p.invuln = 5.0
	p.spin_t = Tuning.SPIN_TIME
	await ticks(2)
	check(bool(s.alive), "a spin can't hurt a shadow (without the Sword of the Spirit)")
	f.light_t[0] = 30.0
	await ticks(90)
	check(not bool(s.alive) and int(Session.faith_deeds(0)[0]) >= 3, "...but the light drives it away: a good deed (%s)" % str(Session.faith_deeds(0)))
	# the armor: World 2's is the Belt of Truth
	var armor: Array = f.pickups.filter(func(u: Dictionary) -> bool: return str(u.kind) == "armor")
	take.call(armor[0])
	await ticks(3)
	check(Session.faith_armor(0) and Session.faith_count("armor", 6) == 1, "the Belt of Truth picked up: the team wears it")
	f.hold = 0.0
	# sins: stealing from the stall, throwing a friend into harm, unkind words
	f.light_t.clear()
	Session.faith["burden"] = {}
	check(not f.stall.is_empty(), "an island has its market stall")
	if not f.stall.is_empty():
		p.global_position = (f.stall.fruit[0] as Vector3) + Vector3(0, MapPlayer.FEET - 1.0, 0.0)
		p.velocity = Vector3.ZERO
		await ticks(3)
		check(f.stall.fruit[0] == null and Session.faith_burdened(0), "a fruit taken without paying: stealing, a burden")
		f.hold = 0.0
	Session.faith["burden"] = {}
	if map_node.players.size() > 1:
		var q: MapPlayer = map_node.players[1]
		f.thrown(q, p)
		f.harmed(p)
		check(Session.faith_burdened(q.slot) and not Session.faith_burdened(0), "a friend thrown into harm: the thrower's sin")
	check(Sins.unkind("you are so stupid") and Sins.unkind("OMG no") and not Sins.unkind("hello class, nice pass")
		and Sins.censor("you are stupid!") == "you are ******!", "unkind words are found and starred out (%s)" % Sins.censor("you are stupid!"))
	Session.faith["burden"] = {}
	var aw := Awards.new(map_node, 0)
	aw.tab = Awards.FAITH
	var faith_view: AwardsView = aw.make_view()
	map_node.hud.add_child(faith_view)
	faith_view.refresh()
	var deeds: Array = Session.faith_deeds(0)
	var said := " ".join(faith_view.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.visible).map(func(l: Label) -> String: return l.text))
	check(said.contains("Light  %d" % deeds[0]) and said.contains("Dark  %d" % deeds[1]) and said.contains("The Armor of God") and said.contains("Belt of Truth")
		and said.contains("God is light") and said.contains("New Living Translation") and not (said + Scripture.NOTICE).contains("Catholic"), "the achievements' Faith tab has your light and dark, the armor, a verse, and whose translation it is")
	faith_view.free()
	# the Deceiver in the desert: his chest is a dark deed, a stomp hurts him
	await _load_map(MapFaith.DESERT)
	f = map_node.faith
	check(f != null and not f.dec.is_empty() and not f.chest.is_empty(), "the Deceiver and his chest wait in the desert")
	if f != null and not f.chest.is_empty():
		p = map_node.players[0]
		for q in map_node.players:
			if q != p:
				_park(q, Vector3(0, 0, 400))
		var coins: int = Session.coins_of(0)
		p.global_position = (f.chest.at as Vector3) + Vector3(0, MapPlayer.FEET + 0.1, 0.8)
		p.velocity = Vector3.ZERO
		await ticks(2)
		await _press(0, InputFrame.GRAB)
		check(bool(f.chest.open) and Session.coins_of(0) == coins + MapFaith.CHEST_COINS and Session.faith_burdened(0),
			"taking his gold: the coins, and a dark deed's burden (%d -> %d)" % [coins, Session.coins_of(0)])
		f.dec.awake = true
		var hp := int(f.dec.hp)
		f.dec.hurt_t = 0.0
		f._hit_deceiver(p)
		check(int(f.dec.hp) == hp - 1, "a hit hurts the Deceiver (%d -> %d)" % [hp, int(f.dec.hp)])
	await _judgment_tests()
	Session.settings["experimental"] = false  # (the default game: the update's off)
	await _load_map("res://maps/world_2.json")
	var f2: MapFaith = map_node.faith
	check(f2 != null and f2.chapel != Vector3.INF and f2.shadows.is_empty() and f2.find_child("Merged", true, false) != null
		and map_node.find_child("SoulLight", false, false) == null and map_node.find_child("DayNight", false, false) == null,
		"Experimental off: the chapel (its still parts one mesh), but no shadows, circles or clock")
	Session.faith_deed(0, false)
	check(not Session.faith_burdened(0) and Session.faith_deeds(0)[1] >= 1 and not Session.is_night(),
		"...a sin is kept but weighs on nothing, and there's no night")
	Session.settings["experimental"] = true
	Session.map_path = keep[0]
	Session.map_arrive = keep[1]
	Session.map_return = keep[2]
	Session.map_taken = keep[3]
	Session.faith = keep[4]
	Session.map_powers = keep[5]  # (the stall's fruit gave a power-up; the chest, coins)
	Session.next_powers = keep[6]
	Session.wallets = keep[7]


## Out of lives: a dark bubble at the chapel, lifted only by a player in the Light with a life to give.
func _dark_bubble_tests() -> void:
	print("== the dark bubble")
	var f: MapFaith = map_node.faith
	var bb: MapBubbles = map_node.bubbles
	if map_node.players.size() < 2:
		return
	var keep_lives := Session.lives.duplicate()
	var a: MapPlayer = map_node.players[0]
	var b: MapPlayer = map_node.players[1]
	for q in map_node.players:
		if q != a and q != b:
			_park(q, Vector3(0, 0, 400))
	f.hold = 0.0
	Session.faith["burden"] = {a.slot: [0, 0]}
	Session.lives[a.slot] = 3
	Session.lives[b.slot] = 0
	bb.enter_dark(b)
	b.bubble_t = 1.0
	var home := f.chapel + Vector3(0, MapBubbles.FLOAT, 0)
	check(b.bubble and b.dark and Vector2(b.global_position.x - home.x, b.global_position.z - home.z).length() < MapBubbles.TETHER
		and SoulLight.level(b.slot) == -1.0 and not f.party().has(b),
		"out of lives: a dark bubble over the chapel, all in the Dark (%s)" % str(b.global_position - home))
	a.global_position = f.chapel + Vector3(0.0, 0.05, 0.0)
	a.velocity = Vector3.ZERO
	b.global_position = home
	await ticks(3)
	f.hold = 0.0
	check(b.bubble and b.dark and Session.lives_of(a.slot) == 3, "...a player in the Dark can't lift it")
	Session.faith["burden"] = {}
	Session.lives[a.slot] = 1
	a.global_position = f.chapel + Vector3(0.0, 0.05, 0.0)
	b.global_position = home
	await ticks(3)
	f.hold = 0.0
	check(b.bubble and b.dark and Session.lives_of(a.slot) == 1, "...nor one with only their last life")
	Session.lives[a.slot] = 3
	a.global_position = f.chapel + Vector3(0.0, 0.05, 0.0)
	b.global_position = home
	await ticks(3)
	f.hold = 0.0
	check(not b.bubble and not b.dark and Session.lives_of(b.slot) == 1 and Session.lives_of(a.slot) == 2
		and not SoulLight.dark_bubble.has(b.slot),
		"...a player in the Light lifts them out, giving one of their lives (%d, %d)" % [Session.lives_of(a.slot), Session.lives_of(b.slot)])
	Session.lives[b.slot] = 0
	bb.enter_dark(b)
	bb._grace(false)
	check(not b.bubble and Session.lives_of(b.slot) == Tuning.START_LIVES, "...and with no one to come, grace lifts them out")
	Session.lives = keep_lives
	Session.faith["burden"] = {}
	f.hold = 0.0
	b.invuln = 0.0


## The story's end: the Great White Throne on World 1 - shut till the Deceiver's beaten and the armor's all found;
## every Book opened, every heart chained; then each one's own choice, and the chains of those who believe fall.
func _judgment_tests() -> void:
	print("== the Great White Throne")
	Session.faith["deceiver"] = 0
	await _load_map("res://maps/world_1.json")
	var f: MapFaith = map_node.faith
	var j: MapJudgment = f.judgment if f != null else null
	check(j != null and not j.open, "World 1 has the Great White Throne, its gate shut till the story's end")
	if j == null:
		return
	Session.faith["deceiver"] = 1
	Session.faith["armor"] = 63
	await ticks(2)
	check(j.open, "...open once the Deceiver's beaten and the whole Armor of God is found")
	var party := f.party()
	for p in party:
		p.global_position = j.front() + Vector3(0, MapPlayer.FEET + 0.05, 0)
		p.velocity = Vector3.ZERO
	await ticks(roundi(MapJudgment.GATHER * 60.0) + 10)
	check(j.active() and j.stage == "beats" and j.beats.size() == party.size() + 6,
		"the whole party together before it: it begins, a Book opened for each (%s, %d beats)" % [j.stage, j.beats.size()])
	j.i = party.size() + 1  # (straight on to "every heart burdened")
	j.t = 0.0
	j._begin_beat()
	await ticks(3)
	check(j.chained.size() == party.size() and MapFaith.soul(party[0].slot) < -0.5, "...every heart chained, however good (%d)" % j.chained.size())
	var held := party[0].global_position
	cur[party[0].slot] = Vector3(1, 0, 0)
	await ticks(10)
	cur[party[0].slot] = Vector3.ZERO
	check(party[0].global_position.distance_to(held) < 0.01, "...and nobody walks off while it plays")
	j.i = j.beats.size()
	await ticks(3)
	check(j.stage == "choose", "then each one chooses (%s)" % j.stage)
	await _press(party[0].slot, InputFrame.JUMP)
	check(int(j.chose.get(party[0].slot, -1)) == 1 and not j.chained.has(party[0].slot) and not Session.faith_burdened(party[0].slot)
		and MapFaith.soul(party[0].slot) >= 0.6, "\"I believe\": the chains fall away, saved by grace")
	if party.size() > 1:
		await _press(party[1].slot, InputFrame.GRAB)
		check(int(j.chose.get(party[1].slot, -1)) == 0 and j.chained.has(party[1].slot), "\"Not yet\": free to choose, still carrying it")
		for k in range(2, party.size()):
			await _press(party[k].slot, InputFrame.JUMP)
		await ticks(roundi(MapJudgment.CHOOSE_GRACE * 60.0) + 10)
	else:
		await ticks(roundi(MapJudgment.ALL_SAVED_WAIT * 60.0) + 10)
	check(j.stage == "end", "...and then the end (%s)" % j.stage)
	j.i = j.beats.size()
	await ticks(3)
	check(not j.active() and Session.faith_flag("judged") and (party.size() < 2 or Session.faith_burdened(party[1].slot)),
		"it's over: the story's end is kept, and a \"not yet\" goes on burdened, the door still open")


## A stack of bots in the water brings itself ashore (BotWalk.ashore), whoever's up there: in an island's pond, and in a 3D
## level with one dug in it (none of ours has water).
func _wet_stack_tests() -> void:
	print("== stacks of bots in the water")
	Session.roster.clear()
	for i in 9:
		Session.roster.append({slot = i, device = 100 if i == 0 else BotBrain.DEVICE, color = i % 4})
	Session.map_path = "res://maps/world_1.json"
	Session.map_arrive = ""
	Session.map_return = {}
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	cur.clear()
	map_node._opening_t = 0.0
	await ticks(20)
	var pond := Vector2i(22, 22)
	for n: int in [2, 4, 8]:
		for deep in 3:
			await _wet_stack(pond, n, deep, false, Callable(), "%d bots, %s" % [n, ["at the top", "halfway down", "on the bottom"][deep]])
	await _wet_stack(pond, 4, 0, true, Callable(), "you idle on three bots, at the top")
	await _wet_stack(pond, 8, 2, true, Callable(), "you idle on seven, on the bottom")
	await _wet_stack(pond, 4, 2, true, func(_t: int) -> Vector3: return Vector3(0, -1, 0), "you steering for the bank, on the bottom")
	await _wet_stack(pond, 4, 1, true, func(t: int) -> Vector3: return Vector3(0, 0, J if t % 40 < 12 and t < 150 else 0), "you jumping about up there")
	# theirs to steer: away from the nearest bank, if that's where they point; held down, they stay down
	var b := _wet_start(pond, 4, 0, true)
	var from := b.global_position
	cur[0] = Vector3(-0.6, 0, 0)
	await ticks(20)
	check(b.in_water and b.global_position.x < from.x - 0.5 and absf(b.global_position.z - from.z) < 0.2, "the one riding steers: the bots go their way (%s)" % (b.global_position - from).snappedf(0.1))
	b = _wet_start(pond, 4, 0, true)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(60)
	check(b.in_water and not b.surfaced, "...and dives with them")
	cur[0] = Vector3.ZERO
	# no bank they can get up: afloat, and still
	b = _wet_start(pond, 4, 2, false)
	var nav := MapNav.of(map_node)
	var kinds := nav.what.duplicate()
	for id in nav.what.size():
		if nav.kind(id) == MapNav.LAND:
			nav.what[id] = MapNav.SOLID
	await ticks(120)
	from = b.global_position
	var went := 0.0
	for i in 120:
		await ticks(1)
		went = maxf(went, b.global_position.distance_to(from))
	check(b.in_water and b.surfaced and went < 0.3, "no bank to get up: they float at the top, no thrashing (%.2f)" % went)
	nav.what = kinds
	# in a 3D level
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/meadow_run_3d.json"))
	var s: Dictionary = d.sections.main
	pond = Vector2i(18, 67)
	for z in range(65, 70):
		s.ground[z] = str(s.ground[z]).substr(0, 16) + "wwwww" + str(s.ground[z]).substr(21)
	for k: String in ["props", "entities"]:
		s[k] = (s[k] as Array).filter(func(e: Dictionary) -> bool:
			var at: Array = e.get("cell", [e.get("x", 0), e.get("z", 0)])
			return absi(int(at[0]) - pond.x) > 3 or absi(int(at[1]) - pond.y) > 3)
	var path := "user://wet_3d.json"
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(JSON.stringify(d))
	out.close()
	Session.play_path = path
	var w: World = load("res://scenes/world.tscn").instantiate()
	w.input_provider = _provider
	get_tree().root.add_child(w)
	await ticks(60)
	map_node = w.section
	check(map_node != null and map_node.map.is_pool(pond.x, pond.y), "a 3D level with a pond in it")
	if map_node != null:
		await _wet_stack(pond, 4, 2, false, Callable(), "a 3D level's pond: 4 bots, on the bottom")
		await _wet_stack(pond, 8, 0, true, Callable(), "a 3D level's pond: you idle on seven")
	w.queue_free()
	Session.play_path = ""
	DirAccess.remove_absolute(path)
	await get_tree().process_frame


## `n` of them stacked up in the pond at `c`: bots, or (`ride`) you on top of them. The bottom one.
func _wet_start(c: Vector2i, n: int, deep: int, ride: bool) -> MapPlayer:
	var ps: Array[MapPlayer] = map_node.players
	var md: MapData = map_node.map
	cur.clear()
	for p in ps:
		if p.carrier != null:
			MapStacking.detach(p, Vector3.ZERO)
	var home := md.cell_top(md.node_cell(md.node("start")))
	for p in ps:
		p.stand_up()
		p.velocity = Vector3.ZERO
		p.global_position = home + Vector3((p.slot % 3 - 1) * 0.9, MapPlayer.FEET + 0.1, (p.slot / 3 - 1) * 0.9)
		p.bot_order = ""
		p.sync_press.fill(-1000)  # (the last go's presses)
		p.sync_wait.fill(0)
		p.bot_plan = ""
		p.bot_mind = null
	var mid := Vector3((c.x + 0.5) * MapData.CELL, 0.0, (c.y + 0.5) * MapData.CELL)
	var low := md.surface_y(mid) + MapPlayer.FEET + 0.1
	var top := md.pool_surface(c) - 0.4
	mid.y = [top, (top + low) * 0.5, low][deep]
	var st: Array[MapPlayer] = []
	for i in n:
		st.append(ps[0] if ride and i == n - 1 else ps[i + 1])
	for p in ps:
		if p.slot != 0:
			map_node._devices[p.slot] = BotBrain.DEVICE if st.has(p) else 100 + p.slot
	st[0].global_position = mid
	for i in n:
		if i > 0:
			MapStacking.attach(st[i], st[i - 1], 0.0)
		if st[i].slot != 0:
			st[i].bot_order = "stack"
			st[i].bot_order_t = 30.0
			st[i].bot_from = 0
	return st[0]


func _wet_stack(c: Vector2i, n: int, deep: int, ride: bool, steer: Callable, what: String) -> void:
	var b := _wet_start(c, n, deep, ride)
	var t := 0
	var dry := 0
	while t < 420 and dry < 20:
		cur[0] = steer.call(t) if steer.is_valid() else Vector3.ZERO
		await ticks(1)
		t += 1
		var at: Vector2i = map_node.map.cell_of(b.global_position)
		dry = dry + 1 if b.grounded() and not b.in_water and map_node.map.has_land(at.x, at.y) else 0
	cur[0] = Vector3.ZERO
	var tall := MapStacking.tower_above(b).size() + 1
	check(dry >= 20 and tall == n, "%s: ashore, still stacked (%.1f s, %d of %d)" % [what, (t - dry) / 60.0, tall, n])


## The ponds on a real island, deep; and World 1's and World 2's hidden flooded caves (MapCave): down at the bottom
## of a pond, a glowing mouth that beams you down into a room under the island - water, ores, a caged pet - and a
## pad in it that beams you back.
func _cave_tests() -> void:
	print("== deep ponds and the hidden caves")
	var keep := [Session.map_path, Session.map_arrive, Session.map_return, Session.map_taken.duplicate(true),
		Session.parade.duplicate(true), Session.owned_of(0).duplicate(true)]
	for path: String in ["res://maps/world_1.json", "res://maps/world_2.json"]:
		Session.map_path = path
		Session.map_arrive = ""
		Session.map_return = {}
		Session.map_taken.erase(path + "#cave#pet")
		get_tree().change_scene_to_file("res://scenes/map.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		map_node = get_tree().current_scene
		map_node.input_provider = _provider
		cur.clear()
		map_node._opening_t = 0.0
		await ticks(10)
		var cave: MapCave = map_node.cave
		var name := path.get_file()
		check(cave != null and MapCave.current == cave, "%s has a hidden cave" % name)
		if cave == null:
			continue
		var md: MapData = map_node.map
		var surf := md.pool_surface(cave.mouth_cell)
		check(md.is_pool(cave.mouth_cell.x, cave.mouth_cell.y) and surf - cave.mouth.y > 4.0,
			"...its mouth is at the bottom of a deep pond (%.1f units of water over it)" % (surf - cave.mouth.y))
		var p: MapPlayer = map_node.players[0]
		var p2: MapPlayer = map_node.players[1]
		p2.global_position = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node("start"))) + Vector3(0, 1.0, 0)
		# Down at the bottom of the pond, a jump doesn't take you out: you swim up from there.
		var bottom := cave.mouth_out + cave.out_dir() * 3.0
		p.global_position = bottom + Vector3(0, MapPlayer.FEET + 0.6, 0)
		p.velocity = Vector3.ZERO
		cur[0] = Vector3(0, 0, InputFrame.CROUCH)
		await ticks(40)
		cur[0] = Vector3.ZERO
		await ticks(10)
		var floor_y := p.global_position.y
		check(p.in_water and p.grounded() and absf(floor_y - MapPlayer.FEET - bottom.y) < 0.3,
			"...dive down and you stand on the pond's floor (%.2f over it, grounded %s)" % [floor_y - MapPlayer.FEET - bottom.y, p.grounded()])
		var walk_x := p.global_position
		cur[0] = Vector3(1, 0, 0)
		await ticks(30)
		cur[0] = Vector3.ZERO
		var walked := Vector2(p.global_position.x - walk_x.x, p.global_position.z - walk_x.z).length()
		check(p.in_water and walked > 0.3 and walked < MapPlayer.WALK * 0.5 and absf(p.global_position.y - floor_y) < 0.3,
			"...and walk slowly along the bottom (%.2f in half a second)" % walked)
		p.global_position = bottom + Vector3(0, MapPlayer.FEET + 0.02, 0)
		p.velocity = Vector3.ZERO
		await ticks(5)
		var top := p.global_position.y
		var surfaced := false
		cur[0] = Vector3(0, 0, InputFrame.JUMP)
		await ticks(2)
		cur[0] = Vector3.ZERO
		for i in 90:
			await ticks(1)
			top = maxf(top, p.global_position.y)
			surfaced = surfaced or p.surfaced or not p.in_water
		check(not surfaced and p.in_water and surf - (top + MapPlayer.CHEST) > MapPlayer.SWIM_BAND,
			"...a jump off the bottom of the pond doesn't pop you out the top (it rose %.2f, still %.2f under)" % [top - floor_y, surf - top - MapPlayer.CHEST])
		cur[0] = Vector3(0, 0, InputFrame.JUMP)  # (holding Jump: you swim all the way up)
		for i in 240:
			await ticks(1)
			if p.surfaced:
				break
		cur[0] = Vector3.ZERO
		check(p.surfaced, "...hold Jump and you swim up to the top")
		# Swim into the glowing mouth: beamed down into the cave.
		p.global_position = cave.mouth_out + cave.out_dir() * 0.4 + Vector3(0, MapPlayer.FEET + 0.3, 0)
		p.velocity = Vector3.ZERO
		await ticks(3)
		check(map_node.things._warping.has(p), "...swim into the glowing mouth at the pond's bottom and you're beamed in")
		await ticks(80)
		check(cave.contains(p.global_position) and not map_node.things._warping.has(p) and p.in_water,
			"...down in the flooded cave, swimming (%s)" % p.global_position.snappedf(0.1))
		check(is_equal_approx(float(MapPlayer.water_hook.call(p.global_position)), cave.water_y)
			and cave.water_y < cave.box.end.y and cave.water_y > cave.box.position.y + 4.0,
			"...its water fills the room, up to just under its ceiling")
		var ores: MeshInstance3D = map_node.find_child("CaveOres", true, false)
		check(ores != null and ores.mesh != null and ores.mesh.get_faces().size() > 300 and ores.material_override is ShaderMaterial,
			"...glowing ores grow on its rock")
		var rock: MeshInstance3D = map_node.find_child("CaveRock", true, false)
		check(rock != null and (rock.material_override as StandardMaterial3D).cull_mode == BaseMaterial3D.CULL_BACK,
			"...its walls drawn from inside only, so the camera sees in")
		check(map_node.find_children("*", "OmniLight3D", true, false).filter(func(l: Node) -> bool: return cave.contains((l as Node3D).global_position)).size() >= 1,
			"...and it's softly lit")
		# A phone's browser: lamps' light painted on the ground, the water's depth looked up, looks drawn out of sight.
		var was_phone := Session._phone
		Session._phone = 1
		var bit := Node3D.new()
		map_node.add_child(bit)
		MapBuilder.lamp(bit, Vector3.ZERO)
		check(bit.find_children("*", "Light3D", true, false).is_empty(), "on a phone a lamp has no real light")
		var wet := MapBuilder.sea_material(map_node.map)
		check(wet.get_shader_parameter("bed") is Texture2D and not MapBuilder._water_code(MapBuilder.SEA_SHADER).contains("hint_depth_texture"),
			"...and the sea looks its depth up, never reading the depth buffer")
		Session._phone = was_phone
		var kids: int = map_node.find_children("*", "", true, false).size()
		var tail := ShaderWarm.Tail.new()
		var loose := MeshInstance3D.new()
		loose.mesh = BoxMesh.new()
		tail.looks = bit.find_children("*", "MeshInstance3D", true, false) + [loose]
		map_node.add_child(tail)
		await ticks(90)
		check(not is_instance_valid(tail) and not is_instance_valid(loose) and bit.find_children("*", "MeshInstance3D", true, false).size() >= 3
			and absi(map_node.find_children("*", "", true, false).size() - kids) < 40, "...looks drawn out of sight are put away after, the scene's own left alone")
		bit.queue_free()
		# The walls hold you in: swim hard at one and you stay in the room, under the island.
		cur[0] = Vector3(-1, 0, 0)
		await ticks(120)
		cur[0] = Vector3.ZERO
		check(cave.contains(p.global_position) and p.global_position.x - MapCollide.R >= cave.box.position.x - 0.01,
			"...its walls hold you in (%.2f from the west wall)" % (p.global_position.x - cave.box.position.x))
		cur[0] = Vector3(0, 0, InputFrame.CROUCH)
		await ticks(60)
		cur[0] = Vector3.ZERO
		check(absf(p.global_position.y - MapPlayer.FEET - cave.box.position.y) < 0.1 and p.grounded(),
			"...and its floor holds you up (%.2f over it)" % (p.global_position.y - MapPlayer.FEET - cave.box.position.y))
		var pets: Array = map_node.followers._lines.get(p, [])
		await ticks(20)
		check(pets.all(func(s: Node3D) -> bool: return cave.contains(s.global_position)),
			"...their pets come down with them (%d)" % pets.size())
		# The caged pet.
		var cage := {}
		for th: Dictionary in map_node.things.things:
			if str(th.type) == "captive" and str(th.key) == MapCave.cage_key(md):
				cage = th
		check(not cage.is_empty() and cave.contains(cage.at), "...a caged pet waits down there (%s)" % MapCave.cage_key(md))
		if not cage.is_empty():
			var v := int(cage.entity.get("sprout", -1))
			var o: Dictionary = Session.owned_of(p.slot).duplicate(true)
			o.pets = (o.get("pets", []) as Array).filter(func(x: Variant) -> bool: return int(x) != v)
			Session.set_owned(p.slot, o)
			p.global_position = (cage.at as Vector3) + Vector3(-1.0, MapPlayer.FEET + 0.05, 0)
			await ticks(4)
			await _press(p.slot, InputFrame.GRAB)
			check(cage.on and Session.pets_of(p.slot).has(v) and Session.map_taken.has(MapCave.cage_key(md)),
				"...Grab at its cage underwater: %s is theirs, for good" % Followers.NAMES[v])
			await ticks(int(60 * (MapPlayer.CHEER_TIME + 0.7)))
		# The pad inside beams you back up to the pond.
		var pad := {}
		for th: Dictionary in map_node.things.things:
			if str(th.type) == "warp" and str(th.entity.get("id", "")) == MapCave.OUT_ID:
				pad = th
		check(not pad.is_empty() and cave.contains(pad.at), "...a warp pad inside is the way out")
		if pad.is_empty():
			continue
		pad.cd = 0.0
		p.global_position = (pad.at as Vector3) + Vector3(0, MapPlayer.FEET + 0.3, 0)
		p.velocity = Vector3.ZERO
		cur[0] = Vector3(0, 0, InputFrame.CROUCH)
		for i in 60:
			await ticks(1)
			if map_node.things._warping.has(p):
				break
		cur[0] = Vector3.ZERO
		check(map_node.things._warping.has(p), "...Crouch on it and you're beamed out")
		await ticks(80)
		var back := p.global_position
		check(not cave.contains(back) and md.is_pool(md.cell_of(back).x, md.cell_of(back).y) and p.in_water
			and Vector2(back.x - cave.mouth.x, back.z - cave.mouth.z).length() > MapCave.MOUTH_REACH + MapCave.MOUTH_OUT,
			"...back in the pond by the mouth, not drawn straight back in (%s)" % back.snappedf(0.1))
		await ticks(30)
		check(not cave.contains(p.global_position) and not map_node.things._warping.has(p), "...and it stays that way")
	check(MapCave.of(MapData.load_file("res://maps/world_3.json")) == null, "World 3 keeps its ponds' secret (no cave)")
	var bad := MapData.new()
	bad.load_dict({"format": 1, "size": [3, 1], "ground": ["gwg"], "height": ["222"], "nodes": [], "paths": [],
		"cave": {"mouth": [0, 0], "side": "n"}})
	check(MapCave.of(bad) == null, "a cave whose mouth isn't in a pond's wall isn't built")
	Session.map_path = keep[0]
	Session.map_arrive = keep[1]
	Session.map_return = keep[2]
	Session.map_taken = keep[3]
	Session.parade = keep[4]
	Session.set_owned(0, keep[5])


func _thing(type: String, at: Vector3, entity := {}) -> Dictionary:
	var node := Sprite3D.new()
	map_node.add_child(node)
	var e := Catalog.defaults(type)
	e.merge(entity, true)
	return map_node.things.add(type, at, node, e, "test#%s" % type)


## The Catalog's other things, working on the map.
func _thing_tests() -> void:
	print("== the mini menus and the cameras")
	MiniPause.big_only = false
	Session.settings["mini_pause"] = false  # (an old save's "Mini pause: off", a switch that's gone: Pause and Inventory still pop up)
	var who: Array[int] = map_node.cam_slots()
	check(who == [0], "by default P1 alone steers the camera (%s)" % str(who))
	Session.settings.cam_p2 = true
	who = map_node.cam_slots()
	check(who.has(0) and who.has(1), "...and another player can be switched on to share it (%s)" % str(who))
	Session.settings.cam_p2 = false
	# P1 dropped out and came back in with bots about: they're the last one now, and still steer
	var devs: Dictionary = map_node._devices.duplicate()
	var ros: Array = Session.roster.map(func(e: Dictionary) -> int: return int(e.get("device", 0)))
	var last: int = map_node.players[-1].slot
	for e: Dictionary in Session.roster:
		e.device = InputHub.KB_A if int(e.slot) == last else BotBrain.DEVICE + int(e.slot)
		map_node._devices[int(e.slot)] = int(e.device)
	map_node._roster_changed()
	check(map_node.cam_slots() == [last] and Session.lead_slot() == last, "back in as P%d among bots, you still steer the camera" % (last + 1))
	check(map_node._player_one_device() == InputHub.KB_A and map_node.may_start(map_node.players[-1])
		and str((map_node._travel_row.get_child(1) as Label).text).begins_with("P%d " % (last + 1)), "...fast travel too, and the tips say so")
	map_node._devices.clear()
	map_node._devices.merge(devs)
	for i in ros.size():
		Session.roster[i].device = ros[i]
	map_node._roster_changed()
	await _press(0, InputFrame.PAUSE)
	check(map_node._mini.is_open(0) and not map_node._paused, "Pause pops up a little menu and doesn't stop the map")
	var other: MapPlayer = map_node.players[1]
	var other_from: Vector3 = other.global_position
	cur[1] = Vector3(1, 0, 0)
	await ticks(20)
	cur[1] = Vector3.ZERO
	check(other.global_position.distance_to(other_from) > 0.5, "...everyone else keeps moving")
	var me_from: Vector3 = map_node.players[0].global_position
	cur[0] = Vector3(1, 0, 0)
	await ticks(20)
	cur[0] = Vector3.ZERO
	check(map_node.players[0].global_position.distance_to(me_from) < 0.3, "...and you stand still while it's open")
	map_node._mini.close(0)
	await ticks(3)
	cur[0] = Vector3(0, 0, InputFrame.PAUSE)
	await ticks(90)
	cur[0] = Vector3.ZERO
	check(map_node._paused and not map_node._mini.is_open(0), "holding Pause fills the ring and opens the full menu")
	map_node._close_pause()
	await ticks(5)
	map_node._mini.open(0, "pause")
	await ticks(3)
	map_node._mini._picked(map_node._mini._options(0).find("Controls"), 0)
	await ticks(3)
	check(map_node._paused and map_node._controls_open, "Jump on Controls in the little menu opens the Controls page")
	map_node._close_pause()
	await ticks(5)
	var map_cards: float = map_node.hud._chips.scale.x
	await _press(0, InputFrame.STORAGE)
	check(map_node._mini.is_open(0), "Storage pops up the little inventory")
	map_node._mini._cycle(0, 1, 1)
	await ticks(20)
	check(absf(map_node.hud._chips.scale.x - map_cards) < 0.01, "...and changing a colour keeps the HUD cards the same size")
	# one look of their own to another: the same colour number, a new colour
	var me0: Dictionary = Session.roster[0]
	var was_entry := me0.duplicate(true)
	var own := Session.COLORS.size() + 3
	me0.color = own
	Session.set_custom_look(own, {color = Color(0.1, 0.1, 0.1), name = "Mine 1"})
	map_node.mini_apply(0)
	await ticks(3)
	var hero0: MapPlayer = map_node.players[0]
	var card0: Hud.Chip = map_node.hud._chips_by_slot[0]
	var old_face := card0._face.texture
	var old_sig: PackedInt32Array = map_node.minimap._sig() if map_node.minimap != null else PackedInt32Array()
	IconStudio._cache[IconStudio.player_key(own, "", -1)] = old_face
	Session.set_custom_look(own, {color = Color(0.0, 0.0, 1.0), name = "Mine 2"})
	map_node.mini_apply(0)
	await ticks(3)
	check(hero0.tag.modulate == UiKit.readable(Color(0, 0, 1)), "changing from one saved look to another recolours the name tag at once")
	check(card0._style.border_color == Color(0, 0, 1) and card0._face.texture != old_face,
		"...and the HUD card: its edge and its portrait")
	var figure := Image.create(384, 384, false, Image.FORMAT_RGBA8)  # (a portrait's square: the bottom middle quarter)
	figure.fill_rect(Rect2i(150, 250, 80, 134), Color.RED)
	var plain := IconStudio._bust(figure)
	figure.fill_rect(Rect2i(170, 100, 40, 150), Color.BLUE)
	var tall := IconStudio._bust(figure)
	var sq := Vector2(46, 46)
	check(Hud.Face.whole(plain, sq) == Rect2(Vector2.ZERO, sq) and Hud.Face.whole(tall, sq).position.y < -10.0
		and absf(Hud.Face.whole(tall, sq).end.y - 46.0) < 0.3 and plain.get_size() == tall.get_size(),
		"every portrait's head is in the same place, a tall hat reaching out over the card (%s)" % Hud.Face.whole(tall, sq))
	check(not IconStudio.ready(IconStudio.player_key(own, "", -1)), "...with no picture of the old look kept")
	check(old_sig.is_empty() or map_node.minimap._sig()[9] != old_sig[9], "...and the minimap's arrow")
	me0.clear()
	me0.merge(was_entry)
	Session.custom_looks.erase(own)
	map_node.on_cosmetics_changed(0)
	map_node._mini.close(0)
	await ticks(3)
	await _press(0, InputFrame.STORAGE)
	var owned_before: Dictionary = Session.owned.duplicate(true)
	Session.owned[0] = {"hats": ["cap"], "trails": [], "trail": "", "costumes": ["tiger"], "costume": "", "favs": ["costume:tiger"]}
	map_node._mini._cycle(0, 2, 1)
	check(Session.costume_of(0) == "tiger" and map_node.players[0].costume == "tiger", "...and a costume goes on you live")
	map_node._mini.close(0)
	await ticks(3)
	Session.owned = owned_before
	map_node.on_cosmetics_changed(0)
	await _press(0, InputFrame.STORAGE)
	check(map_node._mini.is_open(0) and not SettingsRows.KEYS.has("mini_pause") and not Session.DEFAULT_SETTINGS.has("mini_pause"),
		"no setting can turn the little menus off")
	map_node._mini.close(0)
	await ticks(3)
	Session.settings.erase("mini_pause")
	MiniPause.big_only = true  # (the other tests want the big menus)
	print("== the mouse camera")
	var hero: MapPlayer = map_node.players[0]
	var from: Vector3 = hero.global_position
	map_node.look_around(Vector2(-PI / 2.0 / map_node.MOUSE_TURN, 0))
	await ticks(2)
	check(absf(absf(map_node.cam_yaw) - PI / 2.0) < 0.01 and absf(map_node.camera.global_rotation.y - map_node.cam_yaw) < 0.01,
		"the mouse turns the map camera")
	cur[0] = Vector3(0, -1, 0)  # up on the stick
	await ticks(20)
	cur[0] = Vector3.ZERO
	var went: Vector3 = hero.global_position - from
	var ahead: Vector3 = -map_node.camera.global_transform.basis.z
	check(Vector2(went.x, went.z).normalized().dot(Vector2(ahead.x, ahead.z).normalized()) > 0.9, "...and up on the stick goes the way it's facing")
	map_node.look_around(Vector2(0, -100000))
	check(map_node.cam_pitch == map_node.LOOK_UP_MIN, "...and it can't tip over (it looks up at the sky, no further)")
	map_node.cam_yaw = 0.0
	map_node.cam_pitch = map_node.PITCH
	await ticks(20)
	hero.global_position = from
	hero.velocity = Vector3.ZERO
	print("== level things on the map")
	map_node._roster_changed()
	map_node._roster_changed()
	check(map_node.hud.card_count() == Session.roster.size(), "someone joining or leaving doesn't double the HUD cards (%d for %d)"
		% [map_node.hud.card_count(), Session.roster.size()])
	var p: MapPlayer = map_node.players[0]
	var ground := p.global_position
	var at := func(off: Vector3) -> Vector3:
		var v: Vector3 = ground + off
		v.y = map_node.map.height_at(map_node.map.cell_of(v).x, map_node.map.cell_of(v).y) * MapData.STEP
		return v
	var keep: Array[Dictionary] = map_node.things.things.duplicate()
	var clean := func() -> void:
		map_node.things.things.assign(keep)
		p.invuln = 0.0
		p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
		p.bonk_t = 0.0
		p.global_position = ground
		p.velocity = Vector3.ZERO

	# channels: a lever opens a gate on its number, and a mover waits for it
	var gate := _thing("gate", at.call(Vector3(6, 0, 0)), {"channel": 7})
	var lever := _thing("lever", at.call(Vector3(1, 0, 0)), {"channel": 7})
	var mover := _thing("mover", at.call(Vector3(9, 0, 4)), {"channel": 7, "path": "0,0 3,0"})
	await ticks(3)
	check(gate.body.visible and not gate.shape.disabled, "a gate stays shut")
	var x0: float = mover.at.x
	check(x0 == mover.home.x, "...and a mover on the channel waits")
	p.spin_t = 0.2
	await ticks(2)
	p.spin_t = 0.0
	await ticks(20)
	check(lever.on and not gate.body.visible and gate.shape.disabled, "spin a lever: its gate opens")
	check(mover.at.x > x0, "...and its mover goes")
	await ticks(40)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(2)
	check(not lever.on, "Grab at a lever flips it too (a power-up can take over the spin)")
	clean.call()

	# a plate needs its weight
	var plate := _thing("plate", at.call(Vector3.ZERO), {"need": 1, "channel": 8})
	await ticks(2)
	check(plate.on and map_node.things.powered(8), "standing on a plate powers its channel")
	p.global_position = ground + Vector3(4, 0, 0)
	await ticks(2)
	check(not plate.on, "...and stepping off stops it")
	clean.call()

	# hazards
	var saw := _thing("saw", at.call(Vector3(0.3, 0, 0)), {"path": "0,0"})
	await ticks(2)
	check(p.invuln > 0.0, "a saw hurts")
	clean.call()
	var bar := _thing("firebar", at.call(Vector3(1.4, 0, 0)), {"length": 4, "speed": 180})
	await ticks(70)
	check(p.invuln > 0.0, "a firebar swings round and catches you")
	clean.call()
	_thing("cannon", at.call(Vector3(5, 0, 0)))
	await ticks(2)
	check(map_node.enemies.shots.size() > 0, "a cannon fires at you")
	for s in map_node.enemies.shots:
		s.node.queue_free()
	map_node.enemies.shots.clear()
	clean.call()

	# pickups and stops
	var crowns: int = Session.crowns_total()
	var medal := _thing("medal", at.call(Vector3.ZERO))
	await ticks(2)
	check(Session.crowns_total() == crowns + 1 and Session.has_island_crown("test#medal") and Session.map_taken.has("test#medal")
		and not medal.node.visible, "an island's crown counts with the levels' crowns, once")
	check(p.cheer_t > 0.0, "...and its finder holds it up a moment (no control)")
	await ticks(int(MapPlayer.CHEER_TIME * 60.0) + 2)
	check(p.cheer_t <= 0.0, "...then plays on")
	Session.stats.erase(Session.ISLE + "test#medal")
	Session.map_taken.erase("test#medal")
	clean.call()
	# the team ring comes up with them: on the ground stood on it, round their feet high above it
	var teams_was: bool = Session.settings.teams
	var side_was: int = Session.team_of(p.slot)
	Session.settings.teams = true
	if side_was == 0:
		Session.cycle_team(p.slot, 1)
	await ticks(4)
	var low: float = p._team_ring.global_position.y - p.feet_at().y if p._team_ring != null else 99.0
	p.global_position += Vector3(0, 9.0, 0)
	p.velocity = Vector3.ZERO
	await ticks(3)
	var high: float = p._team_ring.global_position.y - p.feet_at().y if p._team_ring != null else 99.0
	check(absf(low) < 0.3 and absf(high) < 0.5 and p.shadow.global_position.y < p.feet_at().y - 5.0,
		"the team ring stays at their feet up high (%.2f on the ground, %.2f in the air), the shadow below" % [low, high])
	while Session.team_of(p.slot) != side_was:
		Session.cycle_team(p.slot, 1)
	Session.settings.teams = teams_was
	clean.call()
	await ticks(4)
	# a heart: a life, held up the same way, and a note of who found it; the 2D figure cheers with the level sheet's dance
	var lives_was: int = Session.lives_of(p.slot)
	_thing("heart", at.call(Vector3.ZERO))
	await ticks(3)
	check(Session.lives_of(p.slot) == lives_was + 1 and p.cheer_t > 0.0
		and map_node.get_children().any(func(c: Node) -> bool: return c is CrownGet.Show3D),
		"a heart is a life, held up overhead while they cheer")
	var heart_note := "%s found a Heart" % Session.tag_of(p.slot)
	check(map_node.hud._toasts.get_children().any(func(t: Node) -> bool: return heart_note in str(t.get(&"text"))),
		"...with a note of who found it")
	check(p.rig != null or (p._dancing == "dance_cheer" and p._dance_view.visible and p.sprite.layers == 0), "...the 2D figure cheering")
	await ticks(int(MapPlayer.CHEER_TIME * 60.0) + 4)
	check(p.rig != null or (p._dancing == "" and not p._dance_view.visible and p.sprite.layers == 1), "...then itself again")
	Session.lives[p.slot] = lives_was
	Session.map_taken.erase("test#heart")
	clean.call()
	if p.rig == null:  # the wheel's dances on the 2D figure
		for d: String in ["dance_disco", "dance_jacks"]:
			var frames := {}
			var began: bool = p.start_dance(d)
			for i in 130:
				await ticks(1)
				if p._dancing == d:
					frames[p._dance_frame] = true
			check(began and frames.size() == 12, "%s plays its own dance on the island's 2D figure (%d frames)" % [d, frames.size()])
			p.dance = ""
			await ticks(2)
		# what a figure wears moves as one with it: the 3D figure is drawn where the player is between ticks
		p.use_rig(true)
		cur[p.slot] = Vector3(1, 0, InputFrame.RUN)
		var off := 0.0
		var lag := 0.0
		for i in 30:
			p.powers.assign(["speed"])
			await get_tree().process_frame
			var home: Vector3 = (p.sprite.global_transform * MapPlayer.RIG_AT)
			off = maxf(off, (p.rig.global_position - p.draw_shift).distance_to(home))
			lag = maxf(lag, p.draw_shift.length())
		cur[p.slot] = Vector3.ZERO
		check(off < 0.01 and lag < 0.5 and not p.rig.is_physics_interpolated(), "the 3D figure and all it wears move as one (%.3f, %.3f)" % [off, lag])
		var pieces: Array = p.rig._wear.values()
		var shoe: Node3D = pieces[0][0] if not pieces.is_empty() else null
		check(shoe != null and not shoe.is_physics_interpolated() and shoe.global_position.distance_to(p.rig.global_position) < 1.0,
			"...its shoes with it (%s)" % str(p.powers))
		p.powers.clear()
		p.use_rig(false)
		clean.call()  # (back where the next thing is put down)
		await ticks(10)
	# a seed: money, like a coin - into the purse, a word and its own sound, no show
	var coins_was: int = Session.coins_of(p.slot)
	var isle: int = map_node.things._island()
	var seeds_was := Session.seeds_total()
	Session.seed_finds.erase(map_node.green_place())
	seeds_was = Session.seeds_total()
	p.cheer_t = 0.0
	var seed_th := _thing("seed", at.call(Vector3.ZERO))
	(seed_th.node as Node).set_meta(&"seed_kind", "pinecone")
	await ticks(2)
	check(isle >= 0 and Session.seeds_total() == seeds_was + 1 and not seed_th.node.visible and p.cheer_t <= 0.0 and Session.coins_of(p.slot) == coins_was
		and not Session.map_taken.has("test#seed") and not Session.has_island_crown("test#seed")
		and not map_node.get_children().any(func(s: Node) -> bool: return s is CrownGet.Show3D and s.crown != null and s.seed),
		"a seed: one more in the purse, no coins, no show, and remembered by its number")
	Session.seed_finds.erase(map_node.green_place())
	check(Session.SEED_KINDS.all(func(k: String) -> bool: return Sfx.MIX.has("seed_" + k) and Sfx._streams.has("seed_" + k)),
		"...every kind with its own sound")
	clean.call()
	var cp := _thing("checkpoint", at.call(Vector3.ZERO))
	await ticks(2)
	check(cp.on and map_node.checkpoints.has(cp.at), "a checkpoint marks where you land when hurt")
	map_node.checkpoints.clear()
	clean.call()
	var a := _thing("warp", at.call(Vector3.ZERO), {"id": "a", "to": "b"})
	var b := _thing("warp", at.call(Vector3(7, 0, 0)), {"id": "b", "to": ""})
	await ticks(1)
	p.global_position = at.call(Vector3.ZERO) + Vector3(0, MapPlayer.FEET + 0.02, 0)
	await ticks(10)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(3)
	cur[0] = Vector3.ZERO
	check(p.beam_k > 0.0 and p.warp_t > 0.0, "crouch on a warp: beamed up, as fast travel (held still)")
	await ticks(int((MapThings.WARP_UP + MapThings.WARP_FLY + MapThings.WARP_DOWN) * 60.0) + 6)
	check(p.global_position.distance_to(b.at) < 2.5 and p.beam_k <= 0.0 and p.warp_t <= 0.0,
		"...and down out of the one it names")
	await ticks(10)
	# with someone on your head: both of you, still stacked
	var r1: MapPlayer = map_node.players[1]
	var r1_home := r1.global_position
	p.global_position = at.call(Vector3.ZERO) + Vector3(0, MapPlayer.FEET + 0.02, 0)
	p.velocity = Vector3.ZERO
	await ticks(6)
	MapStacking.attach(r1, p, 0.0)
	await ticks(4)
	cur[0] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(3)
	cur[0] = Vector3.ZERO
	var both := p.warp_t > 0.0
	await ticks(14)
	both = both and p.beam_k > 0.0 and r1.beam_k > 0.0 and r1.carrier == p
	await ticks(int((MapThings.WARP_UP + MapThings.WARP_FLY + MapThings.WARP_DOWN + MapThings.WARP_EXTRA * 2.0) * 60.0) + 6)
	check(both and p.global_position.distance_to(b.at) < 2.5 and r1.carrier == p and r1.beam_k <= 0.0 and r1.warp_t <= 0.0
		and r1.global_position.y > p.global_position.y + 0.3, "a stack goes through a warp together, and out of it still stacked")
	if r1.carrier != null:
		MapStacking.detach(r1, Vector3.ZERO)
	r1.global_position = r1_home
	r1.velocity = Vector3.ZERO
	await ticks(10)
	clean.call()
	var sign_t := _thing("sign", at.call(Vector3(1, 0, 0)), {"text": "Hello"})
	await ticks(2)
	check(sign_t.label.visible and sign_t.label.text == "Hello", "a sign talks when you're near")
	sign_t.label.queue_free()
	clean.call()
	var goal := _thing("goal", at.call(Vector3.ZERO))
	await ticks(2)
	check(goal.on, "a goal flag can be reached")
	clean.call()
	check(map_node.state_values().size() > 0 and MapThings.LEVEL_ONLY.has("room"), "they're in the lockstep state")


func _bot_signal_tests() -> void:
	var p: MapPlayer = map_node.players[0]
	var b: MapPlayer = map_node.players[1]
	var start: Dictionary = map_node.map.node("start")
	var home: Vector3 = map_node.map.cell_top(map_node.map.node_cell(start)) + Vector3(0, MapPlayer.FEET + 0.1, 1.6)
	if map_node._paused:
		map_node._close_pause()  # (the shop tests leave it open)
	var keep_device = map_node._devices[1]
	map_node._devices[1] = BotBrain.DEVICE
	var place := func() -> void:
		p.global_position = home
		b.global_position = home + Vector3(-3.0, 0.0, 0.0)
		p.velocity = Vector3.ZERO
		b.velocity = Vector3.ZERO
		b.bot_plan = ""
		b.bot_order = ""
	place.call()
	await ticks(20)
	cur[0] = Vector3(0, 0, InputFrame.SIG_STACK)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(p.signal_kind == "stack" and p.signal_t > 0.0 and b.bot_order == "stack", "map: the Stack signal reaches a bot")
	for i in 120:
		await ticks(1)
		if b.carrier == p:
			break
	check(b.carrier == p, "map: ...and it climbs on your head")
	await ticks(4)
	check(p.signal_sprite != null, "map: ...with a signal bubble over you")
	cur[0] = Vector3(0, 0, InputFrame.SIG_STACK)
	await ticks(2)
	cur[0] = Vector3.ZERO
	for i in 40:
		await ticks(1)
		if b.carrier == null:
			break
	check(b.carrier == null, "map: ...and hops off when you signal again")
	await ticks(60)
	# knocked out under a stack: it comes apart, and nobody climbs back on the bubble
	place.call()
	await ticks(10)
	cur[0] = Vector3(0, 0, InputFrame.SIG_STACK)
	await ticks(2)
	cur[0] = Vector3.ZERO
	MapStacking.attach(b, p, 0.0)
	map_node.bubbles.enter(p)
	check(p.bubble and p.carried == null and b.carrier == null, "map: knocked out at the bottom of a stack, it comes apart")
	MapStacking.attach(b, p, 0.0)
	check(b.carrier == null, "map: ...nobody can ride a bubble")
	await ticks(40)
	check(b.carrier == null and b.bot_order != "stack", "map: ...and a bot told to stack gives it up")
	if p.bubble:
		map_node.bubbles.pop(p)
	await ticks(60)
	# the newer commands
	var tell := func(kind: String) -> void:
		cur[0] = Vector3(0, 0, InputFrame.COMMAND | ((WheelInput.BOT_KINDS.find(kind) + 1) << InputFrame.SWAP_SHIFT))
		await ticks(2)
		cur[0] = Vector3.ZERO
	place.call()
	await ticks(20)
	await tell.call("wait")
	await ticks(20)
	var stood := b.global_position
	p.global_position = home + Vector3(2.5, 0.0, 0.0)
	await ticks(120)
	check(b.bot_order == "wait" and b.global_position.distance_to(stood) < 0.6, "map: Wait here: it stays put (%.2f)" % b.global_position.distance_to(stood))
	await tell.call("dance")
	await ticks(30)
	check(b.dance != "", "map: Dance party: it dances")
	await tell.call("copy")
	await ticks(20)
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	var copied := false
	for k in 12:
		await ticks(1)
		copied = copied or not b.grounded()
	cur[0] = Vector3.ZERO
	check(copied, "map: Copy me: you jump, it jumps")
	await ticks(60)
	await tell.call("here")
	await ticks(90)
	check(b.global_position.distance_to(p.global_position) < 4.0, "map: Come here: it does (%.1f)" % b.global_position.distance_to(p.global_position))
	# on a bot's head: what it touches is yours
	place.call()
	await ticks(10)
	MapStacking.attach(p, b, 0.0)
	await ticks(2)
	check(BotBrain.finder(b, map_node, true) == p and BotBrain.finder(p, map_node, false) == p, "map: riding a bot, what it touches is yours")
	var b0 := b.global_position
	cur[0] = Vector3(1, 0, 0)
	await ticks(40)
	cur[0] = Vector3.ZERO
	check(p.carrier == b and b.global_position.distance_to(b0) > 0.8, "map: ...and it goes where you point")
	await ticks(30)
	var jumped := false
	cur[0] = Vector3(0, 0, InputFrame.JUMP)
	for k in 14:
		await ticks(1)
		jumped = jumped or not b.grounded()
	cur[0] = Vector3.ZERO
	await ticks(1)
	cur[0] = Vector3(0, 0, InputFrame.POUND)
	var pounded := false
	for k in 14:
		await ticks(1)
		pounded = pounded or b.pound != MapPlayer.Pound.NONE
	cur[0] = Vector3.ZERO
	check(jumped and pounded and p.carrier == b, "map: ...and jumps and pounds when you do, you still on it (%s, %s)" % [jumped, pounded])
	await ticks(60)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(StackSync.HOLD - 2)
	check(p.carrier == b and StackSync.hold_k(p) > 0.5, "map: Grab held up there fills the ring")
	await ticks(4)
	cur[0] = Vector3.ZERO
	check(p.carrier == null and b.carried == null, "map: ...and takes the stack apart")
	await ticks(60)
	check(BotBrain.finder(b, map_node, true) == null, "map: ...alone, it leaves it for you")
	await ticks(30)

	# picked up busy with an enemy: it stays, and goes for it with you under it; then you steer again
	place.call()
	await ticks(20)
	var busy_foe := _foe("walker", home + Vector3(3.5, -MapPlayer.FEET, 0.0))
	busy_foe.speed = 0.0
	b.global_position = p.global_position + Vector3(-0.9, 0.0, 0.0)
	BotWalk.mind(b).after = busy_foe
	BotWalk.mind(b).after_at = int(map_node.tick)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(b.carrier == p, "map: you pick the bot up")
	var drove := 0
	var stayed := true
	var nearest := 99.0
	for k in 170:
		await ticks(1)
		stayed = stayed and b.carrier == p
		if b.busy_on:
			drove += 1
			nearest = minf(nearest, MapEnemies._flat(busy_foe.at - p.global_position))
		elif drove > 0:
			break
	check(stayed and drove > 5 and nearest < 2.0, "map: ...busy, it takes the stack to what it was after (%d ticks, %.1f off)" % [drove, nearest])
	check(not b.busy_on and drove <= StackSync.BUSY_MOST and (not busy_foe.alive or busy_foe.hp < 1 or busy_foe.chips > 0), "map: ...deals with it, and the stack's yours again")
	map_node.enemies.foes.erase(busy_foe)
	if is_instance_valid(busy_foe.node):
		busy_foe.node.queue_free()
	if b.carrier != null:
		MapStacking.detach(b, Vector3.ZERO)
	await ticks(30)
	# with nothing on: yours at once
	place.call()
	await ticks(20)
	b.global_position = p.global_position + Vector3(-0.9, 0.0, 0.0)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	var took := false
	for k in 50:
		await ticks(1)
		took = took or b.busy_on
	check(b.carrier == p and not took, "map: a bot with nothing on is yours at once, and stays up there")
	if b.carrier != null:
		MapStacking.detach(b, Vector3.ZERO)
	await ticks(60)

	place.call()
	await ticks(20)
	cur[0] = Vector3(0, 0, InputFrame.SIG_THROW)
	await ticks(2)
	cur[0] = Vector3.ZERO
	var lifted := false
	for i in 150:
		await ticks(1)
		lifted = lifted or p.carrier == b
		if lifted and p.carrier == null:
			break
	check(lifted and p.carrier == null and p.velocity.y > 2.0, "map: the Throw signal: it picks you up and throws you (vy %.1f)" % p.velocity.y)
	await ticks(90)

	place.call()
	await ticks(20)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	lifted = false
	var quiet := true
	for i in 150:
		await ticks(1)
		lifted = lifted or p.carrier == b
		quiet = quiet and not b.input.is_held(InputFrame.GRAB)
	cur[0] = Vector3.ZERO
	check(not lifted and quiet, "map: holding Grab is calling for a throw: a bot with nobody to throw leaves you be")
	await ticks(90)

	place.call()
	b.bot_owners = 1 << 5
	await ticks(10)
	cur[0] = Vector3(0, 0, InputFrame.SIG_ATTACK)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(b.signal_t == 0.0, "map: someone else's bot ignores you")
	b.bot_owners = 0
	var chest: Dictionary = MapBuilder.chest(map_node, home + Vector3(2.5, -MapPlayer.FEET, 0.0), "wood", "test_chest", false, map_node.map.theme)
	map_node._chests.append(chest)
	await ticks(4)
	var coins := Session.coins_of(0)
	cur[0] = Vector3(0, 0, InputFrame.SIG_ATTACK)
	await ticks(2)
	cur[0] = Vector3.ZERO
	for i in 180:
		await ticks(1)
		if chest.opened:
			break
	check(chest.opened and Session.coins_of(0) > coins, "map: the Attack signal: a bot smashes a chest, and what's in it is yours")
	map_node._chests.erase(chest)
	b.bot_order = ""
	b.bot_plan = ""

	# the Bots page from the pause menu
	var keep_entry: Dictionary = Session.roster[1].duplicate(true)
	Session.roster[1].device = BotBrain.DEVICE
	await _press(0, InputFrame.PAUSE)
	check(map_node._paused and map_node._pause_options().has("Bots"), "map: the pause menu has Bots")
	map_node._open_menu(MapMenus.Bots.new(map_node, 0), true)
	await ticks(3)
	var menu := map_node._menu as MapMenus.Bots
	check(menu != null and menu.page.panel.find_child("edit1", true, false) != null, "map: ...the same Bots page as the lobby")
	menu.page.panel.show_bot(1)
	check(menu.page.panel.find_child("skill1", true, false) != null, "map: ...and each bot's own")
	menu.page.panel._show_tab(BotsPanel.TABS.find("Moving"))
	menu.page.bot_set(1, 1, 8, BotBrain.HELPER | BotBrain.COLLECTOR, 30)
	check(b.bot_owners == 1 and b.bot_skill == 8 and b.bot_traits == BotBrain.HELPER | BotBrain.COLLECTOR and b.bot_warp == 30
		and int(Session.roster[1].bot_skill) == 8, "map: changing a bot there changes it now, and it stays changed")
	menu.page.panel.rebuild()
	await ticks(1)
	check(menu.page.panel.find_child("warp1", true, false) == null, "map: no warp slider while Warps is off")
	menu.page.bot_set(1, 1, 8, BotBrain.WARPS, 30)
	Session.roster[1].bot_traits = BotBrain.WARPS
	menu.page.panel.rebuild()
	await ticks(2)
	check(menu.page.panel.find_child("warp1", true, false) != null, "map: ...it shows once Warps is on")
	menu.page.bot_name(1)
	await ticks(2)
	menu.page.keys._box.text = "Rusty"
	menu.page.keys._done()
	await ticks(3)
	check(b.tag.text == "Rusty" and menu.page.keys == null, "map: ...its name too")
	var n_before := Session.roster.size()
	menu.page.bot_duplicate(1)
	await ticks(3)
	var twin: Dictionary = Session.roster[-1]
	check(Session.roster.size() == n_before + 1 and int(twin.bot_skill) == 8 and int(twin.bot_traits) == int(Session.roster[1].bot_traits)
		and str(twin.name) == "Rusty 2" and int(twin.color) != int(Session.roster[1].color),
		"map: Duplicate makes a copy of a bot, with a numbered name and a colour of its own (%s)" % str(twin.name))
	# its things there: the island's own inventory, and back
	menu.page.bot_things(1)
	await ticks(3)
	var inv := menu.page.things as MapMenus.Inventory
	check(inv != null and inv.slot == 1 and inv.driver == 0 and not menu.page.panel.visible, "map: its Inventory opens over the page")
	await _press(0, InputFrame.BACK)
	await ticks(3)
	check(menu.page.things == null and menu.page.panel.visible and map_node._menu == menu, "map: ...and Back is the page again")
	menu.page.bot_remove()
	await ticks(3)
	menu.page.panel.show_bot(0 if BotBrain.is_bot(int(Session.roster[0].device)) else 1)
	await ticks(2)
	var on_page: bool = menu.page.panel.page >= 0
	await _press(0, InputFrame.PAUSE)
	await ticks(2)
	check(on_page and map_node._menu == menu and menu.page.panel.page < 0, "map: Esc on a bot's page goes back to the list")
	await _press(0, InputFrame.PAUSE)
	await ticks(2)
	check(map_node._menu == null and map_node._paused, "map: ...and from the list, to the pause menu")
	# a click: straight to the row, in one tick
	var at_row: int = map_node._pause_sel
	var down: Array[Vector3] = []
	for k in 3:
		down.append(Vector3(0, 1 if at_row < 4 else -1, 0))
	cur[0] = InputFrame.packed(down)[0]
	await ticks(1)
	check(InputFrame.packed(down).size() == 1 and absi(map_node._pause_sel - at_row) == 3, "map: a click three rows off gets there in one tick (%d -> %d)" % [at_row, map_node._pause_sel])
	await ticks(2)
	check(absi(map_node._pause_sel - at_row) == 3, "map: ...once, however long it's read")
	cur[0] = Vector3.ZERO
	await ticks(2)
	map_node._pause_run("Bots")
	await ticks(2)
	(map_node._menu as MapMenus.Bots).page.bot_close()
	await ticks(3)
	check(map_node._menu == null and not map_node._paused and not map_node.hud._panel.visible, "map: Close is out of every menu, back to the game")
	map_node.mini_run(0, "Bots")
	await ticks(2)
	var small: bool = map_node._menu is MapMenus.Bots
	await _press(0, InputFrame.BACK)
	await ticks(2)
	check(small and map_node._menu == null and not map_node._paused, "map: opened from the little menu, Back is back to the game")
	Session.roster[1] = keep_entry
	map_node._devices[1] = keep_device
	b.tag.text = Session.tag_of(1)
	b.bot_owners = 0
	b.bot_skill = 5
	b.bot_traits = BotBrain.DEFAULT_TRAITS
	b.bot_warp = BotBrain.WARP_DEFAULT
	await ticks(30)


## A brand-new save's first look at World 1: the opening cinematic, once.
func _opening_tests() -> void:
	var keep := [Session.stats.duplicate(true), Session.seen_maps.duplicate(true), Session.map_path]
	Session.stats.clear()
	Session.seen_maps.clear()
	Session.map_path = "res://maps/world_1.json"
	Session.skip_intros = false
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(10)
	var p0: MapPlayer = map_node.players[0]
	var at := p0.global_position
	check(map_node._opening_t > 0.0 and Session.seen_maps.has("opening") and map_node.hud.find_child("BossIntro", true, false) != null,
		"a fresh save opens World 1 with its cinematic (letterbox, the world's name)")
	cur[0] = Vector3(1, 0, InputFrame.RUN)
	await ticks(20)
	check(p0.global_position.distance_to(at) < 0.3, "...everyone held still while it plays")
	cur[0] = Vector3.ZERO
	await ticks(30)
	await _press(0, InputFrame.JUMP)
	check(map_node._opening_t == 0.0, "...and Jump skips it")
	cur[0] = Vector3(1, 0, 0)
	await ticks(20)
	cur[0] = Vector3.ZERO
	check(p0.global_position.distance_to(at) > 0.5, "...then you can walk")
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(5)
	check(map_node._opening_t == 0.0, "it plays once per save")
	var own := Session.stats
	var host: Variant = Session.host_stats
	var at_path := Session.map_path
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {}
	Session.stats = {}
	Session.host_stats = {"res://levels/w1_1.json": {"medals": 0, "rescued": 0, "best": 9.0}}
	var new_guest := ArrivalMovie.first_look()
	Session.stats = {"res://levels/w1_1.json": {"medals": 0, "rescued": 0, "best": 9.0}}
	Session.host_stats = {}
	check(not new_guest and ArrivalMovie.first_look(), "online, the host's save says whether it plays, whatever a guest's own has")
	Session.stats = own
	Session.host_stats = host
	Session.map_path = at_path
	Session.skip_intros = true
	Session.stats = keep[0]
	Session.seen_maps = keep[1]
	Session.map_path = keep[2]


## The open islands joined into one sea: World 1's bridge to World 2 is a crossing (a pipe of kind "bridge") that
## takes the group across to World 2's bridge back - not its pipe - and the rest of the sea lies on the horizon.
func _bridge_tests() -> void:
	var keep: String = Session.map_path
	Session.map_unlock_all = true
	Session.map_path = "res://maps/world_1.json"
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(5)
	var bridge: Dictionary = map_node.map.node("bridge_world_2")
	check(not bridge.is_empty() and str(bridge.get("kind", "")) == "bridge" and str(bridge.get("to", "")) == "res://maps/world_2.json",
		"World 1 has a bridge to World 2")
	var horizon: Node = map_node.get_node_or_null("Horizon")
	check(horizon != null and horizon.find_children("FarIsland*", "", true, false).size() >= 3
		and horizon.find_children("BridgeSpan*", "", true, false).size() == 1,
		"the other islands lie on the horizon, and a long bridge spans the sea to World 2 (%s)" % (str(horizon.get_children().map(func(n: Node) -> String: return n.name)) if horizon != null else "none"))
	var p0: MapPlayer = map_node.players[0]
	p0.global_position = map_node.map.cell_top(map_node.map.node_cell(bridge)) + Vector3(0, 1.0, 0)
	await ticks(10)
	map_node._activate(bridge, p0)
	await ticks(2)
	check(Session.map_path == "res://maps/world_2.json" and Session.map_arrive == "res://maps/world_1.json#bridge",
		"crossing it takes everyone to World 2 (%s, %s)" % [Session.map_path, Session.map_arrive])
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	await ticks(10)
	var end: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node("bridge_world_1")))
	var pipe: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node("back1")))
	var at: Vector3 = map_node.players[0].global_position
	check(Vector2(at.x - end.x, at.z - end.z).length() < 6.0 and Vector2(at.x - pipe.x, at.z - pipe.z).length() > 10.0,
		"...arriving at World 2's bridge back, not its pipe")
	# A level's door: up onto its doorstep, the door swings wide, a wave, in they go shrinking - then (not here) the level.
	var lv_node: Dictionary = map_node.map.node("2-1")
	var keep_all: bool = Session.map_unlock_all
	Session.map_unlock_all = true
	var walker: MapPlayer = map_node.players[0]
	var ent: Node3D = (map_node._node_vis.get("2-1", {}) as Dictionary).get("door")
	var door_mesh: Node3D = ent.get_node_or_null(^"Door") if ent != null else null
	check(door_mesh != null, "a level's entrance has a door of its own to swing")
	var lc: Vector3 = map_node.map.cell_top(map_node.map.node_cell(lv_node))
	walker.global_position = lc + Vector3(0, MapPlayer.FEET + 0.5, 0.8)
	await ticks(3)
	var pals: Array = map_node.players.slice(1)
	for q: MapPlayer in pals:
		q.global_position = walker.global_position + Vector3(2.0 + q.slot, 0.0, 2.5)
	map_node._activate(lv_node, walker)
	check(map_node._crowd.size() == pals.size(), "everyone near it comes along (%d)" % pals.size())
	check(not map_node._door.is_empty() and not map_node._leaving and walker.diving, "a level's door starts the way in, not the level")
	var door_poses := {}
	var widest := 0.0
	var smallest := 1.0
	for i in int((map_node.DOOR_SHUT + maxf(float(map_node._door.more) - 0.12, 0.0)) * 60.0):
		await ticks(1)
		door_poses[walker.dive_pose] = true
		if door_mesh != null:
			widest = maxf(widest, -door_mesh.rotation.y)
		smallest = minf(smallest, walker.dive_k.x)
	check(not map_node._leaving and widest > EntranceModels.WIDE * 0.95 and door_poses.has("run") and door_poses.has("dance_cheer")
		and smallest < 0.5 and walker.dive_gone and not walker.visible, "...it swings wide, they wave and shrink away in through it (%s, %.2f, %.2f)" % [door_poses.keys(), widest, smallest])
	check(pals.all(func(q: MapPlayer) -> bool: return q.dive_gone), "...and has hopped in after them by the time it shuts")
	for q: MapPlayer in pals:
		q.diving = false
		q.dive_pose = ""
		q.dive_gone = false
		q.dive_pets_t = -1.0
		q.dive_k = Vector2.ONE
	map_node._door = {}  # (stopped short of the level: the rest of this test stays out here)
	walker.diving = false
	walker.dive_pose = ""
	walker.dive_gone = false
	walker.dive_pets_t = -1.0
	walker.dive_k = Vector2.ONE
	EntranceModels.swing(ent, 0.0)
	Session.map_unlock_all = keep_all
	await ticks(3)
	# A stump: the dive first (run up, vault on, arms up, sucked down, pets after), then off - on its own ticks.
	var stump: Dictionary = map_node.map.node("back1")
	var p1: MapPlayer = map_node.players[0]
	var c: Vector3 = map_node.map.cell_top(map_node.map.node_cell(stump))
	p1.global_position = c + Vector3(1.6, MapPlayer.FEET, 0)
	await ticks(3)
	var p2: MapPlayer = map_node.players[1]
	MapStacking.attach(p2, p1, 0.0)  # (someone on their head: down it together)
	await ticks(3)
	map_node._activate(stump, p1)
	check(p1.diving and not map_node._dive.is_empty() and not map_node._leaving, "a stump starts the dive, not the trip")
	var top_seen := false
	var poses := {}
	for i in int((map_node.DIVE_TIME + float(map_node._dive.extra) + maxf(float(map_node._dive.more) - 0.1, 0.0)) * 60.0) - 6:
		await ticks(1)
		poses[p1.dive_pose] = true
		top_seen = top_seen or (p1.global_position.y > c.y + map_node.STUMP_RIM + MapPlayer.FEET - 0.05 and p1.dive_pose == "dance_cheer")
		if p1.visible and p1.global_position.y - MapPlayer.FEET + MapPlayer.DIVE_HEIGHT * p1.dive_k.y < c.y + map_node.STUMP_RIM - 0.01:
			poses["drawn inside"] = true
	check(not map_node._leaving and top_seen and poses.has("crouch") and poses.has("jump") and p1.dive_gone and not p1.visible
		and not poses.has("drawn inside") and p1.dive_pets_t > 0.0, "...they vault up on top, cheer, and go down it, not drawn once in (%s)" % [poses.keys()])
	check(p2.carrier == p1 and p2.dive_gone and not p2.visible, "...the one on their head down after them, still up there")
	await ticks(12)
	check(map_node._leaving and map_node._dive.is_empty(), "...then the trip")
	# Out the other end: shot out of World 1's stump back to World 2, one by one, and down on their spots.
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	var unseen: bool = map_node.players.all(func(q: MapPlayer) -> bool: return q.dive_gone and q.popping)
	await ticks(3)
	var started: bool = unseen and not map_node._pop.is_empty() and map_node.players.all(func(q: MapPlayer) -> bool: return not q.visible)
	var hidden_at_first: bool = started and map_node.players[0].dive_gone
	var flew := false
	for i in 240:
		if map_node._pop.is_empty():
			break
		await ticks(1)
		flew = flew or (map_node.players[0].visible and map_node.players[0].popping and map_node.players[0].dive_pose == "jump")
	var q0: MapPlayer = map_node.players[0]
	var way: Dictionary = map_node.map.node(map_node._nearest_node(q0.global_position))
	check(started and hidden_at_first and flew and map_node._pop.is_empty() and not q0.popping and q0.visible and q0.dive_pose == ""
		and str(way.get("type", "")) == "pipe", "...and out of the stump on the other side, shot out and landed (%s, %s, %s)" % [started, hidden_at_first, flew])
	check(map_node.players[1].carrier == q0 and map_node.players[1].visible and not map_node.players[1].popping, "...the two still stacked")
	var sizes: Array = []
	for line: Array in map_node.followers._lines.values():
		for sp: Node3D in line:
			sizes.append(snappedf(sp.scale.x, 0.01))
	check(sizes.all(func(x: float) -> bool: return is_equal_approx(x, MapFollowers.SIZE)), "...their pets out with them at full size (%s)" % [sizes])
	var stuck: Array = []
	for lp: MapPlayer in map_node.followers._lines:
		for sp: Node3D in map_node.followers._lines[lp]:
			var spot := sp.global_position
			var by := Vector2(spot.x - lp.dive_centre.x, spot.z - lp.dive_centre.z).length()
			if by < MapFollowers.STUMP_CLEAR * 0.75 or map_node.collide != null and not map_node.collide.clear_at(spot.x, spot.y + 0.05, spot.z, 0.6):
				stuck.append([snappedf(by, 0.1), spot.snappedf(0.1)])
	check(sizes.size() > 0 and stuck.is_empty(), "...and landed on open ground: not in the stump, a prop or the hill (%d pets, %s)" % [sizes.size(), stuck])
	# A pet's cage: Grab at it breaks it open - the pet is theirs, joins their line, and they cheer while it flies up.
	var cage := {}
	for th: Dictionary in map_node.things.things:
		if str(th.type) == "captive" and not th.on:
			cage = th
			break
	check(not cage.is_empty(), "World 2 has a pet's cage")
	var occ: OccluderInstance3D = map_node.find_child("GroundOccluder", true, false)
	var above := 0
	if occ != null:
		var mp: MapData = map_node.map
		for vtx: Vector3 in (occ.occluder as ArrayOccluder3D).vertices:
			for d: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
				var cc := Vector2i(int(vtx.x / MapData.CELL) + d.x, int(vtx.z / MapData.CELL) + d.y)
				if cc.x >= 0 and cc.y >= 0 and cc.x < mp.width and cc.y < mp.depth and vtx.y > mp.cell_top(cc).y - 0.2:
					above += 1
	check(occ != null and above == 0, "an island's ground occludes what's behind its hills, never poking out of the ground (%s, %d above)" % [occ != null, above])
	for pr: Dictionary in map_node.props.props:
		if pr.thing == cage and pr.pet_model != null and pr.model != null:
			var cm: Node3D = pr.model
			var pm: Node3D = pr.pet_model
			var ch: float = MapProps._bounds(cm).size.y * cm.global_basis.get_scale().y
			var ph: float = MapProps._bounds(pm).size.y * pm.global_basis.get_scale().y
			check(ph > ch * 0.25 and ph < ch * 0.7, "its pet fits inside it (pet %.2f tall, cage %.2f)" % [ph, ch])
	for th: Dictionary in map_node.things.things:
		if str(th.type) == "item_box" and th.node is Sprite3D and (th.node as Sprite3D).texture != null:
			var sp: Sprite3D = th.node
			var across: float = maxf(sp.texture.get_width(), sp.texture.get_height()) * sp.pixel_size
			check(across <= MapProps.ITEM_SIZE + 0.01, "an item box's far picture is its model's size (%.2f, %s, %s, %s)" % [across, th.get("shows", "-"), sp.texture.get_size(), sp.pixel_size])
			break
	if not cage.is_empty():
		var keep_owned: Variant = Session.owned_of(q0.slot).duplicate(true)
		var keep_parade: Variant = Session.parade.duplicate(true)
		var v := MapProps.captive_variant(cage.entity, map_node.map.cell_of(cage.at))
		var o: Dictionary = Session.owned_of(q0.slot).duplicate(true)
		o.pets = (o.get("pets", []) as Array).filter(func(x: Variant) -> bool: return int(x) != v)
		Session.set_owned(q0.slot, o)
		Session.parade[q0.slot] = []
		q0.global_position = (cage.at as Vector3) + Vector3(1.0, MapPlayer.FEET + 0.05, 0)
		await ticks(4)
		var was: Dictionary = {"on": cage.on}
		await _press(q0.slot, InputFrame.GRAB)
		check(not was.on and cage.on and Session.pets_of(q0.slot).has(v) and (Session.parade.get(q0.slot, []) as Array).has(v)
			and q0.cheer_t > 0.0,
			"Grab at a cage breaks it: the pet is theirs, follows them, and they cheer (%s, %s, %s, %s, %s)" % [cage.on, v, q0.slot, Session.parade, q0.cheer_t])
		check(map_node.players.all(func(q: MapPlayer) -> bool: return Session.pets_of(q.slot).has(v)), "...and everyone playing has met it (it's the only one)")
		await ticks(int(60 * (MapPlayer.CHEER_TIME + 0.7)))
		check(map_node.followers._lines.has(q0) and (map_node.followers._lines[q0] as Array).size() == 1,
			"...and it joins their line once it lands beside them")
		# On a steep slope their pets stand on the ground round them: not inside the hill, not hanging off it.
		var sp_map: MapData = map_node.map
		var sp_steep := Vector2i(-1, -1)
		for sz in range(4, sp_map.depth - 4):
			for sx in range(4, sp_map.width - 4):
				var sk := sp_map.corners(sx, sz)
				if sp_map.has_land(sx, sz) and maxf(maxf(sk[0], sk[1]), maxf(sk[2], sk[3])) - minf(minf(sk[0], sk[1]), minf(sk[2], sk[3])) >= 1.5 						and sp_map.ground_at(sx, sz) != "w":
					sp_steep = Vector2i(sx, sz)
					break
			if sp_steep.x >= 0:
				break
		if sp_steep.x >= 0:
			Session.parade[q0.slot] = [1, 2, 3, 4]
			map_node.followers.rebuild(q0)
			q0.global_position = sp_map.cell_top(sp_steep) + Vector3(0, MapPlayer.FEET + 0.05, 0)
			await ticks(150)
			var sp_off := []
			for sp: Node3D in map_node.followers._lines[q0]:
				var sp_at := sp.global_position
				var sp_c := sp_map.cell_of(sp_at)
				if sp_map.has_land(sp_c.x, sp_c.y) and absf(sp_at.y - sp_map.surface_y(sp_at)) > 0.25 and absf(sp_at.y - (q0.global_position.y - MapPlayer.FEET)) > 0.25:
					sp_off.append(snappedf(sp_at.y - sp_map.surface_y(sp_at), 0.01))
			check(sp_off.is_empty(), "pets on a slope stand on the ground round their leader (%s: %s)" % [sp_steep, sp_off])
			await _steep_walk(q0, sp_map)
			await _solid_slopes(q0, sp_map)
			_places_and_trails(q0)
		# A jump: the pets stay down (gravity brings any back, a jellyfish too), and no two pets overlap.
		var pc_walk := 0
		var pc_fly: int = PropModels.PETS.map(func(e: Array) -> String: return str(e[2])).find("jelly")
		Session.parade[q0.slot] = [pc_walk, pc_walk, pc_walk, pc_fly, pc_walk, pc_walk]
		map_node.followers.rebuild(q0)
		q0.global_position = map_node.map.cell_top(map_node.map.nearest_ground(map_node.map.cell_of(q0.global_position), {})) + Vector3(0, MapPlayer.FEET + 0.05, 0)
		await ticks(60)
		var pc_was_y: float = (map_node.followers._lines[q0][0] as Node3D).global_position.y
		q0.global_position += Vector3.UP * 2.5  # (up in the air, as at a jump's top)
		await get_tree().create_timer(0.15).timeout  # (real time: the pets ease up after their leader in seconds)
		var pc_up: Node3D = map_node.followers._lines[q0][0]
		var pc_rise: float = pc_up.global_position.y - pc_was_y
		check(pc_rise > 0.4, "their pets jump up after them, as in the levels (first pet %.2f up)" % pc_rise)
		await ticks(8)
		q0.global_position -= Vector3.UP * 2.5
		await ticks(120)
		var pc_line: Array = map_node.followers._lines[q0]
		var pc_close := 0
		var pc_off := []
		for pc_i in pc_line.size():
			var pc_a: Node3D = pc_line[pc_i]
			for pc_j in range(pc_i + 1, pc_line.size()):
				var pc_b: Node3D = pc_line[pc_j]
				if Vector2(pc_a.global_position.x - pc_b.global_position.x, pc_a.global_position.z - pc_b.global_position.z).length() < MapFollowers.PET_R * 1.6 \
						and absf(pc_a.global_position.y - pc_b.global_position.y) < MapFollowers.PET_R:
					pc_close += 1
			var pc_c: Vector2i = map_node.map.cell_of(pc_a.global_position)
			if map_node.map.has_land(pc_c.x, pc_c.y):
				var pc_h: float = pc_a.global_position.y - map_node.followers._ground_y(pc_a.global_position)  # (the ground, or a pad on it)
				if absf(pc_h) > 0.05:
					pc_off.append("%.2f" % pc_h)
		check(pc_close == 0, "after a jump no two pets clump together (%d pairs overlap)" % pc_close)
		check(pc_off.is_empty(), "every pet lands back on the ground, winged and sea pets too %s" % [pc_off])
		# Turning round on the spot: like the levels' trail, the pets stay put (no hopping round to the other side).
		var pc_was := []
		for pc_s: Node3D in pc_line:
			pc_was.append(pc_s.global_position)
		q0.face_dir = -q0.face_dir if q0.face_dir.length_squared() > 0.01 else Vector3(0, 0, -1)
		await ticks(60)
		var pc_moved := 0.0
		for pc_i in pc_line.size():
			var pc_now: Vector3 = (pc_line[pc_i] as Node3D).global_position
			pc_moved = maxf(pc_moved, Vector2(pc_now.x - pc_was[pc_i].x, pc_now.z - pc_was[pc_i].z).length())  # (flat: one afloat bobs)
		check(pc_moved < 0.05, "turning round on the spot leaves the pets where they are (moved %.2f)" % pc_moved)
		await _pet_grab_tests(q0)
		await _pet_rock_tests(q0)
		# The shop stall, the crystal heart and the rainbow clock.
		var rb_stall := Node3D.new()
		MapBuilder.shop_stall(rb_stall, "meadow")
		var rb_roof := rb_stall.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).material_override is ShaderMaterial)
		check(rb_stall.get_child_count() > 60 and rb_roof.size() == 1, "a shop is a sprout's stall, its roof the ? box's eye in the rainbow (%d pieces)" % rb_stall.get_child_count())
		var rb_top: Array = rb_roof[0].get_children() if rb_roof.size() == 1 else []
		check(rb_top.size() == 1 and (rb_top[0] as MeshInstance3D).mesh is QuadMesh
			and (rb_roof[0] as MeshInstance3D).material_override != (rb_top[0] as MeshInstance3D).material_override,
			"its roof: solid glowing rims, the eye plate drawn large on top")
		rb_stall.free()
		var rb_looks := []
		for rb_seed: int in [101, 202, 303]:
			var rb_s := Node3D.new()
			MapBuilder.shop_stall(rb_s, "meadow", rb_seed)
			rb_looks.append(str(rb_s.get_children().filter(func(n: Node) -> bool: return n is Sprite3D)
				.map(func(n: Node) -> String: return str((n as Sprite3D).texture.get_rid()) if (n as Sprite3D).texture != null else "")))
			rb_s.free()
		check(rb_looks[0] != rb_looks[1] or rb_looks[1] != rb_looks[2], "each shop has its own keeper and its own wares on its shelves")
		check(MapProps.power_key("triple_jump") == "gear_triple" and BossModel.has_model("gear_triple"),
			"the triple jump has a 3D model of its own (its icon and pickup)")
		check(MapBuilder._quarter(Vector3(0, 0, 1), 1).is_equal_approx(Basis(Vector3.UP, PI * 0.5) * Vector3(0, 0, 1)),
			"a stall's solid boxes turn the way the stall does")
		# every shop on every island opens onto walkable land at its own level, never the sea
		var rb_bad := []
		var rb_count := 0
		for rb_file: String in DirAccess.get_files_at("res://maps"):
			if not rb_file.ends_with(".json"):
				continue
			var rb_m := MapData.load_file("res://maps/" + rb_file)
			if rb_m == null:
				continue
			for rb_n: Dictionary in rb_m.nodes:
				if str(rb_n.get("kind", "")) != "shop":
					continue
				rb_count += 1
				var rb_c := rb_m.node_cell(rb_n)
				var rb_sk := MapBuilder.node_scale(rb_m, "house") * MapBuilder.STALL_SCALE
				var rb_q := MapBuilder.stall_facing(rb_m, rb_c, rb_sk)
				var rb_f := MapBuilder._quarter(Vector3(0, 0, 1), rb_q)
				var rb_at := (Vector2(rb_c) + Vector2(0.5, 0.5)) * MapData.CELL + Vector2(rb_f.x, rb_f.z) * rb_sk * 1.5
				var rb_cx := floori(rb_at.x / MapData.CELL)
				var rb_cz := floori(rb_at.y / MapData.CELL)
				if not rb_m.has_land(rb_cx, rb_cz) or absf(rb_m.level_at(rb_cx, rb_cz) - rb_m.level_at(rb_c.x, rb_c.y)) > 1.5:
					rb_bad.append("%s %s" % [rb_file, rb_c])
		check(rb_bad.is_empty(), "every shop's front faces land you can walk up on (%d shops; off: %s)" % [rb_count, rb_bad])
		var rb_used := Rainbow.box_material(MapBuilder.block_textures("")[1])
		Rainbow.set_box(rb_used, MapBuilder.block_textures(""), true)
		check(float(rb_used.get_shader_parameter(&"rainbow")) > 0.5, "an opened ? box keeps its rainbow rim")
		var rb_heart := Rainbow.heart()
		var rb_parts := rb_heart.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).mesh.get_faces().size() > 100)
		check(rb_parts.size() == 2, "a 1-UP is a crystal heart in a rainbow rim (%d parts)" % rb_parts.size())
		rb_heart.free()
		var rb_hearts: Array = map_node.find_children("CrystalHeart", "Node3D", true, false)
		var rb_entities: int = map_node.map.entities.filter(func(e: Dictionary) -> bool: return str(e.get("type", "")) == "heart").size()
		check(rb_entities == 0 or rb_hearts.size() > 0, "the island's 1-UPs are crystal hearts (%d of %d)" % [rb_hearts.size(), rb_entities])
		var rb_stalls: Array = map_node.find_children("ShopStall", "Node3D", true, false)
		var rb_shops: int = map_node.map.nodes.filter(func(n: Dictionary) -> bool: return str(n.get("kind", "")) == "shop").size()
		check(rb_shops == 0 or rb_stalls.size() == rb_shops, "every shop on the island is a stall (%d of %d)" % [rb_stalls.size(), rb_shops])
		Session.set_owned(q0.slot, keep_owned)
		Session.parade = keep_parade
		map_node.followers.rebuild(q0)
	Session.map_unlock_all = false
	Session.map_path = keep


## The sea, and the World Editor's maps: two islands, an islet nobody can leave and a
## hill by B, for the fast travels in _water_tests.
const WATER_MAP := {"format": 1, "name": "Water Test", "theme": "meadow", "size": [20, 7],
	"height": ["00000000000000000000", "00000000000000000000", "00000000000000000000", "00000000000000004000",
		"00000000000000000000", "00000000000000000000", "00000000000000000000"],
	"ground": ["....................", ".gggggg.....gggggg..", ".gggggg.....gggggg..", ".gggggg..g..gggggg..",
		".gggggg.....gggggg..", ".gggggg.....gggggg..", "...................."],
	"nodes": [{"id": "start", "type": "start", "cell": [3, 3]},
		{"id": "B", "type": "level", "cell": [14, 3], "level": "res://tests/levels/classic_1.json"}],
	"paths": [["start", "B"]], "props": []}
## A strip of land with a bumper on its west shore.
const SHORE_MAP := {"format": 1, "name": "Shore Test", "theme": "meadow", "size": [10, 5],
	"height": ["0000000000", "0000000000", "0000000000", "0000000000", "0000000000"],
	"ground": ["..........", ".gggggggg.", ".gggggggg.", ".gggggggg.", ".........."],
	"nodes": [{"id": "start", "type": "start", "cell": [6, 2]}], "paths": [], "props": [],
	"entities": [{"type": "bumper", "cell": [1, 2]}]}


func _load_water_map(d: Dictionary, count: int) -> void:
	Session.roster.clear()
	for i in count:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.world_edit = {"map": d, "path": "user://water_test.json"}
	Session.map_path = "user://water_test.json"
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	map_node = get_tree().current_scene
	map_node.input_provider = _provider
	cur.clear()


## Slots not standing on land for all of `watch` ticks, after `settle` ticks to land in.
func _not_standing(settle := 150, watch := 60) -> Array:
	await ticks(settle)
	var out := []
	for i in watch:
		await ticks(1)
		for p: MapPlayer in map_node.players:
			var c: Vector2i = map_node.map.cell_of(p.global_position)
			if not out.has(p.slot) and (not p.grounded() or not map_node.map.has_ground(c.x, c.y)):
				out.append(p.slot)
	return out


## Slots that touch the water in the next `n` ticks.
func _dunked(n: int) -> Array:
	var out := []
	for i in n:
		await ticks(1)
		for p: MapPlayer in map_node.players:
			if p.global_position.y < -0.2 and not out.has(p.slot):
				out.append(p.slot)
	return out


## P1 fast travels to the next node, the others standing wherever would land them on `cells`.
func _spread_and_travel(cells: Array) -> void:
	var p0: MapPlayer = map_node.players[0]
	map_node._fast_travel(p0, 1)
	var arrive: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node._beam_target))
	for i in cells.size():
		var q: MapPlayer = map_node.players[i + 1]
		q.global_position = p0.global_position + map_node.map.cell_top(cells[i]) - arrive


## Every open island's spawn platform: a full 24 land on it standing, none caught on its posts, and each walks
## straight off it (the old layout lined players up over the front post, where some stuck fast).
func _dais_tests() -> void:
	print("== spawn platforms")
	var keep := [Session.map_path, Session.roster.duplicate(true), Session.map_arrive, Session.map_return]
	Session.roster.clear()
	for i in 24:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	for w in Session.WORLDS:
		var path := Session.map_for_level(Session.LEVELS.find(w.levels[0]))
		Session.map_path = path
		Session.map_arrive = ""
		Session.map_return = {}
		get_tree().change_scene_to_file("res://scenes/map.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		map_node = get_tree().current_scene
		map_node.input_provider = _provider
		cur.clear()
		if not map_node.map.has_relief():
			continue
		map_node._opening_t = 0.0
		var lost := await _not_standing(60, 20)
		var mid: Vector3 = map_node.map.cell_top(map_node.map.node_cell(map_node.map.node("start")))
		var posts := []  # (the posts' columns: their shapes on the solids within the platform)
		for cs: CollisionShape3D in map_node.find_children("*", "CollisionShape3D", true, false):
			var cyl := cs.shape as CylinderShape3D
			var at := cs.global_position
			if cyl != null and cyl.radius < 0.6 and Vector2(at.x - mid.x, at.z - mid.z).length() < MapBuilder.SPAWN_R + 0.2:
				posts.append([at, cyl.radius])
		var stuck := []
		for p: MapPlayer in map_node.players:
			var d := Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z)
			if d.length() > MapBuilder.SPAWN_R - 0.4:
				lost.append(p.slot)
			for q: Array in posts:
				var c: Vector3 = q[0]
				if maxf(absf(p.global_position.x - c.x), absf(p.global_position.z - c.z)) < float(q[1]) + 0.3:
					stuck.append(p.slot)
		check(posts.size() >= 4 and lost.is_empty() and stuck.is_empty(), "%s: 24 stand on the spawn platform, none caught on its %d posts (off it / not standing %s, on a post %s)" % [path.get_file(), posts.size(), str(lost), str(stuck)])
	Session.map_path = keep[0]
	Session.roster = keep[1]
	Session.map_arrive = keep[2]
	Session.map_return = keep[3]


## The 2D <-> 3D swap never leaves a moment with neither showing: the sprite's all in before the model starts
## dissolving (BossModel's shaders start at Styles.MODEL_FROM), and a beaten foe's own fade still carries through.
func _swap_fade_tests() -> void:
	var s := Sprite3D.new()
	var whole := true
	for i in 21:
		var k := i / 20.0
		Styles.fade_sprite(s, k)
		if k >= Styles.MODEL_FROM and k > 0.0 and k < 1.0 and s.modulate.a < 0.99:
			whole = false
	check(whole and Styles.SPRITE_IN <= Styles.MODEL_FROM + 0.1 and s.alpha_cut != SpriteBase3D.ALPHA_CUT_HASH,
		"the 2D/3D swap: the sprite's in whole by the time its model starts dissolving, and crisp again after")
	Styles.fade_sprite(s, 0.7, 0.5)
	check(is_equal_approx(s.modulate.a, 0.5), "...and a beaten foe fading out keeps its own fade through the swap")
	s.free()
	var keep := Styles.swap_eyes
	Styles.swap_eyes = PackedVector3Array([Vector3(0, 0, 0), Vector3(40, 0, 0)])
	check(is_equal_approx(Styles.swap_distance(null, Vector3(36, 0, 0)), 4.0),
		"...and it goes by the nearest player, not the camera hanging back behind them")
	Styles.swap_eyes = keep


func _water_tests() -> void:
	print("== water")
	var keep := [Session.map_path, Session.map_unlock_all, Session.roster.duplicate(true), Session.world_edit, Session.map_test]
	Session.map_test = true
	Session.map_unlock_all = true
	Session.map_return = {}
	Session.map_arrive = ""
	await _load_water_map(WATER_MAP, 8)
	check(await _not_standing(30, 10) == [], "the test map: everyone stands at the Start")
	var cells := [Vector2i(19, 3), Vector2i(30, 3), Vector2i(14, -5), Vector2i(14, 0),  # sea, past both map edges, off the beach
		Vector2i(9, 3), Vector2i(16, 3), Vector2i(15, 5)]  # the islet, up the hill, plain ground
	_spread_and_travel(cells)
	await ticks(14)
	var plain: MapPlayer = map_node.players[7]
	check(plain.global_position.is_equal_approx(map_node.map.cell_top(cells[6]) + Vector3(0, 1.2, 0)),
		"fast travel: someone headed for plain ground lands just where they always did")
	var wet: Array = await _dunked(120)
	check(wet.is_empty(), "fast travel: nobody spread out from P1 comes down in the water (%s)" % str(wet))
	var stuck: Array = await _not_standing()
	check(stuck.is_empty(), "fast travel: everyone stands on land after it, however spread out (%s)" % str(stuck))
	var from_b := MapCheck.walkable(map_node.map, map_node.map.node_cell(map_node.map.node("B")))
	var islet: MapPlayer = map_node.players[5]
	check(from_b.has(map_node.map.cell_of(islet.global_position)), "fast travel: nobody gets stranded on an islet they can't walk back from")
	check(map_node.players[6].global_position.y > map_node.map.cell_top(cells[5]).y,
		"fast travel: arriving at a hill means on top of it, not inside it")
	check(map_node.state_values().size() > 0, "fast travel: state still hashes")

	var p: MapPlayer = map_node.players[1]
	p.last_safe = map_node.map.cell_top(Vector2i(19, 3)) + Vector3(0, 0.5, 0)  # (like a platform that has since moved on)
	p.global_position = p.last_safe + Vector3(0, -2.5, 0)
	p.velocity = Vector3.ZERO
	stuck = await _not_standing()
	check(stuck.is_empty(), "water: a last safe spot out over the sea can't bring you back to the sea (%s)" % str(stuck))
	for i in 2:  # (missing the same jump twice is fine: you only get sent home if you never landed)
		var ledge: Vector3 = p.global_position
		p.global_position = map_node.map.cell_top(Vector2i(19, 3)) + Vector3(0, -1.0, 0)
		p.velocity = Vector3.ZERO
		await ticks(90)
		check(p.grounded() and Vector2(p.global_position.x - ledge.x, p.global_position.z - ledge.z).length() < 0.1,
			"water: falling in puts you back where you last stood (time %d)" % (i + 1))

	var shore := SHORE_MAP.duplicate(true)
	await _load_water_map(shore, 2)
	await ticks(10)
	check(map_node._interactives.size() == 1, "the shore map has its bumper")
	p = map_node.players[1]
	p.global_position = Vector3(2.35, 0.6, 5.0)  # (just west of it: it fires you out to sea)
	p.last_safe = p.global_position
	stuck = await _not_standing(420, 60)
	check(stuck.is_empty(), "water: a spot that only ever throws you back in gets given up on (%s)" % str(stuck))

	shore = SHORE_MAP.duplicate(true)
	shore.entities = []
	shore.nodes[0].cell = [5, 4]  # (everyone would come down in the sea, south of it)
	await _load_water_map(shore, 12)
	var dunked: Array = await _dunked(90)
	stuck = await _not_standing(60)
	check(dunked.is_empty() and stuck.is_empty(), "custom map: a Start left in the water still puts everyone on land (%s, %s)" % [str(dunked), str(stuck)])

	shore = SHORE_MAP.duplicate(true)
	shore.entities = []
	shore.ground = ["..........", "..........", "..........", "..........", ".........."]
	await _load_water_map(shore, 3)
	stuck = await _not_standing()
	check(stuck.is_empty(), "custom map: even a map of nothing but water gives you something to stand on (%s)" % str(stuck))

	await _load_water_map(WATER_MAP, 2)
	await ticks(30)
	var lead: MapPlayer = map_node.players[0]
	var bot: MapPlayer = map_node.players[1]
	map_node._devices[1] = BotBrain.DEVICE
	lead.global_position = map_node.map.cell_top(Vector2i(2, 5)) + Vector3(0, 0.6, 0.95)  # (the south shore)
	bot.global_position = map_node.map.cell_top(Vector2i(16, 2)) + Vector3(0, 1.0, 0)
	bot.last_safe = bot.global_position
	bot.bot_traits = BotBrain.WARPS
	bot.bot_warp = 5
	var wet_bot: Array = await _dunked(60)
	check(not wet_bot.has(1), "bots: warping to someone on the shore doesn't land them in the sea (%s)" % str(wet_bot))

	var wrong: Array = []
	for file: String in DirAccess.get_files_at("res://maps"):
		var shipped := MapData.load_file("res://maps/" + file)
		if shipped == null:
			continue
		for n: Dictionary in shipped.nodes:
			var land := shipped.node_cell(n)
			var reach := MapCheck.walkable(shipped, land)
			for dz in range(-30, 31, 10):
				for dx in range(-40, 41, 10):
					var c := shipped.cell_of(shipped.safe_spot(shipped.cell_top(land) + Vector3(dx, 0, dz), 5, 1.2, reach))
					if not shipped.has_ground(c.x, c.y) or not reach.has(c):
						wrong.append("%s %s" % [file, str(n.id)])
	check(wrong.is_empty(), "every shipped map: every spread lands on ground reachable from the node (%s)" % str(wrong.slice(0, 3)))

	var edge := MapData.from_dict(MapData.blank())
	var at := edge.cell_top(Vector2i(4, 4)) + Vector3(0.3, 0, -0.4)
	check(edge.safe_spot(at, 2).is_equal_approx(at + Vector3(0, 1.2, 0)), "a spot over land stays exactly where it is")
	check(edge.safe_spot(Vector3(-50, 3, 7), 2) == edge.safe_spot(Vector3(-50, 3, 7), 2)
		and edge.cell_of(edge.safe_spot(Vector3(-50, 3, 7), 2)) == edge.nearest_ground(Vector2i(-25, 3)), "a spot off the map comes in to the nearest land")

	# Walking the rounded rise and the L of ramps: the feet stay on the ground drawn - never floating, never sunk.
	await _load_water_map(WEDGE_MAP, 1)
	await ticks(20)
	var wp: MapPlayer = map_node.players[0]
	var bad: Array = []
	for leg: Array in [[Vector2i(6, 4), Vector3(1, 0, 0)], [Vector2i(11, 7), Vector3(-1, 0, 0)], [Vector2i(1, 1), Vector3(1, 0, 1)],
			[Vector2i(4, 4), Vector3(-1, 0, -1)]]:
		wp.global_position = map_node.map.cell_top(leg[0]) + Vector3(0, MapPlayer.FEET + 0.05, 0)
		wp.velocity = Vector3.ZERO
		await ticks(10)
		cur[wp.slot] = leg[1]
		for i in 70:
			await ticks(1)
			# (the feet on the ground under the body's middle, where the figure stands - never sunk into it; over it
			# only where a step's edge under the footprint holds them up)
			var mid: float = wp.global_position.y - MapPlayer.FEET - map_node.map.surface_y(wp.global_position)
			var gap := _ground_gap(wp)
			if wp.grounded() and (mid < -0.06 or gap > 0.06) and bad.size() < 6:
				bad.append("%s %.2f %.2f" % [map_node.map.cell_of(wp.global_position), mid, gap])
		cur[wp.slot] = Vector3.ZERO
	check(bad.is_empty(), "walking a rounded rise and ramps: standing on the ground under the middle (%s)" % str(bad))

	Session.map_path = keep[0]
	Session.map_unlock_all = keep[1]
	Session.roster.assign(keep[2])
	Session.world_edit = keep[3]
	Session.map_test = keep[4]


## How far a player's feet are over the ground drawn under them (the highest of it under their footprint).
func _ground_gap(p: MapPlayer) -> float:
	var m: MapData = map_node.map
	var at := p.global_position
	var top := -INF
	for o: Vector2 in [Vector2.ZERO, Vector2(MapCollide.R, MapCollide.R), Vector2(-MapCollide.R, MapCollide.R),
			Vector2(MapCollide.R, -MapCollide.R), Vector2(-MapCollide.R, -MapCollide.R)]:
		var q := at + Vector3(o.x, 0, o.y)
		var c := m.cell_of(q)
		if m.has_ground(c.x, c.y):
			top = maxf(top, m.surface_y(q))
	return at.y - MapPlayer.FEET - top


## A 2-step rise (x 9+) linked up by one 1-step cell (8, 4), a 2-high block nothing links (5..6, 1..2), a 4-high
## pillar (5, 6), and an L of ramps: (2, 2) down to the south, (3, 1) and (3, 2) down to the east.
const WEDGE_MAP := {"format": 1, "name": "Wedge Test", "theme": "meadow", "size": [16, 10],
	"height": ["0000000000000000", "0111022002222220", "0111022002222220", "0000000002222220", "0000000012222220",
		"0000000002222220", "0000040002222220", "0000000002222220", "0000000002222220", "0000000000000000"],
	"ground": ["................", ".gggggggggggggg.", ".gggggggggggggg.", ".gggggggggggggg.", ".gggggggggggggg.",
		".gggggggggggggg.", ".gggggggggggggg.", ".gggggggggggggg.", ".gggggggggggggg.", "................"],
	"shape": ["................", "...r............", "..rr............", "................", "................",
		"................", "................", "................", "................", "................"],
	"nodes": [{"id": "start", "type": "start", "cell": [12, 4]}], "paths": [], "props": []}


## A long flat field with loose props on it (MapCarry).
const CARRY_MAP := {"format": 1, "name": "Carry Test", "theme": "meadow", "size": [40, 7],
	"height": ["0000000000000000000000000000000000000000", "0000000000000000000000000000000000000000",
		"0000000000000000000000000000000000000000", "0000000000000000000000000000000000000000",
		"0000000000000000000000000000000000000000", "0000000000000000000000000000000000000000",
		"0000000000000000000000000000000000000000"],
	"ground": ["........................................", ".gggggggggggggggggggggggggggggggggggggg.",
		".gggggggggggggggggggggggggggggggggggggg.", ".gggggggggggggggggggggggggggggggggggggg.",
		".gggggggggggggggggggggggggggggggggggggg.", ".gggggggggggggggggggggggggggggggggggggg.",
		"........................................"],
	"nodes": [{"id": "start", "type": "start", "cell": [2, 1]}], "paths": [],
	"props": [{"type": "rock", "cell": [4, 3]}, {"type": "flower", "cell": [4, 5]}, {"type": "grave", "cell": [2, 5]}]}


## Puts `p` beside item `i`, facing +x, and has them pick it up; true once it's held overhead.
func _lift(p: MapPlayer, i: int) -> bool:
	var it: Dictionary = map_node.carry.items[i]
	map_node.carry.drop_by(p)
	if it.state != MapCarry.State.REST:
		it.at = it.home
		it.state = MapCarry.State.REST
		it.vel = Vector3.ZERO
	p.global_position = (it.at as Vector3) + Vector3(-0.9, MapPlayer.FEET + 0.02, 0.0)
	p.velocity = Vector3.ZERO
	p.face_dir = Vector3.RIGHT
	await ticks(6)
	await _press(p.slot, InputFrame.GRAB)
	await ticks(roundi(MapCarry.LIFT_TIME * 60.0) + 4)
	p.face_dir = Vector3.RIGHT
	return it.state == MapCarry.State.HELD and p.held_item == i


## Throws what `p` holds; how far (flat) it lands from where it left, and the arc preview's own landing then.
func _throw_far(p: MapPlayer, i: int, run := false) -> Array:
	var it: Dictionary = map_node.carry.items[i]
	if run:  # (sprinting along before the throw)
		cur[p.slot] = Vector3(1, 0, InputFrame.RUN)
		await ticks(40)
	var arc: PackedVector3Array = map_node.throw_hints.trajectory_for(p)
	var from := MapCarry.head_spot(p)
	cur[p.slot] = Vector3(1 if run else 0, 0, InputFrame.GRAB | (InputFrame.RUN if run else 0))
	await ticks(1)
	cur[p.slot] = Vector3.ZERO
	var flew: bool = it.state == MapCarry.State.FLY
	for k in 300:
		await ticks(1)
		if it.state == MapCarry.State.REST:
			break
	var at: Vector3 = it.at
	var predicted: Vector3 = arc[arc.size() - 1] if arc.size() > 1 else Vector3.INF
	return [Vector2(at.x - from.x, at.z - from.z).length() if flew else 0.0, predicted, at]


## Mushrooms on the islands: alone or as a stack, you bounce off the cap where it's drawn.
func _mushroom_tests() -> void:
	print("== mushrooms bounce players and stacks")
	var m := CARRY_MAP.duplicate(true)
	m.props = [{"type": "mushroom", "cell": [12, 3]}]
	await _load_water_map(m, 2)
	await ticks(40)
	var a: MapPlayer = map_node.players[0]
	var b: MapPlayer = map_node.players[1]
	var it: Dictionary = map_node.carry.items[0]
	var small: Vector3 = it.size
	for grown: float in [1.0, 2.0]:  # (and as big as they grow on the open islands)
		it.size = small * grown
		map_node.carry._grid_dirty = true
		var at: Vector3 = it.at
		var cap := at.y + (MapBuilder.MUSH_B + MapBuilder.MUSH_H) * grown
		for stacked: bool in [false, true]:
			if stacked:
				MapStacking.attach(b, a, 0.0)
			else:
				b.global_position = Vector3(3.0, 1.0, 11.0)
			var rise := {}
			for held: bool in [false, true]:
				cur[0] = Vector3.ZERO
				await ticks(2)
				a.global_position = Vector3(at.x, cap + 2.0 + MapPlayer.FEET, at.z)
				a.velocity = Vector3.ZERO
				a.was_on_floor = false
				a.coyote_t = 0.0
				a.jumps_used = 9  # (no jump of their own on the way down: only the mushroom sends them up)
				var low := INF
				var up := 0.0
				for i in 80:
					if i == 6 and held:
						cur[0] = Vector3(0, 0, InputFrame.JUMP)
					await ticks(1)
					low = minf(low, a.global_position.y - MapPlayer.FEET)
					up = maxf(up, a.velocity.y)
					if up > 1.0:
						break
				rise[held] = up
				check(up > 5.0 and absf(low - cap) < 0.35 and (not stacked or (b.carrier == a and a.carried == b)),
					"%s bounces off a mushroom x%d%s, at its cap (up %.1f, feet %.2f under the top)"
					% ["a stack" if stacked else "a player", int(grown), " holding Jump" if held else "", up, cap - low])
			check(rise[true] > rise[false], "...higher holding Jump")
			cur[0] = Vector3.ZERO
			await ticks(2)
			if stacked:
				MapStacking.detach(b, Vector3.ZERO)
	it.size = small


func _carry_tests() -> void:
	print("== loose props: pick up, hold, throw")
	Session.map_test = true
	Session.map_unlock_all = true
	Session.map_return = {}
	Session.map_arrive = ""
	await _load_water_map(CARRY_MAP, 2)
	await ticks(40)
	var p: MapPlayer = map_node.players[0]
	map_node.players[1].global_position = Vector3(3.0, 1.0, 11.0)
	var c: MapCarry = map_node.carry
	var types := c.items.map(func(it: Dictionary) -> String: return it.type)
	check(c != null and types == ["rock", "flower"], "rocks and flowers are loose props; the grave is not (%s)" % str(types))
	var rock: Dictionary = c.items[0]
	# a resting rock is in the way
	p.global_position = (rock.at as Vector3) + Vector3(-2.0, MapPlayer.FEET + 0.02, 0.0)
	p.velocity = Vector3.ZERO
	await ticks(4)
	cur[0] = Vector3(1, 0, 0)
	await ticks(40)
	cur[0] = Vector3.ZERO
	var on_top: bool = p.global_position.y - MapPlayer.FEET > (rock.at as Vector3).y + (rock.size as Vector3).y - 0.05
	check(p.global_position.x < (rock.at as Vector3).x - 0.4 or on_top,
		"a resting rock is solid: it stops you or you step up onto it (x %.2f, rock %.2f)" % [p.global_position.x, rock.at.x])
	# picking it up: bent down first, still; then over your head
	p.global_position = (rock.at as Vector3) + Vector3(-0.9, MapPlayer.FEET + 0.02, 0.0)
	await ticks(6)
	await _press(0, InputFrame.GRAB)
	check(rock.state == MapCarry.State.LIFT and p.lift_t > 0.0 and p.held_item == 0, "Grab by a rock: you bend down for it")
	var x0 := p.global_position.x
	cur[0] = Vector3(1, 0, 0)
	await ticks(roundi(MapCarry.LIFT_TIME * 60.0) - 6)
	cur[0] = Vector3.ZERO
	check(absf(p.global_position.x - x0) < 0.05, "...standing still while you lift it")
	await ticks(10)
	check(rock.state == MapCarry.State.HELD and (rock.at as Vector3).distance_to(MapCarry.head_spot(p)) < 0.01,
		"...then it's held over your head")
	var walk0 := p.global_position.x
	cur[0] = Vector3(1, 0, 0)
	await ticks(30)
	cur[0] = Vector3.ZERO
	await ticks(1)
	check(p.global_position.x > walk0 + 0.5 and (rock.at as Vector3).distance_to(MapCarry.head_spot(p)) < 0.01,
		"...and it goes where you go")
	await ticks(20)
	# standing throws: the arc lands where it does, lighter flies further
	check(await _lift(p, 0), "lift the rock again")
	var rock_throw: Array = await _throw_far(p, 0)
	var miss := Vector2(rock_throw[1].x - rock_throw[2].x, rock_throw[1].z - rock_throw[2].z).length()
	check(rock_throw[0] > 3.0 and miss < 0.35, "a thrown rock lands where its arc said (%.2f far, %.2f off)" % [rock_throw[0], miss])
	await ticks(20)
	check(await _lift(p, 1), "lift a flower")
	var flower_throw: Array = await _throw_far(p, 1)
	check(flower_throw[0] > rock_throw[0] * 1.4, "a flower flies much further than a rock (%.1f vs %.1f)" % [flower_throw[0], rock_throw[0]])
	await ticks(20)
	# momentum: a sprinting throw goes much further than a standing one
	check(await _lift(p, 0), "lift the rock for a running throw")
	p.global_position.x = 6.0
	var run_throw: Array = await _throw_far(p, 0, true)
	var run_miss := Vector2(run_throw[1].x - run_throw[2].x, run_throw[1].z - run_throw[2].z).length()
	check(run_throw[0] > rock_throw[0] * 1.4, "a sprinting throw flies much further (%.1f vs %.1f standing)" % [run_throw[0], rock_throw[0]])
	check(run_miss < 0.5, "...and still lands on its arc (%.2f off)" % run_miss)
	# a thrown prop bonks a friend
	var q: MapPlayer = map_node.players[1]
	check(await _lift(p, 0), "lift the rock to hit a friend")
	var aim: PackedVector3Array = map_node.throw_hints.trajectory_for(p)
	q.global_position = aim[aim.size() - 1] + Vector3(-0.3, MapPlayer.FEET + 0.02, 0.0)
	q.velocity = Vector3.ZERO
	q.invuln = 0.0
	await _press(0, InputFrame.GRAB)
	var bonked := false
	for k in 60:
		await ticks(1)
		bonked = bonked or q.bonk_t > 0.0
	check(bonked, "a thrown rock bonks the friend it hits")
	await _aim_catch_tests(p, map_node.players[1])
	await _pet_throw_tests(p, map_node.players[1])
	# players thrown with momentum too
	p.held_item = -1
	var rider := map_node.players[1] as MapPlayer
	rider.bonk_t = 0.0
	p.velocity = Vector3(MapPlayer.RUN, 0.0, 0.0)
	p.face_dir = Vector3.RIGHT
	var still := MapStacking.THROW_SPEED
	var moving := MapStacking.throw_velocity(p, rider, [p, rider] as Array[MapPlayer])
	check(moving.x > still * 1.4, "throwing a friend on the run carries your speed (%.1f vs %.1f)" % [moving.x, still])
	p.velocity = Vector3.ZERO
	# the riding pose: hands low and forward on the reins, not up in the air
	var ends := RigModel.ends_of("ride_map", 0)
	var ok: bool = ends.size() >= 36
	for side in 2:
		var arm: Array = RigModel.ARMS[side]
		var sh: Vector3 = ends[int(arm[0]) * 2]
		var hand: Vector3 = ends[int(arm[2]) * 2]
		ok = ok and hand.y < sh.y - 2.0 and hand.x > sh.x + 4.0
	check(ok, "riding: both hands down in front on the reins")
	var held := RigModel.data()
	check(not held.is_empty(), "rig data loads")
	await _split_tests()


## A pet thrown as a prop: the arc shows, it locks on to an enemy ahead and knocks it down, and the other props
## keep their places in the list (MapPlayer.held_item).
func _pet_throw_tests(p: MapPlayer, q: MapPlayer) -> void:
	print("== pets: thrown at enemies")
	var c: MapCarry = map_node.carry
	var fol: MapFollowers = map_node.followers
	if (fol._lines.get(p, []) as Array).is_empty():
		check(false, "a pet line to throw from")
		return
	c.drop_by(p)
	p.held_item = -1
	q.global_position = Vector3(3.0, 1.0, 11.0)  # (well out of the way)
	var types_before: Array = c.items.map(func(it: Dictionary) -> String: return it.type)
	var rock_at: Vector3 = c.items[0].at
	p.global_position = Vector3(8.0, MapPlayer.FEET + 0.02, 6.0)
	p.velocity = Vector3.ZERO
	p.face_dir = Vector3.RIGHT
	await ticks(10)
	cur[p.slot] = Vector3(0, 0, InputFrame.CROUCH)
	await ticks(10)
	cur[p.slot] = Vector3(0, 0, InputFrame.CROUCH | InputFrame.GRAB)
	await ticks(2)
	cur[p.slot] = Vector3.ZERO
	var it := c.held_by(p)
	check(not it.is_empty() and bool(it.get("pet", false)), "crouch and Grab: your pet's a prop in your arms")
	if it.is_empty():
		return
	var after: Array = c.items.map(func(x: Dictionary) -> String: return x.type).slice(0, types_before.size())
	check(after == types_before and p.held_item >= types_before.size() - (1 if types_before.has("pet") else 0)
		and (c.items[0].at as Vector3) == rock_at and c.items[0].state == MapCarry.State.REST,
		"...the other props keep their places (%s -> %s, held %d)" % [types_before, after, p.held_item])
	await ticks(roundi(MapCarry.LIFT_TIME * 60.0) + 6)
	p.face_dir = Vector3.RIGHT
	check(it.state == MapCarry.State.HELD, "...held, ready to throw")
	var arc: PackedVector3Array = map_node.throw_hints.trajectory_for(p)
	check(arc.size() > 2 and not c.preview(p).is_empty(), "holding a pet: the throw's arc shows (%d points)" % arc.size())
	var at := p.global_position + Vector3(5.0, 0.0, 1.5)
	at.y = map_node.map.height_at(map_node.map.cell_of(at).x, map_node.map.cell_of(at).y) * MapData.STEP
	var w := _foe("walker", at)
	w.speed = 0.0
	await ticks(2)
	var aim := c.aim_point(p)
	check(not aim.is_empty() and bool(aim.locked), "...and locks on to an enemy ahead")
	await _press(p.slot, InputFrame.GRAB)
	check(it.state == MapCarry.State.FLY, "Grab throws it")
	var downed := false
	for k in 90:
		await ticks(1)
		downed = downed or not w.alive or w.state == MapEnemies.State.DYING
		if downed and it.state == MapCarry.State.REST:
			break
	check(downed, "a pet thrown at an enemy knocks it down")
	for k in 120:
		await ticks(1)
		if it.state == MapCarry.State.REST:
			break
	await ticks(2)
	var s: MapFollowers.Sprout = null
	for x: MapFollowers.Sprout in fol._lines[p]:
		if x.item >= 0:
			s = x
	check(it.state == MapCarry.State.REST and s == null and fol.holding(p) == null, "...then it's back in the line")
	for f in map_node.enemies.foes:
		f.node.queue_free()
	map_node.enemies.foes.clear()


## Held props lock on (as a power-up's crosshair) and fly an arc onto the target; a hit knocks a player back
## the way it flew and dazes them; Grab just before it arrives catches it. Power-up shots lock on to players
## (and hurt them) with PvP on, not with it off.
func _aim_catch_tests(p: MapPlayer, q: MapPlayer) -> void:
	print("== props: lock on, knock back, catch")
	var c: MapCarry = map_node.carry
	var rock: Dictionary = c.items[0]
	for k in 90:  # (the friend's daze from the last test wears off)
		await ticks(1)
		if q.bonk_t <= 0.0:
			break
	check(await _lift(p, 0), "lift the rock to aim at a friend")
	q.global_position = p.global_position + Vector3(6.0, 0.0, 2.4)  # (well off to the side of where you face)
	q.velocity = Vector3.ZERO
	q.invuln = 0.0
	q.bonk_t = 0.0
	await ticks(2)
	var aim := c.aim_point(p)
	check(not aim.is_empty() and bool(aim.locked), "holding a prop: the crosshair locks on to a player ahead")
	var plain := MapStacking.THROW_SPEED * MapCarry.throw_k(float(rock.weight))
	var v := c.throw_velocity(p, rock)
	check(v.z > 0.5 and Vector2(v.x, v.z).normalized().dot(Vector2(6.0, 2.4).normalized()) > 0.95,
		"...and the throw turns toward them (%s, plain %.1f)" % [str(v), plain])
	var qx := q.global_position.x
	var qz := q.global_position.z
	await _press(0, InputFrame.GRAB)
	var hit := false
	var pushed := Vector3.ZERO
	for k in 90:
		await ticks(1)
		if q.bonk_t > 0.0 and not hit:
			hit = true
			pushed = q.velocity
	check(hit, "a locked-on throw hits the player it was aimed at")
	check(pushed.x > 0.5 and pushed.z > 0.0, "...knocking them back the way it flew (%s)" % str(pushed))
	await ticks(10)
	check(q.global_position.x > qx + 0.3 and q.global_position.z > qz, "...and they stumble away (%.2f, %.2f)" % [
		q.global_position.x - qx, q.global_position.z - qz])
	# a well-timed Grab catches it
	for k in 120:
		await ticks(1)
		if q.bonk_t <= 0.0 and rock.state == MapCarry.State.REST:
			break
	q.held_item = -1
	check(await _lift(p, 0), "lift the rock to throw to a friend who catches")
	q.global_position = p.global_position + Vector3(5.0, 0.0, 0.0)
	q.velocity = Vector3.ZERO
	q.invuln = 0.0
	q.bonk_t = 0.0
	q.grab_cd = 0.0
	await ticks(2)
	await _press(0, InputFrame.GRAB)
	var caught := false
	var pressed := false
	for k in 90:
		var mid: Vector3 = (rock.at as Vector3) + Vector3.UP * 0.3
		if not pressed and rock.state == MapCarry.State.FLY and Vector2(mid.x - q.global_position.x, mid.z - q.global_position.z).length() < 2.2:
			cur[1] = Vector3(0, 0, InputFrame.GRAB)
			pressed = true
		await ticks(1)
		cur[1] = Vector3.ZERO
		if rock.state == MapCarry.State.HELD and rock.holder == q:
			caught = true
			break
	check(pressed and caught and q.held_item == 0 and q.bonk_t <= 0.0, "Grab right as it reaches you: you catch it (not bonked)")
	await ticks(30)
	check(rock.state == MapCarry.State.HELD and (rock.at as Vector3).distance_to(MapCarry.head_spot(q)) < 0.01,
		"...and it's over your head, ready to throw back")
	c.drop_by(q)
	await ticks(60)
	# holding Grab calls for it: the throw locks on to them, and they've caught it
	q.global_position += Vector3(0.0, 0.0, 6.0)  # (away from the rock, or it's them you pick up)
	rock.at = rock.home
	check(await _lift(p, 0), "lift the rock to throw to a friend who's calling for it")
	q.global_position = p.global_position + Vector3(5.0, 0.0, 0.0)
	q.velocity = Vector3.ZERO
	q.invuln = 0.0
	q.bonk_t = 0.0
	q.grab_cd = 0.0
	cur[1] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(4)
	check(c.aim_point(p).get("player") == q, "holding Grab: a friend's throw locks on to you")
	await _press(0, InputFrame.GRAB)
	for k in 90:
		await ticks(1)
		if rock.state == MapCarry.State.HELD and rock.holder == q:
			break
	check(rock.holder == q and q.held_item == 0 and q.bonk_t <= 0.0, "...and you catch it, Grab held all along")
	cur[1] = Vector3.ZERO
	c.drop_by(q)
	await ticks(60)
	# a ground pound on someone or right beside them: shoved away and stunned with PvP on
	var pvp_was: Variant = Session.settings.get("pvp", false)
	var ground: Vector3 = (rock.home as Vector3) + Vector3(8.0, MapPlayer.FEET + 0.02, 0.0)
	for t: Array in [[true, 1.3, true], [true, 0.1, true], [false, 1.3, false], [true, 3.5, false]]:
		Session.settings["pvp"] = t[0]
		q.global_position = ground
		q.velocity = Vector3.ZERO
		q.invuln = 0.0
		q.bonk_t = 0.0
		p.global_position = ground + Vector3(-6.0, 0.0, 0.0)
		await ticks(20)
		var stood := q.global_position
		p.global_position = stood + Vector3(-float(t[1]), 3.0, 0.0)
		p.velocity = Vector3.ZERO
		await ticks(2)
		await _press(0, InputFrame.POUND)
		var stun := false
		for k in 60:
			await ticks(1)
			stun = stun or q.bonk_t > 0.0
		var gone := q.global_position.x - stood.x
		check(stun == bool(t[2]) and (gone > 0.8) == bool(t[2]) and not q.bubble and p.bonk_t <= 0.0,
			"PvP %s, a ground pound landing %.1f away: stunned %s, pushed %.2f" % ["on" if t[0] else "off", float(t[1]), stun, gone])
	Session.settings["pvp"] = pvp_was
	# power-up shots: players are targets with PvP on, not off
	var w: MapWeapons = map_node.weapons
	q.held_item = -1
	q.bonk_t = 0.0
	q.invuln = 0.0
	p.face_dir = Vector3.RIGHT
	q.global_position = p.global_position + Vector3(5.0, 0.0, 1.5)
	q.velocity = Vector3.ZERO
	var was_pvp: Variant = Session.settings.get("pvp", false)
	var powers := p.powers.duplicate()
	p.powers = ["blaster"]
	Session.settings["pvp"] = false
	var off := w.aim_point(p)
	check(not off.is_empty() and not bool(off.locked), "PvP off: a blaster doesn't lock on to a player")
	Session.settings["pvp"] = true
	var on := w.aim_point(p)
	check(not on.is_empty() and bool(on.locked) and (on.at as Vector3).distance_to(q.global_position) < 0.01,
		"PvP on: it locks on to them")
	var q_powers: Variant = Session.map_powers.get(q.slot, [])
	Session.map_powers[q.slot] = ["speed"]  # (the hit costs that, not a bubble)
	w.cooldown[p.slot] = 0.0
	w.fire(p)
	var hurt := false
	for k in 60:
		await ticks(1)
		p.powers = ["blaster"]
		if q.invuln > 0.0:
			hurt = true
			break
	check(hurt, "...and the locked shot hits and hurts them")
	Session.settings["pvp"] = was_pvp
	Session.map_powers[q.slot] = q_powers
	p.powers = powers
	q.invuln = 0.0
	q.bonk_t = 0.0


## A stand-in for the island in a five-way split: its parts, and the minimap in the middle.
class FiveWays extends Node:
	var players: Array = []
	var _devices := {}
	var _mini := self
	var hud: Node = null
	const PARTS := [Rect2(0, 0, 640, 540), Rect2(640, 0, 640, 540), Rect2(1280, 0, 640, 540), Rect2(0, 540, 960, 540), Rect2(960, 540, 960, 540)]
	func _init() -> void:
		for i in 5:
			players.append({slot = i})
			_devices[i] = i
	func is_local(_slot: int) -> bool: return true
	func view_rect(slot: int) -> Rect2: return PARTS[slot]
	func view_mates(slot: int) -> Array: return [players[slot]]
	func minimap_rect() -> Rect2: return Rect2(842, 422, 236, 236)
	func island_index() -> int: return 0


## Everyone's own menu stays in their part of a splitscreen, and the shop's words fit a small one.
func _five_ways_tests() -> void:
	var host := FiveWays.new()
	host.hud = map_node.hud
	var own := OwnMenus.new(host)
	for i in 5:
		own.menus[i] = {menu = null, view = null}
	for i in 5:
		var r := own.area_of(i)
		check((FiveWays.PARTS[i] as Rect2).encloses(r) and r.size.x > 300.0 and not r.grow(-1.0).intersects(host.minimap_rect()), "five ways: P%d's menus stay in their own part, clear of the minimap (%s)" % [i + 1, r])
	var keep := [Session.roster.duplicate(), Session.coins_of(2)]
	Session.roster.clear()
	for i in 5:
		Session.roster.append({slot = i, device = i, color = i, name = "Wwwwwwwwwwww", hat = -1})
	Session.wallets[2] = 99999
	var shop := MapMenus.Shop.new(host, 2)
	for part: Vector2 in [Vector2(640, 540), Vector2(480, 540), Vector2(384, 540)]:
		var panel := MenuPanel.new()
		panel.room = Vector2(part.x * 0.94, part.y - 2.0 * minf(part.y * 0.13, 130.0))
		panel.show_menu(shop.title(), shop.lines(), shop.selected(), 0, shop.icons(), shop.kept_rows())
		check(panel.size.x <= panel.room.x + 1.0 and panel.size.y <= panel.room.y + 1.0, "...and the shop fits a part %d wide (%s of %s, text at %.2f)" % [part.x, panel.size, panel.room, panel.k])
		panel.free()
	Session.roster = keep[0]
	Session.wallets[2] = keep[1]
	own.menus.clear()
	host.free()


## Splitscreen on one machine: always a window each, P1's on the left and P2's on the right, near or far apart,
## each turning only their own camera - and nobody changes side when anyone turns.
func _split_tests() -> void:
	print("== splitscreen")
	_five_ways_tests()
	var a: MapPlayer = map_node.players[0]
	var b: MapPlayer = map_node.players[1]
	for q: MapPlayer in [a, b]:
		q.held_item = -1
		q.bonk_t = 0.0
	a.global_position = Vector3(64.0, 1.2, 6.0)  # (P1 east, P2 west: P1 still gets the left part)
	b.global_position = Vector3(6.0, 1.2, 6.0)
	a.velocity = Vector3.ZERO
	b.velocity = Vector3.ZERO
	for i in 150:  # (the cameras glide over there and settle)
		await get_tree().process_frame
	var sp: MapSplit = map_node.split
	var on: bool = sp.active and sp.cells.size() == 2
	check(on, "two people: a window each")
	if not on:
		return
	check(sp.cells[0].position.x < sp.cells[1].position.x and (sp.groups[0][0] as MapPlayer) == a, "P1's window is on the left")
	check(map_node.get_viewport().disable_3d and sp._views.size() == 2, "...and the screen's own 3D isn't drawn under them")
	for i in 2:  # (straight ahead is the middle of the part, near and far)
		var c: Camera3D = sp.camera_of(i)
		var mid: Vector2 = sp.cells[i].get_center()
		var near_at: Vector2 = sp.on_screen(c.global_position - c.global_basis.z * 5.0)
		var far_at: Vector2 = sp.on_screen(c.global_position - c.global_basis.z * 200.0)
		check(near_at.distance_to(mid) < 3.0 and far_at.distance_to(mid) < 3.0,
			"...what P%d faces, near or far, is in the middle of their window (%s, %s of %s)" % [i + 1, near_at, far_at, mid])
	var ahead: Vector3 = map_node.camera.global_position - map_node.camera.global_basis.z * 30.0 + map_node.camera.global_basis * Vector3(1.0, 2.0, 0.0)
	check(map_node.camera.unproject_position(ahead).distance_to(sp.on_screen(ahead)) < 2.0, "...and the map's own camera shows things where P1's window does")
	# each view its own ears: a player's own sounds are as loud however far they are from the others
	for q: MapPlayer in [a, b]:
		var off: float = Sfx.heard_at(q.global_position).distance_to(map_node.ears.global_position)
		check(off < 16.0 and a.global_position.distance_to(b.global_position) > 40.0,
			"split, 58 apart: P%d's sounds are heard from close by (%.1f)" % [q.slot + 1, off])
	var vb: Transform3D = Sfx.ears[1]
	var side: Vector3 = map_node.ears.global_transform.affine_inverse() * Sfx.heard_at(vb.origin + vb.basis.x * 6.0)
	check(side.distance_to(Vector3(6.0, 0, 0)) < 0.01, "...and on the side they are in their own view")
	# a house each: side by side, only whoever went in stands still
	var own: OwnMenus = map_node._own
	own.open(MapMenus.house_game("slots", map_node, a.slot))
	own.open(Awards.new(map_node, b.slot))
	await ticks(3)
	var ra: Rect2 = own.area_of(a.slot)
	var rb: Rect2 = own.area_of(b.slot)
	check(own.is_open(a.slot) and own.is_open(b.slot) and not ra.intersects(rb) and ra.size.x > 300.0 and rb.size.x > 300.0 and ra.position.x < rb.position.x,
		"each in their own menu, in their own part of the screen (%s, %s)" % [ra, rb])
	own.close(b.slot)
	var b_at := b.global_position
	var a_at := a.global_position
	cur[a.slot] = Vector3(0, 1, 0)
	cur[b.slot] = Vector3(0, 1, 0)
	await ticks(15)
	cur[a.slot] = Vector3.ZERO
	cur[b.slot] = Vector3.ZERO
	check(b.global_position.distance_to(b_at) > 0.3 and Vector2(a.global_position.x - a_at.x, a.global_position.z - a_at.z).length() < 0.1,
		"...one in a house, the other walks on")
	own.close_all()
	b.global_position = b_at
	b.velocity = Vector3.ZERO
	await ticks(5)
	var yaw_b: float = map_node.yaw_of(b.slot)
	var cam0: float = map_node.cam_yaw
	map_node._turn(a.slot, 0.6)
	for i in 3:
		await get_tree().process_frame
	check(absf(wrapf(map_node.yaw_of(b.slot) - yaw_b, -PI, PI)) < 0.001 and absf(wrapf(map_node.cam_yaw - cam0 - 0.6, -PI, PI)) < 0.001,
		"P1 turning turns only P1's camera")
	var yaw_a: float = map_node.yaw_of(a.slot)
	map_node._turn(b.slot, -0.9)
	for i in 3:
		await get_tree().process_frame
	check(absf(wrapf(map_node.yaw_of(a.slot) - yaw_a, -PI, PI)) < 0.001 and absf(wrapf(map_node.yaw_of(b.slot) - yaw_b + 0.9, -PI, PI)) < 0.001,
		"P2 turning turns only P2's camera")
	check(sp.active and sp.cells[0].position.x < sp.cells[1].position.x and (sp.groups[0][0] as MapPlayer) == a, "...and nobody changes side")
	if map_node.game == null:  # each player's own compass on their card
		for i in 6:
			await get_tree().process_frame
		var cc: Dictionary = map_node._card_compass
		check(cc.has(a.slot) and cc.has(b.slot) and (cc[a.slot] as MapCompass).visible and (cc[b.slot] as MapCompass).visible,
			"split: each player has a small compass on their card")
		if cc.has(a.slot) and cc.has(b.slot):
			var ha: float = (cc[a.slot] as MapCompass).heading
			var hb: float = (cc[b.slot] as MapCompass).heading
			check(absf(wrapf(ha - hb, -180.0, 180.0)) > 5.0, "...each turned its own player's way (%.0f, %.0f)" % [ha, hb])
			var chip: Control = (map_node.hud as Hud)._chips_by_slot.get(a.slot)
			var c_at: Control = (cc[a.slot] as MapCompass).get_meta(&"cache") if (cc[a.slot] as MapCompass).has_meta(&"cache") else cc[a.slot]
			if chip != null:
				var r: Rect2 = chip.get_global_rect()
				check(absf(c_at.position.x + (cc[a.slot] as MapCompass).wide * 0.5 - r.get_center().x) < 2.0
					and (c_at.position.y + (cc[a.slot] as MapCompass).high + (cc[a.slot] as MapCompass).lane <= r.position.y + 0.5
					or c_at.position.y > r.end.y),
					"...sat on its card, centred (%s, card %s)" % [c_at.position, r])
		if cc.has(a.slot) and cc.has(b.slot):  # each one points at the other player, in their colour
			for pair: Array in [[a, b], [b, a]]:
				var c2: MapCompass = cc[pair[0].slot]
				var fr: Array = c2._friends.filter(func(q: Array) -> bool: return int(q[3]) == pair[1].slot)
				check(fr.size() == 1 and fr[0][2] == Session.look_color(pair[1].color) and not is_nan(c2._x_of(fr[0][0], true)),
					"P%d's compass tracks P%d" % [pair[0].slot + 1, pair[1].slot + 1])
	var p0: float = map_node.cam_pitch
	var view_b: Transform3D = sp.camera_of(1).global_transform
	map_node._tilt(a.slot, 0.2)
	for i in 3:
		await get_tree().process_frame
	check(absf(map_node.cam_pitch - p0 - 0.2) < 0.001 and sp.camera_of(1).global_transform.basis.is_equal_approx(view_b.basis),
		"P1 tilting up and down tilts only P1's camera")
	var view_a: Basis = map_node.camera.global_transform.basis
	map_node._tilt(b.slot, -0.15)
	for i in 3:
		await get_tree().process_frame
	check(absf(map_node.cam_pitch - p0 - 0.2) < 0.001 and map_node.camera.global_transform.basis.is_equal_approx(view_a)
		and not sp.camera_of(1).global_transform.basis.is_equal_approx(view_b.basis), "P2 tilting tilts only P2's camera")
	var vc: Camera3D = sp.camera_of(1)
	var to_b := b.global_position - vc.global_position
	check(vc != map_node.camera and Vector2(to_b.x, to_b.z).length() < 50.0, "P2's camera follows P2")
	# Each their own zoom: P1 zooming never moves P2's view, and no zoom of one hides the other.
	var zooms := [Session.settings.get("cam_zoom", 0.0), Session.settings.get("cam_zoom_by", {})]
	for i in 120:
		await get_tree().process_frame
	var still: Vector3 = sp.camera_of(1).global_position
	var far_a: float = map_node.camera.global_position.distance_to(a.global_position)
	Session.set_zoom(a.slot, -1.0)
	var wiggle := 0.0
	for i in 90:
		await get_tree().process_frame
		wiggle = maxf(wiggle, sp.camera_of(1).global_position.distance_to(still) if sp.active else INF)
	check(wiggle < 0.05 and map_node.camera.global_position.distance_to(a.global_position) > far_a * 2.0,
		"P1 zooming right out: only P1's view moves, P2's doesn't stir (%.3f)" % wiggle)
	b.global_position = a.global_position + Vector3(-1.0, 0, 0)
	for i in 90:
		await get_tree().process_frame
	check(sp.active and sp.groups.size() == 2
		and sp.camera_of(1).global_position.distance_to(b.global_position) < map_node.camera.global_position.distance_to(b.global_position) * 0.6,
		"side by side with P1 zoomed right out: still a view each, P2's close up on P2")
	Session.set_zoom(a.slot, 0.0)
	Session.set_zoom(b.slot, 0.0)
	map_node._turn(b.slot, wrapf(map_node.cam_yaw - map_node.yaw_of(b.slot), -PI, PI))
	for i in 90:
		await get_tree().process_frame
	# Nothing merges: side by side, in a bubble, out of it - the same windows, the same pictures, never made anew.
	var was_cells: Array = sp.cells.duplicate()
	var was_vp: Array = sp._views.map(func(v: Array) -> Array: return [v[0].get_instance_id(), v[0].size])
	var home := a.global_position
	var steady := true
	var lens := false
	for part: String in ["beside", "far", "bubble", "out"]:
		if part == "bubble":
			map_node.bubbles.enter(b)
		for i in 40:
			a.global_position = home
			b.global_position = home + (Vector3(1.0, 0, 0) if part == "beside" else Vector3(8.0 + i * 0.2, 1.0, 0))
			b.out = part == "out"
			await get_tree().process_frame
			steady = steady and sp.active and sp.cells == was_cells and Sfx.ears.size() == 2 \
				and sp._views.map(func(v: Array) -> Array: return [v[0].get_instance_id(), v[0].size]) == was_vp
			lens = lens or (map_node.lenses != null and map_node.lenses._lenses.has(b.slot))
	b.out = false
	check(steady, "beside each other, far off, in a bubble or out: the same two windows all along")
	check(not lens, "...and nobody with a window of their own needs a lens")
	map_node.bubbles.pop(b, a)
	b.invuln = 0.0
	b.global_position = home + Vector3(1.0, 0, 0)
	var alone: Array[MapPlayer] = [a]
	sp.update(alone, true, 0.016)
	check(not sp.active and not map_node.get_viewport().disable_3d and Sfx.ears.is_empty() and Sfx.heard_at(home) == home
		and map_node.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "one person left: the whole screen, one pair of ears")
	var crowd: Array[MapPlayer] = []
	for i in 10:
		var q := MapPlayer.new()
		q.slot = 9 - i
		crowd.append(q)
	var win: Array = MapSplit.windows(crowd)
	check(win.size() == 8 and win[0].map(func(q: MapPlayer) -> int: return q.slot) == [0, 8] and win[1].size() == 2 and win[7].size() == 1,
		"ten people: eight windows, the ninth and tenth sharing one")
	for q in crowd:
		q.free()
	await get_tree().process_frame
	Session.settings["cam_zoom"] = zooms[0]
	Session.settings["cam_zoom_by"] = zooms[1]


## A coin of `kind` ("coin", "green", "blue", with `extra`: its look, n, set) put into the map's coins at `at`.
func _map_coin(kind: String, at: Vector3, extra := {}) -> Dictionary:
	var sp := Sprite3D.new()
	var look := str(extra.get("look", {"green": CoinKinds.GREEN, "blue": CoinKinds.GHOST}.get(kind, "coin")))
	sp.texture = Art.icon(look)
	sp.set_meta(&"icon", look)
	sp.position = at
	map_node.add_child(sp)
	var c := {"node": sp, "key": "", "kind": kind, "look": look, "n": 1, "set": 1, "on": false}
	c.merge(extra, true)
	map_node._coins.append(c)
	return c


## Gold / silver / bronze looks, red coins worth five, a blue switch's coins and timer, ten green coins and their
## green crown, on the map.
func _coin_kinds_tests() -> void:
	print("== coin kinds on the map")
	var p0: MapPlayer = map_node.players[0]
	var keep_wallets: Dictionary = Session.wallets.duplicate(true)
	var keep_lives: Dictionary = Session.lives.duplicate(true)
	var keep_greens: Dictionary = Session.greens.duplicate(true)
	# the looks, by cell: deterministic, all three, now and then red
	var seen := {}
	var reds := 0
	for x in 40:
		for z in 40:
			var look := CoinKinds.ordinary(x, z)
			seen[look] = true
			reds += int(look == CoinKinds.RED)
	check(seen.has("coin") and seen.has("coin_silver") and seen.has("coin_bronze") and reds > 1600 / 30 and reds < 1600 / 9,
		"ordinary coins come gold, silver or bronze by their cell, about 1 in 15 red (%d of 1600 red)" % reds)
	var no_red := true
	for x in 40:
		no_red = no_red and CoinKinds.ordinary(x, 7, false) != CoinKinds.RED
	check(CoinKinds.ordinary(17, 23) == CoinKinds.ordinary(17, 23) and CoinKinds.cell_hash(3, 4) == CoinKinds.cell_hash(3, 4)
		and CoinKinds.cell_hash(3, 4) != CoinKinds.cell_hash(4, 3) and no_red,
		"...the same look for the same cell every time (and never red where red isn't allowed)")
	var built_looks := {}
	for c in map_node._coins:
		if str(c.get("kind", "")) == "coin":
			built_looks[str(c.get("look", ""))] = true
			check(str((c.node as Sprite3D).get_meta(&"icon", "")) == str(c.get("look", "")), "a map coin's picture is its look")
			break
	for c in map_node._coins:
		if str(c.get("kind", "")) == "coin":
			built_looks[str(c.get("look", ""))] = true
	check(built_looks.size() >= 2, "the island's coins come in more than one look (%s)" % str(built_looks.keys()))
	for look: String in ["coin_silver", "coin_bronze", "coin_red", "coin_blue", "coin_green", "coin_ghost", "medal_4"]:
		check(Art.has_sprite(look) and Art.icon(look) != null, "the %s sheet is drawn" % look)
	var holder := Sprite3D.new()
	holder.set_meta(&"icon", CoinKinds.RED)
	map_node.add_child(holder)
	MapBuilder.coin_model(holder, true)
	var model := holder.get_node_or_null("Coin3D")
	check(model != null and str(model.get_meta(&"look", "")) == CoinKinds.RED, "a red coin's 3D model is a red one")
	holder.set_meta(&"icon", CoinKinds.GHOST)
	MapBuilder.coin_model(holder, true)
	check(holder.layers != 0, "a blue coin's outline has no 3D model: it shows its dashed picture")
	holder.queue_free()

	# a red coin: five in the wallet
	var at := p0.global_position
	var red := _map_coin("coin", at, {"look": CoinKinds.RED})
	var w0 := Session.coins_of(0)
	map_node._blocks_and_coins(0.0)
	check(Session.coins_of(0) == w0 + CoinKinds.RED_VALUE and not map_node._coins.has(red), "a red coin is worth 5 (%d)" % (Session.coins_of(0) - w0))

	# blue coins: outlines nobody can take, until their switch; then all of them in time: a 1-UP
	var feet := p0.global_position - Vector3(0, MapPlayer.FEET, 0)
	var b1 := _map_coin("blue", at, {"set": 7})
	var b2 := _map_coin("blue", at + Vector3(0.2, 0, 0), {"set": 7})
	map_node._blocks_and_coins(0.0)
	check(map_node._coins.has(b1) and map_node._coins.has(b2), "blue coin outlines can't be taken before their switch")
	var sw := _thing("blue_switch", feet, {"set": 7, "time": 5})
	var lives0 := Session.lives_of(0)
	map_node.things.tick(1.0 / 60.0)
	check(bool(b1.on) and bool(b2.on) and float(sw.hold) > 0.0 and map_node.hud.blue_timer_text() != "",
		"stepping on a blue switch turns its set's coins real and starts the countdown (%s)" % map_node.hud.blue_timer_text())
	map_node._blocks_and_coins(0.0)
	check(not map_node._coins.has(b1) and not map_node._coins.has(b2) and Session.lives_of(0) == lives0 + 1 and bool(sw.on),
		"taking the whole set in time gives a 1-UP (lives %d -> %d) and the switch stays down" % [lives0, Session.lives_of(0)])
	map_node.things.remove(sw)
	# ...and when the time runs out, the ones left go back to outlines
	var far := at + Vector3(6, 0, 0)
	var b3 := _map_coin("blue", far, {"set": 8})
	var sw2 := _thing("blue_switch", feet, {"set": 8, "time": 1})
	map_node.things.tick(1.0 / 60.0)
	check(bool(b3.on), "a second set switches on")
	for i in 70:
		map_node.things.tick(1.0 / 60.0)
	check(not bool(b3.on) and float(sw2.hold) == 0.0 and map_node._coins.has(b3) and map_node.hud.blue_timer_text() == "",
		"time up: the blue coins left go back to outlines and the countdown goes")
	map_node.things.remove(sw2)
	(b3.node as Node).queue_free()
	map_node._coins.erase(b3)

	# ten green coins: counted and saved for this island; the tenth brings out the green crown
	var place: String = map_node.green_place()
	Session.greens.erase(place)
	var crowns0 := Session.crowns_total()
	map_node._greens_total = CoinKinds.GREEN_PER_PLACE
	map_node._greens_run = 0
	map_node._green_crown_out = false
	for n in range(1, CoinKinds.GREEN_PER_PLACE + 1):
		_map_coin("green", at, {"n": n})
		map_node._blocks_and_coins(0.0)
		if n == 9:
			check(Session.green_count(place) == 9 and map_node._coins.all(func(c: Dictionary) -> bool: return str(c.kind) != "green_crown"),
				"nine green coins: counted (and saved: %d), no crown yet" % Session.green_count(place))
	var crown: Array = map_node._coins.filter(func(c: Dictionary) -> bool: return str(c.kind) == "green_crown")
	check(Session.green_count(place) == 10 and crown.size() == 1 and (crown[0].node as Node3D).position.distance_to(at) < 0.5,
		"the tenth green coin brings out a green crown right where it was")
	check(map_node.green_found() == 10 and map_node.greens_needed() == 10, "the island counts its green coins (10 / 10)")
	map_node._blocks_and_coins(0.0)
	check(Session.has_green_crown(place) and Session.crowns_total() == crowns0 + 1,
		"taking the green crown adds it to the crowns (%d -> %d)" % [crowns0, Session.crowns_total()])
	p0.cheer_t = 0.0
	await ticks(1)
	Session.wallets = keep_wallets
	Session.lives = keep_lives
	Session.greens = keep_greens
	map_node._greens_total = 0
	map_node._green_crown_out = false
	_shipped_coin_tests()


## The shipped islands and 3D levels: ten green coins each (n 1..10 once each), on open land; World 1's island
## has a blue switch with its blue coins.
func _shipped_coin_tests() -> void:
	var paths: Array[String] = []
	for name: String in ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]:
		paths.append("res://maps/%s.json" % name)
	for f in DirAccess.get_files_at("res://levels"):
		if f.ends_with("_3d.json"):
			paths.append("res://levels/" + f)
	var bad: Array[String] = []
	for path in paths:
		var m: MapData = MapData.load_file(path) if path.begins_with("res://maps") else null
		var ents: Array = []
		if m != null:
			ents = m.entities
		else:
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if d is Dictionary:
				var sec: Variant = (d as Dictionary).get("sections", {}).get(str(d.get("start_section", "main")), {})
				ents = (sec as Dictionary).get("entities", []) if sec is Dictionary else []
				m = MapData.from_dict(sec, path) if sec is Dictionary else null
		var ns := {}
		for e: Variant in ents:
			if e is Dictionary and str(e.get("type", "")) == "green_coin":
				ns[int(e.get("n", 0))] = true
				var c := Vector2i(int(e.cell[0]), int(e.cell[1]))
				if m != null and not m.has_land(c.x, c.y):
					bad.append("%s n%d not on land" % [path.get_file(), int(e.get("n", 0))])
		if ns.size() != CoinKinds.GREEN_PER_PLACE or not range(1, 11).all(func(n: int) -> bool: return ns.has(n)):
			bad.append("%s has %d green coins" % [path.get_file(), ns.size()])
	check(bad.is_empty(), "every island and 3D level hides ten green coins, n 1..10, on land (%s)" % ", ".join(bad))
	var w1 := MapData.load_file("res://maps/world_1.json")
	var sets := {}
	var blues := 0
	for e: Variant in w1.entities:
		if e is Dictionary and str(e.get("type", "")) == "blue_switch":
			sets[int(e.get("set", 1))] = true
		if e is Dictionary and str(e.get("type", "")) == "blue_coin":
			blues += 1
	check(not sets.is_empty() and blues >= 4, "World 1's island has a blue switch and its blue coins (%d)" % blues)


func _done() -> void:
	print("\n%d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


## Models and Art apply at once on the map (no reload): figures and enemy models in and out, the ground and the
## billboards in the other style.
func _live_setting_tests() -> void:
	print("== live settings on the map")
	var was_models = Session.settings.get("models", "auto")
	var was_art = Session.settings.get("art_style", "ink")
	var was_persist: bool = Session.persist
	Session.persist = false
	var p0: MapPlayer = map_node.players[0]
	p0.use_rig(true)  # (headless never wants models: put them in by hand, then the setting takes them out)
	map_node.enemies.set_models(true)
	Session.set_setting("models", "pixel")
	await ticks(2)
	var any_model := false
	for f in map_node.enemies.foes:
		any_model = any_model or f.model != null
	check(p0.rig == null and p0.sprite.layers == 1 and not any_model, "Models to Pixel on the map: sprites at once, players and enemies")
	Session.set_setting("models", "3d")
	await ticks(2)
	check((p0.rig != null) == RigModel.wanted() and MapEnemies.models_on == RigModel.wanted(),
		"...and back to 3D at once, wherever models can be drawn (players and enemies follow RigModel.wanted)")
	var old_mat: StandardMaterial3D = MapBuilder.atlas_material()
	Session.set_setting("art_style", "pixel" if str(was_art) != "pixel" else "ink")
	await ticks(2)
	var fresh: StandardMaterial3D = MapBuilder.atlas_material()
	var stale := 0
	var swapped := 0
	var stack: Array[Node] = [map_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).material_override == old_mat:
			stale += 1
		if n is Sprite3D and n.has_meta(&"tile"):
			var t: Array = n.get_meta(&"tile")
			if (n as Sprite3D).texture == Art.tile_texture(str(t[0]), str(t[1])):
				swapped += 1
			else:
				stale += 1
		if n is AnimatedSprite3D and n.has_meta(&"sheet"):
			if (n as AnimatedSprite3D).sprite_frames == Art.frames(str(n.get_meta(&"sheet"))):
				swapped += 1
			else:
				stale += 1
	print("  (enemies: %d, fresh material: %s)" % [map_node.enemies.foes.size(), fresh != old_mat])
	check(fresh != old_mat and stale == 0 and swapped > 0,
		"Art on the map changes at once: the ground and every billboard in the other style (%d swapped, %d stale)" % [swapped, stale])
	Session.set_setting("art_style", was_art)
	Session.set_setting("models", was_models)
	Session.persist = was_persist
	await ticks(2)


## Every pet, mount, guide, the helper, the cage and signs as 3D models (PropModels): each builds, has a fair few
## parts and plays its animations.
func _prop_model_tests() -> void:
	print("== an island item box: the power-up it gives, as its model")
	var th := {"home": Vector3(10, 2, 30), "hold": 0.0}
	var seen := {}
	for i in MapThings.ITEM_POWERS.size():
		seen[MapThings.item_kind(th)] = true
		th.hold = float(th.hold) + 1.0
	check(seen.size() == MapThings.ITEM_POWERS.size(), "a box comes back as each power-up in turn (%d)" % seen.size())
	var sizes: Array = []
	for kind: String in MapThings.ITEM_POWERS:
		var key := MapProps.power_key(kind)
		if key == "" or not BossModel.has_model(key):
			sizes.append(kind + " (no model)")
			continue
		var m := BossModel.new(key)
		var b := MapProps._bounds(m)
		if maxf(b.size.x, maxf(b.size.y, b.size.z)) <= 0.01:
			sizes.append(kind + " (empty)")
		m.free()
	check(sizes.is_empty(), "every item box power-up has a 3D model %s" % str(sizes))
	print("== pet, mount and NPC 3D models")
	var bad: Array = []
	var keys: Array = []
	for v in Followers.VARIANTS:
		keys.append("pet_%d" % v)
	for k: String in PropModels.MODELS:
		keys.append(k)
	for k: String in keys:
		if not BossModel.has_model(k):
			bad.append(k + " (none)")
			continue
		var m := BossModel.new(k)
		add_child(m)
		for a in m.anims():
			m.play(str(a), 0.1)
		var least := 8 if k.begins_with("pet_") or k.begins_with("crown_") or k == "sign" else (5 if k in MapProps.PIECES else 14)  # (a level piece is simpler than a creature)
		if m.mesh_count() < least:
			bad.append("%s %d parts" % [k, m.mesh_count()])
		m.free()
	check(bad.is_empty(), "all %d pets, the mounts, guides, helper, cage and sign build as 3D models %s" % [Followers.VARIANTS, str(bad)])
	for kind: String in ["lizard", "yak", "bat", "horse", "turtle", "camel", "saucer"]:
		check(BossModel.has_model("mount_" + kind), "the %s mount has a 3D model" % kind)
	print("== the islands' seeds as 3D models")
	var seed_bad: Array = []
	for kind: String in Session.SEED_KINDS:
		var key := "seed_" + str(kind)
		if not BossModel.has_model(key):
			seed_bad.append(key + " (none)")
			continue
		var m := BossModel.new(key)
		add_child(m)
		for a in m.anims():
			m.play(str(a), 0.1)
		var b := MapProps._bounds(m)
		var tall := b.size.y * m.scale.y
		if m.mesh_count() < 10 or tall < 0.3 or tall > 1.0:
			seed_bad.append("%s %d parts, %.2f tall" % [key, m.mesh_count(), tall])
		for part: Dictionary in BossModel.def_of(key).get("parts", []):  # (no flat one-colour parts: each has its pattern)
			var big := float((part.size as Array)[0]) * float((part.size as Array)[1]) > 6.0
			if big and not part.has("pattern"):
				seed_bad.append("%s.%s plain" % [key, part.name])
		m.free()
		var h := SeedModels.holder(str(kind), 0.55)
		if h.get_child_count() != 1 or not (h.get_child(0) is BossModel):
			seed_bad.append(key + " (no holder)")
		h.free()
	check(seed_bad.is_empty(), "every island's seed (%d kinds) builds as its own 3D model, patterned all over %s" % [Session.SEED_KINDS.size(), str(seed_bad)])
	check(SeedModels.kind_for_theme("snow") == "pinecone" and SeedModels.kind_for_theme("meadow") == "acorn"
		and SeedModels.kind_for_theme("alien") == "spore", "each island's seed is its own world's kind")
	var seed_pr := {"type": "seed", "thing": {}}
	check(MapProps.wants_model(seed_pr) == Styles.models("items") and MapProps.model_key("seed", {}, "desert") == "seed_date",
		"a seed's model follows the Items 3D style, its billboard the fallback")
	# on the map: the guides, mounts... as models in place of their billboards, and back (the setting)
	var props: MapProps = map_node.props
	props.set_models(true)
	var all_in := not props.props.is_empty()
	for pr: Dictionary in props.props:  # (a mount follows the Pets & mounts style; the rest the 3D models switch)
		var want := MapProps.wants_model(pr)
		all_in = all_in and (pr.model != null) == want and ((pr.node as Sprite3D).layers == 0) == want
	props.present(0.1)
	var kinds := props.props.map(func(pr: Dictionary) -> String: return str(pr.key))
	check(all_in and kinds.has("guide_green") and kinds.has("mount_lizard"),
		"the map's guide and mount stand as 3D models, each its own kind and in its own style %s" % str(kinds))
	var views: Array = map_node.view_cameras()
	if not views.is_empty():  # (a model no view shows isn't posed, but its clock runs on)
		var eye: Camera3D = views[0][0]
		var ahead := -eye.global_transform.basis.z
		check(not MapSplit.unseen(views, eye.global_position + ahead * 10.0, 1.0) and MapSplit.unseen(views, eye.global_position - ahead * 20.0, 1.0)
			and not MapSplit.unseen([], eye.global_position - ahead * 20.0, 1.0), "what's in front of the camera is seen, what's well behind it isn't")
		var seen_m := BossModel.new("guide_green")
		var hid_m := BossModel.new("guide_green")
		map_node.add_child(seen_m)
		map_node.add_child(hid_m)
		hid_m.unseen = true
		for i in 20:
			seen_m.play("idle", 0.05)
			hid_m.play("idle", 0.05)
		hid_m.unseen = false
		seen_m.play("idle", 0.05)
		hid_m.play("idle", 0.05)
		var same := is_equal_approx(seen_m.anim_t, hid_m.anim_t)
		for i in seen_m._rest.size():
			same = same and (seen_m._rest.keys()[i] as Node3D).transform.is_equal_approx((hid_m._rest.keys()[i] as Node3D).transform)
		check(same, "...and a model back in view is posed just as one that was watched all along")
		seen_m.free()
		hid_m.free()
	props.set_models(false)
	var all_out := true
	for pr: Dictionary in props.props:
		all_out = all_out and pr.model == null and (pr.node as Sprite3D).layers == 1
	check(all_out, "...and back to their billboards with the setting")
	check(MapProps.mount_kind({"kind": ""}, "desert") == "camel" and MapProps.mount_kind({"kind": "bat"}, "desert") == "bat"
		and MapProps.captive_variant({"sprout": 70}, Vector2i(1, 1)) == 70 and MapProps.captive_variant({}, Vector2i(2, 1)) < Followers.CAGE_VARIANTS,
		"a mount is its world's kind unless it says, a caged sprout is its pick or one by where it is")
	var sp := MapFollowers.Sprout.new(Followers.HIDDEN_FROM)
	add_child(sp)
	sp.use_model(true)
	sp.follow(sp.global_position + Vector3(0.5, 0, 0), 0.1)
	check(sp.model != null and sp.sprite.layers == 0 and sp.model.anim == "hop", "a following sprout as its 3D model hops along with its billboard's frames")
	sp.use_model(false)
	check(sp.model == null and sp.sprite.layers == 1, "...and back to its billboard")
	sp.free()


## Waits for a popped power-up to land beside its block, then walks `p` onto it.
func _grab_popped(p: MapPlayer) -> void:
	await ticks(60)
	for c: Dictionary in map_node._coins:
		if str(c.get("kind", "")) == "powerup" and str(c.get("key", "x")) == "":
			p.global_position = (c.node as Node3D).position
			p.velocity = Vector3.ZERO
	await ticks(3)


## Riding a mount on the islands (MapMounts, MapPlayer.mount): GRAB on, its moves, a hit knocks you off and it
## runs off then wanders home, GRAB off.
## Slopes (MapData.corners): smooth hills round 1-2 step rises into slopes, cliffs stay, a ramp runs down to
## its lowest neighbour, a sharp cell stays a block, blocky maps stay blocky; the mesh and the things on it follow.
func _chest_model_tests() -> void:
	print("== 3D chests")
	var at: Vector3 = map_node.players[0].global_position + Vector3(0, -MapPlayer.FEET, 2)
	at.y = map_node.map.surface_y(at)
	for tier in ["wood", "iron", "gold", "crystal"]:
		check(BossModel.has_model("chest_" + tier), "a %s chest has a 3D model" % tier)
	var c: Dictionary = MapBuilder.chest(map_node, at, "gold", "test#chest3d", false, "meadow")
	MapBuilder.chest_model(c, true)
	check(c.model != null and (c.lid as Sprite3D).layers == 0 and (c.body as Sprite3D).layers == 0,
		"with models on, a chest is its 3D model (the sprites hidden)")
	var lid: Node3D = (c.model as BossModel)._pivots["lid"][0]
	var shut := lid.rotation.z
	for i in 40:
		(c.model as BossModel).play("open", 1.0 / 60.0)
	check(lid.rotation.z > shut + 1.2, "...whose lid swings open on its hinge (%.2f)" % lid.rotation.z)
	MapBuilder.chest_model(c, false)
	check(c.model == null and (c.lid as Sprite3D).layers == 1, "models off: back to the sprites")
	check(absf((c.node as Node3D).global_position.y - map_node.map.surface_y(at)) < 0.01, "...standing on the ground")
	(c.node as Node).queue_free()
	await ticks(2)


func _mount_anim_tests() -> void:
	print("== 3D mounts' moves and shiny coins")
	var miss: Array = []
	for kind: String in ["lizard", "yak", "bat", "horse", "turtle", "camel", "saucer"]:
		var have: Array = BossModel.def_of("mount_" + kind).get("anims", {}).keys()
		for want: String in ["idle", "walk", "run", "jump"]:
			if not have.has(want):
				miss.append("%s %s" % [kind, want])
	check(miss.is_empty(), "every 3D mount walks, gallops and jumps %s" % str(miss))
	check(BossModel.def_of("mount_turtle").anims.has("swim") and BossModel.def_of("mount_lizard").anims.has("flap"),
		"...the turtle swims, the lizard flutters")
	var sp := Sprite3D.new()
	map_node.add_child(sp)
	MapBuilder.coin_model(sp, true)
	check(sp.get_node_or_null("Coin3D") != null and sp.layers == 0, "a coin can be a shiny 3D coin (its sprite hidden)")
	MapBuilder.coin_model(sp, false)
	await ticks(1)
	check(sp.get_node_or_null("Coin3D") == null and sp.layers == 1, "...and back to its sprite")
	sp.queue_free()


## Where a fixed cell's (a node's pad, a ramp) smooth neighbours don't meet its corners on the edge they share:
## ["cell->neighbour corner gap"]. A neighbour more than SMOOTH_SPAN away (a cliff) or one that keeps its own
## corners (a ledge, another node) is left out.
func _seam_steps(m: MapData, fc: Vector2i) -> Array:
	var out: Array = []
	var k := m.corners(fc.x, fc.y)
	# the fixed cell's corners on each side, then the neighbour's facing them (NW 0, NE 1, SE 2, SW 3)
	var sides := {Vector2i(0, -1): [0, 1, 3, 2], Vector2i(1, 0): [1, 2, 0, 3], Vector2i(0, 1): [2, 3, 1, 0], Vector2i(-1, 0): [3, 0, 2, 1]}
	for dir: Vector2i in sides:
		var o: Vector2i = fc + dir
		if not m._rounds(o.x, o.y) or absi(m.height_at(o.x, o.y) - m.height_at(fc.x, fc.y)) > MapData.SMOOTH_SPAN:
			continue
		var e: Array = sides[dir]
		var nk := m.corners(o.x, o.y)
		var ga := absf(k[e[0]] - nk[e[2]])
		var gb := absf(k[e[1]] - nk[e[3]])
		if ga > 0.01 or gb > 0.01:
			out.append("%s->%s %.2f/%.2f" % [fc, o, ga, gb])
	return out


func _slope_tests() -> void:
	print("== slopes and hills")
	var m := MapData.from_dict(MapData.blank(8, 8, "meadow"))
	for z in range(1, 7):
		for x in range(4, 7):
			m.set_height(x, z, 1)   # a one-step rise...
	m.set_height(2, 3, 5)           # ...and a tall pillar
	m.refresh_shape()
	var k := m.corners(3, 3)
	check(m.smooth() and k[1] > 0.0 and k[1] < 1.0, "smooth hills: a one-step rise rounds into a slope (%.2f)" % k[1])
	var pk := m.corners(2, 3)
	check(pk[0] == 5.0 and pk[2] == 5.0, "...a tall cliff stays a cliff")
	var mid := m.cell_top(Vector2i(3, 3)).y
	check(mid > 0.0 and mid < MapData.STEP, "...and things stand on the slope (%.2f)" % mid)
	check(absf(m.surface_y(Vector3(4.0 * MapData.CELL, 0, 3.5 * MapData.CELL)) - m.corners(4, 3)[0] * MapData.STEP) < 0.01,
		"...so do enemies, along it")
	m.set_shape(2, 4, MapData.SHAPE_RAMP)
	m.set_height(2, 4, 3)
	var rk := m.corners(2, 4)
	check(rk.count(3.0) == 2 and rk.count(0.0) == 2, "a ramp runs down to its lowest neighbour, however far (%s)" % str(rk))
	m.set_shape(3, 3, MapData.SHAPE_SHARP)
	check(m.corners(3, 3) == PackedFloat32Array([0, 0, 0, 0]), "a sharp cell stays a flat-topped block")
	m.set_shape(3, 3, MapData.SHAPE_AUTO)
	m.set_smooth(false)
	check(m.corners(3, 3) == PackedFloat32Array([0, 0, 0, 0]) and not m.to_dict().has("smooth") == false, "a blocky map stays blocky")
	m.set_smooth(true)
	var again := MapData.from_dict(m.to_dict())
	check(again.shape_at(2, 4) == MapData.SHAPE_RAMP and again.smooth(), "ramps and the terrain setting save with the map")
	var t: Dictionary = MapBuilder.terrain(m)
	var mesh: Mesh = (t.mesh as MeshInstance3D).mesh
	var faces := mesh.get_faces()
	var sloped := 0
	for i in range(0, faces.size(), 3):
		var n := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).normalized()
		if absf(n.y) > 0.2 and absf(n.y) < 0.98:
			sloped += 1
	check(sloped > 0 and t.body != null, "the terrain is built with sloped faces, and you walk on them (%d)" % sloped)
	(t.mesh as Node).free()
	if t.body != null:
		(t.body as Node).free()
	check(map_node.map.smooth(), "the islands have smooth hills")
	# A node's pad and a ramp keep their own corners; the smooth ground round them meets them there (no V wedge).
	var w := MapData.from_dict(MapData.blank(9, 9, "meadow"))
	for z in range(1, 8):
		for x in range(1, 8):
			w.set_height(x, z, 1 if x >= 5 else 0)
	w.set_height(4, 4, 1)
	w.nodes.append({"id": "pad", "type": "level", "cell": [4, 4]})
	w.set_shape(4, 6, MapData.SHAPE_RAMP)
	w.set_height(4, 6, 1)
	w.refresh_shape()
	check(w.corners(4, 4) == PackedFloat32Array([1, 1, 1, 1]), "a node's pad stays flat beside smooth ground")
	check(w.corners(4, 6).count(1.0) == 2 and w.corners(4, 6).count(0.0) == 2, "...and a ramp keeps its slope (%s)" % str(w.corners(4, 6)))
	var steps: Array = []
	for fixed: Vector2i in [Vector2i(4, 4), Vector2i(4, 6)]:
		steps.append_array(_seam_steps(w, fixed))
	check(steps.is_empty(), "...the ground round them meets their corners (no wedge step) %s" % str(steps))
	steps = []
	var seen := 0
	for f: String in ["world_3.json", "wild_west.json", "dragon_roost.json", "world_1.json"]:
		var im := MapData.load_file("res://maps/" + f)
		im.refresh_shape()
		for n in im.nodes:
			for s: String in _seam_steps(im, im.node_cell(n)):
				steps.append("%s %s" % [f, s])
		seen += 1
	check(seen == 4 and steps.is_empty(), "...on the islands a node's neighbours meet its pad, no step on a shared corner %s" % str(steps.slice(0, 6)))
	# No V-shaped wedge steps anywhere: two cells sharing an edge meet at both ends of it or at neither.
	var wm := MapData.from_dict(WEDGE_MAP)
	wm.refresh_shape()
	check(int(WedgeCount.count(wm).total) == 0, "no wedge steps: a 2-step rise and an L of ramps (%s)" % str(WedgeCount.count(wm)))
	var rim := [wm.corners(9, 1), wm.corners(9, 4), wm.corners(9, 8), wm.corners(8, 4)]
	check(rim[0][0] < 2.0 and rim[0][3] < 2.0 and rim[1][0] < 2.0 and rim[2][3] < 2.0 and rim[1][0] == rim[3][1] and rim[1][3] == rim[3][2],
		"...a 2-step rise that a 1-step cell links up rounds along its whole length, to the sea at each end (%s)" % str(rim))
	var block: Array = [wm.corners(5, 1), wm.corners(6, 1), wm.corners(5, 2), wm.corners(6, 2)]
	check(block.all(func(k: PackedFloat32Array) -> bool: return k == PackedFloat32Array([2, 2, 2, 2])),
		"...one nothing links up stays a cliff all round (%s)" % str(block))
	check(wm.corners(5, 6) == PackedFloat32Array([4, 4, 4, 4]), "...and so does a taller rise")
	var ra := wm.corners(2, 2)
	var rb := wm.corners(3, 2)
	check(ra[2] == rb[3] and ra[1] == rb[0] and ra[0] - ra[3] == 1.0 and rb[0] - rb[1] == 1.0,
		"...two ramps meeting at an L agree on their shared corner, and each still runs a step down (%s %s)" % [ra, rb])
	var wedges: Array = []
	for f: String in DirAccess.get_files_at("res://maps"):
		var sm := MapData.load_file("res://maps/" + f) if f.ends_with(".json") else null
		if sm != null:
			sm.refresh_shape()
			var r: Dictionary = WedgeCount.count(sm)
			if int(r.total) > 0:
				wedges.append("%s %d" % [f, r.total])
	check(wedges.is_empty(), "every shipped island: no wedge steps in the ground (%s)" % str(wedges))
	var mc: MapCollide = map_node.collide
	var mm: MapData = map_node.map
	var off := 0
	for n in mm.nodes:
		var nc := mm.node_cell(n)
		for c: Vector2i in [nc, nc + Vector2i(1, 0), nc + Vector2i(-1, 0), nc + Vector2i(0, 1), nc + Vector2i(0, -1)]:
			if mc != null and mc._corners.has(c):
				var ck: PackedFloat32Array = mc._corners[c]
				var k2 := mm.corners(c.x, c.y)
				for i in 4:
					if absf(ck[i] - k2[i] * MapData.STEP) > 0.001:
						off += 1
	check(mc != null and off == 0, "...and the ground you stand on round the pads is the ground drawn (%d off)" % off)


## NSMBW bubbles on an island (MapBubbles): knocked out, you float in a bubble a friend pops; a tap of
## The full map (M): its islands' pictures made ahead a little a frame, so opening it doesn't freeze.
func _full_map_tests() -> void:
	print("== the full map")
	var here := str(map_node.map.path)
	MapScreen.refresh(here)
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var frames := 0
	while frames < 2000:
		var a := Time.get_ticks_usec()
		var done := MapScreen.warm(1500)
		worst = maxi(worst, Time.get_ticks_usec() - a)
		frames += 1
		if done:
			break
	check(frames < 2000, "the islands' pictures are all made ahead (%d frames, %d ms)" % [frames, (Time.get_ticks_usec() - t0) / 1000])
	# (a wall-clock budget: with other suites running beside it (run_tests.py's lanes) the machine is shared, so more room)
	var budget := 25000 if OS.get_environment("STACKERZ_TEST_LANE") == "" else 60000
	check(worst < budget, "...a little a frame: the longest slice %.1f ms" % (worst / 1000.0))
	var all_made := true
	for p: String in MapScreen.LAYOUT:
		if MapScreen._maps.get(p) != null and MapScreen._textures.get(p) == null:
			all_made = false
	check(all_made, "...every island has its picture")
	var old: Variant = MapScreen._textures.get(here)
	MapScreen.refresh(here)
	check(MapScreen._textures.get(here) == old and old != null, "an island played again keeps its old picture till its new one's made")
	var ms := MapScreen.new(map_node)
	ms.name = "MapScreen"
	t0 = Time.get_ticks_usec()
	map_node.add_child(ms)
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(open_ms < 400.0, "opening the full map is quick (%.0f ms)" % open_ms)
	await ticks(2)
	var vp: Viewport = map_node.get_viewport()
	check(vp.disable_3d and InputHub.map_open, "...the island under it isn't drawn meanwhile")
	var c0: Vector2 = ms.centre
	ms._next(1)
	var picked: int = ms._focus
	for i in 60:
		await get_tree().process_frame
	check(ms.centre.distance_to(ms._middle(picked)) < 2.0 and picked >= 0, "Tab glides to the next island (%s)" % ms.centre)
	ms.look_by(Vector2(30, 0))
	var c1: Vector2 = ms.centre
	for i in 40:
		await get_tree().process_frame
	check(ms.centre.is_equal_approx(c1), "...looking round from there stays put: nothing pulls the view back")
	var pin := Vector2(300, 260)
	var under: Vector2 = ms.centre + (pin - ms.view.size * 0.5) / (MapScreen.PX * ms.zoom)
	ms._zoom_at(1.2, pin)
	check((ms.centre + (pin - ms.view.size * 0.5) / (MapScreen.PX * ms.zoom)).distance_to(under) < 0.1, "...zooming keeps what's under the mouse there")
	ms.look_by(Vector2(-99999, 0))
	check(MapScreen._bounds().grow(0.1).has_point(ms.centre), "...and the view never leaves the islands")
	ms._home()
	for i in 60:
		await get_tree().process_frame
	check(ms.centre.distance_to(c0) < 2.0, "Home glides back to you")
	ms.close()
	await ticks(2)
	check(vp.disable_3d == map_node.split.active, "...and the island's drawn again after (two people: in their windows)")
	check(not map_node.split.active or map_node.split._views[0][0].render_target_update_mode == SubViewport.UPDATE_ALWAYS, "...the windows too")
	check(map_node.get_node_or_null("MapScreen") == null and not InputHub.map_open, "...and it closes")
	if map_node.game == null:
		await ticks(30)
		var view: Vector2 = map_node.get_viewport().get_visible_rect().size
		var hud: Hud = map_node.hud
		var lone: bool = map_node.split == null or not map_node.split.active
		var up: Array = map_node._card_compass.values().filter(func(c: MapCompass) -> bool: return c.visible)
		check(up.size() == (1 if lone else map_node.split.groups.size()), "one view has one compass, on a player's card (%d)" % up.size())
		if lone and up.size() == 1:
			var cp: MapCompass = up[0]
			var box: Rect2 = map_node._card_compass_rects()[0]
			var card := Hud.card_rect(hud._chips_by_slot[cp.slot])
			check(absf(box.get_center().x - card.get_center().x) < 2.0 and absf(box.end.y - card.position.y) < 2.0,
				"...sat on top of it, centred (%s, card %s)" % [box, card])
			check(hud.bottom_inset() >= box.size.y + card.size.y - 2.0, "...and what goes over the cards keeps clear of it")
		hud.flash("Hanging from the top", 4.0)
		for i in 40:
			await get_tree().process_frame
		if hud.windows.is_empty() and hud.top_inset() <= 0.0:
			check(absf(hud.notices_rect().position.y - hud.top_edge()) < 1.0, "a notice hangs from the very top (%s)" % hud.notices_rect())
		# the top bar's moving icons (HudGlint): the globe, the team's coins, the crowns, each over its still slot
		var glints: Array = hud._glints.get_children().filter(func(g: Node) -> bool: return g is HudGlint)
		check(glints.size() >= 3, "the top bar has its moving icons (%d)" % glints.size())
		var card_coins: Array = []
		var hidden := true
		for g: HudGlint in glints:
			if g.has_meta(&"copy"):
				card_coins.append(g)
				hidden = hidden and is_zero_approx(g.slot.self_modulate.a)
		check(card_coins.size() >= 1 and hidden,
			"each player card's coin shimmers (%d)" % card_coins.size())
		var tiered := not card_coins.is_empty()
		for g: HudGlint in card_coins:
			tiered = tiered and g.has_meta(&"tiers") and g.has_node("Coin2") and g.has_node("Coin3")
		check(tiered, "...going gold, silver, bronze with the crowns")
		var counts: Array = glints.filter(func(g: HudGlint) -> bool: return g.has_meta(&"text") and not g.has_meta(&"hues"))  # (hues: a stack's "+3")
		var same := counts.size() == card_coins.size()
		for g: HudGlint in counts:
			same = same and (g.get_meta(&"text") as Label).text == (g.slot as Label).text and is_zero_approx(g.slot.self_modulate.a)
			var copy := g.get_meta(&"text") as Label
			var cr := copy.get_global_rect()
			var sr := g.slot.get_global_rect()
			same = same and cr.position.distance_to(sr.position) < 1.0 and cr.size.distance_to(sr.size) < 1.0  # (drawn as big as it, to the font's whole pixel)
		check(same, "...and its count shimmers too, kept in step (%d)" % counts.size())
		# the 3D figures lean with the slope they stand on (presentation only), never against a cliff
		var slope := Vector3(0.5, 1.0, 0.0).normalized()  # (about 27 degrees)
		var lean_a := MapPlayer.lean_toward(slope).angle_to(Vector3.UP)
		check(lean_a > 0.15 and lean_a < slope.angle_to(Vector3.UP) + 0.001
			and MapPlayer.lean_toward(Vector3(1, 0.05, 0)).is_equal_approx(Vector3.UP)
			and MapPlayer.lean_toward(Vector3(1, 0.4, 0)).angle_to(Vector3.UP) > 0.8  # (a steep mountain: still leaning)
			and MapPlayer.lean_toward(Vector3.UP).is_equal_approx(Vector3.UP),
			"a player leans with a slope (%.2f rad on a 0.46 one), steep mountains too; upright on flat ground and by a sheer face" % lean_a)
		var stander: MapPlayer = map_node.players[0]
		check(not stander.grounded() or (stander._sink >= 0.0 and stander._sink < 0.15),
			"standing on level ground, a player's picture isn't pushed into it (%.2f)" % stander._sink)
		var keep_zoom: Variant = Session.settings.get("cam_zoom", 0.0)
		Session.settings["cam_zoom"] = -1.0
		var far_k := StageCamera.extra_zoom()
		Session.settings["cam_zoom"] = 1.0
		var near_k := StageCamera.extra_zoom()
		Session.settings["cam_zoom"] = keep_zoom
		check(is_equal_approx(far_k, 0.25) and is_equal_approx(near_k, 2.0), "the camera zoom setting goes from -100% (4x out) to 100% (2x in)")
		var over := true
		for g: HudGlint in glints:
			var want: Rect2 = g.slot.get_global_rect()
			want = want.grow_individual(want.size.x * (g.grow - 1.0) * 0.5, want.size.y * (g.grow - 1.0) * 0.5,
				want.size.x * (g.grow - 1.0) * 0.5, want.size.y * (g.grow - 1.0) * 0.5)
			want.position += g.nudge * want.size
			if g.visible and not g.get_global_rect().is_equal_approx(want):
				over = false
		check(over, "...each drawn just over its slot")
		check(hud._title.text.begins_with("WORLD 1 : "), "the title reads WORLD 1 : <island> (%s)" % hud._title.text)
		check(hud._title_icon.get_child(0) != hud._title, "...with the island's globe in front")
		var words: Array = hud.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		check(not ("Team coins" in words or "Crowns" in words or "Green" in words),
			"the team's coins, crowns and green coins have no words, just their icons")
		check(words.count("x") >= 2, "the team's coins and the crowns count with an x, as an old 3D platformer's (%d)" % words.count("x"))
		var seed_at := words.find(MapMenus.seed_name(maxi(Session.island_of_map(map_node.map.path, map_node.map.name), 0)) + "s")
		check(seed_at >= 0 and seed_at + 2 < words.size() and words[seed_at + 1] == ":",
			"the seeds read <name> : <count> (%s)" % str(words.slice(maxi(seed_at, 0), seed_at + 3)))
		var cages: Dictionary = map_node.island_sprouts()
		var sprout_label: Label = map_node._sprout_label
		check(sprout_label != null and sprout_label.text == "%d/%d" % [map_node.island_sprouts_found(), (cages.keys as Array).size()]
			and "Sprouts" in words and hud._under_title != null and hud._under_title.is_ancestor_of(sprout_label),
			"the island counts its sprouts under the title, by its green coins: freed / its cages (%s)" % (sprout_label.text if sprout_label != null else "-"))
		var name_end: Vector2 = hud._info_plate.position + hud._info_plate.size
		check(hud._info_plate.position == Hud.INFO_AT and (hud._under_title.position.y >= name_end.y or hud._under_title.position.x >= name_end.x),
			"...the island's name over them (or, in splitscreen, before them): %s, %s" % [hud._info_plate.position, hud._under_title.position])
		var kinds := {}
		for k: Variant in cages.kinds:
			kinds[int(k)] = true
		var cyclers: Array = glints.filter(func(g: HudGlint) -> bool: return g.has_meta(&"cycle"))
		check(cyclers.size() == 1 and int((cyclers[0] as HudGlint).get_meta(&"cycle")) == maxi(kinds.size(), 1),
			"...its icon fading through each sprout caged there (%d kinds)" % kinds.size())
		var bar := Rect2()
		for g: HudGlint in glints:
			bar = g.slot.get_global_rect() if bar.size == Vector2.ZERO else bar
		var travel: Control = map_node._travel_plate
		var hints: Control = map_node._hint_plate
		if travel != null and hints != null and travel.visible and hints.visible:
			check(absf(travel.get_global_rect().end.y - hints.get_global_rect().end.y) < 2.0,
				"the fast-travel tip sits level with the button hints (%.0f, %.0f)" % [travel.get_global_rect().end.y,
				hints.get_global_rect().end.y])
			var teams_were: Variant = Session.settings.get("teams", false)
			var in_team := Session.roster.map(func(e: Dictionary) -> int: return int(e.get("team", 0)))
			for e: Dictionary in Session.roster:
				e.team = 1
			for on: bool in [false, true]:
				Session.settings["teams"] = on
				await ticks(40)  # (the cards glide there, in splitscreen)
				var apart := true
				var ringed := 0
				for c: Hud.Chip in hud._chips_by_slot.values():
					ringed += int(c._team_shown > 0)
					var cr := c.get_global_rect().grow(Hud.Chip.RING * c.get_global_transform().get_scale().x if c._team_shown > 0 else 0.0)
					apart = apart and (not c.is_visible_in_tree() or cr.get_center().y < view.y * 0.5
						or minf(travel.get_global_rect().position.y, hints.get_global_rect().position.y) >= cr.end.y + 4.0)
				check(apart and (ringed > 0) == on, "the tips sit at the very bottom, under the player cards%s" % (", their teams' rings too" if on else ""))
			Session.settings["teams"] = teams_were
			for i in Session.roster.size():
				Session.roster[i].team = in_team[i]
			await ticks(4)
		for c: MapCompass in up:
			var top_of: Node = c.get_meta(&"cache") if c.has_meta(&"cache") else c
			while top_of != null and top_of.get_parent() != hud:
				top_of = top_of.get_parent()
			check(top_of != null and top_of.get_index() < hud._live.get_index(), "the compass and minimap draw under the menus")


## A bubble's ball (MapBubbles.BALL round, MID over the origin) never sinks into a hillside, the water, or a solid
## thing: it floats up onto a low box and slides along a tall one. Flown by hand, tick by tick (_fly), steered.
func _bubble_solid_tests(b: MapBubbles, p: MapPlayer, q: MapPlayer) -> void:
	var md: MapData = map_node.map
	var dt := 1.0 / 60.0
	var keep_p := p.global_position
	var keep_q := q.global_position
	var fly := func(from: Vector3, stick: Vector2, n: int, each: Callable) -> void:
		p.bubble = true
		p.bubble_t = 1.0
		p.bubble_idle = 0.0
		p.bubble_vel = Vector3.ZERO
		p.global_position = from
		p.input = InputFrame.make(0, stick.x, stick.y, 0, 0.0)
		for i in n:
			b._fly(p, dt)
			each.call()
	var bottom := func() -> float: return p.global_position.y + MapBubbles.MID - MapBubbles.BALL
	# a hillside: the steepest rise from one land cell to the next (+x), flown into from the low side
	var best := Vector2i(-1, -1)
	var rise := 0.0
	for z in md.depth:
		for x in md.width - 1:
			if md.has_land(x, z) and md.has_land(x + 1, z):
				var r := float(md.floor_height(x + 1, z) - md.floor_height(x, z))
				if r > rise:
					rise = r
					best = Vector2i(x, z)
	if best.x >= 0:
		var lo := Vector3((best.x + 0.5) * MapData.CELL, 0.0, (best.y + 0.5) * MapData.CELL)
		lo.y = md.surface_y(lo) + MapPlayer.FEET + MapBubbles.FLOAT
		q.global_position = Vector3(lo.x - 2.0, md.surface_y(lo) + MapPlayer.FEET, lo.z)  # (its friend down below: pulls it low)
		var worst := [INF]
		var hill_each := func() -> void:
			var at := p.global_position
			for o: Vector2 in [Vector2.ZERO, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				var pt := at + Vector3(o.x, 0.0, o.y) * MapBubbles.BALL
				var c := md.cell_of(pt)
				if md.in_bounds(c.x, c.y) and md.has_ground(c.x, c.y):
					worst[0] = minf(float(worst[0]), float(bottom.call()) - md.surface_y(pt))
		fly.call(lo, Vector2(1, 0), 90, hill_each)
		check(float(worst[0]) > 0.0, "a bubble pushed into a hillside (a rise of %d) stays clear of the ground under its ball (%.2f)" % [int(rise), float(worst[0])])
	else:
		print("   (no hillside on this island: skipped)")
	# the water: one let go in a pond or the sea comes up over its top
	var wet_at := Vector3.INF
	if MapPlayer.water_hook.is_valid():
		for z in range(0, md.depth, 2):
			for x in range(0, md.width, 2):
				var pt := Vector3((x + 0.5) * MapData.CELL, 0.0, (z + 0.5) * MapData.CELL)
				var wy := float(MapPlayer.water_hook.call(pt))
				if wy > -INF and (not md.has_ground(x, z) or wy > md.surface_y(pt)):
					wet_at = Vector3(pt.x, wy, pt.z)
					break
			if wet_at != Vector3.INF:
				break
	if wet_at != Vector3.INF:
		var wy := wet_at.y
		q.global_position = keep_q
		var low_w := [INF]
		var wet_each := func() -> void:
			low_w[0] = minf(float(low_w[0]), float(bottom.call()) - float(MapPlayer.water_hook.call(p.global_position)))
		fly.call(wet_at - Vector3(0, 1.0, 0), Vector2.ZERO, 40, wet_each)
		check(float(low_w[0]) >= 0.0 and float(bottom.call()) >= wy, "a bubble over the water stays above its top (%.2f)" % float(low_w[0]))
	else:
		print("   (no water on this island: skipped)")
	# solid things: a tall pillar it slides along, a low crate it floats up onto and over
	var g := md.surface_y(keep_p)
	var body := StaticBody3D.new()
	var tall := CollisionShape3D.new()
	tall.shape = BoxShape3D.new()
	(tall.shape as BoxShape3D).size = Vector3(1.2, 8.0, 1.2)
	body.add_child(tall)
	map_node.add_child(body)
	tall.global_position = keep_p + Vector3(3.0, 0.0, 0.0)
	tall.global_position.y = g + 4.0
	var tb := AABB(tall.global_position - Vector3(0.6, 4.0, 0.6), Vector3(1.2, 8.0, 1.2))
	var ball_in := func(box: AABB) -> bool:
		var c := p.global_position + Vector3(0, MapBubbles.MID, 0)
		var r := MapBubbles.BALL - 0.01
		return c.x + r > box.position.x and c.x - r < box.end.x and c.z + r > box.position.z and c.z - r < box.end.z \
			and c.y + r > box.position.y and c.y - r < box.end.y
	q.global_position = keep_p + Vector3(-2.0, 0.0, 0.0)
	var inside := [0]
	var start := keep_p + Vector3(0, MapBubbles.FLOAT, 0)
	var tall_each := func() -> void:
		if ball_in.call(tb):
			inside[0] += 1
	fly.call(start, Vector2(1, 0), 120, tall_each)
	check(int(inside[0]) == 0 and p.global_position.x < tb.position.x,
		"a bubble steered into a tall solid never gets inside it (%d ticks in; stopped at x %.2f, its side %.2f)" % [int(inside[0]), p.global_position.x, tb.position.x])
	fly.call(start + Vector3(0, 0, 0.4), Vector2(1, 0.3), 60, tall_each)
	check(int(inside[0]) == 0, "...nor steered at it slantwise: it slides along its side (z %.2f)" % (p.global_position.z - keep_p.z))
	(tall.shape as BoxShape3D).size = Vector3(1.6, 0.9, 1.6)  # (now a low crate on the ground)
	tall.global_position.y = g + 0.45
	var cb := AABB(Vector3(tall.global_position.x - 0.8, g, tall.global_position.z - 0.8), Vector3(1.6, 0.9, 1.6))
	var on_top := [false]
	start.y = g + MapPlayer.FEET + 0.2  # (low: its ball's bottom under the crate's top)
	var crate_each := func() -> void:
		if ball_in.call(cb):
			inside[0] += 1
		if absf(p.global_position.x - (cb.position.x + 0.8)) < 0.8 and float(bottom.call()) >= cb.end.y - 0.01:
			on_top[0] = true
	fly.call(start, Vector2(1, 0), 150, crate_each)
	check(int(inside[0]) == 0 and bool(on_top[0]), "a bubble steered into a low crate floats up onto it, never into it (%d ticks in)" % int(inside[0]))
	map_node.remove_child(body)
	body.free()
	p.bubble = false
	p.input = InputFrame.empty()
	p.global_position = keep_p
	q.global_position = keep_q


## NSMBW bubbles on an island (MapBubbles): knocked out, you float in a bubble a friend pops; a tap of
## LB / Q bubbles you on purpose; everyone bubbled pops back at a stop.
func _bubble_tests() -> void:
	print("== bubbles on the islands")
	var until := func(cond: Callable, limit: int) -> void:
		for i in limit:
			if cond.call():
				return
			await ticks(1)
	var b: MapBubbles = map_node.bubbles
	var p: MapPlayer = map_node.players[0]
	var q: MapPlayer = map_node.players[1]
	var keep_p := p.global_position
	var keep_q := q.global_position
	var keep_powers: Array = Session.map_powers.get(0, []).duplicate()
	Session.map_powers[0] = []
	p.set_powers([])
	q.global_position = p.global_position + Vector3(6, 0, 0)
	await ticks(10)
	p.invuln = 0.0
	map_node.hurt_player(p, p.global_position + Vector3(-1, 0, 0))
	check(p.bubble and not MapBubbles.free_player(p), "a hit with no power-up left floats you in a bubble")
	p.invuln = 0.0
	map_node.hurt_player(p, p.global_position)
	check(p.bubble and p.invuln == 0.0, "...where nothing can hurt you")
	var gap0 := Vector2(p.global_position.x - q.global_position.x, p.global_position.z - q.global_position.z).length()
	await ticks(150)
	var gap1 := Vector2(p.global_position.x - q.global_position.x, p.global_position.z - q.global_position.z).length()
	check(gap1 < gap0 - 1.0 or not p.bubble, "...left alone it drifts to a friend (%.1f -> %.1f)" % [gap0, gap1])
	q.global_position = p.global_position - Vector3(0, 0.3, 0)
	await until.call(func() -> bool: return not p.bubble, 60)
	check(not p.bubble, "a friend touching it pops you back in")
	await ticks(30)
	# a tap of LB / Q: in on purpose (not P1's hold: fast travel)
	q.global_position = p.global_position + Vector3(6, 0, 0)
	await ticks(5)
	cur[1] = Vector3(0, 0, InputFrame.PREV)
	await ticks(4)
	cur[1] = Vector3.ZERO
	await ticks(2)
	check(q.bubble, "a tap of LB / Q bubbles you on purpose")
	# everyone bubbled: back at a stop
	p.invuln = 0.0
	map_node.hurt_player(p, p.global_position + Vector3(-1, 0, 0))
	check(p.bubble and q.bubble, "(everyone in a bubble)")
	await until.call(func() -> bool: return not p.bubble and not q.bubble, 160)
	check(not p.bubble and not q.bubble and p.is_inside_tree(), "everyone in bubbles: \"Too bad!\", then back at a stop")
	check(map_node.bubbles.state_values().size() >= 3, "the bubbles are in the lockstep state")
	await ticks(10)
	_bubble_solid_tests(b, p, q)
	await ticks(20)
	Session.map_powers[0] = keep_powers
	p.set_powers(keep_powers)
	p.invuln = 0.0
	p.global_position = keep_p
	q.global_position = keep_q
	p.velocity = Vector3.ZERO
	q.velocity = Vector3.ZERO
	await ticks(20)


func _mount_tests() -> void:
	print("== riding mounts on the islands")
	var mounts: MapMounts = map_node.mounts
	check(mounts != null and not mounts.list.is_empty(), "the island's mount is rideable (world_1 has one)")
	if mounts == null or mounts.list.is_empty():
		return
	var m: Dictionary = mounts.list[0]
	var p: MapPlayer = map_node.players[0]
	var keep_at := p.global_position
	p.mode = MapPlayer.Mode.NORMAL
	p.global_position = (m.at as Vector3) + Vector3(0.6, MapPlayer.FEET + 0.05, 0)
	p.velocity = Vector3.ZERO
	await ticks(4)
	check(mounts.on_grab(p) and p.mount == str(m.kind) and m.rider == p, "GRAB next to it climbs on (%s)" % str(m.kind))
	check(p.speed_mult() >= 1.0 and p.max_jumps() >= 1, "it rides its own way (speed, jumps)")
	var before: Vector3 = m.at
	p.global_position += Vector3(1.5, 0, 0)
	await ticks(2)
	check((m.at as Vector3).distance_to(before) > 1.0, "it goes where its rider goes")
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	map_node.hurt_player(p, p.global_position + Vector3(-1, 0, 0))
	check(p.mount == "" and m.rider == null and float(m.flee_t) > 0.0 and p.invuln > 0.0,
		"a hit knocks you off: it takes the hit and runs off")
	await ticks(60)
	var far := (m.at as Vector3).distance_to(m.home as Vector3)
	await ticks(480)
	check(far > 0.5 and (m.at as Vector3).distance_to(m.home as Vector3) < 0.3,
		"...then wanders back home (%.2f away, then %.2f)" % [far, (m.at as Vector3).distance_to(m.home as Vector3)])
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	p.global_position = (m.at as Vector3) + Vector3(0.6, MapPlayer.FEET + 0.05, 0)
	await ticks(4)
	check(mounts.on_grab(p) and p.mount != "", "...to be caught again")
	check(mounts.on_grab(p) and p.mount == "" and m.rider == null, "GRAB again hops off")
	# with the real button, and jumping on from above
	await ticks(70)
	p.global_position = (m.at as Vector3) + Vector3(0, MapPlayer.FEET + 1.6, 0)
	p.velocity = Vector3.ZERO
	await ticks(50)
	check(p.mount != "", "jumping (dropping) onto a mount's back rides it")
	await ticks(10)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(60)
	check(p.mount == "" and m.rider == null, "GRAB (the real button) hops off, and you don't land straight back on")
	check(mounts.state().size() > 1, "where the mounts are is in the lockstep state")
	p.global_position = keep_at  # (back where the next tests expect them)
	p.velocity = Vector3.ZERO
	p.invuln = 0.0
	p.bubble = false  # (a hit with no power-up bubbles you now: MapBubbles)
	await ticks(30)
