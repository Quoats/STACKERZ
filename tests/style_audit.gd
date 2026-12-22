class_name StyleAudit

## Finds what didn't follow an art style switch: every texture drawn in a scene (sprites, billboards, icons,
## materials' albedo and shader textures, AtlasTextures' sheets) whose file is the other style's - an ink file
## left on screen with everything set to Pixel, or a pixel one with an ink twin left with everything on Ink.
## (The tests use it: map_test on an island, sim_test in a level.)


static func is_ink_path(path: String) -> bool:
	if path.get_file() in ["char_mat_ink.png", "mapchar_mat_ink.png"]:
		return false  # (the players' sheets: every style reads these, for the same outline rings - SpriteLibrary._sheet)
	return path.contains("/ink/") or path.get_file().get_basename().ends_with("_ink") or path.contains("_ink_") \
		or path.contains("chests_ink")


## The ink twin's path of a pixel file, if there is one ("" none).
static func ink_twin(path: String) -> String:
	if path == "" or is_ink_path(path):
		return ""
	var dir := path.get_base_dir()
	var base := path.get_file().get_basename()
	for cand: String in [dir + "/ink/" + base + ".png", dir + "/" + base + "_ink.png"]:
		if ResourceLoader.exists(cand):
			return cand
	if base == "chests":
		return "res://assets/gen/chests_ink.png"
	return ""


static func _path_of(tex: Texture2D) -> String:
	var t: Texture2D = tex
	while t is AtlasTexture and (t as AtlasTexture).atlas != null:
		t = (t as AtlasTexture).atlas
	return t.resource_path if t != null else ""


## [node path, texture file] for each texture under `root` that's in the wrong style: `want_ink` false finds
## ink files, true finds pixel files that have an ink twin. Generated textures (no file) are skipped.
static func stale(root: Node, want_ink: bool) -> Array:
	var out: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
			continue
		if n is Node3D and not (n as Node3D).is_visible_in_tree():
			continue
		for tex: Texture2D in _textures_of(n):
			var p := _path_of(tex)
			if p == "":
				continue
			var bad := is_ink_path(p) if not want_ink else ink_twin(p) != ""
			if bad:
				out.append([str(n.get_path()), p])
	return out


static func _textures_of(n: Node) -> Array:
	var out: Array = []
	if n is Sprite2D:
		out.append((n as Sprite2D).texture)
	elif n is Sprite3D:
		out.append((n as Sprite3D).texture)
	elif n is AnimatedSprite2D:
		var a := n as AnimatedSprite2D
		if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation) and a.sprite_frames.get_frame_count(a.animation) > 0:
			out.append(a.sprite_frames.get_frame_texture(a.animation, 0))
	elif n is AnimatedSprite3D:
		var a := n as AnimatedSprite3D
		if a.sprite_frames != null and a.sprite_frames.has_animation(a.animation) and a.sprite_frames.get_frame_count(a.animation) > 0:
			out.append(a.sprite_frames.get_frame_texture(a.animation, 0))
	elif n is TextureRect:
		out.append((n as TextureRect).texture)
	elif n is Button:
		out.append((n as Button).icon)
	if n is GeometryInstance3D:
		var m := (n as GeometryInstance3D).material_override
		if m is StandardMaterial3D:
			out.append((m as StandardMaterial3D).albedo_texture)
		elif m is ShaderMaterial:
			for prop: Dictionary in (m as ShaderMaterial).shader.get_shader_uniform_list() if (m as ShaderMaterial).shader != null else []:
				var v: Variant = (m as ShaderMaterial).get_shader_parameter(prop.name)
				if v is Texture2D:
					out.append(v)
	if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
		var sm := (n as CanvasItem).material as ShaderMaterial
		if sm.shader != null:
			for prop: Dictionary in sm.shader.get_shader_uniform_list():
				var v: Variant = sm.get_shader_parameter(prop.name)
				if v is Texture2D:
					out.append(v)
	return out.filter(func(t: Variant) -> bool: return t is Texture2D)


## The distinct files of `rows` (stale()), with how many nodes show each: for a short report.
static func summary(rows: Array) -> String:
	var count := {}
	var where := {}
	for r: Array in rows:
		count[r[1]] = int(count.get(r[1], 0)) + 1
		if not where.has(r[1]):
			where[r[1]] = str(r[0]).get_file()
	var parts: Array[String] = []
	for p: String in count:
		parts.append("%s x%d (%s)" % [p.get_file(), count[p], where[p]])
	return ", ".join(parts)


## Like stale(), for a mix: each sprite sheet's texture checked against its own part's style (Styles), the
## rest against the art style. [node path, file] for each in the wrong one.
static func stale_mixed(root: Node) -> Array:
	var out: Array = []
	if Art._paths.is_empty():
		Art._learn_paths()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if (n is CanvasItem and not (n as CanvasItem).is_visible_in_tree()) or (n is Node3D and not (n as Node3D).is_visible_in_tree()):
			continue
		for tex: Texture2D in _textures_of(n):
			var p := _path_of(tex)
			var row: Array = Art._paths.get(p, [])
			if row.is_empty() or row[0] != "sheet":
				continue
			var want := Art.sheet_ink(str(row[1]))
			if bool(row[2]) != want and (bool(row[2]) or Art.atlas().sprites[str(row[1])].has("ink")):
				out.append([str(n.get_path()), p])
	return out
