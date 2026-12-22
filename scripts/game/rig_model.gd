class_name RigModel extends Node3D

## A player as a live 3D figure (the "3D" player models). It's the mannequin
## tools/make_figures.py renders the sprites from: its 18 tapered capsules,
## posed from assets/gen/rig.json (the same poses, frame by frame, blended
## between frames), shaded by the look with SpriteLibrary's own code so it
## matches the sprites, with an ink outline and a white rim drawn as inverted
## hulls. One rig unit is one game pixel; feet on y = 0, facing +x, +z its right.
## Levels draw these through RigStage; the world map stands them in its world.
## wanted() says whether this machine uses them (Settings "Player models", and
## watch() falls back to the sprites when the game runs slow with them).

enum Context { LEVEL, MAP }

## Each capsule's body part (make_figures.py PART_OF, in rig order), for costumes.
const PART_OF: Array[int] = [5, 5, 4, 3, 2, 1, 6, 7, 8, 6, 7, 8, 9, 10, 11, 9, 10, 11]
## Costumes on the live figures are lit smoothly, not in the sprites' bands: soft
## cool shadows, a tight highlight, a rim, and metal that mirrors a sky and a ground.
const SOFT_GLSL := """
vec3 soft_shade(vec3 base, vec3 n, float up, float metal, float glow) {
	vec3 l = normalize(vec3(-0.62, 0.68, 0.42));
	vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
	if (glow > 0.5) return base * 1.7 + 0.1;
	float d = dot(l, n);
	vec3 c = mix(base * vec3(0.36, 0.34, 0.5), base * 1.08, smoothstep(-0.35, 0.65, d));
	float spec = pow(max(dot(h, n), 0.0), 90.0) * 0.35;
	if (metal > 0.5) {
		// (as bright as the 2D sheets' metal - SpriteLibrary's: a side seen square-on mirrors the pale horizon, not a
		// dark blue one, so gold stays gold and chrome silver)
		vec3 env = up > 0.0 ? mix(vec3(0.88, 0.9, 0.96), vec3(1.3), up) : mix(vec3(0.7, 0.64, 0.62), vec3(0.3), -up);
		c = base * env * mix(0.8, 1.15, smoothstep(-0.4, 0.8, d));
		spec = pow(max(dot(h, n), 0.0), 40.0) * 1.3;
	}
	float rim = pow(1.0 - max(n.z, 0.0), 3.0) * 0.26;
	return c + vec3(spec) + base * rim;
}
"""
const SHADER := "shader_type spatial;\nrender_mode unshaded;\n" + SpriteLibrary.LOOK_UNIFORMS \
	+ SpriteLibrary.LOOK_SHADE + SpriteLibrary.COSTUME_GLSL + SOFT_GLSL + """
instance uniform vec4 far_groups = vec4(0.0);  // the limb groups (1-4) behind the body, as the camera sees it
instance uniform vec3 forward = vec3(1.0, 0.0, 0.0);  // the way the figure faces, in the world
uniform bool ink_hatch = false;  // the ink style's figure: pen hatching in its shadows and a paper grain (the sheets')
uniform vec4 hatch_ink = vec4(0.12, 0.08, 0.13, 1.0);
vec3 hand_drawn(vec3 c, float light, vec2 frag) {
	if (light < 0.6 && fract((frag.x + frag.y) / 6.0) < 0.34) c *= 0.62;  // pen strokes across the shadow
	if (light < 0.4 && fract((frag.x - frag.y) / 6.0) < 0.3) c = mix(c, hatch_ink.rgb, 0.6);  // crossed in the deepest
	float grain = fract(sin(dot(floor(frag / 2.0), vec2(12.9898, 78.233))) * 43758.5453);
	return c * (0.965 + 0.06 * grain);
}
void fragment() {
	// (one mesh for the whole figure: UV2 says which body part each capsule is - a costume paints by part -
	// and which limb group, for the ones behind the body)
	float part = UV2.x;
	int grp = int(UV2.y + 0.5);
	float far = grp == 1 ? far_groups.x : (grp == 2 ? far_groups.y : (grp == 3 ? far_groups.z : (grp == 4 ? far_groups.w : 0.0)));
	vec3 l = normalize(vec3(-0.62, 0.68, 0.42));  // make_figures.py's light, in view space
	vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
	vec3 n = normalize(NORMAL);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	float light = 0.5 + 0.5 * dot(l, n);
	float sheen = clamp(dot(h, n), 0.0, 1.0);
	bool glint = look_glint(FRAGCOORD.xy, TIME);
	vec4 cz = vec4(0.0);
	vec4 info = vec4(0.0);
	if (costume_on) {
		float facing = 0.5 + 0.5 * dot(n, normalize((VIEW_MATRIX * vec4(forward, 0.0)).xyz));
		int p = int(part + 0.5);
		cz = cz_colour(p, UV.x, facing, info);
	}
	if (cz.a > 0.5) {
		float joint = smoothstep(0.0, 0.14, UV.x) * smoothstep(1.0, 0.86, UV.x);  // creases where parts meet
		ALBEDO = soft_shade(cz.rgb, n, up, info.y, info.z) * mix(0.8, 1.0, joint) * (far > 0.5 ? 0.78 : 1.0);
	} else {
		ALBEDO = look_shade(light, sheen, up, far > 0.5, glint);
	}
	if (ink_hatch) {
		ALBEDO = hand_drawn(ALBEDO, far > 0.5 ? light - 0.15 : light, FRAGCOORD.xy);
	}
}
"""
## A piece of costume gear: its colour, metal and glow per piece.
const GEAR_SHADER := "shader_type spatial;\nrender_mode unshaded, cull_disabled;\n" + SOFT_GLSL + """
uniform vec3 tint = vec3(1.0);  // (plain uniforms, one material per colour: instance uniforms come out
uniform float metal = 0.0;      // black in a browser's WebGL, so hats and gear did)
uniform float glow = 0.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) n = -n;
	ALBEDO = soft_shade(tint * COLOR.rgb, n, (INV_VIEW_MATRIX * vec4(n, 0.0)).y, metal, glow);
}
"""
## (COLOR: white on the gear's meshes, which have none; a 3D hat's carries its 2D art's colours - Hats.parts_3d.)
## The outlines: each capsule again, back faces only, grown `width` pixels on
## screen and pushed `push` view units away. The ink hull then only shows where
## a part is in front of what's behind it by more than that (make_figures.py's
## lines), and the rim hull, pushed further, only around the whole figure.
const HULL := """
shader_type spatial;
render_mode unshaded, cull_front;
uniform vec4 color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float width = 1.0;
uniform float push = 2.0;
void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vp.z -= push;
	vec4 clip = PROJECTION_MATRIX * vp;
	vec2 d = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	clip.xy += normalize(d + vec2(1e-5)) * width / VIEWPORT_SIZE * 2.0 * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = color.rgb;
}
"""
## Per context: [ink width px, rim width px, ink push, rim push] (push in rig units).
## (the map's a touch bolder than it was - 1.5 / 3.0 - so a figure's ink reads as heavy as the 2D ink sheets' on the islands)
const OUTLINE := {Context.LEVEL: [3.0, 5.5, 2.0, 5.0], Context.MAP: [2.0, 3.6, 2.0, 5.0]}
const INK_PLUM := Color("#1f1420")  # the ink style's outline colour (tools/inkstyle.py INK)
const SLOW := 1.0 / 50.0       # watch(): slower than this on average...
const WATCH := [0.75, 3.0]     # ...between these many seconds into a scene: back to sprites

static var _data: Dictionary = {}
static var _meshes: Array[ArrayMesh] = []
static var _body_mesh: ArrayMesh    # all 18 capsules in one mesh, each on its own bone (one draw a pass, not 18)
static var _skin: Skin
static var _shader: Shader
static var _hull: Shader
static var _materials: Dictionary = {}  # [look index, context, scale] -> ShaderMaterial
static var _watch_t := 0.0
static var _watch_sum := 0.0
static var _watch_n := 0

var context := Context.LEVEL
var color := -1
var unit := 1.0  # world units per rig unit (the outline push scales with it)
var costume := ""  # the costume worn (Costumes id, "" none)
var hat := -1      # the 3D hat worn (Hats.mesh_3d, -1 none)
var _hat_mesh: Node3D
const HAT_SCALE := 1.0  # a hat pixel, in rig units: one game pixel, as the 2D figures wear it (the same size there and here)
var _parts: Array[Node3D] = []   # each capsule's place (it carries the costume's gear and the hat); drawn by _body
var _gear: Array[MeshInstance3D] = []  # the costume's pieces (children of the capsules)
var _body: MeshInstance3D        # the figure: the capsules, skinned to _skeleton's bones (one per capsule)
var _skeleton: Skeleton3D
var _group: PackedInt32Array = []
var _ends := PackedVector3Array()  # this frame's capsule ends (a, b per capsule)
var _far := PackedByteArray()
## Presentation: while true, pose() keeps the last pose (the figure is out of every view, or far and not its frame).
var hold := false
var _shadows_on := true  # (set_cast_shadow: new gear and hats follow it)


func _init(p_context := Context.LEVEL, p_unit := 1.0) -> void:
	context = p_context
	unit = p_unit
	name = "Rig"
	var d := data()
	if d.is_empty():
		return
	var prims: Array = d.prims
	_far.resize(5)
	for i in prims.size():
		var holder := Node3D.new()
		holder.name = "Part%d" % i
		add_child(holder)
		_parts.append(holder)
		_group.append(int(prims[i][0]))
	_skeleton = Skeleton3D.new()
	_skeleton.name = "Bones"
	for i in prims.size():
		_skeleton.add_bone("c%d" % i)
	add_child(_skeleton)
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.mesh = _body_mesh
	_body.skin = _skin
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if context == Context.MAP \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 140, 120))  # (rig units: any pose, gear-lifted too)
	add_child(_body)
	_body.skeleton = _body.get_path_to(_skeleton)
	pose("idle", 0)


## The rig file (frames as PackedVector3Arrays) and one mesh per capsule; {} if it's missing.
## "ride_map": the "ride" pose for the islands and 3D levels, where a mount is seen from any side and the figure
## is tall for it: each leg spread out over the mount's side (astride it, not through its body), the thigh down
## and forward along the flank, the shin swung back from the knee, so the feet rest against its side instead of
## hanging through it to the ground. Made from "ride" itself (each leg turned whole at the hip, the shin and foot
## at the knee: the same capsules, the same lengths); the levels' "ride" stays as it is.
const TUCK_THIGH := deg_to_rad(10.0)   # the thigh a little up from "ride"'s
const TUCK_SHIN := deg_to_rad(-55.0)   # then the shin back from the knee
const TUCK_SPREAD := deg_to_rad(42.0)  # each leg out to its side of the mount
const LEGS := [[6, 7, 8], [9, 10, 11]]  # each leg's capsules: thigh, shin, foot (PART_OF 6 / 7 / 8)
const ARMS := [[12, 13, 14], [15, 16, 17]]  # each arm's capsules: upper arm, forearm, hand (+z arm first)
## Riding: both hands low in front of the belly on the reins (the levels' "ride" throws them up like a
## roller coaster), from the chest; elbows down and a little out.
const REINS := Vector3(8.6, -4.4, 3.0)
const REINS_FLICK := 0.7  # the hands rock with the gait this far (forward and back)


static func _add_ride_map(d: Dictionary) -> void:
	var a: Array = d.anims.get("ride", [])
	if a.is_empty():
		return
	var frames: Array = d.frames
	var start := frames.size()
	for k in int(a[1]):
		var src: PackedVector3Array = frames[int(a[0]) + k]
		var f := src.duplicate()
		for leg: Array in LEGS:
			var hip: Vector3 = src[int(leg[0]) * 2]
			var knee: Vector3 = src[int(leg[0]) * 2 + 1]
			var out := Basis(Vector3.RIGHT, -TUCK_SPREAD if knee.z >= 0.0 else TUCK_SPREAD)  # (out its own side)
			var thigh := out * Basis(Vector3.BACK, TUCK_THIGH)
			var shin := out * Basis(Vector3.BACK, TUCK_THIGH + TUCK_SHIN)
			var new_knee := hip + thigh * (knee - hip)
			f[int(leg[0]) * 2 + 1] = new_knee
			for c: int in [int(leg[1]), int(leg[2])]:
				for e in 2:
					f[c * 2 + e] = new_knee + shin * (src[c * 2 + e] - knee)
		var chest: Vector3 = src[6]
		var rock := sin(TAU * float(k) / maxf(float(a[1]), 1.0)) * REINS_FLICK
		for side in 2:
			var zs := 1.0 if side == 0 else -1.0
			grip_arm(f, side, chest + Vector3(REINS.x + rock, REINS.y - absf(rock) * 0.3, REINS.z * zs),
				Vector3(-0.35, -1.0, 0.7 * zs))
		frames.append(f)
	d.anims["ride_map"] = [start, a[1], a[2], a[3]]


## In a bubble (MapBubbles): curled up like a newborn - the back rounded, knees pulled up to the chest, arms
## round the shins, the head tucked down to them - breathing slowly. Made from "idle" (the same capsules, the same
## lengths: only where each points changes). Rig space: +x ahead, +y up, the feet at 0.
const CURL_HIP := Vector3(-3.0, 20.0, 0.0)
const CURL_SPINE: Array[Vector2] = [Vector2(-0.35, 1.0), Vector2(0.15, 1.0), Vector2(0.7, 0.7), Vector2(1.0, 0.1)]
const CURL_HEAD := -1.6   # radians the head's turned down onto the knees (about the neck)
const CURL_THIGH := Vector3(0.9, 0.42, 0.08)  # hip to knee: up to the chest
const CURL_SHIN := Vector3(-0.45, -0.89, 0.02) # knee to ankle: folded back under
const CURL_FOOT := Vector3(0.9, -0.4, 0.0)
const CURL_SHOULDER := Vector3(-0.8, -2.3, 4.6)  # from the upper chest's top (z: out to its side)
const CURL_HAND := Vector3(0.45, 2.2, 2.6)  # down the shin (0 knee, 1 ankle), then ahead of it and out to its side
const CURL_ELBOW := Vector3(0.1, -1.0, 0.3)  # the elbows down along the legs, a little out
const CURL_FRAMES := 6


static func _add_bubble(d: Dictionary) -> void:
	var a: Array = d.anims.get("idle", [])
	if a.is_empty():
		return
	var frames: Array = d.frames
	var src: PackedVector3Array = frames[int(a[0])]
	var ln := func(i: int) -> float: return src[i * 2].distance_to(src[i * 2 + 1])
	var start := frames.size()
	for k in CURL_FRAMES:
		var br := sin(TAU * float(k) / float(CURL_FRAMES))  # (breathing: the back swells a little)
		var f := src.duplicate()
		f[0] = CURL_HIP
		f[1] = CURL_HIP
		var at := CURL_HIP
		for i in 4:  # belly, chest, upper chest, neck: a rounded back
			var dir := Vector3(CURL_SPINE[i].x - 0.04 * br, CURL_SPINE[i].y, 0.0).normalized()
			var s0 := at - dir * (0.5 if i == 3 else 0.0)  # (the neck starts a touch inside the chest, as idle's)
			f[(i + 1) * 2] = s0
			f[(i + 1) * 2 + 1] = s0 + dir * float(ln.call(i + 1))
			at = f[(i + 1) * 2 + 1]
		var tuck := Basis(Vector3.BACK, CURL_HEAD + 0.05 * br)  # (the head over the neck, turned down onto the knees)
		f[10] = at + tuck * (src[10] - src[9])
		f[11] = at + tuck * (src[11] - src[9])
		var knees: Array[Vector3] = []
		var ankles: Array[Vector3] = []
		for leg: Array in LEGS:
			var zs := 1.0 if src[int(leg[0]) * 2 + 1].z >= 0.0 else -1.0
			var hip := CURL_HIP + Vector3(0.0, 0.5, 2.9 * zs)
			var knee := hip + Vector3(CURL_THIGH.x, CURL_THIGH.y, CURL_THIGH.z * zs).normalized() * float(ln.call(int(leg[0])))
			var ankle := knee + Vector3(CURL_SHIN.x, CURL_SHIN.y, CURL_SHIN.z * zs).normalized() * float(ln.call(int(leg[1])))
			f[int(leg[0]) * 2] = hip
			f[int(leg[0]) * 2 + 1] = knee
			f[int(leg[1]) * 2] = knee
			f[int(leg[1]) * 2 + 1] = ankle
			f[int(leg[2]) * 2] = ankle
			f[int(leg[2]) * 2 + 1] = ankle + CURL_FOOT.normalized() * float(ln.call(int(leg[2])))
			knees.append(knee)
			ankles.append(ankle)
		var top: Vector3 = f[7]  # (the upper chest's top: the shoulders hang from just under it, as idle's)
		for side in 2:
			var zs := 1.0 if side == 0 else -1.0
			var arm: Array = ARMS[side]
			var shift: Vector3 = top + Vector3(CURL_SHOULDER.x, CURL_SHOULDER.y, CURL_SHOULDER.z * zs) - src[int(arm[0]) * 2]
			for c: int in arm:
				f[c * 2] = src[c * 2] + shift
				f[c * 2 + 1] = src[c * 2 + 1] + shift
			var li := 0 if (knees[0] as Vector3).z * zs > 0.0 else 1
			var hand: Vector3 = knees[li].lerp(ankles[li], CURL_HAND.x) + Vector3(CURL_HAND.y, 0.0, CURL_HAND.z * zs)
			grip_arm(f, side, hand, Vector3(CURL_ELBOW.x, CURL_ELBOW.y, CURL_ELBOW.z * zs))  # (hugging the shins)
		frames.append(f)
	d.anims["bubble"] = [start, CURL_FRAMES, 3, true]


## Praying (a chapel, MapFaith): down on both knees, upright, the head bowed, the hands together in front of the
## chest, breathing slowly. Made from "idle" (the same capsules, the same lengths). Rig space: +x ahead, +y up.
const PRAY_FRAMES := 4
const PRAY_BOW := -0.45    # the head turned down (about the neck)
const PRAY_HANDS := Vector3(5.2, -3.4, 0.35)  # from the upper chest's top: ahead, down, and just apart


static func _add_pray(d: Dictionary) -> void:
	var a: Array = d.anims.get("idle", [])
	if a.is_empty():
		return
	var frames: Array = d.frames
	var src: PackedVector3Array = frames[int(a[0])]
	var ln := func(i: int) -> float: return src[i * 2].distance_to(src[i * 2 + 1])
	var leg0: Array = LEGS[0]
	var thigh := float(ln.call(int(leg0[0])))
	var shin := float(ln.call(int(leg0[1])))
	var knee_y: float = minf(src[int(leg0[1]) * 2 + 1].y, src[int(LEGS[1][1]) * 2 + 1].y) + 0.5  # (the knee down where the ankle was)
	var drop: float = src[int(leg0[0]) * 2].y - (knee_y + thigh)
	var start := frames.size()
	for k in PRAY_FRAMES:
		var br := sin(TAU * float(k) / float(PRAY_FRAMES)) * 0.25
		var f := src.duplicate()
		for i in f.size():  # (everything down by the thighs' fold: then the legs are put right)
			f[i] = src[i] - Vector3(0.0, drop - br, 0.0)
		for leg: Array in LEGS:
			var hip: Vector3 = f[int(leg[0]) * 2]
			var knee := hip + Vector3(0.6, -thigh, 0.0).normalized() * thigh
			var ankle := knee + Vector3(-1.0, -0.05, 0.0).normalized() * shin
			f[int(leg[0]) * 2 + 1] = knee
			f[int(leg[1]) * 2] = knee
			f[int(leg[1]) * 2 + 1] = ankle
			f[int(leg[2]) * 2] = ankle
			f[int(leg[2]) * 2 + 1] = ankle + Vector3(-1.0, -0.3, 0.0).normalized() * float(ln.call(int(leg[2])))
		var neck: Vector3 = f[9]
		var bow := Basis(Vector3.BACK, PRAY_BOW)
		f[10] = neck + bow * (f[10] - neck)
		f[11] = neck + bow * (f[11] - neck)
		var top: Vector3 = f[7]
		for side in 2:
			var zs := 1.0 if side == 0 else -1.0
			grip_arm(f, side, top + Vector3(PRAY_HANDS.x, PRAY_HANDS.y, PRAY_HANDS.z * zs), Vector3(-0.2, -1.0, 0.9 * zs))
		frames.append(f)
	d.anims["pray"] = [start, PRAY_FRAMES, 2, true]


## Bends arm `side` (0: +z, 1: -z) of the capsule ends `f` so its hand is at `target` (two-bone reach, the
## elbow toward `pole`); the upper arm and forearm keep their lengths. The hand ball sits just past the wrist.
static func grip_arm(f: PackedVector3Array, side: int, target: Vector3, pole: Vector3) -> void:
	var arm: Array = ARMS[side]
	var i0 := int(arm[0]) * 2
	var i1 := int(arm[1]) * 2
	var i2 := int(arm[2]) * 2
	var sh := f[i0]
	var l1 := f[i0].distance_to(f[i0 + 1])
	var l2 := f[i1].distance_to(f[i1 + 1])
	var nub := maxf(f[i1 + 1].distance_to(f[i2]), 0.6)
	var d := target - sh
	var dist := clampf(d.length(), 0.01, (l1 + l2) * 0.999)
	var dn := d.normalized() if d.length_squared() > 1e-6 else Vector3.DOWN
	var wrist := sh + dn * dist
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var side_v := pole - dn * pole.dot(dn)
	side_v = side_v.normalized() if side_v.length_squared() > 1e-6 else Vector3.DOWN
	var elbow := sh + dn * along + side_v * h
	f[i0 + 1] = elbow
	f[i1] = elbow
	f[i1 + 1] = wrist
	var fore := (wrist - elbow).normalized()
	f[i2] = wrist + fore * nub
	f[i2 + 1] = wrist + fore * nub


static func data() -> Dictionary:
	if _data.is_empty():
		var path := str(Art.atlas().get("chars2d", {}).get("rig", ""))
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if path != "" else null
		if not parsed is Dictionary:
			return _data
		var frames: Array[PackedVector3Array] = []
		for f: Array in parsed.frames:
			var ends := PackedVector3Array()
			for j in range(0, f.size(), 3):
				ends.append(Vector3(f[j], f[j + 1], f[j + 2]))
			frames.append(ends)
		parsed.frames = frames
		_add_ride_map(parsed)
		_add_bubble(parsed)
		_add_pray(parsed)
		_meshes.clear()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_skin = Skin.new()
		var base := 0
		for i in (parsed.prims as Array).size():
			var pr: Array = parsed.prims[i]
			var length: float = frames[0][i * 2].distance_to(frames[0][i * 2 + 1])
			_meshes.append(_capsule(float(pr[1]), float(pr[2]), length))
			var part := float(PART_OF[i]) if i < PART_OF.size() else 0.0
			base += _capsule_into(st, float(pr[1]), float(pr[2]), length, base, i, Vector2(part, float(pr[0])))
			_skin.add_bind(i, Transform3D.IDENTITY)
		_body_mesh = st.commit()
		_data = parsed
	return _data


## The level sheet's own poses (bones2d.json: every frame of every 2D animation, its own frame counts and the ones the
## map hasn't - carrying along, dances turned to the front), as data() has the map's: {anims, frames}.
static var _level: Dictionary = {}


static func level_data() -> Dictionary:
	if _level.is_empty():
		var b := CostumeExtras2D.bones()
		var sheet: Dictionary = Art.atlas().get("chars2d", {}).get("anims", {})
		var anims := {}
		for a: String in b.get("anims", {}):
			var row: Array = b.anims[a]
			var info: Array = sheet.get(a, [0, 1, 8, true])
			anims[a] = [int(row[0]), int(row[1]), float(info[2]), bool(info[3])]
		var frames: Array[PackedVector3Array] = []
		for f: Array in b.get("frames", []):
			var ends := PackedVector3Array()
			for j in range(0, f.size(), 3):
				ends.append(Vector3(f[j], f[j + 1], f[j + 2]))
			frames.append(ends)
		_level = {"anims": anims, "frames": frames}
	return _level


## Whether this machine draws players as 3D figures: Settings' "Player models"
## (Auto = 3D unless watch() found it too slow), never headless.
static func wanted() -> bool:
	var mode := str(Session.settings.get("models", "auto"))
	if mode == "pixel" or DisplayServer.get_name() == "headless" and not _probe_rigs() or data().is_empty():
		return false
	return mode == "3d" or not Session.rig_fallback


## (the perf probes, headless: `-- --rigs` builds the figures anyway, to measure them)
static func _probe_rigs() -> bool:
	return OS.get_cmdline_user_args().has("--rigs")


## A scene with rigs starts: watch() measures it from now.
static func watch_start() -> void:
	_watch_t = 0.0
	_watch_sum = 0.0
	_watch_n = 0


## Called every frame while rigs are drawn; true once (on Auto) when the frames
## were too slow on average: Session.rig_fallback is set, and the caller goes
## back to the sprites.
static func watch(delta: float) -> bool:
	var window: Array = [2.5, 6.0] if OS.has_feature("web") else WATCH
	var slow := 1.0 / 40.0 if OS.has_feature("web") else SLOW
	if str(Session.settings.get("models", "auto")) != "auto" or _watch_t > window[1]:
		return false
	if OS.has_feature("web") and not Session.phone_web():
		return false  # (a computer's browser keeps the 3D players: the swap only made it look worse there)
	_watch_t += delta
	if _watch_t > window[0]:
		# (a frame past 50 ms is a one-off hitch: the browser building a shader, something loading.
		# It counts as 50 ms, so a few hitches don't send a fast machine back to the pixel players)
		_watch_sum += minf(delta, 0.05)
		_watch_n += 1
	if _watch_t <= window[1] or _watch_n == 0 or _watch_sum / _watch_n <= slow:
		return false
	Session.rig_fallback = true
	print("RigModel: %.1f ms a frame with 3D players: back to pixel ones" % (_watch_sum / _watch_n * 1000.0))
	return true


## A tapered capsule along +y from 0 (radius r1) to `length` (radius r2): two
## spheres joined by the cone that touches both (make_figures.py's round cone).
static func _capsule(r1: float, r2: float, length: float) -> ArrayMesh:
	const SEG := 14
	const STEPS := 7
	var phi := asin(clampf((r1 - r2) / length, -1.0, 1.0)) if length > 0.01 else 0.0
	var prof: Array[Vector3] = []  # radius, y, angle
	for i in STEPS + 1:
		var th := lerpf(-PI * 0.5, phi, float(i) / STEPS)
		prof.append(Vector3(r1 * cos(th), r1 * sin(th), th))
	for i in STEPS + 1:
		var th := lerpf(phi, PI * 0.5, float(i) / STEPS)
		prof.append(Vector3(r2 * cos(th), length + r2 * sin(th), th))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in prof:
		for k in SEG + 1:
			var a := TAU * k / SEG
			st.set_normal(Vector3(cos(p.z) * cos(a), sin(p.z), cos(p.z) * sin(a)))
			st.set_uv(Vector2(clampf(p.y / length, 0.0, 1.0) if length > 0.01 else 0.5, 0.0))  # (how far along: costumes)
			st.add_vertex(Vector3(p.x * cos(a), p.y, p.x * sin(a)))
	for j in prof.size() - 1:
		for k in SEG:
			var v := j * (SEG + 1) + k
			var w := v + SEG + 1
			st.add_index(v)
			st.add_index(v + 1)
			st.add_index(w)
			st.add_index(v + 1)
			st.add_index(w + 1)
			st.add_index(w)
	return st.commit()


## One capsule (as _capsule) added to the whole figure's mesh `st`, rigid on bone `bone`, `tag` (part, limb
## group) in UV2; its vertices numbered from `base`. Returns how many vertices it added.
static func _capsule_into(st: SurfaceTool, r1: float, r2: float, length: float, base: int, bone: int, tag: Vector2) -> int:
	const SEG := 14
	const STEPS := 7
	var phi := asin(clampf((r1 - r2) / length, -1.0, 1.0)) if length > 0.01 else 0.0
	var prof: Array[Vector3] = []
	for i in STEPS + 1:
		var th := lerpf(-PI * 0.5, phi, float(i) / STEPS)
		prof.append(Vector3(r1 * cos(th), r1 * sin(th), th))
	for i in STEPS + 1:
		var th := lerpf(phi, PI * 0.5, float(i) / STEPS)
		prof.append(Vector3(r2 * cos(th), length + r2 * sin(th), th))
	var bones := PackedInt32Array([bone, 0, 0, 0])
	var weights := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	for p in prof:
		for k in SEG + 1:
			var a := TAU * k / SEG
			st.set_normal(Vector3(cos(p.z) * cos(a), sin(p.z), cos(p.z) * sin(a)))
			st.set_uv(Vector2(clampf(p.y / length, 0.0, 1.0) if length > 0.01 else 0.5, 0.0))
			st.set_uv2(tag)
			st.set_bones(bones)
			st.set_weights(weights)
			st.add_vertex(Vector3(p.x * cos(a), p.y, p.x * sin(a)))
	for j in prof.size() - 1:
		for k in SEG:
			var v := base + j * (SEG + 1) + k
			var w := v + SEG + 1
			st.add_index(v)
			st.add_index(v + 1)
			st.add_index(w)
			st.add_index(v + 1)
			st.add_index(w + 1)
			st.add_index(w)
	return prof.size() * (SEG + 1)


## The outline hull shader (for a glow round the figure: MapPlayer's team glow).
static func hull_shader() -> Shader:
	if _hull == null:
		_hull = Shader.new()
		_hull.code = HULL
	return _hull


## The look `index`'s material for a context: the shaded capsule, then the ink
## hull, then the white rim (next_pass).
static func material(index: int, p_context: Context, p_unit := 1.0, p_costume := "") -> ShaderMaterial:
	var hatch := Styles.of("players") == "ink"  # (Medium: the figure hand-drawn, as the ink sheets are)
	var key := [index, p_context, p_unit, p_costume, Styles.ink("players"), hatch]
	if _materials.has(key):
		return _materials[key]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
		_hull = Shader.new()
		_hull.code = HULL
		Session.look_changed.connect(_on_look_changed)
	var o: Array = OUTLINE[p_context]
	var m := ShaderMaterial.new()
	m.shader = _shader
	var ink := ShaderMaterial.new()
	ink.shader = _hull
	ink.set_shader_parameter(&"width", o[0])
	ink.set_shader_parameter(&"push", o[2] * p_unit)
	var rim := ShaderMaterial.new()
	rim.shader = _hull
	rim.set_shader_parameter(&"color", Color.WHITE)  # (_apply sets the outline colours per look)
	rim.set_shader_parameter(&"width", o[1])
	rim.set_shader_parameter(&"push", o[3] * p_unit)
	m.next_pass = ink
	ink.next_pass = rim
	if Styles.ink("players"):
		rim.next_pass = _outer_hull(o, p_unit)
	_apply(m, Session.look(index))
	SpriteLibrary.apply_costume(m, p_costume, {}, true)
	m.set_shader_parameter(&"ink_hatch", hatch)
	m.set_shader_parameter(&"hatch_ink", INK_PLUM)
	_materials[key] = m
	return m


## Ink style: a third hull outside the white one, ink again (the outline sandwich).
static func _outer_hull(o: Array, p_unit: float) -> ShaderMaterial:
	var outer := ShaderMaterial.new()
	outer.shader = _hull
	outer.set_shader_parameter(&"color", INK_PLUM)
	outer.set_shader_parameter(&"width", o[1] + (o[1] - o[0]) * 1.15)
	outer.set_shader_parameter(&"push", (o[3] + 2.0) * p_unit)
	return outer


## The gear material for a context, outlined like the body.
static func gear_material(p_context: Context, p_unit := 1.0) -> ShaderMaterial:
	var key := ["gear", p_context, p_unit, Styles.ink("players")]
	if _materials.has(key):
		return _materials[key]
	material(0, p_context, p_unit)  # (makes the shaders)
	var o: Array = OUTLINE[p_context]
	var s := Shader.new()
	s.code = GEAR_SHADER
	var m := ShaderMaterial.new()
	m.shader = s
	var ink := ShaderMaterial.new()
	ink.shader = _hull
	ink.set_shader_parameter(&"width", o[0])
	ink.set_shader_parameter(&"push", o[2] * p_unit)
	ink.set_shader_parameter(&"color", INK_PLUM if Styles.ink("players") else Color(0.05, 0.04, 0.08))
	var rim := ShaderMaterial.new()
	rim.shader = _hull
	rim.set_shader_parameter(&"color", SpriteLibrary.WHITE_LINE if Styles.ink("players") else Color.WHITE)
	rim.set_shader_parameter(&"width", o[1])
	rim.set_shader_parameter(&"push", o[3] * p_unit)
	m.next_pass = ink
	ink.next_pass = rim
	if Styles.ink("players"):
		rim.next_pass = _outer_hull(o, p_unit)
		(rim.next_pass as ShaderMaterial).set_shader_parameter(&"color", INK_PLUM)
	_materials[key] = m
	return m


## The gear material in one colour (shared by every piece that colour: the outlines stay one set).
static func gear_tinted(p_context: Context, p_unit: float, c: Color, metal := false, glow := false) -> ShaderMaterial:
	var key := ["gear_tint", p_context, p_unit, Styles.ink("players"), c.to_rgba32(), metal, glow]
	if _materials.has(key):
		return _materials[key]
	var base := gear_material(p_context, p_unit)
	var m := ShaderMaterial.new()
	m.shader = base.shader
	m.next_pass = base.next_pass
	m.set_shader_parameter(&"tint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter(&"metal", 1.0 if metal else 0.0)
	m.set_shader_parameter(&"glow", 1.0 if glow else 0.0)
	_materials[key] = m
	return m


## One raised band round a capsule, t0..t1 along it, with rounded edges.
static func _band(r1: float, r2: float, length: float, t0: float, t1: float, extra: float) -> ArrayMesh:
	const SEG := 18
	var y0 := t0 * length
	var y1 := maxf(t1 * length, y0 + 0.4)
	var edge := minf(extra, (y1 - y0) * 0.4)
	var rad := func(y: float) -> float: return lerpf(r1, r2, clampf(y / maxf(length, 0.01), 0.0, 1.0)) + 0.05
	var prof: Array[Vector3] = [Vector3(rad.call(y0) - 0.1, y0, -1.0), Vector3(rad.call(y0) + extra * 0.7, y0, -0.7),
		Vector3(rad.call(y0 + edge) + extra, y0 + edge, 0.0), Vector3(rad.call(y1 - edge) + extra, y1 - edge, 0.0),
		Vector3(rad.call(y1) + extra * 0.7, y1, 0.7), Vector3(rad.call(y1) - 0.1, y1, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in prof:
		for k in SEG + 1:
			var a := TAU * k / SEG
			st.set_normal(Vector3(cos(a), p.z, sin(a)).normalized())
			st.add_vertex(Vector3(p.x * cos(a), p.y, p.x * sin(a)))
	for j in prof.size() - 1:
		for k in SEG:
			var v := j * (SEG + 1) + k
			var w := v + SEG + 1
			st.add_index(v)
			st.add_index(v + 1)
			st.add_index(w)
			st.add_index(v + 1)
			st.add_index(w + 1)
			st.add_index(w)
	return st.commit()


## A cape: hangs down -y from the top edge, wider at the hem, curved round the back.
static func _cape_mesh(width: float, length: float) -> ArrayMesh:
	const ROWS := 8
	const COLS := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ROWS + 1:
		var v := float(r) / ROWS
		for c in COLS + 1:
			var u := float(c) / COLS * 2.0 - 1.0
			var w := width * (0.28 + 0.42 * smoothstep(0.0, 0.5, v))  # (gathered at the shoulders, falling open)
			var fold := sin(u * 9.0) * v * 0.9  # cloth folds, deeper toward the hem
			st.set_normal(Vector3(-1.0, 0.0, u * 0.5 + cos(u * 9.0) * v * 0.9).normalized())
			# (falling back from the shoulders as it hangs - the 2D cape's flare, CostumeExtras2D._cape - so it reads
			# as the same cape side-on)
			st.add_vertex(Vector3(u * u * 1.6 - v * 2.4 - v * v * width * 0.45 - fold, -v * length, u * w))
	for r in ROWS:
		for c in COLS:
			var i := r * (COLS + 1) + c
			var j := i + COLS + 1
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(j)
			st.add_index(i + 1)
			st.add_index(j + 1)
			st.add_index(j)
	return st.commit()


static var _unit_sphere: SphereMesh
static var _unit_box: BoxMesh
static var _unit_cone: CylinderMesh


## One piece of Costumes.gear() on capsule `i`, as a child of it (local x forward,
## y up the capsule, z to the side), `flip`: the mirror image across the body.
func _add_piece(i: int, g: Dictionary, flip: float) -> void:
	if _unit_sphere == null:
		_unit_sphere = SphereMesh.new()
		_unit_sphere.radius = 1.0
		_unit_sphere.height = 2.0
		_unit_box = BoxMesh.new()
		_unit_cone = CylinderMesh.new()
		_unit_cone.top_radius = 0.0
		_unit_cone.bottom_radius = 1.0
		_unit_cone.height = 1.0
	var pr: Array = data().prims[i]
	var r1 := float(pr[1])
	var r2 := float(pr[2])
	var length: float = data().frames[0][i * 2].distance_to(data().frames[0][i * 2 + 1])
	var mi := MeshInstance3D.new()
	var kind := str(g.kind)
	var size: Vector3 = g.get("size", Vector3.ONE)
	var at := Vector3(float(g.get("forward", 0.0)), float(g.t) * length, float(g.get("side", 0.0)) * flip)
	var basis := Basis.IDENTITY
	match kind:
		"band":
			mi.mesh = _band(r1, r2, length, float(g.t), float(g.t1), float(g.extra))
			at = Vector3.ZERO
		"sphere":
			mi.mesh = _unit_sphere
			basis = Basis.from_scale(size)
		"box":
			mi.mesh = _unit_box
			basis = Basis.from_scale(size)
		"cone":
			mi.mesh = _unit_cone
			var dir := Vector3.UP
			match str(g.get("aim", "")):
				"back": dir = Vector3(-1.0, -0.25, 0.0).normalized()
				"front": dir = Vector3(1.0, -0.1, 0.0).normalized()
				"out": dir = Vector3(0.0, 0.5, flip).normalized()
				"down": dir = Vector3.DOWN
			var turn := Basis(Quaternion(Vector3.UP, dir)) if dir.y > -0.999 else Basis(Vector3.RIGHT, PI)
			basis = turn * Basis.from_scale(Vector3(size.x, size.y, size.z))
			at += turn * Vector3(0.0, size.y * 0.5, 0.0)
		"cape":
			mi.mesh = _cape_mesh(size.x, size.y)
	mi.transform = Transform3D(basis, at)
	mi.material_override = gear_tinted(context, unit, g.colour, bool(g.get("metal", false)), bool(g.get("glow", false)))
	mi.ignore_occlusion_culling = true  # (drawn when the body is: see set_hat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if context == Context.MAP and _shadows_on \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts[i].add_child(mi)
	_gear.append(mi)


## A 3D hat on the figure's head (Hats.mesh_3d; -1 takes it off). It rides the head capsule, so it
## turns and bobs with every pose.
func set_hat(i: int) -> void:
	hat = i
	if _hat_mesh != null:
		_hat_mesh.queue_free()
		_hat_mesh = null
	var pieces := Hats.parts_3d(i)
	var head := PART_OF.find(Costumes.HEAD)
	if pieces.is_empty() or head < 0 or head >= _parts.size():
		return
	var d := data()
	var length: float = d.frames[0][head * 2].distance_to(d.frames[0][head * 2 + 1])
	var top := float(d.prims[head][2])  # (the radius at the head's top end)
	_hat_mesh = Node3D.new()
	_hat_mesh.position = Vector3(0.0, length + top * 1.05, 0.0)
	_hat_mesh.scale = Vector3.ONE * HAT_SCALE
	# (the head capsule leans back by design; the 2D hats take that lean off - make_figures.py _REST_TILT - so a hat
	# sits level on an upright head, tipping only as the head tips in a pose. The same here.)
	var rest: Vector3 = d.frames[0][head * 2 + 1] - d.frames[0][head * 2]
	_hat_mesh.rotation.z = -atan2(-rest.x, rest.y)
	for pc: Array in pieces:  # each piece in the costumes' style: toon shaded, ink lined, its own colour
		var mi := MeshInstance3D.new()
		mi.mesh = pc[0]
		mi.material_override = gear_tinted(context, unit, Color.WHITE)  # (its colours are in its vertices: Hats.parts_3d)
		# (the island's ground occluder sits just under the sea's surface: a small piece under the water was
		# occlusion-culled from above while the body - its custom_aabb far taller - still drew, so hats and gear
		# vanished on a swimmer. They ride the body: drawn whenever it is.)
		mi.ignore_occlusion_culling = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if context == Context.MAP and _shadows_on \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hat_mesh.add_child(mi)
	_parts[head].add_child(_hat_mesh)


## Dresses the figure in its costume's gear.
func _build_gear() -> void:
	for mi in _gear:
		mi.queue_free()
	_gear.clear()
	if costume == "":
		return
	for g: Dictionary in Costumes.gear(costume):
		var seen := 0
		for i in _parts.size():
			if i >= PART_OF.size() or PART_OF[i] != int(g.part):
				continue
			if i == 1 and int(g.part) == 5:
				continue  # (the hips are two capsules: gear goes on the first)
			seen += 1
			if bool(g.get("mirror", false)) and PART_OF[i] <= 5:
				_add_piece(i, g, 1.0)
				_add_piece(i, g, -1.0)
			else:
				_add_piece(i, g, 1.0)


static func _apply(m: ShaderMaterial, look: Dictionary) -> void:
	SpriteLibrary.apply_look(m, look)
	# the outlines: the ink hull hugs the body, the wider rim hull sits outside it (ink style: then ink)
	var lines := SpriteLibrary.outline_colors(look)
	var pass_ := m.next_pass as ShaderMaterial
	for c in lines:  # ink hugging the body, the white rim, and (ink style) the outer ink
		if pass_ == null:
			break
		pass_.set_shader_parameter(&"color", c)
		pass_ = pass_.next_pass as ShaderMaterial


static func _on_look_changed(index: int) -> void:
	for key: Array in _materials:
		if int(key[0]) == index:
			_apply(_materials[key], Session.look(index))


func set_look(index: int) -> void:
	color = index
	if _body != null:
		_body.material_override = material(index, context, unit, costume)


## Puts a costume (Costumes id, "" none) on the figure.
func set_costume(id: String) -> void:
	costume = id
	set_look(color)
	_build_gear()


## Stands the rig in `anim`'s `frame` (map animation names; the level ones are
## among them), `t` of the way (0..1) to the next frame.
## Power-up gear worn on the joints (PowerLooks.gear_of: [[GearModels key, anchor]...]), and how far the
## figure stands up on it (spring shoes, moon boots: `lift` rig units). `anim`: the gear's own ("fly": the
## jetpack's flame, the wings beating).
var _wear: Dictionary = {}     # "model@anchor" -> [BossModel...]
var _wear_list: Array = []
var lift := 0.0
var gear_anim := "idle"
## Hands put on something (rig space, feet at 0, facing +x): [+z hand, -z hand], or [] for the pose's own.
## A held prop's sides, overhead or down at the ground as it's picked up (MapPlayer sets it each frame).
var grip: Array = []


func set_gear(list: Array, p_lift := 0.0, anim := "idle") -> void:
	lift = p_lift
	gear_anim = anim
	if list == _wear_list:
		return
	_wear_list = list.duplicate()
	for k: String in _wear:
		for m: Node in _wear[k]:
			m.queue_free()
	_wear.clear()
	for row: Array in list:
		var n := 2 if str(row[1]) in ["feet", "hands"] else 1
		var made: Array = []
		for i in n:
			var m := BossModel.new(str(row[0]))
			add_child(m)
			for gi: Node in m.find_children("*", "GeometryInstance3D", true, false):  # (as set_hat's pieces)
				(gi as GeometryInstance3D).ignore_occlusion_culling = true
			made.append(m)
		_wear["%s@%s" % [row[0], row[1]]] = made


## The joints the gear fastens to, from a pose's capsule ends (rig units): each foot's sole (x along the
## foot), each hand (y up what it holds: square to the forearm, ahead of it), the middle of the back and the
## right shoulder (x the way the body faces). "hand" is the hand nearer the camera (+z).
static func joints(ends: PackedVector3Array) -> Dictionary:
	var out := {}
	if ends.size() < 36:
		return out
	for k in 2:
		var a := ends[16 + k * 6]
		var b := ends[17 + k * 6]
		var x := b - a
		x = x.normalized() if x.length_squared() > 1e-6 else Vector3.RIGHT
		var z := x.cross(Vector3.UP)
		z = z.normalized() if z.length_squared() > 1e-6 else Vector3.BACK
		var y := z.cross(x).normalized()
		out["foot%d" % k] = Transform3D(Basis(x, y, z), (a + b) * 0.5 - y * 1.35)
		var ha := ends[28 + k * 6]
		var hb := ends[29 + k * 6]
		var d := ends[27 + k * 6] - ends[26 + k * 6]  # (the forearm: elbow to wrist)
		d = d.normalized() if d.length_squared() > 1e-6 else Vector3.DOWN
		var up := Vector3(-d.y, d.x, 0.0).normalized()
		if up.length_squared() < 1e-6:
			up = Vector3.UP
		var hz := Vector3.BACK
		out["hand%d" % k] = Transform3D(Basis(up.cross(hz), up, hz), (ha + hb) * 0.5)
	out["hand"] = out.hand0 if out.hand0.origin.z >= out.hand1.origin.z else out.hand1
	var spine := ends[7] - ends[6]
	var front := Vector3(spine.y, -spine.x, 0.0).normalized() if spine.length_squared() > 1e-6 else Vector3.RIGHT
	var sy := spine.normalized() if spine.length_squared() > 1e-6 else Vector3.UP
	var sz := front.cross(sy).normalized()
	out["back"] = Transform3D(Basis(front, sy, sz), ends[6].lerp(ends[7], 0.25) - front * 4.6)
	out["shoulder"] = Transform3D(Basis(front, Vector3.UP, front.cross(Vector3.UP).normalized()), ends[7] + Vector3(0, -0.6, 3.8) - front * 0.4)
	return out


func _place_gear() -> void:
	if _wear.is_empty():
		return
	var j := joints(_ends)
	for key: String in _wear:
		var anchor := key.get_slice("@", 1)
		var list: Array = _wear[key]
		for i in list.size():
			var m: BossModel = list[i]
			var name_ := anchor
			match anchor:
				"feet": name_ = "foot%d" % i
				"hands": name_ = "hand%d" % i
			if not j.has(name_):
				continue
			m.transform = (j[name_] as Transform3D).scaled_local(Vector3.ONE * m.base_scale)
			m.play(gear_anim, 1.0 / 60.0)


## In a 2D level (RigStage): `frame` is the level sheet's, so the pose is too (level_data).
var level_poses := false


func pose(anim: String, frame: int, t := 0.0) -> void:
	if hold:
		return
	if costume != "" and is_inside_tree():  # (a costume's front panels follow the way the figure faces)
		if _body != null:
			_body.set_instance_shader_parameter(&"forward", global_basis.x.normalized())
	var d := data()
	if d.is_empty():
		return
	if level_poses and not anim.begins_with("dance_") and level_data().anims.has(anim):  # (a dance is turned by its stage)
		d = level_data()
	var a: Array = d.anims.get(anim, d.anims.idle)
	var n := int(a[1])
	var f := clampi(frame, 0, n - 1)
	var g := f + 1
	if g >= n:
		g = 0 if bool(a[3]) else n - 1
	var f0: PackedVector3Array = d.frames[int(a[0]) + f]
	var f1: PackedVector3Array = d.frames[int(a[0]) + g]
	_ends.resize(f0.size())
	for j in f0.size():
		_ends[j] = f0[j].lerp(f1[j], t) + Vector3(0, lift, 0)  # (stood up on spring shoes, moon boots)
	if grip.size() == 2:
		grip_arm(_ends, 0, grip[0], Vector3(-0.2, -0.6, 1.0))
		grip_arm(_ends, 1, grip[1], Vector3(-0.2, -0.6, -1.0))
	var spine := _ends[7] - _ends[6]  # (chest to neck: the body's front is a right angle from it)
	var front := Vector3(spine.y, -spine.x, 0.0).normalized() if spine.length_squared() > 1e-6 else Vector3.RIGHT
	for i in _parts.size():
		var pa := _ends[i * 2]
		var dir := _ends[i * 2 + 1] - pa
		var b := Basis.IDENTITY
		if dir.length_squared() > 1e-6:
			# y up the capsule, x as near the body's front as it'll go (gear stays the right way round)
			dir = dir.normalized()
			var x := front - dir * front.dot(dir)
			if x.length_squared() < 1e-4:
				x = Vector3.BACK.cross(dir)
			x = x.normalized()
			b = Basis(x, dir, x.cross(dir))
		if _parts[i].get_child_count() > 0:  # (a part's holder moves only when it carries gear or the hat)
			_parts[i].transform = Transform3D(b, pa)
		_skeleton.set_bone_pose_position(i, pa)
		_skeleton.set_bone_pose_rotation(i, b.get_rotation_quaternion())
	_place_gear()


## The figure's own cast shadow on or off (the islands turn it off with a crowd: each one is ~4 more draw calls - a
## pass per shadow split - and the blob shadow under every player stays). Presentation only.
func set_cast_shadow(on: bool) -> void:
	if _body == null:
		return
	if on == _shadows_on:
		return
	_shadows_on = on
	var want := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and context == Context.MAP 		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.cast_shadow = want
	for g in _gear:  # (the costume's pieces and the hat with it)
		if is_instance_valid(g):
			g.cast_shadow = want
	if _hat_mesh != null:
		for mi in _hat_mesh.get_children():
			(mi as GeometryInstance3D).cast_shadow = want


## A pose's capsule ends without a figure (where the 2D sprites' gear goes: PowerLooks.Looks2D).
## `level`: `frame` is the level sheet's (level_data), else the map's.
static func ends_of(anim: String, frame: int, t := 0.0, p_lift := 0.0, level := false) -> PackedVector3Array:
	var d := data()
	if level and level_data().anims.has(anim):
		d = level_data()
	var out := PackedVector3Array()
	if d.is_empty():
		return out
	var a: Array = d.anims.get(anim, d.anims.idle)
	var n := int(a[1])
	var f := clampi(frame, 0, n - 1)
	var g := f + 1
	if g >= n:
		g = 0 if bool(a[3]) else n - 1
	var f0: PackedVector3Array = d.frames[int(a[0]) + f]
	var f1: PackedVector3Array = d.frames[int(a[0]) + g]
	out.resize(f0.size())
	for k in f0.size():
		out[k] = f0[k].lerp(f1[k], t) + Vector3(0, p_lift, 0)
	return out


## Which limbs are behind the body as seen from `toward_camera` (a direction in
## this rig's space): those are drawn a shade darker, like the sprites.
func face_camera(toward_camera: Vector3) -> void:
	var centre: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var count := PackedInt32Array([0, 0, 0, 0, 0])
	for i in _parts.size():
		centre[_group[i]] += (_ends[i * 2] + _ends[i * 2 + 1]) * 0.5
		count[_group[i]] += 1
	var body := centre[0] / maxi(count[0], 1)
	for g in range(1, 5):
		var behind := ((centre[g] / maxi(count[g], 1)) - body).dot(toward_camera) < -1.8
		if bool(_far[g]) != behind or count[g] == 0:
			_far[g] = int(behind)
			_body.set_instance_shader_parameter(&"far_groups", Vector4(_far[1], _far[2], _far[3], _far[4]))


## Fades the figure out (0 = solid, 1 = gone): the map's beams.
func fade(k: float) -> void:
	if _body != null:
		_body.transparency = k
	for mi in _gear:
		mi.transparency = k
