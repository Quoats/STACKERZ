class_name Pvp

## Player vs player: while the "pvp" game rule is on (online: the host's), or in
## Battle, players' attacks hit each other with the moves they already have:
##   stomp ........ landing on someone's head (Battle only: with the PvP rule in a
##                  level, a plain jump onto a head stands on it, so stacking works)
##   pound ........ a ground pound onto someone (also flattens them for a moment)
##   pound beside .. one landing right next to someone shoves them away and stuns them (pound_beside: it costs
##                  them nothing; only a direct hit does)
##   spin ......... a spin in reach (a Cutlass reaches further)
##   roll ......... a roll, slide or air roll bowling into them
##   throw ........ a thrown friend flying into them
##   star / ram ... a Star, or a mount at full tilt
##   weapon ....... Lasso, Sun Disc, Blaster bolt, Bubble, arrows (their owner is safe)
##   sync ......... a synced pound's shockwave (the pounders are safe)
## A hit knocks the victim back (they can't steer for PVP_KNOCK_TIME), costs
## their newest power-up (or their mount), makes them blink for PVP_INVULN and
## marks who did it: if they're knocked out soon after (a pit, an enemy, Battle
## hearts), that's the attacker's KO. In normal levels a hit alone never knocks
## anyone out; Battle counts hearts (Minigame.on_pvp_hit).
## With the "teams" rule on, teammates can't hit each other (allies), whatever a
## bot's toggles say; no team means against everyone.
## Everything here is plain simulation, so it stays deterministic online.

const STRENGTH := {"stomp": 0.85, "pound": 1.3, "spin": 1.0, "roll": 1.0, "throw": 1.2, "star": 1.4,
	"ram": 1.3, "weapon": 0.9, "sync": 1.6}


static func on(world: World) -> bool:
	if world.minigame != null and world.minigame.pvp():
		return true  # (Battle, Laser Tag: fighting is the game)
	return bool(Session.rule("pvp"))  # (every other minigame, and the levels: the PvP rule - a scrap on the hill, a shove in the race)


## On the same side? (The "teams" rule, and neither of them team 0.)
static func allies(a: Player, b: Player) -> bool:
	if a.world != null and a.world.minigame != null and a.world.minigame.team_game():
		return Minigame.team_of(a.slot) == Minigame.team_of(b.slot)  # (Rugby's own sides)
	return a.team != 0 and a.team == b.team and Session.teams_on()


## Body contact attacks, once per tick (World._interact).
static func tick(world: World) -> void:
	if not on(world):
		return
	for a in world.players:
		if a.dead or a.is_warping() or a.finished or a.carrier != null:
			continue
		var kind := ""
		if a.has_star():
			kind = "star"
		elif a.ramming():
			kind = "ram"
		elif a.thrown and a.velocity.length() > 250.0:
			kind = "throw"
		elif a.rolling_attack():
			kind = "roll"
		if kind != "":
			var r := a.body_rect().grow(4.0)
			for v in world.players:
				if v != a and r.intersects(v.body_rect()):
					hit(world, a, v, kind)
		if a.spin_t > Tuning.SPIN_TIME - World.SPIN_HIT_TIME:
			var reach := World.SPIN_REACH * (Tuning.CUTLASS_REACH if a.has_power("cutlass") else 1.0)
			var zone := Rect2(a.position.x - reach, a.position.y - reach - 20.0, reach * 2.0, reach * 2.0)
			for v in world.players:
				if v != a and zone.intersects(v.body_rect()):
					hit(world, a, v, "spin")


## Landing on someone's head with PvP on (Stacking's contact pass asks first).
## Returns true when it was an attack (so no standing on them). Only a ground pound
## hurts - a plain or running jump lands on them and stacks, in a level or any
## minigame (stacking's the game) - but Battle and Laser Tag count stomps too.
static func head_landing(world: World, a: Player, b: Player, pounding: bool) -> bool:
	if not on(world) or a.input.is_held(InputFrame.GRAB):
		return false  # (holding GRAB: you meant to climb on, hands up)
	if not pounding and (world.minigame == null or not world.minigame.pvp()):
		return false  # a jump onto a friend's head is a ride, PvP or not (Battle's the exception)
	if not hit(world, a, b, "pound" if pounding else "stomp"):
		return false
	a.pound = Player.Pound.NONE
	a.velocity.y = Tuning.HEAD_BOUNCE
	a.jumps_used = 1
	a.jump_t = 0.0
	if pounding and b.carried == null and b.carrier == null:
		b.dizzy_t = Tuning.DIZZY_TIME
	return true


## `a`'s ground pound landed right beside `v` (World._pound_shock: in its reach, on the ground): shoved away and
## dazed. False when it isn't an attack (PvP off, a teammate, your own copy): a friend just bounces, as ever.
static func pound_beside(world: World, a: Player, v: Player) -> bool:
	if not on(world) or a.slot == v.slot or allies(a, v) or Stacking.same_stack(a, v):
		return false
	if v.finished or v.invuln > 0.0 or v.has_star() or v.bubble or v.pound_land_t > 0.0:
		return true  # (nothing happens to them; someone landing their own pound with you is in it together)
	var dir := signf(v.position.x - a.position.x)
	if dir == 0.0:
		dir = float(a.facing)
	if v.mount == "":
		v.bonk(a.position.x if v.position.x != a.position.x else v.position.x - dir)
	else:  # (in the saddle: shoved, not sat down)
		v.velocity.y = Tuning.BONK_KNOCK.y
		v.grounded = false
		v.jump_t = -1.0
	v.velocity.x = dir * Tuning.PVP_KNOCK_X
	v.knock_t = Tuning.PVP_KNOCK_TIME
	v.invuln = Tuning.PVP_INVULN
	v.last_hit_by = a.slot
	v.last_hit_t = Tuning.PVP_KO_CREDIT
	Sfx.play(&"kick", v.position, 1.1)
	world.effect("poof", v.position + Vector2(0, -24))
	world.float_text("POW!", v.position + Vector2(0, -90), Session.look_color(a.color))
	return true


## A weapon (laser, disc, lasso...) owned by slot `owner` touching players.
static func weapon_hits(world: World, owner: int, rect: Rect2) -> Player:
	if not on(world):
		return null
	var a := world._player(owner)
	for v in world.players:
		if v.slot != owner and rect.intersects(v.body_rect()) and hit(world, a, v, "weapon", rect.get_center().x):
			return v
	return null


## A synced pound's shockwave: everyone in reach but the pounders.
static func shockwave(world: World, group: Array[Player], center: Vector2, radius: float) -> void:
	if not on(world):
		return
	for v in world.players:
		if not group.has(v) and center.distance_to(v.body_rect().get_center()) <= radius:
			if v.bonk_t > 0.0 and group.any(func(g: Player) -> bool: return g.slot == v.last_hit_by):
				v.invuln = 0.0  # (the first of these pounds only shoved them: the big one still lands)
			hit(world, group[0], v, "sync", center.x)


## `a` (null: nobody's) hits `v`. Returns true if it landed.
static func hit(world: World, a: Player, v: Player, kind: String, from_x := NAN) -> bool:
	if v.dead or v.is_warping() or v.finished or v.invuln > 0.0 or v.has_star() or v.bubble:
		return false
	if a != null and (a == v or Stacking.same_stack(a, v) or allies(a, v)):
		return false
	var s: float = STRENGTH.get(kind, 1.0)
	var fx: float = from_x if not is_nan(from_x) else (a.position.x if a != null else v.position.x - v.facing)
	var dir := signf(v.position.x - fx)
	if dir == 0.0:
		dir = -float(v.facing)
	if v.carrier != null:
		Stacking.detach(v, Vector2.ZERO)
	if v.carried != null:
		Stacking.detach(v.carried, Vector2(dir * 200.0, -300.0))
	v.pound = Player.Pound.NONE
	v.air_roll = false
	v.velocity = Vector2(dir * Tuning.PVP_KNOCK_X * s, Tuning.PVP_KNOCK_Y * s)
	v.grounded = false
	v.jump_t = -1.0
	v.knock_t = Tuning.PVP_KNOCK_TIME
	v.invuln = Tuning.PVP_INVULN
	if a != null:
		v.last_hit_by = a.slot
		v.last_hit_t = Tuning.PVP_KO_CREDIT
	var shielded := v.mount != "" or not v.powers.is_empty()  # a mount or a power-up takes the hit
	if v.mount != "":
		v.dismount_mount(true, true, v.position.x - dir * 10.0)
	elif not v.powers.is_empty() and (world.minigame == null or not world.minigame.keeps_powers()):
		v.powers.pop_back()
	Rumble.buzz(v.pad, Rumble.HIT)
	Sfx.play(&"kick", v.position, 1.1)
	Sfx.play(&"hurt", v.position, 1.2)
	world.effect("poof", v.position + Vector2(0, -24))
	world.float_text("POW!", v.position + Vector2(0, -90), Session.look_color(a.color) if a != null else Color.WHITE)
	world.shake(3.0 + 2.0 * s)
	world.scatter_coins(v, dir)
	if world.minigame != null:
		world.minigame.on_pvp_hit(a, v, shielded)
	return true
