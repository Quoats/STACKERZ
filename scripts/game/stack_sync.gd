class_name StackSync extends RefCounted

## Stacks in sync, in the levels (Player) and on the islands (MapPlayer) alike. STACKERZ: the more of you on a
## stack the more power it has, and riders who move as one with the bottom - holding the same way, pressing the
## same jumps, rolls, spins and pounds as it does (within WINDOW ticks either side) - build up the stack's sync,
## which makes all of it run faster, jump higher and roll further. Like synced pounds, but always on, with no words
## on screen: a glow in the stack's colours grows round them as it builds (aura(), presentation).
## A rider's own jump or spin waits WINDOW ticks before it leaps off, so a press a moment ahead of the bottom's
## counts as in sync (and they stay on). The sim's: ints, on the same tick on every machine.

const WINDOW := 8           # ticks: presses this close together are one press
const FULL := 240           # a rider's sync, full (about 4 s of moving as one)
const PULSE := 45           # a press in sync
const MISS := 15            # the bottom pressed and this rider didn't follow
const ACTIONS: Array[int] = [InputFrame.JUMP, InputFrame.CROUCH, InputFrame.SPIN, InputFrame.POUND]
const RIDER_SPEED := 0.04   # each rider: this much faster (more players, more power)...
const RIDER_SPEED_MAX := 0.16
const RIDER_JUMP := 0.03    # ...and this much higher
const RIDER_JUMP_MAX := 0.12
const SYNC_SPEED := 0.2     # all of them fully in sync: this much faster again...
const SYNC_JUMP := 0.12     # ...and higher
const KICK := 0.08          # a jump or roll pressed in sync: that move this much stronger at once

const ROLL_EACH := 0.12     # rolling in step: the stack rolls along this much faster than it runs, for each rider rolling too...
const ROLL_EACH_MAX := 0.6
const ROLL_TOP := 0.16      # ...and boosts, slopes and rolled-out pounds can take it this much over their usual tops
const ROLL_TOP_MAX := 0.8

static var now := 0         # this tick (set by tick(), before anyone steps)


## Every tick, before the players step: who pressed what, and each rider's sync with its stack's bottom.
static func tick(players: Array, t: int) -> void:
	now = t
	for p in players:
		if p.input.pressed == 0:
			continue
		for i in ACTIONS.size():
			if _just(p, i):
				p.sync_press[i] = t
	for b in players:
		if b.carrier != null:
			continue
		if b.carried == null:
			b.stack_sync = 0
			continue
		var r = b.carried
		var sum := 0
		var n := 0
		while r != null:
			_rider(b, r, t)
			sum += int(r.stack_sync)
			n += 1
			r = r.carried
		b.stack_sync = sum / maxi(n, 1)  # (the bottom's: the stack's, for its glow)


## After the players step, each tick: a press in sync makes the move it started stronger (sync_kick) - once for each
## of the bottom's presses, so a stack of twelve isn't thrown into the sky twelve times over.
static func after(players: Array) -> void:
	for b in players:
		if int(b.sync_kicks) == 0:
			continue
		for i in ACTIONS.size():
			if int(b.sync_kicks) & (1 << i) != 0 and int(b.sync_hit[i]) != int(b.sync_press[i]):
				b.sync_hit[i] = b.sync_press[i]
				b.sync_kick(ACTIONS[i])
		b.sync_kicks = 0
	for b in players:
		if b.carrier == null:
			b.sync_roll = false
			if b.carried != null:
				_roll_along(b)


## Who's rolling with the bottom: a rider that presses the roll with it (within WINDOW), or any time while it rolls,
## curls up too, until the roll's over. The bottom rolling it on faster (the roll button again) leaves behind whoever
## neither presses with it nor holds on. Through the air between two rolls they stay with it.
static func _roll_along(b) -> void:
	var rolling: bool = b.sync_rolling()
	var over: bool = not rolling and b.sync_landed()
	var bt: int = b.sync_press[1]
	var r = b.carried
	while r != null:
		var rt: int = r.sync_press[1]
		if over:
			r.sync_roll = false
		elif rolling and rt >= now - WINDOW:
			r.sync_roll = true
		elif rolling and bt == now - WINDOW - 1 and absi(rt - bt) > WINDOW and not r.input.is_held(InputFrame.CROUCH):
			r.sync_roll = false
		r = r.carried


## How many riders are rolling with the bottom.
static func rollers(b) -> int:
	var n := 0
	var r = b.carried if b.carrier == null else null
	while r != null:
		n += int(r.sync_roll)
		r = r.carried
	return n


## The speed a roll settles at: `roll` alone; in step, faster than the stack runs (`run`), more so the more roll along.
static func roll_cruise(p, roll: float, run: float) -> float:
	var n := rollers(p)
	return roll if n == 0 else run * p.speed_mult() * (1.0 + minf(ROLL_EACH * n, ROLL_EACH_MAX))


## How far over its usual tops a roll can be boosted (1 alone).
static func roll_top(p) -> float:
	return 1.0 + minf(ROLL_TOP * rollers(p), ROLL_TOP_MAX)


## A rider curled up, rolling along with the stack right now (for how it's drawn, and what it does).
static func rolls_along(p) -> bool:
	if p.carrier == null or not p.sync_roll:
		return false
	var b = p
	while b.carrier != null:
		b = b.carrier
	return b.sync_rolling()


## What a bot riding a stack presses: what the bottom does, so the stack's sync builds - it leans their way, and jumps, spins
## and pounds with them. The better the bot, the closer behind them it is and the less it misses (a press it would be too
## late with it leaves: that would throw it off). A roll it always rolls along with.
static func bot_ride(p) -> Vector3:
	var b = p
	while b.carrier != null:
		b = b.carrier
	var skill := int(p.bot_skill)
	var held := int(b.input.held)
	var buttons := held & (InputFrame.CROUCH | InputFrame.RUN) if b.sync_rolling() or held & InputFrame.CROUCH != 0 else 0
	var way := Vector2.ZERO
	if BotMind.chance(p.slot, now / 30, 41) < 0.3 + 0.08 * skill:  # (has its mind on it, this half a second)
		way = b.sync_dir()
		buttons |= held & InputFrame.RUN
	var lag := int(BotRun._lag())
	for i: int in [0, 2, 3]:
		var at := int(b.sync_press[i])
		if at < now - WINDOW or BotMind.chance(p.slot, at, 42 + i) > 0.4 + 0.07 * skill:
			continue
		var when := at + BotMind.pick(p.slot, at, 1 + (9 - skill) / 2, 46)
		if now >= when and now < when + 2 and now + lag < at + WINDOW and (i != 0 or p.get(&"head_grace") == null or p.head_grace <= 0.0):
			buttons |= ACTIONS[i]
	return Vector3(way.x, way.y, buttons)


## The person on `p`'s stack (the lowest, when there's more than one), or null: it's all bots, or nobody's on it.
static func person(p, devices: Dictionary):
	var b = p
	while b.carrier != null:
		b = b.carrier
	while b != null:
		if not BotBrain.is_bot(int(devices.get(b.slot, 0))):
			return b
		b = b.carried
	return null


## Whose throw `p`'s stack shows (one dotted path a stack, PassHints and MapThrowHints): what a press of Grab does there. The
## lowest person's: what they hold, whoever's on their head, or, driving a stack of bots from its top, themselves off the
## head they're on. All bots: the bottom's. Presentation.
static func thrower(p, devices: Dictionary):
	if p.carrier == null and p.carried == null:
		return p
	var b = p
	while b.carrier != null:
		b = b.carrier
	var who = person(p, devices)
	if who == null:
		return b
	if who.carried != null or (who.held_item >= 0 if who is MapPlayer else who.held_prop != null):
		return who
	return who.carrier if who.stack_drive else b


## Everyone on `p`'s stack's colours, from the bottom up. Presentation.
static func colours(p) -> PackedColorArray:
	var b = p
	while b.carrier != null:
		b = b.carrier
	var out := PackedColorArray()
	while b != null:
		out.append(Session.look_color(b.color))
		b = b.carried
	return out


## `cols` in turn, each melting into the next: the one at `turn` (1.0: a whole colour on). Presentation.
static func blend(cols: PackedColorArray, turn: float) -> Color:
	var n := cols.size()
	if n == 1:
		return cols[0]
	var at := fposmod(turn, float(n))
	var i := mini(int(at), n - 1)
	return cols[i].lerp(cols[(i + 1) % n], smoothstep(0.3, 1.0, at - i))


## Every stack there is, its people from the bottom up, each as [slot, their sync]: what a pipe to another scene, or a 3D
## part, takes along (relink).
static func chains(players: Array) -> Array:
	var out: Array = []
	for b in players:
		if b.carrier != null or b.carried == null:
			continue
		var row: Array = []
		var q = b
		while q != null:
			row.append([int(q.slot), int(q.stack_sync)])
			q = q.carried
		out.append(row)
	return out


## ...and there they stand on each other again: `attach`(rider, base) for each.
static func relink(players: Array, rows: Array, attach: Callable) -> void:
	var by := {}
	for p in players:
		by[int(p.slot)] = p
	for row: Variant in rows:
		var under = null
		for one: Variant in (row as Array):
			var p = by.get(int(one[0]))
			if p == null or p.carrier != null or p.carried != null:
				continue
			if under != null:
				attach.call(p, under)
			p.stack_sync = clampi(int(one[1]), 0, FULL)
			under = p


## Whoever drives the stack `b` is the bottom of (drive()), or null.
static func driver(b):
	var r = b.carried
	while r != null:
		if r.stack_drive:
			return r
		r = r.carried
	return null


## Someone playing is up on `p`'s own head (or higher)?
static func under_person(p, devices: Dictionary) -> bool:
	var q = p.carried
	while q != null:
		if not BotBrain.is_bot(int(devices.get(q.slot, 0))):
			return true
		q = q.carried
	return false


# --- Driving a stack of bots -------------------------------------------------------------------------------
## The lowest person on a stack with a bot at its bottom drives it: every move they make is the bottom's (bot_carry), none
## of them takes them off. Grab does that: a tap throws (whoever's on their head, else them, off the head they're on), held
## for HOLD ticks it takes the whole stack apart. The sim's: the same on every machine.
const HOLD := 42
const HOLD_SHOW := 10  # (the ring shows from here; let go before it: a tap)


## Each tick, before anyone grabs: is `p` driving, and what their Grab asks: 0 nothing, 1 a throw, 2 all off.
static func drive(p, devices: Dictionary) -> int:
	p.stack_drive = false
	if p.carrier != null and not BotBrain.is_bot(int(devices.get(p.slot, 0))):
		var b = p
		while b.carrier != null:
			b = b.carrier
		p.stack_drive = BotBrain.is_bot(int(devices.get(b.slot, 0))) and person(p, devices) == p
	if not p.stack_drive:
		p.stack_hold = -1  # (a Grab held since before they were up there isn't for this)
		return 0
	if p.input.is_held(InputFrame.GRAB):
		if p.input.just(InputFrame.GRAB):
			p.stack_hold = 0
		if p.stack_hold >= 0:
			p.stack_hold += 1
			if p.stack_hold >= HOLD:
				p.stack_hold = -1
				return 2
		return 0
	var tap: bool = p.stack_hold >= 0 and p.stack_hold <= HOLD_SHOW
	p.stack_hold = -1
	return 1 if tap else 0


## How full the ring is (-1: none). Presentation.
static func hold_k(p) -> float:
	return clampf(float(p.stack_hold - HOLD_SHOW) / float(HOLD - HOLD_SHOW), 0.0, 1.0) if p.stack_drive and p.stack_hold > HOLD_SHOW else -1.0


# --- A bot picked up busy ----------------------------------------------------------------------------------
## It stays on your head and sees what it was at through (BotBusy), moving the whole stack; then it's yours again. The bot
## says so in its presses (InputFrame.BOT_DRIVE), so it's the same on every machine; Grab stays yours meanwhile.
const BUSY_WAIT := 45   # picked up: this many ticks for it to say so (online its presses take a while to come)...
const BUSY_MOST := 110  # ...and then this many to be done in


## `by` just picked `r` up. `pvp`: the two of them could fight (PvP on, not on one side).
static func grabbed(r, by, devices: Dictionary, pvp: bool) -> void:
	r.busy_on = false
	r.busy_t = BUSY_WAIT if BotBrain.is_bot(int(devices.get(r.slot, 0))) and not BotBrain.is_bot(int(devices.get(by.slot, 0))) \
		and not (pvp and struggles(r)) else 0


## Picked up by someone it's against, this bot fights its way off: one on another team, or out to get them.
static func struggles(r) -> bool:
	return Session.teams_on() and Session.team_of(r.slot) != 0 or r.bot_traits & (BotBrain.RIVAL | BotBrain.AGGRESSIVE) != 0


## Each tick, before anyone moves: a busy bot's presses are what the one carrying it does.
static func finish(players: Array, devices: Dictionary) -> void:
	for r in players:
		if r.busy_t <= 0:
			continue
		r.busy_t -= 1
		var b = r.carrier
		var busy: bool = b != null and b.carrier == null and not BotBrain.is_bot(int(devices.get(b.slot, 0))) \
			and r.input.held & InputFrame.BOT_MOVES == InputFrame.BOT_DRIVE
		if busy and not r.busy_on:
			r.busy_on = true
			r.busy_t = BUSY_MOST
		elif b == null or r.busy_on and (not busy or r.busy_t == 0):
			let_go(r)
			continue
		if r.busy_on:
			b.input = r.input.driving(b.input)


static func let_go(r) -> void:
	r.busy_t = 0
	r.busy_on = false


## The bots of a stack that's been taken apart: nobody's told to climb back on.
static func stand_down(p, devices: Dictionary) -> void:
	var b = p
	while b.carrier != null:
		b = b.carrier
	while b != null:
		if BotBrain.is_bot(int(devices.get(b.slot, 0))):
			b.bot_order = ""
			b.bot_order_t = 0.0
			b.bot_plan = ""
		b = b.carried


## A bot at the bottom of a stack with a person on it (`r`, however high up) does what they do: it goes where they point, as
## fast as they hold, and jumps, spins, pounds and rolls when they do - standing still too.
static func bot_carry(p, r) -> Vector3:
	var way: Vector2 = r.sync_dir()
	var held := int(r.input.held)
	var buttons := held & (InputFrame.RUN | InputFrame.CROUCH)
	for i: int in [0, 2, 3]:
		if p.input.is_held(ACTIONS[i]):
			buttons |= held & ACTIONS[i]  # (as high, and as long, as they hold it)
		elif int(r.sync_press[i]) > now - WINDOW + int(BotRun._lag()) + 1 and int(r.sync_press[i]) > int(p.sync_press[i]):
			buttons |= ACTIONS[i]
	return Vector3(way.x, way.y, buttons)


static func _just(p, i: int) -> bool:
	var f: InputFrame = p.input
	if f.just(ACTIONS[i]) or (i == 3 and f.just(InputFrame.DOWN)):
		return true
	if i != 1 or not f.just(InputFrame.RUN):
		return false
	var b = p  # (RUN rolls a roll on, too)
	while b.carrier != null:
		b = b.carrier
	return b.sync_rolling()


static func _rider(b, r, t: int) -> void:
	var d := 0
	var bd: Vector2 = b.sync_dir()
	var rd: Vector2 = r.sync_dir()
	if bd != Vector2.ZERO:
		var dot := bd.dot(rd)
		d += 1 if dot > 0.7 else (-1 if dot > -0.2 else -3)
		if dot > 0.7 and b.input.is_held(InputFrame.RUN) == r.input.is_held(InputFrame.RUN):
			d += 1
	elif rd != Vector2.ZERO:
		d -= 1
	for i in ACTIONS.size():
		var bt: int = b.sync_press[i]
		var rt: int = r.sync_press[i]
		if bt > int(r.sync_hit[i]) and absi(bt - rt) <= WINDOW and (bt == t or rt == t):
			r.sync_hit[i] = bt
			r.sync_wait[i] = 0  # (pressed with the bottom: the rider stays on)
			d += PULSE
			b.sync_kicks |= 1 << i  # (once a press, however many are with it: after() gives it)
		elif bt == t - WINDOW - 1 and bt > int(r.sync_hit[i]):
			d -= MISS
	r.stack_sync = clampi(int(r.stack_sync) + d, 0, FULL)


## A rider pressed action `i` (or didn't: `pressed` false): true when it's time to really leap off - WINDOW ticks
## after a press the bottom didn't make too. A press with the bottom's (just before, or in the next WINDOW) stays on.
static func rider_goes(r, i: int, pressed: bool) -> bool:
	if pressed and int(r.sync_wait[i]) == 0:  # (pressed again while it waits: still the first press's wait, or
		# someone mashing the button would never get off)
		var b = r
		while b.carrier != null:
			b = b.carrier
		if int(b.sync_press[i]) >= now - WINDOW:
			return false
		r.sync_wait[i] = WINDOW
		return false
	if int(r.sync_wait[i]) > 0:
		r.sync_wait[i] = int(r.sync_wait[i]) - 1
		return int(r.sync_wait[i]) == 0
	return false


## A stack's sync, 0 (none) to 1 (every rider fully in step), read off its bottom.
static func level(b) -> float:
	var r = b.carried
	var sum := 0
	var n := 0
	while r != null:
		sum += int(r.stack_sync)
		n += 1
		r = r.carried
	return float(sum) / float(FULL * maxi(n, 1)) if n > 0 else 0.0


static func riders(b) -> int:
	var n := 0
	var r = b.carried
	while r != null:
		n += 1
		r = r.carried
	return n


## How much faster the bottom of a stack runs and rolls (1 alone, or riding).
static func speed_power(p) -> float:
	if p.carrier != null or p.carried == null:
		return 1.0
	return (1.0 + minf(RIDER_SPEED * riders(p), RIDER_SPEED_MAX)) * (1.0 + SYNC_SPEED * level(p))


## How much higher the bottom of a stack jumps (1 alone).
static func jump_power(p) -> float:
	if p.carrier != null or p.carried == null:
		return 1.0
	return (1.0 + minf(RIDER_JUMP * riders(p), RIDER_JUMP_MAX)) * (1.0 + SYNC_JUMP * level(p))


## Each rider stands this much of the way back up from the lean of the one below (their feet still on its head), so a
## tower on a slope bends up straight instead of lying over. Presentation.
const STAND_UP := 0.25


## How much of its own sway each rider adds to the tower's bend: all of it on a small stack, less on a tall one
## (it bends, it never curls over). Presentation.
static func sway_share(p) -> float:
	var b = p
	while b.carrier != null:
		b = b.carrier
	return minf(1.0, 2.5 / float(maxi(riders(b), 1)))


# --- Presentation ------------------------------------------------------------------------------------------

## How bright `p`'s sync glow is, 0..1 (a rider: its own sync; the bottom: the stack's). Presentation.
static func aura(p) -> float:
	if p.carrier == null and p.carried == null:
		return 0.0
	if p.busy_on:
		return 1.0  # (it has the stack: lit up gold, aura_color)
	return smoothstep(0.04, 0.85, float(p.stack_sync) / float(FULL))


## The glow's colour: each player's own, bright (a stack burns in all its players' colours). Presentation.
static func aura_color(p) -> Color:
	if p.busy_on:
		return Color(1.0, 0.82, 0.25)
	var c := Session.look_color(int(p.color))
	if c.s < 0.15:  # (white, grey, black: a pale fire, not a made-up hue)
		var v := maxf(c.v, 0.75)
		return Color(v, v, v)
	return Color.from_hsv(c.h, clampf(c.s * 1.1, 0.5, 0.95), 1.0)
