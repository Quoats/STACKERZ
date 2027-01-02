class_name Hud extends CanvasLayer

## Screen-space UI for a stage: timer, goal countdown, power-up chips,
## pause menu and the level-clear screen. Built in code.

const SHORT := {"speed": "SPD", "jump": "JMP", "triple_jump": "3X", "star": "STAR", "wings": "WING",
	"lasso": "LSO", "spurs": "SPUR", "cutlass": "CUT", "parrot": "PRT", "ankh": "ANKH", "sun_disc": "DISC",
	"blaster": "BLST", "moon_boots": "MOON", "fire_flower": "FIRE", "hammer": "HMR", "claws": "CLAW",
	"jetpack": "JET", "magnet": "MAG", "twin": "TWIN"}
const DIM := Color(0.42, 0.44, 0.55, 0.55)  # not collected yet: a grey silhouette on light and dark stages
## Toast edge colours (a player's own toasts use their colour).
const INFO := Color(0.45, 0.75, 1.0)
const GOOD := Color(1.0, 0.8, 0.25)
const BAD := Color(1.0, 0.38, 0.32)
const INFO_AT := Vector2(20, 14)  # the top left corner's first plate
const TOAST_TOP := 0.0       # right at the top edge, hanging from it, between the title and tally plates
const TOAST_LOW := 104.0     # pushed down while the goal countdown shows
const TOAST_MAX := 4
const TOAST_MIN := 0.55      # the smallest a notice shrinks to, fitting between the corner plates
const TOAST_FONT := 24       # the pixel font is 12 px a line: multiples of 12 stay crisp (the plates' own size)
const TOAST_SLIM := 380.0    # narrower than this it shrinks instead of wrapping more (a phone)
const TOAST_WIDE := 607.0    # the widest a card gets (it fits between the corner plates)

var _title: Label
var _timer: Label
var _clock: HudGlint  # its time, drawn live (HudGlint.words)
var _countdown: Label
var _toasts: VBoxContainer
static var current: Hud  # the one on screen (Achievements puts its cards in with the notices)
var _blur: ColorRect
const PANEL_NOTE_COLOR := Color(0.6, 0.78, 1.0)
const PANEL_ROOM := Vector2(0.94, 0.92)   # how much of the screen a menu may take
const PANEL_MIN_SCALE := 0.45
const PANEL_READABLE := 0.72  # a menu that would be smaller than this scrolls instead (MenuPanel)
const PANEL_NOTE_WIDTH := 1000.0          # small print wraps at this width
## The game behind a menu, a little soft and a little darker.
const BLUR_GLSL := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 2.2).rgb;
	COLOR = vec4(c * 0.72, 1.0);
}
"""
const BLUR_PHONE_GLSL := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
void fragment() {
	vec2 d = SCREEN_PIXEL_SIZE * 4.0;
	vec3 c = texture(screen, SCREEN_UV).rgb * 0.2;
	c += (texture(screen, SCREEN_UV + vec2(d.x, 0.0)).rgb + texture(screen, SCREEN_UV - vec2(d.x, 0.0)).rgb
		+ texture(screen, SCREEN_UV + vec2(0.0, d.y)).rgb + texture(screen, SCREEN_UV - vec2(0.0, d.y)).rgb) * 0.12;
	c += (texture(screen, SCREEN_UV + d).rgb + texture(screen, SCREEN_UV - d).rgb
		+ texture(screen, SCREEN_UV + vec2(d.x, -d.y)).rgb + texture(screen, SCREEN_UV + vec2(-d.x, d.y)).rgb) * 0.08;
	COLOR = vec4(c * 0.72, 1.0);
}
"""
var _chips: GridContainer         # the bottom row: P1 to P6
var _chips_top: GridContainer     # the top row: P7 to P12, mirroring it
var _top_anchor: Control
var _info_plate: Control
var _tally_plate: Control
var avoid_top: Array[Control] = []   # other things along the top edge the top row of cards fits around
var _top_inset := 0.0             # how far down the top row reaches (0 with none)
var _bottom_inset := 0.0          # how far up the bottom row reaches
var _layout_sig := ""
## How big the cards are by how many are in the widest row: a lone player gets a big one,
## and they shrink as the group grows (and further, only as needed to fit).
const MAX_PER_ROW := 8
const CARD_SCALE := [1.0, 1.6, 1.4, 1.25, 1.12, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
const SMALLEST_OK := 0.8          # cards that would have to shrink below this wrap onto more rows instead
const MAX_SIDE_ROWS := 4
const SIDE_HEIGHT := 0.28         # the most of the screen's height one side's cards may take
const ONE_ROW := 6                # up to this many players share the bottom row; more split evenly in two
var bot_list: BotList             # the bots' own rows, down the left side (the cards along the bottom and top are people's)
var _people: Array[int] = []      # whose cards are along the bottom and top, in order...
var _bots := {}                   # ...and the bots' slots
var _seated := -1                 # (how many were playing when that was worked out)
var stack_hints: StackHints  # what Grab does for whoever's driving a stack of bots, over their card
var _into := {}     # slot -> whose card theirs is part of for now (someone else here they're stacked with: set_stacks)
var _window := {}   # slot -> which splitscreen window it's in (float_cards)
var _total := 0                   # how many cards there are (people's)
var _bottom_count := 0            # ...and how many of them (the first ones) are along the bottom
var _chips_anchor: Control
var _panel: MenuPanel
var clear_screen: ClearScreen  # (the results, while they're up)
var _panel_selected := -1         # its picked row (a tap measures from it)
var _chips_by_slot: Dictionary = {}  # slot -> Chip
var _root: Control
var _cache: UiCache               # everything but the menu drawn as one picture, made again only on a change
var _glints: Control             # the top bar's moving icons, drawn live over their slots (HudGlint)
var _title_icon: HBoxContainer
var _under_title: Control
var name_first := false          # in 3D (an island, a 3D level): the name over the sprouts and green coins (a 2D level: under them)
var _live: Control                # what stays drawn live over it: the menu (it takes taps) and its blur (reads the screen)
var _coins: Label
var _rescues: Label
var _crowns_label: Label
var _seed_name: Label
var _seed_part: Array = []        # the seeds' bar, name, colon, number and icon (hidden in a level without)
var _under: Control               # the title plate's second line: sprouts and green coins (a level's own)
var _time_plate: PanelContainer
var _time_box: VBoxContainer
var _title_down := false          # a 2D level: its name sits over the clock, under the plate its sprouts and green coins are on
var _sprout_part: Array = []
var _green_part: Array = []
var _find_plate: Control        # what's found of the fruit, armor and scrolls (hidden where there are no scrolls)
var _gifts: Label               # the fruit of the Spirit and the Armor of God found (on the plate beside the scrolls)
var _scroll_icon: Control       # (its place: drawn live over it, the stamp going through the verses' colours)
var _scrolls: Label
var _shown_scrolls := -1
var _tally_on := true
var _seed_icon: TextureRect
var _seeds: Label
var _shown_seeds := -1
var _green_icon: TextureRect      # this place's green coins found, of its ten (CoinKinds)
var _greens: Label
var _shown_greens := -1
var _blue_timer: Label            # a blue switch's countdown, under the top middle
var _sprout_icons: Array[TextureRect] = []
var _shown_coins := -1
var _shown_medals: Array = [false, false, false]
var _shown_rescued := 0


func _ready() -> void:
	current = self
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	_root = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cache = UiCache.new()
	RenderingServer.frame_pre_draw.connect(_settle)
	add_child(_cache)
	_cache.holder.add_child(root)
	_glints = Control.new()  # (moving icons over the cached picture's still plates: HudGlint)
	_glints.name = "Glints"
	_glints.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glints)
	_live = Control.new()
	_live.name = "Live"
	_live.set_anchors_preset(Control.PRESET_FULL_RECT)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_live)

	var info := _plate()
	info.position = INFO_AT
	_info_plate = info
	root.add_child(info)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 0)
	info.add_child(info_box)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	info_box.add_child(title_row)
	_title_icon = title_row  # (an island's globe goes in front of its name: set_title_icon)
	_title = pixel_label(28)
	title_row.add_child(_title)
	_time_plate = _plate()  # the clock: a plate of its own under the title's (and under an island's own plate)
	_time_plate.name = "Time"
	_time_plate.visible = false  # until there's a time to show (the map has none)
	root.add_child(_time_plate)
	_time_box = VBoxContainer.new()  # (a level's name moves in over its clock: _title_down)
	_time_box.add_theme_constant_override("separation", 0)
	_time_plate.add_child(_time_box)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	_time_box.add_child(trow)
	trow.add_child(_clock_icon())
	_timer = pixel_label(30, Color(0.85, 0.95, 1.0))
	trow.add_child(_timer)

	# the right corner, as the left one: the team's coins, crowns and seeds, and what's been found of the fruit, armor
	# and scrolls on a plate of their own under them
	var corner := corner_plates(-20.0, 14.0)
	_tally_plate = corner
	root.add_child(corner)
	_find_plate = _plate()
	_find_plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	_find_plate.visible = false
	var find_row := HBoxContainer.new()
	find_row.add_theme_constant_override("separation", 8)
	_find_plate.add_child(find_row)
	var plate := _plate()
	plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	corner.add_child(plate)
	corner.add_child(_find_plate)
	var tally := HBoxContainer.new()
	tally.alignment = BoxContainer.ALIGNMENT_END
	tally.add_theme_constant_override("separation", 10)
	plate.add_child(tally)
	# laid out as the 3D parts' top bar (WorldMap._build_hud), in the ink pictures: "<new coins> x 32 | <crown>
	# x 1 / 3 | Acorns : 0 / 2 <acorn>", under it "<fruit and armor> x 3/15 | <scroll> x 1/2", and under the title "<sprout> Sprouts : 1/5 | <green coin> x 7/10"
	tally.add_theme_constant_override("separation", 8)
	tally.add_child(HudGlint.team(self, 40).slot)  # (a player's outline with a coin behind: everyone's coins, as in 3D)
	tally.add_child(times_label())
	_coins = UiKit.text(28)
	tally.add_child(_coins)
	tally.add_child(divider())
	var crowns := HudGlint.crowns(self, 40)
	crowns.grow = 1.5  # (as the 3D bar's: level with its number)
	crowns.nudge = Vector2(0, -0.1)
	tally.add_child(crowns.slot)
	tally.add_child(times_label())
	_crowns_label = UiKit.text(28)
	tally.add_child(_crowns_label)
	_seed_part = [divider(), UiKit.text(22, UiKit.SUB_COLOR), colon_label(), UiKit.text(28)]
	for c: Control in _seed_part:
		tally.add_child(c)
	_seed_name = _seed_part[1]
	_seeds = _seed_part[3]
	_seed_icon = _icon(Hud.sprite_icon("seed_acorn"), 42)  # this level's seeds (its world's kind), found / there
	HudArt.smooth(_seed_icon)
	tally.add_child(_seed_icon)
	_seed_part.append(_seed_icon)
	_gifts = Hud.gifts_part(find_row)
	_scroll_icon = HudGlint.scrolls(self, 40).slot
	_scrolls = UiKit.text(28)
	for c: Control in [divider(), _scroll_icon, times_label(), _scrolls]:
		find_row.add_child(c)
	for c: Control in _seed_part:
		c.visible = false
	var under_row := HBoxContainer.new()  # (in the title's plate, under the name: the sprouts and green coins)
	under_row.add_theme_constant_override("separation", 8)
	under_row.visible = false
	_under = under_row
	_title_icon.get_parent().add_child(under_row)
	var sprout := _icon(Hud.sprite_icon("sprout_v0"), 40)
	HudArt.smooth(sprout)
	_sprout_icons.append(sprout)
	var sp_name := UiKit.text(22, UiKit.SUB_COLOR)
	sp_name.text = "Sprouts"
	_rescues = UiKit.text(28)
	_sprout_part = [sprout, sp_name, colon_label(), _rescues]
	_green_icon = _icon(Hud.sprite_icon(CoinKinds.GREEN), 38)
	HudArt.smooth(_green_icon)
	_greens = UiKit.text(28)
	_green_part = [divider(), _green_icon, times_label(), _greens]
	for c: Control in _sprout_part + _green_part:
		c.visible = false
		under_row.add_child(c)

	_countdown = pixel_label(64)
	_countdown.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown.position = Vector2(-200, 20)
	_countdown.size = Vector2(400, 80)
	root.add_child(_countdown)
	_blue_timer = pixel_label(44, Color(0.55, 0.8, 1.0))
	_blue_timer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_blue_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blue_timer.position = Vector2(-200, 96)
	_blue_timer.size = Vector2(400, 56)
	root.add_child(_blue_timer)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = TOAST_TOP
	_toasts.add_theme_constant_override("separation", 0)  # each toast carries its own gap (so it can fold away)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.accessibility_live = AccessibilityServer.LIVE_POLITE  # screen readers read new ones out
	root.add_child(_toasts)

	_chips_anchor = Control.new()
	_chips_anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_chips_anchor.offset_top = -78
	_chips_anchor.offset_bottom = -14
	_chips_anchor.offset_left = 24
	_chips_anchor.offset_right = -24
	root.add_child(_chips_anchor)
	_top_anchor = Control.new()
	_top_anchor.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_anchor.offset_top = 14
	_top_anchor.offset_bottom = 14
	root.add_child(_top_anchor)
	_chips_top = GridContainer.new()
	_chips_top.columns = 1
	_chips_top.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chips_top.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chips_top.add_theme_constant_override("h_separation", 10)
	_chips_top.add_theme_constant_override("v_separation", 8)
	_top_anchor.add_child(_chips_top)  # (a plain Control: a container would reset the scale whenever it re-sorted)
	_chips = GridContainer.new()
	_chips.columns = 1
	_chips.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chips.add_theme_constant_override("h_separation", 10)
	_chips.add_theme_constant_override("v_separation", 8)
	_chips_anchor.add_child(_chips)
	UiDodge.solid(_chips)      # (the player cards, both rows: nothing floats over them)
	UiDodge.solid(_chips_top)
	root.resized.connect(_layout_player_chips)
	bot_list = BotList.new(self)
	add_child(bot_list)
	root.add_child(bot_list.panel)
	_live.add_child(bot_list.tab)
	stack_hints = StackHints.new(self)
	_live.add_child(stack_hints)

	_blur = ColorRect.new()  # (a menu over the game: the game goes soft behind it)
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur := Shader.new()
	blur.code = BLUR_PHONE_GLSL if Session.phone_web() else BLUR_GLSL
	_blur.material = ShaderMaterial.new()
	(_blur.material as ShaderMaterial).shader = blur
	_blur.visible = false
	_live.add_child(_blur)

	_panel = MenuPanel.new()  # (the big menu: one control draws all of it)
	_panel.name = "Panel"
	_panel.note_color = PANEL_NOTE_COLOR
	_panel.note_width = PANEL_NOTE_WIDTH
	_panel.min_scale = PANEL_MIN_SCALE
	_panel.readable = PANEL_READABLE
	_panel.tapped.connect(_row_tap)
	_panel.visible = false
	_live.add_child(_panel)


## A soft dark rounded backing for a HUD group.
## The top right corner's plates, one under the other, lined up on the right (WorldMap's too).
static func corner_plates(right: float, top: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.offset_left = right
	v.offset_right = right
	v.offset_top = top
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func _plate() -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.09, 0.5)
	st.border_color = plate_rim()  # (player 1's colour, as their card's rim: kept in step by _tint_plates)
	st.set_border_width_all(3)
	st.set_corner_radius_all(14)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 4
	st.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiDodge.solid(p)  # (a fixed HUD piece: floating cards and popups keep off it)
	_plates.append([weakref(p), st])
	return p


static var _plates: Array = []  # [weakref to a plate, its style]: their rims follow player 1's colour


## The HUD plates' rim: player 1's colour (the first on the roster), as the players' cards have theirs.
static func plate_rim() -> Color:
	if Session.roster.is_empty():
		return Color(1, 1, 1, 0.5)
	return Session.look_color(Session.color_index_of(int(Session.roster[0].slot)))


## Splitscreen (set by the map): a point on the screen -> the colour of the player whose part of the screen it's in
## (null: not split). Each plate's rim is the colour of the part it sits in.
var rim_at := Callable()


## Every plate's rim to match: player 1's colour, or (splitscreen) the player's whose part of the screen it's in (a
## check every few frames; the picture's made again only on a change).
func _tint_plates() -> void:
	if Engine.get_process_frames() % 6 != 0:
		return
	var base := plate_rim()
	var changed := false
	var keep: Array = []
	for e: Array in _plates:
		var p := (e[0] as WeakRef).get_ref() as Control
		if p == null:
			continue
		keep.append(e)
		var c := base
		if rim_at.is_valid() and p.is_visible_in_tree():
			var v: Variant = rim_at.call(p.get_global_rect().get_center())
			if v is Color:
				c = v
		var st := e[1] as StyleBoxFlat
		if st.border_color != c:
			st.border_color = c
			changed = true
	_plates = keep
	if changed and _cache != null:
		_cache.mark()


static func _clock_icon() -> Control:
	var c := ClockIcon.new()
	c.custom_minimum_size = Vector2(30, 30)
	return c


class ClockIcon extends Control:
	func _draw() -> void:
		var o := size * 0.5 + Vector2(0, 2)
		draw_circle(o, 12.0, Color.BLACK)
		draw_circle(o, 10.0, Color(0.95, 0.95, 1.0))
		draw_line(o, o + Vector2(0, -7), Color(0.1, 0.1, 0.2), 2.5)
		draw_line(o, o + Vector2(5, 0), Color(0.1, 0.1, 0.2), 2.5)


## A quick scale bump on a HUD element (a coin, a medal, a sprout).
static func pop(c: Control, amount := 0.4) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + amount), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func make_label(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(size / 6, 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


const BOT_BG := Color(0.07, 0.09, 0.16, 0.95)
const BOT_RIM := Color(0.45, 0.9, 1.0)
const BOT_TEXT := Color(0.75, 0.97, 1.0)
static var _bold: FontVariation


## A heavier cut of the default font, for the BOT badge.
static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 1.1
		_bold.spacing_glyph = 1
	return _bold


## The "BOT" badge on a bot's name everywhere it shows (like the host's crown): a little dark
## pill with a cyan rim and bold letters.
static func bot_badge(height := 24, color := BOT_RIM) -> PanelContainer:
	var b := PanelContainer.new()
	b.name = "BotBadge"
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOT_BG
	sb.border_color = BOT_RIM
	sb.set_border_width_all(maxi(height / 12, 2))
	sb.set_corner_radius_all(height / 3)
	sb.content_margin_left = height * 0.3
	sb.content_margin_right = height * 0.3
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	b.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = "BOT"
	l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", int(height * 0.72))
	l.add_theme_color_override("font_color", BOT_TEXT)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", maxi(height / 6, 3))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	tint_bot_badge(b, color)
	return b


## The badge in a bot's colour: the rim in it, the letters a light shade of it.
static func tint_bot_badge(b: PanelContainer, color: Color) -> void:
	var sb := b.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = color
	var l := b.get_child(0) as Label
	if l != null:
		l.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.45))


static var _host_crown: ImageTexture

## The online host's crown (the lobby's, and by their name tag in play).
static func host_crown() -> Texture2D:
	if _host_crown == null:
		var rows := ["y....y....y", "yy..yyy..yy", "yyy.yyy.yyy", "yyyyyyyyyyy", "yyryyyyyryy", "yyyyyyyyyyy", "ddddddddddd"]
		var colors := {"y": Color(1.0, 0.82, 0.2), "d": Color(0.78, 0.5, 0.08), "r": Color(0.9, 0.15, 0.25)}
		var img := Image.create(11, 8, false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in 11:
				var ch: String = rows[y][x]
				if colors.has(ch):
					img.set_pixel(x, y + 1, colors[ch])
		_host_crown = ImageTexture.create_from_image(img)
	return _host_crown


static func bot_badge_width(height := 16.0) -> float:
	return bold_font().get_string_size("BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, int(height * 0.78)).x + height * 0.6


## The same badge drawn on `ci` with its left edge at `left` and its middle at `mid_y`; returns
## its width (so a name can follow it).
static func draw_bot_badge(ci: CanvasItem, left: float, mid_y: float, height := 16.0, color := BOT_RIM) -> float:
	var font := bold_font()
	var size := int(height * 0.78)
	var tw := font.get_string_size("BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var w := tw + height * 0.6
	var r := Rect2(left, mid_y - height * 0.5, w, height)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BOT_BG
	sb.border_color = color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(height / 3.0))
	ci.draw_style_box(sb, r)
	var base := Vector2(left + (w - tw) * 0.5, mid_y + size * 0.36)
	ci.draw_string_outline(font, base, "BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color.BLACK)
	ci.draw_string(font, base, "BOT", HORIZONTAL_ALIGNMENT_LEFT, -1, size, color.lerp(Color.WHITE, 0.45))
	return w


## Small pixel art drawn at any size in between (a card at 1.6x, a window that isn't 1080 high): plain nearest makes
## some of its pixels wider than others and plain linear blurs them all. This keeps every pixel's own colour right up
## to its edge, and blends only the one screen pixel the edge falls in. Shown smaller than it's drawn, it's plain linear.
const SHARP_GLSL := """shader_type canvas_item;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	COLOR = tint * textureGrad(TEXTURE, sharp_px(px, fwidth(px)) * TEXTURE_PIXEL_SIZE, dFdx(UV), dFdy(UV));
}
"""
## Where to look in the picture for it, in its pixels (HudGlint's shaders use it too). `wide`: how many one screen pixel covers.
const SHARP_FN := """
vec2 sharp_px(vec2 px, vec2 wide) {
	vec2 seam = floor(px + 0.5);
	return seam + clamp((px - seam) / clamp(wide, vec2(0.0001), vec2(1.0)), vec2(-0.5), vec2(0.5));
}
"""
static var _sharp: ShaderMaterial


## Draws `c`'s pixel font or pixel art sharp at whatever size it ends up (SHARP_GLSL): one material for all of them, so
## they still draw together.
static func sharp(c: CanvasItem) -> void:
	if _sharp == null:
		var sh := Shader.new()
		sh.code = SHARP_GLSL.replace("varying vec4 tint;", SHARP_FN + "varying vec4 tint;")
		_sharp = ShaderMaterial.new()
		_sharp.shader = sh
	c.material = _sharp
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## A HUD label in the pixel font (its outline is baked in). The size snaps to a
## multiple of 12, the font's line, so the pixels stay square.
static func pixel_label(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", toast_font())
	l.add_theme_font_size_override("font_size", maxi(roundi(size / 12.0), 2) * 12)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sharp(l)
	return l


func _process(delta: float) -> void:
	_tint_plates()
	if OS.has_feature("web"):  # (a phone: the HUD keeps clear of the notch, the corners and the home bar)
		var s := Session.safe_insets()
		_root.offset_left = s.x
		_root.offset_top = s.y
		_root.offset_right = -s.z
		_root.offset_bottom = -s.w
		_live.offset_left = s.x
		_live.offset_top = s.y
		_live.offset_right = -s.z
		_live.offset_bottom = -s.w
		if _blur != null:
			_blur.offset_left = -s.x
			_blur.offset_top = -s.y
			_blur.offset_right = s.z
			_blur.offset_bottom = s.w
	var sig := "%s %s %d %d %s %s %d" % [str(_root.size), str(_top_span()), _shown_in(_chips), _shown_in(_chips_top),
		str(_chips.get_combined_minimum_size()), str(_chips_top.get_combined_minimum_size()), roundi(_top_plates_bottom())]
	_glide_cards(delta)
	# the top left corner, downward: the sprouts and green coins, then the name, then the clock (in 3D the name first; a 2D level's sprouts
	# and coins are in _info_plate, its name over its clock); one that isn't shown leaves no gap
	var next := INFO_AT
	var over: Control = null
	for plate: Control in ([_info_plate, _under_title, _time_plate] if name_first else [_under_title, _info_plate, _time_plate]):
		if plate == null or not is_instance_valid(plate):
			continue
		var at := next
		if over != null and plate.visible and not windows.is_empty() and _beside(over, plate) != Vector2.INF:  # (splitscreen: one
			at = _beside(over, plate)  # line of plates along the top, when they all fit: more room for the windows under it)
		if plate.position != at:  # (only on a change: a move makes the HUD's picture again)
			plate.position = at
		if plate.visible:
			over = plate
			next = Vector2(INFO_AT.x, maxf(next.y, at.y + plate.size.y + 6.0))
	if sig != _layout_sig:  # (a plate changed size, the window did, a card came or went)
		_layout_sig = sig
		_layout_player_chips()
	if windows.size() > 1:
		_notices_in_windows(delta)
		return
	_toasts.offset_left = 0.0
	_toasts.offset_right = 0.0
	_countdown.position.x = _root.size.x * 0.5 - 200.0
	_blue_timer.position = Vector2(_root.size.x * 0.5 - 200.0, 96.0)
	# notifications and the goal countdown sit under the top row of cards, when there is one
	var lower := 0.0 if _countdown.text == "" else TOAST_LOW - TOAST_TOP
	var top := TOAST_TOP + lower if _top_inset <= 0.0 else _top_inset + lower
	# notices shrink to fit between the corner plates beside them (the title's, the tally's), down to TOAST_MIN;
	# narrower still, they drop in under the plates instead
	var k := 1.0
	var w := _toasts.get_combined_minimum_size().x
	if w > 0.0:
		k = clampf(_toast_room(top) / w, TOAST_MIN, 1.0)
		if k <= TOAST_MIN and _toast_room(top) < w * TOAST_MIN:
			top = maxf(top, _top_plates_bottom() - _root.global_position.y + 6.0)
			k = clampf(_toast_room(top) / w, TOAST_MIN, 1.0)
	_toasts.offset_top = move_toward(_toasts.offset_top, top, delta * 600.0)
	if not is_equal_approx(_toasts.scale.x, k):
		_toasts.scale = Vector2(k, k)
	_toasts.pivot_offset = Vector2(_toasts.size.x * 0.5, 0.0)
	_countdown.position.y = 20.0 if _top_inset <= 0.0 else _top_inset + 6.0


## Splitscreen (MapSplit): each window's box of the screen ([]: one view), and what sits where they meet (the minimap).
var windows: Array[Rect2] = []
var centre := Rect2()


## Just right of plate `a`, where `b` goes if it's clear of the plates in the right corner there; INF: it doesn't fit.
func _beside(a: Control, b: Control) -> Vector2:
	var right := _root.size.x - 12.0
	var plates: Array[Control] = [_tally_plate]
	plates.append_array(avoid_top)
	for c in plates:
		if c != null and is_instance_valid(c) and c.visible:
			right = minf(right, c.global_position.x - _root.global_position.x - 12.0)
	var x := a.position.x + a.size.x + 8.0
	return Vector2(x, a.position.y) if x + b.get_combined_minimum_size().x <= right else Vector2.INF


## Splitscreen: the notices and countdowns go where nobody's playing - along the line between the two rows of windows
## (beside the minimap, on the right), or with two side by side, along the top. As big as fits there.
func _notices_in_windows(delta: float) -> void:
	var off := _root.global_position
	var need := _toasts.get_combined_minimum_size().max(Vector2(1, 1))
	var room := Rect2(16.0, _top_plates_bottom() - off.y + 8.0, _root.size.x - 32.0, _root.size.y * 0.25)
	var on_line := windows.size() > 2
	if on_line:
		var line := _root.size.y * 0.5
		room = Rect2(16.0, line - _root.size.y * 0.11, _root.size.x - 32.0, _root.size.y * 0.22)
		if windows.size() == 3 or centre.has_area():  # (three: the first window runs all the way down on the left)
			var x := maxf(_root.size.x * 0.5, centre.end.x - off.x if centre.has_area() else 0.0) + 12.0
			room.size.x = room.end.x - x
			room.position.x = x
	elif bot_list.panel.is_visible_in_tree():  # (side by side: to the right of the bots' list)
		var x := minf(bot_list.panel.position.x + bot_list.panel.size.x * bot_list.panel.scale.x + 12.0, _root.size.x * 0.6)
		room.size.x = room.end.x - x
		room.position.x = x
	var count := 0.0
	if _countdown.text != "":
		count = 72.0
	if _blue_timer.text != "":
		count += 52.0
	var k := clampf(minf(room.size.x / need.x, (room.size.y - count) / need.y), 0.3, 1.0)
	var tall := need.y * k + count
	var top := room.get_center().y - tall * 0.5 if on_line else room.position.y
	var mid := room.get_center().x
	_countdown.position = Vector2(mid - 200.0, top)
	_blue_timer.position = Vector2(mid - 200.0, top + (72.0 if _countdown.text != "" else 0.0))
	_toasts.offset_left = mid - _root.size.x * 0.5
	_toasts.offset_right = _toasts.offset_left
	_toasts.offset_top = top + count if on_line else move_toward(_toasts.offset_top, top + count, delta * 600.0)
	if not is_equal_approx(_toasts.scale.x, k):
		_toasts.scale = Vector2(k, k)
	_toasts.pivot_offset = Vector2(_toasts.size.x * 0.5, 0.0)


## Where the notices are on the screen now (nothing: none up).
func notices_rect() -> Rect2:
	if _toasts.get_child_count() == 0:
		return Rect2()
	return _toasts.get_global_rect()


func set_title(text: String) -> void:
	_title.text = text


## A moving icon in front of the title (an island's globe: HudGlint.globe).
func set_title_icon(g: HudGlint) -> void:
	for c in _title_icon.get_children():
		if c != _title:
			c.queue_free()
	_title_icon.add_child(g.slot)
	_title_icon.move_child(g.slot, 0)
	g.slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## A piece drawn live but under the menus and their blur (the island's compass and minimap).
func add_under_menus(c: Node) -> void:
	add_child(c)
	move_child(c, _live.get_index())


## A plate kept just under the title's, lined up with its left edge (an island's green coins).
func set_under_title(c: Control) -> void:
	_under_title = c
	_root.add_child(c)


func add_glint(g: HudGlint) -> void:
	_glints.add_child(g)


func set_time(seconds: float) -> void:
	if _clock == null:  # (drawn live over its place: it changes ten times a second, the rest of the HUD hardly ever)
		_clock = HudGlint.words(self, _timer)
	_clock.say(format_time(seconds))
	_time_plate.visible = true


func set_countdown(seconds: float) -> void:
	_countdown.text = "" if seconds <= 0.0 else str(ceili(seconds))


## A blue switch's time left (CoinKinds): its seconds, ticking down under the top middle; 0 hides it.
func set_blue_timer(seconds: float) -> void:
	var t := "" if seconds <= 0.0 else "Blue coins  %d" % ceili(seconds)
	if t != _blue_timer.text:
		_blue_timer.text = t
		if t != "":
			_blue_timer.modulate = Color(1.0, 0.55, 0.5) if seconds <= 3.0 else Color.WHITE
			pop(_blue_timer, 0.15)


func blue_timer_text() -> String:
	return _blue_timer.text


## This place's green coins: found of `total` (0 hides them).
func set_greens(found: int, total: int) -> void:
	for c: Control in _green_part:
		c.visible = total > 0
	_show_under()
	if total <= 0:
		return
	_greens.text = "%d/%d" % [found, total]
	if found != _shown_greens and _shown_greens >= 0:
		pop(_green_icon, 0.5)
	_shown_greens = found


## This place's verse scrolls: found of `total` (0 hides them).
func set_scrolls(found: int, total: int) -> void:
	_find_plate.visible = total > 0
	_gifts.text = Session.faith_gifts()
	if total <= 0:
		return
	_scrolls.text = "%d/%d" % [found, total]
	if found != _shown_scrolls and _shown_scrolls >= 0:
		pop(_scroll_icon, 0.5)
	_shown_scrolls = found


func scrolls_text() -> String:
	return _scrolls.text if _find_plate.visible else ""


func greens_text() -> String:
	return _greens.text if _greens.visible else ""


## A notification: a small card that drops in at the top middle and slides
## away after `seconds`. `icon` sits on its left; `accent` colours its edge.
## The same message again keeps its card up longer instead of stacking.
## A card whose words are read aloud (`words`: what's said): it stays up till they have been, however long the ones
## before it take.
func flash_read(text: String, words: String, seconds := 4.0, icon: Texture2D = null, accent := INFO) -> void:
	var id := Voice.say(words)
	flash(text, seconds, icon, accent)
	if id <= 0:
		return
	for t: Toast in _toasts.get_children():
		if t.text == text and not t.leaving:
			t.voice = id
			Voice.shown_on(id, t)


func flash(text: String, seconds := 1.5, icon: Texture2D = null, accent := INFO) -> void:
	var live: Array[Toast] = []
	for t: Toast in _toasts.get_children():
		if t.leaving:
			continue
		if t.text == text:
			t.life = maxf(t.life, seconds)
			return
		live.append(t)
	var over := live.size() - TOAST_MAX + 1
	for t in live:  # too many up: the oldest go first (never one being read, or waiting to be)
		if over > 0 and Voice.done(t.voice) and not t.award:
			t.leave()
			over -= 1
	_toasts.add_child(Toast.new(text, seconds, icon, accent, _toast_wide()))


## An achievement's card, in with the notices: its medallion and three lines ([words, colour] each). Over an end screen too.
func award(lines: Array, medal: Control, seconds: float) -> void:
	var wide := _toast_wide()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Array in lines:
		var l := pixel_label(TOAST_FONT, line[1])
		l.text = str(line[0])
		var room := wide - 28.0 - medal.custom_minimum_size.x - 10.0
		if toast_font().get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TOAST_FONT).x > room:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = room
		col.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(medal)
	row.add_child(col)
	var t := Toast.new("", seconds, null, Color(1.0, 0.82, 0.25), wide, row)
	t.text = "\n".join(lines.map(func(q: Array) -> String: return str(q[0])))
	t.z_index = 40
	_toasts.add_child(t)


## How wide a new card may be: the gap along the top between the corner plates (its words wrap to it), so it sits up
## there between them rather than under them.
func _toast_wide() -> float:
	if not windows.is_empty() or _root == null:
		return TOAST_WIDE
	var free := top_free()
	var mid := _root.global_position.x + _root.size.x * 0.5
	return clampf((minf(mid - free.x, free.y - mid) - 12.0) * 2.0, TOAST_SLIM, TOAST_WIDE)


## The toasts' pixel font (tools/make_font.py), or the default one if it's missing.
## (No fallback font on it: a fallback's taller line would stretch every card.)
static func toast_font() -> Font:
	if _font == null:
		_font = load("res://assets/gen/hud_font.fnt") as Font
		if _font == null:
			_font = ThemeDB.fallback_font
	return _font


static var _font: Font


## One notification card. It unfolds its own height on the way in and folds it
## away on the way out, so the cards under it slide up smoothly.
class Toast extends Control:
	const GAP := 8.0
	const IN := 0.22
	const OUT := 0.3
	var text := ""
	var life := 0.0
	var leaving := false
	var award := false  # (an achievement's: never hurried off by newer ones)
	var voice := 0  # the line reading it aloud (Voice): it stays till that's done
	var _card: PanelContainer
	var _st: StyleBoxFlat
	var _hung := false  # right at the top edge of the screen: it hangs from it, its top corners square
	var _t := 0.0  # 0 -> 1 coming in, 1 -> 0 going out

	func _init(msg: String, seconds: float, icon: Texture2D, accent: Color, widest: float, body: Control = null) -> void:
		text = msg
		life = seconds
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_card = PanelContainer.new()
		_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.05, 0.06, 0.13, 0.88)
		st.border_color = accent
		st.set_border_width_all(2)
		st.border_width_left = 6
		st.set_corner_radius_all(12)
		st.shadow_color = Color(0, 0, 0, 0.35)
		st.shadow_size = 6
		st.shadow_offset = Vector2(0, 4)
		st.content_margin_left = 14
		st.content_margin_right = 14
		st.content_margin_top = 8  # the glyphs keep room below for descenders: even out the look
		st.content_margin_bottom = 4
		_card.add_theme_stylebox_override("panel", st)
		_st = st
		add_child(_card)
		modulate.a = 0.0
		if body != null:
			award = true
			_card.add_child(body)
			custom_minimum_size = Vector2(_card.get_combined_minimum_size().x, 0.0)
			return
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(row)
		var room := widest - 28.0  # (for the words: what the edges and the icon leave)
		if icon != null:
			room -= 42.0
			var ic := Hud._icon(icon, 32)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(ic)
		var l := Label.new()
		l.text = Hud.plain(msg)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", Hud.toast_font())
		Hud.sharp(l)
		l.add_theme_font_size_override("font_size", Hud.TOAST_FONT)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_constant_override("line_spacing", 4)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var longest := 0.0
		for line in l.text.split("\n"):
			longest = maxf(longest, Hud.toast_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.TOAST_FONT).x)
		if longest > room:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = room
		else:
			Hud.rich(l, msg)  # (one line: P1 in their colour, coins in gold)
		row.add_child(l)
		custom_minimum_size = Vector2(_card.get_combined_minimum_size().x, 0.0)

	func leave() -> void:
		leaving = true
		life = 0.0

	func _process(delta: float) -> void:
		if leaving:
			_t -= delta / OUT
			if _t <= 0.0:
				queue_free()
				return
		else:
			_t = minf(_t + delta / IN, 1.0)
			life -= delta
			if voice > 0:
				if Voice.done(voice):
					voice = 0
				else:
					life = maxf(life, 0.9)  # (and a moment after)
			if life <= 0.0 and _t >= 1.0:
				leaving = true
		var hang := get_index() == 0 and (get_parent() as Control).offset_top < 1.0
		if hang != _hung:
			_hung = hang
			_st.corner_radius_top_left = 0 if hang else 12
			_st.corner_radius_top_right = 0 if hang else 12
			_st.border_width_top = 0 if hang else 2
		var card_size := _card.get_combined_minimum_size()
		var e := ease(clampf(_t, 0.0, 1.0), 0.4)  # quick start, soft landing
		custom_minimum_size = Vector2(card_size.x, (card_size.y + GAP) * e)
		_card.size = card_size
		_card.position = Vector2(0.0, -14.0 * (1.0 - e))
		modulate.a = e


## Where a player's card lives. Up to six sit along the bottom; with more they split
## as evenly as they can (the bottom row gets the extra one): 8 is 4 and 4, 9 is 5 and 4.
func _chip_row(slot: int) -> GridContainer:
	if _bots.has(slot):
		return bot_list.rows
	return _chips_top if _total > ONE_ROW and _people.find(slot) >= _bottom_count else _chips


## Who's a person (a card) and who's a bot (a row in their list): `all` is [slot, is it a bot].
## Online, whoever plays at another machine is in the list too: the cards along the bottom are for who's playing here.
static func listed(slot: int, bot: bool) -> bool:
	return bot or not Net.slot_is_mine(slot)


## The list: people first, then the bots, each by number.
static func _listed_before(a: int, b: int) -> bool:
	var x := Session.is_bot_slot(a)
	return a < b if x == Session.is_bot_slot(b) else not x


func _seat(all: Array) -> void:
	_people.clear()
	_bots.clear()
	for a: Array in all:
		if a[1]:
			_bots[int(a[0])] = true
		else:
			_people.append(int(a[0]))
	_people.sort()
	_seated = all.size()
	_set_total(_people.size())


func _set_total(n: int) -> void:
	if n == _total:
		return
	_total = n
	_bottom_count = n if n <= ONE_ROW else (n + 1) / 2
	var slots := _chips_by_slot.keys()
	slots.sort_custom(_listed_before)
	for slot in slots:  # (cards move between rows as people join and leave)
		var c: Chip = _chips_by_slot[slot]
		var row := _chip_row(int(slot))
		if _floating.has(int(slot)):
			continue  # (out in a split view: it goes back to its row when the views join)
		if c.get_parent() != row:
			c.get_parent().remove_child(c)
			row.add_child(c)
	for row in [_chips, _chips_top, bot_list.rows]:  # (and stay in order)
		var k := 0
		for slot in slots:
			var c: Chip = _chips_by_slot[slot]
			if c.get_parent() == row:
				row.move_child(c, k)
				k += 1
	_layout_player_chips()


func card_count() -> int:
	return _chips.get_child_count() + _chips_top.get_child_count() + bot_list.rows.get_child_count()


## Is this player's card along the top (so its little menu drops down)?
func mini_from_top(slot: int) -> bool:
	return _chip_row(slot) == _chips_top


## How far down the top row of cards reaches, and how far up the bottom row does.
func top_inset() -> float:
	return _top_inset


## How much of the very bottom is someone else's (an island's button tips): the cards sit above it.
var _floor := 14.0
var _spots: Array = []  # (float_cards' last)


func set_floor(px: float) -> void:
	px = maxf(px + (Chip.RING * (_chips.scale.y if windows.is_empty() else _float_k) if Session.teams_on() and px > 0.0 else 0.0), 14.0)
	if absf(px - _floor) < 0.5:
		return
	_floor = px
	if windows.is_empty():
		_layout_player_chips()
	else:
		float_cards(_spots)


func bottom_inset() -> float:
	return _bottom_inset


func update_chips(players: Array[Player], scores: Minigame = null, followers: Followers = null) -> void:
	var layout_changed := false
	if players.size() != _seated:
		_seat(players.map(func(p: Player) -> Array: return [p.slot, listed(p.slot, Session.is_bot_slot(p.slot))]))
	for p in players:
		var c: Chip = _chips_by_slot.get(p.slot)
		if c == null:
			c = Chip.new(p.slot, p.color, _bots.has(p.slot))
			_chips_by_slot[p.slot] = c
			_chip_row(p.slot).add_child(c)
			UiDodge.solid(c)  # (out in its own window too: float_cards)
			HudGlint.over(self, c._coin_icon, 0.0, true)  # (each card's coin shimmering, gold, silver, bronze)
			HudGlint.text_over(self, c._coins)  # (...and its count)
			HudGlint.hues_over(self, c._more_names)
			layout_changed = true
		var old_size := c.get_combined_minimum_size()
		c.show_player(p, scores.score_text(p.slot) if scores != null else "",
			followers.count(p.slot) if followers != null else 0)
		if not old_size.is_equal_approx(c.get_combined_minimum_size()):
			layout_changed = true
	set_stacks(players if scores == null else [], followers)  # (a party game's scores stay each their own)
	if layout_changed:
		_set_total_order()
		_layout_player_chips()


## Stacked up, you're one: the card of whoever's in a stack here shows the whole of it - every face, their lives, coins,
## pets and power-ups added up, its edge and heart shared out in everyone's colours - and comes apart again when they do.
## Two people of this screen in one stack share one card, and the rows down the side join up alike. Every frame; `players`: the level's or the island's.
func set_stacks(players: Array, followers: Followers = null) -> void:
	stack_hints.look(players)
	var members := {}  # slot -> its card's others
	var into := {}
	var joined := {}  # the list's rows that are part of another for now
	for base: Variant in players:
		if base.carrier != null or base.carried == null:
			continue
		var all: Array = []
		var q: Variant = base
		while q != null and all.size() < 64:
			all.append(q)
			q = q.carried
		var cards: Array = all.filter(func(m: Variant) -> bool: return _chips_by_slot.has(m.slot) and not _bots.has(m.slot))
		cards.sort_custom(func(a: Variant, b: Variant) -> bool: return a.slot < b.slot)
		var shown := {}  # window -> the card up in it
		for m: Variant in cards:
			var at := int(_window.get(m.slot, -1))
			if shown.has(at):
				into[m.slot] = shown[at]
				continue
			shown[at] = m.slot
			members[m.slot] = all.filter(func(o: Variant) -> bool: return o != m).map(_member.bind(followers))
		# their rows in the list down the side: on the card above if there's one, else one row between them
		var listed_: Array = all.filter(func(m: Variant) -> bool: return _chips_by_slot.has(m.slot) and _bots.has(m.slot))
		if listed_.is_empty():
			continue
		var head: Variant = listed_[0]
		for m: Variant in listed_:
			if _listed_before(m.slot, head.slot):
				head = m
		for m: Variant in listed_:
			if m != head or not cards.is_empty():
				joined[m.slot] = true
		if cards.is_empty():
			members[head.slot] = all.filter(func(o: Variant) -> bool: return o != head).map(_member.bind(followers))
	for slot: int in _bots:
		var c: Chip = _chips_by_slot.get(slot)
		if c == null or not is_instance_valid(c):
			continue
		c.merge(members.get(slot, []))
		if c.visible == joined.has(slot):
			c.visible = not joined.has(slot)
			if c.visible:  # (off the stack: its row's back)
				var full := c.modulate.a
				c.modulate.a = 0.0
				create_tween().tween_property(c, "modulate:a", maxf(full, 0.6), 0.25)
	for slot: int in _people:
		var c: Chip = _chips_by_slot.get(slot)
		if c == null or not is_instance_valid(c):
			continue
		c.merge(members.get(slot, []))
		if c.visible == into.has(slot):
			c.visible = not into.has(slot)
	_into = into


## Right before a frame's drawn: the containers have laid out whatever changed in it by now, so the live pieces over the cards
## and rows go where their places are (or they'd trail the kept picture by a frame, when rows join up or come apart).
func _settle() -> void:
	if _cache.marked() and visible and is_inside_tree():
		for g in _glints.get_children():
			if g is HudGlint and not g.is_queued_for_deletion():
				(g as HudGlint)._process(0.0)


## What someone brings to the card of the stack they're in.
func _member(p: Variant, followers: Followers) -> Dictionary:
	var level := p is Player
	var lives := -1
	if level and p.use_lives:
		lives = p.lives
	elif not level and Session.lives_enabled():
		lives = Session.lives_of(p.slot)
	return {slot = p.slot, color = p.color, lives = lives, coins = Session.coins_of(p.slot), powers = p.powers.duplicate(),
		pals = (followers.count(p.slot) if followers != null else 0) if level else (Session.parade.get(p.slot, []) as Array).size()}


static func _shown_in(grid: GridContainer) -> int:
	var n := 0
	for c in grid.get_children():
		n += int((c as Control).visible)
	return n


## The space along the top edge the top row of cards has to itself: between the
## title plate on the left and whatever's up in the right corner.
func _top_span() -> Vector2:
	var left := 24.0
	var right := _root.size.x - 24.0
	var plates: Array[Control] = [_info_plate, _tally_plate, _time_plate, _under_title]
	plates.append_array(avoid_top)
	for c in plates:
		if c == null or not is_instance_valid(c) or not c.visible:
			continue
		var r := Rect2(c.global_position, c.get_combined_minimum_size().max(c.size))
		if r.get_center().x < _root.size.x * 0.5:
			left = maxf(left, r.end.x + 12.0)
		else:
			right = minf(right, r.position.x - 12.0)
	var middle := _root.size.x * 0.5  # (centred on the screen, mirroring the bottom row)
	var half := maxf(minf(middle - left, right - middle), 50.0)
	return Vector2(middle - half, middle + half)


## The free stretch of the top edge between the plates on the left and on the right (left x, right x), and how far
## down those plates reach (z) - for things that sit up there among them, like an island's compass.
func top_free() -> Vector3:
	var left := _root.offset_left + 12.0
	var right := _root.offset_left + _root.size.x - 12.0
	var plates: Array[Control] = [_info_plate, _tally_plate, _time_plate, _under_title]
	plates.append_array(avoid_top)
	for c in plates:
		if c == null or not is_instance_valid(c) or not c.visible:
			continue
		var r := Rect2(c.global_position, c.get_combined_minimum_size().max(c.size))
		if r.get_center().x < _root.offset_left + _root.size.x * 0.5:
			left = maxf(left, r.end.x)
		else:
			right = minf(right, r.position.x)
	return Vector3(left, right, _top_plates_bottom())


## The top of the screen as the HUD sees it (below a phone's notch).
func top_edge() -> float:
	return _root.offset_top


## How wide a notice may be, centred, at `top` (down from the HUD's top): clear of the plates beside it there.
func _toast_room(top: float) -> float:
	var y0 := _root.global_position.y + top
	var y1 := y0 + maxf(_toasts.get_combined_minimum_size().y, 40.0)
	var middle := _root.global_position.x + _root.size.x * 0.5
	var half := _root.size.x * 0.5 - 16.0
	var plates: Array[Control] = [_info_plate, _tally_plate, _time_plate, _under_title]
	plates.append_array(avoid_top)
	for c in plates:
		if c == null or not is_instance_valid(c) or not c.is_visible_in_tree():
			continue
		var r := Rect2(c.global_position, c.get_combined_minimum_size().max(c.size))
		if r.position.y > y1 or r.end.y < y0:
			continue  # (not level with it)
		if r.get_center().x < middle:
			half = minf(half, middle - r.end.x - 12.0)
		else:
			half = minf(half, r.position.x - middle - 12.0)
	var list := bot_list.panel  # (beside the bots' list too, as far as it can still be read)
	if list.is_visible_in_tree():
		var lr := Rect2(list.global_position, list.size * list.scale)
		if lr.position.y <= y1 and lr.end.y >= y0:
			half = minf(half, maxf(middle - lr.end.x - 12.0, _toasts.get_combined_minimum_size().x * (TOAST_MIN + 0.02) * 0.5))
	return maxf(half * 2.0, 0.0)


## The lowest edge of the corner plates the top row would have to fit between.
func _top_plates_bottom() -> float:
	var bottom := 14.0
	var plates: Array[Control] = [_info_plate, _tally_plate, _time_plate, _under_title]
	plates.append_array(avoid_top)
	for c in plates:
		if c != null and is_instance_valid(c) and c.visible:
			bottom = maxf(bottom, c.global_position.y + c.get_combined_minimum_size().max(c.size).y)
	return bottom


## The size the cards of `grid` can be if `n` of them go in `rows` rows across `width`.
func _fit_k(n: int, grid: GridContainer, width: float, rows: int) -> float:
	if n <= 0:
		return 1.0
	var card := Vector2(60.0, 40.0)
	for c in grid.get_children():
		if c.visible:
			card = card.max(c.get_combined_minimum_size())
	var gap_x := float(grid.get_theme_constant("h_separation"))
	var gap_y := float(grid.get_theme_constant("v_separation"))
	var cols := ceili(float(n) / rows)
	return minf(width / (cols * card.x + (cols - 1) * gap_x),
		_root.size.y * SIDE_HEIGHT / (rows * card.y + (rows - 1) * gap_y))


## How many rows each side's cards go in: one while that doesn't make them too small, else
## more (24 players: two rows of six a side). Both sides use the same number, so they mirror.
func _side_rows(below: int, above: int, bottom_width: float, top_width: float) -> int:
	var most := mini(MAX_SIDE_ROWS, maxi(maxi(below, above), 1))
	var least := mini(ceili(float(maxi(below, above)) / MAX_PER_ROW), most)  # (past 8 a side, a row each half, so the cards stay big)
	var best_rows := least
	var best_k := 0.0
	for rows in range(maxi(least, 1), most + 1):
		var k := minf(_fit_k(below, _chips, bottom_width, rows), _fit_k(above, _chips_top, top_width, rows))
		if k >= SMALLEST_OK:
			return rows
		if k > best_k:
			best_k = k
			best_rows = rows
	return best_rows


func _layout_player_chips() -> void:
	if _chips == null or _chips_anchor == null or _root == null:
		return
	var below := _shown_in(_chips)
	var above := _shown_in(_chips_top)
	var span := _top_span()
	var bottom_width := maxf(_root.size.x - 48.0, 1.0)
	var top_width := span.y - span.x
	var rows := _side_rows(below, above, bottom_width, top_width)
	var top_y := 14.0
	if above > 0 and top_width < bottom_width - 1.0:  # (squeezed between the corner plates - a phone's narrow screen:
		var wide := _side_rows(below, above, bottom_width, bottom_width)  # the top row goes under them, full width, if that's fewer rows)
		if wide < rows:
			rows = wide
			span = Vector2(24.0, _root.size.x - 24.0)
			top_width = bottom_width
			top_y = _top_plates_bottom() + 8.0
	_chips.columns = clampi(ceili(float(below) / rows), 1, 12)
	_chips_top.columns = clampi(ceili(float(above) / rows), 1, 12)
	var bottom_size := _chips.get_combined_minimum_size()
	var top_size := _chips_top.get_combined_minimum_size()
	# the same size in both rows: as big as their numbers allow, down to whatever fits
	var k: float = CARD_SCALE[clampi(maxi(_chips.columns, _chips_top.columns), 0, 12)]
	if below > 0:
		k = minf(k, _fit_k(below, _chips, bottom_width, rows))
	if above > 0:
		k = minf(k, _fit_k(above, _chips_top, top_width, rows))
	_chips.scale = Vector2.ONE * k
	_chips.pivot_offset = Vector2.ZERO
	_chips.position = Vector2((maxf(_root.size.x - 48.0, 1.0) - bottom_size.x * k) * 0.5, 0.0)  # (centred by hand)
	_chips_anchor.offset_top = -(bottom_size.y * k + _floor)
	_chips_anchor.offset_bottom = -_floor
	_bottom_inset = bottom_size.y * k + _floor + _compass_room if below > 0 else 0.0
	_chips_top.scale = Vector2.ONE * k
	_chips_top.pivot_offset = Vector2.ZERO
	_chips_top.position = Vector2(((span.y - span.x) - top_size.x * k) * 0.5, 0.0)
	_top_anchor.offset_left = span.x
	_top_anchor.offset_right = span.y - _root.size.x
	_top_anchor.offset_top = top_y
	_top_anchor.offset_bottom = top_y + top_size.y * k
	_top_inset = top_y + top_size.y * k + 8.0 if above > 0 else 0.0
	if not _floating.is_empty():
		_top_inset = _float_insets.x
		_bottom_inset = _float_insets.y


## Splitscreen (MapSplit): each window's players' cards leave the row along the bottom and glide to their own window
## (`spots`: [its box of the screen, slots, true when it's in the bottom row] a window): along its bottom, or in the
## top row under the plates, as big as fits it, all the same size. They glide back into the row when there's one view
## again ([]). Presentation only.
var _float: Control
var _floating := {}   # slot -> where its card's going (top-left, in _root's space)
var _float_k := 1.0
var _float_insets := Vector2.ZERO  # how far down the top row's cards reach, and how far up the bottom row's
var _compass_room := 0.0  # one view: how far the compass on your card reaches up over it
const COMPASS_ROOM := 44.0  # (each card's small compass, under or over it: WorldMap._card_compasses)


func set_compass_room(px: float) -> void:
	if absf(px - _compass_room) > 0.5:
		_compass_room = px
		if windows.is_empty():
			_layout_player_chips()


func compass_room() -> float:
	return COMPASS_ROOM if not windows.is_empty() else _compass_room


func float_cards(spots: Array) -> void:
	if _float == null:
		_float = Control.new()
		_float.name = "SplitCards"
		_float.set_anchors_preset(Control.PRESET_FULL_RECT)
		_float.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_float)
	_spots = spots
	windows.clear()
	_window.clear()
	if spots.is_empty():
		if not _floating.is_empty():
			_cards_home()
		return
	var gap := 10.0
	var rows: Array = []  # [its box in _root's space, its cards, bottom row?, how wide they are together, how tall]
	var k: float = 1.4 if spots.size() == 2 else (1.25 if spots.size() <= 4 else 1.0)
	for s: Array in spots:
		var box: Rect2 = s[0]
		windows.append(box)
		box.position -= _root.global_position
		var cards: Array[Chip] = []
		var width := -gap
		var height := 0.0
		for slot in s[1]:
			_window[int(slot)] = windows.size()
			var c: Chip = _chips_by_slot.get(int(slot))
			if c != null and is_instance_valid(c) and not c.slim and not _into.has(int(slot)):  # (the bots stay in their list)
				cards.append(c)
				var cs := c.get_combined_minimum_size()
				width += cs.x + gap
				height = maxf(height, cs.y)
		if cards.is_empty():
			continue
		rows.append([box, cards, s[2], width, height])
		k = minf(k, minf((box.size.x - 20.0) / width, box.size.y * 0.2 / maxf(height, 1.0)))
	_float_k = maxf(k, 0.3)
	var under := _top_plates_bottom() - _root.global_position.y + 8.0
	var want := {}
	_float_insets = Vector2.ZERO
	for r: Array in rows:
		var box: Rect2 = r[0]
		var tall: float = r[4] * _float_k
		var x := clampf(box.get_center().x - r[3] * _float_k * 0.5, 10.0, maxf(_root.size.x - r[3] * _float_k - 10.0, 10.0))
		var y := _root.size.y - _floor - tall if r[2] else under
		if r[2]:
			_float_insets.y = maxf(_float_insets.y, tall + _floor + COMPASS_ROOM)
		else:
			_float_insets.x = maxf(_float_insets.x, under + tall + COMPASS_ROOM)
		for c: Chip in r[1]:
			want[c._slot] = Vector2(x, y)
			x += (c.get_combined_minimum_size().x + gap) * _float_k
	for slot in want.keys():  # (off its row, from right where it is)
		var c: Chip = _chips_by_slot[slot]
		if c.get_parent() != _float:
			var from := c.get_global_transform().origin
			c.get_parent().remove_child(c)
			_float.add_child(c)
			c.scale = Vector2.ONE * _float_k
			c.global_position = from
		_floating[slot] = want[slot]
		if c.size != c.get_combined_minimum_size():
			c.size = c.get_combined_minimum_size()
	for slot in _floating.keys():  # (someone no longer in any view: home)
		if not want.has(slot):
			_card_home(int(slot))
	_layout_player_chips()


func _glide_cards(delta: float) -> void:
	if _floating.is_empty():
		return
	var k := 1.0 - exp(-9.0 * delta)
	for slot in _floating.keys():
		var c: Chip = _chips_by_slot.get(slot)
		if c == null or not is_instance_valid(c) or c.get_parent() != _float:
			_floating.erase(slot)
			continue
		c.position = c.position.lerp(_floating[slot], k)
		c.scale = c.scale.lerp(Vector2.ONE * _float_k, k)


func _cards_home() -> void:
	for slot in _floating.keys():
		_card_home(int(slot))
	_floating.clear()
	_set_total_order()
	_layout_player_chips()


func _card_home(slot: int) -> void:  # (back into its row, fading in there as the row makes room)
	_floating.erase(slot)
	var c: Chip = _chips_by_slot.get(slot)
	if c == null or not is_instance_valid(c) or c.get_parent() != _float:
		return
	_float.remove_child(c)
	_chip_row(slot).add_child(c)
	c.scale = Vector2.ONE
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.3)
	_set_total_order()


func _set_total_order() -> void:  # (the cards in each row in slot order)
	var slots := _chips_by_slot.keys()
	slots.sort_custom(_listed_before)
	for row in [_chips, _chips_top, bot_list.rows]:
		var k := 0
		for slot in slots:
			var c: Chip = _chips_by_slot[slot]
			if is_instance_valid(c) and c.get_parent() == row:
				row.move_child(c, k)
				k += 1


## Someone left mid-level: drop every card; show_players() rebuilds them with
## the new numbers on the next frame.
func reset_chips() -> void:
	for slot in _floating.keys():  # (out in a split view's corner)
		var fc: Chip = _chips_by_slot.get(slot)
		if fc != null and is_instance_valid(fc) and fc.get_parent() == _float:
			_float.remove_child(fc)
			fc.queue_free()
	_floating.clear()
	for row in [_chips, _chips_top, bot_list.rows]:
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
	_chips_by_slot.clear()
	_people.clear()
	_bots.clear()
	_into.clear()
	_seated = -1
	_total = 0
	_bottom_count = 0
	_layout_player_chips()


## The world map: everyone's card (lives and sprouts) along the bottom.
func roster_cards(roster: Array) -> void:
	reset_chips()  # (it runs again when someone joins or leaves)
	_seat(roster.map(func(e: Dictionary) -> Array: return [int(e.slot), listed(int(e.slot), BotBrain.is_bot(int(e.get("device", 0))))]))
	for e: Dictionary in roster:
		add_roster_card(e)


## One more map card (someone dropped in).
func add_roster_card(e: Dictionary) -> void:
	var s := int(e.slot)
	if not _people.has(s) and not _bots.has(s):
		var all: Array = _people.map(func(q: int) -> Array: return [q, false]) + _bots.keys().map(func(q: int) -> Array: return [q, true])
		all.append([s, listed(s, BotBrain.is_bot(int(e.get("device", 0))))])
		_seat(all)
	var c := Chip.new(s, int(e.color), _bots.has(s))
	_chip_row(int(e.slot)).add_child(c)
	UiDodge.solid(c)
	HudGlint.over(self, c._coin_icon, 0.0, true)
	HudGlint.text_over(self, c._coins)
	HudGlint.hues_over(self, c._more_names)
	var lives := Session.lives_of(int(e.slot)) if Session.lives_enabled() else -1
	c.show_static(lives, (Session.parade.get(int(e.slot), []) as Array).size(), Session.coins_of(int(e.slot)),
		Session.map_powers_for(int(e.slot)))
	_chips_by_slot[int(e.slot)] = c
	_layout_player_chips()


## A map card's player changed their look: its edge, name and portrait.
func recolor_card(slot: int, color: int) -> void:
	var c: Chip = _chips_by_slot.get(slot)
	if c != null:
		c.recolor(color)


## A map card's numbers changed (coins spent or found, a 1-up bought).
func refresh_roster_card(slot: int, powers: Array = []) -> void:
	var c: Chip = _chips_by_slot.get(slot)
	if c != null:
		var lives := Session.lives_of(slot) if Session.lives_enabled() else -1
		c.show_static(lives, (Session.parade.get(slot, []) as Array).size(), Session.coins_of(slot),
			powers if not powers.is_empty() else Session.map_powers_for(slot))


## A map card shows a party game's score for its player (MapGame: "x2  **  1 KO", "12"), greyed once out.
func set_card_score(slot: int, score: String, out: bool) -> void:
	var c: Chip = _chips_by_slot.get(slot)
	if c != null:
		c.show_score(score, out)


## A player's portrait on a card: every head the same size and height (IconStudio._bust), a tall hat poking out over the top.
class Face extends Control:
	var texture: Texture2D:
		set(v):
			if v != texture:
				texture = v
				queue_redraw()
	var cut := false  # keep to the square

	func _init(t: Texture2D, px: float) -> void:
		texture = t
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		Hud.sharp(self)

	func _draw() -> void:
		if texture == null:
			return
		if texture.has_meta(&"bust") and not cut:
			draw_texture_rect((texture as AtlasTexture).atlas, whole(texture, size), false)
			return
		var s := texture.get_size()
		s *= minf(size.x / s.x, size.y / s.y)
		draw_texture_rect(texture, Rect2((size - s) * 0.5, s), false)

	## Where a bust's whole picture goes, for its square to fill `size`.
	static func whole(t: AtlasTexture, size_: Vector2) -> Rect2:
		var k := size_ / t.region.size
		return Rect2(-t.region.position * k, t.atlas.get_size() * k)


## A player's corner card: portrait, lives, power-up, and how they're doing
## (in a bubble, out of lives, knocked out). Redraws only when something changed.
class Chip extends PanelContainer:
	var _name: Label
	var _lives: Label
	var _heart: TextureRect
	const POWER_PX := 30.0  # each power-up held: one size for all of them
	var _power: TextureRect
	var _more: Array[TextureRect] = []  # the older power-ups stacked under the newest, small
	var _ride: TextureRect
	var _pals: Label
	var _pal_icon: TextureRect
	var _coin_icon: TextureRect
	var _coins: Label           # this player's own wallet
	var _face: Face
	var _style: StyleBoxFlat
	var _color: Color
	var _shown := ""
	var _bump := 0.0
	var _lives_seen := -1
	var _slot := 0
	var _look := 0
	var _ride_kind := ""
	var _power_kinds: Array = []  # the power-ups shown, newest first (their 3D pictures swap in once rendered)
	var _art_t := 0.0
	var _team_shown := 0          # the team ring drawn round the card (0: none)
	var _teams: Array[int] = []   # ...and every team on it, when it's a stack's
	const FACES := 10             # this many of a stack's faces; the rest are in its "+12"
	const GEAR := 8               # ...and kinds of power-up
	var _who: HBoxContainer
	var _more_names: Label        # " + Bot 2", or how many more
	var _mates: Array = []        # who else is in this card's stack (Hud._member), bottom first
	var _mates_key := ""
	var _mate_faces: Array[Face] = []
	var _own := {text = "", lives = -1, extra = "", coins = 0, pals = 0, powers = []}  # what's this player's alone
	var _gear: HBoxContainer
	var slim := false             # a bot's row in the list down the side (BotList): its name, smaller, no border

	func recolor(color: int) -> void:
		_look = color
		_color = Session.look_color(color)
		_style.border_color = _color if _mates.is_empty() else Color(_color, 0.0)
		_face.texture = Hud.portrait(color, _slot)
		_split_heart()
		queue_redraw()
		_name.add_theme_color_override("font_color", UiKit.readable(_color.lightened(0.25), 0.62 if slim else 0.5))
		if slim:
			_name.text = Session.tag_of(_slot)
		_tint_heart()

	## The 3D HUD's heart in this player's colour.
	func _tint_heart() -> void:
		_heart.self_modulate = _color.lightened(0.3)  # (the player's colour, in either HUD style)

	func _init(slot: int, color: int, p_slim := false) -> void:
		_slot = slot
		slim = p_slim
		_look = color
		_color = Session.look_color(color)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style = StyleBoxFlat.new()
		_style.bg_color = Color(0.04, 0.05, 0.1, 0.78)
		_style.border_color = _color
		_style.set_border_width_all(3)
		_style.set_corner_radius_all(12)
		_style.content_margin_left = 10  # (even all round: the card's contents sit in the middle of its border)
		_style.content_margin_right = 10
		_style.content_margin_top = 4
		_style.content_margin_bottom = 4
		if slim:
			_style.set_border_width_all(0)
			_style.border_width_left = 6  # (its colour, down the side)
			_style.set_corner_radius_all(7)
			_style.content_margin_left = 12
			_style.content_margin_top = 1
			_style.content_margin_bottom = 1
			size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_theme_stylebox_override("panel", _style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		# one line of sections, a thin divider between each: who (portrait, name) | hearts | coins | pets |
		# power-ups and mount (a section shows only while it has something in it: _fit_seps)
		var who := _section(row)
		if slim:
			row.alignment = BoxContainer.ALIGNMENT_BEGIN
		_face = Face.new(Hud.portrait(color, slot), 46 if not slim else 38)
		_face.cut = slim  # (a row in the list: another one's right above it)
		_face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		who.add_child(_face)
		_name = Hud.number_label(22, UiKit.readable(_color.lightened(0.25)))
		_name.text = "P%d" % (slot + 1)
		if slim:
			_name = UiKit.text(24, UiKit.readable(_color.lightened(0.25), 0.62))
			_name.text = Session.tag_of(slot)
			_name.custom_minimum_size.x = 60.0  # (BotList.line_up: as wide as the longest name there)
			_name.clip_text = true
			_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		who.add_child(_name)
		_who = who
		_more_names = Hud.number_label(22) if not slim else UiKit.text(24)
		_more_names.visible = false
		_more_names.z_index = 4
		_more_names.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		who.add_child(_more_names)
		if Session.experimental():
			who.add_child(SoulOrb.new(slot, 26.0))  # (their Light and Dark, live: the experimental update)
		var hearts := _section(row)
		# (drawn bigger by the room its outline goes round it in, the heart itself the same size)
		_heart = Hud._icon(HudArt.heart(), (30 if Styles.of("hud") == "3d" else 24) * Rainbow.OUTLINE_GROW)
		_heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_heart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_heart.material = Rainbow.outline_material()  # (its rim in the colour of the moment: every rainbow thing's clock)
		_tint_heart()
		hearts.add_child(_heart)
		_lives = Hud.number_label(26)
		hearts.add_child(_lives)
		var coins := _section(row)
		_coin_icon = Hud._icon(Hud.coin_icon(), 30 if Styles.of("hud") == "3d" else 24)
		_coin_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		HudArt.smooth(_coin_icon)
		coins.add_child(_coin_icon)
		_coins = Hud.number_label(25, Color(1.0, 0.88, 0.45))
		_coins.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.11))
		_coins.add_theme_constant_override("outline_size", 9 if Styles.of("hud") == "3d" else 6)  # (a bit thicker)
		coins.add_child(_coins)
		var pets := _section(row)
		_pal_icon = Hud._icon(Hud.pet_icon(0), 34)
		_pal_icon.visible = false
		pets.add_child(_pal_icon)
		_pal_next = Hud._icon(null, 34)  # (the next pet, fading in over it)
		_pal_next.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_pal_next.modulate.a = 0.0
		_pal_icon.add_child(_pal_next)
		_pals = Hud.number_label(22, Color(1.0, 0.92, 0.65))  # (the coins' face: sharp, ink-edged)
		_pals.visible = false
		pets.add_child(_pals)
		var gear := _section(row)
		_gear = gear
		# every power-up you hold the same size (the newest first), each fitted to its square
		_power = Hud._icon(null, POWER_PX)
		_power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gear.add_child(_power)
		for i in Tuning.MAX_POWERS - 1:
			var m := Hud._icon(null, POWER_PX)
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			m.visible = false
			gear.add_child(m)
			_more.append(m)
		_ride = Hud._icon(null, 40)
		_ride.visible = false
		gear.add_child(_ride)
		for l: Label in [_lives, _coins, _pals]:  # (every number on the card's middle line, as its icons)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for c: Control in [_ride, _pal_icon]:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_layer_parts()
		_fit_seps()

	## The rest of this player's stack ([]: none), shown on this card as one with them.
	func merge(mates: Array) -> void:
		if mates.is_empty() and _mates.is_empty():
			return
		var key := str(mates)
		if key == _mates_key:
			return
		_mates_key = key
		var grew := mates.size() != _mates.size()
		_mates = mates
		var faces := FACES if not slim else SLIM_FACES
		while _mate_faces.size() < mini(mates.size(), faces - 1):
			var f := Face.new(null, 46 if not slim else 38)
			f.cut = slim
			f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			f.z_index = 1
			_who.add_child(f)
			_who.move_child(f, _mate_faces.size() + 1)
			_mate_faces.append(f)
		for i in _mate_faces.size():
			_mate_faces[i].visible = i < mates.size()
			if i < mates.size():
				_mate_faces[i].texture = Hud.portrait(mates[i].color, mates[i].slot)
		_more_names.visible = not mates.is_empty()
		if mates.size() == 1:
			var tag := Session.tag_of(mates[0].slot)
			var long := 10 if not slim else 7
			_more_names.text = "+ " + (tag if tag.length() <= long else tag.left(long - 1) + ".")
			_more_names.add_theme_color_override("font_color", UiKit.readable(Session.look_color(mates[0].color).lightened(0.25)))
		elif not mates.is_empty():
			_more_names.text = "+%d" % mates.size()
			_more_names.add_theme_color_override("font_color", Color.WHITE)
		if slim:
			aligned = false
			_name.visible = mates.size() < 2  # (more than two: their faces, and how many more there are)
			if mates.size() > 1:
				_more_names.visible = mates.size() >= faces
				_more_names.text = "+%d" % (mates.size() - faces + 1)
		var hues := PackedColorArray()
		if mates.size() > 1:
			for c in _colours():
				hues.append(UiKit.readable(c.lightened(0.25)))
		HudGlint.set_hues(_more_names, hues)
		_style.border_color = _color if mates.is_empty() else Color(_color, 0.0)  # (_draw: everyone's, in turn)
		_split_heart()
		_fill()
		queue_redraw()
		if grew:
			_bump = 1.0  # (the card hops as it joins up, and as it comes apart)

	## Everyone on this card's colours, this player's first.
	func _colours() -> PackedColorArray:
		var out := PackedColorArray([_color])
		for m: Dictionary in _mates:
			out.append(Session.look_color(m.color))
		return out

	## The numbers and power-ups: this player's, with the rest of their stack's added on.
	func _fill() -> void:
		var lives: int = _own.lives
		var coins: int = _own.coins
		var pals: int = _own.pals
		var powers: Array = (_own.powers as Array).duplicate()
		for m: Dictionary in _mates:
			if lives >= 0 and int(m.lives) >= 0:
				lives += int(m.lives)
			coins += int(m.coins)
			pals += int(m.pals)
			for k in range((m.powers as Array).size() - 1, -1, -1):  # (newest first)
				if not powers.has(m.powers[k]):
					powers.append(m.powers[k])
		powers = powers.slice(0, GEAR) if not _mates.is_empty() else powers
		_lives.text = "x%d%s" % [lives, _own.extra] if not _mates.is_empty() and lives >= 0 else str(_own.text)
		_coins.text = "%d" % coins
		_power.visible = not powers.is_empty()
		_power.texture = PowerLooks.icon(str(powers[0])) if not powers.is_empty() else null
		while _more.size() < powers.size() - 1:
			var m := Hud._icon(null, POWER_PX)
			m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			m.z_index = 5
			_gear.add_child(m)
			_gear.move_child(m, _ride.get_index())
			_more.append(m)
		for i in _more.size():
			_more[i].visible = i < powers.size() - 1
			_more[i].texture = PowerLooks.icon(str(powers[i + 1])) if i < powers.size() - 1 else null
		_power_kinds = powers.map(func(k: Variant) -> String: return str(k))
		_set_pals(pals)

	var _heart_bits: Array[Control] = []

	## The heart in slices, one of each colour.
	func _split_heart() -> void:
		for b in _heart_bits:
			b.queue_free()
		_heart_bits.clear()
		if _mates.is_empty():
			return
		var cols := _colours()
		var size_ := _heart.custom_minimum_size
		for i in range(1, cols.size()):
			var x := roundf(size_.x * i / cols.size())
			var clip := Control.new()
			clip.clip_contents = true
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			clip.position = Vector2(x, 0.0)
			clip.size = Vector2(roundf(size_.x * (i + 1) / cols.size()) - x, size_.y)
			var bit := _heart.duplicate(0) as TextureRect
			for c in bit.get_children():
				c.free()
			bit.visible = true
			bit.scale = Vector2.ONE
			bit.z_index = 0
			bit.self_modulate = cols[i].lightened(0.3)
			clip.add_child(bit)
			_heart.add_child(clip)
			bit.position = Vector2(-x, 0.0)
			bit.size = size_
			_heart_bits.append(clip)

	## A stack's card: a band of each one's colour across it, and its edge in those colours, band by band.
	func _draw_shared() -> void:
		var cols := _colours()
		var n := cols.size()
		for i in n:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(cols[i], 0.24)
			fill.set_corner_radius_all(0)
			if i == 0:
				fill.corner_radius_top_left = 10
				fill.corner_radius_bottom_left = 10
			if i == n - 1:
				fill.corner_radius_top_right = 10
				fill.corner_radius_bottom_right = 10
			var x0 := roundf(lerpf(2.0, size.x - 2.0, float(i) / n))
			draw_style_box(fill, Rect2(x0, 2.0, roundf(lerpf(2.0, size.x - 2.0, float(i + 1) / n)) - x0, size.y - 4.0))
		_draw_bands(Rect2(Vector2(1.5, 1.5), size - Vector2(3.0, 3.0)), 10.5, cols, 3.0)

	## A rounded line round `r` in these colours, a band of each from left to right.
	func _draw_bands(r: Rect2, radius: float, cols: PackedColorArray, width: float) -> void:
		var n := cols.size()
		var x0 := r.position.x
		var wide := r.size.x
		var edge := Hud.round_path(r, radius)
		var run := PackedVector2Array()
		var was := 0
		for k in edge.size():
			var a := edge[k]
			var b := edge[(k + 1) % edge.size()]
			if run.is_empty():
				was = clampi(int((a.x - x0) / wide * n), 0, n - 1)
				run.append(a)
			while true:  # (cut where it crosses into the next band)
				var to := clampi(int((b.x - x0) / wide * n), 0, n - 1)
				if to == was or is_equal_approx(a.x, b.x):
					break
				var step := signi(to - was)
				var cut := x0 + wide * (was + (1 if step > 0 else 0)) / n
				var at := a.lerp(b, clampf((cut - a.x) / (b.x - a.x), 0.0, 1.0))
				run.append(at)
				draw_polyline(run, cols[was], width, true)
				run = PackedVector2Array([at])
				was += step
			run.append(b)
		draw_polyline(run, cols[was], width, true)

	const NAME_MAX := 168.0
	const SLIM_FACES := 5         # (a row's share of a stack's faces; the rest are in its "+3")
	var aligned := false          # this row's been lined up since its stack last changed (BotList)

	## How wide this row's name, hearts and coins would like to be (BotList makes every row's the same).
	func wants() -> Vector3:
		var out := Vector3.ZERO
		var labels: Array[Label] = [_name, _lives, _coins]
		for i in 3:
			var l := labels[i]
			out[i] = ceilf(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
		out.x = minf(out.x + 2.0, NAME_MAX)
		if not _mates.is_empty():  # (a stack's: faces, and names or how many more)
			out.x = minf(out.x, 100.0) if _name.visible else -5.0
			out.x += 43.0 * mini(_mates.size(), SLIM_FACES - 1)
			if _more_names.visible:
				out.x += 5.0 + ceilf(_more_names.get_combined_minimum_size().x)
		return out

	func line_up(w: Vector3) -> void:
		aligned = true
		_who.alignment = BoxContainer.ALIGNMENT_BEGIN
		var orb := 0.0
		for c in _who.get_children():
			if c is SoulOrb:
				orb = (c as Control).get_combined_minimum_size().x + 5.0
		_who.custom_minimum_size.x = 43.0 + w.x + orb
		_name.custom_minimum_size.x = w.x if _mates.is_empty() else minf(ceilf(_name.get_theme_font("font").get_string_size(_name.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _name.get_theme_font_size("font_size")).x) + 2.0, 100.0)
		_lives.custom_minimum_size.x = w.y
		_coins.custom_minimum_size.x = w.z

	var _sections: Array[HBoxContainer] = []
	var _seps: Array[Control] = []
	const SEP_COLOUR := Color(1.0, 0.95, 0.84, 0.72)  # (a little see-through)
	const SEP_INK := Color(0.06, 0.04, 0.08, 0.72)

	## A section of the card's line (after a divider, if it's not the first).
	func _section(row: HBoxContainer) -> HBoxContainer:
		if not _sections.is_empty():
			# a thin light line with a black outline (light, as the top bar's dividers)
			var sep := Panel.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = SEP_COLOUR
			sb.border_color = SEP_INK
			sb.set_border_width_all(1)
			sb.anti_aliasing = false
			sep.add_theme_stylebox_override("panel", sb)
			sep.custom_minimum_size = Vector2(4, 32)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sep.z_index = 1
			row.add_child(sep)
			_seps.append(sep)
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 5)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(box)
		_sections.append(box)
		return box

	## Only the sections with something showing, a divider between each two of them.
	func _fit_seps() -> void:
		var any_before := false
		for i in _sections.size():
			var box := _sections[i]
			var on := false
			for c in box.get_children():
				if (c as CanvasItem).visible:
					on = true
					break
			box.visible = on
			if i > 0:
				_seps[i - 1].visible = on and any_before
			any_before = any_before or on

	## Each kind of thing on a card on its own z layer (relative: the card is at -8, so every other HUD piece stays
	## over the cards): drawn kind by kind, every card's hearts, then every card's numbers..., so the renderer joins
	## each kind into one draw instead of ~15 a card. With 24 players that's ~350 draw calls fewer, and looks the same
	## (nothing on a card overlaps another thing on it).
	func _layer_parts() -> void:
		z_index = -8 if not slim else 1  # (a row: over its list, which is at -9)
		_face.z_index = 1
		_heart.z_index = 2
		_coin_icon.z_index = 3
		for l: Label in [_name, _lives, _coins, _pals]:
			l.z_index = 4
		_power.z_index = 5
		for m in _more:
			m.z_index = 5
		_ride.z_index = 6
		_pal_icon.z_index = 7

	## On the map: just lives (-1: lives off), coins and the sprouts following.
	var _score_key := ""

	## A party game's score where the lives and wallet go (the map's cards in a 3D minigame).
	func show_score(score: String, out: bool) -> void:
		var key := "%s|%d" % [score, int(out)]
		if key == _score_key:
			return
		_score_key = key
		_lives.text = score
		_lives.visible = score != ""
		_heart.visible = false
		_coins.visible = false
		_coin_icon.visible = false
		modulate = Color(0.55, 0.55, 0.6, 0.75) if out else Color.WHITE
		_lives.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if out else Color.WHITE)
		_fit_seps()

	func show_static(lives: int, pals: int, coins := 0, powers: Array = []) -> void:
		_score_key = ""  # (a score shown since is put back on the next tick)
		_lives.visible = lives >= 0
		_heart.visible = lives >= 0
		var shown: Array = powers.slice(maxi(powers.size() - Tuning.MAX_POWERS, 0))
		shown.reverse()
		_own = {text = "x%d" % lives if lives >= 0 else "", lives = lives, extra = "", coins = coins, pals = pals, powers = shown}
		_fill()

	var _pal_shown := -2
	var _pal_next: TextureRect
	var _pal_list: Array[int] = []  # the pets the icon takes turns showing
	var _pal_of := {}               # ...and whose, when it's someone else in the stack's
	var _pal_at := 0
	var _pal_t := 0.0
	const PAL_HOLD := 2.2   # seconds each pet shows...
	const PAL_FADE := 0.45  # ...then fades into the next

	func _set_pals(n: int) -> void:
		_pal_icon.visible = n > 0
		_pals.visible = n > 0
		_pals.text = "%d" % n
		# the icon takes turns through every pet following them - only those grown up to gold or rainbow, if any are
		var parade: Array = Followers.live.kinds(_slot) if Followers.live != null and Followers.live.enabled \
			else Session.parade.get(_slot, [])
		var list := Followers.on_card(_slot, parade)
		_pal_of.clear()
		for m: Dictionary in _mates:  # (a stack's card: everyone's)
			var theirs: Array = Followers.live.kinds(m.slot) if Followers.live != null and Followers.live.enabled else Session.parade.get(m.slot, [])
			for v in Followers.on_card(m.slot, theirs):
				if not list.has(v):
					list.append(v)
					_pal_of[v] = m.slot
		if list != _pal_list:
			_pal_list = list
			var at := list.find(_pal_shown)
			if at < 0:  # (what it showed is gone: straight on to the newest)
				_pal_at = maxi(list.size() - 1, 0)
				_pal_t = 0.0
				_pal_next.modulate.a = 0.0
				_show_pal(list[_pal_at] if not list.is_empty() else -1)
			else:
				_pal_at = at
		_fit_seps()

	func _show_pal(v: int) -> void:
		if v != _pal_shown:
			_pal_shown = v
			_pal_icon.texture = Hud.pet_icon(v)
		var coat := PetGrowth.coat(PetGrowth.stage_of(_pal_of.get(v, _slot), v), v) if v >= 0 else null
		if _pal_icon.material != coat:  # (in its gold or rainbow here too)
			_pal_icon.material = coat

	func _turn_pals(delta: float) -> void:
		if _pal_list.size() < 2 or not _pal_icon.visible:
			_pal_next.modulate.a = 0.0
			return
		_pal_t += delta
		var nxt: int = _pal_list[(_pal_at + 1) % _pal_list.size()]
		if _pal_t < PAL_HOLD:
			return
		if _pal_next.modulate.a == 0.0:
			_pal_next.texture = Hud.pet_icon(nxt)
			_pal_next.material = PetGrowth.coat(PetGrowth.stage_of(_pal_of.get(nxt, _slot), nxt), nxt)
		var f := clampf((_pal_t - PAL_HOLD) / PAL_FADE, 0.0, 1.0)
		_pal_next.modulate.a = f
		_pal_icon.self_modulate.a = 1.0 - f
		if f >= 1.0:
			_pal_at = (_pal_at + 1) % _pal_list.size()
			_show_pal(nxt)
			_pal_icon.self_modulate.a = 1.0
			_pal_next.modulate.a = 0.0
			_pal_t = 0.0

	func show_player(p: Player, score: String, pals := 0) -> void:
		var kind := "star" if p.star_t > 0.0 else p.power
		var status := "out" if p.out else ("bubble" if p.bubble else ("dead" if p.dead else ""))
		var lives_text := ""
		if score != "":
			lives_text = score
		elif p.out:
			lives_text = "OUT"
		elif p.use_lives:
			lives_text = "x%d" % p.lives
		if p.star_t > 0.0:
			lives_text += "  %d" % ceili(p.star_t)
		var older: Array[String] = p.powers.slice(0, maxi(p.powers.size() - 1, 0)) if p.star_t <= 0.0 else p.powers.duplicate()
		older.reverse()  # newest first, after the big icon
		var wallet := Session.coins_of(p.slot)
		var key := "%s|%s|%s|%s|%d|%s|%d" % [kind, status, lives_text, p.mount, pals, ",".join(older), wallet]
		if p.use_lives and p.lives > _lives_seen and _lives_seen >= 0:
			_bump = 1.0  # a 1-up: the card hops
		_lives_seen = p.lives
		if key == _shown:
			return
		_shown = key
		_lives.visible = lives_text != ""
		_coin_icon.visible = score == ""  # (minigames show their score instead)
		_coins.visible = score == ""
		_heart.visible = score == "" and not p.out and p.use_lives  # a heart by a lives count only
		_ride_kind = p.mount
		_ride.texture = Hud.mount_icon(p.mount) if p.mount != "" else null
		_ride.visible = p.mount != ""
		_own = {text = lives_text, lives = p.lives if score == "" and not p.out and p.use_lives else -1, extra = "  %d" % ceili(p.star_t) if p.star_t > 0.0 else "",
			coins = wallet, pals = pals, powers = ([kind] if kind != "" else []) + older}
		_fill()
		match status:
			"out":
				modulate = Color(0.55, 0.55, 0.6, 0.75)
				_style.bg_color = Color(0.08, 0.08, 0.1, 0.7)
				_lives.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
			"bubble":
				modulate = Color(0.8, 0.95, 1.0, 1.0)
				_style.bg_color = Color(0.1, 0.25, 0.4, 0.8)
				_lives.add_theme_color_override("font_color", Color.WHITE)
			"dead":
				modulate = Color(1, 1, 1, 0.6)
				_style.bg_color = Color(0.04, 0.05, 0.1, 0.78)
			_:
				modulate = Color.WHITE
				_style.bg_color = Color(0.04, 0.05, 0.1, 0.78)
				_lives.add_theme_color_override("font_color", Color.WHITE)

	const RING := 9.0  # how far out of the card its team's ring reaches

	## Teams on: a soft ring in the team's colour just outside the card (its own border keeps the
	## player's colour).
	func _draw() -> void:
		if not _mates.is_empty():
			_draw_shared()
		if _team_shown <= 0:
			return
		if _teams.size() > 1:  # (a stack of more than one team: a band of each)
			for ring: Array in ([[RING, 4, 0.3], [5.0, 3, 0.95]] if not slim else [[1.0, 3, 0.95]]):
				var cols := PackedColorArray()
				for t in _teams:
					var tc := Session.team_color(t)
					cols.append(Color(1.0, 1.0, 1.0, 0.6) if Session.team_edge(tc) == Color.WHITE and ring[1] == 4 else Color(tc, ring[2]))
				_draw_bands(Rect2(Vector2.ZERO, size).grow(float(ring[0]) - float(ring[1]) * 0.5), 12.0 + float(ring[0]), cols, float(ring[1]))
			return
		var c := Session.team_color(_team_shown)
		var dark := Session.team_edge(c) == Color.WHITE  # (a black team: a pale line outside it)
		for ring: Array in ([[RING, 4, 0.3], [5.0, 3, 0.95]] if not slim else [[1.0, 3, 0.95]]):
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.anti_aliasing = true
			sb.border_color = Color(1.0, 1.0, 1.0, 0.6) if dark and ring[1] == 4 else Color(c.r, c.g, c.b, ring[2])
			sb.set_border_width_all(ring[1])
			sb.set_corner_radius_all(12 + int(ring[0]))
			sb.set_expand_margin_all(ring[0])
			draw_style_box(sb, Rect2(Vector2.ZERO, size))

	func _process(delta: float) -> void:
		_turn_pals(delta)
		_art_t -= delta
		if _art_t <= 0.0:  # (the pictures for this art style: a 3D one swaps in once it's rendered)
			_art_t = 0.5
			var face := Hud.portrait(_look, _slot)
			if face != _face.texture:
				_face.texture = face
			for i in mini(_mate_faces.size(), _mates.size()):
				var other := Hud.portrait(_mates[i].color, _mates[i].slot)
				if other != _mate_faces[i].texture:
					_mate_faces[i].texture = other
			if _pal_shown >= -1 and _pal_icon.visible:
				var pal := Hud.pet_icon(_pal_shown)
				if pal != _pal_icon.texture:
					_pal_icon.texture = pal
			for i in _power_kinds.size():  # (a power-up's 3D picture, once IconStudio has drawn it)
				var r: TextureRect = _power if i == 0 else (_more[i - 1] if i - 1 < _more.size() else null)
				if r != null and r.visible:
					var pt := PowerLooks.icon(str(_power_kinds[i]))
					if pt != null and pt != r.texture:
						r.texture = pt
			if _ride_kind != "" and _ride.visible:
				var ride := Hud.mount_icon(_ride_kind)
				if ride != _ride.texture:
					_ride.texture = ride
		if Session.teams_on() or not _teams.is_empty():
			var teams := Session.teams_in([_slot] + _mates.map(func(m: Dictionary) -> int: return int(m.slot)))
			if teams != _teams:
				_teams = teams
				_team_shown = teams[0] if not teams.is_empty() else 0
				queue_redraw()
		if _bump > 0.0:
			_bump = maxf(_bump - delta * 2.5, 0.0)
			_face.pivot_offset = _face.size * 0.5
			_face.scale = Vector2.ONE * (1.0 + sin(_bump * PI) * 0.35)
			_heart.pivot_offset = _heart.size * 0.5
			_heart.scale = Vector2.ONE * (1.0 + sin(_bump * PI) * 0.6)  # and the heart beats


## Round a box with rounded corners, from the middle of its left side, clockwise.
static func round_path(r: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(r.position.x, r.get_center().y)])
	var mids := [r.position + Vector2(radius, radius), Vector2(r.end.x - radius, r.position.y + radius),
		r.end - Vector2(radius, radius), Vector2(r.position.x + radius, r.end.y - radius)]
	for q in 4:
		for s in 7:
			out.append((mids[q] as Vector2) + Vector2.from_angle(PI + PI * 0.5 * (q + s / 6.0)) * radius)
	return out


## The head and shoulders of a player's character (HUD cards, the map).
static func portrait(color: int, slot := -1) -> Texture2D:
	if Styles.models("hud"):  # (a 3D HUD: the figure itself, in their costume and hat, once it's rendered)
		var costume := Session.costume_of(slot) if slot >= 0 else ""
		var hat := Session.hat_of(slot) if slot >= 0 else -1
		var t := IconStudio.icon(IconStudio.player_key(color, costume, hat))
		if t != null:
			return t
	if true:  # (the sprite itself through its look and costume, once it's drawn)
		var costume2 := Session.costume_of(slot) if slot >= 0 else ""
		var t2 := IconStudio.icon(IconStudio.portrait_2d_key(color, costume2, Styles.ink("hud")))
		if t2 != null:
			return t2
	return SpriteLibrary.portrait(color, Styles.ink("hud"))


## Each art style its own pictures in the HUD and the menus: with 3D models on, a pet's, a mount's or a prop's
## 3D model (IconStudio, once it's rendered; till then, and for anything with no model yet, its sprite); else
## its sprite in the art style (ink or pixel), cut down to what it draws (sprite sheets leave room round the
## drawing) so it fills its spot.
static var _trimmed := {}
static var _trim_src := {}   # a trimmed icon -> its sheet (Art.restyle_texture)


static func sprite_icon(sheet: String, part := "hud") -> Texture2D:
	var ink := Styles.ink(part)
	var key := "%s|%s" % [sheet, ink]
	if not _trimmed.has(key):
		_trimmed[key] = Catalog.fit_icon(Art.icon(sheet, "ink" if ink else "pixel"))
		if _trimmed[key] != null:
			_trim_src[_trimmed[key]] = sheet
	return _trimmed[key]


## `part`: whose style it's drawn in (the HUD's; a lobby card's pets: the pets').
static func model_icon(model: String, sheet: String, part := "hud") -> Texture2D:
	if Styles.models(part) and BossModel.has_model(model):
		var t := IconStudio.icon("model|" + model)
		if t != null:
			return t
	return sprite_icon(sheet, part)


## The lives heart in the HUD's style.
## The HUD's coin: drawn smooth and sharp (HudArt) with the HUD set to 3D, else its sprite.
static func coin_icon() -> Texture2D:
	return HudArt.coin() if Styles.of("hud") == "3d" else sprite_icon("coin")


## The coin as gold (1), silver (2) or bronze (3): the players' cards' coins go round them with the crowns.
static func coin_tier_icon(n: int) -> Texture2D:
	if Styles.of("hud") == "3d":
		return HudArt.coin_tier(n)
	return sprite_icon(CoinKinds.LOOKS[clampi(n - 1, 0, 2)])


## A number on the HUD (coins, lives): with the HUD set to 3D a smooth bold face with an ink outline, sharp at
## any window size beside the 3D figures; else the pixel font.
static func number_label(size: int, color := Color.WHITE) -> Label:
	if Styles.of("hud") != "3d":
		return pixel_label(size, color)
	var l := Label.new()
	l.add_theme_font_override("font", bold_font())
	l.add_theme_font_size_override("font_size", roundi(size * 1.05))
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.11))
	l.add_theme_constant_override("outline_size", maxi(roundi(size / 4.0), 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func heart() -> Texture2D:
	if Styles.of("hud") == "3d":
		return HudArt.heart()
	var ink := "res://assets/gen/hud_heart_ink.png"
	return load(ink if Styles.ink("hud") and ResourceLoader.exists(ink) else "res://assets/gen/hud_heart.png")


static func pet_icon(v: int, part := "hud") -> Texture2D:
	return model_icon("pet_%d" % maxi(v, 0), "sprout_v%d" % maxi(v, 0), part)


## The sprout `v` with a thin white edge, as the top bar's seed is (its sprouts counter): its 3D model's picture
## once drawn, else its sprite.
static func pet_icon_edged(v: int) -> Texture2D:
	var m := "pet_%d" % maxi(v, 0)
	if Styles.models("hud") and BossModel.has_model(m):
		var t := IconStudio.icon("model|%s|edge" % m)
		if t != null:
			return t
	return sprite_icon("sprout_v%d" % maxi(v, 0), "hud")


static func mount_icon(kind: String) -> Texture2D:
	return model_icon("mount_" + kind, "mount_" + kind)


func show_tally(on: bool) -> void:
	_tally_plate.visible = on  # (both plates)
	_tally_on = on
	_show_under()


## The plate under the title: shown while there are sprouts or green coins to count (and the tally's on).
func _show_under() -> void:
	if _under != null and is_instance_valid(_under):
		_green_part[0].visible = _green_part[1].visible and _sprout_part[0].visible  # (a bar only between two of them)
		_under.visible = _tally_on and (_sprout_part[0].visible or _green_part[1].visible)
		if _title_down:  # (the top plate holds only the sprouts and coins now: gone with them)
			var on := _under.visible
			if _info_plate.visible != on:
				_info_plate.visible = on
			_info_plate.reset_size()


## The 3D top bar's pieces (WorldMap's too): a light bar between groups, the " : " and the "x".
static func divider() -> Control:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", 10)
	box.add_theme_constant_override("margin_right", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# a light bar with a dark ink edge, so it reads over any plate colour
	var line := Panel.new()
	line.custom_minimum_size = Vector2(4, 38)
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.95, 0.84, 0.72)
	sb.border_color = Color(0.06, 0.04, 0.08, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.anti_aliasing = true
	line.add_theme_stylebox_override("panel", sb)
	box.add_child(line)
	return box


static func colon_label() -> Label:
	var c := UiKit.text(26, UiKit.SUB_COLOR)
	c.text = ":"
	return c


static func times_label() -> Label:
	var c := UiKit.text(22)
	c.text = "x"
	return c


## This level's seeds: found (this run or before) out of how many there are, in its world's kind.
func set_seeds(found: int, total: int, sheet: String) -> void:
	for c: Control in _seed_part:
		c.visible = total > 0
	if total <= 0:
		return
	_seed_icon.texture = Hud.sprite_icon(sheet)
	var kind := Session.SEED_KINDS.find(sheet.trim_prefix("seed_"))
	_seed_name.text = str(Session.SEED_NAMES[maxi(kind, 0)]) + "s"
	_seeds.text = "%d/%d" % [found, total]
	if found != _shown_seeds and _shown_seeds >= 0:
		pop(_seed_icon, 0.5)
	_shown_seeds = found


## "<shield and fruit> x 3/15", first on the lower plate (the islands' too): returns its number.
static func gifts_part(row: Control) -> Label:
	var icon := _icon(Hud.sprite_icon("fruit_armor"), 40)
	icon.name = "FruitArmor"
	HudArt.smooth(icon)
	row.add_child(icon)
	row.add_child(times_label())
	var l := UiKit.text(28)
	l.text = Session.faith_gifts()
	row.add_child(l)
	return l


## Coins, medals and sprouts (one icon per sprout in the level, lit once
## rescued); anything that just went up gets a pop.
func set_totals(coins: int, medals: Array, rescued: int, rescue_total: int) -> void:
	if not _title_down:  # (a 2D level: its name goes down into the clock's plate, over the time)
		_title_down = true
		_title_icon.reparent(_time_box, false)
		_time_box.move_child(_title_icon, 0)
	_coins.text = "%d" % coins
	if coins != _shown_coins and _shown_coins >= 0:
		pop(_coins, 0.25)
	_shown_coins = coins
	var found := 0
	var gained := false
	for i in 3:
		found += int(bool(medals[i]))
		gained = gained or (bool(medals[i]) and not _shown_medals[i])
		_shown_medals[i] = bool(medals[i])
	_crowns_label.text = "%d / 3" % found
	if gained:
		pop(_crowns_label, 0.6)
	# the sprouts, under the title: how many of the level's are rescued ("1/3")
	for c: Control in _sprout_part:
		c.visible = rescue_total > 0
	_show_under()
	if rescued > _shown_rescued and _shown_rescued >= 0:
		pop(_sprout_icons[0], 0.7)
	_shown_rescued = rescued
	_rescues.text = "%d/%d" % [rescued, rescue_total] if rescue_total > 0 else ""


## A button drawn as a little keycap ("RB", "Q") in the pixel font.
static func key_cap(text: String, size := 24) -> PanelContainer:
	var cap := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.015, 0.02, 0.035, 0.96)
	st.border_color = Color(0.88, 0.68, 0.24)
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.content_margin_left = 4
	st.content_margin_right = 4
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	cap.add_theme_stylebox_override("panel", st)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := pixel_label(size, Color(1.0, 0.92, 0.68))
	l.text = text
	cap.add_child(l)
	return cap


## A row of hint parts: "[RB]" becomes a keycap, anything else a label.
static func hint_row(parts: Array, size := 24, color := Color(0.88, 0.92, 1.0)) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: String in parts:
		if part.begins_with("[") and part.ends_with("]"):
			row.add_child(key_cap(part.substr(1, part.length() - 2), size))
		else:
			var l := pixel_label(size, color)
			l.text = part
			row.add_child(l)
	return row


## A row with action hints showing ACTUAL player bindings: action_hint_row("grab", "Play")
## creates keycaps for player 1's bound keys for "grab" action followed by "Play" text.
## device: which device to show bindings for (default: InputHub.KB_A for player 1)
static func action_hint_row(action: String, text: String, device := InputHub.KB_A, size := 24, color := Color(0.88, 0.92, 1.0)) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Get actual bound keys for this action
	var binds := Bindings.get_binds(device, action)
	for b in binds:
		var key_name := Bindings.bind_name(device, int(b))
		row.add_child(key_cap(key_name, size))
	# Add the descriptive text
	if text != "":
		var l := pixel_label(size, color)
		l.text = text
		row.add_child(l)
	return row


static func _icon(tex: Texture2D, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sharp(t)
	return t


# ============================================================================
# Coloured text: the same things are always the same colour, in every menu and pop-up.
#   a player's tag (P1, P2...) ... that player's colour
#   coins ........................ gold
#   controls and how-to lines ..... light blue (hint())
#   each inventory / shop category  its own colour (category())
# A line can carry [color=#rrggbb]...[/color] parts (tint()); colourize() adds the player and coin
# colours by itself, so most text needs nothing. rich() puts the colours on a Label.

const GOLD_TEXT := Color("ffd23f")
const HINT_TEXT := Color("9fdcff")
const CATEGORY_COLORS := {"Power-ups": Color("ff7a59"), "Looks": Color("ff9de2"), "Hats": Color("ffd23f"),
	"Costumes": Color("c59bff"), "Trails": Color("6ff0ff"), "Pets": Color("8dff7a"), "Lives": Color("ff5a6e")}

static var _tag_re: RegEx
static var _coin_re: RegEx
static var _strip_re: RegEx


static func tint(text: String, color: Color) -> String:
	return "[color=#%s]%s[/color]" % [color.to_html(false), text]


static func hint(text: String) -> String:
	return tint(text, HINT_TEXT)


static func category(name: String) -> String:
	return tint(name, CATEGORY_COLORS.get(name, Color.WHITE))


static func coins_text(n: int) -> String:
	return tint("%d coin%s" % [n, "" if n == 1 else "s"], GOLD_TEXT)


## The text without its colour tags.
static func plain(text: String) -> String:
	if not text.contains("[color") and not text.contains("[/color"):
		return text
	if _strip_re == null:
		_strip_re = RegEx.create_from_string("\\[/?color[^\\]]*\\]")
	return _strip_re.sub(text, "", true)


## Player tags in their colours and coin counts in gold, wherever they turn up (outside any tag already there).
static func colourize(text: String) -> String:
	if _tag_re == null:
		_tag_re = RegEx.create_from_string("\\bP([1-9][0-9]?)\\b")
		_coin_re = RegEx.create_from_string("\\b[0-9][0-9,]* coins?\\b")
	var out := ""
	var rest := text
	while rest != "":
		var at := rest.find("[color")
		var chunk := rest if at < 0 else rest.substr(0, at)
		out += _colour_chunk(chunk)
		if at < 0:
			break
		var end := rest.find("[/color]", at)
		end = rest.length() if end < 0 else end + 8
		out += rest.substr(at, end - at)
		rest = rest.substr(end)
	return out


static func _colour_chunk(chunk: String) -> String:
	if chunk == "":
		return chunk
	var s := _coin_re.sub(chunk, "[color=#%s]$0[/color]" % GOLD_TEXT.to_html(false), true)
	var out := ""
	var from := 0
	for m in _tag_re.search_all(s):
		var slot := int(m.get_string(1)) - 1
		var inside := s.substr(0, m.get_start()).count("[color") > s.substr(0, m.get_start()).count("[/color]")
		out += s.substr(from, m.get_start() - from)
		out += m.get_string() if inside or slot >= Session.MAX_PLAYERS \
			else tint(m.get_string(), Session.look_color(Session.color_index_of(slot)).lightened(0.15))
		from = m.get_end()
	return out + s.substr(from)


## Colours `markup` (or the Label's own text) onto `l`: the Label keeps the plain text for its size, a
## UiText on top draws it coloured. Plain text with nothing to colour stays a plain Label.
static func rich(l: Label, markup := "") -> void:
	# (the label's own colour: a second call finds it hidden, below, so it's kept from the first)
	var colour := l.get_theme_color("font_color")
	if colour.a == 0.0 and l.has_meta(&"rich_colour"):
		colour = l.get_meta(&"rich_colour")
	l.set_meta(&"rich_colour", colour)
	var src := colourize(markup if markup != "" else l.text)
	var old := l.get_node_or_null("Rich") as UiText
	if not src.contains("[color"):
		if old != null:
			l.remove_child(old)
			old.queue_free()
		l.add_theme_color_override("font_color", colour)
		return
	l.text = plain(src)
	l.add_theme_color_override("font_color", Color(0, 0, 0, 0))  # (the plain copy only holds the size)
	var r := old  # (one per label, kept: a menu redrawn as its cursor moves only changes its words)
	if r == null:
		r = UiText.new()
		r.name = "Rich"
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.add_child(r)
	r.font = l.get_theme_font("font")
	r.font_size = l.get_theme_font_size("font_size")
	r.line_gap = l.get_theme_constant("line_spacing")
	r.color = colour
	r.align = l.horizontal_alignment
	r.set_markup(src)


## `icons` (optional): line -> {texture, material, modulate}, a little picture just before that row's text.
## Lines can carry colour (tint(); player tags and coins are coloured anyway: rich()).
## Whose menu the panel is: taps on its rows press for this device (InputHub.touch_menu). Unset: this
## machine's first player.
var panel_device := -100000


## A tap (or click) on a panel row: tap another row to move there, the picked one to choose it (its
## left or right end: change its value, like left / right).
func _row_tap(row: int, at: float) -> void:
	InputHub.touch_menu(tap_device(panel_device), tap_steps(row, _panel_selected, at, not _panel.tapped_value))


## The presses that take a menu from row `selected` to `row` (or choose it: `at` is where across it was tapped, 0..1).
## `choose`: a tap on another row picks it straight away too (a phone's way: the list may scroll under a
## second tap); not for a row with a value to change (< value >), where the first tap only moves there.
static func tap_steps(row: int, selected: int, at: float, choose := false) -> Array[Vector3]:
	var steps: Array[Vector3] = []
	if selected < 0 or row == selected:
		if selected >= 0 and at < 0.28:
			steps.append(Vector3(-1, 0, 0))
		elif selected >= 0 and at > 0.72:
			steps.append(Vector3(1, 0, 0))
		else:
			steps.append(Vector3(0, 0, InputFrame.JUMP))
	else:
		var d := signi(row - selected)
		for k in absi(row - selected):
			steps.append(Vector3(0, d, 0))
		if choose:
			steps.append(Vector3(0, 0, InputFrame.JUMP))
	return steps


## `wanted`, or (unset) the device this machine's first player plays with.
static func tap_device(wanted: int) -> int:
	if wanted != -100000:
		return wanted
	for e in Session.roster:
		if int(e.get("peer", 1)) == Net.my_peer():
			return int(e.device)
	return InputHub.KB_A


func show_panel(heading: String, lines: Array, selected := -1, notes := 0, icons: Dictionary = {}, keep := Vector2i.ZERO) -> void:
	# (MenuPanel does nothing for the same menu again: a menu redrawn each tick with nothing changed)
	_panel_selected = selected
	_panel.room = _panel_room()
	_panel.show_menu(heading, lines, selected, notes, icons, keep)
	if not _panel.visible:
		_panel.visible = true
		_blur.visible = true
		_panel.move_to_front()  # over the level's title card (pausing during the intro)
	_panel.position = ((_root.size - _panel.size) * 0.5).max(Vector2.ZERO).round()


## White doves up the sides of the screen (a course cleared, a party game's results).
func doves() -> void:
	add_child(Doves.new())


## The room a panel may fill: centred, clear of both rows of player cards.
func _panel_room() -> Vector2:
	var room := _root.size * PANEL_ROOM
	room.y = maxf(minf(room.y, _root.size.y - 2.0 * maxf(_top_inset, _bottom_inset)), 200.0)
	return room


## What a menu's row pictures show, not which objects show it: a menu that builds a fresh texture for the
## same picture every frame (a trail's bit, you in a costume) is still the same panel, and isn't rebuilt.
static func icons_key(icons: Dictionary) -> Array:
	var out := []
	for k: Variant in icons:
		var d: Dictionary = icons[k]
		out.append(k)
		out.append(texture_key(d.get("texture")))
		var mat: Variant = d.get("material")
		out.append((mat as Object).get_instance_id() if mat is Object else 0)
		out.append(d.get("modulate", Color.WHITE))
		out.append(float(d.get("scale", 1.0)))
	return out


## A texture by what it shows: an atlas piece by its sheet and region, anything else by itself.
static func texture_key(t: Variant) -> Variant:
	if t is AtlasTexture:
		var at := t as AtlasTexture
		return [texture_key(at.atlas), at.region, at.margin]
	if t is Resource:
		var r := t as Resource
		return r.resource_path if r.resource_path != "" else r.get_instance_id()
	return 0


## Where `slot`'s HUD card is on screen (a MiniMenu grows up out of it).
func mini_anchor(slot: int) -> Rect2:
	var c: Chip = _chips_by_slot.get(_into.get(slot, slot))
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return Rect2(_root.size.x * 0.5 - 100.0, _root.size.y - 14.0, 200.0, 0.0)
	var t := c.get_global_transform()
	return Rect2(t.origin, c.size * t.get_scale())


## A card on screen with all that's drawn of it, its team's ring too: what sits beside a card keeps clear of this.
static func card_rect(card: Control) -> Rect2:
	var r := card.get_global_rect()
	return r.grow(Chip.RING * card.get_global_transform().get_scale().x) if card is Chip and not (card as Chip).slim and (card as Chip)._team_shown > 0 else r


## How much smaller than full size `slot`'s card is drawn (the cards shrink to fit a big group).
func mini_scale(slot: int) -> float:
	var c: Chip = _chips_by_slot.get(_into.get(slot, slot))
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return 1.0
	return c.get_global_transform().get_scale().x


func mini_screen() -> Vector2:
	return _root.size


## A little menu (MiniPause): drawn live, over the cards and under the big menu, because it takes taps (the
## cached picture's pieces never see one).
func add_mini(m: Control) -> void:
	_live.add_child(m)
	_live.move_child(m, 0)


## A HUD piece that doesn't take taps, drawn into the HUD's cached picture (UiCache) instead of live: it costs
## nothing on the frames it doesn't change. Anchors and positions work as on the screen. It goes under the HUD's
## own pieces (the cards, notices and little menus).
func add_cached(c: Control) -> void:
	_cache.holder.add_child(c)
	_cache.holder.move_child(c, _root.get_index())  # (under the HUD's own: its cards, notices and little menus stay on top)


## The end of a level, a game or a last life (ClearScreen), over everything; `hide_panel` takes it away.
func show_clear(data: Dictionary) -> void:
	hide_panel()
	clear_screen = ClearScreen.new(data)
	_live.add_child(clear_screen)


func hide_panel() -> void:
	if clear_screen != null:
		clear_screen.queue_free()
		clear_screen = null
	_panel.visible = false
	_blur.visible = false


## Level title card: "World 1-2 / Sunny Meadows / Burrow Caves", saved medals, rescues.
func intro(label: String, world: String, title: String, medals_saved: int, rescue_total: int) -> void:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.1, 0.82)
	style.set_corner_radius_all(22)
	style.set_content_margin_all(28)
	style.border_color = Color(1.0, 0.82, 0.25)
	style.set_border_width_all(4)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	for row in [[label + ("   " + world if world != "" else ""), 30, Color(0.75, 0.85, 1.0)], [title, 64, Color.GOLD]]:
		var l := pixel_label(row[1], row[2])
		l.text = row[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.add_theme_constant_override("separation", 10)
	for i in 3 if medals_saved >= 0 else 0:  # medals_saved: the crowns found before, as bits (< 0: a minigame, none)
		var m := _icon(Art.crown_icon(i + 1), 44)
		m.modulate = Color.WHITE if medals_saved & (1 << i) != 0 else Color(0.25, 0.25, 0.3, 0.8)
		icons.add_child(m)
	if rescue_total > 0:
		var r := pixel_label(26, Color(1.0, 0.9, 0.6))
		r.text = "     Sprouts to rescue: %d" % rescue_total
		icons.add_child(r)
	box.add_child(icons)
	_root.add_child(card)
	var size := card.get_combined_minimum_size()
	card.size = size
	card.position = Vector2((_root.size.x - size.x) * 0.5, 170)
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.35)
	tw.tween_interval(2.2)
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(card.queue_free)


## A boss arena's intro (presentation): letterbox bars close in, and the boss's
## name and title sweep across on a red banner, for `seconds` (or until
## end_boss_intro, when someone skips).
func boss_intro(boss_name: String, title: String, seconds: float) -> void:
	end_boss_intro()
	var root := Control.new()
	root.name = "BossIntro"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)  # (over the whole screen: the bars reach the edges, past a phone's notch margin)
	var full := get_viewport().get_visible_rect().size
	var inset := Session.safe_insets().x
	var bar_h := full.y * 0.13
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.92)
		bar.size = Vector2(full.x, bar_h)
		bar.position = Vector2(0, -bar_h if top else full.y)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)
		bar.create_tween().tween_property(bar, "position:y", 0.0 if top else full.y - bar_h, 0.35) 			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var banner := ColorRect.new()
	banner.color = Color(0.62, 0.06, 0.1, 0.9)
	banner.size = Vector2(full.x * 0.62 + inset, 132)
	banner.position = Vector2(-banner.size.x, full.y - bar_h - 170)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner)
	var edge := ColorRect.new()
	edge.color = Color(1.0, 0.82, 0.25)
	edge.size = Vector2(banner.size.x, 4)
	edge.position = Vector2(0, banner.size.y - 4)
	banner.add_child(edge)
	var sub := pixel_label(24, Color(1.0, 0.85, 0.6))
	sub.text = title.to_upper()
	sub.position = Vector2(56 + inset, 14)
	banner.add_child(sub)
	var big := pixel_label(60, Color.WHITE)
	big.text = boss_name
	big.position = Vector2(48 + inset, 44)
	banner.add_child(big)
	var tw := banner.create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(banner, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(big, "position:x", 64.0 + inset, seconds - 0.8)  # a slow drift while it's up
	root.set_meta("seconds", seconds)


## The intro's over (or skipped): the bars and banner slide away.
func end_boss_intro() -> void:
	var root := get_node_or_null("BossIntro")
	var full := get_viewport().get_visible_rect().size
	if root == null:
		return
	root.name = "BossIntroLeaving"
	var tw := root.create_tween().set_parallel(true)
	for c: Control in root.get_children():
		if c is ColorRect and (c as ColorRect).size.y < 200.0 and c.get_child_count() == 0:  # a letterbox bar
			var up := c.position.y < full.y * 0.5
			tw.tween_property(c, "position:y", -c.size.y if up else full.y, 0.3)
		else:
			tw.tween_property(c, "position:x", full.x, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free)


## Speedrun precision: 1:23.45.
static func format_split(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


static func format_time(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]
