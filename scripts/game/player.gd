class_name Player extends CharacterBody2D

## One player. The World calls tick()/step() in a fixed order every physics frame;
## players never look each other up. Everything under "Simulation state" is
## gameplay state (what a future netcode snapshot would contain). _process only
## reads it to drive visuals.

enum Mode { NORMAL, CROUCH, CRAWL, SLIDE, ROLL, RECOVER }
enum Warp { NONE, SINK, INSIDE, RISE }
enum Pound { NONE, WINDUP, DROP }

const LAYER_PLAYERS := 2
const MASK_WORLD := 1
const MASK_ONEWAY := 8
## Power-ups that use the spin button: you hold one of these at a time.
const WEAPONS: Array[String] = ["lasso", "sun_disc", "blaster", "cutlass", "bubbles", "bow", "fire_flower", "hammer"]

var slot := 0
var color := 0
var input := InputFrame.new()

# --- Simulation state ---
var mode := Mode.NORMAL
var mode_t := 0.0
var facing := 1
var grounded := false
var jumps_used := 0
var coyote_t := 0.0
var buffer_t := 0.0
var jump_t := -1.0          # time since a cuttable jump started, -1 when none
var spin_t := 0.0
var spin_cd := 0.0
var spin_age := 0.0          # how long the current spin has gone (a held one keeps going: the turn and its sound)
var spin_hold := false       # SPIN held down since this spin began: it keeps going (a fresh press never extends one)
var grab_cd := 0.0
var pickup_cd := 0.0
var head_grace := 0.0
var drop_t := 0.0
var invuln := 0.0
var thrown := false
var carrier: Player = null  # who I am standing on / held by
var carried: Player = null  # who is on my head
var stack_drive := false     # up on a stack of bots, and it does as they do (StackSync.drive)
var stack_hold := -1         # ...for how many ticks they've held Grab on it (-1: not)
var busy_on := false         # a bot picked up busy, finishing what it was at: it moves the stack (StackSync.finish)...
var busy_t := 0              # ...for this many ticks more at most (not on: this long for it to say it's busy)
var stack_sync := 0          # on a stack: how in step with its bottom (StackSync; the bottom's: the stack's)
var sync_press := PackedInt32Array([-1000, -1000, -1000, -1000])  # the tick each of StackSync.ACTIONS was last pressed
var sync_hit := PackedInt32Array([-1000, -1000, -1000, -1000])    # the bottom's press each was last matched with
var sync_roll := false       # a rider rolling along with its stack's bottom (StackSync)
var sync_kicks := 0          # the bottom's presses matched this tick (bits; StackSync.after)
var sync_wait := PackedInt32Array([0, 0, 0, 0])  # a rider's jump / spin waiting to see if the bottom presses it too
var _lean := 0.0             # a rider's sway on the stack, and how fast it's swaying (presentation)
var _lean_v := 0.0
var _lean_bv := 0.0          # (the bottom's speed last frame: how hard it sped up or braked)
var climb_t := 0.0
var climb_dur := 0.0
var climb_from := Vector2.ZERO
## Power-ups held, oldest first: "speed", "jump", "triple_jump", "wings", or a new world's
## (lasso, spurs, cutlass, parrot, ankh, sun_disc, blaster, moon_boots). Movement ones
## stack (you keep them all); the spin-button weapons (WEAPONS) replace each other.
## Each hit takes the newest one.
var powers: Array[String] = []
var pet_perk := ""  # the buddy's (PetGrowth.give_perk): one of PetGrowth.POWERS, or none
var pet_pull := 0   # how strong each perk is (1-8: how grown the pet giving it is; 0: not on)
var pet_swim := 0
var pet_sniff := 0
var pet_lucky := 0
var pet_wise := 0
var pet_brave := 0
var luck_n := 0    # coins since its Lucky Charm's last extra one (PetGrowth.lucky)
var skills := {}   # the buddy's other skills: {which: its rank} (PetGrowth.SKILLS)
var skill_n: Array[int] = [0, 0, 0, 0]  # their counts (PetGrowth.Count)
var guard_t := 0.0  # till its Guardian Bubble's back (s)
## The newest power-up ("" for none). Setting it means "just this one" (or none).
var power: String:
	get:
		return powers.back() if not powers.is_empty() else ""
	set(v):
		powers.clear()
		if v != "":
			powers.append(v)
var world: World            # set by the World (the power-ups that reach out: lasso, disc, blaster)
var power_cd := 0.0         # lasso / blaster cooldown
var dash_t := 0.0           # Spurs: dashing
var dashed := false         # Spurs: this jump's dash is used
var last_ground := Vector2.ZERO  # Ankh: the last solid ground stood on
var pad := -1               # this machine's controller for this player (rumble), -1: none
var hat := -1               # cosmetic (Hats index, -1: none): drawn on the head, nothing else
var _hat_sprite: Sprite2D
var _extras: Array[CostumeExtras2D] = [null, null]  # a costume's pieces behind / in front of the body (2D)
var star_t := 0.0           # star invincibility time left
var dead := false
var dead_t := 0.0           # time until respawn
var dead_pop := false       # true: popped by an enemy (visible arc); false: fell / sank
var floor_friction := 1.0   # 1 normal, low on ice
var level: Level            # set by the World (floor friction lookups)
var finished := false
var held_prop: Entity = null  # a rock, pot or barrel carried over the head (prop.gd)
var offscreen_t := 0.0  # off the camera, away from the group: World knocks you out at OFFSCREEN_KO (OffscreenLens shows it)
var prev_pos := Vector2.ZERO
var fall_speed := 0.0       # vertical speed before this tick's move
var air_jumped := false     # last jump was a mid-air one (animation)
var land_t := 0.0
var hard_land := false
var warp := Warp.NONE        # going through a warp pipe (the World runs the group warp)
var warp_t := 0.0
var warp_mouth := Vector2.ZERO  # center top of the pipe
var warp_hop := 0.0          # sideways speed when popping out
var warp_portal := false
var up_now := false            # Up held this tick, and last tick (sim): a portal wants a fresh push of Up,
var up_was := false            # not W held to jump (a keyboard's W is Up and Jump) or a stick aiming high
var up_stand := false          # ...pushed this tick while standing (before this tick's jump: W enters, too)     # this warp is a portal's (2D <-> 3D): drawn into its middle, spinning away, not down a pipe
var jump_chain := 0          # 1-3: step of a Mario-style triple jump (0: none)
var chain_t := 0.0           # after landing a chain jump: time left to jump the next step
var flip_t := 0.0            # cartwheel (third chain jump) time left
var air_roll := false        # curled up, fast-falling to the ground (C / LT in mid-air)
var costume := ""            # the costume worn (Costumes id, "" none): presentation only
var team := 0                # the "teams" rule: its side (Session.TEAMS, 0 none; Pvp.allies)
var bot_owners := 0          # a bot: who manages and signals it (BotBrain.answers_to; 0: public)
var bot_skill := 5           # a bot: how good it is, 1 to 9
var bot_traits := BotBrain.DEFAULT_TRAITS  # a bot: what it cares about (BotBrain.TRAITS)
var bot_warp := BotBrain.WARP_DEFAULT  # a bot: how many tiles away from the leader it warps to them
var bot_learn := ""  # a bot: at level 10, what it may change about itself, and has (BotLearn)
var bot_follow: int:
	get: return BotBrain.follow_of(bot_traits)          # a bot: who it goes with (BotMind.AUTO, NEAREST, NOBODY, or PICK + a slot)
var bot_mind: RefCounted = null  # a bot: what it has in mind (BotMind; only on the machine that thinks for it)
var bot_order := ""          # a bot: what it was signalled to do ("attack", "stack")...
var bot_order_t := 0.0       # ...for how much longer...
var bot_from := -1           # ...by which slot
var bot_for := -1            # ...and who told it last (who its coins are for: the same on every machine)
var signal_kind := ""        # the signal bubble over this player's head (presentation)
var signal_t := 0.0
var bot_x := 0.0             # a bot's memory (BotBrain): where it was at its last check...
var bot_stuck := 0.0         # ...how long it hasn't got anywhere...
var bot_jump := 0            # ...and how many ticks of Jump it has left to hold
var bot_plan := ""           # ...what it's up to ("" follow, "lift", "plate", "lever", "perch")...
var bot_target: Entity = null  # ...the switch it's going for...
var bot_skip: Dictionary = {}  # ...entity id -> tick to leave that switch alone until...
var bot_help := 0.0          # ...how long the leader has looked stuck...
var bot_wait := 0.0          # ...how long this lift has taken...
var bot_dir := 0.0           # ...which way to throw...
var bot_high := false        # ...and whether high, over what stopped the leader
var bot_ground_y := 0.0      # ...and the height of the last floor it stood on (where its climbing is planned from)
var bot_hop: Dictionary = {}  # ...and the hop of its route it is on (BotNav.next_hop)
var roll_jump_t := 0.0       # a roll jump's leap: time left that it keeps its speed through the air
var pound_land_t := 0.0      # just landed a ground pound: time left to pound-jump (or roll out of it)
var pound_run := false       # RUN pressed afresh since this pound began (and still held): it rolls out on landing
var bonk_t := 0.0            # rolled into a medium enemy: dazed (no control, the stunned pose) this long
var cheer_t := 0.0           # a crown just found: held up overhead this long (no control, nothing hurts)
const CHEER_TIME := 1.5
## A dance done by hand (the dance wheel: WheelInput.DANCES). You can walk while dancing (just walking: no running,
## crouching or looking up); it goes on till you jump, attack, grab or pound (DANCE_STOP), leave the ground or
## DANCE_TIME is up. Started from input, so it's the same on every machine.
var dance := ""
var dance_t := 0.0
const DANCE_TIME := 6.0
const DANCE_STOP := InputFrame.JUMP | InputFrame.SPIN | InputFrame.GRAB | InputFrame.POUND | InputFrame.CROUCH
## What's left of the input while dancing: walking only (DANCE_STOP has ended it before this).
const DANCE_KEEP := ~(InputFrame.RUN | InputFrame.CROUCH | InputFrame.DOWN | InputFrame.JUMP | InputFrame.POUND)
var stun_on_land := false    # thrown off a bonked stack: dazed too once you land
var pound_jump_armed := false  # Jump pressed during this pound and still held: the landing pound-jumps at once
var lives := Tuning.START_LIVES
var use_lives := false       # NSMBW lives + bubbles (the World sets it)
var bubble := false          # floating in a bubble: still `dead` (out of play) until someone pops it
var bubble_t := 0.0
var bubble_heading := -PI * 0.5  # where the bubble's flying (World._update_bubbles), and how long since it was steered
var bubble_idle_t := 0.0
var out := false             # no lives left: sits out the rest of the level
var death_pos := Vector2.ZERO
var stomp_chain := 0         # stomps in a row without touching the ground
var pending_1up := 0         # 1-ups earned this tick; the World hands them out
var pound := Pound.NONE      # ground pound: a flip in the air, then straight down
var pound_t := 0.0
var pound_landed := false    # a pound hit the ground this tick (the World shakes things)
var pound_tick := -1000       # World.tick_count of the last pound landing (synced pounds)
var sync_tick := -1000        # ...and of the last synced pound this player was part of
var dizzy_t := 0.0           # flattened by someone's ground pound: stuck crouching
var knock_t := 0.0           # PvP: knocked back by another player (the stick can't steer until it runs out)
var last_hit_by := -1        # PvP: who hit you last (slot), for a while (last_hit_t), so a fall is their KO
var last_hit_t := 0.0
var mount := ""              # riding a mount: a Mount.KINDS value, e.g. "lizard" ("" on foot)
var mount_ent: Entity = null
var flutter_t := 0.0         # lizard: flutter (saucer: hover) used up this jump
var swim := false            # turtle (or treading water): floating in liquid this tick (worked out from the position)
var paddle_t := 0.0          # knocked off a turtle: time left treading water before you sink (World._interact)
var in_water := false        # swimming in "w" water this tick (worked out from the position)
var surfaced := false        # ...and floating at the top (not diving): paddling, head out (_swim_physics)
var ladder := false          # climbing a ladder ("|" tiles): no gravity, up / down moves
var wind := 0.0              # a fan's push this tick (fans add it; step spends it)
var wall_dir := 0            # sliding down a wall on this side (-1 left, 1 right; 0: not)
var wall_side := 0           # the side of the last wall slid down (a wall jump kicks away from it)
var wall_t := 0.0            # time left to still wall jump after letting go of that wall
var wall_lock := 0.0         # just kicked off a wall: no steering back toward it yet
var kicked_side := 0         # the side of the wall last kicked off (0 once you land): not that side again
var jet_fuel := Tuning.JET_FUEL  # Jetpack: thrust left (refilled on the ground)
var jet_on := false          # Jetpack: thrusting this tick
## Twin Berry: this body is a copy of that player (World.add_twin), null for a real player. A copy takes its
## owner's input and power-ups every tick, moves on its own, and pops at the first hit (World._update_twins).
var twin_of: Player = null
var twin_id := 0             # ...the copy's number in this level (online corrections and the sync check)
var twin_seen := Vector2.ZERO  # ...where its owner was last tick (a jump means a teleport: it follows)
var twin_away := false       # ...tucked away while its owner goes through a pipe (it comes out beside them)

var sprite: AnimatedSprite2D
var _climb_anim := 0.0       # presentation: hand-over-hand flip while climbing
var _bubble_fx: Node2D
var _mount_sprite: AnimatedSprite2D
var _mount_shown := ""
var _mount_sprinting := false   # (presentation) the mount's sprint effects are on
var _mount_trail_t := 0.0
var fx: Node2D               # squash & stretch pivot at the feet (presentation)
var _held_blaster: HeldBlaster  # presentation: the Blaster in hand
var shape: CollisionShape2D
var _rect: RectangleShape2D


func _init() -> void:
	collision_layer = LAYER_PLAYERS
	collision_mask = MASK_WORLD | MASK_ONEWAY
	floor_snap_length = 16.0
	floor_max_angle = deg_to_rad(50.0)
	floor_constant_speed = true
	_rect = RectangleShape2D.new()
	shape = CollisionShape2D.new()
	shape.shape = _rect
	add_child(shape)
	_set_height(Tuning.BODY_H)
	fx = Node2D.new()
	fx.position = Vector2(0, Tuning.FEET_Y)
	# (the figure and all it wears are placed every frame, on the frame it shows: smoothed between physics ticks each
	# piece trailed the body by its own bit - shoes off the feet at a run. The player itself is still smoothed)
	fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tilt = GroundTilt.new()  # leans the figure, hat and mount with slopes (presentation only)
	tilt.name = "GroundTilt"
	tilt.pivot = Vector2(0, Tuning.FEET_Y)
	add_child(tilt)
	tilt.add_child(fx)
	sprite = AnimatedSprite2D.new()
	sprite.position = Tuning.SPRITE_OFFSET - fx.position
	fx.add_child(sprite)
	sprite.add_child(TeamGlow.new(self))  # (teams on: a ring in the team's colour, behind the figure)
	_held_blaster = HeldBlaster.new(self)  # (the Blaster in your hand while you have it)
	fx.add_child(_held_blaster)
	fx.add_child(PowerLooks.Looks2D.new(self))  # (every other power-up you carry, held or worn)
	_bubble_fx = BubbleFx.new()
	_bubble_fx.visible = false
	add_child(_bubble_fx)
	_mount_sprite = AnimatedSprite2D.new()
	_mount_sprite.visible = false
	_mount_sprite.z_index = -1
	fx.add_child(_mount_sprite)
	add_child(Tag.new())


func setup(p_slot: int, p_color: int) -> void:
	slot = p_slot
	color = p_color
	name = "P%d" % (slot + 1)
	SpriteLibrary.dress(sprite, color, costume)
	sprite.play(&"idle")


# --- the new worlds' power-ups ---------------------------------------------------

const FIRE_HAND := Vector2(26.0, -24.0)  # where a fireball leaves from

## The power-ups that use the spin button. Returns true if one did (no spin then).
func _power_spin() -> bool:
	if world == null or carried != null or mount != "":
		return false
	match weapon():
		"lasso":
			if power_cd <= 0.0:
				_lasso()
			return true
		"sun_disc":
			if not world.entities.any(func(e: Entity) -> bool: return e.type == "sun_disc" and e.alive and int(e.prop("owner", -1)) == slot):
				world.spawn("sun_disc", position + Vector2(facing * 24.0, -24.0), {"owner": slot, "dir": facing})
				Vfx.sound(&"throw", position, color, 1.3, facing)
			return true
		"blaster":
			if power_cd <= 0.0:
				power_cd = Tuning.BLASTER_COOLDOWN
				world.spawn("laser", position + Vector2(facing * 30.0, -26.0), {"dir": facing, "owner": slot})
				Vfx.sound(&"beep", position, color, 1.6, facing)
				if _held_blaster != null:
					_held_blaster.kick()  # (presentation: the recoil and muzzle flash)
			return true
		"bubbles":
			var out := 0
			for e in world.entities:
				if e.type == "bubble_shot" and e.alive and int(e.prop("owner", -1)) == slot:
					out += 1
			if power_cd <= 0.0 and out < Tuning.BUBBLE_MAX:
				power_cd = Tuning.BUBBLE_COOLDOWN
				world.spawn("bubble_shot", position + Vector2(facing * 42.0, -28.0), {"dir": facing, "owner": slot})
				Vfx.sound(&"bubble", position, color, 1.2, facing)
			return true
		"fire_flower":
			var out := world.entities.filter(func(e: Entity) -> bool:
				return e.type == "fire_shot" and e.alive and int(e.prop("owner", -1)) == slot).size()
			if power_cd <= 0.0 and out < Tuning.FIRE_MAX:
				power_cd = Tuning.FIRE_COOLDOWN
				var ball := world.spawn("fire_shot", position + FIRE_HAND * Vector2(facing, 1.0), {"dir": facing, "owner": slot})
				if ball != null:
					ball.call("lock_on", Aim2D.target(self, ball.position, null, true))
				Vfx.sound(&"fireball", position, color, 1.0, facing)
			return true
		"hammer":
			var out := world.entities.filter(func(e: Entity) -> bool:
				return e.type == "hammer_shot" and e.alive and int(e.prop("owner", -1)) == slot).size()
			if power_cd <= 0.0 and out < Tuning.HAMMER_MAX:
				power_cd = Tuning.HAMMER_COOLDOWN
				world.spawn("hammer_shot", position + Vector2(facing * 20.0, -40.0),
					{"vx": facing * Tuning.HAMMER_VX + velocity.x * 0.3, "vy": Tuning.HAMMER_VY, "owner": slot})
				Vfx.sound(&"hammer", position, color, 1.0, facing)
			return true
		"bow":
			if power_cd <= 0.0:
				power_cd = Tuning.BOW_COOLDOWN
				var lift := Tuning.ARROW_LIFT_UP if input.move_y < -0.5 else Tuning.ARROW_LIFT
				world.spawn("arrow", position + Vector2(facing * 30.0, -30.0),
					{"vx": facing * Tuning.ARROW_SPEED, "vy": lift, "owner": slot})
				Vfx.sound(&"throw", position, color, 1.5, facing)
			return true
	return false


## Lasso: the rope flies ahead; the first enemy in reach is knocked out, or else
## a friend in reach gets yanked over to you.
func _lasso() -> void:
	power_cd = Tuning.LASSO_COOLDOWN
	var from := position + Vector2(0, -24)
	var end := from + Vector2(facing * Tuning.LASSO_REACH, 0)
	var best: Entity = null
	var best_d := Tuning.LASSO_REACH
	for e in world.entities:
		if e is Enemy and e.alive and e.active and not e.dying:
			var d: Vector2 = e.hit_rect().get_center() - from
			if d.x * facing > 0.0 and absf(d.x) < best_d and absf(d.y) < 90.0:
				best = e
				best_d = absf(d.x)
	if best != null:
		end = best.hit_rect().get_center()
		(best as Enemy).power_hit(position.x)  # (a boss: a chip)
	else:
		var pal: Player = null
		var pal_d := Tuning.LASSO_REACH
		for q in world.players:
			if q == self or q.dead or q.carrier != null or Stacking.same_stack(self, q) or q.is_warping():
				continue
			var d := q.position - position
			if d.x * facing > 0.0 and absf(d.x) < pal_d and absf(d.y) < 140.0:
				pal = q
				pal_d = absf(d.x)
		if pal != null:
			end = pal.position + Vector2(0, -24)
			if Pvp.on(world):  # PvP: the rope's a whip
				Pvp.hit(world, self, pal, "weapon")
			else:
				pal.launch(-380.0)
				pal.velocity.x = -facing * Tuning.LASSO_PULL
	Juice.lasso(world._fx, from, end)
	Vfx.sound(&"throw", position, color, 0.8, facing)


## Ankh: instead of a knock-out (or a pit), back on the last solid ground, blinking.
func _ankh_save() -> void:
	powers.erase("ankh")
	if carrier != null:
		Stacking.detach(self, Vector2.ZERO)
	if carried != null:
		Stacking.detach(carried, Vector2.ZERO)
	position = last_ground if last_ground != Vector2.ZERO else position
	prev_pos = position
	velocity = Vector2.ZERO
	invuln = Tuning.ANKH_INVULN
	pound = Pound.NONE
	Vfx.sound(&"one_up", position, color, 1.0, facing)
	Vfx.spawn("heal", position + Vector2(0, -24), color)
	if world != null:
		world.effect("sparkle", position + Vector2(0, -24))
		world.hud.flash("%s was saved by the Ankh!" % Session.tag_of(slot), 1.5, Art.icon("power_ankh"), Session.look_color(color))


## A hat to wear (Hats index, -1 for none).
## A shop trail ("" none): presentation only.
func set_trail(kind: String) -> void:
	var old := get_node_or_null(^"Trail")
	if old != null:
		remove_child(old)  # (so the new one gets the name)
		old.queue_free()
	if kind != "":
		add_child(Trail.new(kind, color))


func set_hat(i: int) -> void:
	hat = i
	if _hat_sprite == null:
		_hat_sprite = Sprite2D.new()
		_hat_sprite.centered = false
		_hat_sprite.scale = Vector2.ONE * SpriteLibrary.sheet_scale()  # (the figure is drawn at 1 / that)
		sprite.add_child(_hat_sprite)
	_hat_sprite.texture = Hats.texture(i)
	_hat_sprite.offset = -Hats.sprite_anchor(i) + Hats.tweak(i, "level")  # (a few sit better nudged by hand)
	_hat_sprite.visible = i >= 0


## Keep the hat on the head: where the top of the head is in this exact frame. (And the costume's pieces
## - a cape, ears - on their bones: CostumeExtras2D.)
func _place_hat() -> void:
	_place_extras()
	if _hat_sprite == null or hat < 0:
		return
	var h := Hats.head_2d(sprite.animation, sprite.frame)
	var flip := -1.0 if sprite.flip_h else 1.0
	var k := SpriteLibrary.sheet_scale()  # (the sprite is drawn at 1 / k)
	_hat_sprite.position = Vector2((h.x - SpriteLibrary.FRAME * 0.5) * flip, h.y - SpriteLibrary.FRAME * 0.5) * k
	_hat_sprite.flip_h = sprite.flip_h
	_hat_sprite.rotation = deg_to_rad(h.z) * flip


## A new colour picked in the pause menu: same animation, new look.
func set_color(c: int) -> void:
	color = c
	SpriteLibrary.dress(sprite, color, costume)


## A costume (Costumes; "" none): presentation only.
func set_costume(id: String) -> void:
	costume = id
	SpriteLibrary.dress(sprite, color, costume)
	var split: Array = CostumeExtras2D.pieces_of(id)
	for k in 2:
		var list: Array = split[k]
		if list.is_empty():
			if _extras[k] != null:
				_extras[k].queue_free()
				_extras[k] = null
			continue
		if _extras[k] == null:
			_extras[k] = CostumeExtras2D.new()
			_extras[k].front = k == 1
			_extras[k].show_behind_parent = k == 0  # (a cape, a tail: behind the body)
			sprite.add_child(_extras[k])
		_extras[k].pieces.assign(list)
		_extras[k].queue_redraw()


func _place_extras() -> void:
	var flip := -1.0 if sprite.flip_h else 1.0
	var k := SpriteLibrary.sheet_scale()
	for e: CostumeExtras2D in _extras:
		if e == null:
			continue
		e.scale = Vector2(flip, 1.0) * k
		e.position = Vector2(-SpriteLibrary.FRAME * 0.5 * flip, -SpriteLibrary.FRAME * 0.5) * k
		e.show_frame(sprite.animation, sprite.frame, velocity, get_process_delta_time())


# ============================================================================
# Simulation
# ============================================================================

## Timers. Runs for every player, carried or not, before anyone moves.
func tick(dt: float) -> void:
	prev_pos = position
	if cheer_t > 0.0:  # holding up a crown just found: nothing pressed counts (CrownGet shows it), nothing hurts
		cheer_t = maxf(cheer_t - dt, 0.0)
		invuln = maxf(invuln, cheer_t)
	if dance != "":
		dance_t -= dt
		if dance_t <= 0.0 or dead or not grounded or carrier != null or mount != "" or input.pressed & DANCE_STOP != 0:
			dance = ""
		else:  # (dancing along: a walk, nothing more)
			input.held &= DANCE_KEEP
			input.move_y = 0.0
	up_was = up_now
	up_now = input.move_y < -0.6
	up_stand = up_now and not up_was and grounded
	if dead:
		dead_t -= dt
		if bubble:
			bubble_t += dt
		return
	coyote_t = maxf(coyote_t - dt, 0.0)
	buffer_t = maxf(buffer_t - dt, 0.0)
	if input.just(InputFrame.RUN) and not finished and not is_a_bot():
		Sfx.play(&"sprint_on", position, 1.0, false)  # (a little cue: sprint's on. Presentation only)
	# Holding SPIN keeps a spin going (still attacking, still floating down) until you let go.
	if not input.is_held(InputFrame.SPIN):
		spin_hold = false
	if spin_t > 0.0 and spin_hold and pound == Pound.NONE and not air_roll and dizzy_t <= 0.0 \
			and bonk_t <= 0.0 and not dead:
		spin_t = maxf(spin_t, Tuning.SPIN_TIME - World.SPIN_HIT_TIME * 0.5)
		spin_cd = maxf(spin_cd, Tuning.SPIN_HOLD_COOLDOWN + spin_t)
		var turns := int(spin_age / 0.45)
		spin_age += dt
		if int(spin_age / 0.45) != turns:
			Sfx.play(&"spin", position, 1.0 + 0.04 * float(turns % 3), false)
	elif spin_t > 0.0:
		spin_age += dt
	else:
		spin_age = 0.0
	spin_t = maxf(spin_t - dt, 0.0)
	spin_cd = maxf(spin_cd - dt, 0.0)
	grab_cd = maxf(grab_cd - dt, 0.0)
	pickup_cd = maxf(pickup_cd - dt, 0.0)
	head_grace = maxf(head_grace - dt, 0.0)
	invuln = maxf(invuln - dt, 0.0)
	climb_t = maxf(climb_t - dt, 0.0)
	land_t = maxf(land_t - dt, 0.0)
	if drop_t > 0.0:
		drop_t -= dt
		if drop_t <= 0.0:
			set_collision_mask_value(4, true)
	star_t = maxf(star_t - dt, 0.0)
	guard_t = maxf(guard_t - dt, 0.0)
	power_cd = maxf(power_cd - dt, 0.0)
	dash_t = maxf(dash_t - dt, 0.0)
	flip_t = maxf(flip_t - dt, 0.0)
	roll_jump_t = maxf(roll_jump_t - dt, 0.0)
	bonk_t = maxf(bonk_t - dt, 0.0)
	pound_land_t = maxf(pound_land_t - dt, 0.0)
	# RUN only counts toward rolling out of a pound if pressed again after the pound
	# began: a sprint held straight through the pound lands still sprinting.
	# Jump pressed any time during the pound and held down: the landing springs you straight up.
	if pound != Pound.NONE:
		if input.just(InputFrame.JUMP):
			pound_jump_armed = true
		elif not input.is_held(InputFrame.JUMP):
			pound_jump_armed = false
	if pound != Pound.NONE or pound_land_t > 0.0:
		if input.just(InputFrame.RUN):
			pound_run = true
		elif not input.is_held(InputFrame.RUN):
			pound_run = false
	else:
		pound_run = false
	dizzy_t = maxf(dizzy_t - dt, 0.0)
	knock_t = maxf(knock_t - dt, 0.0)
	last_hit_t = maxf(last_hit_t - dt, 0.0)
	if last_hit_t <= 0.0:
		last_hit_by = -1
	paddle_t = maxf(paddle_t - dt, 0.0)
	wall_t = maxf(wall_t - dt, 0.0)
	wall_lock = maxf(wall_lock - dt, 0.0)
	if chain_t > 0.0:
		chain_t -= dt
		if chain_t <= 0.0:  # too slow: the chain is over
			chain_t = 0.0
			jump_chain = 0
	if input.just(InputFrame.JUMP):
		buffer_t = Tuning.JUMP_BUFFER


## Free movement. Not called while being carried (the stack positions us).
func step(dt: float) -> void:
	if dead:
		if bubble or out:
			return  # the World floats bubbles
		# Popped: arc up and fall through everything until the World respawns us.
		velocity.y = minf(velocity.y + Tuning.GRAVITY * dt, Tuning.MAX_FALL)
		position += velocity * dt
		return
	var f := input
	if ladder or _grabs_ladder():
		wall_dir = 0
		_ladder_step()
		return
	var moving := absf(f.move_x) > 0.2
	if moving and not thrown and mode != Mode.ROLL and mode != Mode.SLIDE and pound == Pound.NONE and wall_dir == 0 \
			and wall_lock <= 0.0:  # (on a wall you face away from it; just off one, the way you kicked)
		facing = 1 if f.move_x > 0.0 else -1

	in_water = _in_water()
	_update_mode(dt)
	_move_horizontal(dt)

	# holding up a crown found in the air: hover there till it's done, then the air jumps are back
	var hover := cheer_t > 0.0 and not grounded and not in_water and pound == Pound.NONE
	if hover:
		velocity = Vector2.ZERO
		jumps_used = mini(jumps_used, 1)
		jump_t = -1.0
	elif in_water:
		_swim_physics(dt)
	else:
		velocity.y = minf(velocity.y + Tuning.GRAVITY * grav_mult() * dt, Tuning.MAX_FALL * (Tuning.MOON_FALL if powers.has("moon_boots") else 1.0))
	if wall_dir != 0 and powers.has("claws"):  # Climbing Claws: hold on, and climb up or down
		if velocity.y > -Tuning.CLAW_CLIMB:
			velocity.y = Tuning.CLAW_CLIMB * (-1.0 if input.move_y < -0.5 else (1.5 if input.move_y > 0.5 else 0.0))
	elif wall_dir != 0 and velocity.y > Tuning.WALL_SLIDE_SPEED:  # on a wall: slowed to a slide (as the spin's cap)
		var slide := Tuning.WALL_SLIDE_SPEED * PetGrowth.less(skills, "sticky")
		velocity.y = maxf(lerpf(velocity.y, slide, Tuning.WALL_SLIDE_GRIP) - Tuning.GRAVITY * dt, slide)
	if wind != 0.0:  # a fan blowing up: lifts against gravity, up to a gentle rise
		velocity.y = maxf(velocity.y - wind * dt, minf(velocity.y, Tuning.FAN_MAX_RISE))
		if velocity.y < 0.0:
			grounded = false
		wind = 0.0
	_swim()
	if gliding():  # Dragon Wings: hold jump while falling to glide
		velocity.y = maxf(lerpf(velocity.y, Tuning.GLIDE_FALL, 0.25) - Tuning.GRAVITY * dt, minf(velocity.y, Tuning.GLIDE_FALL))
	if spin_t > 0.0 and velocity.y > Tuning.SPIN_MAX_FALL:
		# Ease toward the cap, discounting this tick's gravity so the fall really
		# settles at SPIN_MAX_FALL (a plain lerp balanced out ~100 px/s faster).
		velocity.y = maxf(lerpf(velocity.y, Tuning.SPIN_MAX_FALL, 0.25) - Tuning.GRAVITY * dt, Tuning.SPIN_MAX_FALL)

	if pound == Pound.NONE and _wants_pound():
		_start_pound()
	if _wants_air_roll():
		_start_air_roll()
	if air_roll:
		# A safe fast fall: dive at AIR_ROLL_FALL, sideways speed kept (see _move_horizontal).
		# Jump while rolling = air dodge (Smash-style upward burst), ignores jump count.
		if input.just(InputFrame.JUMP):
			air_roll = false
			velocity.y = Tuning.JUMP_VELOCITY * 0.72
			velocity.x = input.move_x * Tuning.WALK_SPEED * 0.85
			jumps_used = max_jumps()
			jump_t = -1.0
			break_chain()
			Vfx.sound(&"double_jump", position, color, 1.15, facing)
		else:
			velocity.y = move_toward(velocity.y, Tuning.AIR_ROLL_FALL, Tuning.AIR_ROLL_PULL * dt)
	if pound == Pound.WINDUP:
		pound_t -= dt
		velocity = Vector2.ZERO
		if pound_t <= 0.0:
			pound = Pound.DROP
	if pound == Pound.DROP:
		velocity = Vector2(0.0, Tuning.POUND_SPEED)

	_try_jump()
	_variable_jump(dt)
	_jetpack(dt)

	_mount_air(dt)

	if f.just(InputFrame.SPIN) and pound == Pound.NONE and dizzy_t <= 0.0 and not air_roll and _power_spin():
		pass  # the lasso, sun disc and blaster use the spin button
	elif f.just(InputFrame.SPIN) and spin_cd <= 0.0 and pound == Pound.NONE and dizzy_t <= 0.0 and not air_roll:
		spin_t = Tuning.SPIN_TIME
		spin_hold = true
		if powers.has("cutlass") and world != null:
			Juice.slash(world._fx, position + Vector2(0, -24), facing)
		spin_cd = Tuning.SPIN_COOLDOWN
		Vfx.sound(&"spin", position, color, 1.0, facing)
		if grounded and mode == Mode.NORMAL:
			velocity.y = Tuning.SPIN_HOP
			grounded = false
			jump_t = -1.0
			break_chain()

	# Spurs: RUN in mid-air dashes straight ahead, once per jump
	if powers.has("spurs") and not grounded and not dashed and f.just(InputFrame.RUN) and pound == Pound.NONE \
			and not air_roll and carrier == null and carried == null and mount == "" and mode == Mode.NORMAL:
		dashed = true
		dash_t = Tuning.SPURS_TIME
		break_chain()
		Vfx.sound(&"dismount", position, color, 1.4, facing)
	if dash_t > 0.0:
		velocity = Vector2(facing * Tuning.SPURS_SPEED, 0.0)
	fall_speed = velocity.y
	var run_speed := velocity.x
	# A conveyor carries us along without becoming our own speed (like a platform).
	var belt := 0.0
	if grounded and level != null:
		belt = level.conveyor_at(position + Vector2(0, Tuning.FEET_Y)) * Tuning.CONVEYOR_SPEED
	velocity.x += belt
	move_and_slide()
	if belt != 0.0:
		velocity.x = 0.0 if is_on_wall() else velocity.x - belt
	if fall_speed < 0.0 and level != null:
		level.find_hidden(self)
	# Rolling head-on into a solid wall: bonked, as by a medium enemy (slopes never count).
	if mode == Mode.ROLL and is_on_wall() and bonk_t <= 0.0 and absf(run_speed) >= Tuning.ROLL_WALL_BONK \
			and signf(run_speed) == float(facing) and get_wall_normal().x * facing < -0.9:
		bonk(position.x + facing * 20.0)
	if mount == "yak" and absf(run_speed) > Tuning.RAM_SPEED and is_on_wall() and level != null:
		if level.ram_blocks(self, signf(run_speed)):
			velocity.x = run_speed  # smashed through: keep charging

	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.7:
			var col := c.get_collider()
			if col != null and col.has_method("bump"):
				col.bump(self)

	# A bounce block underfoot throws us up (higher holding jump, highest pounding it).
	if is_on_floor() and level != null and level.floor_char(position + Vector2(0, Tuning.FEET_Y)) == "N":
		var pounded := pound == Pound.DROP
		Achievements.add("bounces")
		launch(Tuning.BOUNCE_POUND if pounded else (Tuning.BOUNCE_HELD if input.is_held(InputFrame.JUMP) else Tuning.BOUNCE_LAUNCH))
		Vfx.sound(&"spring", position, color, 1.0, facing)
		level.squash_bounce(position + Vector2(0, Tuning.FEET_Y))
		return

	# A pound landing: shatter bricks underneath (and keep falling), else stop.
	var smashed := false
	if pound == Pound.DROP and is_on_floor():
		smashed = level != null and level.pound_blocks(self)
		if not smashed:
			pound = Pound.NONE
			pound_landed = true
			pound_land_t = Tuning.POUND_JUMP_WINDOW
			if pound_jump_armed and input.is_held(InputFrame.JUMP):
				buffer_t = Tuning.JUMP_BUFFER  # (jumps off the pound on the next tick)
			pound_jump_armed = false
			Rumble.buzz(pad, Rumble.POUND)
			Achievements.add("pounds")

	var was_grounded := grounded
	grounded = is_on_floor() and not smashed
	floor_friction = level.friction_at(position + Vector2(0, Tuning.FEET_Y)) if grounded and level != null else 1.0
	if mount == "yak":
		floor_friction = 1.0  # hooves grip the ice
	if grounded:
		coyote_t = Tuning.COYOTE_TIME * PetGrowth.more(skills, "cloud")
		flutter_t = 0.0
		dashed = false
		if carrier == null:
			last_ground = position
		jumps_used = 0
		thrown = false
		stomp_chain = 0
		if not was_grounded:
			_landed(fall_speed)
	elif coyote_t <= 0.0 and jumps_used == 0:
		jumps_used = 1  # walked off a ledge: the ground jump is gone, air jumps remain
	_update_wall()


## Mario's wall slide: in the air against a wall, pushing into it, you can kick
## off it (Jump); falling, you slide down it slowly (WALL_SLIDE_SPEED), facing
## away from it. Let go (or push away) and you drop off, with a moment left to
## still kick (WALL_COYOTE). Not while crouched, rolling, pounding, spinning,
## carrying or riding someone, on a mount, swimming or climbing.
func _update_wall() -> void:
	var side := -int(signf(get_wall_normal().x)) if is_on_wall() else 0
	var push := int(signf(input.move_x)) if absf(input.move_x) > Tuning.WALL_PUSH else 0
	if grounded:
		kicked_side = 0
	if side != 0 and push == side and not grounded and mode == Mode.NORMAL and pound == Pound.NONE and not air_roll \
			and not ladder and not in_water and not swim and mount == "" and carrier == null and carried == null \
			and spin_t <= 0.0 and dash_t <= 0.0 and knock_t <= 0.0 and wall_lock <= 0.0 and not thrown:
		wall_side = side
		wall_t = Tuning.WALL_COYOTE
		if velocity.y >= 0.0 or powers.has("claws"):  # rising, you just touch it; falling, you slide (claws: you grab on)
			if wall_dir == 0:
				break_chain()
			wall_dir = side
			facing = -side
		else:
			wall_dir = 0
	else:
		wall_dir = 0


## Whether Jump now would kick off a wall: on one (or just off it), and not the
## same side you last kicked off without landing in between. So two walls facing
## each other climb, Mario style, and a lone wall can't be scaled.
## Climbing Claws kick off any wall as often as you like (but not while holding up: on a keyboard that's Jump too,
## and it climbs).
func can_wall_jump() -> bool:
	var claws := powers.has("claws")
	return wall_t > 0.0 and wall_side != 0 and (wall_side != kicked_side or claws) and not grounded \
		and mode == Mode.NORMAL and carried == null and mount == "" and not (claws and wall_dir != 0 and input.move_y < -0.5)


## Jetpack: with your jumps spent, hold Jump in the air to fly up while the fuel
## lasts (JET_FUEL in all, refilled on the ground). Jump, jump again, keep holding.
func _jetpack(dt: float) -> void:
	jet_on = false
	if not powers.has("jetpack"):
		return
	if grounded:
		jet_fuel = Tuning.JET_FUEL
		return
	if input.is_held(InputFrame.JUMP) and jumps_used >= max_jumps() and jet_fuel > 0.0 and jump_t < 0.0 \
			and velocity.y > Tuning.JET_MAX_RISE and pound == Pound.NONE and not air_roll and wall_dir == 0 \
			and mount == "" and carried == null and not in_water and not ladder and dash_t <= 0.0:
		jet_on = true
		jet_fuel = maxf(jet_fuel - dt, 0.0)
		velocity.y = maxf(velocity.y - Tuning.JET_THRUST * dt, Tuning.JET_MAX_RISE)


## Jump on a wall (or just after letting go of it): kick off it, up and away.
## It's a jump of its own: an air jump you still had is still there after it,
## one you'd used isn't.
func _wall_jump() -> void:
	var away := -wall_side
	kicked_side = wall_side
	velocity = Vector2(away * Tuning.WALL_JUMP_X * speed_mult(), Tuning.WALL_JUMP_Y * jump_mult())
	facing = away
	jumps_used = maxi(jumps_used, 1)
	air_jumped = false
	wall_dir = 0
	wall_t = 0.0
	wall_lock = Tuning.WALL_JUMP_LOCK
	grounded = false
	coyote_t = 0.0
	buffer_t = 0.0
	jump_t = 0.0
	break_chain()
	Vfx.sound(&"wall_jump", position + Vector2(wall_side * Tuning.BODY_W * 0.5, -6.0), color, 1.0, away)
	Rumble.buzz(pad, Rumble.CATCH)
	Achievements.add("wall_jumps")


## Ladders ("|" tiles): hold up on one to grab it. No gravity while climbing;
## jump (without holding up, since up is also a jump on keyboards) lets go, and
## climbing off the top hops up onto the ledge beside it.
func _on_ladder() -> bool:
	if level == null:
		return false
	var feet := position.y + Tuning.FEET_Y
	return level.touches(Rect2(position.x - 4.0, feet - 30.0, 8.0, 26.0), "|")


func _grabs_ladder() -> bool:
	return input.move_y < -0.5 and mount == "" and pound == Pound.NONE and dizzy_t <= 0.0 \
		and (mode == Mode.NORMAL or mode == Mode.CROUCH) and _on_ladder()


func _ladder_step() -> void:
	var f := input
	if not ladder:
		ladder = true
		_set_mode(Mode.NORMAL)
		spin_t = 0.0
		air_roll = false
		jump_t = -1.0
		break_chain()
	jumps_used = 0
	air_jumped = false
	flutter_t = 0.0
	if f.just(InputFrame.JUMP) and f.move_y > -0.5:
		ladder = false
		velocity = Vector2(f.move_x * Tuning.WALK_SPEED, Tuning.JUMP_VELOCITY * 0.85 * jump_mult())
		jumps_used = 1
		jump_t = 0.0
		buffer_t = 0.0
		grounded = false
		Vfx.sound(&"jump", position, color, 1.0, facing)
		move_and_slide()
		return
	var up := -f.move_y if absf(f.move_y) > 0.3 else 0.0
	var side := f.move_x if absf(f.move_x) > 0.3 else 0.0
	if side != 0.0:
		facing = 1 if side > 0.0 else -1
	velocity = Vector2(side * Tuning.CLIMB_SIDE, -up * Tuning.CLIMB_SPEED)
	move_and_slide()
	grounded = is_on_floor()
	if not _on_ladder():
		ladder = false
		if up > 0.0:  # climbed off the top
			velocity.y = Tuning.LADDER_TOP_HOP
			jumps_used = 1
			grounded = false
	elif grounded and up < 0.0:
		ladder = false  # climbed down onto the floor


## Warp pipes: sink in, wait inside out of sight, rise out of another pipe.
const WARP_SINK := 0.5
const WARP_RISE := 0.35


func is_warping() -> bool:
	return warp != Warp.NONE


## A stack goes through together, feet first, each gone as they reach the mouth; and comes out of the other one the way it
## went in, still stacked. The taller it is the faster it slides: never much longer than one alone.
const WARP_EACH := 0.16   # this much longer for each rider...
const WARP_EXTRA := 1.1   # ...and no more than this in all
var warp_up := 0          # how many are under you as you go through...
var warp_tall := 1        # ...in a stack this tall


static func warp_extra(tall: int) -> float:
	return minf(WARP_EACH * (tall - 1), WARP_EXTRA)


## In a portal a stack's drawn in from the bottom up and spun out from the top down: this one's turn starts this far in.
func _warp_turn() -> float:
	if warp_tall <= 1:
		return 0.0
	var turn := warp_up if warp == Warp.SINK else warp_tall - 1 - warp_up
	return warp_extra(warp_tall) / (warp_tall - 1) * turn


func enter_pipe(mouth: Vector2, up := 0, tall := 1) -> void:
	warp_up = up
	warp_tall = tall
	warp_portal = false
	warp = Warp.SINK
	warp_t = 0.0
	warp_mouth = mouth
	velocity = Vector2.ZERO
	spin_t = 0.0
	air_roll = false
	_set_mode(Mode.NORMAL)
	shape.set_deferred(&"disabled", true)


## Into a portal (2D <-> 3D): drawn to its middle `centre`, spinning and shrinking away (presentation: _process).
func enter_portal(centre: Vector2, up := 0, tall := 1) -> void:
	enter_pipe(centre, up, tall)
	warp_portal = true


## Out of a portal: spun out of its middle `centre` after `delay` seconds, then a hop sideways onto the ground.
func leave_portal(centre: Vector2, delay: float, hop: float, up := 0, tall := 1) -> void:
	leave_pipe(centre, delay, hop, up, tall)
	warp_portal = true
	position = centre
	prev_pos = position
	reset_physics_interpolation()


## Come out of the pipe at `mouth` after `delay` seconds, hopping sideways.
func leave_pipe(mouth: Vector2, delay: float, hop: float, up := 0, tall := 1) -> void:
	warp_up = up
	warp_tall = tall
	warp_portal = false
	warp = Warp.RISE
	warp_t = -delay
	warp_mouth = mouth
	warp_hop = hop
	velocity = Vector2.ZERO
	spin_t = 0.0
	air_roll = false
	shape.set_deferred(&"disabled", true)
	position = Vector2(mouth.x, mouth.y - Tuning.FEET_Y + Tuning.BODY_H + 4.0)
	prev_pos = position
	reset_physics_interpolation()


func warp_step(dt: float) -> void:
	warp_t += dt
	if warp_tall > 1:
		_warp_stacked(dt)
		return
	var inside := warp_mouth.y - Tuning.FEET_Y + Tuning.BODY_H + 4.0
	var on_top := warp_mouth.y - Tuning.FEET_Y
	var speed := (Tuning.BODY_H + 4.0) / WARP_SINK
	if warp_portal:  # a portal: into its middle and gone; out of its middle and a hop down
		match warp:
			Warp.SINK:
				position = position.move_toward(warp_mouth, 260.0 * dt)
				if warp_t >= WARP_SINK:
					warp = Warp.INSIDE
			Warp.RISE:
				if warp_t >= WARP_RISE:
					warp = Warp.NONE
					warp_portal = false
					shape.set_deferred(&"disabled", false)
					velocity = Vector2(warp_hop, -380.0)
					grounded = false
					jumps_used = 1
					jump_t = -1.0
					invuln = maxf(invuln, 0.5)
		return
	match warp:
		Warp.SINK:
			position.x = move_toward(position.x, warp_mouth.x, 240.0 * dt)
			position.y = move_toward(position.y, inside, speed * dt)
			if warp_t >= WARP_SINK:
				warp = Warp.INSIDE
		Warp.RISE:
			if warp_t < 0.0:
				return
			position.y = move_toward(position.y, on_top, (Tuning.BODY_H + 4.0) / WARP_RISE * dt)
			if position.y <= on_top:
				warp = Warp.NONE
				shape.set_deferred(&"disabled", false)
				velocity = Vector2(warp_hop, -520.0)
				grounded = false
				jumps_used = 1
				jump_t = -1.0
				invuln = maxf(invuln, 0.5)


## warp_step() for one of a stack: everyone in it has the same clock (warp_t), and they're all out on the same tick.
func _warp_stacked(dt: float) -> void:
	var extra := warp_extra(warp_tall)
	var below := Tuning.HEAD_OFFSET * warp_up
	if warp_portal:
		if warp == Warp.SINK:  # (down into its middle, one after another)
			var left := _warp_turn() + WARP_SINK - warp_t
			position = position.lerp(warp_mouth, clampf(dt / maxf(left + dt, dt), 0.0, 1.0))
			if left <= 0.0:
				warp = Warp.INSIDE
		elif warp == Warp.RISE and warp_t >= 0.0:  # (up out of it to where they stand)
			var turn := _warp_turn()
			position = warp_mouth + below * clampf((warp_t - turn) / (WARP_RISE + extra - turn), 0.0, 1.0)
			if warp_t >= WARP_RISE + extra:
				_warp_out(warp_mouth + below, -380.0)
		return
	var on_top := warp_mouth.y - Tuning.FEET_Y + below.y
	var inside := warp_mouth.y - Tuning.FEET_Y + Tuning.BODY_H + 4.0
	var span := Tuning.BODY_H + 4.0 - Tuning.HEAD_OFFSET.y * (warp_tall - 1)
	if warp == Warp.SINK:
		position.x = move_toward(position.x, warp_mouth.x, 240.0 * dt)
		position.y = minf(inside, on_top + span * warp_t / (WARP_SINK + extra))
		if position.y >= inside:
			warp = Warp.INSIDE
	elif warp == Warp.RISE and warp_t >= 0.0:
		position.y = minf(inside, on_top + span * maxf(1.0 - warp_t / (WARP_RISE + extra), 0.0))
		if warp_t >= WARP_RISE + extra:
			_warp_out(Vector2(warp_mouth.x, on_top), -520.0)


## Out, with the rest of the stack: the bottom hops off with them all (Stacking.sync keeps them on it).
func _warp_out(at: Vector2, hop_up: float) -> void:
	warp = Warp.NONE
	warp_portal = false
	position = at
	invuln = maxf(invuln, 0.5)
	if carrier != null:
		return
	shape.set_deferred(&"disabled", false)
	velocity = Vector2(warp_hop, hop_up)
	grounded = false
	jumps_used = 1
	jump_t = -1.0


## While on someone's head: we can only jump off, spin off, or grab.
func step_carried(_dt: float) -> void:
	ladder = false
	wall_dir = 0
	if absf(input.move_x) > 0.2:
		facing = 1 if input.move_x > 0.0 else -1
	if stack_drive:
		return  # (the stack does it)
	if busy_t > 0:
		return  # (just picked up, or seeing something through: no leaping off)
	# (a jump or spin waits a moment: pressed with the bottom's, it's in sync and they stay on - StackSync)
	var go_jump := StackSync.rider_goes(self, 0, input.just(InputFrame.JUMP))
	var go_spin := StackSync.rider_goes(self, 2, input.just(InputFrame.SPIN))
	var wants_jump := go_jump or (head_grace > 0.0 and input.is_held(InputFrame.JUMP))
	if wants_jump:
		var base_vx := carrier.velocity.x
		Stacking.detach(self, Vector2(base_vx + input.move_x * Tuning.WALK_SPEED * 0.5,
			Tuning.RIDE_JUMP * jump_mult()))
		jumps_used = 1
		jump_t = 0.0
		buffer_t = 0.0
		Vfx.sound(&"jump", position, color, 1.0, facing)
	elif go_spin:
		Stacking.dismount(self)


## Down pressed in mid-air: ground pound (NSMBW). S / Down, a pad's stick or RT.
## (C / LT is the air roll; GRAB in the air only ever grabs.)
func _wants_pound() -> bool:
	return not grounded and not in_water and mode == Mode.NORMAL and warp == Warp.NONE  \
		and (input.just(InputFrame.DOWN) or input.just(InputFrame.POUND))  # (a mount slams down too)


## Crouch button (C / LT) in mid-air: curl up and fast-fall, keeping your speed.
func _wants_air_roll() -> bool:
	return not air_roll and not grounded and not in_water and mode == Mode.NORMAL and pound == Pound.NONE and carried == null \
		and carrier == null and warp == Warp.NONE and mount == "" and dizzy_t <= 0.0 and input.just(InputFrame.CROUCH) \
		and not input.just(InputFrame.POUND)  # (a button that's both, like a Wii Remote's B: the pound wins)


func _start_air_roll() -> void:
	air_roll = true
	spin_t = 0.0
	jump_t = -1.0  # no more variable-jump lift
	thrown = false
	break_chain()
	velocity.y = maxf(velocity.y, 0.0)  # stop rising straight away (the roll animation plays its sound)


# --- Mounts ---
func can_mount() -> bool:
	return twin_of == null and mount == "" and not dead and carrier == null and carried == null and warp == Warp.NONE \
		and pound == Pound.NONE and mode == Mode.NORMAL


func mount_on(e: Entity) -> void:
	mount = str(e.get("kind"))
	mount_ent = e
	flutter_t = 0.0
	paddle_t = 0.0
	position = Vector2(e.position.x, e.position.y - Tuning.FEET_Y - 1.0)
	_set_height(stand_h())
	velocity.y = minf(velocity.y, 0.0)
	jumps_used = 0
	jump_t = -1.0
	spin_t = 0.0
	air_roll = false
	break_chain()


## Off the mount: hop (GRAB, or knocked off) and/or send it running (flee: a hit).
func dismount_mount(hop: bool, flee: bool, from_x: float) -> void:
	var e := mount_ent
	mount = ""
	mount_ent = null
	flutter_t = 0.0
	_set_height(Tuning.BODY_H if mode == Mode.NORMAL else Tuning.CROUCH_H)
	if e != null:
		e.call(&"release", position + Vector2(0, Tuning.FEET_Y), flee, from_x)
	if hop:
		move_and_collide(Vector2(0, -Tuning.MOUNT_RAISE))
		velocity.y = Tuning.MOUNT_HOP
		velocity.x = -facing * Tuning.MOUNT_HOP_BACK  # off the back, not straight back onto it
		jumps_used = 1
		jump_t = -1.0
		grounded = false
		coyote_t = 0.0
		Vfx.sound(&"dismount", position, color, 1.0, facing)


## Knocked out or respawned: the mount goes back to where it started.
func _drop_mount_home() -> void:
	var e := mount_ent
	mount = ""
	mount_ent = null
	flutter_t = 0.0
	_set_height(Tuning.BODY_H)
	if e != null:
		e.call(&"release", e.get("home"), false, 0.0)


## Lizard: hold jump while falling to flutter. Bat: hold jump to glide. Saucer: hold jump to hover.
func _mount_air(dt: float) -> void:
	if grounded or pound != Pound.NONE or not input.is_held(InputFrame.JUMP):
		return
	if mount == "lizard" and velocity.y > -60.0 and flutter_t < Tuning.FLUTTER_TIME:
		flutter_t += dt
		velocity.y = lerpf(velocity.y, Tuning.FLUTTER_RISE, 0.2)
	elif mount == "bat" and velocity.y > Tuning.BAT_GLIDE:
		velocity.y = Tuning.BAT_GLIDE
	elif mount == "saucer" and velocity.y > -60.0 and flutter_t < Tuning.SAUCER_HOVER:
		flutter_t += dt
		velocity.y = move_toward(velocity.y, 0.0, Tuning.SAUCER_BRAKE * dt)


## Turtle: liquid holds it up, its feet a little under the surface, and you jump
## off the water like off the ground. Knocked off it by a hit, you tread water the
## same way for a while, lower in the water and slower (paddle_t), while it swims
## back for you. (World._interact lets them into liquid.)
func _swim() -> void:
	var floats := mount == "turtle" or (mount == "" and paddle_t > 0.0)
	var depth := level.liquid_depth(position + Vector2(0, Tuning.FEET_Y)) if floats and level != null else -1.0
	swim = depth >= 0.0
	if swim and velocity.y > Tuning.TURTLE_DIVE:  # (rising faster: jumping out)
		var sink := Tuning.TURTLE_SINK if mount == "turtle" else Tuning.PADDLE_SINK
		velocity.y = lerpf(velocity.y, (sink - depth) * Tuning.TURTLE_SPRING, 0.25)
		coyote_t = Tuning.COYOTE_TIME * PetGrowth.more(skills, "cloud")
		jumps_used = 0
		flutter_t = 0.0
		dashed = false


## Swimming in "w" water (not on a turtle, which floats; not treading water after a hit).
func _in_water() -> bool:
	return level != null and mount != "turtle" and paddle_t <= 0.0 \
		and level.in_water(position - Vector2(0, Tuning.SWIM_PROBE))


## Water with a surface. At the top you float with your head out (a soft spring holds your chest
## SWIM_FLOAT under it) and paddle along; Jump leaps out. Hold Down to dive: underwater you swim any way
## the stick points, up, down or on a slant, and let go and you hover there: swim back up yourself. A dive in from
## above is braked by the water. No pounding or air rolls in it; Jump strokes instead (_swim_stroke).
func _swim_physics(dt: float) -> void:
	var depth := level.liquid_depth(position - Vector2(0, Tuning.SWIM_PROBE))  # (your chest, under the surface)
	var diving := input.move_y > 0.5 or holding_down()
	var rising := input.move_y < -0.5
	surfaced = depth >= 0.0 and depth < Tuning.SWIM_SURFACE_BAND and not diving
	var want := -Tuning.SWIM_RISE
	if surfaced:
		want = (depth - Tuning.SWIM_FLOAT) * -Tuning.SWIM_FLOAT_SPRING
	elif diving:
		want = Tuning.SWIM_DIVE_SPEED
	elif rising:
		want = -Tuning.SWIM_UP_SPEED
	if velocity.y > want and velocity.y > Tuning.SWIM_MAX_FALL:  # in fast from above: the water brakes you
		velocity.y = move_toward(velocity.y, want, Tuning.SWIM_BRAKE * dt)
	else:
		velocity.y = move_toward(velocity.y, want, Tuning.SWIM_ACCEL * dt)
	pound = Pound.NONE
	air_roll = false
	jumps_used = 0
	flutter_t = 0.0
	dashed = false


## Jump in water: a stroke up, as often as you like, or with open air just above
## your head a leap out (as high as you hold Jump, then your air jumps as usual).
func _swim_stroke() -> void:
	if mode != Mode.NORMAL:
		_set_mode(Mode.NORMAL)
	var leap := not level.in_water(position - Vector2(0, Tuning.SWIM_PROBE + Tuning.SWIM_LEAP_ROOM))
	if leap:
		velocity.y = Tuning.SWIM_LEAP * jump_mult() * Stacking.power_factor(self)
	else:  # underwater: a stroke the way the stick points (up if it's let go)
		var aim := Vector2(input.move_x, input.move_y)
		if aim.length() < 0.3:
			aim = Vector2(0, -1)
		aim = aim.normalized()
		velocity.y = absf(Tuning.SWIM_STROKE) * aim.y * Stacking.power_factor(self)
		velocity.x += Tuning.SWIM_STROKE_SIDE * aim.x
	jumps_used = 1 if leap else 0
	jump_t = 0.0 if leap else -1.0  # a leap is cut short like a jump; a stroke isn't
	grounded = false
	coyote_t = 0.0
	buffer_t = 0.0
	break_chain()
	Vfx.sound(&"jump" if leap else &"flutter", position, color, 1.0 if leap else 0.8, facing)


## Knocked off a turtle and still afloat (it climbs back on by swimming into it).
func treading_water() -> bool:
	return swim and mount == "" and paddle_t > 0.0 and not dead


## Standing height: taller on a mount.
func stand_h() -> float:
	return Tuning.BODY_H + (Tuning.MOUNT_RAISE if mount != "" else 0.0)


## A yak (or a horse) charging at full tilt.
func ramming() -> bool:
	return ((mount == "yak" or mount == "horse") and absf(velocity.x) > Tuning.RAM_SPEED) or dash_t > 0.0  # (or dashing on Spurs)


func _start_pound() -> void:
	pound = Pound.WINDUP
	pound_jump_armed = false
	pound_t = Tuning.POUND_WINDUP
	velocity = Vector2.ZERO
	spin_t = 0.0
	air_roll = false
	jump_t = -1.0
	thrown = false
	break_chain()
	Vfx.sound(&"spin", position, color, 1.3, facing)


## Rolling (on the ground or in the air), or sliding fast: knocks over enemies a spin would beat.
func rolling_attack() -> bool:
	return mode == Mode.ROLL or air_roll or (mode == Mode.SLIDE and absf(velocity.x) > Tuning.SLIDE_ATTACK_SPEED)


## Rolled into an enemy at `from_x` too big to bowl over: the roll stops, you're
## knocked back off it and sit dazed for Tuning.BONK_TIME (the World holds your input).
func is_a_bot() -> bool:
	return world != null and BotBrain.is_bot(int(world._devices.get(slot, 0)))


func bonk(from_x: float) -> void:
	var away := signf(position.x - from_x)
	if away == 0.0:
		away = -float(facing)
	if carried != null:
		Stacking.scatter(self, -away)  # the stack falls apart, riders flying on the way you rolled
	air_roll = false
	_set_mode(Mode.NORMAL if _can_stand() else Mode.CRAWL)
	mode_t = 0.0
	roll_jump_t = 0.0
	velocity = Vector2(away * Tuning.BONK_KNOCK.x, Tuning.BONK_KNOCK.y)
	grounded = false
	jump_t = -1.0
	break_chain()
	bonk_t = Tuning.BONK_TIME
	Rumble.buzz(pad, Rumble.HIT)
	Vfx.sound(&"bonk", position, color, 1.0, facing)


## Into a roll on the ground at `speed` (at least), the way you face.
func _start_roll(speed: float) -> void:
	_set_mode(Mode.ROLL)
	mode_t = roll_time()
	velocity.x = facing * maxf(absf(velocity.x) if signf(velocity.x) == facing else 0.0, speed)
	Vfx.sound(&"roll_boost", position, color, 1.0, facing)


## The roll button (or RUN) mid-roll: faster (up to ROLL_BOOST_MAX on the flat) and the roll starts over.
func _boost_roll() -> void:
	var sp := absf(velocity.x) if signf(velocity.x) == facing else 0.0
	var top := StackSync.roll_top(self)  # (riders rolling with you: further, and faster)
	velocity.x = facing * maxf(sp, minf(sp + Tuning.ROLL_BOOST * top, Tuning.ROLL_BOOST_MAX * top))
	mode_t = roll_time()
	Vfx.sound(&"roll_boost", position, color, 0.9 + 0.3 * clampf(sp / Tuning.ROLL_BOOST_MAX, 0.0, 1.0), facing)


## Jump mid-roll: a long, low leap that keeps (and adds to) the roll's speed; the
## air jump is still there after it.
func _roll_jump() -> void:
	var sp := maxf(absf(velocity.x), Tuning.ROLL_SPEED) * Tuning.ROLL_JUMP_BOOST
	_set_mode(Mode.NORMAL)
	velocity.x = facing * minf(sp, maxf(Tuning.ROLL_JUMP_MAX, absf(velocity.x)))
	velocity.y = Tuning.ROLL_JUMP_VELOCITY * jump_mult() * Stacking.power_factor(self)
	break_chain()
	air_jumped = false
	jumps_used = 1
	roll_jump_t = Tuning.ROLL_JUMP_TIME
	grounded = false
	coyote_t = 0.0
	buffer_t = 0.0
	jump_t = -1.0  # a fixed arc: letting go of Jump doesn't cut it
	thrown = false
	Vfx.sound(&"jump", position, color, 0.85, facing)
	Vfx.event(&"roll_boost", position, color, facing)


func _update_mode(dt: float) -> void:
	if dizzy_t > 0.0 and grounded:
		_set_mode(Mode.CROUCH)  # flattened: no getting up yet
		return
	# Rolling off a ledge: stand up in the air with the roll's speed (and the
	# coyote jump / air jump), instead of a recovery that stalls you mid-air.
	if (mode == Mode.ROLL or mode == Mode.RECOVER) and not grounded and _can_stand():
		if mode == Mode.ROLL and StackSync.rollers(self) > 0:
			roll_jump_t = Tuning.ROLL_JUMP_TIME  # (a stack rolling in step keeps its speed over the gap, and rolls on)
		_set_mode(Mode.NORMAL)
		return
	# The roll button (C / LT) held as a ground pound lands, or RUN pressed afresh during
	# the pound (not a sprint held through it): straight into a top-speed roll.
	if pound_land_t > Tuning.POUND_JUMP_WINDOW - Tuning.POUND_ROLL_WINDOW and grounded and mode != Mode.ROLL \
			and (input.is_held(InputFrame.CROUCH) or pound_run) and mount == "":
		pound_land_t = 0.0
		pound_run = false
		if absf(input.move_x) > 0.3:
			facing = 1 if input.move_x > 0.0 else -1
		_start_roll(Tuning.ROLL_POUND_SPEED)
		return
	match mode:
		Mode.ROLL:
			if input.just(InputFrame.CROUCH) or input.just(InputFrame.RUN):
				_boost_roll()  # the roll button again (C / LT), or RUN (X): mash to keep rolling
			if downhill() != facing:  # rolling down a slope lasts to the bottom
				mode_t -= dt
			var stalled := downhill() == -facing and absf(velocity.x) < Tuning.ROLL_STALL
			if mode_t <= 0.0 and not stalled and StackSync.rollers(self) > 0 and input.is_held(InputFrame.CROUCH) \
					and input.is_held(InputFrame.RUN) and absf(input.move_x) >= Tuning.CRAWL_STICK:
				mode_t = roll_time()  # (rolling in step: held, it rolls on and on)
			if mode_t <= 0.0 or stalled:
				mode = Mode.RECOVER
				mode_t = Tuning.RECOVER_TIME
			return
		Mode.RECOVER:
			mode_t -= dt
			if mode_t <= 0.0:
				_set_mode(Mode.NORMAL if _can_stand() else Mode.CRAWL)
			return

	# Carrying someone: no crouching under them, but the carrier can still roll the
	# whole stack along (run + a direction + the roll button); riders never roll.
	if carried != null and grounded and mount == "" and mode == Mode.NORMAL and input.is_held(InputFrame.CROUCH) \
			and input.is_held(InputFrame.RUN) and absf(velocity.x) > Tuning.ROLL_ENTRY_SPEED \
			and absf(input.move_x) >= Tuning.CRAWL_STICK:
		_set_mode(Mode.ROLL)
		mode_t = roll_time()
		return
	var want_crouch := grounded and holding_down() and carried == null and mount == ""
	if want_crouch:
		var speed := absf(velocity.x)
		var stick := absf(input.move_x)
		var running := input.is_held(InputFrame.RUN)
		# Only the crouch button rolls (LT / S): a pad's stick held down slides instead.
		var roll_button := input.is_held(InputFrame.CROUCH)
		if running and roll_button and speed > Tuning.ROLL_ENTRY_SPEED and stick >= Tuning.CRAWL_STICK and mode == Mode.NORMAL:
			_set_mode(Mode.ROLL)
			mode_t = roll_time()
		elif roll_button and input.just(InputFrame.RUN) and (mode == Mode.CROUCH or mode == Mode.CRAWL):
			# Crouched (the button), RUN rolls off from a standstill, the way you face or push.
			if stick >= Tuning.CRAWL_STICK:
				facing = 1 if input.move_x > 0.0 else -1
			_start_roll(Tuning.ROLL_SPEED)
		elif speed > Tuning.SLIDE_ENTRY_SPEED and ((running and mode == Mode.NORMAL) or mode == Mode.SLIDE):
			_set_mode(Mode.SLIDE)
		elif stick >= Tuning.CRAWL_STICK:
			_set_mode(Mode.CRAWL)
		else:
			_set_mode(Mode.CROUCH)
	elif mode != Mode.NORMAL and _can_stand():
		_set_mode(Mode.NORMAL)
	elif mode == Mode.CROUCH or mode == Mode.SLIDE:
		_set_mode(Mode.CRAWL)  # stuck under a low ceiling: keep crawling


func _move_horizontal(dt: float) -> void:
	var f := input
	match mode:
		Mode.NORMAL:
			if air_roll:
				# Momentum kept: no air drag, the stick only nudges (and can't push past a run).
				var cap := maxf(absf(velocity.x), Tuning.RUN_SPEED * speed_mult())
				velocity.x = clampf(velocity.x + f.move_x * Tuning.AIR_ROLL_STEER * dt, -cap, cap)
				return
			if thrown or knock_t > 0.0 or wall_lock > 0.0:  # (a wall jump's kick carries you clear first)
				return
			var speed := (Tuning.RUN_SPEED if f.is_held(InputFrame.RUN) else Tuning.WALK_SPEED) * speed_mult()
			if mount != "":  # a mount walks at its own pace and sprints with RUN
				speed *= Tuning.MOUNT_SPRINT if f.is_held(InputFrame.RUN) else Tuning.MOUNT_WALK
			var target := f.move_x * speed
			var has_input := absf(target) > 10.0
			if grounded:
				var grip := (Tuning.GROUND_ACCEL if has_input else Tuning.GROUND_DECEL) * floor_friction
				velocity.x = lerpf(velocity.x, target, grip)
				if not has_input and absf(velocity.x) < Tuning.STOP_SPEED and floor_friction >= 1.0:
					velocity.x = 0.0
			elif flip_t > 0.0 and has_input and signf(target) == signf(velocity.x) and absf(velocity.x) > absf(target):
				pass  # cartwheel: keep its speed boost through the air
			elif roll_jump_t > 0.0 and not (has_input and signf(target) != signf(velocity.x)) and absf(velocity.x) > absf(target):
				pass  # roll jump: the leap keeps the roll's speed unless you pull back
			else:
				velocity.x = lerpf(velocity.x, target, Tuning.AIR_ACCEL if has_input else Tuning.AIR_DECEL)
		Mode.CROUCH:
			# Crouching holds you still (a slight push only turns you around).
			velocity.x = lerpf(velocity.x, 0.0, Tuning.GROUND_DECEL * 1.5)
			if absf(velocity.x) < Tuning.STOP_SPEED:
				velocity.x = 0.0
		Mode.CRAWL:
			# Digital, like a keyboard: any real sideways push crawls at full speed,
			# so a stick held down-and-a-bit-sideways crawls instead of creeping.
			var dir := signf(f.move_x) if absf(f.move_x) >= Tuning.CRAWL_STICK else 0.0
			velocity.x = lerpf(velocity.x, dir * Tuning.CRAWL_SPEED, Tuning.GROUND_ACCEL)
		Mode.SLIDE:
			velocity.x = lerpf(velocity.x, 0.0, Tuning.SLIDE_FRICTION)
		Mode.ROLL:
			var sp := absf(velocity.x) if signf(velocity.x) == facing else 0.0
			var hill := downhill()
			var steep := absf(get_floor_normal().x) if grounded else 0.0
			var with := StackSync.rollers(self)
			var cruise := StackSync.roll_cruise(self, Tuning.ROLL_SPEED, Tuning.RUN_SPEED)
			if f.move_x * facing < -0.5:
				# Stick against the roll: brake, then swing round and roll back.
				sp -= Tuning.ROLL_BRAKE * dt
				if sp <= Tuning.ROLL_TURN_SPEED:
					facing = -facing
					sp = Tuning.ROLL_TURN_SPEED
					mode_t = maxf(mode_t, roll_time() * 0.6)
			elif hill == facing:
				# Rolling with gravity: speed up down the slope.
				sp = minf(maxf(sp, Tuning.ROLL_SPEED) + Tuning.ROLL_SLOPE_ACCEL * steep * dt, maxf(sp, Tuning.ROLL_SLOPE_MAX * StackSync.roll_top(self)))
			elif hill == -facing:
				# Uphill eats the momentum.
				sp = maxf(sp - Tuning.ROLL_UPHILL_DRAG * steep * dt / (1.0 + with), 0.0)
			elif sp > Tuning.RUN_SPEED * speed_mult() + 10.0:
				# Faster than any run (a slope, boosts): eases back down slowly on the flat.
				sp = lerpf(sp, cruise, Tuning.ROLL_CARRY)
			else:
				sp = lerpf(sp, cruise, Tuning.GROUND_ACCEL * 0.8)
			velocity.x = facing * sp
		Mode.RECOVER:
			velocity.x = lerpf(velocity.x, 0.0, 0.12)


func _try_jump() -> void:
	if buffer_t > 0.0 and mode == Mode.ROLL and (grounded or coyote_t > 0.0) and dizzy_t <= 0.0 and _can_stand():
		_roll_jump()
		return
	if buffer_t <= 0.0 or mode == Mode.ROLL or mode == Mode.RECOVER or pound != Pound.NONE or dizzy_t > 0.0:
		return
	if in_water and (mode == Mode.NORMAL or _can_stand()):
		_swim_stroke()
		return
	var on_ground := grounded or coyote_t > 0.0
	# Crouch + jump on a one-way platform drops through it.
	if grounded and holding_down() and _standing_on_oneway():
		buffer_t = 0.0
		drop_t = Tuning.DROP_THROUGH_TIME
		set_collision_mask_value(4, false)
		position.y += 2.0
		grounded = false
		_set_mode(Mode.NORMAL if _can_stand() else Mode.CRAWL)
		Vfx.sound(&"dismount", position, color, 1.0, facing)
		return
	if not on_ground and can_wall_jump():
		_wall_jump()
		return
	if not on_ground and jumps_used >= max_jumps():
		return
	if mode != Mode.NORMAL:
		if not _can_stand():
			return
		_set_mode(Mode.NORMAL)
	air_jumped = not on_ground
	var v := Tuning.JUMP_VELOCITY
	var pound_jump := on_ground and pound_land_t > 0.0 and mount == ""
	if not on_ground and mount == "bat":
		v = Tuning.BAT_FLAP
		Vfx.sound(&"flutter", position, color, 1.0, facing)
	elif not on_ground and powers.has("parrot") and jumps_used >= Tuning.MAX_JUMPS:
		v = Tuning.PARROT_FLAP  # the parrot flaps you up a bit more
		Vfx.sound(&"flutter", position, color, 1.3, facing)
	if on_ground:
		# Triple jump: a ground jump soon after landing a chain jump, on the move, is the next step.
		var moving_on := absf(velocity.x) >= Tuning.CHAIN_MIN_SPEED and signf(velocity.x) == facing
		jump_chain = jump_chain + 1 if chain_t > 0.0 and jump_chain < 3 and moving_on else 1
		chain_t = 0.0
		if pound_jump:
			v = Tuning.POUND_JUMP_VELOCITY  # off a ground pound: springs you up (not a chain step)
			jump_chain = 0
			pound_land_t = 0.0
		elif jump_chain == 2:
			v = Tuning.CHAIN_JUMP_2
		elif jump_chain == 3:
			v = Tuning.CHAIN_JUMP_3
	else:
		break_chain()
	velocity.y = v * jump_mult() * Stacking.power_factor(self)
	jumps_used = maxi(jumps_used, 0) + 1
	if jump_chain == 3:
		jumps_used = max_jumps()  # the cartwheel is the finish: no air jump after it
		flip_t = Tuning.CARTWHEEL_TIME
		velocity.x = facing * maxf(absf(velocity.x), Tuning.RUN_SPEED * speed_mult()) * Tuning.CHAIN_BOOST
	grounded = false
	coyote_t = 0.0
	buffer_t = 0.0
	jump_t = 0.0
	thrown = false
	if pound_jump:
		Vfx.sound(&"pound_jump", position, color, 1.0, facing)
		Rumble.buzz(pad, Rumble.POUND)
	elif jump_chain >= 2:
		Vfx.sound(&"double_jump" if jump_chain == 3 else &"jump", position, color, 1.1 if jump_chain == 2 else 1.25, facing)
	else:
		Vfx.sound(&"double_jump" if air_jumped else &"jump", position, color, 1.0, facing)


func _variable_jump(dt: float) -> void:
	if jump_t < 0.0:
		return
	jump_t += dt
	if velocity.y >= 0.0:
		jump_t = -1.0
	elif not input.is_held(InputFrame.JUMP) and jump_t > Tuning.JUMP_MIN_HOLD:
		var floor_v := Tuning.MIN_JUMP_VELOCITY * jump_mult() * Stacking.power_factor(self)
		velocity.y = maxf(velocity.y * Tuning.JUMP_CUT, floor_v)
		jump_t = -1.0


func _landed(speed: float) -> void:
	if stun_on_land:  # thrown off a stack whose bottom got bonked: you land in a heap too
		stun_on_land = false
		bonk_t = Tuning.BONK_TIME
		Vfx.sound(&"bonk", position, color, 1.1, facing)
	# Landing a chain jump (no air jump on the way) opens the window for the next step.
	chain_t = Tuning.CHAIN_WINDOW if (jump_chain == 1 or jump_chain == 2) and not air_jumped else 0.0
	if chain_t == 0.0:
		jump_chain = 0
	flip_t = 0.0
	roll_jump_t = 0.0
	hard_land = speed > 1300.0 and not air_roll  # the air roll lands safely
	if air_roll:
		air_roll = false
		if absf(velocity.x) > Tuning.ROLL_ENTRY_SPEED:
			facing = 1 if velocity.x > 0.0 else -1
			_set_mode(Mode.ROLL)  # keep the momentum rolling along the ground
			mode_t = roll_time()
	land_t = 0.3 if hard_land else 0.12
	air_jumped = false
	if speed > 150.0:
		Vfx.sound(&"land_hard" if hard_land else &"land", position, color, 1.0, facing)


## Up just pushed, standing (this tick, not last; on the ground as it was pushed): a ring portal's way in.
func up_pushed() -> bool:
	return up_stand


## Crouch button or a pad's stick held down: both crouch, crawl, drop through
## one-ways and enter pipes; only the button rolls.
func holding_down() -> bool:
	return input.is_held(InputFrame.CROUCH) or input.is_held(InputFrame.DOWN)


## Which way the floor under you slopes down: -1 left, 1 right, 0 flat / airborne.
func downhill() -> int:
	if not grounded:
		return 0
	var n := get_floor_normal()
	return 0 if absf(n.x) < 0.1 else int(signf(n.x))


## Anything that throws you up without a ground jump ends a triple-jump chain.
func break_chain() -> void:
	jump_chain = 0
	chain_t = 0.0
	flip_t = 0.0


func _standing_on_oneway() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < -0.7:
			# Works for tile maps too (their collider isn't a CollisionObject2D).
			if PhysicsServer2D.body_get_collision_layer(c.get_collider_rid()) & MASK_ONEWAY:
				return true
	return false


func _set_mode(m: Mode) -> void:
	if m == mode:
		return
	var crouched := m != Mode.NORMAL
	if crouched != (mode != Mode.NORMAL):
		_set_height(Tuning.CROUCH_H if crouched else stand_h())
	mode = m


func _set_height(h: float) -> void:
	_rect.size = Vector2(Tuning.BODY_W, h)
	shape.position = Vector2(0, Tuning.FEET_Y - h * 0.5)


func _can_stand() -> bool:
	if mode == Mode.NORMAL:
		return true
	return not test_move(global_transform, Vector2(0, -(stand_h() - Tuning.CROUCH_H)))


func top_y() -> float:
	return position.y + Tuning.FEET_Y - (stand_h() if mode == Mode.NORMAL else Tuning.CROUCH_H)


# --- Power-ups and damage (NSMBW rules: a power-up is your extra hit) ---
func give(kind: String) -> void:
	if twin_of != null:  # a copy picks things up for its owner
		twin_of.give(kind)
		return
	if kind == "twin":  # the Twin Berry: not held, it makes a copy of you
		if world != null:
			world.add_twin(self)
	elif kind == "star":
		star_t = Tuning.STAR_TIME * PetGrowth.more(skills, "glow")
	elif kind != "":
		if kind in WEAPONS:  # one spin-button weapon at a time
			powers.assign(powers.filter(func(k: String) -> bool: return not k in WEAPONS))
		powers.erase(kind)  # the same one again just moves it to the top
		powers.append(kind)
		if world != null:
			world.pulls = true
		while powers.size() > Tuning.MAX_POWERS:
			powers.pop_front()


func has_power(kind: String) -> bool:
	return powers.has(kind)


## The spin-button weapon you hold ("" for none).
func weapon() -> String:
	for k in powers:
		if k in WEAPONS:
			return k
	return ""


## How long a roll goes on by itself.
func roll_time() -> float:
	return Tuning.ROLL_TIME * PetGrowth.more(skills, "roll")


func speed_mult() -> float:
	var m := Tuning.SPEED_MULT if powers.has("speed") or star_t > 0.0 else 1.0
	match mount:
		"yak": m *= Tuning.YAK_SPEED
		"horse": m *= Tuning.HORSE_SPEED
		"": m *= Tuning.PADDLE_SPEED if swim else 1.0  # treading water
	if in_water:
		m *= Tuning.SWIM_SPEED * PetGrowth.swim_mult(pet_swim)
	else:
		m *= PetGrowth.more(skills, "zoom")
	if Session.twist == "speedy":
		m *= Remix.SPEEDY
	return m * StackSync.speed_power(self)  # (the bottom of a stack: faster with every rider, more so in sync)


## Which way this player holds (StackSync compares a rider's with its bottom's).
func sync_dir() -> Vector2:
	return Vector2(signf(input.move_x), 0.0) if absf(input.move_x) > 0.3 else Vector2.ZERO


## Rolling along the ground, and landed (StackSync: riders roll with the bottom of their stack).
func sync_rolling() -> bool:
	return mode == Mode.ROLL


func sync_landed() -> bool:
	return grounded


## A press in sync on this stack (its bottom): the move it made, stronger at once. The sim's.
func sync_kick(action: int) -> void:
	if action == InputFrame.JUMP and velocity.y < 0.0:
		velocity.y *= 1.0 + StackSync.KICK
	elif action == InputFrame.CROUCH and mode == Mode.ROLL:
		velocity.x *= 1.0 + StackSync.KICK
	else:
		return
	Vfx.spawn("sparkle", position + Vector2(0, Tuning.FEET_Y), color)


## Moon Boots: low gravity. (And a pet's Feather Fall, on the way down.)
func grav_mult() -> float:
	return (PetGrowth.less(skills, "feather") if velocity.y > 0.0 and not thrown else 1.0) * (Tuning.MOON_GRAVITY if powers.has("moon_boots") else 1.0) * (Remix.MOON_GRAV if Session.twist == "moon" else 1.0)


func jump_mult() -> float:
	var m := PetGrowth.more(skills, "spring") * (Tuning.JUMP_MULT if powers.has("jump") else 1.0) * (Tuning.MOON_JUMP if powers.has("moon_boots") else 1.0)
	match mount:
		"lizard": m *= Tuning.LIZARD_JUMP
		"yak": m *= Tuning.YAK_JUMP
		"horse": m *= Tuning.HORSE_JUMP
	return m


func max_jumps() -> int:
	var n := Tuning.MAX_JUMPS
	match mount:
		"lizard": n = 1  # it flutters instead
		"bat": n = 1 + Tuning.BAT_FLAPS
		"camel": n = 1 + Tuning.CAMEL_HOPS
	if powers.has("parrot"):
		n += Tuning.PARROT_FLAPS
	return n + (1 if powers.has("triple_jump") else 0) + (1 if powers.has("wings") else 0)


## Dragon Wings: falling with jump held (not pounding, rolling or carried) floats down slowly.
func gliding() -> bool:
	return powers.has("wings") and not grounded and not in_water and velocity.y > 0.0 and input.is_held(InputFrame.JUMP) \
		and pound == Pound.NONE and not air_roll and carrier == null and mount == "" and not ladder


func has_star() -> bool:
	return star_t > 0.0


func is_dead() -> bool:
	return dead


func is_invincible() -> bool:
	return invuln > 0.0 or star_t > 0.0 or dead or finished


## Taking a hit: lose your power-up, or pop if you have none.
func hurt() -> void:
	if is_invincible() or is_warping():
		return
	if twin_of != null:  # a copy pops at the first hit
		die(true)
		return
	if PetGrowth.guarded(self):
		invuln = Tuning.HURT_INVULN * PetGrowth.brave_mult(pet_brave)
		Sfx.play(&"pop", position)
		Vfx.spawn("sparkle_pop", position, color, {scale = 1.6})
		return
	if world != null and is_a_bot():
		BotTactics.record_hurt(self, world)  # (every bot learns from it)
	if world != null:
		world.scatter_coins(self)  # (the coin drop rule)
	if world != null and world.minigame != null and world.minigame.on_hurt(self):
		return  # Battle: it cost a heart (or your power-up) instead
	SoulLight.hurt(slot)  # (darker round them a moment)
	if mount != "":  # the mount takes the hit and runs off
		if mount == "turtle":
			paddle_t = Tuning.PADDLE_TIME  # (in the water you tread water instead of sinking at once)
		dismount_mount(true, true, position.x + facing * 10.0)
		invuln = Tuning.HURT_INVULN * PetGrowth.brave_mult(pet_brave)
		Vfx.sound(&"hurt", position, color, 1.0, facing)
		Rumble.buzz(pad, Rumble.HIT)
		return
	if not powers.is_empty():
		powers.pop_back()  # the newest one goes first
		invuln = Tuning.HURT_INVULN * PetGrowth.brave_mult(pet_brave)
		Vfx.sound(&"hurt", position, color, 1.0, facing)
		Rumble.buzz(pad, Rumble.HIT)
	else:
		die(true)


## pop: knocked out by an enemy (arcs up); otherwise fell in a pit / liquid.
func die(pop: bool) -> void:
	if dead or is_warping():
		return
	if twin_of != null:  # a copy just pops (World._update_twins takes it away)
		dead = true
		dead_pop = pop
		death_pos = position
		shape.set_deferred(&"disabled", true)
		return
	if powers.has("ankh") and not finished:
		_ankh_save()
		return
	if world != null and not finished and world.twin_takes_over(self):
		return  # one of your copies carries on as you
	if carrier != null:
		Stacking.detach(self, Vector2.ZERO)
	if carried != null:
		Stacking.detach(carried, Vector2.ZERO)
	_drop_mount_home()
	ladder = false
	paddle_t = 0.0
	dead = true
	dead_pop = pop
	death_pos = position
	if world != null:
		world.on_player_down(self)
	Rumble.buzz(pad, Rumble.KNOCKOUT)
	pound = Pound.NONE
	dizzy_t = 0.0
	if use_lives and not finished and not bool(Session.rule("infinite_lives")):  # (the "infinite_lives" rule: never one less; past the goal it's free)
		lives -= 1
		SoulLight.lost_life(slot)  # (darker round them: it fades again)
		if lives <= 0:
			lives = 0
			out = true  # that was the last one
	break_chain()
	dead_t = (Tuning.DEATH_TIME if pop else Tuning.PIT_TIME) * PetGrowth.less(skills, "comeback")
	shape.set_deferred(&"disabled", true)
	velocity = Vector2(0, -850) if pop else Vector2.ZERO
	powers.clear()
	star_t = 0.0
	spin_t = 0.0
	air_roll = false
	thrown = false
	jump_t = -1.0
	_set_mode(Mode.NORMAL)
	Vfx.sound(&"die" if pop else &"fall", position, color, 1.0, facing)


## Was this player falling onto something whose top is at `top` this tick?
func can_stomp(top: float) -> bool:
	return not dead and carrier == null and fall_speed > 50.0 and prev_pos.y + Tuning.FEET_Y <= top + 14.0


func stomp_bounce(v := -560.0) -> void:
	break_chain()
	pound = Pound.NONE
	stomp_chain += 1
	if stomp_chain >= Tuning.STOMP_1UP:
		pending_1up += 1
	velocity.y = v * (1.3 if input.is_held(InputFrame.JUMP) else 1.0) * PetGrowth.more(skills, "boing")
	jumps_used = 1
	jump_t = 0.0
	air_jumped = false
	grounded = false
	thrown = false


func launch(v: float) -> void:
	break_chain()
	pound = Pound.NONE
	coyote_t = 0.0  # (thrown up: no ground jump left over to cut the launch short)
	buffer_t = 0.0
	velocity.y = v
	jumps_used = 1
	jump_t = -1.0
	grounded = false
	thrown = false


func body_rect() -> Rect2:
	var top := top_y()
	return Rect2(position.x - Tuning.BODY_W * 0.5, top, Tuning.BODY_W, position.y + Tuning.FEET_Y - top)


## Float in a bubble at `at` (after a knock-out, or by choice: LB / Q). Out of
## play like a dead player until a teammate touches it; power-ups are kept.
func enter_bubble(at: Vector2) -> void:
	if mount != "":
		dismount_mount(false, false, position.x)
	if carrier != null:
		Stacking.detach(self, Vector2.ZERO)
	if carried != null:
		Stacking.detach(carried, Vector2.ZERO)
	dead = true
	dead_pop = false
	dead_t = 0.0
	paddle_t = 0.0
	bubble = true
	bubble_t = 0.0
	bubble_heading = -PI * 0.5
	bubble_idle_t = Tuning.BUBBLE_IDLE_DRIFT
	pound = Pound.NONE
	dizzy_t = 0.0
	position = at
	prev_pos = at
	velocity = Vector2.ZERO
	spin_t = 0.0
	air_roll = false
	thrown = false
	jump_t = -1.0
	break_chain()
	_set_mode(Mode.NORMAL)
	shape.set_deferred(&"disabled", true)
	reset_physics_interpolation()


## Leave the playing field for the rest of the level (no lives, or a retry).
func sit_out() -> void:
	dead = true
	out = true
	bubble = false
	lives = 0
	dead_t = 0.0
	velocity = Vector2.ZERO
	shape.set_deferred(&"disabled", true)


## Put the player somewhere fresh (spawn / respawn / level start).
func place(pos: Vector2, give_invuln: bool) -> void:
	if mount != "":
		_drop_mount_home()
	position = pos
	prev_pos = pos
	velocity = Vector2.ZERO
	bonk_t = 0.0  # (a fresh start: not still dazed, dashing or knocked back from before)
	dash_t = 0.0
	knock_t = 0.0
	stun_on_land = false
	warp = Warp.NONE
	ladder = false
	paddle_t = 0.0
	grounded = false
	thrown = false
	jump_t = -1.0
	jumps_used = 0
	break_chain()
	coyote_t = 0.0  # (frozen while dead: a stale one gave a free mid-air jump after respawning)
	buffer_t = 0.0
	spin_t = 0.0
	air_roll = false
	wall_dir = 0
	wall_t = 0.0
	wall_lock = 0.0
	kicked_side = 0
	jet_fuel = Tuning.JET_FUEL
	jet_on = false
	dead = false
	dead_t = 0.0
	bubble = false
	bubble_t = 0.0
	out = false
	stomp_chain = 0
	pound = Pound.NONE
	pound_landed = false
	dizzy_t = 0.0
	visible = true
	shape.set_deferred(&"disabled", false)
	_set_mode(Mode.NORMAL)
	if give_invuln:
		invuln = Tuning.RESPAWN_INVULN
	reset_physics_interpolation()


# ============================================================================
# Presentation (reads simulation state only)
# ============================================================================

func _process(delta: float) -> void:
	sprite.flip_h = facing < 0
	if _sprite_home == Vector2.ZERO:
		_sprite_home = sprite.position
	if carrier == null and stack_shift + Vector2(stack_tilt, _lean) != Vector2.ZERO:  # (off the stack: stood straight again)
		_lean = 0.0
		_lean_v = 0.0
		stack_tilt = 0.0
		stack_shift = Vector2.ZERO
		sprite.position = _sprite_home
	if ladder:  # hand over hand: flip back and forth while moving
		if velocity.length() > 10.0:
			_climb_anim += delta
		sprite.flip_h = int(_climb_anim * 7.0) % 2 == 0
	if warp != Warp.NONE and warp_portal:  # a portal: spinning down to nothing in its middle, or back out of it
		z_index = 2
		var turn_t := warp_t - _warp_turn()  # (one of a stack: in their turn)
		visible = warp == Warp.SINK or (warp == Warp.RISE and turn_t >= 0.0)
		var k := clampf(turn_t / WARP_SINK, 0.0, 1.0) if warp == Warp.SINK else 1.0 - clampf(turn_t / WARP_RISE, 0.0, 1.0)
		sprite.position = _sprite_home
		sprite.rotation = k * k * TAU * 2.5 * float(facing)
		fx.scale = Vector2.ONE * maxf(1.0 - k, 0.02)
		sprite.modulate = Color(1.0 + k * 0.6, 1.0 + k * 0.3, 1.0 + k * 0.9)  # (lit up by it)
		if sprite.animation != &"fall":
			sprite.play(&"fall")
		return
	if warp != Warp.NONE:
		z_index = -1  # behind the pipe's tiles
		visible = warp == Warp.SINK or (warp == Warp.RISE and warp_t >= 0.0)
		if warp_tall > 1:  # (one of a stack: not there till their turn, nor once they're in)
			visible = visible and position.y < warp_mouth.y - Tuning.FEET_Y + Tuning.BODY_H + 3.0
		sprite.position = _sprite_home
		sprite.rotation = 0.0
		fx.scale = Vector2.ONE
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		return
	if z_index == -1:
		z_index = 0
		visible = not dead or dead_pop
	_bubble_fx.visible = bubble
	if bubble:
		visible = true
		var wob := DetMath.sin(Time.get_ticks_msec() / 260.0 + slot)
		var lean := clampf(velocity.x / Tuning.BUBBLE_FLY_SPEED, -1.0, 1.0) * 0.45  # leaning into the turn
		sprite.rotation = wob * 0.18 + lean
		sprite.flip_v = false
		fx.scale = Vector2(0.82, 0.82)
		sprite.modulate = Color.WHITE
		if sprite.animation != &"fall":
			sprite.play(&"fall")
		_place_hat()  # (on the head in this pose too: it was left where the last one had it)
		return
	if out and dead_t <= 0.0:
		visible = false
		return
	_show_mount()
	_hold_anims(delta)
	var anim := _pick_animation()
	if sprite.animation != anim:
		if anim == &"skid" or (anim == &"crouch" and mode == Mode.SLIDE):
			Vfx.sound(&"skid", global_position, color, 1.0, facing)
		elif anim == &"roll":
			Vfx.sound(&"spin", global_position, color, 0.8, facing)
		sprite.play(anim)
	if dance != "" and anim == StringName(dance) and world != null:  # (everyone at the same dance is on the same beat)
		var beat := float(world.tick_count) / 60.0 * sprite.sprite_frames.get_animation_speed(anim)
		sprite.set_frame_and_progress(int(beat) % maxi(sprite.sprite_frames.get_frame_count(anim), 1), beat - floorf(beat))
	sprite.speed_scale = 2.0 if air_roll else 1.0  # the air roll tumbles twice as fast
	if mode == Mode.ROLL and carried != null and StackSync.rollers(self) > 0:
		sprite.speed_scale = clampf(absf(velocity.x) / 380.0, 1.0, 2.4)  # (a stack rolling in step: a blur)
	_curl = lerpf(_curl, 1.0 if mode == Mode.ROLL or StackSync.rolls_along(self) else 0.0, 1.0 - exp(-18.0 * delta))
	sprite.rotation = TAU * Tuning.SPIN_TURNS_PER_SEC * spin_age * facing if spin_t > 0.0 else 0.0
	if flip_t > 0.0 and spin_t <= 0.0:  # cartwheel: one eased turn over the jump
		sprite.rotation = TAU * smoothstep(0.0, 1.0, 1.0 - flip_t / Tuning.CARTWHEEL_TIME) * facing
	if pound == Pound.WINDUP and mount == "":  # one quick flip before the drop (a rider stays seated)
		sprite.rotation = TAU * smoothstep(0.0, 1.0, 1.0 - pound_t / Tuning.POUND_WINDUP) * facing
	elif dizzy_t > 0.0:
		sprite.rotation = DetMath.sin(Time.get_ticks_msec() / 45.0) * 0.18
	elif anim == &"swim":  # underwater: the body turned the way you're swimming (presentation)
		var tilt := clampf(atan2(velocity.y, absf(velocity.x) + 60.0), -1.2, 1.2) * facing
		sprite.rotation = tilt
	if carrier != null:
		_stack_pose(delta)
	if dead:
		visible = dead_pop
		sprite.rotation = 0.0
		fx.scale = Vector2.ONE
		sprite.flip_v = true
		sprite.modulate = Color(1, 1, 1, 0.85)
		return
	sprite.flip_v = false
	_juice(delta)
	_place_hat()
	if Session.twist == "giant":  # (in a stack they're their usual size: they'd stand in each other)
		_giant = lerpf(_giant, Remix.GIANT if carrier == null and carried == null and mount == "" else 1.0, 1.0 - exp(-10.0 * delta))
		fx.scale *= _giant
	if star_t > 0.0:
		sprite.modulate = Color.from_hsv(fmod(Time.get_ticks_msec() / 400.0, 1.0), 0.4, 1.0)
	elif invuln > 0.0 and cheer_t <= 0.0:  # (holding up a crown: safe, but not blinking)
		sprite.modulate.a = 0.35 if int(invuln * 12.0) % 2 == 0 else 1.0
	elif treading_water() and paddle_t < 1.0:  # about to sink: a warning flash
		sprite.modulate = SINKING if int(paddle_t * 8.0) % 2 == 0 else Color.WHITE
	else:  # (a metal look glints by itself, in its shader)
		sprite.modulate = Color.WHITE


# Juice: squash on landing, stretch on take-off, dust under the feet. Edges
# are found by comparing the sim state with what the last frame saw.
var _squash := Vector2.ONE
var _seen_land := 0.0
var _seen_grounded := false
var _seen_vy := 0.0
var _dust_t := 0.0
var _seen_flip := 0.0
var _seen_air_roll := false
var _seen_swim := false
var _beam_glow := 0.0
var _streak_t := 0.0

const STREAK := Color(0.85, 0.93, 1.0, 0.6)
const SPLASH := Color(0.75, 0.9, 1.0, 0.85)
const SINKING := Color(0.5, 0.7, 1.0)


## Beamed in (dropped in mid-level): start stretched into a streak of light.
func beam_in() -> void:
	_squash = Vector2(0.25, 2.6)
	_beam_glow = 1.0


var _trail_t := 0       # slides and rolls: a dust trail every few puffs
var _seen_wall := false
var _jet_fx_t := 0.0
var _jet_fx_n := 0
const JET_FLAME := Color(1.0, 0.62, 0.2, 0.95)
var _wall_fx_t := 0.0
var _wall_fx_n := 0
var _seen_water := false
var _star_fx_t := 0.0


var _giant := 1.0  # Remix mode's giants: how big they're drawn now


func _juice(delta: float) -> void:
	var parent := get_parent()
	var feet := position + Vector2(0, Tuning.FEET_Y)
	var on_ground := grounded and carrier == null
	if land_t > _seen_land + 0.01 and _seen_vy > 250.0:
		var k := clampf(_seen_vy / 1300.0, 0.3, 1.0)
		_squash = Vector2(1.0 + 0.38 * k, 1.0 - 0.32 * k)
		Juice.dust(parent, feet, 4 + int(6 * k), 0.0, 0.6 + 0.8 * k)
		var world := parent.get_parent() if parent != null else null  # players live in the World's actor layer
		if hard_land and world != null and world.has_method("shake"):
			world.shake(4.0)
	elif velocity.y < _seen_vy - 350.0 and velocity.y < -300.0 and carrier == null:
		_squash = Vector2(0.76, 1.26)
		if _seen_grounded:
			Juice.dust(parent, feet, 4, 0.0, 0.7)
		else:
			Juice.ring(parent, feet)
	if flip_t > _seen_flip + 0.01:
		Juice.dust(parent, feet, 10, 0.0, 1.3)
		Vfx.spawn("star_poof", feet + Vector2(0, -24), color, {spin = true})
		Juice.ring(parent, feet + Vector2(0, -20), Color(1.0, 0.95, 0.6, 0.9))
	_seen_flip = flip_t
	# Air roll: a puff as you curl up, a streak behind the dive, a burst where it lands.
	var mid := position + Vector2(0, Tuning.FEET_Y - 22.0)
	if air_roll and not _seen_air_roll:
		_squash = Vector2(1.18, 0.84)
		Juice.ring(parent, mid, STREAK)
		Vfx.spawn("burst_ring", mid, color, {scale = 0.6})
	elif air_roll:
		_streak_t -= delta
		if _streak_t <= 0.0:
			Juice.dust(parent, mid + Vector2(0, -14), 1, -signf(velocity.x), 0.35, STREAK)
			_streak_t = 0.025
	elif _seen_air_roll and on_ground:
		Juice.dust(parent, feet, 12, 0.0, 1.3)
		Vfx.spawn("ground_ring", feet, color)
		var w := parent.get_parent() if parent != null else null
		if w != null and w.has_method("shake"):
			w.shake(2.5)
	_seen_air_roll = air_roll
	if wall_dir != 0:  # sliding down a wall: dust scraped off it, in your colour, and the scrape
		var hand := position + Vector2(wall_dir * Tuning.BODY_W * 0.5, -10.0)
		if not _seen_wall:
			_squash = Vector2(0.86, 1.12)
			_wall_fx_t = 0.0
			_wall_fx_n = 0
		_wall_fx_t -= delta
		if _wall_fx_t <= 0.0 and velocity.y > 60.0:
			Juice.dust(parent, hand + Vector2(0, 14), 1, -float(wall_dir), 0.4)
			Vfx.spawn("dust_run", hand + Vector2(0, 8), color, {flip = true, scale = 0.7}, -float(wall_dir))
			_wall_fx_n += 1
			if _wall_fx_n % 2 == 1:
				Sfx.play(&"wall_slide", position, 1.0, false)
			_wall_fx_t = 0.11
	_seen_wall = wall_dir != 0
	if jet_on:  # Jetpack: flames out the bottom, and its roar
		_jet_fx_t -= delta
		if _jet_fx_t <= 0.0:
			Juice.dust(parent, feet + Vector2(-6.0 * facing, -4.0), 2, 0.0, 0.5, JET_FLAME)
			Vfx.spawn("dust_run", feet, color, {scale = 0.5})
			_jet_fx_n += 1
			if _jet_fx_n % 3 == 1:
				Sfx.play(&"jet", position, 1.0, false)
			_jet_fx_t = 0.04
	if swim and not _seen_swim and mount == "":  # knocked off the turtle: a splash down into the water
		Juice.dust(parent, feet, 10, 0.0, 1.2, SPLASH)
		Juice.ring(parent, feet, SPLASH)
		Vfx.spawn("splash", feet)
		Vfx.sound(&"bubble", position, color, 1.2, facing)
	_seen_swim = swim
	if in_water and not _seen_water:  # into the water (or out of it): a splash at the surface
		Vfx.spawn("splash", feet + Vector2(0, -10))
	elif _seen_water and not in_water and velocity.y < -100.0:
		Vfx.spawn("splash", feet, -1, {scale = 0.8})
	_seen_water = in_water
	if star_t > 0.0:  # star power: sparkles fly off you
		_star_fx_t -= delta
		if _star_fx_t <= 0.0:
			Vfx.spawn("sparkle_pop", position + Vfx.jitter(Rect2(-22, -60, 44, 60)), -1, {scale = 0.35})
			_star_fx_t = 0.12
	_dust_t -= delta
	if on_ground and _dust_t <= 0.0:
		var speed := absf(velocity.x)
		var anim := sprite.animation
		if anim == &"skid" or mode == Mode.SLIDE or mode == Mode.ROLL:
			if speed > 60.0:
				Juice.dust(parent, feet, 1, -signf(velocity.x), 0.7)
				_dust_t = 0.05
				_trail_t -= 1
				if _trail_t <= 0:
					Vfx.spawn("dust_run", feet, color, {flip = true}, -signf(velocity.x))
					_trail_t = 3
		elif speed > Tuning.RUN_ANIM_SPEED * 1.15:
			Juice.dust(parent, feet, 1, -signf(velocity.x), 0.45)
			Vfx.spawn("dust_run", feet, color, {flip = true}, -signf(velocity.x))
			_dust_t = 0.16
	_seen_land = land_t
	_seen_grounded = on_ground
	_seen_vy = velocity.y
	_squash = _squash.lerp(Vector2.ONE, 1.0 - DetMath.exp(-(5.0 if _beam_glow > 0.0 else 13.0) * delta))
	fx.scale = _squash
	_idle_dance(delta)
	if _beam_glow > 0.0:  # fading out of beam-light colour
		_beam_glow = maxf(_beam_glow - delta * 1.6, 0.0)
		sprite.modulate = Color(1, 1, 1).lerp(Juice.beam_color(Session.look_color(color)) * 1.6, _beam_glow)


## The idle dances' three moves, as the dance wheel names them (WheelInput.DANCES).
const MOVES: Array[String] = ["bounce", "sway", "spin"]


## Idle dances: stand still long enough and everyone does a little dance together, on the
## same beat (the clock is the world's). Presentation only: nothing here touches the simulation.
const IDLE_WAIT := 7.0     # seconds standing about before the dancing starts...
const DANCER_WAIT := 1.5   # ...or this, for a bot with the Dancer toggle
const EMOTE_LEN := 5.0     # each dance goes on this long, then the next
var _idle_t := 0.0
var _last_note := -1


## Starts a dance (the dance wheel's pick). False when you can't now (in the air, carried, riding, out).
func start_dance(kind: String) -> bool:
	if dead or not grounded or carrier != null or mount != "" or kind == "":
		return false
	dance = kind
	dance_t = DANCE_TIME
	if twin_of == null and not is_a_bot():
		Achievements.add("dances")
	return true


func _idle_dance(delta: float) -> void:
	var which := -1
	if dance != "":  # (danced by hand: the sheet's own dance, else one of these moves)
		which = maxi(MOVES.find(dance), 0)
		if MOVES.find(dance) < 0 and sprite.animation == StringName(dance):
			fx.rotation = lerp_angle(fx.rotation, 0.0, 1.0 - DetMath.exp(-12.0 * delta))
			return
	var still := grounded and carrier == null and carried == null and mount == "" and not dead and not bubble \
		and absf(velocity.x) < 8.0 and input.held == 0 and absf(input.move_x) < 0.2 and absf(input.move_y) < 0.2
	if which < 0 and (not still or not bool(Session.settings.get("idle_dances", true))):
		_idle_t = 0.0
		fx.rotation = lerp_angle(fx.rotation, 0.0, 1.0 - DetMath.exp(-12.0 * delta))
		return
	var t := (float(world.tick_count) if world != null else 0.0) / 60.0
	if which < 0:
		_idle_t += delta
		var wait := DANCER_WAIT if is_a_bot() and bot_traits & BotBrain.DANCER != 0 else IDLE_WAIT
		if _idle_t < wait:
			return
		which = int((_idle_t - wait) / EMOTE_LEN) % 3
	match which:
		0:  # a bounce on the beat, turning to the other side each time
			var low := 1.0 - absf(DetMath.sin(t * 5.5))
			fx.scale = Vector2((1.0 if int(t * 2.75) % 2 == 0 else -1.0) * (1.0 + 0.16 * low), 1.0 - 0.2 * low)
			fx.rotation = lerp_angle(fx.rotation, 0.0, 1.0 - DetMath.exp(-12.0 * delta))
		1:  # a sway from side to side
			fx.rotation = DetMath.sin(t * 6.0) * 0.22
		2:  # a pirouette
			fx.scale = Vector2(DetMath.cos(t * 4.0), 1.0)
			fx.rotation = lerp_angle(fx.rotation, 0.0, 1.0 - DetMath.exp(-12.0 * delta))
	var note := int(t * 1.5)
	if note != _last_note and world != null:  # a little sparkle over the head, now and then
		_last_note = note
		world.effect("sparkle", position + Vector2(randf_range(-14.0, 14.0), -70.0))


## The mount under a rider, and the rider raised onto its back (presentation).
func _show_mount() -> void:
	var raise := Tuning.MOUNT_RAISE if mount != "" else PowerLooks.lift_of(powers, weapon()) * PowerLooks.FEET_2D  # (or up on spring shoes)
	if in_water and not grounded and (sprite.animation == &"swim" or sprite.animation == &"swim_surface"):
		raise += Tuning.SWIM_RAISE  # (a swimmer lies along the frame's feet: up to your middle)
	sprite.position = Tuning.SPRITE_OFFSET - fx.position - Vector2(0, raise)
	if mount != _mount_shown:
		_mount_shown = mount
		_mount_sprite.visible = mount != ""
		if mount != "":
			_mount_sprite.sprite_frames = Art.frames("mount_" + mount)
			_mount_sprite.centered = true
			_mount_sprite.offset = Vector2(0, -Art.sprite_size("mount_" + mount).y * 0.5)
			Vfx.sound(&"mount", global_position, color, 1.0, facing)
	if mount == "":
		_mount_sprinting = false
		return
	_mount_sprite.flip_h = facing < 0
	var speed := absf(velocity.x)
	var anim := &"idle"
	var sprinting := grounded and input.is_held(InputFrame.RUN) and speed > Tuning.RUN_ANIM_SPEED
	if pound != Pound.NONE:
		anim = &"pound"  # tucked up in the air, then slamming down
	elif swim:
		anim = &"flap"  # the turtle paddling
	elif not grounded:
		anim = &"flap" if mount == "bat" or flutter_t > 0.0 else &"jump"
	elif sprinting:
		anim = &"sprint"
	elif speed > Tuning.RUN_ANIM_SPEED:
		anim = &"run"
	elif speed > 10.0:
		anim = &"walk"
	if not _mount_sprite.sprite_frames.has_animation(anim):
		anim = &"run" if anim == &"sprint" else &"jump"
	if _mount_sprite.animation != anim:
		_mount_sprite.play(anim)
	if anim == &"pound":
		_mount_sprite.frame = 0 if pound == Pound.WINDUP else mini(1, _mount_sprite.sprite_frames.get_frame_count(anim) - 1)
	if world != null:  # the mount's own sprint effects
		if sprinting and not _mount_sprinting:
			MountFx.sprint_start(world, self)
			_mount_trail_t = 0.0
		elif sprinting:
			_mount_trail_t += get_process_delta_time()
			if _mount_trail_t > 0.09:
				_mount_trail_t = 0.0
				MountFx.sprint_trail(world, self)
	_mount_sprinting = sprinting


## `anim` if the character sheet has it, else `instead` (an older sheet without the swimming ones).
func _have(anim: StringName, instead: StringName) -> StringName:
	return anim if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim) else instead


## On a stack (presentation): in step with the bottom's run (the same frame), swaying on a spring - left behind
## as it speeds off or brakes, leaning the way the rider holds - and the tower bending with every sway below.
const LEAN_INERTIA := 0.00011   # radians per px/s^2 the bottom speeds up or brakes
const LEAN_HOLD := 0.14         # leaning the way the rider holds (into the run: in sync, it stands tall)
const LEAN_SPRING := 70.0
const LEAN_DAMP := 7.0
const LEAN_MAX := 0.45
const ROLL_DROP := 8.0          # px: whoever's on someone curled up in a roll stands this much lower
var _curl := 0.0                # how far into a roll it's drawn, 0..1
var tilt: GroundTilt            # leans the figure with the ground
var _sprite_home := Vector2.ZERO
var stack_tilt := 0.0            # how far over it leans with everyone under it, and where that puts it (its picture)
var stack_shift := Vector2.ZERO


func _stack_pose(delta: float) -> void:
	var b := Stacking.bottom_of(self)
	var dt := maxf(delta, 0.001)
	var acc := (b.velocity.x - _lean_bv) / dt
	_lean_bv = b.velocity.x
	var want := clampf(-acc * LEAN_INERTIA, -LEAN_MAX, LEAN_MAX) + input.move_x * LEAN_HOLD
	_lean_v += ((want - _lean) * LEAN_SPRING - _lean_v * LEAN_DAMP) * dt
	_lean = clampf(_lean + _lean_v * dt, -LEAN_MAX, LEAN_MAX)
	# (its carrier's own bend, worked out on its turn: at most a frame old)
	# (the bottom leans with the ground and is lowered onto it: the whole tower goes with it)
	var on_ground := carrier.carrier == null
	var under := carrier.tilt.rotation if on_ground else carrier.stack_tilt
	var from := carrier.stack_shift  # (where its feet are drawn, from where they'd stand)
	if on_ground:
		from = carrier.tilt.position + carrier.tilt.pivot.rotated(under) - carrier.tilt.pivot
	stack_tilt = under * (1.0 - StackSync.STAND_UP) + _lean * StackSync.sway_share(self)
	stack_shift = from + (Tuning.HEAD_OFFSET + Vector2(0.0, ROLL_DROP * carrier._curl)).rotated(under) - Tuning.HEAD_OFFSET
	if StackSync.rolls_along(self):
		sprite.flip_h = b.facing < 0
	sprite.rotation += stack_tilt
	sprite.position = _sprite_home.rotated(stack_tilt) + stack_shift
	if sprite.animation == b.sprite.animation and sprite.sprite_frames != null \
			and b.sprite.frame < sprite.sprite_frames.get_frame_count(sprite.animation):
		sprite.frame = b.sprite.frame  # (step for step with the bottom)


func _pick_animation() -> StringName:
	if ladder:
		return &"jump"
	if carrier != null:  # (riding: moving as one with the bottom - its run, its jump)
		var bottom := Stacking.bottom_of(self)
		if sync_roll and bottom.mode == Mode.ROLL:
			return &"roll"  # (curled up, tumbling along with it)
		if not bottom.grounded:
			return &"jump" if bottom.velocity.y < 0.0 else _have(&"fall", &"jump")
		var s := absf(bottom.velocity.x)
		return &"run" if s > Tuning.RUN_ANIM_SPEED else (&"walk" if s > 10.0 else &"idle")
	if bonk_t > 0.0:
		return &"stunned"  # sat down hard, seeing stars
	if cheer_t > 0.0:
		return _have(&"dance_cheer", &"idle") if grounded else &"jump"  # a crown held up overhead
	if dance.begins_with("dance_") and grounded:
		return _have(StringName(dance), &"idle")  # danced by hand (no such sheet: the idle, and _idle_dance's bounce)
	if pound != Pound.NONE or mount != "":
		return &"crouch"  # tucked for the pound; sitting on a mount
	if swim:  # treading water: paddling along, or flailing on the spot
		return &"walk" if absf(velocity.x) > 10.0 else &"fall"
	if in_water and not grounded:  # at the top: paddling along or treading water; under: swimming
		if surfaced:
			return _have(&"swim_surface", &"walk") if absf(velocity.x) > 10.0 else _have(&"tread", &"fall")
		return _have(&"swim", &"walk")
	if _toss_t > 0.0 and mode != Mode.ROLL:  # (just threw: the follow-through)
		return _have(&"throw", &"idle")
	if _holding() and mode != Mode.ROLL:  # something up over your head: arms up, holding it
		if _pick_t > 0.0 and grounded:
			return _have(&"pickup", &"idle")
		if grounded and absf(velocity.x) > 10.0:
			return _have(&"carry_walk", &"walk")
		if not grounded:  # in the air: the jump's legs (going up) or the fall's pedalling, the arms still up
			return _have(&"carry_jump", &"carry") if velocity.y < 0.0 else _have(&"carry_fall", &"carry")
		return _have(&"carry", &"idle")
	if air_roll:
		return &"roll"
	match mode:
		Mode.ROLL: return &"roll"
		Mode.RECOVER: return &"recover"
		Mode.CRAWL: return &"crawl" if absf(velocity.x) > 10.0 else &"crouch"
		Mode.CROUCH, Mode.SLIDE: return &"crouch"
	if not grounded:
		if wall_dir != 0:
			return &"wall_slide"
		if flip_t > 0.0:
			return &"double_jump"
		if velocity.y < 0.0:
			return &"double_jump" if air_jumped else &"jump"
		return &"fall"
	var speed := absf(velocity.x)
	if land_t > 0.0 and speed < 10.0:
		return &"land_hard" if hard_land else &"land"
	if speed > Tuning.SKID_SPEED and absf(input.move_x) > 0.5 and signf(input.move_x) != signf(velocity.x):
		return &"skid"
	if speed > Tuning.RUN_ANIM_SPEED:
		return &"run"
	return &"walk" if speed > 10.0 else &"idle"


## The hold animations' timing (presentation: watches what the sim did): lifting something up starts the
## pickup, letting go of it the throw's follow-through.
var _hold_shown := false
var _pick_t := 0.0
var _toss_t := 0.0


func _holding() -> bool:
	return (carried != null and carrier == null) or (held_prop != null and held_prop.alive)


func _hold_anims(delta: float) -> void:
	_pick_t = maxf(_pick_t - delta, 0.0)
	_toss_t = maxf(_toss_t - delta, 0.0)
	var holding := _holding()
	if holding and not _hold_shown:
		_pick_t = 6.0 / 18.0
		_toss_t = 0.0
	elif _hold_shown and not holding and not dead:
		_toss_t = 8.0 / 22.0
	_hold_shown = holding


## Floating "P1" marker. Counter-scaled so it stays the same size on screen.
class Tag extends Node2D:
	var _shown_finished := false
	var _shown_slot := -1
	var _shown_color := Color(0, 0, 0, 0)
	var _shown_stack := -1

	func _ready() -> void:
		z_index = 100
		material = Lighting.unlit()
		position = Vector2(0, -62)

	func _process(_delta: float) -> void:
		var cam := get_viewport().get_camera_2d()
		var z := cam.zoom.x if cam != null else 1.0
		scale = Vector2.ONE / maxf(z, 0.01)
		var p := get_parent() as Player
		var bottom := Stacking.bottom_of(p)
		var members: Array[Player] = [bottom]
		members.append_array(Stacking.tower_above(bottom))
		visible = p == bottom and p.twin_of == null  # (a copy has no name tag: the real you has)
		position = Vector2(0, -62.0 - 36.0 * float(members.size() - 1)
			- (Tuning.MOUNT_RAISE if bottom.mount != "" else 0.0))
		var signature := members.size()
		for member in members:  # (a look can change its colour)
			signature = (signature * 31 + member.slot) * 31 + Session.look_color(member.color).to_rgba32()
		if signature != _shown_stack:
			_shown_stack = signature
			queue_redraw()
		if p.finished != _shown_finished or p.slot != _shown_slot or Session.look_color(p.color) != _shown_color:  # all that changes the drawing
			_shown_finished = p.finished
			_shown_slot = p.slot
			_shown_color = Session.look_color(p.color)
			queue_redraw()

	func _draw() -> void:
		var p := get_parent() as Player
		if Stacking.bottom_of(p) != p:
			return
		var members: Array[Player] = [p]
		members.append_array(Stacking.tower_above(p))
		if members.size() == 1:
			_draw_marker(p)
			return
		var font := ThemeDB.fallback_font
		var tokens: Array[Dictionary] = []
		for i in members.size():
			if i > 0:
				tokens.append({"text": "+", "color": Color.BLACK, "outline": Color.WHITE, "size": 3})
			var member := members[i]
			tokens.append({"text": Session.tag_of(member.slot), "color": UiKit.readable(Session.look_color(member.color)),
				"outline": Color.BLACK, "size": 6})  # (the same weight as a lone player's "P2")
		var total_width := 0.0
		for token: Dictionary in tokens:
			var text_width := font.get_string_size(token.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			token["width"] = text_width + 6.0  # snug: names and plus signs nearly touch
			total_width += float(token.width)
		var teams := Session.teams_in(members.map(func(m: Player) -> int: return m.slot))
		for i in teams.size():  # (their teams' colours under the names, a stretch of each)
			var c := Session.team_color(teams[i])
			var long := total_width / teams.size()
			draw_rect(Rect2(-total_width * 0.5 + long * i - 1.0, -13.0, long + 2.0, 4.0), Session.team_edge(c))
			draw_rect(Rect2(-total_width * 0.5 + long * i, -12.0, long, 2.0), c)
		var cursor := -total_width * 0.5
		for token: Dictionary in tokens:
			var text := str(token.text)
			var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var x := cursor + (float(token.width) - text_width) * 0.5
			draw_string_outline(font, Vector2(x, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
				int(token.size), token.outline)
			draw_string(font, Vector2(x, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, token.color)
			cursor += float(token.width)

	func _draw_marker(p: Player) -> void:
		var c := Session.look_color(p.color)
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -12), Vector2(9, -12), Vector2(0, 3)]), Color.BLACK)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -10), Vector2(6, -10), Vector2(0, 0)]), c)
		var font := ThemeDB.fallback_font
		var text := Session.tag_of(p.slot)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		if p.team != 0 and Session.teams_on():
			draw_rect(Rect2(-w * 0.5 - 2.0, -13.0, w + 4.0, 4.0), Session.team_edge(Session.team_color(p.team)))
			draw_rect(Rect2(-w * 0.5 - 1.0, -12.0, w + 2.0, 2.0), Session.team_color(p.team))
		var x := -w * 0.5
		if Session.is_host_slot(p.slot):  # (the online host: the lobby's crown before their name)
			x = -(w + 22.0) * 0.5
			draw_texture_rect(Hud.host_crown(), Rect2(x, -31.0, 18.0, 13.0), false)
			x += 22.0
		elif Session.is_bot_slot(p.slot):  # (a bot: BOT before its name, the way the host has a crown)
			var bw := Hud.bot_badge_width(15.0)
			x = -(w + bw + 4.0) * 0.5
			Hud.draw_bot_badge(self, x, -21.0, 15.0, c)
			x += bw + 4.0
		draw_string_outline(font, Vector2(x, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color.BLACK)
		draw_string(font, Vector2(x, -16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiKit.readable(c))
		if p.finished:
			draw_string_outline(font, Vector2(-6, -36), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color.BLACK)
			draw_string(font, Vector2(-6, -36), "*", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.GOLD)


## The bubble around a knocked-out player (presentation only): it wobbles like a soap bubble, stretches
## along the way it's flying, its rim shimmers through the colours of a soap film, the shine slides round,
## sparkles circle it and little bubbles stream off behind it. Swooshes when it turns hard.
class BubbleFx extends Node2D:
	var _t := 0.0
	var _trail: Array = []   # [position (world), age, size]
	var _emit := 0.0
	var _last_heading := 0.0
	var _swoosh_cd := 0.0
	var _was_on := false
	var _rng := RandomNumberGenerator.new()  # (its own: the shared one belongs to the simulation)

	func _ready() -> void:
		z_index = 5
		material = Lighting.unlit()

	func _process(dt: float) -> void:
		var p := get_parent() as Player
		if not visible or p == null:
			_was_on = false
			_trail.clear()
			return
		_t += dt
		position = Vector2(0, -18)
		var v := p.velocity
		var sp := clampf(v.length() / Tuning.BUBBLE_FLY_SPEED, 0.0, 1.0)
		# squash and stretch: a soft wobble, longer along the way it flies
		var wob := Vector2(1.0 + DetMath.sin(_t * 5.3) * 0.05, 1.0 + DetMath.cos(_t * 4.7) * 0.05)
		rotation = v.angle() if sp > 0.05 else lerp_angle(rotation, 0.0, 1.0 - DetMath.exp(-3.0 * dt))
		scale = wob * Vector2(1.0 + 0.16 * sp, 1.0 - 0.1 * sp)
		# little bubbles stream off behind it
		_emit += dt * (6.0 + 22.0 * sp)
		while _emit >= 1.0:
			_emit -= 1.0
			var back := -v.normalized() if sp > 0.05 else Vector2(DetMath.sin(_t * 3.0), 1.0).normalized()
			var side := Vector2(-back.y, back.x) * _rng.randf_range(-16.0, 16.0)
			_trail.append([global_position + back * (Tuning.BUBBLE_RADIUS + 2.0) + side, 0.0, _rng.randf_range(2.5, 6.0)])
		for b in _trail:
			b[1] += dt
			b[0] += Vector2(0, -38.0) * dt
		_trail = _trail.filter(func(b: Array) -> bool: return b[1] < 0.9)
		# sounds: a wobbly hello, and a swoosh when it swings round
		if not _was_on:
			_was_on = true
			_last_heading = p.bubble_heading
		_swoosh_cd = maxf(_swoosh_cd - dt, 0.0)
		var turn := absf(angle_difference(_last_heading, p.bubble_heading)) / maxf(dt, 0.001)
		if turn > 2.4 and sp > 0.45 and _swoosh_cd <= 0.0:
			Sfx.play(&"bubble_swoosh", p.position, 0.9 + 0.3 * sp)
			_swoosh_cd = 0.45
		_last_heading = p.bubble_heading
		queue_redraw()

	func _draw() -> void:
		var r := Tuning.BUBBLE_RADIUS + 6.0
		var inv := get_global_transform().affine_inverse()
		for b in _trail:  # the stream (drawn in world space, through our own transform)
			var life: float = 1.0 - float(b[1]) / 0.9
			var at: Vector2 = inv * (b[0] as Vector2)
			draw_arc(at, float(b[2]) * (0.6 + 0.4 * life), 0.0, TAU, 12, Color(0.8, 0.95, 1.0, 0.7 * life), 1.6, true)
		draw_circle(Vector2.ZERO, r, Color(0.72, 0.9, 1.0, 0.2))
		# the soap film: the rim's colours slide round
		var n := 36
		for i in n:
			var a0 := TAU * i / n
			var hue := fmod(float(i) / n + _t * 0.18, 1.0)
			var film := Color.from_hsv(hue, 0.35, 1.0, 0.85)
			draw_arc(Vector2.ZERO, r, a0, a0 + TAU / n + 0.02, 3, film, 4.0, true)
		draw_arc(Vector2.ZERO, r - 3.0, 0.0, TAU, 48, Color(1, 1, 1, 0.25), 1.5, true)
		# the shine slides round the top-left, and a little one opposite
		var g := -PI * 0.72 + DetMath.sin(_t * 1.3) * 0.25
		draw_arc(Vector2.ZERO, r - 7.0, g - 0.35, g + 0.35, 12, Color(1, 1, 1, 0.85), 5.0, true)
		draw_circle(Vector2.RIGHT.rotated(g - 0.55) * (r - 10.0), 4.0, Color(1, 1, 1, 0.9))
		draw_circle(Vector2.RIGHT.rotated(g + PI) * (r - 9.0), 2.5, Color(1, 1, 1, 0.55))
		# sparkles circling it
		for k in 3:
			var a := _t * (1.4 + 0.3 * k) + TAU * k / 3.0
			var at := Vector2.RIGHT.rotated(a) * (r + 6.0 + 3.0 * DetMath.sin(_t * 4.0 + k))
			var s := 2.5 + 1.5 * DetMath.sin(_t * 7.0 + k * 2.0)
			draw_line(at - Vector2(s, 0), at + Vector2(s, 0), Color(1, 1, 1, 0.8), 1.5)
			draw_line(at - Vector2(0, s), at + Vector2(0, s), Color(1, 1, 1, 0.8), 1.5)
