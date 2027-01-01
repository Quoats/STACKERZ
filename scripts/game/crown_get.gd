class_name CrownGet extends Node
## A crown found, shown the way the old 3D platformers showed a star: the crown flies up over its finder's head and
## hangs there big and spinning, a burst of light turning behind it, while they cheer (turned to the camera); then it
## drops into them in a shower of sparkles. On the islands and in the levels' 3D parts (start_3d) and in the 2D levels
## (start_2d). Presentation only: the finder is held still by their own cheer_t (the game's); this only draws it.

const LIFT := 0.22    # (of its time) flying up from where it lay to over their head
const HOLD := 0.8     # ...hanging there, spinning; then it drops into them
const RAYS_3D := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.82, 0.32, 1.0);
uniform float fade = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1],
		MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rays = pow(abs(sin(a * 6.0 + TIME * 1.4)), 10.0) + 0.6 * pow(abs(sin(a * 9.0 - TIME * 2.2)), 18.0);
	float glow = exp(-r * r * 7.0);
	float m = (rays * (1.0 - r) * 0.9 + glow * 1.1) * smoothstep(1.0, 0.55, r) * fade;
	ALBEDO = col.rgb * m;
}
"""
static var _rays_mat: ShaderMaterial


## On an island / a 3D part: `who` (a MapPlayer) found the crown of hat `hat` lying at `from`, shown for `time` s.
static func start_3d(parent: Node, who: Node3D, hat: int, from: Vector3, time: float) -> void:
	if parent == null or who == null:
		return
	var show := Show3D.new()
	show.who = who
	show.from = from
	show.time = time
	show.crown = _crown_3d(hat)
	parent.add_child(show)


## The green crown (ten green coins' prize: CoinKinds) found by `who` at `from`: as start_3d.
static func start_3d_green(parent: Node, who: Node3D, from: Vector3, time: float) -> void:
	if parent == null or who == null:
		return
	var show := Show3D.new()
	show.who = who
	show.from = from
	show.time = time
	show.crown = green_crown_3d()
	parent.add_child(show)


## The green crown in 3D: the gold crown's pieces made green with the Items style 3D, else its picture.
static func green_crown_3d(picture_px := 0.016) -> Node3D:
	if Styles.models("items"):
		var m := MapBuilder.crown_model(Hats.index_of("crown_gold"), true)
		if m != null:
			var holder := Node3D.new()
			holder.add_child(m)
			return holder
	var s := Sprite3D.new()
	s.texture = Art.crown_icon(CoinKinds.GREEN_CROWN)
	s.pixel_size = picture_px
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


## A pet let out of its cage (an island's, a level's 3D part): it bounces out happily, flies up over `who`'s head and
## hangs there in the light like a crown, then hops down beside them; `done` then (it joins their line: MapFollowers).
const PET_HOPS := 0.24  # (of its time) the happy bounces in the broken cage, before it flies up


static func start_pet_3d(parent: Node, who: Node3D, v: int, from: Vector3, time: float, done := Callable()) -> void:
	if parent == null or who == null:
		return
	var show := Show3D.new()
	show.who = who
	show.from = from
	show.time = time
	show.pet = true
	show.done = done
	if Styles.models("pets") and BossModel.has_model("pet_%d" % v):
		var m := BossModel.new("pet_%d" % v)
		m.face_now(Vector3(0.4, 0, 1))
		var holder := Node3D.new()  # (the show scales this: the model's own scale is its size)
		holder.add_child(m)
		show.crown = holder
		show.base = MapFollowers.SIZE  # (never smaller than it is: it follows you this big)
	else:
		var sp := Sprite3D.new()
		sp.texture = Art.icon("sprout_v%d" % v)
		sp.pixel_size = 0.024
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		show.crown = sp
	parent.add_child(show)


## A seed found (an island's, a level's 3D part's): like a crown, it flies up into `who`'s hands over their head and
## hangs there smiling in the light while they cheer, then shrinks into them; `done` then (the count ticks up).
const SEED_ACROSS := 0.55  # (its model's size as it lies: SeedModels.holder)


static func start_seed_3d(parent: Node, who: Node3D, kind: String, from: Vector3, time: float, done := Callable()) -> Show3D:
	if parent == null or who == null:
		return null
	var show := Show3D.new()
	show.who = who
	show.from = from
	show.time = time
	show.done = done
	show.seed = true
	if Styles.models("items") and SeedModels.has("seed_" + kind):
		show.crown = SeedModels.holder(kind, SEED_ACROSS)  # (in a holder: the show moves and sizes that, never the model)
	else:
		var sp := Sprite3D.new()
		sp.texture = Art.icon("seed_" + kind) if Art.has_sprite("seed_" + kind) else Art.icon("seed_acorn")
		sp.pixel_size = 0.03
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		show.crown = sp
	parent.add_child(show)
	return show


## Any find held up the same way (a verse scroll, a fruit of the Spirit, a piece of the Armor of God: MapFaith):
## `item` is its own model, moved into the show (where it lay, `from`); like a seed it shrinks into them at the end.
static func start_item_3d(parent: Node, who: Node3D, item: Node3D, from: Vector3, time: float) -> Show3D:
	if parent == null or who == null or item == null:
		return null
	if item.get_parent() != null:
		item.get_parent().remove_child(item)
	item.position = Vector3.ZERO
	item.rotation = Vector3.ZERO
	var holder := Node3D.new()  # (the show moves and sizes the holder, never the model)
	holder.add_child(item)
	var show := Show3D.new()
	show.who = who
	show.from = from
	show.time = time
	show.seed = true
	show.crown = holder
	parent.add_child(show)
	return show


## In a 2D level: `who` (a Player) found crown `n` (1 gold, 2 silver, 3 bronze) at `from`, shown for `time` s.
static func start_2d(parent: Node, who: Node2D, n: int, from: Vector2, time: float) -> void:
	if parent == null or who == null:
		return
	var show := Show2D.new()
	show.who = who
	show.from = from
	show.time = time
	show.tex = Art.crown_icon(n)
	parent.add_child(show)


## A heart in a 2D level: held up as a crown is, in its own rainbow rim.
static func start_heart_2d(parent: Node, who: Node2D, from: Vector2, time: float) -> void:
	if parent == null or who == null:
		return
	var show := Show2D.new()
	show.who = who
	show.from = from
	show.time = time
	show.tex = Art.icon("power_1up")
	show.mat = Rainbow.mix_2d_material()
	parent.add_child(show)


## Any other find in a 2D level held up the same way, by its picture (a verse scroll).
static func start_item_2d(parent: Node, who: Node2D, tex: Texture2D, from: Vector2, time: float) -> void:
	if parent == null or who == null:
		return
	var show := Show2D.new()
	show.who = who
	show.from = from
	show.time = time
	show.tex = tex
	show.smooth = true
	parent.add_child(show)


static func _crown_3d(hat: int) -> Node3D:
	if Styles.models("items"):
		var m := MapBuilder.crown_model(hat)
		if m != null:  # (in a holder the show moves and sizes: the model's own turn-and-bob tweens move it, and
			var holder := Node3D.new()  # set on it they pinned it to the ground at their feet)
			holder.add_child(m)
			return holder
	var s := Sprite3D.new()
	s.texture = Hats.texture(hat)
	s.pixel_size = 0.045
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	return s


static func rays_material() -> ShaderMaterial:
	if _rays_mat == null:
		var sh := Shader.new()
		sh.code = RAYS_3D
		_rays_mat = ShaderMaterial.new()
		_rays_mat.shader = sh
	return _rays_mat


class Show3D extends Node3D:
	var who: Node3D
	var from := Vector3.ZERO
	var time := 1.7
	var crown: Node3D
	var pet := false        # a freed pet (start_pet_3d): bounces first, and lands beside them at the end
	var seed := false       # a seed (start_seed_3d): its model smiles while it's held up
	var base := 1.0         # its own size (a pet model: as big as it follows you, MapFollowers.SIZE)
	var done := Callable()
	var _hops_heard := 0
	var _rays: MeshInstance3D
	var _t := 0.0
	var _popped := false
	var _peak := false

	func _ready() -> void:
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		global_transform = Transform3D.IDENTITY
		add_child(crown)
		crown.position = from
		_rays = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(3.4, 3.4)
		_rays.mesh = q
		_rays.material_override = (CrownGet.rays_material().duplicate() as ShaderMaterial)
		_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rays.scale = Vector3.ONE * 0.01
		add_child(_rays)

	func _head() -> Vector3:
		return who.global_position + Vector3(0, 1.75, 0) if is_instance_valid(who) else from

	func _process(delta: float) -> void:
		_t += delta
		var u := _t / maxf(time, 0.1)
		var head := _head()
		var size := 1.0
		var model: BossModel = (crown.get_child(0) as BossModel) if (pet or seed) and crown.get_child_count() > 0 else null
		if seed and model != null:
			model.play("happy" if u >= LIFT else "idle", delta)
		if pet:
			if model != null:
				model.play("hop" if u < CrownGet.PET_HOPS else "happy", delta)
			if u < CrownGet.PET_HOPS:  # (free! two happy bounces where the cage was, squashing as it lands)
				var h := u / CrownGet.PET_HOPS * 2.0
				var arc := sin(fmod(h, 1.0) * PI)
				crown.position = from + Vector3(0, arc * 0.45, 0)
				var sq := 1.0 - arc
				crown.scale = Vector3(1.0 + 0.25 * sq, 1.0 - 0.25 * sq, 1.0 + 0.25 * sq) * base
				crown.rotation.y += delta * 6.0
				if int(h) >= _hops_heard:
					_hops_heard = int(h) + 1
					Sfx.play(&"bounce", crown.position, 1.4 + 0.1 * _hops_heard)
				return
			u = (u - CrownGet.PET_HOPS) / (1.0 - CrownGet.PET_HOPS)
		if u < LIFT:  # up from where it lay, in an arc, growing
			var k := smoothstep(0.0, 1.0, u / LIFT)
			crown.position = from.lerp(head, k) + Vector3(0, sin(k * PI) * 0.9, 0)
			size = lerpf(1.0, 1.7 if not pet else 1.25, k)
			crown.rotation.y += delta * 14.0
		elif u < HOLD:  # held up there: spinning (slowing), a little bob, the light turning behind it
			if not _peak:
				_peak = true
				Sfx.play(&"star", head)
				Vfx.spawn("sunburst", head)
			var k2 := (u - LIFT) / (HOLD - LIFT)
			crown.position = head + Vector3(0, sin(_t * 5.0) * 0.05, 0)
			size = (1.25 if pet else 1.7) + 0.12 * sin(_t * 9.0) * (1.0 - k2)
			crown.rotation.y += delta * lerpf(12.0, 3.0, k2)
		elif pet:  # down beside them with a hop, back to its own size, turning to the camera
			var k3 := smoothstep(0.0, 1.0, (u - HOLD) / (1.0 - HOLD))
			var side := (who.global_position - Vector3(0, 0.5, 0) + Vector3(0.7, 0, 0.35)) if is_instance_valid(who) else from
			crown.position = head.lerp(side, k3) + Vector3(0, sin(k3 * PI) * 0.6, 0)
			size = lerpf(1.25, 1.0, k3)
			crown.rotation.y = lerp_angle(crown.rotation.y, 0.0, minf(delta * 8.0, 1.0))
		else:  # into them: smaller and smaller, then a pop of sparkles
			var k3 := smoothstep(0.0, 1.0, (u - HOLD) / (1.0 - HOLD))
			crown.position = head.lerp(head - Vector3(0, 0.9, 0), k3)
			size = lerpf(1.7, 0.05, k3)
			crown.rotation.y += delta * 16.0
		crown.scale = Vector3.ONE * size * (base if pet else 1.0)
		var ray_k := smoothstep(0.0, 0.4, u) * (1.0 - smoothstep(HOLD - 0.05, 1.0, u))
		_rays.position = head + Vector3(0, 0.05, 0)
		_rays.scale = Vector3.ONE * maxf(ray_k, 0.01) * 1.2
		(_rays.material_override as ShaderMaterial).set_shader_parameter(&"fade", ray_k)
		if u >= 1.0:
			if not _popped:
				_popped = true
				if pet:
					Vfx.spawn("sparkle", crown.position)
					Sfx.play(&"pop", crown.position, 1.3)
					if done.is_valid():
						done.call()
				else:
					Vfx.spawn("sparkle_pop", head - Vector3(0, 0.6, 0))
					Sfx.play(&"pop", head)
					if done.is_valid():
						done.call()
			queue_free()


class Show2D extends Node2D:
	var who: Node2D
	var from := Vector2.ZERO
	var time := 1.2
	var tex: Texture2D
	var smooth := false
	var mat: Material
	var _crown: Sprite2D
	var _t := 0.0
	var _peak := false
	var _head := Vector2.ZERO
	var _ray_k := 0.0

	func _ready() -> void:
		z_index = 60
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
		_crown = Sprite2D.new()
		_crown.texture = tex
		_crown.material = mat
		_crown.position = from
		_crown.z_index = 1
		add_child(_crown)

	func _process(delta: float) -> void:
		_t += delta
		var u := _t / maxf(time, 0.1)
		_head = (who.position + Vector2(0, -78)) if is_instance_valid(who) else from
		var size := 1.0
		var spin := 1.0
		if u < LIFT:
			var k := smoothstep(0.0, 1.0, u / LIFT)
			_crown.position = from.lerp(_head, k) + Vector2(0, -sin(k * PI) * 40.0)
			size = lerpf(1.0, 2.2, k)
			spin = cos(_t * 22.0)
		elif u < HOLD:
			if not _peak:
				_peak = true
				Sfx.play(&"star", _head)
				Vfx.spawn("sunburst", _head)
			var k2 := (u - LIFT) / (HOLD - LIFT)
			_crown.position = _head + Vector2(0, sin(_t * 5.0) * 3.0)
			size = 2.2 + 0.15 * sin(_t * 9.0) * (1.0 - k2)
			spin = cos(_t * lerpf(16.0, 5.0, k2))  # (a spin, drawn as its width turning)
		else:
			var k3 := smoothstep(0.0, 1.0, (u - HOLD) / (1.0 - HOLD))
			_crown.position = _head.lerp(_head + Vector2(0, 50), k3)
			size = lerpf(2.2, 0.05, k3)
			spin = cos(_t * 24.0)
		_crown.scale = Vector2(size * maxf(absf(spin), 0.12), size)
		_ray_k = smoothstep(0.0, 0.4, u) * (1.0 - smoothstep(HOLD - 0.05, 1.0, u))
		queue_redraw()
		if u >= 1.0:
			Vfx.spawn("sparkle_pop", _head + Vector2(0, 40))
			Sfx.play(&"pop", _head)
			queue_free()

	func _draw() -> void:  # the light behind it: turning rays, gold and pale in turn, round a soft glow
		if _ray_k <= 0.01:
			return
		var c := _head
		var rad := 120.0 * _ray_k
		for i in 12:
			var a := _t * 1.3 + TAU * i / 12.0
			var w := 0.11
			var col := Color(1.0, 0.85, 0.3, 0.38 * _ray_k) if i % 2 == 0 else Color(1.0, 0.97, 0.8, 0.28 * _ray_k)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * rad,
				c + Vector2(cos(a + w), sin(a + w)) * rad]), col)
		for j in 4:
			draw_circle(c, rad * (0.38 - j * 0.08), Color(1.0, 0.92, 0.6, 0.16 * _ray_k))
