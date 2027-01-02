extends Entity

## A level's decoration you can play with (Level's decor pictures, World._spawn_props). Until it's
## touched the Level's own decor tile draws it and this has no sprite; the first time it moves or
## breaks it takes the picture over. What it does comes from the theme's picture (KINDS):
##   carry        Grab lifts it (empty-handed); Grab again throws it. It lands and can be lifted again.
##   carry_break  the same, but it smashes where it lands (pots, barrels, crates)
##   break        a spin, a pound or a thrown prop smashes it; one in BREAK_COIN gives a coin
##   loot         breaks the same way into a handful of coins (a treasure chest)
##   bush         a spin rustles it; one in BUSH_COIN hides a coin, the first time
##   bounce       landing on it holding Jump bounces you high (a mushroom; a plain landing is just a landing,
##                so a mushroom where a jump chain lands doesn't spoil it)
##   fall         hangs from the ceiling: someone under it shakes it loose, and it drops, hurting
##                what it lands on, and smashes
## Thrown and falling props knock out enemies and smash other props on the way. All simulation:
## positions and timers only, so online games stay in step.

enum State { REST, HELD, FLYING, SHAKE, FALL }

const KINDS := {
	"meadow": ["", "", "bush", "carry", "bounce", "carry_break", "", ""],
	"cave": ["break", "bounce", "break", "carry", "break", "break", "fall", "fall"],
	"snow": ["bush", "carry", "break", "carry", "break", "break", "fall", ""],
	"castle": ["break", "carry_break", "carry_break", "break", "break", "", "", ""],
	"haunt": ["break", "carry_break", "", "break", "break", "bounce", "", ""],
	"manor": ["break", "", "", "carry_break", "break", "break", "fall", ""],
	"west": ["", "carry", "carry", "break", "carry_break", "break", "fall", ""],
	"pirate": ["bush", "loot", "", "carry_break", "", "carry", "fall", ""],
	"desert": ["", "carry_break", "bush", "break", "", "break", "", "fall"],
	"alien": ["break", "bounce", "break", "carry", "bush", "break", "", ""],
}
const REACH := 60.0          # how close (feet to feet) Grab lifts one
const HELD_UP := 80.0        # carried this far over the feet (sitting on the head)
const THROW := Vector2(620, -520)
const THROW_UP := Vector2(180, -980)
const GRAVITY := 1500.0
const BOUNCE := -1050.0
const SHAKE_TIME := 0.55
const BREAK_COIN := 4        # one break in this many drops a coin
const BUSH_COIN := 5
const UNDER := 44.0          # a hanging one shakes loose for someone this close sideways under it

var state := State.REST
var kind := ""
var pic := 0
var holder: Player = null
var cd := 0.0
var _rustled := false
var _owned := false          # the picture's ours now (the Level's tile is gone)
var _art: Sprite2D
var _hang := false


static func kind_of(theme_name: String, i: int) -> String:
	var k: Array = KINDS.get(theme_name, [])
	return str(k[i]) if i >= 0 and i < k.size() else ""


func setup() -> void:
	super()
	pic = int(prop("pic", 0))
	kind = str(prop("kind", ""))
	_hang = pic >= 6
	always_active = false
	size = Vector2(44, 40) if kind != "bush" else Vector2(56, 44)
	if _hang:
		position.y -= 64.0 - 4.0  # (the top of its cell: it hangs from the ceiling)


func hit_rect() -> Rect2:
	if _hang:
		return Rect2(position.x - size.x * 0.5, position.y, size.x, size.y)  # (below its top)
	return super()


## Held overhead, it's drawn resting on the holder's raised hands (tools/make_figures.py carry: the palms ~56 px over
## the feet, ~10 px in front of the body) - only the picture: where it is for the game (HELD_UP: throws start
## there) doesn't move, so nothing online changes.
const HANDS_UP := 44.0     # the palms over the holder's origin (it's FEET_Y over their feet)
const HANDS_AHEAD := 10.0


func _process(_delta: float) -> void:
	if _art == null:
		return
	if state == State.HELD and holder != null:
		_art.position = Vector2(holder.facing * HANDS_AHEAD, HELD_UP - HANDS_UP)
	elif _art.position != Vector2.ZERO:
		_art.position = Vector2.ZERO


## Ours to draw: the Level's tile goes and our own sprite (the same picture) comes in.
func _take_picture() -> void:
	if _owned:
		return
	_owned = true
	world.level.decor.erase_cell(cell())
	_art = Sprite2D.new()
	_art.texture = Art.tile_texture(theme(), "decor_%d" % pic)
	_art.offset = Vector2(0, 32.0 if _hang else -32.0)
	add_child(_art)


func tick(dt: float) -> void:
	cd = maxf(cd - dt, 0.0)
	match state:
		State.HELD:
			if holder == null or holder.dead or holder.is_warping():
				_drop()
				return
			position = holder.position + Vector2(0, -HELD_UP)
		State.FLYING, State.FALL:
			velocity.y = minf(velocity.y + GRAVITY * dt, 1300.0)
			var next := position + velocity * dt
			if state == State.FLYING and _caught(next):
				return
			_hit_things(next)
			if not alive:
				return
			if _solid(next + Vector2(0, -2)) or _solid(next + Vector2(signf(velocity.x) * 20.0, -24.0)):
				if state == State.FALL or kind == "carry_break" or kind == "break":
					_smash()
					return
				# a rock: lands (or stops at a wall) and can be lifted again
				if _solid(next + Vector2(0, -2)):
					position.y = floorf(next.y / Level.TILE) * Level.TILE
					position.x = next.x
					velocity = Vector2.ZERO
					state = State.REST
					Sfx.play(&"thud", position)
					return
				velocity.x = -velocity.x * 0.3
				next.x = position.x
			position = next
			if position.y > world.level.main_rect.end.y + 400.0:
				alive = false
		State.SHAKE:
			_art.position.x = DetMath.sin(t * 60.0) * 2.0 if _art != null else 0.0
			if t >= SHAKE_TIME:
				state = State.FALL
				velocity = Vector2.ZERO
				Sfx.play(&"crumble", position)
		State.REST:
			if kind == "fall":
				for p in world.players:
					if not p.dead and absf(p.position.x - position.x) < UNDER and p.position.y > position.y \
							and p.position.y - position.y < 6.0 * Level.TILE:
						_take_picture()
						state = State.SHAKE
						t = 0.0
						Sfx.play(&"crumble", position, 1.3)
						break


func _solid(at: Vector2) -> bool:
	return world.level.is_solid_cell(Level.cell_of(at))


## Thrown close by someone calling for it, hands up: theirs, over their head, ready to throw on.
func _caught(next: Vector2) -> bool:
	for p in world.players:
		if p == holder or not Aim2D.calls(p) or p.grab_cd > 0.0 or p.position.distance_to(next) > Tuning.CATCH_RANGE:
			continue
		state = State.HELD
		holder = p
		velocity = Vector2.ZERO
		p.held_prop = self
		p.grab_cd = Tuning.CATCH_COOLDOWN
		position = p.position + Vector2(0, -HELD_UP)
		Rumble.buzz(p.pad, Rumble.CATCH)
		Sfx.play(&"grab", position, 1.2)
		return true
	return false


## On its way (thrown or falling): enemies it meets are knocked out, players under a falling one are
## hurt, and other props it meets smash.
func _hit_things(next: Vector2) -> void:
	var r := Rect2(next.x - 20.0, next.y - (40.0 if not _hang else -4.0), 40.0, 40.0)
	for e in world.entities:
		if e == self or not e.alive or not e.active:
			continue
		if e is Enemy and not e.dying and r.intersects(e.hit_rect()):
			e.hit("throw", position.x)
			if holder != null:
				world.credit_kill(holder, e)
			if kind != "carry":
				_smash()
				return
		elif e.type == "prop" and e.state == State.REST and r.intersects(e.hit_rect()) and e.kind in ["break", "carry_break", "loot", "bush"]:
			e.hit("throw", position.x)
	if state == State.FLYING and holder != null and bool(Session.rule("pvp")):  # (PvP: a throw bonks whoever it meets)
		for p in world.players:
			if p != holder and not p.dead and p.invuln <= 0.0 and r.intersects(p.body_rect()) 					and not (Session.teams_on() and Session.team_of(p.slot) != 0 and Session.team_of(p.slot) == Session.team_of(holder.slot)):
				p.hurt()
				if kind != "carry":
					_smash()
					return
				velocity.x = -velocity.x * 0.3
	if state == State.FALL:
		for p in world.players:
			if not p.dead and r.intersects(p.body_rect()):
				p.hurt()
				_smash()
				return


## A player overlaps it.
func touch(p: Player) -> void:
	if state != State.REST:
		return
	if kind == "bounce" and p.velocity.y > 120.0 and p.position.y < position.y - 8.0 and p.input.is_held(InputFrame.JUMP):
		p.velocity.y = BOUNCE
		p.grounded = false
		Sfx.play(&"spring", position)
		world.effect("poof", position + Vector2(0, -20))
	elif p.pound != Player.Pound.NONE and p.velocity.y > 0.0 and kind in ["break", "carry_break", "loot"]:
		hit("pound", p.position.x)


func hit(how: String, _from_x: float) -> void:
	if state != State.REST or cd > 0.0:
		return
	match kind:
		"break", "carry_break", "loot":
			if how in ["spin", "star", "throw", "shell", "pound", "bump"]:
				_smash()
		"bush":
			if how in ["spin", "star", "throw", "pound"]:
				cd = 0.4
				Sfx.play(&"flutter", position, 0.8)
				world.effect("poof", position + Vector2(0, -24))
				if not _rustled:
					_rustled = true
					if _roll(BUSH_COIN):
						world.spawn("coin", position + Vector2(0, -80))
						Sfx.play(&"coin", position)


## Grab, empty-handed, next to it: up it goes.
func lift(p: Player) -> void:
	_take_picture()
	state = State.HELD
	holder = p
	p.held_prop = self
	z_index = 3
	Sfx.play(&"grab", position)


## Grab again: thrown the way they face (up, holding up).
func throw_from(p: Player) -> void:
	state = State.FLYING
	velocity = throw_velocity(p)
	p.held_prop = null
	Sfx.play(&"throw", position)


## How fast a throw by `p` would leave their hands right now (PassHints traces it).
static func throw_velocity(p: Player) -> Vector2:
	var from := p.position + Vector2(0, -HELD_UP)
	var aim := Aim2D.target(p, from)
	if not aim.is_empty():  # locked on: an arc that lands on them
		return Aim2D.lob(from, aim, GRAVITY)
	var up := p.input != null and p.input.move_y < -0.5
	return Vector2((THROW_UP.x if up else THROW.x) * p.facing, THROW_UP.y if up else THROW.y) * PetGrowth.more(p.skills, "throw") + Vector2(p.velocity.x * 0.4, 0.0)


## Where a throw by its holder would fly, step by step as tick() moves it, until it would land or
## hit a wall (PassHints draws it as dots).
func throw_path(max_time: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if holder == null:
		return pts
	var pos := holder.position + Vector2(0, -HELD_UP)
	var vel := throw_velocity(holder)
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < max_time:
		vel.y = minf(vel.y + GRAVITY * dt, 1300.0)
		var next := pos + vel * dt
		t += dt
		if _solid(next + Vector2(0, -2)) or _solid(next + Vector2(signf(vel.x) * 20.0, -24.0)):
			pts.append(next)
			break
		pos = next
		pts.append(pos)
	return pts


func held_by(p: Player) -> bool:
	return state == State.HELD and holder == p


func _drop() -> void:
	if holder != null and holder.held_prop == self:
		holder.held_prop = null
	state = State.FLYING
	velocity = Vector2.ZERO


func _smash() -> void:
	_take_picture()
	if holder != null and holder.held_prop == self:
		holder.held_prop = null
	alive = false
	Sfx.play(&"crumble", position, 1.1)
	world.effect("poof", position + Vector2(0, -24 if not _hang else 24))
	if kind == "loot":
		for i in 6:
			world.spawn("coin", position + Vector2((i - 2.5) * 30.0, -60.0 - (i % 2) * 30.0))
		Sfx.play(&"coin", position)
	elif kind != "fall" and _roll(BREAK_COIN):
		world.spawn("coin", position + Vector2(0, -70))


## One in `n`, the same on every machine (where it is, and the level).
func _roll(n: int) -> bool:
	return absi(hash(Vector3i(cell().x, cell().y, n))) % n == 0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, holder.slot if holder != null else -1]))
