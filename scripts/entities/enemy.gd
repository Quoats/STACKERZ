class_name Enemy extends Entity

## Shared enemy rules (NSMBW style):
##   stomp from above ......... squash (if stompable), the player bounces
##   spin / thrown player /
##   star / shell / block bump  flip and fall off the screen (if allowed)
##   any other touch .......... hurts the player (if harmful)
## A roll (or fast slide) depends on the enemy's size (roll_tier): small ones are
## bowled over, medium ones bonk you both (stunned for Tuning.BONK_TIME), and big
## ones (the tripod, the crusher) hurt you like any touch. Bosses have rules of
## their own, where a roll is just a touch.

const GRAVITY := 2000.0

var dir := -1.0
var speed := 60.0
var harmful := true
var stompable := true
var spin_kills := true
var throw_kills := true
var edge_turn := false
var dying := false
var flipping := false
var death_t := 0.0
var credited := false  # a player has been given the point for beating it (World.credit_kill)
var paid := false  # its bounty's been counted (World.pay_bounty)
var stun_t := 0.0      # bonked by a roll: frozen and harmless this long (World skips its tick)
var chips := 0         # a boss: power-up attacks landed toward its next real hit (power_hit())
var chip_tick := -1000 # when the last one landed (World.tick_count)
var _red := false      # showing that chip (drawing only)
var spun := false      # this hit("spin") is a player's spin attack (World), not a roll
var shove_v := 0.0     # a spin's shove: sliding away this fast (World._stunned moves it)
var shove_t := 0.0     # ...for this long (a roll's, by how fast you were going)
var hunter := false    # this kind always hunts (the ghoul, the mummy): hunting()

## Types sized differently from their hit box (roll_tier): 0 small, 1 medium, 2 big.
const ROLL_TIERS := {"tripod": 2, "crusher": 2, "shellback": 1, "skeleton": 1, "ghoul": 1, "werewolf": 1,
	"vampire": 1, "mimic": 1, "puffer": 1, "thrower": 1}


func _count_stomp(p: Player) -> void:
	Achievements.add("stomps")
	if p.is_a_bot():
		Achievements.add("bot_stomps")


func setup() -> void:
	super()
	dir = signf(float(prop("dir", -1))) if float(prop("dir", -1)) != 0.0 else -1.0
	edge_turn = bool(prop("edge_turn", false))


## Returns true while dying (callers should skip their own behaviour).
func tick_death(dt: float) -> bool:
	if not dying:
		if position.y > world.level.bounds.end.y + 100.0 or world.level.touches(Rect2(position + Vector2(-4, -12), Vector2(8, 8)), "~"):
			if type.begins_with("boss_"):  # (a boss that ran off its arena: back where it started, hurt as it was - it
				position = Level.anchor(cell())  # used to just vanish, and the arena stayed shut for good)
				velocity = Vector2.ZERO
				return false
			alive = false
			return true
		return false
	death_t -= dt
	if flipping:
		velocity.y += GRAVITY * dt
		position += velocity * dt
	if death_t <= 0.0:
		alive = false
	return true


## Does it hunt players down? Always for a hunter; in Gladiator Waves; and in a level with the
## "enemies_follow" rule on.
func hunting() -> bool:
	if hunter or Session.twist == "hunted":
		return true
	if world.minigame != null:
		return world.minigame.mode == "waves"
	return bool(Session.rule("enemies_follow"))


## Walk with gravity, turning at walls (and ledges when edge_turn is set). Hunting (hunting()), it goes for
## the nearest player instead: hops up onto platforms after them, jumps walls and gaps in its way, and
## drops off ledges to get at them below.
func walk(dt: float) -> void:
	var prey: Player = null
	if hunting():
		prey = nearest_player(INF if world.minigame != null else float(Tuning.HUNT_RANGE) * TILE)
	if prey != null and absf(prey.position.x - position.x) > 12.0:
		dir = signf(prey.position.x - position.x)
	velocity.x = dir * (speed if prey == null else maxf(speed, Tuning.HUNT_SPEED))
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	if prey != null:
		if is_on_floor():
			var dx := prey.position.x - position.x
			var dy := prey.position.y - position.y
			var ahead := position + Vector2(dir * (size.x * 0.5 + 4.0), 8.0)
			var gap := not world.level.can_stand_at(ahead)
			if is_on_wall() or (dy < -60.0 and absf(dx) < 280.0) or (gap and dy < 40.0):
				velocity.y = -Tuning.HUNT_JUMP  # (up after them, over the wall, across the gap)
		if sprite != null:
			sprite.flip_h = dir > 0.0
		return
	if is_on_wall():
		dir = -dir
	elif edge_turn and is_on_floor():
		var ahead := position + Vector2(dir * (size.x * 0.5 + 4.0), 8.0)
		if not world.level.can_stand_at(ahead):
			dir = -dir
	if sprite != null:
		sprite.flip_h = dir > 0.0


func touch(p: Player) -> void:
	if dying:
		return
	if p.has_star():
		hit("star", p.position.x)
		return
	if p.thrown and throw_kills:
		hit("throw", p.position.x)
		return
	if stun_t > 0.0:
		return  # bonked: dazed and harmless for a moment
	# Rolls and fast slides: small enemies a spin would beat are bowled over,
	# medium ones bonk you both, big ones just hurt.
	if p.rolling_attack() and spin_kills:
		match roll_tier():
			0:
				hit("spin", p.position.x)
			1:
				roll_shove(p, 1.0)
			_:
				roll_shove(p, Tuning.ROLL_HIT_BIG)
				p.bonk(position.x)  # (a big one: you bounce off it, both dazed)
		return
	if Session.twist == "giant" and spin_kills and roll_tier() == 0:  # (Remix: a giant just walks through the small ones)
		hit("throw", p.position.x)
		return
	if p.ramming():  # a yak at full tilt
		hit("throw", p.position.x)
		return
	if p.mount == "lizard" and p.can_stomp(hit_rect().position.y):
		# the lizard's feet stomp anything, spikes and all
		if stompable:
			stomped(p)
			_count_stomp(p)
		else:
			flip_die(signf(position.x - p.position.x))
		p.stomp_bounce()
		return
	# A ground pound flattens what it lands on and keeps going.
	if p.pound == Player.Pound.DROP and (stompable or spin_kills) and p.can_stomp(hit_rect().position.y):
		if stompable:
			stomped(p)
			_count_stomp(p)
		else:
			hit("spin", p.position.x)
		return
	if stompable and p.can_stomp(hit_rect().position.y):
		stomped(p)
		_count_stomp(p)
		p.stomp_bounce()
		return
	if harmful:
		p.hurt()


## How big this enemy is to a roll: 0 small, 1 medium, 2 big (by its hit box, or ROLL_TIERS).
func roll_tier() -> int:
	if ROLL_TIERS.has(type):
		return int(ROLL_TIERS[type])
	var area := size.x * size.y
	return 0 if area <= 1800.0 else (1 if area <= 3600.0 else 2)


## A roll ran into it, too big to bowl over: it flies back from you and lies stunned, as far and as long as
## you were rolling fast (Tuning.ROLL_HIT_*); the roll loses some speed.
func roll_shove(p: Player, weight: float) -> void:
	var k := clampf(absf(p.velocity.x) / Tuning.ROLL_SPEED, Tuning.ROLL_HIT_MIN, Tuning.ROLL_HIT_MAX) * weight
	var away := signf(position.x - p.position.x) if absf(position.x - p.position.x) > 1.0 else float(p.facing)
	shove_v = away * Tuning.SPIN_SHOVE_SPEED * k
	shove_t = Tuning.SPIN_SHOVE_TIME * maxf(k, 0.5)
	stun_t = maxf(stun_t, shove_t + Tuning.ROLL_HIT_STUN * k)
	velocity = Vector2.ZERO
	p.velocity.x *= 1.0 - Tuning.ROLL_HIT_DRAG
	Sfx.play(&"bump", position, 1.1 - 0.1 * minf(k, 2.0))
	world.effect("sparkle", hit_rect().get_center())


## A roll ran into it, too big to bowl over: you both reel for a moment.
func bonk(p: Player) -> void:
	stun_t = Tuning.BONK_TIME
	velocity = Vector2.ZERO
	p.bonk(position.x)


func hit(how: String, from_x: float) -> void:
	if dying:
		return
	if how == "spin" and not spin_kills:
		return
	if how == "spin" and spun and _spin_tick(from_x):
		return  # (a damage tick and a shove: not knocked out yet)
	if how == "throw" and not throw_kills:
		return
	flip_die(signf(position.x - from_x))


## A spin attack, with the "spin_kills" rule off: a red damage tick and a hard shove away, and only the
## Tuning.SPIN_HITS'th one knocks it out (false: this one does). One spin counts once.
func _spin_tick(from_x: float) -> bool:
	if bool(Session.rule("spin_kills")):
		return false  # (the old way: one spin)
	if world.tick_count - chip_tick < Tuning.SPIN_HIT_GAP:
		return true  # (the same spin, still going)
	chip_tick = world.tick_count
	chips += 1
	_red = true
	set_process(true)
	if chips >= Tuning.SPIN_HITS[clampi(roll_tier(), 0, Tuning.SPIN_HITS.size() - 1)]:
		return false
	var away := signf(position.x - from_x) if absf(position.x - from_x) > 1.0 else -dir
	shove_v = away * Tuning.SPIN_SHOVE_SPEED
	shove_t = Tuning.SPIN_SHOVE_TIME
	stun_t = maxf(stun_t, Tuning.SPIN_SHOVE_TIME)
	Sfx.play(&"bump", position, 0.9)
	world.effect("sparkle", hit_rect().get_center())
	return true


## A power-up attack landing (fireball, hammer, sun disc, arrow, blaster bolt, bubble, lasso, cutlass):
## an ordinary enemy is knocked out; a boss only takes a chip (Tuning.BOSS_CHIPS of them make one real
## hit). True if it was a boss: the shot stops there (it hit something big and solid).
func power_hit(from_x: float) -> bool:
	if not type.begins_with("boss_"):
		hit("star", from_x)
		return false
	chip()
	return true


## One chip off a boss: a red flash and a bump, and every Tuning.BOSS_CHIPS of them a real hit (its own
## full_hit(), or _take_hit()). Nothing while it's asleep (every boss's state 0), blinking from a real
## hit, in its intro, or keeping itself out of reach (can_chip()).
func chip() -> void:
	if dying or int(get("state")) == 0 or float(get("hurt_t")) > 0.0 or world.boss_intro > 0.0 \
			or (has_method(&"can_chip") and not call(&"can_chip")):
		Sfx.play(&"bonk", position, 1.4)  # (a clink: it shrugs that one off)
		return
	if world.tick_count - chip_tick < Tuning.BOSS_CHIP_GAP:
		return  # (still in its damage ticks)
	chip_tick = world.tick_count
	chips += 1
	_red = true
	set_process(true)
	if chips >= Tuning.BOSS_CHIPS:
		chips = 0
		if has_method(&"full_hit"):
			call(&"full_hit")
		else:
			call(&"_take_hit")
	else:
		Sfx.play(&"bump", position, 1.25)
		world.effect("sparkle", hit_rect().get_center())


## The chip's red flash (drawing only: the sim's state is chip_tick).
func _process(_delta: float) -> void:
	if not _red or world == null:
		set_process(false)
		return
	if world.tick_count - chip_tick >= Tuning.BOSS_CHIP_FLASH:
		_red = false
		modulate = Color.WHITE
		set_process(false)
		return
	modulate = Color(1.0, 0.3, 0.3)


func stomped(_p: Player) -> void:
	squash()


## Beaten: the nearest player's circle of Light a little brighter (SoulLight: presentation).
func _lit_by_kill() -> void:
	if dying or world == null:
		return
	var best: Player = null
	for p in world.players:
		if is_instance_valid(p) and not p.dead and (best == null or p.position.distance_squared_to(position) < best.position.distance_squared_to(position)):
			best = p
	if best != null:
		SoulLight.kill(best.slot)


func squash() -> void:
	_lit_by_kill()
	dying = true
	harmful = false
	death_t = 0.5
	collision_layer = 0
	play("squash")
	Sfx.play(&"stomp", position)


func flip_die(away: float) -> void:
	_lit_by_kill()
	dying = true
	flipping = true
	harmful = false
	death_t = 1.6
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2((away if away != 0.0 else 1.0) * 160.0, -560.0)
	if sprite != null:
		sprite.flip_v = true
	Sfx.play(&"kick", position)
	world.effect("poof", position + Vector2(0, -size.y * 0.5))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([dir, int(dying), death_t, stun_t, chips, chip_tick, shove_v, shove_t,
		int(flipping), int(harmful)]))


## Nearest alive player (ties go to the lower slot) or null.
func nearest_player(max_dist := INF) -> Player:
	var best: Player = null
	var best_d := max_dist
	for p in world.players:
		if p.is_dead():
			continue
		var d := p.position.distance_to(position)
		if d < best_d:
			best = p
			best_d = d
	return best
