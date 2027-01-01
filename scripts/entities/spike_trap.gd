class_name SpikeTrapRule extends Entity

## A strip of spikes `w` tiles wide (placed at its left cell), in the theme's spike tile. `period` 0: always up,
## a plain spike floor you can put anywhere. Otherwise they pop up for `up` seconds every `period` seconds
## (`offset` seconds into the cycle, so a row of traps can ripple), rattling a moment before (WARN) so you can
## see it coming. Up, they hurt whoever touches them; down, they're safe to walk over. Can't be beaten.
## The same thing works on the islands and in 3D levels (MapThings "spike_trap", PropModels "spike_trap").

const WARN := 0.45

var w := 1
var clock := 0.0
var _shown := -1  # the state its sprites are in
var _sprites: Array[Sprite2D] = []


## Up (hurting), warning (about to pop up), or down, `at` seconds into the cycle of `period` / `up` / `offset`.
## Shared with the map (MapThings), so both draw and hurt alike. 0 down, 1 warning, 2 up.
static func state_at(at: float, period: float, up: float, offset: float) -> int:
	if period <= 0.0:
		return 2
	var c := fposmod(at + offset, period)
	var stay := clampf(up, 0.1, period)
	if c < stay:
		return 2
	if c > period - WARN:
		return 1
	return 0


func setup() -> void:
	super()
	always_active = true
	w = clampi(int(prop("w", 1)), 1, 16)
	position.x += (w - 1) * TILE * 0.5
	size = Vector2(w * TILE - 12, 26)
	var tex := Art.tile_texture(theme(), "spikes")
	for i in w:
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.position = Vector2((i - w * 0.5) * TILE, -TILE)
		add_child(s)
		_sprites.append(s)


func _state() -> int:
	return state_at(clock, float(prop("period", 0.0)), float(prop("up", 1.2)), float(prop("offset", 0.0)))


func tick(dt: float) -> void:
	clock += dt


func bot_hazard() -> Rect2:
	return hit_rect().grow(6.0) if _state() != 0 else Rect2()  # (up, or about to be)


func touch(p: Player) -> void:
	if _state() == 2:
		p.hurt()


func _process(_delta: float) -> void:
	var st := _state()
	if st == _shown and st != 1:  # (still: nothing to move. Rattling, it moves every frame)
		return
	_shown = st
	for i in _sprites.size():
		var s := _sprites[i]
		# (down: sunk into the floor, just the tips showing; warning: poking up, rattling)
		var sink := 0.0 if st == 2 else (TILE * 0.55 if st == 1 else TILE * 0.82)
		var shake := (2.0 if int(clock * 30.0 + i) % 2 == 0 else -2.0) if st == 1 else 0.0
		s.position = Vector2((i - w * 0.5) * TILE + shake, -TILE + sink)
		s.region_enabled = sink > 0.0
		if s.texture != null:
			s.region_rect = Rect2(0, 0, s.texture.get_width(), maxf(s.texture.get_height() - sink * s.texture.get_height() / TILE, 1.0))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(clock)
