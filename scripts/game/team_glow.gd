class_name TeamGlow extends Sprite2D

## A soft ring in a player's team colour just outside their figure, on its own layer (behind the
## figure), so the player's own colour and art stay as they are. Only with the teams rule on and a
## side picked. Each frame it copies what's shown: the sprite's frame, or the live 3D figure
## (RigStage's view). Presentation only.

const RING_PX := 3.5        # how far out the glow reaches, in screen pixels (at zoom 1)
const SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 col : source_color = vec4(1.0);
uniform vec3 edge : source_color = vec3(1.0);  // the soft outer part's colour (pale round a black team's)
uniform float radius = 6.0;   // in texels
void fragment() {
	float m = 0.0;
	float far = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5235988;
		vec2 d = vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE;
		// (any alpha counts: the player sheet keeps its body-part classes in alpha)
		m = max(m, step(0.1, texture(TEXTURE, UV + d * radius * 0.5).a));
		far = max(far, step(0.1, texture(TEXTURE, UV + d * radius).a) * 0.55);
	}
	COLOR = vec4(m > 0.0 ? col.rgb : edge, max(m, far) * col.a);  // (not times COLOR: that already holds the texture, empty out here)
}
"""
static var _shader: Shader

var player: Player
var flame: Sprite2D   # the fire round a stack in step (SyncFlame)


func _init(p: Player) -> void:
	player = p
	name = "TeamGlow"
	show_behind_parent = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	material = ShaderMaterial.new()
	(material as ShaderMaterial).shader = _shader
	visible = false


func _process(_delta: float) -> void:
	var sp := player.sprite
	var sync := StackSync.aura(player) if not player.dead else 0.0  # (in step on a stack: its colours, growing)
	_burn(sp, sync)
	visible = (sync > 0.02 or (Session.teams_on() and player.team > 0)) and not player.dead and sp != null
	if not visible:
		return
	var view := sp.get_node_or_null("RigView") as Sprite2D
	var k := 1.0
	if view != null and view.visible:
		texture = view.texture
		centered = view.centered
		offset = view.offset
		position = view.position
		scale = view.scale
		flip_h = view.flip_h
		flip_v = view.flip_v
		k = absf(view.scale.x)
	else:
		texture = sp.sprite_frames.get_frame_texture(sp.animation, sp.frame) if sp.sprite_frames != null else null
		centered = sp.centered
		offset = sp.offset
		position = Vector2.ZERO
		scale = Vector2.ONE
		flip_h = sp.flip_h
		flip_v = sp.flip_v
	k *= absf(sp.global_scale.x) if sp.is_inside_tree() else 1.0
	var mat := material as ShaderMaterial
	if sync > 0.02:
		var a := StackSync.aura_color(player)
		var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 140.0)
		mat.set_shader_parameter(&"col", Color(a.r, a.g, a.b, minf(0.25 + 0.7 * sync, 0.95) * pulse))
		mat.set_shader_parameter(&"edge", Color(a, 1.0))
		mat.set_shader_parameter(&"radius", RING_PX * (0.8 + 0.9 * sync) / maxf(k, 0.01))
		return
	var c := Session.team_color(player.team)
	mat.set_shader_parameter(&"col", Color(c.r, c.g, c.b, 0.9))
	mat.set_shader_parameter(&"edge", Session.team_edge(c) if Session.team_edge(c) == Color.WHITE else Color(c, 1.0))
	mat.set_shader_parameter(&"radius", RING_PX / maxf(k, 0.01))


## The flame behind the figure: stood on its feet, turning with its lean.
func _burn(sp: AnimatedSprite2D, sync: float) -> void:
	var on := sync > 0.02 and sp != null
	if not on:
		if flame != null:
			flame.visible = false
		return
	if flame == null:
		flame = SyncFlame.make_2d(player.slot)
		sp.add_child(flame)
	flame.visible = true
	var c := StackSync.aura_color(player)
	var m := flame.material as ShaderMaterial
	m.set_shader_parameter(&"col", Color(c, 1.0))
	m.set_shader_parameter(&"power", sync)
	var size := SyncFlame.SIZE_2D * SyncFlame.grown(sync)
	var k := Vector2(maxf(absf(sp.scale.x), 0.01), maxf(absf(sp.scale.y), 0.01))
	flame.scale = size / 4.0 / k
	flame.position = Vector2(0.0, (Tuning.FEET_Y - Tuning.SPRITE_OFFSET.y + 5.0 - size.y * 0.5) / k.y)
