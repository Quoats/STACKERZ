class_name MapTags extends MeshInstance3D
## Every player's name tag on an island (or a 3D level, a party game) as one mesh: one draw call, not two each.
## Their blob shadows too: one MultiMesh, one draw call, not one each.
##
## Each MapPlayer keeps its Label3D tag (its text, colour, height and visibility are still set there: stacking,
## the inventory, a team), only no camera draws it (layers 0). Here each tag's words are drawn once into an
## atlas (a SubViewport that re-renders only when a new name or colour turns up), and every frame each shown
## tag becomes a quad at the tag's spot; the shader turns it to face the camera and keeps it the same size on
## screen, as a fixed-size billboard Label3D does - in every split-screen view at once. A stack's names and a team's
## underline are part of the same picture, so they sit right in every view.
## The names show through the land and everything on it (but not in a party game: no seeing who hides where), full and
## bright where that view's looking, dimmer toward its edges. Drawing only: nothing here touches the game.

const SCALE := 2                 # the atlas is drawn this many times the tag's size (sharp on a phone's screen)
const ATLAS_W := 1024
const PAD := 2
const BAR := 10                  # the room under a name (and over it) for a team's underline, in the atlas

var map: Node
var _vp: SubViewport
var _ink: Control
var _mat: ShaderMaterial
var _mesh := ArrayMesh.new()
var _entries: Dictionary = {}    # "text|colour" -> [Rect2 in the atlas, frame it's drawn from on]
var _order: Array = []           # [[text, colour, Rect2]] as drawn into the atlas
var _shelf := Vector2i.ZERO      # the next free spot (x, y) and...
var _row_h := 0                  # ...the current row's height
var _font: Font
var _size := 20
var _outline := 9
var _shadows: MultiMeshInstance3D
var _through := true             # the names show through the world


func _init(p_map: Node) -> void:
	map = p_map
	name = "Tags"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # (the shader moves the corners: never culled)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.size = Vector2i(ATLAS_W, 64)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(_vp)
	_ink = Control.new()
	_ink.draw.connect(_draw_atlas)
	_vp.add_child(_ink)
	_mat = ShaderMaterial.new()
	_mat.shader = _shader()
	_mat.set_shader_parameter(&"atlas", _vp.get_texture())
	_mat.render_priority = 10
	mesh = _mesh
	material_override = _mat
	_shadows = MultiMeshInstance3D.new()
	_shadows.name = "Shadows"
	_shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadows.custom_aabb = custom_aabb
	_shadows.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # (placed each frame, where they're drawn)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	_shadows.multimesh = mm
	_shadows.material_override = MapPlayer._shadow_material()
	add_child(_shadows)


## Each player's blob shadow (MapPlayer still places it, sizes it and says whether it shows): drawn here, all at once.
func _place_shadows() -> void:
	var mm := _shadows.multimesh
	var pl: Array = map.get("players")
	if mm.instance_count < pl.size():
		mm.instance_count = pl.size() + 8
	var n := 0
	for p: MapPlayer in pl:
		var sh := p.shadow
		if sh == null or not is_instance_valid(sh):
			continue
		sh.layers = 0  # (drawn here)
		if not sh.is_visible_in_tree():
			continue
		mm.set_instance_transform(n, sh.get_global_transform_interpolated())
		n += 1
	mm.visible_instance_count = n


func _process(_delta: float) -> void:
	_place_shadows()
	var f := Engine.get_process_frames()
	var through: bool = map.get("game") == null
	if through != _through:
		_through = through
		_mat.shader = _shader(through)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corners := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p: MapPlayer in map.get("players"):
		var t := p.tag
		if t == null or not is_instance_valid(t):
			continue
		if t.layers != 0:
			if _font == null:
				_font = t.font if t.font != null else ThemeDB.fallback_font
				_size = t.font_size
				_outline = t.outline_size
				_mat.set_shader_parameter(&"pixel_size", t.pixel_size / SCALE)
			t.layers = 0  # (drawn here from now on)
		var stack: bool = not p.stack_names.is_empty()
		if t.text == "" or not (p.is_visible_in_tree() if stack else t.is_visible_in_tree()):
			continue
		var key: String = (p.stack_name_signature if stack else t.text) + "|" + t.modulate.to_html() 
		var bars := PackedColorArray()
		if stack:  # (their teams' colours under the names, a stretch of each)
			var q := p
			while q != null:
				if q.tag_bar.a > 0.0 and not bars.has(q.tag_bar):
					bars.append(q.tag_bar)
				q = q.carried
		elif p.tag_bar.a > 0.0:
			bars.append(p.tag_bar)
		for c in bars:
			key += "|" + c.to_html()
		var e: Variant = _entries.get(key)
		if e == null:
			e = _add(key, p.stack_names if stack else [{text = t.text, color = t.modulate, outline = Color.BLACK, outline_size = _outline}], bars)
		if f < int(e[1]):
			continue  # (its words go into the atlas this frame: shown from the next)
		var r: Rect2 = e[0]
		var at := t.get_global_transform_interpolated().origin  # (where the figure's drawn: physics interpolation)
		var half := r.size * 0.5
		var base := verts.size()
		for k in 4:
			var cx := -1.0 if k == 0 or k == 3 else 1.0
			var cy := 1.0 if k < 2 else -1.0
			verts.append(at)
			corners.append(Vector2(cx * half.x, cy * half.y))
			uvs.append(Vector2(r.position.x + (0.0 if cx < 0.0 else r.size.x), r.position.y + (0.0 if cy > 0.0 else r.size.y))
				/ Vector2(_vp.size))
			cols.append(Color(1, 1, 1, t.modulate.a))
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	_mesh.clear_surfaces()
	if idx.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = corners
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## A new name (or colour) into the atlas: on the shelf, or the atlas started again when it's full.
func _add(key: String, words: Array, bars: PackedColorArray) -> Array:
	if _entries.size() >= 96:  # (names come and go - stacks, renames: start again rather than grow for ever)
		_entries.clear()
		_order.clear()
		_shelf = Vector2i.ZERO
		_row_h = 0
	var s := _size * SCALE
	var o := _outline * SCALE
	var long := 0.0
	for d: Dictionary in words:
		long += _font.get_string_size(str(d.text).trim_prefix(Session.CROWN_MARK), HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		if str(d.text).begins_with(Session.CROWN_MARK):  # (the host: the lobby's crown before the name)
			long += _crown_w(s)
	var w := ceili(long) + o + PAD * 2
	var h := ceili(_font.get_height(s)) + o + PAD * 2 + (BAR * 2 if not bars.is_empty() else 0)  # (the name stays in the middle)
	w = mini(w, ATLAS_W)
	if _shelf.x + w > ATLAS_W:
		_shelf = Vector2i(0, _shelf.y + _row_h)
		_row_h = 0
	var r := Rect2(_shelf.x, _shelf.y, w, h)
	_shelf.x += w
	_row_h = maxi(_row_h, h)
	var need := ceili((_shelf.y + _row_h) / 64.0) * 64
	if need > _vp.size.y:
		_vp.size = Vector2i(ATLAS_W, need)
		for e: Array in _entries.values():  # (a bigger atlas: every tag's UVs change, and it's drawn again)
			e[1] = Engine.get_process_frames() + 1
	var e := [r, Engine.get_process_frames() + 1]
	_entries[key] = e
	_order.append([words, bars, r])
	_ink.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return e


func _draw_atlas() -> void:
	if _font == null:
		return
	var s := _size * SCALE
	var o := _outline * SCALE
	for d: Array in _order:
		var r: Rect2 = d[2]
		var bars: PackedColorArray = d[1]
		var at := Vector2(r.position.x + PAD + o * 0.5, r.position.y + PAD + o * 0.5 + _font.get_ascent(s) + (BAR if not bars.is_empty() else 0))
		for k in bars.size():
			var long := (r.size.x - PAD * 2) / bars.size()
			var under := Rect2(r.position.x + PAD + long * k, r.end.y - BAR - 2, long, BAR)
			_ink.draw_rect(under, Session.team_edge(bars[k]))
			_ink.draw_rect(under.grow(-2.0), bars[k])
		for w: Dictionary in d[0]:
			var text := str(w.text)
			if text.begins_with(Session.CROWN_MARK):
				text = text.trim_prefix(Session.CROWN_MARK)
				var cw := _crown_w(s)
				var ch := cw * 8.0 / 11.0
				_ink.draw_texture_rect(Hud.host_crown(), Rect2(at.x, at.y - _font.get_ascent(s) * 0.5 - ch * 0.6, cw - s * 0.2, ch), false)
				at.x += cw
			_font.draw_string_outline(_ink.get_canvas_item(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, int(w.outline_size) * SCALE, w.outline)
			_font.draw_string(_ink.get_canvas_item(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, w.color)
			at.x += _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x


## The crown's room before a host's name (its width, with a little gap) at text size s.
func _crown_w(s: float) -> float:
	return s * 1.25


static var _shaders := {}   # shows through the world? -> Shader

static func _shader(through := true) -> Shader:
	if not _shaders.has(through):
		var sh := Shader.new()
		_shaders[through] = sh
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_premul_alpha, skip_vertex_transform, shadows_disabled, fog_disabled%s;
uniform sampler2D atlas : source_color, filter_linear;
uniform float pixel_size = 0.0004;
varying float look;   // 1 where this view looks, 0 at its edges
void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// in the world: a billboard of a set size (its size on the screen at the usual camera distance), but never too
	// small to read far off; a little toward the camera, so the player's own hat never cuts it
	bool deep = PROJECTION_MATRIX[3][3] == 0.0;
	vec2 on = c.xy * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) / (deep ? max(-c.z, 0.01) : 1.0);
	look = 1.0 - smoothstep(0.3, 1.0, length(on));
	float sc = PROJECTION_MATRIX[3][3] != 0.0 ? 1.0 / abs(PROJECTION_MATRIX[1][1]) : 14.0;
	sc *= deep ? max(1.0, -c.z / 24.0) : 1.0;
	c.xy += UV2 * pixel_size * sc;
	c.z += 0.3;
	VERTEX = c.xyz;
}
void fragment() {
	vec4 t = texture(atlas, UV);
	float a = COLOR.a * mix(0.55, 1.0, look);
	ALBEDO = t.rgb * a * mix(0.7, 1.15, look);
	ALPHA = t.a * a;
}
""" % (", depth_test_disabled" if through else "")
	return _shaders[through]
