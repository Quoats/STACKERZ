class_name MapPlayer extends CharacterBody3D

enum Pound { NONE, WINDUP, DROP }
enum Mode { NORMAL, CROUCH, CRAWL, SLIDE, ROLL, RECOVER }

## A player walking the 2.5D world map: a 3D body with the same figure as in
## the levels, billboarded. It moves like the platformer, 1:1: every number
## below is the levels' (Tuning, in px) times MAP_SCALE, so the timings, the
## acceleration curves and the proportions (walk is half a run, the jump's arc,
## the triple jump's steps) are the same, just sized to the map. Retune a level
## number and the map follows. Plus automatic step-up onto small ledges.

## Map units per level pixel. Run speed sets it: the map is sized to be crossed
## at 7.2 units/s, which is a level run (400 px/s).
const MAP_SCALE := 0.018
const WALK := Tuning.WALK_SPEED * MAP_SCALE
const RUN := Tuning.RUN_SPEED * MAP_SCALE
## On the islands and in 3D the sprint runs this much faster than the levels' (there's further to go), and breaking
## into one kicks you this much of the way to it at once.
const SPRINT_3D := 1.15
const SPRINT_KICK := 0.85
const CRAWL_SPEED := Tuning.CRAWL_SPEED * MAP_SCALE
const JUMP := -Tuning.JUMP_VELOCITY * MAP_SCALE
const JUMP_CUT := Tuning.JUMP_CUT
const MIN_JUMP := -Tuning.MIN_JUMP_VELOCITY * MAP_SCALE  # an early release still rises at least this fast
const CHAIN_JUMPS := [1.0, Tuning.CHAIN_JUMP_2 / Tuning.JUMP_VELOCITY, Tuning.CHAIN_JUMP_3 / Tuning.JUMP_VELOCITY]
const CHAIN_MIN_SPEED := Tuning.CHAIN_MIN_SPEED * MAP_SCALE
const GRAVITY := Tuning.GRAVITY * MAP_SCALE
const MAX_FALL := Tuning.MAX_FALL * MAP_SCALE
const COYOTE := Tuning.COYOTE_TIME
const BUFFER := Tuning.JUMP_BUFFER
const CHAIN_WINDOW := Tuning.CHAIN_WINDOW
const SPIN_HOP := -Tuning.SPIN_HOP * MAP_SCALE
const SPIN_TIME := Tuning.SPIN_TIME
const SPIN_COOLDOWN := Tuning.SPIN_COOLDOWN
const SPIN_MAX_FALL := Tuning.SPIN_MAX_FALL * MAP_SCALE
const AIR_ROLL_FALL := Tuning.AIR_ROLL_FALL * MAP_SCALE
const AIR_ROLL_PULL := Tuning.AIR_ROLL_PULL * MAP_SCALE
const AIR_ROLL_STEER := Tuning.AIR_ROLL_STEER * MAP_SCALE
const ROLL_ENTRY_SPEED := Tuning.ROLL_ENTRY_SPEED * MAP_SCALE
const SLIDE_ENTRY_SPEED := Tuning.SLIDE_ENTRY_SPEED * MAP_SCALE
const ROLL_SPEED := Tuning.ROLL_SPEED * MAP_SCALE
const ROLL_TIME := Tuning.ROLL_TIME
# steering a roll in 3D: it turns after the stick at a set rate (radians a second), tighter the slower it goes...
const ROLL_TURN := 10.0
const ROLL_TURN_FAST := 6.0  # ...(at the fastest boost)
const ROLL_SCRUB := 0.15     # a turn costs this much of the speed over a plain roll's, a radian
const ROLL_BACK := -0.7      # the stick this far behind it (over 135 degrees): it brakes, then swings right round
const ROLL_AIM := PI / 3     # tapping the roll on (a boost) turns it up to this much at once: it goes where you aim
# the levels' newer moves (Player: continuous rolling, the roll jump, rolling out of a pound, the pound jump)
const ROLL_BOOST := Tuning.ROLL_BOOST * MAP_SCALE
const ROLL_BOOST_MAX := Tuning.ROLL_BOOST_MAX * MAP_SCALE
const ROLL_JUMP := -Tuning.ROLL_JUMP_VELOCITY * MAP_SCALE
const ROLL_JUMP_MAX := Tuning.ROLL_JUMP_MAX * MAP_SCALE
const ROLL_POUND_SPEED := Tuning.ROLL_POUND_SPEED * MAP_SCALE
const POUND_JUMP := -Tuning.POUND_JUMP_VELOCITY * MAP_SCALE
const RECOVER_TIME := Tuning.RECOVER_TIME
const SKID_SPEED := Tuning.SKID_SPEED * MAP_SCALE
const WALL_SLIDE := Tuning.WALL_SLIDE_SPEED * MAP_SCALE
const WALL_JUMP_X := Tuning.WALL_JUMP_X * MAP_SCALE
const WALL_JUMP_Y := -Tuning.WALL_JUMP_Y * MAP_SCALE
const LAND_SPEED := 150.0 * MAP_SCALE       # (Player._landed) a landing this fast is heard...
const HARD_LAND_SPEED := 1300.0 * MAP_SCALE  # ...and this fast is a hard one
const BODY_HEIGHT := 1.0
const CROUCH_HEIGHT := 0.72
const STEP_UP := 0.65
const POUND_WINDUP := Tuning.POUND_WINDUP
const POUND_FALL_SPEED := Tuning.POUND_SPEED * MAP_SCALE
const POUND_IMPACT_TIME := 0.16
const PX := 0.025             # world units per sprite pixel (tools/make_figures.py, ~55 px figure)
const FEET_ROW := 74          # map frames are 84 px tall with the feet on this row
const STACK_HEAD_ROW := FEET_ROW - 28.0
const STACK_VISUAL_DEPTH := 0.075
## The sprite stands upright but the camera looks down steeply, which squashes
## it on screen; stretching it back up keeps the level sprites' proportions.
const STRETCH := 1.5
const SPRITE_PITCH := 38.0     # tools/make_figures.py MAP_PITCH: the angle the map sprites are drawn from
const FEET := 0.5             # capsule half height (origin -> feet)

var slot := 0
var color := 0
var costume := ""  # the costume worn (Costumes id, "" none)
var input := InputFrame.new()
## The highest ledge a step walks up onto: STEP_UP, or swimming at the top, up to STEP_UP over the water's surface
## - so a swimmer paddles straight up and out onto a bank (MapCollide.move). Set each step from the state.
var step_max := STEP_UP
var climb_lag := 0.0  # (presentation: a climb out of the water, the picture easing up after the body)
var climb_grade := 0.0  # how steep the ground it's walking up was (rise over run, a little smoothed): slows it
const UPHILL_SLOW := 0.6  # (a 45 degree climb: under half speed)
## A Twin Berry's copy of that player (MapTwins), null for a real one.
var twin_of: MapPlayer = null
var twin_id := 0
var twin_seen := Vector3.ZERO  # where its player was last tick
var offscreen_t := 0.0         # how long it's been too far from them
var warp_t := 0.0     # beaming off a warp pad (MapThings._tick_warping): held still, nothing hurts
var cheer_t := 0.0    # a crown just found: held up overhead this long (no control, nothing hurts; CrownGet shows it)
const CHEER_TIME := 1.7
var dance := ""     # a dance done by hand (the dance wheel: Player.dance's rules), and how long it has left
var dance_t := 0.0
var praying := false  # kneeling in prayer in a chapel (MapFaith sets it, on every machine)
var pray_yaw := 0.0   # ...turned this way, to the altar
var _pray_t := 0.0
var facing := 1.0
var face_dir := Vector3(0, 0, 1)   # last horizontal movement direction (toward camera = +z)
const DIR_NAMES := ["S", "SSE", "SE", "ESE", "E", "ENE", "NE", "NNE", "N", "NNW", "NW", "WNW", "W", "WSW", "SW", "SSW"]
var mode := Mode.NORMAL
var rig: RigModel  # the live 3D figure, when this machine uses them (use_rig)
var mode_t := 0.0
var jumps_used := 0
var jump_chain := 0
var chain_t := 0.0
var carrier: MapPlayer = null
var carried: MapPlayer = null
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
var _sync_on := false       # its sync glow on the figure (presentation)
var _sync_glow: ShaderMaterial
var _sync_flame: MeshInstance3D   # ...and the fire behind it (SyncFlame)
var climb_from := Vector3.ZERO
var climb_t := 0.0
## On a ladder (MapThings "ladder"): {at, toward, top_y, base_y}; {} when not.
var ladder: Dictionary = {}
var ladder_t := 0.0           # (how far through the climbing animation)
var cam_hide := false         # the camera drawn in to their head, looking up: hidden (presentation only, WorldMap)
const LADDER_SPEED := 2.6     # units a second, up or down
var climb_dur := 0.0
var grab_cd := 0.0
var pickup_cd := 0.0
var landed_head := -1  # riding on someone it came down on (not picked up): since this tick (a bot hops off again)
var grab_t := 0.0
var held_item := -1        # the loose prop held overhead (MapCarry.items index), -1 none
var held_weight := 0.0     # ...how heavy it is (heavier: slower to carry)
var lift_t := 0.0          # bending down to pick one up and lifting it: you stand still
var catch_t := 0.0         # Grab just pressed: a prop thrown at you is caught this long (MapCarry._catch)
static var carry: MapCarry = null  # (presentation) the world's loose props, for the hands on the one you hold
var pet_held: Node3D = null  # (presentation) the sprout in your arms while you hold a pet (MapCarry.pet_pickup; MapFollowers)
var pet_hop := 0.0           # ...how far through its hop up into them (0..1)
var _hold_t := 0.0         # presentation: the carry pose's sway
var throw_t := 0.0
var thrown := false
var coyote_t := 0.0
var buffer_t := 0.0
var cutting := false
var air_roll := false
var spin_t := 0.0
var spin_cd := 0.0
var spin_age := 0.0          # (as Player) how long this spin has gone: a held one keeps going
var spin_hold := false       # (as Player) SPIN held since this spin began
var roll_jump_t := 0.0       # (as Player) a roll jump's leap keeps its speed through the air this long
var pound_land_t := 0.0      # (as Player) just landed a pound: time left to pound-jump or roll out of it
var pound_run := false       # (as Player) RUN pressed afresh during this pound: roll out on landing
var pound_jump_armed := false  # (as Player) Jump pressed during this pound and still held
var bubble := false         # floating in a bubble (MapBubbles): a friend's touch pops you back in
var bubble_t := 0.0
var bubble_idle := 0.0
var bubble_vel := Vector3.ZERO
var dark := false            # the bubble's a dark one: out of lives, at a chapel, till a player of Light gives a life (MapBubbles)
var pop_spring := 0.0  # just popped out of a bubble: springing up (presentation: its pose)
var out := false             # out of lives in a level's 3D part: sitting out till the level's over
var _bubble_ball: MeshInstance3D
var _bubble_warm := 3  # (its first frames: drawn tiny, so its shader's made at the start - not when someone's first bubbled)
var invuln := 0.0            # just hurt (WorldMap.hurt_player): blinking, nothing can hit you
var bonk_t := 0.0            # (as Player) rolled head-on into a wall: dazed (no control, the stunned pose) this long
var stun_on_land := false    # (as Player) thrown off a bonked stack: dazed too once you land
var bot_owners := 0          # (as Player) a bot: who manages and signals it (0: public)
var bot_skill := 5
var bot_traits := BotBrain.DEFAULT_TRAITS
var bot_warp := BotBrain.WARP_DEFAULT
var bot_learn := ""  # (BotLearn)
var bot_follow: int:
	get: return BotBrain.follow_of(bot_traits)          # a bot: who it goes with (BotMind.AUTO, NEAREST, NOBODY, or PICK + a slot)
var bot_mind: RefCounted = null  # a bot: what it has in mind (BotMind; only on the machine that thinks for it)
var bot_order := ""
var bot_order_t := 0.0
var bot_from := -1
var bot_for := -1            # ...and who told it last (who its coins are for: the same on every machine)
var bot_plan := ""
var bot_help := 0.0
var bot_wait := 0.0
var bot_stuck := 0.0          # (a bot that's been trying to get somewhere and not moving: it warps along after a while)
var bot_high := false
var bot_aim := Vector3.ZERO  # which way to throw
var bot_jump := 0            # ticks left holding Jump (a boss fight: MapBossBot)
var bot_ride := false        # ...hopped off the Sky Dragon's back to pound it
var signal_kind := ""        # the signal bubble over this player's head (presentation)
var signal_t := 0.0
var signal_sprite: Sprite3D
var powers: Array[String] = []
var pet_perk := ""  # the buddy's (PetGrowth.give_perk), as Player's
var pet_pull := 0
var pet_swim := 0
var pet_sniff := 0
var pet_lucky := 0
var pet_wise := 0
var pet_brave := 0
var luck_n := 0    # coins since its Lucky Charm's last extra one (PetGrowth.lucky)
var skills := {}   # the buddy's other skills: {which: its rank} (PetGrowth.SKILLS)
var skill_n: Array[int] = [0, 0, 0, 0]  # their counts (PetGrowth.Count)
var guard_t := 0.0  # till its Guardian Bubble's back (s)
## Riding a mount (MapMounts; as Player.mount): its kind, "" on foot.
var mount := ""
var flutter_t := 0.0            # the lizard's flutter / the saucer's hover used up this jump
var _mount_model: BossModel     # presentation: the mount under the rider (its model, or...
var _mount_sprite: AnimatedSprite3D  # ...its billboard)
var _mount_shown := ""
var _sprinting := false         # presentation: the mount's sprint call and dust
var _trail_t := 0.0
static var sea_y := -0.35       # the sea's surface (WorldMap sets it): a turtle swims on it
const MOUNT_SIT := 0.55         # a rider sits this high over the mount's feet (MapMounts.BACK)
var roll_dir := Vector3.ZERO
var hard_land := false
var last_safe := Vector3.ZERO
var splashed := false        # fell in the water and hasn't stood on anything since (WorldMap._splash)
var was_on_floor := true
var fall_speed := 0.0
var land_t := 0.0
var bounce_t := 0.0
var wall_normal := Vector3.ZERO  # sliding down a wall: which way it faces (away from it); zero when not
var wall_away := Vector3.ZERO    # the last wall touched: a wall jump kicks this way
var wall_t := 0.0                # time left to still kick off it after letting go
var wall_lock := 0.0             # just kicked off a wall: no steering back toward it yet
var kicked_away := Vector3.ZERO  # the last wall kicked off (zero once you land): not that one again
var beam_k := 0.0
## Diving into a stump (WorldMap._tick_dive moves them and sets these; the picture and MapFollowers read them).
var diving := false
var dive_pose := ""           # the figure's pose (its anim), with dive_f how far through it (0..1)
var dive_f := 0.0
var dive_grip: Array = []     # hands on the rim (world points), or none
var dive_k := Vector2.ONE     # squash and stretch
var dive_spin := 0.0          # turned this far round, going down the tube
var dive_face_cam := false    # arms up, to the camera
var dive_centre := Vector3.ZERO
var dive_r := 0.66
var dive_pets_t := -1.0       # gone in: this long ago (the pets hop in after them)
var dive_gone := false        # all of them inside the stump (or not yet out of it): not drawn at all
var popping := false          # being shot out of a stump on arrival (WorldMap._tick_pop)
var pop_land := Vector3.ZERO  # where they come down (their pets fly out to them there)
var pop_pets_t := -1.0        # shot out this long ago: their pets come flying out after them (MapFollowers)
## A figure's full height over its feet at squash 1 (the 3D figure stretched STRETCH, its hat on top): what must be
## under a stump's rim before none of it shows.
const DIVE_HEIGHT := 1.9
var portal_k := 0.0           # presentation: drawn into (or spun out of) a portal's middle, 0..1 (WorldMap)
var portal_at := Vector3.ZERO
var _in_portal := false
var pound := Pound.NONE
var pound_t := 0.0
var pound_impact_t := 0.0
var jump_t := -1.0            # time since a ground jump (an early release can't cut it before JUMP_MIN_HOLD)
var wish := Vector3.ZERO      # this tick's wanted direction (the skid animation reads it)
var _squash := Vector2.ONE    # presentation: squash on landing, stretch on take-off (as Player._juice)
var _seen_land := 0.0
var _dust_t := 0.0
var _seen_vy := 0.0
var _seen_air_roll := false
var _seen_wall := false
var _wall_fx_n := 0

var sprite: AnimatedSprite3D
var hat_sprite: Sprite3D
var hat := -1
var shadow: MeshInstance3D
var tag: Label3D
var stack_names: Array[Dictionary] = []  # a stack's names, each in its colour: {text, color, outline, outline_size} (MapTags)
var stack_name_signature := ""
var _solo_name := ""  # (the name tag as last written on their own, its colour, and the signature that gives)
var _solo_tint := Color.BLACK
var _solo_sign := ""
var stack_name_anchor_y := 1.8
var ray: RayCast3D
var _stack_shift := Vector3.ZERO  # a rider's picture moved onto its carrier's leaned, lowered head (_ride_carrier)
var _sink := 0.0  # how far the picture sits below the body: down onto the ground under it (a slope; presentation only)
var _lean_up := Vector3.UP  # the 3D figure's up, leaning with the slope it stands on (presentation only: lean_toward)
var shape: CollisionShape3D
var box_world: Object = null   # a 3D arena's MapBlocks: moves this body by plain box sums (no physics contacts)
var box_hits := 0              # (box_world) what the last move met: 1 floor, 2 wall, 4 ceiling
var box_wall := Vector3.ZERO   # (box_world) the wall's normal
var _team_shown := 0           # teams on: the team glow and bar shown (as on a level's player; 0: none)
var tag_bar := Color(0, 0, 0, 0)  # the team's colour under the name tag (MapTags draws it; clear: none)
var _team_ring: MeshInstance3D # a soft glow on the ground under them
var _team_glow: ShaderMaterial # a team-coloured hull round the 3D figure

static var _shadow_mat: StandardMaterial3D


## On the floor, against a wall, under a ceiling, the wall's normal: from the physics, or in a 3D arena
## from MapBlocks' box sums (the browser build and the download round physics contacts apart: a desync).
func grounded() -> bool:
	return box_hits & 1 != 0 if box_world != null else is_on_floor()


func walled() -> bool:
	return box_hits & 2 != 0 if box_world != null else is_on_wall()


func ceiled() -> bool:
	return box_hits & 4 != 0 if box_world != null else is_on_ceiling()


func wall_n() -> Vector3:
	return box_wall if box_world != null else get_wall_normal()


## Its own up: straight up, or on a steep face of an island's hills the way that face looks (MapCollide._cling turns
## it). Walking, jumping, gravity, throws and the stack on its head all go by it: `velocity`, `face_dir` and `wish`
## are as if this were straight up, and turned() makes them the world's. Part of the simulation (sqrt and plain sums
## only: the same on every machine).
var ground_up := Vector3.UP


## The turn that takes straight up to `u` (a unit vector) by the shortest way.
static func frame_of(u: Vector3) -> Basis:
	if u == Vector3.UP:
		return Basis.IDENTITY
	var k := 1.0 / maxf(1.0 + u.y, 0.05)
	return Basis(Vector3(1.0 - u.x * u.x * k, -u.x, -u.x * u.z * k), u, Vector3(-u.x * u.z * k, -u.z, 1.0 - u.z * u.z * k))


## A way by its own up, as the world's; and back.
func turned(v: Vector3) -> Vector3:
	return v if ground_up == Vector3.UP else frame_of(ground_up) * v


func unturned(v: Vector3) -> Vector3:
	return v if ground_up == Vector3.UP else frame_of(ground_up).transposed() * v


func feet_at() -> Vector3:
	return global_position - ground_up * FEET


## Its up turned to `u`, about its feet (at `feet`).
func set_up(u: Vector3, feet: Vector3) -> void:
	if u != ground_up:
		ground_up = u
		basis = frame_of(u)
	global_position = feet + u * FEET


## Straight up again, its speed in the world as it was (into water, a bubble, onto a ladder).
func stand_up() -> void:
	if ground_up == Vector3.UP:
		return
	velocity = turned(velocity)
	set_up(Vector3.UP, feet_at())


func _init() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = BODY_HEIGHT
	shape.shape = cap
	add_child(shape)
	sprite = AnimatedSprite3D.new()
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = PX
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.scale = Vector3(1.0, STRETCH, 1.0)
	sprite.position = Vector3(0, -FEET + (FEET_ROW - 42.0) * PX * STRETCH, 0)
	add_child(sprite)
	hat_sprite = Sprite3D.new()
	hat_sprite.centered = true
	hat_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	hat_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hat_sprite.pixel_size = PX
	hat_sprite.shaded = false
	hat_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	hat_sprite.position.z = 0.01
	# (the ground occluder sits just under the sea's surface: a swimmer's small billboard and hat were
	# occlusion-culled from above. Presentation only.)
	sprite.ignore_occlusion_culling = true
	hat_sprite.ignore_occlusion_culling = true
	sprite.add_child(hat_sprite)
	hat_sprite.visible = false
	shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.orientation = PlaneMesh.FACE_Y
	shadow.mesh = q
	shadow.material_override = _shadow_material()
	shadow.top_level = true
	add_child(shadow)
	tag = Label3D.new()
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.fixed_size = true
	tag.pixel_size = 0.0008
	tag.font_size = 20
	tag.outline_size = 9
	tag.position = Vector3(0, 1.8, 0)
	add_child(tag)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, -30, 0)
	ray.collision_mask = 1
	add_child(ray)


func setup(p_slot: int, p_color: int) -> void:
	if _looks == null:
		_looks = PowerLooks.Looks3D.new(self)
		add_child(_looks)
	slot = p_slot
	color = p_color
	costume = Session.costume_of(slot)
	var rigged := Styles.models("players")
	if rigged:  # (the 3D figure: the billboard's sheet and look never load - SpriteLibrary.map_frames_light)
		sprite.sprite_frames = SpriteLibrary.map_frames_light()
	else:
		sprite.sprite_frames = SpriteLibrary.map_frames()
		sprite.material_override = SpriteLibrary.material_3d(color, costume)
	use_rig(rigged)
	sprite.play(&"idle_S")
	set_hat(Session.hat_of(slot))
	set_trail(Session.trail_of(slot))
	tag.text = (Session.CROWN_MARK if Session.is_host_slot(slot) else "") + Session.tag_of(slot)
	tag.modulate = UiKit.readable(Session.look_color(color))
	tag.outline_modulate = Color.BLACK


## The live 3D figure (RigModel) instead of the billboard: it hangs off the
## sprite (so it squashes, stacks and bobs with it) while the sprite, no longer
## drawn, keeps picking the animation and frame.
var _looks: Node3D  # presentation: the power-ups you carry, held or worn (PowerLooks.Looks3D)


const RIG_AT := Vector3(0, -(FEET_ROW - 42.0) * PX, 0)  # feet on the sprite's feet row
var draw_shift := Vector3.ZERO  # from where the game has them to where they're drawn, between two ticks (presentation)


func use_rig(on: bool) -> void:
	if on == (rig != null):
		return
	if on:
		rig = RigModel.new(RigModel.Context.MAP, PX)
		# The sprites are drawn from 38 degrees up (foreshortened) and stretched STRETCH to make up for it;
		# a real 3D figure isn't foreshortened, so it only takes the part of the stretch that matches them.
		rig.scale = Vector3(PX, PX * DetMath.cos(deg_to_rad(SPRITE_PITCH)), PX)
		rig.position = RIG_AT
		rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # (draw_shift)
		rig.set_look(color)
		sprite.add_child(rig)
		rig.set_costume(costume)
		sprite.layers = 0
		_swap_frames(SpriteLibrary.map_frames_light())
		sprite.material_override = null
		_team_shown = -1  # (a new figure: its team glow goes on again)
	else:
		rig.queue_free()
		rig = null
		sprite.layers = 1
		_swap_frames(SpriteLibrary.map_frames())
		sprite.material_override = SpriteLibrary.material_3d(color, costume)


## The sprite's frames swapped (the billboard's real ones, or the blank ones under a 3D figure), mid-animation.
func _swap_frames(sf: SpriteFrames) -> void:
	if sprite.sprite_frames == sf:
		return
	var anim := sprite.animation
	var frame := sprite.frame
	var progress := sprite.frame_progress
	var playing := sprite.is_playing()
	sprite.sprite_frames = sf
	if sf.has_animation(anim):
		sprite.animation = anim
		sprite.set_frame_and_progress(frame, progress)
	if playing:
		sprite.play()


## A new look (the inventory): the figure, the billboard and the name tag.
func set_color(c: int) -> void:
	color = c
	if rig == null:
		sprite.material_override = SpriteLibrary.material_3d(color, costume)
	tag.modulate = UiKit.readable(Session.look_color(color))
	if rig != null:
		rig.set_look(color)


## The bot signal bubble over someone's head, as in the levels (PassHints).
func _show_signal() -> void:
	if signal_t <= 0.0:
		if signal_sprite != null:
			signal_sprite.visible = false
		return
	if signal_sprite == null:
		signal_sprite = Sprite3D.new()
		signal_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		signal_sprite.no_depth_test = true
		signal_sprite.shaded = false
		signal_sprite.position = Vector3(0.0, 2.5, 0.0)
		add_child(signal_sprite)
	var says := BotPal.SAYS.find(signal_kind)
	signal_sprite.frame = 0
	signal_sprite.hframes = BotPal.SAYS.size() if says >= 0 else 1
	signal_sprite.frame = maxi(says, 0)
	signal_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	signal_sprite.pixel_size = 1.45 / PassHints.SAYS_CELL * maxf(BotPal.says_size(signal_t), 0.01) if says >= 0 else 1.3 / PassHints.SAYS_CELL
	signal_sprite.texture = PassHints.says_sheet() if says >= 0 else PassHints.signal_texture(signal_kind)
	signal_sprite.modulate = Color.WHITE
	signal_sprite.visible = true


## Holding GRAB with free hands and nothing to pick up: the raised-hands bubble over their head ("throw it to
## me!"), as PassHints draws it in the levels - here a smooth picture (tools/make_grab_hands.py), the bubble in
## their colour. Presentation only.
var hands_sprite: Sprite3D
var _hands_top: Sprite3D  # (the white hands, over the bubble)
var _hands_t := 0.0
var greeting := false     # (holding Grab at a pet in the Pet Sanctuary: not asking to be thrown anybody)


func hands_up() -> bool:
	return input != null and input.is_held(InputFrame.GRAB) and carried == null and carrier == null and mount == "" \
		and pound == Pound.NONE and held_item < 0 and lift_t <= 0.0 and signal_t <= 0.0 \
		and dive_pose == "" and not out and not greeting


func _show_hands(delta: float) -> void:
	if not hands_up():
		if hands_sprite != null:
			hands_sprite.visible = false
			_hands_top.visible = false
		return
	if hands_sprite == null:
		hands_sprite = Sprite3D.new()
		hands_sprite.name = "HandsUp"
		hands_sprite.texture = load("res://assets/gen/grab_disc.png")
		var top := Sprite3D.new()
		top.name = "Hands"
		top.texture = load("res://assets/gen/grab_hands.png")
		for s: Sprite3D in [hands_sprite, top]:
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.no_depth_test = true
			s.shaded = false
			s.double_sided = true
			s.pixel_size = 0.0082
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hands_sprite.render_priority = 10
		top.render_priority = 11
		add_child(hands_sprite)
		add_child(top)  # (beside the bubble, not in it: a child would take on the bubble's colour)
		_hands_top = top
	_hands_t += delta
	hands_sprite.modulate = Session.look_color(color).lightened(0.12)
	hands_sprite.position = Vector3(0.0, 2.5 + sin(_hands_t * 9.0 + slot) * 0.1, 0.0)
	hands_sprite.visible = true
	_hands_top.position = hands_sprite.position
	_hands_top.visible = true


## A costume (Costumes; "" none) on the billboard: presentation only, as in the levels.
func set_costume(id: String) -> void:
	costume = id
	if rig == null:
		sprite.material_override = SpriteLibrary.material_3d(color, costume)
	if rig != null:
		rig.set_costume(id)


## A shop trail ("" none): presentation only, as in the levels.
func set_trail(kind: String) -> void:
	var old := get_node_or_null(^"Trail") as MapTrail
	if old != null and old.kind == kind:
		return
	if old != null:
		remove_child(old)  # (so the new one gets the name)
		old.queue_free()
	if kind != "":
		add_child(MapTrail.new(kind, color))


func set_hat(index: int) -> void:
	hat = index
	hat_sprite.texture = Hats.texture(index)
	hat_sprite.visible = index >= 0


## Jetpack (as Player._jetpack): with your jumps spent, hold Jump in the air to fly up while the fuel lasts.
func _jetpack(dt: float, f: InputFrame, on_floor: bool) -> void:
	jet_on = false
	if not powers.has("jetpack") or on_floor:
		return
	if f.is_held(InputFrame.JUMP) and jumps_used >= max_jumps() and jet_fuel > 0.0 and jump_t < 0.0 \
			and velocity.y < -Tuning.JET_MAX_RISE * MAP_SCALE and pound == Pound.NONE and not air_roll \
			and wall_normal == Vector3.ZERO and carried == null and not in_water and dash_t <= 0.0:
		jet_on = true
		jet_fuel = maxf(jet_fuel - dt, 0.0)
		velocity.y = minf(velocity.y + Tuning.JET_THRUST * MAP_SCALE * dt, -Tuning.JET_MAX_RISE * MAP_SCALE)


## The water's pull this step (Player._swim_physics, in map units: y is up here).
func _swim_physics(dt: float, surface: float, f: InputFrame) -> void:
	var depth := surface - (global_position.y + CHEST)
	var diving := f.is_held(InputFrame.CROUCH) or f.is_held(InputFrame.POUND)
	var rising := f.is_held(InputFrame.JUMP) and not surfaced
	surfaced = depth < SWIM_BAND and not diving
	var want := Tuning.SWIM_RISE * MAP_SCALE
	if surfaced:
		want = (depth - SWIM_FLOAT) * Tuning.SWIM_FLOAT_SPRING
	elif diving:
		want = -Tuning.SWIM_DIVE_SPEED * MAP_SCALE
	elif rising:
		want = Tuning.SWIM_UP_SPEED * MAP_SCALE
	if velocity.y < want and velocity.y < -Tuning.SWIM_MAX_FALL * MAP_SCALE:  # in fast from above: braked
		velocity.y = move_toward(velocity.y, want, Tuning.SWIM_BRAKE * MAP_SCALE * dt)
	else:
		velocity.y = move_toward(velocity.y, want, Tuning.SWIM_ACCEL * MAP_SCALE * dt)
	jumps_used = 0
	jump_chain = 0


## Jump in water: at the top a leap out (as high as you hold it, then your air jumps as usual), under it a
## stroke up (down, holding Crouch).
func _swim_stroke(f: InputFrame) -> void:
	buffer_t = 0.0
	coyote_t = 0.0
	if surfaced:
		velocity.y = -Tuning.SWIM_LEAP * MAP_SCALE * jump_mult() * MapStacking.power_factor(self)
		jumps_used = 1
		jump_t = 0.0
		cutting = true
		Vfx.sound(&"jump", global_position, color, 1.0, facing)
	else:
		var down := f.is_held(InputFrame.CROUCH) or f.is_held(InputFrame.POUND)
		velocity.y = absf(Tuning.SWIM_STROKE) * MAP_SCALE * (-1.0 if down else 1.0)
		jump_t = -1.0
		Vfx.sound(&"flutter", global_position, color, 0.8, facing)


## The movement power-ups, as in a level (Player.speed_mult / grav_mult / jump_mult / max_jumps / gliding).
const GLIDE_FALL := Tuning.GLIDE_FALL * MAP_SCALE


## The world map's MapWeapons.fire (func(p) -> bool: true if a power-up fired, so no spin).
static var weapon_hook := Callable()
static var faith_speed := 1.0  # the Shoes of Peace (MapFaith): the whole team's, from the host's progress
## The world map's water: func(at: Vector3) -> float, a Pool's surface there (world y), or -INF.
static var water_hook := Callable()
## How grippy the ground under a position is (WorldMap sets it: Ice ground slides, as ice does in a level).
static var grip_hook := Callable()
## Whether a spot is safe to come back to (WorldMap: not molten lava, not a crumble slab).
static var safe_hook := Callable()
const ICE_GRIP := 0.12  # (Level.friction_at's)

## Swimming in a Pool, as in a level's water (Player._swim_physics, the same numbers in map units): at the
## top you float, head out, and paddle along; hold Crouch (or the pound button) to dive and Jump to swim up;
## let go underwater and you hover there. Jump at the top leaps out.
var in_water := false
var surfaced := false
## The rest of the power-ups, as Player's: Spurs (Run in mid-air dashes, once a jump), the Jetpack (jumps
## spent, hold Jump to fly up while the fuel lasts), Climbing Claws (hold on to any wall and climb).
var dashed := false
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var jet_fuel := Tuning.JET_FUEL
var jet_on := false
const CHEST := 0.15                  # (your chest, above your middle: what's under the water)
const SWIM_BAND := Tuning.SWIM_SURFACE_BAND * MAP_SCALE
const SWIM_FLOAT := Tuning.SWIM_FLOAT * MAP_SCALE


## Who it counts for: itself, or a copy's player.
func who() -> MapPlayer:
	return twin_of if twin_of != null else self


## This body's own number: the slot, or a copy's past them.
func body_key() -> int:
	return slot if twin_of == null else 1000 + twin_id


func has_power(kind: String) -> bool:
	return powers.has(kind)


## Star power (as Player.star_t): STAR_TIME of being unbeatable - faster, and enemies you touch are knocked out -
## from when a star turns up in your power-ups (WorldMap._tick_star); spent after that, out here.
var star_t := 0.0
var star_seen := false


func give_star() -> void:
	star_t = Tuning.STAR_TIME * PetGrowth.more(skills, "glow")
	star_seen = true


func has_star() -> bool:
	return star_t > 0.0


## How long a roll goes on by itself (as Player).
func roll_time() -> float:
	return ROLL_TIME * PetGrowth.more(skills, "roll")


func speed_mult() -> float:
	var m := (Tuning.SPEED_MULT if powers.has("speed") or has_star() else 1.0) * faith_speed
	if not in_water:
		m *= PetGrowth.more(skills, "zoom")
	match mount:
		"yak": m *= Tuning.YAK_SPEED
		"horse": m *= Tuning.HORSE_SPEED
	if Session.twist == "speedy":
		m *= Remix.SPEEDY
	return m * StackSync.speed_power(self)  # (the bottom of a stack: faster with every rider, more so in sync)


## Which way this player wants to go, on the ground (StackSync compares a rider's with its bottom's).
func sync_dir() -> Vector2:
	var w := Vector2(wish.x, wish.z)
	return w.normalized() if w.length() > 0.3 else Vector2.ZERO


## Rolling along the ground, and landed (StackSync: riders roll with the bottom of their stack).
func sync_rolling() -> bool:
	return mode == Mode.ROLL


func sync_landed() -> bool:
	return grounded()


## A press in sync on this stack (its bottom): the move it made, stronger at once (as Player). The sim's.
func sync_kick(action: int) -> void:
	if action == InputFrame.JUMP and velocity.y > 0.0:
		velocity.y *= 1.0 + StackSync.KICK
	elif action == InputFrame.CROUCH and mode == Mode.ROLL:
		velocity.x *= 1.0 + StackSync.KICK
		velocity.z *= 1.0 + StackSync.KICK
	else:
		return
	Vfx.spawn("sparkle", global_position, color)


func grav_mult() -> float:
	return (PetGrowth.less(skills, "feather") if velocity.y < 0.0 and not thrown else 1.0) * (Tuning.MOON_GRAVITY if powers.has("moon_boots") else 1.0) * (Remix.MOON_GRAV if Session.twist == "moon" else 1.0)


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
	return n + (Tuning.PARROT_FLAPS if powers.has("parrot") else 0) \
		+ (1 if powers.has("triple_jump") else 0) + (1 if powers.has("wings") else 0)


## (as Player) Free to climb on a mount: on foot, not carried or carrying, not pounding or rolling.
func can_mount() -> bool:
	return mount == "" and carrier == null and carried == null and pound == Pound.NONE and mode == Mode.NORMAL \
		and beam_k < 0.5


func mount_on(kind: String) -> void:
	mount = kind
	flutter_t = 0.0
	jumps_used = 0
	jump_t = -1.0
	spin_t = 0.0
	air_roll = false
	jump_chain = 0
	chain_t = 0.0


## Off the mount (MapMounts.dismount): a hop back off it.
func dismount_mount(hop: bool) -> void:
	mount = ""
	flutter_t = 0.0
	_sprinting = false
	if hop:
		velocity.y = -Tuning.MOUNT_HOP * MAP_SCALE  # (MOUNT_HOP is a level's: up is negative there)
		var back := -face_dir * Tuning.MOUNT_HOP_BACK * MAP_SCALE
		velocity.x = back.x
		velocity.z = back.z
		jumps_used = 1
		jump_t = -1.0
		coyote_t = 0.0
		Vfx.sound(&"dismount", global_position, color, 1.0, facing)


## (as Player.rams) The yak and the horse at a sprint run enemies down.
func rams() -> bool:
	return (mount == "yak" or mount == "horse") and Vector2(velocity.x, velocity.z).length() > Tuning.RAM_SPEED * MAP_SCALE


## (as Player._mount_air) Hold jump in the air: the lizard flutters, the bat glides, the saucer hovers.
func _mount_air(dt: float, on_floor: bool) -> void:
	if on_floor or pound != Pound.NONE or not input.is_held(InputFrame.JUMP):
		return
	if mount == "lizard" and velocity.y < 60.0 * MAP_SCALE and flutter_t < Tuning.FLUTTER_TIME:
		flutter_t += dt
		velocity.y = lerpf(velocity.y, -Tuning.FLUTTER_RISE * MAP_SCALE, 0.2)
	elif mount == "bat" and velocity.y < -Tuning.BAT_GLIDE * MAP_SCALE:
		velocity.y = -Tuning.BAT_GLIDE * MAP_SCALE
	elif mount == "saucer" and velocity.y < 60.0 * MAP_SCALE and flutter_t < Tuning.SAUCER_HOVER:
		flutter_t += dt
		velocity.y = move_toward(velocity.y, 0.0, Tuning.SAUCER_BRAKE * MAP_SCALE * dt)


## (as Player._swim) The turtle swims: water (the sea, a pool) holds it up, its feet a little under the
## surface, and you jump off the water like off the ground. True while it's floating.
func _turtle_float(surface: float) -> bool:
	if mount != "turtle":
		return false
	var top := surface if surface > -INF else sea_y
	var depth := top - (global_position.y - FEET)
	if depth < -0.05:
		return false
	if velocity.y < -Tuning.TURTLE_DIVE * MAP_SCALE:  # (rising faster: jumping out)
		velocity.y = lerpf(velocity.y, (depth - Tuning.TURTLE_SINK * MAP_SCALE) * Tuning.TURTLE_SPRING, 0.25)
	coyote_t = COYOTE * PetGrowth.more(skills, "cloud")
	jumps_used = 0
	flutter_t = 0.0
	return true


func gliding() -> bool:
	return powers.has("wings") and velocity.y < 0.0 and input != null and input.is_held(InputFrame.JUMP) \
		and pound == Pound.NONE and not air_roll and carrier == null and not grounded() and not in_water and mount == ""


func set_powers(items: Array) -> bool:
	var next: Array[String] = []
	for item in items:
		var kind := str(item)
		if kind == "":
			continue
		if kind in Player.WEAPONS:
			next.assign(next.filter(func(existing: String) -> bool:
				return not existing in Player.WEAPONS))
		next.erase(kind)
		next.append(kind)
	while next.size() > 3:
		next.pop_front()
	if powers == next:
		return false
	powers.assign(next)
	return true


static func _shadow_material() -> StandardMaterial3D:
	if _shadow_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.55))
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_texture = ImageTexture.create_from_image(img)
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shadow_mat


## The levels ease speeds by a lerp factor per 60 Hz tick (Tuning.GROUND_ACCEL...):
## the same easing over a step of `dt`.
static func ease_by(factor: float, dt: float) -> float:
	return 1.0 - DetMath.pow(1.0 - factor, dt * 60.0)


## One step. `dir` is the camera-relative wish direction on the ground plane.
func step(dt: float, dir: Vector3, frozen := false) -> void:
	bonk_t = maxf(bonk_t - dt, 0.0)
	invuln = maxf(invuln - dt, 0.0)
	cheer_t = maxf(cheer_t - dt, 0.0)
	warp_t = maxf(warp_t - dt, 0.0)
	if warp_t > 0.0:
		invuln = maxf(invuln, 0.1)
	if bonk_t > 0.0 or cheer_t > 0.0 or warp_t > 0.0:
		frozen = true  # reeling from a bonk, or holding up a crown just found: no control for a moment
		dir = Vector3.ZERO
	if cheer_t > 0.0:
		invuln = maxf(invuln, cheer_t)
	var f := input
	if dance != "":
		dance_t -= dt
		if dance_t <= 0.0 or not grounded() or bubble or out or carrier != null or mount != "" or f.pressed & Player.DANCE_STOP != 0:
			dance = ""
		else:  # (dancing along: a walk anywhere, nothing more - Player.DANCE_KEEP)
			f.held &= Player.DANCE_KEEP
	grab_cd = maxf(grab_cd - dt, 0.0)
	pickup_cd = maxf(pickup_cd - dt, 0.0)
	grab_t = maxf(grab_t - dt, 0.0)
	lift_t = maxf(lift_t - dt, 0.0)
	catch_t = maxf(catch_t - dt, 0.0)
	throw_t = maxf(throw_t - dt, 0.0)
	if carrier != null:
		wish = dir if not frozen else Vector3.ZERO
		if stack_drive:
			return  # (the stack does it)
		if busy_t > 0:
			return  # (just picked up, or seeing something through: no leaping off)
		# (a jump or spin waits a moment: pressed with the bottom's, it's in sync and they stay on - StackSync)
		var go_jump := StackSync.rider_goes(self, 0, not frozen and f.just(InputFrame.JUMP))
		var go_spin := StackSync.rider_goes(self, 2, not frozen and f.just(InputFrame.SPIN))
		if go_jump:
			MapStacking.dismount(self, dir)
		elif go_spin:
			MapStacking.dismount(self, dir, true)
		return
	if not ladder.is_empty():
		stand_up()
		_ladder_step(dt, dir if not frozen else Vector3.ZERO, frozen)
		return
	if ground_up != Vector3.UP and water_hook.is_valid() and global_position.y + CHEST < float(water_hook.call(global_position)):
		stand_up()  # (in the water: afloat, straight up)
	var on_floor := grounded()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	wish = dir if not frozen else Vector3.ZERO
	dash_t = maxf(dash_t - dt, 0.0)
	if on_floor:
		dashed = false
		jet_fuel = Tuning.JET_FUEL
	var surface: float = float(water_hook.call(global_position)) if water_hook.is_valid() else -INF
	in_water = global_position.y + CHEST < surface and mount != "turtle"  # (a turtle floats on it)
	var floating := _turtle_float(surface)
	if on_floor or floating:
		flutter_t = 0.0
	if in_water:
		air_roll = false
		if pound != Pound.NONE:
			pound = Pound.NONE
			pound_t = 0.0
	if jump_t >= 0.0:
		jump_t += dt
	coyote_t = maxf(coyote_t - dt, 0.0)
	guard_t = maxf(guard_t - dt, 0.0)
	buffer_t = maxf(buffer_t - dt, 0.0)
	land_t = maxf(land_t - dt, 0.0)
	bounce_t = maxf(bounce_t - dt, 0.0)
	pound_impact_t = maxf(pound_impact_t - dt, 0.0)
	# Holding SPIN keeps a spin going (and floating down) until you let go (as Player).
	if not f.is_held(InputFrame.SPIN):
		spin_hold = false
	if spin_t > 0.0 and spin_hold and pound == Pound.NONE and not air_roll and not frozen:
		spin_t = maxf(spin_t, SPIN_TIME - World.SPIN_HIT_TIME * 0.5)
		spin_cd = maxf(spin_cd, Tuning.SPIN_HOLD_COOLDOWN + spin_t)
		var turns := int(spin_age / 0.45)
		spin_age += dt
		if int(spin_age / 0.45) != turns:
			Sfx.play(&"spin", global_position, 1.0 + 0.04 * float(turns % 3), false)
	elif spin_t > 0.0:
		spin_age += dt
	else:
		spin_age = 0.0
	spin_t = maxf(spin_t - dt, 0.0)
	spin_cd = maxf(spin_cd - dt, 0.0)
	roll_jump_t = maxf(roll_jump_t - dt, 0.0)
	pound_land_t = maxf(pound_land_t - dt, 0.0)
	# (as Player) Jump pressed during a pound and held: the landing pound-jumps; RUN only
	# rolls you out of it if pressed again after the pound began, never a held sprint.
	if pound != Pound.NONE:
		if f.just(InputFrame.JUMP):
			pound_jump_armed = true
		elif not f.is_held(InputFrame.JUMP):
			pound_jump_armed = false
	if pound != Pound.NONE or pound_land_t > 0.0:
		if f.just(InputFrame.RUN):
			pound_run = true
		elif not f.is_held(InputFrame.RUN):
			pound_run = false
	else:
		pound_run = false
	wall_t = maxf(wall_t - dt, 0.0)
	wall_lock = maxf(wall_lock - dt, 0.0)
	if chain_t > 0.0:
		chain_t = maxf(chain_t - dt, 0.0)
		if chain_t == 0.0:
			jump_chain = 0
	if not frozen and not in_water and pound == Pound.NONE and f.just(InputFrame.CROUCH) and not f.just(InputFrame.POUND) and not on_floor:
		_start_air_roll()  # (a press that's also the pound button, like a Wii Remote's B, is the pound)
	if not frozen and not in_water and pound == Pound.NONE and f.just(InputFrame.POUND) and not on_floor:
		_start_pound()

	if on_floor and pound == Pound.NONE:
		coyote_t = COYOTE * PetGrowth.more(skills, "cloud")
	if not frozen and f.just(InputFrame.JUMP):
		if air_roll:
			_air_dodge(dir)
		else:
			buffer_t = BUFFER
	if not frozen and f.just(InputFrame.SPIN) and spin_cd <= 0.0 and pound == Pound.NONE:
		if not (weapon_hook.is_valid() and bool(weapon_hook.call(self))):  # a spin-button power-up fires instead (MapWeapons)
			_start_spin(on_floor)
	var kick := false  # (breaking into a sprint on the ground: a kick of speed, a puff of dust with the cue)
	if not frozen and f.just(InputFrame.RUN):
		if not _is_bot():
			Sfx.play(&"sprint_on", global_position, 1.0, false)  # (the sprint key: a little cue)
		if on_floor and dir.length() > 0.2 and mode == Mode.NORMAL and pound == Pound.NONE and not in_water and mount == "":
			kick = true
			Vfx.spawn("dust_run", feet_at() - turned(Vector3(dir.x, 0, dir.z).normalized()) * 0.35, -1, {"scale": 1.25})
	if not frozen and powers.has("spurs") and not on_floor and not dashed and f.just(InputFrame.RUN) and pound == Pound.NONE \
			and not air_roll and not in_water and carrier == null and carried == null and mode == Mode.NORMAL:
		dashed = true
		dash_t = Tuning.SPURS_TIME
		dash_dir = Vector3(face_dir.x, 0.0, face_dir.z).normalized() if face_dir.length() > 0.1 else Vector3.RIGHT
		jump_chain = 0
		Vfx.sound(&"dismount", global_position, color, 1.4, facing)
	_update_mode(dt, dir, horizontal, on_floor, frozen)
	var speed := (RUN * SPRINT_3D if f.is_held(InputFrame.RUN) else WALK) * speed_mult() * (Tuning.SWIM_SPEED if in_water else 1.0)
	if in_water and pet_swim > 0:
		speed *= PetGrowth.swim_mult(pet_swim)
	if held_item >= 0:  # (a prop overhead: slower the heavier it is; stood still while lifting it)
		speed *= 0.0 if lift_t > 0.0 else 1.0 / (1.0 + 0.22 * held_weight)
	if mount != "":  # a mount walks at its own pace and sprints with RUN (as Player)
		speed *= Tuning.MOUNT_SPRINT if f.is_held(InputFrame.RUN) else Tuning.MOUNT_WALK
	if on_floor and not in_water:  # (uphill is hard going: the steeper, the slower - no zipping up a hillside)
		speed /= 1.0 + UPHILL_SLOW * climb_grade
	var target := dir * speed if not frozen and pound == Pound.NONE and not air_roll else Vector3.ZERO
	if kick:  # (most of the way to a sprint at once, the way you're heading: it feels like a launch, not a wind-up)
		var flat := Vector3(dir.x, 0.0, dir.z).normalized()
		horizontal = flat * maxf(horizontal.length(), speed * SPRINT_KICK)
	var hv := horizontal
	if (thrown or wall_lock > 0.0) and not air_roll:  # (a wall jump's kick carries you clear first)
		hv = horizontal
	elif air_roll:  # momentum kept; the stick only nudges
		hv = hv.move_toward(dir.normalized() * hv.length(), AIR_ROLL_STEER * dt) if dir.length() > 0.2 else hv
	elif pound != Pound.NONE:
		hv = Vector3.ZERO
	else:
		match mode:
			Mode.CROUCH:
				hv = hv.lerp(Vector3.ZERO, ease_by(Tuning.GROUND_DECEL, dt))
			Mode.CRAWL:
				hv = hv.lerp(dir * CRAWL_SPEED, ease_by(Tuning.GROUND_ACCEL, dt))
			Mode.SLIDE:
				hv = hv.lerp(Vector3.ZERO, ease_by(Tuning.SLIDE_FRICTION, dt))
				if dir.length() > 0.2:  # (it steers a slide but can't feed it: pushing it up to WALK never let one end)
					hv = hv.lerp(dir * hv.length(), 1.0 - DetMath.exp(-1.2 * dt))
			Mode.ROLL:
				# (as Player) faster than a run (boosts): eases back slowly; otherwise to roll speed
				var sp := Vector3(velocity.x, 0, velocity.z).length()  # (after a boost or a pound roll this tick)
				var cruise := StackSync.roll_cruise(self, ROLL_SPEED, RUN)  # (riders rolling with you: faster than a run)
				if sp > RUN + 10.0 * MAP_SCALE:
					sp = lerpf(sp, cruise, ease_by(Tuning.ROLL_CARRY, dt))
				else:
					sp = lerpf(sp, cruise, ease_by(Tuning.GROUND_ACCEL * 0.8, dt))
				if dir.length() > 0.2:
					var want := dir.normalized()
					if roll_dir.dot(want) < ROLL_BACK:  # (as Player) against the roll: brake, then swing round and roll back
						sp -= Tuning.ROLL_BRAKE * 1.5 * MAP_SCALE * dt
						if sp <= Tuning.ROLL_TURN_SPEED * MAP_SCALE:
							sp = Tuning.ROLL_TURN_SPEED * MAP_SCALE
							roll_dir = want
							mode_t = maxf(mode_t, roll_time() * 0.6)
					else:
						var quick := clampf((sp - ROLL_SPEED) / (ROLL_BOOST_MAX - ROLL_SPEED), 0.0, 1.0)
						var was := roll_dir
						roll_dir = turn_toward(roll_dir, want, lerpf(ROLL_TURN, ROLL_TURN_FAST, quick) * clampf(dir.length(), 0.4, 1.0) * dt)
						sp -= maxf(sp - ROLL_SPEED, 0.0) * minf((roll_dir - was).length() * ROLL_SCRUB, 1.0)
				hv = roll_dir * sp
			Mode.RECOVER:
				hv = hv.lerp(Vector3.ZERO, 1.0 - DetMath.exp(-10.0 * dt))
			_:
				var pushing := target.length() > 0.1
				var factor := Tuning.GROUND_ACCEL if pushing else Tuning.GROUND_DECEL
				if on_floor and grip_hook.is_valid() and mount == "":  # (ice: speeding up and stopping both slide)
					factor *= float(grip_hook.call(global_position))
				if not on_floor:
					factor = Tuning.AIR_ACCEL if pushing else Tuning.AIR_DECEL
				var keep := not on_floor and roll_jump_t > 0.0 and hv.length() > target.length() \
					and not (pushing and target.dot(hv) < 0.0)
				if not keep:  # (a roll jump's leap keeps the roll's speed unless you pull back)
					hv = hv.lerp(target, ease_by(factor, dt))
	velocity.x = hv.x
	velocity.z = hv.z
	var turning := not thrown and wall_normal == Vector3.ZERO and wall_lock <= 0.0  # (on a wall you face away from it)
	if turning and absf(dir.x) > 0.2:
		facing = signf(dir.x)
	if turning and mode == Mode.ROLL:  # (rolling, it always faces the way it rolls)
		face_dir = roll_dir
	elif turning and air_roll and hv.length() > 0.5:  # (curled up in the air too)
		face_dir = hv.normalized()
	elif turning and dir.length() > 0.2:
		face_dir = dir.normalized()

	if pound == Pound.WINDUP:
		pound_t = maxf(pound_t - dt, 0.0)
		velocity.y = 0.0
		if pound_t == 0.0:
			pound = Pound.DROP
	if pound == Pound.DROP:
		velocity.y = -POUND_FALL_SPEED
	elif in_water:
		_swim_physics(dt, surface, f)
	elif pound == Pound.NONE and not on_floor and not floating:
		velocity.y = maxf(velocity.y - GRAVITY * grav_mult() * dt, -MAX_FALL * (Tuning.MOON_FALL if powers.has("moon_boots") else 1.0))
		_mount_air(dt, on_floor)
		if gliding() and velocity.y < -GLIDE_FALL:  # Dragon Wings: hold Jump while falling to glide (as Player)
			velocity.y = lerpf(velocity.y, -GLIDE_FALL, 0.25)
	var slide := WALL_SLIDE * PetGrowth.less(skills, "sticky")
	if not in_water and wall_normal != Vector3.ZERO and velocity.y < -slide:  # on a wall: slowed to a slide (as the levels)
		velocity.y = minf(lerpf(velocity.y, -slide, ease_by(Tuning.WALL_SLIDE_GRIP, dt)) + GRAVITY * dt, -slide)
	if air_roll and not on_floor and pound == Pound.NONE:
		velocity.y = move_toward(velocity.y, -AIR_ROLL_FALL, AIR_ROLL_PULL * dt)
	if spin_t > 0.0 and velocity.y < -SPIN_MAX_FALL:
		velocity.y = -SPIN_MAX_FALL
	if cheer_t > 0.0 and not on_floor and not in_water and pound == Pound.NONE:
		# holding up a crown or seed found in the air: hover there till it's done, then the air jumps are back
		velocity = Vector3.ZERO
		jumps_used = mini(jumps_used, 1)
		jump_t = -1.0
	if in_water and buffer_t > 0.0:
		_swim_stroke(f)
	elif pound == Pound.NONE and buffer_t > 0.0 and not on_floor and coyote_t <= 0.0 and can_wall_jump():
		_wall_jump()
	elif pound == Pound.NONE and buffer_t > 0.0 and (on_floor or coyote_t > 0.0 or jumps_used < max_jumps()):
		_jump(dir, on_floor or coyote_t > 0.0, f)
	# the mount's sprint: its call when it breaks into one, and dust kicked up behind (presentation)
	var sprint := mount != "" and f.is_held(InputFrame.RUN) and Vector2(velocity.x, velocity.z).length() > WALK * 1.1 \
		and (on_floor or floating)
	if sprint and not _sprinting:
		MapMounts.sprint_fx(self, true)
	elif sprint:
		_trail_t -= dt
		if _trail_t <= 0.0:
			_trail_t = 0.14
			MapMounts.sprint_fx(self, false)
	_sprinting = sprint
	if pound == Pound.NONE and cutting and velocity.y > 0.0 and not f.is_held(InputFrame.JUMP) \
			and (jump_t < 0.0 or jump_t > Tuning.JUMP_MIN_HOLD):
		velocity.y = maxf(velocity.y * JUMP_CUT, MIN_JUMP * MapStacking.power_factor(self))
		cutting = false
	if velocity.y <= 0.0 or not f.is_held(InputFrame.JUMP):
		cutting = false
	if wall_normal != Vector3.ZERO and powers.has("claws") and not in_water:  # Climbing Claws: hold on, and climb
		var down := f.is_held(InputFrame.CROUCH) or f.is_held(InputFrame.POUND)
		velocity.y = Tuning.CLAW_CLIMB * MAP_SCALE * (-1.5 if down else 1.0)
	_jetpack(dt, f, on_floor)
	if dash_t > 0.0:
		velocity = dash_dir * Tuning.SPURS_SPEED * MAP_SCALE

	fall_speed = -velocity.y
	var before := global_position
	step_max = STEP_UP
	if in_water and surfaced and surface > -INF:
		step_max = maxf(STEP_UP, surface + STEP_UP - (global_position.y - FEET))
	if box_world != null:
		var t_mv := Time.get_ticks_usec() if World.laps_on else 0
		box_world.call(&"move", self, dt)
		if World.laps_on:
			World.sub("collide move", t_mv)
	else:
		move_and_slide()
		_step_up(before, hv * dt)
	if global_position.y - before.y > STEP_UP * 0.5 and step_max > STEP_UP:  # (out of the water: eased up)
		climb_lag = maxf(climb_lag, global_position.y - before.y)
	var went := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if grounded() and went > 0.002 and ground_up == Vector3.UP:  # (on a face of its own up: as easy as flat ground)  # how steeply it climbed this step (for the next one's pace)
		climb_grade = lerpf(climb_grade, clampf((global_position.y - before.y) / went, 0.0, 3.0), 0.5)
	else:
		climb_grade *= 0.5
	if mode == Mode.ROLL and walled() and bonk_t <= 0.0 and hv.length() >= Tuning.ROLL_WALL_BONK * MAP_SCALE:
		var n := wall_n()
		n.y = 0.0
		if n.length() > 0.5 and n.normalized().dot(roll_dir) < -0.7:
			_bonk(n.normalized())
	if pound == Pound.DROP and grounded():
		pound = Pound.NONE
		pound_t = 0.0
		pound_impact_t = POUND_IMPACT_TIME
		Achievements.add("pounds")
		land_t = 0.3
		hard_land = true
		buffer_t = 0.0
		cutting = false
		air_roll = false
		mode = Mode.NORMAL
		velocity.y = 0.0
		pound_land_t = Tuning.POUND_JUMP_WINDOW
		if pound_jump_armed and f.is_held(InputFrame.JUMP):
			buffer_t = BUFFER  # (jumps off the pound on the next step)
		pound_jump_armed = false
		Vfx.sound(&"land_hard", global_position, color, 1.0, facing)
		Vfx.event(&"pound", global_position, color)
	if grounded():
		if not was_on_floor:
			thrown = false
			if stun_on_land:  # (as Player) thrown off a bonked stack: you land in a heap too
				stun_on_land = false
				bonk_t = Tuning.BONK_TIME
				Vfx.sound(&"bonk", global_position, color, 1.1, facing)
			if pound_impact_t <= 0.0:  # (as Player._landed)
				hard_land = fall_speed > HARD_LAND_SPEED and not air_roll
				land_t = 0.3 if hard_land else 0.12
				if fall_speed > LAND_SPEED:
					Vfx.sound(&"land_hard" if hard_land else &"land", global_position, color, 1.0, facing)
				# landing a chain jump with no air jump on the way opens the window for the next step
				chain_t = CHAIN_WINDOW if (jump_chain == 1 or jump_chain == 2) and jumps_used <= 1 else 0.0
				if chain_t == 0.0:
					jump_chain = 0
			jumps_used = 0
			jump_t = -1.0
			roll_jump_t = 0.0
			if air_roll and Vector2(velocity.x, velocity.z).length() > ROLL_ENTRY_SPEED:
				mode = Mode.ROLL  # an air roll lands rolling, momentum kept
				mode_t = roll_time()
				roll_dir = Vector3(velocity.x, 0, velocity.z).normalized()
				face_dir = roll_dir
				_set_collider_height(CROUCH_HEIGHT)
			elif mode == Mode.ROLL:
				mode = Mode.NORMAL
				_set_collider_height(BODY_HEIGHT)
			air_roll = false
		if not safe_hook.is_valid() or bool(safe_hook.call(global_position)):
			last_safe = global_position
		splashed = false
	elif on_floor and mode == Mode.ROLL:
		mode = Mode.NORMAL
		_set_collider_height(BODY_HEIGHT)
	was_on_floor = grounded()
	_update_wall(wish)


## The levels' wall slide (Player._update_wall) on the map: in the air against a
## wall (a cliff, a block), pushing into it, you can kick off it; falling, you
## slide down it, facing away from it.
func _update_wall(dir: Vector3) -> void:
	if grounded():
		kicked_away = Vector3.ZERO
	var n := Vector3.ZERO
	if walled() and not grounded():
		n = wall_n()
		n.y = 0.0
		n = n.normalized() if n.length() > 0.5 else Vector3.ZERO
	if n != Vector3.ZERO and dir.length() > Tuning.WALL_PUSH and dir.normalized().dot(-n) > 0.5 and mode == Mode.NORMAL \
			and pound == Pound.NONE and not air_roll and carrier == null and carried == null and spin_t <= 0.0 \
			and wall_lock <= 0.0 and not thrown:
		wall_away = n
		wall_t = Tuning.WALL_COYOTE
		if velocity.y <= 0.0 or powers.has("claws"):  # rising, you just touch it; falling, you slide (claws: you grab on)
			if wall_normal == Vector3.ZERO:
				jump_chain = 0
				chain_t = 0.0
			wall_normal = n
			face_dir = n
		else:
			wall_normal = Vector3.ZERO
	else:
		wall_normal = Vector3.ZERO


## As Player.can_wall_jump: on a wall (or just off it), not the one last kicked off.
func can_wall_jump() -> bool:
	return wall_t > 0.0 and wall_away != Vector3.ZERO and (wall_away.dot(kicked_away) < 0.7 or powers.has("claws")) \
		and not grounded() and mode == Mode.NORMAL and carried == null


## Kick off the wall: up and away (Player._wall_jump's numbers, in map units).
func _wall_jump() -> void:
	var away := wall_away
	kicked_away = away
	velocity = away * WALL_JUMP_X + Vector3(0.0, WALL_JUMP_Y, 0.0)
	face_dir = away
	if absf(away.x) > 0.2:
		facing = signf(away.x)
	jumps_used = maxi(jumps_used, 1)
	jump_chain = 0
	chain_t = 0.0
	wall_normal = Vector3.ZERO
	wall_t = 0.0
	wall_lock = Tuning.WALL_JUMP_LOCK
	buffer_t = 0.0
	coyote_t = 0.0
	cutting = true
	jump_t = 0.0
	Vfx.sound(&"wall_jump", global_position - away * 0.3, color, 1.0, facing)
	Achievements.add("wall_jumps")


func _jump(dir: Vector3, from_ground: bool, f: InputFrame) -> void:
	buffer_t = 0.0
	cutting = true
	thrown = false
	if from_ground and mode == Mode.ROLL:
		_roll_jump()
		return
	if from_ground and pound_land_t > 0.0:
		# off a ground pound's landing: a big spring up, the air jump still to come (as Player)
		pound_land_t = 0.0
		jump_chain = 0
		chain_t = 0.0
		velocity.y = POUND_JUMP * MapStacking.power_factor(self)
		jumps_used = 1
		jump_t = 0.0
		coyote_t = 0.0
		mode = Mode.NORMAL
		_set_collider_height(BODY_HEIGHT)
		Vfx.sound(&"pound_jump", global_position, color, 1.0, facing)
		return
	if from_ground:
		# a ground jump soon after landing a chain jump, on the move the way you face, is the next step
		var hv := Vector3(velocity.x, 0, velocity.z)
		var chaining := chain_t > 0.0 and jump_chain > 0 and jump_chain < 3 and hv.length() >= CHAIN_MIN_SPEED \
			and dir.length() > 0.25 and hv.normalized().dot(dir.normalized()) > 0.5
		jump_chain = jump_chain + 1 if chaining else 1
		chain_t = 0.0
		velocity.y = JUMP * float(CHAIN_JUMPS[jump_chain - 1]) * MapStacking.power_factor(self) * jump_mult()
		jumps_used = 1 if jump_chain < 3 else 2  # the cartwheel is the finish: no air jump after it
		jump_t = 0.0
		mode = Mode.NORMAL
		_set_collider_height(BODY_HEIGHT)
		if jump_chain == 3:
			var forward := dir.normalized() * maxf(hv.length(), RUN) * Tuning.CHAIN_BOOST
			velocity.x = forward.x
			velocity.z = forward.z
		coyote_t = 0.0
		Vfx.sound(&"jump" if jump_chain == 1 else &"double_jump", global_position, color,
			1.0 if jump_chain == 1 else 1.15, facing)
	else:
		jumps_used += 1
		jump_chain = 0
		chain_t = 0.0
		jump_t = -1.0
		velocity.y = JUMP * MapStacking.power_factor(self) * jump_mult()  # an air jump is as strong as a ground one
		if mount == "bat":  # (as Player) the bat's flaps
			velocity.y = -Tuning.BAT_FLAP * MAP_SCALE
			Vfx.sound(&"flutter", global_position, color, 1.0, facing)
		elif mount == "" and powers.has("parrot") and jumps_used > Tuning.MAX_JUMPS:  # (as Player) past your double jump,
			velocity.y = -Tuning.PARROT_FLAP * MAP_SCALE * MapStacking.power_factor(self) * jump_mult()  # the parrot's flaps
			Vfx.sound(&"flutter", global_position, color, 1.3, facing)
		elif mount == "camel":
			Vfx.sound(&"flutter", global_position, color, 0.8, facing)
		if dir.length() > 0.1:
			var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(dir * WALK, 0.3)
			velocity.x = horizontal.x
			velocity.z = horizontal.z
		Vfx.sound(&"double_jump", global_position, color, 1.1, facing)


## Rolled head-on into a wall: the roll stops, you're knocked back off it and sit
## dazed for Tuning.BONK_TIME (as Player.bonk).
func _bonk(away: Vector3) -> void:
	if carried != null:
		MapStacking.scatter(self, roll_dir if roll_dir.length() > 0.1 else -away)  # the stack falls apart
	mode = Mode.NORMAL
	mode_t = 0.0
	roll_jump_t = 0.0
	air_roll = false
	_set_collider_height(BODY_HEIGHT)
	velocity = away * Tuning.BONK_KNOCK.x * MAP_SCALE + Vector3(0.0, -Tuning.BONK_KNOCK.y * MAP_SCALE, 0.0)
	face_dir = -away
	jump_chain = 0
	chain_t = 0.0
	cutting = false
	bonk_t = Tuning.BONK_TIME
	Vfx.sound(&"bonk", global_position, color, 1.0, facing)


## Jump mid-roll: a long, low leap that keeps the roll's speed (as Player._roll_jump).
func _roll_jump() -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	var sp := minf(maxf(hv.length(), ROLL_SPEED) * Tuning.ROLL_JUMP_BOOST, maxf(ROLL_JUMP_MAX, hv.length()))
	var along := roll_dir if roll_dir.length() > 0.1 else face_dir
	velocity.x = along.x * sp
	velocity.z = along.z * sp
	velocity.y = ROLL_JUMP * MapStacking.power_factor(self)
	mode = Mode.NORMAL
	_set_collider_height(BODY_HEIGHT)
	jumps_used = 1
	jump_chain = 0
	chain_t = 0.0
	roll_jump_t = Tuning.ROLL_JUMP_TIME
	cutting = false  # a fixed arc
	jump_t = -1.0
	coyote_t = 0.0
	Vfx.sound(&"jump", global_position, color, 0.85, facing)
	Vfx.event(&"roll_boost", global_position, color)


## Into a roll along `along` at `speed` at least (as Player._start_roll).
func _start_roll(along: Vector3, speed: float) -> void:
	roll_dir = along.normalized() if along.length() > 0.1 else face_dir
	face_dir = roll_dir
	var sp := maxf(Vector3(velocity.x, 0, velocity.z).length(), speed)
	velocity.x = roll_dir.x * sp
	velocity.z = roll_dir.z * sp
	mode = Mode.ROLL
	mode_t = roll_time()
	_set_collider_height(CROUCH_HEIGHT)
	Vfx.sound(&"roll_boost", global_position, color, 1.0, facing)


func _update_mode(dt: float, dir: Vector3, horizontal: Vector3, on_floor: bool, frozen: bool) -> void:
	# (as Player) the roll button held as a pound lands, or RUN pressed afresh: a top-speed roll
	if pound_land_t > Tuning.POUND_JUMP_WINDOW - Tuning.POUND_ROLL_WINDOW and on_floor and mode != Mode.ROLL \
			and pound == Pound.NONE and not frozen and (input.is_held(InputFrame.CROUCH) or pound_run):
		pound_land_t = 0.0
		pound_run = false
		_start_roll(dir if dir.length() > 0.25 else face_dir, ROLL_POUND_SPEED)
		return
	if mode == Mode.ROLL:
		if not frozen and (input.just(InputFrame.CROUCH) or input.just(InputFrame.RUN)):
			# the roll button again (or RUN): faster, and the roll starts over (mash to keep rolling)
			var sp := horizontal.length()
			var top := StackSync.roll_top(self)  # (riders rolling with you: further, and faster)
			var boosted := maxf(sp, minf(sp + ROLL_BOOST * top, ROLL_BOOST_MAX * top))
			if dir.length() > 0.2 and roll_dir.dot(dir.normalized()) >= ROLL_BACK:
				roll_dir = turn_toward(roll_dir, dir.normalized(), ROLL_AIM)
			velocity.x = roll_dir.x * boosted
			velocity.z = roll_dir.z * boosted
			mode_t = roll_time()
			Vfx.sound(&"roll_boost", global_position, color, 0.9 + 0.3 * clampf(sp / ROLL_BOOST_MAX, 0.0, 1.0), facing)
		mode_t -= dt
		if mode_t <= 0.0:
			if not frozen and dir.length() > 0.25 and input.is_held(InputFrame.CROUCH) and input.is_held(InputFrame.RUN):
				mode_t = roll_time()  # sprint + crouch + a direction held: keep rolling (it used to stop, recover, then crawl, over and over)
			else:
				mode = Mode.RECOVER
				mode_t = RECOVER_TIME
		return
	if mode == Mode.RECOVER:
		mode_t -= dt
		if mode_t <= 0.0:
			mode = Mode.NORMAL
		return
	if not on_floor or pound != Pound.NONE or air_roll or frozen:
		if mode != Mode.NORMAL:
			mode = Mode.NORMAL
			_set_collider_height(BODY_HEIGHT)
		return
	var crouch_button := input.is_held(InputFrame.CROUCH)
	var wants_crouch := crouch_button or input.is_held(InputFrame.DOWN)
	var moving := dir.length() > 0.25
	var running := input.is_held(InputFrame.RUN)
	var next := Mode.NORMAL
	if mode == Mode.SLIDE and horizontal.length() > SLIDE_ENTRY_SPEED:
		next = Mode.SLIDE
	elif wants_crouch:
		if crouch_button and input.just(InputFrame.RUN) and (mode == Mode.CROUCH or mode == Mode.CRAWL):
			_start_roll(dir if moving else face_dir, ROLL_SPEED)  # (as Player) crouched, RUN rolls off
			return
		if running and moving and horizontal.length() >= ROLL_ENTRY_SPEED * 0.5 and crouch_button:  # (half: a part-tilted stick's crawl never reached the full entry, so it stayed a slow crawl after a roll)
			next = Mode.ROLL
		elif running and mode == Mode.NORMAL and horizontal.length() >= SLIDE_ENTRY_SPEED:
			next = Mode.SLIDE  # (from a run only, as in levels: a crawl is faster than this, and would slide again and again)
		elif moving:
			next = Mode.CRAWL
		else:
			next = Mode.CROUCH
	if next == Mode.ROLL:
		mode_t = roll_time()
		roll_dir = dir.normalized()  # (moving, always: where the stick points, not where the run was still drifting)
		face_dir = roll_dir
	mode = next
	_set_collider_height(CROUCH_HEIGHT if mode in [Mode.CROUCH, Mode.CRAWL, Mode.SLIDE, Mode.ROLL] else BODY_HEIGHT)


## `from` turned toward `to` (both flat, length 1) by at most `most` radians. (DetMath: the same on every machine.)
static func turn_toward(from: Vector3, to: Vector3, most: float) -> Vector3:
	var a := DetMath.atan2(from.x * to.z - from.z * to.x, from.x * to.x + from.z * to.z)
	if absf(a) <= most:
		return to
	a = clampf(a, -most, most)
	var c := DetMath.cos(a)
	var s := DetMath.sin(a)
	return Vector3(from.x * c - from.z * s, 0.0, from.x * s + from.z * c).normalized()


func _set_collider_height(height: float) -> void:
	var capsule := shape.shape as CapsuleShape3D
	if capsule == null or is_equal_approx(capsule.height, height):
		return
	capsule.height = height
	shape.position.y = -(BODY_HEIGHT - height) * 0.5


func _start_air_roll() -> void:
	air_roll = true
	cutting = false
	thrown = false
	jump_chain = 0
	chain_t = 0.0
	velocity.y = maxf(velocity.y, 0.0)
	Vfx.sound(&"spin", global_position, color, 1.2, facing)


func _air_dodge(dir: Vector3) -> void:
	air_roll = false
	jumps_used = 2
	chain_t = 0.0
	jump_chain = 0
	cutting = false
	velocity.y = JUMP * 0.72
	if dir.length() > 0.1:
		velocity.x = dir.x * WALK * 0.85
		velocity.z = dir.z * WALK * 0.85
	Vfx.sound(&"double_jump", global_position, color, 1.15, facing)


func _start_spin(on_floor: bool) -> void:
	spin_t = SPIN_TIME
	spin_hold = true
	spin_cd = SPIN_COOLDOWN
	if powers.has("cutlass"):
		MapWeapons.slash(self)  # (presentation: the blade's arc, as the levels' Juice.slash)
	if on_floor:
		velocity.y = SPIN_HOP
		jumps_used = 1
		jump_chain = 0
		chain_t = 0.0
		cutting = false
	Vfx.sound(&"spin", global_position, color, 1.0, facing)


func _start_pound() -> void:
	pound = Pound.WINDUP
	pound_jump_armed = false
	pound_t = POUND_WINDUP
	buffer_t = 0.0
	coyote_t = 0.0
	cutting = false
	air_roll = false
	thrown = false
	jump_chain = 0
	chain_t = 0.0
	velocity = Vector3.ZERO
	Vfx.sound(&"spin", global_position, color, 1.3, facing)


## Walk up ledges up to STEP_UP high instead of stopping dead against them.
func _step_up(before: Vector3, motion: Vector3) -> void:
	if not walled() or motion.length() < 0.001 or not grounded() and velocity.y > 0.5:
		return
	var up := Vector3(0, STEP_UP, 0)
	var xf := global_transform
	xf.origin = before
	if test_move(xf, up):
		return
	xf.origin += up
	if test_move(xf, motion * 1.5):
		return
	global_position = before + up + motion
	velocity.y = 0.0
	apply_floor_snap()


## Climbing a ladder: pushing toward it goes up, away goes down; Jump leaps off backward; past its top you step
## onto the ledge, below its foot you're back on the ground. Held to the ladder (no gravity, no sliding).
func _ladder_step(dt: float, dir: Vector3, frozen: bool) -> void:
	if bonk_t > 0.0:  # (hit: knocked off it)
		ladder = {}
		return
	var toward: Vector3 = ladder.toward
	var foot: Vector3 = ladder.at
	var climb := dir.dot(toward)
	if absf(climb) < 0.25:
		climb = 0.0
	velocity = Vector3.ZERO
	face_dir = toward
	global_position.x = foot.x - toward.x * 0.3
	global_position.z = foot.z - toward.z * 0.3
	global_position.y += climb * LADDER_SPEED * dt
	ladder_t += absf(climb) * dt
	var feet := global_position.y - FEET
	if not frozen and input.just(InputFrame.JUMP):
		ladder = {}
		velocity = -toward * 3.5 + Vector3(0, JUMP * 0.75, 0)
		return
	if feet >= float(ladder.top_y) - 0.05 and climb > 0.0:  # over the top: onto the ledge
		global_position = Vector3(foot.x, float(ladder.top_y) + FEET + 0.05, foot.z) + toward * 0.65
		ladder = {}
		return
	if feet <= float(ladder.base_y) and climb < 0.0:  # down at its foot
		global_position.y = float(ladder.base_y) + FEET
		ladder = {}


func bounce(v: float) -> void:
	velocity.y = v
	cutting = true
	bounce_t = 0.2
	Vfx.sound(&"bounce", global_position, color, 1.0, facing)


## Teams on: the same team markings as a player in a level - a bar in the team's colour under
## the name, and a glow round them (a hull round the 3D figure, and a soft ring on the ground).
func _update_team() -> void:
	var team := Session.team_of(slot) if Session.teams_on() else 0
	if team == _team_shown and (team == 0 or _team_ring != null):
		return
	_team_shown = team
	if _team_ring == null:
		_team_ring = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.25, 1.25)
		q.orientation = PlaneMesh.FACE_Y
		_team_ring.mesh = q
		var ring := ShaderMaterial.new()
		ring.shader = _ring_shader()
		_team_ring.material_override = ring
		_team_ring.top_level = true
		_team_ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # (placed every frame: draw_shift)
		add_child(_team_ring)
	var c := Session.team_color(maxi(team, 1))
	_team_ring.visible = team != 0
	var on_ground := _team_ring.material_override as ShaderMaterial
	on_ground.shader = _ring_shader(Session.team_edge(c) == Color.WHITE)
	on_ground.set_shader_parameter(&"color", c)
	tag_bar = Color(c, 1.0) if team != 0 else Color(0, 0, 0, 0)
	if rig != null:
		if team == 0:
			_set_glow(null)
		else:
			if _team_glow == null:
				_team_glow = ShaderMaterial.new()
				_team_glow.shader = RigModel.hull_shader()
				_team_glow.set_shader_parameter(&"width", 6.0)
				# (pushed back in rig units like the outline's other layers: 6 world units drew it far behind
				# the figure, so the camera's perspective showed it off to one side, trailing as you moved)
				_team_glow.set_shader_parameter(&"push", (RigModel.OUTLINE[RigModel.Context.MAP][3] + 1.0) * PX)
			_team_glow.set_shader_parameter(&"color", c)
			_set_glow(_team_glow)


## In step on a stack: a glow in the stack's colours round the figure, growing with its sync (StackSync.aura).
## Presentation. (Teams on, the team glow comes back once it fades.)
func _sync_aura() -> void:
	var a := StackSync.aura(self) if not out else 0.0
	var on := a > 0.02
	if _sync_flame != null:
		_sync_flame.visible = on and visible
	if on:
		if _sync_flame == null:
			_sync_flame = SyncFlame.make_3d(slot)
			add_child(_sync_flame)
		var body: Node3D = rig if rig != null else sprite
		var feet := body.get_global_transform_interpolated()
		if rig == null:
			feet.origin += feet.basis * Vector3(0, -(FEET_ROW - 42.0) * PX, 0)
		_sync_flame.global_transform = Transform3D(Basis.IDENTITY, feet.origin - Vector3(0, 0.08, 0))
		var fire := _sync_flame.material_override as ShaderMaterial
		fire.set_shader_parameter(&"col", StackSync.aura_color(self))
		fire.set_shader_parameter(&"power", a)
		fire.set_shader_parameter(&"lean", feet.basis.y.normalized())
		fire.set_shader_parameter(&"span", SyncFlame.SIZE_3D * SyncFlame.grown(a))
	on = on and rig != null
	if on != _sync_on:
		_sync_on = on
		if on and _sync_glow == null:
			_sync_glow = ShaderMaterial.new()
			_sync_glow.shader = RigModel.hull_shader()
			_sync_glow.set_shader_parameter(&"push", (RigModel.OUTLINE[RigModel.Context.MAP][3] + 1.0) * PX)
		_set_glow(_sync_glow if on else (_team_glow if _team_shown > 0 else null))
	if on:
		var c := StackSync.aura_color(self)
		var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() / 140.0)
		_sync_glow.set_shader_parameter(&"color", Color(c.r, c.g, c.b, minf(0.25 + 0.7 * a, 0.95) * pulse))
		_sync_glow.set_shader_parameter(&"width", 4.0 + 2.5 * a)


func _set_glow(m: Material) -> void:
	if rig == null:
		return
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = m


static var _ring: Shader
static var _ring_dark: Shader


## `dark`: for a black team (light added to the ground can't be black: laid over it instead).
static func _ring_shader(dark := false) -> Shader:
	if dark:
		if _ring_dark == null:
			_ring_dark = Shader.new()
			_ring_dark.code = _ring_shader().code.replace("blend_add", "blend_mix")
		return _ring_dark
	if _ring == null:
		_ring = Shader.new()
		_ring.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(0.3, 0.6, 1.0, 1.0);
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = smoothstep(1.0, 0.55, d) * smoothstep(0.25, 0.6, d);
	ALBEDO = color.rgb;
	ALPHA = a * 0.75;
}
"""
	return _ring


## The bubble round you (presentation): a see-through ball with a rainbow sheen, wobbling as it floats.
func _show_bubble() -> void:
	if not bubble and _bubble_warm <= 0:
		if _bubble_ball != null:
			_bubble_ball.visible = false
		return
	if _bubble_ball == null:
		_bubble_ball = MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.8
		sph.height = 1.6
		sph.radial_segments = 24
		sph.rings = 12
		_bubble_ball.mesh = sph
		_bubble_ball.material_override = MapWeapons._bubble_material()
		_bubble_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bubble_ball.position = Vector3(0, 0.15, 0)
		add_child(_bubble_ball)
	_bubble_ball.visible = true
	var mat := MapWeapons._dark_bubble_material() if dark else MapWeapons._bubble_material()
	if _bubble_ball.material_override != mat:
		_bubble_ball.material_override = mat
	if not bubble:
		_bubble_warm -= 1
		_bubble_ball.scale = Vector3.ONE * 0.001
		return
	_bubble_warm = 0
	var w := sin(bubble_t * 6.0) * 0.05
	_bubble_ball.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)


func _process(_delta: float) -> void:
	if rig != null:
		rig.position = RIG_AT  # (back from last frame's draw_shift: all below works where the game has it)
	draw_shift = Vector3.ZERO
	_update_team()
	_sync_aura()
	visible = not out and not cam_hide and not dive_gone and (bubble or invuln <= 0.0 or cheer_t > 0.0 or int(invuln * 12.0) % 2 == 0)
	_show_bubble()
	_show_signal()
	_show_hands(_delta)
	var turned := MapSplit.near_camera(get_viewport().get_camera_3d(), global_position).global_rotation.y if get_viewport().get_camera_3d() != null else 0.0
	var sector := wrapi(roundi((DetMath.atan2(face_dir.x, face_dir.z) - turned) / (TAU / DIR_NAMES.size())), 0, DIR_NAMES.size())
	var dir_name: String = DIR_NAMES[sector]
	sprite.flip_h = false
	sprite.modulate.a = 1.0 - beam_k
	hat_sprite.modulate.a = 1.0 - beam_k
	if rig != null:
		rig.fade(beam_k)
	var hs := Vector2(velocity.x, velocity.z).length()
	var state := "idle"
	var along := StackSync.rolls_along(self)
	_curl = lerpf(_curl, 1.0 if mode == Mode.ROLL or along else 0.0, 1.0 - exp(-18.0 * _delta))
	pop_spring = maxf(pop_spring - _delta, 0.0)
	if bubble:
		state = "crouch"  # (the sprite's nearest; the figure curls up: its own "bubble", below)
	elif pop_spring > 0.0 and not grounded():
		state = "double_jump"  # (popped: springing up out of it)
	elif dive_pose != "":
		state = dive_pose if dive_pose in ["run", "crouch", "jump", "land", "fall"] else "idle"
	elif not ladder.is_empty():
		state = "wall_slide"  # (the sprite's nearest pose; the figure climbs: its own "climb", below)
	elif throw_t > 0.0:
		state = "throw"
	elif grab_t > 0.0:
		state = "pickup"
	elif lift_t > 0.0:  # bending down for a prop, then up with it
		state = "crouch" if lift_t > MapCarry.LIFT_TIME * (1.0 - MapCarry.GRAB_AT) else "pickup"
	elif bonk_t > 0.0:
		state = "stunned"
	elif cheer_t > 0.0 and grounded():
		state = "idle"  # (the figure cheers: its own pose, below)
	elif mount != "" and spin_t <= 0.0:
		state = "ride"  # sat on its back, as in a level (the figure too: the rig's own ride pose)
	elif carried != null and mode == Mode.ROLL:
		state = "roll"  # rolling the whole stack along
	elif along:
		state = "roll"  # ...and curled up on it, tumbling along in step
	elif carrier != null and not MapStacking.bottom_of(self).grounded():
		state = "jump" if MapStacking.bottom_of(self).velocity.y > 0.0 else "fall"  # (riding: in the air with the stack)
	elif carrier != null or carried != null:
		state = "run" if hs > RUN * 0.8 else "walk" if hs > 0.3 else "idle"
	elif pound == Pound.WINDUP:
		state = "pound_windup"
	elif pound == Pound.DROP:
		state = "pound_drop"
	elif air_roll:
		state = "roll"
	elif spin_t > 0.0:
		state = "spin"
	elif in_water and not grounded():  # at the top: paddling along or treading water; under: swimming
		state = ("swim_surface" if hs > 0.3 else "tread") if surfaced else "swim"
	elif wall_normal != Vector3.ZERO:
		state = "wall_slide"
	elif not grounded():  # (in the air before landing poses, as the levels)
		if velocity.y > 0.0:
			state = "triple_jump" if jump_chain >= 3 else "double_jump" if jumps_used >= 2 else "jump"
		else:
			state = "fall"
	elif land_t > 0.0:
		state = "land_hard" if hard_land else "land"
	elif mode == Mode.CROUCH:
		state = "crouch"
	elif mode == Mode.CRAWL:
		state = "crawl"
	elif mode == Mode.SLIDE:
		state = "slide"
	elif mode == Mode.ROLL:
		state = "roll"
	elif mode == Mode.RECOVER:
		state = "recover"
	elif hs > SKID_SPEED and wish.length() > 0.5 and wish.normalized().dot(Vector3(velocity.x, 0, velocity.z) / hs) < -0.3:
		state = "skid"  # reversing at speed (as the levels)
	elif hs > RUN * 0.8:
		state = "run"
	elif hs > 0.3:
		state = "walk"
	if mount != "" and state in ["walk", "run", "skid", "land", "land_hard"]:
		state = "idle"  # (riding: the mount does the walking)
	var anim := StringName(state + "_" + dir_name)
	if sprite.animation != anim and sprite.sprite_frames.has_animation(anim):
		var old_state := String(sprite.animation).rsplit("_", true, 1)[0]
		var old_count := sprite.sprite_frames.get_frame_count(sprite.animation)
		var phase := float(sprite.frame) / maxf(old_count, 1) if old_state == state else 0.0
		var part := sprite.frame_progress
		if state == "skid" and old_state != "skid":
			Vfx.sound(&"skid", global_position, color, 1.0, facing)
		sprite.play(anim)
		if old_state == state:
			sprite.set_frame_and_progress(mini(roundi(phase * sprite.sprite_frames.get_frame_count(anim)),
				sprite.sprite_frames.get_frame_count(anim) - 1), part)  # (on from where it was: turning never restarts a step or a tumble)
	sprite.speed_scale = clampf(hs / RUN, 0.75, 1.4) if state in ["walk", "run", "crawl"] else 1.0
	if state == "roll":  # (tumbling as fast as it goes)
		sprite.speed_scale = clampf(hs / RUN, 0.75, 2.0)
	if along:  # (turn for turn with the bottom)
		var bs := MapStacking.bottom_of(self).sprite
		if String(bs.animation).begins_with("roll_") and state == "roll":
			sprite.set_frame_and_progress(mini(bs.frame, sprite.sprite_frames.get_frame_count(sprite.animation) - 1), bs.frame_progress)
	sprite.rotation.z = 0.0
	_juice(_delta)
	var k := _squash
	if mode == Mode.ROLL or air_roll or along:
		k *= Vector2(0.92, 0.92)
	elif pound == Pound.DROP:
		k *= Vector2(0.85, 1.1)
	elif pound_impact_t > 0.0:
		var squash := DetMath.sin(PI * (1.0 - pound_impact_t / POUND_IMPACT_TIME))
		k *= Vector2(1.0 + 0.18 * squash, 1.0 - 0.24 * squash)
	if dive_pose != "":
		k = dive_k
	sprite.scale = Vector3(k.x, STRETCH * k.y, k.x if dive_pose != "" else 1.0)
	sprite.position.y = -FEET + (FEET_ROW - 42.0) * PX * STRETCH * k.y  # squashed from the feet
	if mount != "":
		sprite.position.y += _sit_height()  # sat up on its back
	_fit_ground(_delta)
	sprite.position.y -= _sink
	_ride_carrier()
	_show_mount(_delta, hs)
	_place_hat(dir_name)
	if rig != null:
		if rig.color != color:
			rig.set_look(color)
		rig.hold = not _pose_due()
		var host := get_parent()  # (a crowd: no figure casts its own shadow - the blob under each stays)
		rig.set_cast_shadow(host == null or not host.has_method(&"view_cameras") or (host.get("players") as Array).size() <= CROWD)
		rig.grip = []
		if bubble:  # curled up in it like a newborn, breathing slowly (RigModel._add_bubble)
			var ba: Array = RigModel.data().anims.get("bubble", [0, 1, 3, true])
			var bf := bubble_t * float(ba[2])
			rig.pose("bubble", int(bf) % maxi(int(ba[1]), 1), bf - floorf(bf))
		elif dive_pose != "":
			_dive_rig()
		elif held_item >= 0 and _hold_pose(_delta, hs):
			pass
		elif carried != null and _lift_pose(_delta):
			pass
		elif pet_held != null and _pet_pose(_delta):
			pass
		elif not ladder.is_empty():  # (hand over hand up the ladder, as fast as they climb)
			var ca: Array = RigModel.data().anims.get("climb", [0, 8, 8, true])
			var cf := ladder_t * float(ca[2]) * 1.4
			rig.pose("climb", int(cf) % maxi(int(ca[1]), 1), cf - floorf(cf))
		elif state == "ride":  # (the island sheets have no ride frames: the sprite stays on its last pose,
			# but the figure has its own - sat astride, legs either side - bobbing with the mount's gait)
			var ra: Array = RigModel.data().anims.get("ride_map", [0, 1, 8, true])
			var gait := 0.35 if hs < 0.3 or not grounded() else clampf(hs / WALK, 0.8, 2.2)
			_ride_t += _delta * float(ra[2]) * gait
			rig.pose("ride_map", int(_ride_t) % maxi(int(ra[1]), 1), _ride_t - floorf(_ride_t))
		elif praying and grounded():  # knelt in prayer, hands together, head bowed (RigModel "pray"), breathing slowly
			var pa: Array = RigModel.data().anims.get("pray", [0, 1, 2, true])
			_pray_t += _delta * float(pa[2])
			rig.pose("pray", int(_pray_t) % maxi(int(pa[1]), 1), _pray_t - floorf(_pray_t))
		elif dance.begins_with("dance_") and grounded():  # danced by hand (the dance wheel), facing the camera
			var dn: Array = RigModel.data().anims.get(dance, [0, 8, 8, true])
			var dcf := float(Engine.get_physics_frames()) / 60.0 * float(dn[2])  # (everyone at the same one is on the same beat)
			rig.pose(dance, int(dcf) % maxi(int(dn[1]), 1), dcf - floorf(dcf))
		elif cheer_t > 0.0:  # a crown found: the cheer, turned to the camera (CrownGet holds the crown up overhead)
			var da: Array = RigModel.data().anims.get("dance_cheer", [0, 8, 8, true])
			var cf := (CHEER_TIME - cheer_t) * float(da[2])
			rig.pose("dance_cheer", int(cf) % maxi(int(da[1]), 1), cf - floorf(cf))
		else:
			rig.pose(String(sprite.animation).rsplit("_", true, 1)[0], sprite.frame, sprite.frame_progress)
		rig.rotation.y = DetMath.atan2(-face_dir.z, face_dir.x)  # (the rig faces +x; any angle, not just 16)
		if mount != "" and _mount_model != null and is_instance_valid(_mount_model):
			rig.rotation.y = _mount_model.rotation.y  # (riding: it turns with its mount, as smoothly, never apart)
		var cam := MapSplit.near_camera(get_viewport().get_camera_3d(), global_position)
		if (cheer_t > 0.0 or dive_face_cam or (dance != "" and hs < 0.5)) and cam != null:  # (dancing along: the way they walk)
			var to := cam.global_position - global_position
			rig.rotation.y = atan2(-to.z, to.x)
		if praying and grounded():
			rig.rotation.y = pray_yaw
		var rolling := (mode == Mode.ROLL or air_roll or along) and mount == "" and dive_pose == ""
		if rolling and _was_rolling:  # (swinging round smoothly, and banking into the turn)
			var to_yaw := rig.rotation.y
			rig.rotation.y = lerp_angle(_roll_yaw, to_yaw, 1.0 - exp(-24.0 * _delta))
			var rate := angle_difference(_roll_yaw, rig.rotation.y) / maxf(_delta, 0.001)
			_bank = lerpf(_bank, clampf(-rate * 0.07, -0.55, 0.55), 1.0 - exp(-12.0 * _delta))
		else:
			_bank *= exp(-12.0 * _delta)
		_was_rolling = rolling
		_roll_yaw = rig.rotation.y
		rig.rotation.y += dive_spin
		_lean_rig(_delta)
		rig.rotation.x += _bank
		if bubble:  # (turning slowly over as it floats)
			rig.rotation.z += sin(bubble_t * 1.6) * 0.2
			rig.rotation.x += sin(bubble_t * 1.1 + 1.0) * 0.12
		if cam != null:
			rig.face_camera((rig.global_basis.inverse() * (cam.global_position - rig.global_position)).normalized())
	_show_dance()
	_idle_dance(_delta, state)
	_portal_fx()
	if Session.twist == "giant":  # (from the feet up; in a stack they're their usual size: they'd stand in each other)
		_giant = lerpf(_giant, Remix.GIANT if carrier == null and carried == null and mount == "" and not bubble else 1.0, 1.0 - exp(-10.0 * _delta))
		sprite.position.y += (FEET_ROW - 42.0) * PX * sprite.scale.y * (_giant - 1.0)
		sprite.scale *= _giant
	# The figure is posed every frame, so it isn't smoothed between physics ticks itself (each shoe, hat and costume
	# piece trailed the body's bones that way, off the feet at a run): the whole of it is moved, once, to where the
	# player is drawn between ticks.
	if is_physics_interpolated_and_enabled():
		draw_shift = get_global_transform_interpolated().origin - global_position
		if rig != null:
			rig.global_position += draw_shift
	if ray.is_colliding():
		var p := ray.get_collision_point()
		var above := (global_position - p).dot(ground_up) - FEET
		shadow.global_position = p + ground_up * 0.03
		var s := clampf(1.0 - above * 0.18, 0.35, 1.0)
		shadow.global_basis = frame_of(ground_up) * Basis.from_scale(Vector3(s, 1, s))
		shadow.visible = carrier == null and portal_k < 0.5
	else:
		shadow.visible = false
	_place_ring()


## The team ring goes with them: round their feet wherever they are (jumping, climbing, flying, on a head), laid on
## the ground only while they stand on it. (The shadow stays below, to land by.) Presentation only.
func _place_ring() -> void:
	if _team_ring == null or not _team_ring.visible:
		return
	var at := shadow.global_position + ground_up * 0.005 if _ground_on and ray.is_colliding() else feet_at() + ground_up * 0.035
	_team_ring.global_transform = Transform3D(frame_of(ground_up), at + draw_shift)


## Leaning with the ground, as the levels' players do (GroundTilt): the figure tilts toward the slope it stands on,
## eased, and swings back upright off the ground, riding, climbing or diving. Presentation only (the body and the
## simulation never lean): online play stays in step.
const LEAN_K := 0.85     # how much of the slope's angle the figure leans
const LEAN_MAX := 0.9    # radians: the most it ever leans (as the levels' GroundTilt)
const LEAN_WALL := 1.45  # radians: only a sheer face (never stood on) isn't leaned against
const SINK_MAX := 3.0    # world units: a gap under the feet bigger than this (stood on something else) isn't closed

var _was_rolling := false  # drawing a roll (presentation): the way it's drawn facing, and its lean into a turn
var _roll_yaw := 0.0
var _bank := 0.0
var _ground_on := false  # stood on the ground this frame, the ray under them on it (_fit_ground)


## The body stands on a slope by its box's downhill edge, so its feet would hover over the ground under its middle:
## the picture is lowered onto that ground (as the levels' GroundTilt does), however steep. Presentation only.
func _fit_ground(dt: float) -> void:
	_ground_on = false
	var want := 0.0
	if grounded() and not bubble and mount == "" and ladder.is_empty() and dive_pose == "" and carrier == null and ray.is_colliding():
		var gap := (global_position - ray.get_collision_point()).dot(ground_up) - FEET
		if gap > -0.05 and gap < SINK_MAX:
			_ground_on = true
			want = maxf(gap, 0.0)
	# (on the ground: right on it, every step; leaving it, eased back so the picture doesn't jump)
	_sink = want if _ground_on else move_toward(_sink, 0.0, dt * 6.0)
	climb_lag = move_toward(climb_lag, 0.0, dt * (2.0 + climb_lag * 6.0))
	_sink = maxf(_sink, climb_lag)


func _lean_rig(dt: float) -> void:
	if carrier != null and is_instance_valid(carrier):  # (riding: leaning with whoever's under them, and its own sway)
		var b := MapStacking.bottom_of(self)
		var hv := Vector2(b.velocity.x, b.velocity.z)
		var acc := (hv.length() - _lean_bv) / maxf(dt, 0.001)
		_lean_bv = hv.length()
		var fwd := hv.normalized() if hv.length() > 0.1 else Vector2(b.face_dir.x, b.face_dir.z).normalized()
		var hold := Vector2(wish.x, wish.z).dot(fwd)  # (holding the way it goes: leaning into it, in sync)
		var want := clampf(-acc * 0.012, -0.4, 0.4) + hold * 0.12
		_lean_v += ((want - _lean) * 70.0 - _lean_v * 7.0) * dt
		_lean = clampf(_lean + _lean_v * dt, -0.45, 0.45)
		_lean_up = (carrier._lean_up.lerp(Vector3.UP, StackSync.STAND_UP) + Vector3(fwd.x, 0.0, fwd.y) * _lean * StackSync.sway_share(self)).normalized()
	else:
		var on := _ground_on
		var want := lean_toward(unturned(ray.get_collision_normal())) if on else Vector3.UP
		var k := 1.0 - exp(-(12.0 if on else 6.0) * dt)
		# (nearly there already: straight on - turning between two all but equal ways has no axis to turn about, and
		# Godot logged an error for it, thousands an hour)
		_lean_up = (_lean_up.lerp(want, k) if _lean_up.dot(want) > 0.9999 else _lean_up.slerp(want, k)).normalized()
	var local := Basis(Vector3.UP, rig.rotation.y).inverse() * _lean_up  # (in the figure's own turn)
	rig.rotation.x = atan2(local.z, local.y)
	rig.rotation.z = -asin(clampf(local.x, -1.0, 1.0))


## A point stood still with this body (a rider's feet on its head) where the picture draws it: lowered onto the slope
## with the figure (_sink) and turned with its lean, about its feet - so a rider sits in the hands, leaning with
## them, and the hands reach where the rider is drawn. Presentation only.
func drawn_point(q: Vector3) -> Vector3:
	var shift := turned(Vector3(0.0, -_sink, 0.0) + _stack_shift)
	if rig == null:
		return q + shift
	var pivot := rig.global_position - draw_shift - shift  # (its feet, as they'd stand upright and unlowered)
	var turn := Basis(Quaternion(Vector3.UP, _lean_up.normalized())) if _lean_up.length_squared() > 0.5 else Basis.IDENTITY
	# (the figure leans inside the sprite, which stretches it taller after: drawn, it leans less than _lean_up)
	var tall := Vector3(1.0, sprite.scale.y / maxf(sprite.scale.x, 0.01), 1.0)
	return pivot + turned((turn * (unturned(q - pivot) / tall)) * tall) + shift


const ROLL_DROP := 0.6  # world units: whoever's on someone curled up in a roll stands this much lower
var _curl := 0.0        # how far into a roll it's drawn, 0..1


## A rider's picture onto its carrier's drawn head (drawn_point): the sprite (and the figure in it) moved by the
## difference, x and z kept apart from the stack's own depth order (MapStacking._sync_stack_presentation).
func _ride_carrier() -> void:
	var want := Vector3.ZERO
	if carrier != null and is_instance_valid(carrier):
		# (someone curled up in a roll is lower: whoever's on them comes down with it)
		var feet := global_position - ground_up * FEET  # (its feet, not its middle: it leans about them)
		want = unturned(carrier.drawn_point(feet - ground_up * ROLL_DROP * carrier._curl) - feet)
	sprite.position.x += want.x - _stack_shift.x
	sprite.position.z += want.z - _stack_shift.z
	sprite.position.y += want.y  # (y is set afresh every frame above)
	_stack_shift = want


## The up a figure leans to on ground with normal `n`: part way to it, at most LEAN_MAX; upright by a sheer face.
static func lean_toward(n: Vector3) -> Vector3:
	if n.length_squared() < 0.5:
		return Vector3.UP
	n = n.normalized()
	var a := n.angle_to(Vector3.UP)
	if a < 0.01 or a > LEAN_WALL:
		return Vector3.UP
	return Vector3.UP.slerp(n, minf(a * LEAN_K, LEAN_MAX) / a).normalized()


## Whether the 3D figure is posed this frame (presentation only): never while it's out of every view; far off, every
## second or third frame (each player on their own frame), which no one can see; near, always.
const POSE_NEAR := 13.0    # (close up: every frame; to POSE_MID every second, to POSE_FAR every third, past it every fourth)
const CROWD := 8  # more players than this on the island: the figures cast no shadows of their own (draw calls)
const POSE_MID := 28.0
const POSE_FAR := 45.0

static var bench_pose := -1  # (web_bench only: 0 never posed, n every nth frame; -1 as the game does)

func _pose_due() -> bool:
	if bench_pose >= 0:
		return bench_pose > 0 and (Engine.get_process_frames() + slot) % bench_pose == 0
	var host := get_parent()
	var views: Array = host.call(&"view_cameras") if host != null and host.has_method(&"view_cameras") else []
	if views.is_empty():
		return true
	var c := global_position + Vector3(0, 0.8, 0)
	var near := INF
	for v: Array in views:
		var inside := true
		for pl: Plane in v[1]:
			if pl.distance_to(c) > 1.6:  # (the whole figure, gear and mount too, well clear of that side)
				inside = false
				break
		if inside:
			near = minf(near, (v[0] as Camera3D).global_position.distance_to(c))
	if near == INF:
		return false
	if near < POSE_NEAR:
		return true
	var every := 2 if near < POSE_MID else (3 if near < POSE_FAR else 4)
	return (Engine.get_process_frames() + slot) % every == 0


## Drawn into a portal (as the levels' Player): pulled to its middle, spinning faster and shrinking away,
## brightening as it goes; run backwards it spins them out of one. Only the picture: the body stays put.
func _portal_fx() -> void:
	if portal_k <= 0.0:
		if _in_portal:
			_in_portal = false
			sprite.position.x = 0.0
			sprite.position.z = 0.0
			sprite.modulate = Color(1, 1, 1, sprite.modulate.a)
		return
	_in_portal = true
	var k := clampf(portal_k, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var off := (portal_at - global_position) * e
	sprite.position = Vector3(off.x, sprite.position.y + off.y, off.z)
	sprite.scale *= maxf(1.0 - k, 0.02)
	sprite.modulate = Color(1.0 + k * 0.8, 1.0 + k * 0.5, 1.0 + k, sprite.modulate.a)
	sprite.rotation.z = k * k * TAU * 2.5 * facing
	if rig != null:
		rig.rotation.y += k * k * TAU * 2.5


## The mount under its rider (presentation): its 3D model with the models setting, else its billboard; it
## walks, runs and flaps with them and faces where they go.
## The figure with a prop (MapCarry): bent down with both hands on it, lifting it, then holding it over the
## head, each hand on its side (as wide as it is). False if there's nothing to hold (the usual pose then).
func _hold_pose(delta: float, hs: float) -> bool:
	if carry == null or throw_t > 0.0:
		return false
	var it := carry.held_by(self)
	if it.is_empty() or bool(it.get("pet", false)):  # (a pet's hugged in your arms instead: _pet_pose)
		return false
	var size: Vector3 = it.size
	var at: Vector3 = it.at
	var side := rig.global_basis.z.normalized()
	var half := clampf(maxf(size.x, size.z) * 0.5, 0.14, 0.5)
	var phase := 1.0 - lift_t / MapCarry.LIFT_TIME if lift_t > 0.0 else 1.0
	var mid := at + Vector3.UP * minf(size.y * (0.5 if phase < MapCarry.GRAB_AT else 0.3), 0.4)
	var inv := rig.global_transform.affine_inverse()
	rig.grip = [inv * (mid + side * half), inv * (mid - side * half)]
	if phase < MapCarry.GRAB_AT:  # (down to it: knees bent, back bowed)
		var cf := phase / MapCarry.GRAB_AT * 2.0
		rig.pose("crouch", int(cf), cf - floorf(cf))
	else:  # (held: the legs walk, run and jump as ever - the sprite's own pose - the hands stay on it)
		var now := String(sprite.animation).rsplit("_", true, 1)[0]
		if now in ["idle", "pickup", "crouch"]:
			var ca: Array = RigModel.data().anims.get("carry", [0, 1, 8, true])
			_hold_t += delta * float(ca[2]) * 0.4
			rig.pose("carry", int(_hold_t) % maxi(int(ca[1]), 1), _hold_t - floorf(_hold_t))
		else:
			rig.pose(now, sprite.frame, sprite.frame_progress)
	return true


## Into a stump (WorldMap._tick_dive): its pose, how far through, the hands on the rim.
func _dive_rig() -> void:
	if dive_grip.size() == 2:
		var inv := rig.global_transform.affine_inverse()
		rig.grip = [inv * (dive_grip[0] as Vector3), inv * (dive_grip[1] as Vector3)]
	var a: Array = RigModel.data().anims.get(dive_pose, [0, 1, 8, false])
	var n := maxi(int(a[1]), 1)
	var cf := dive_f * n
	var fr := int(cf)
	if bool(a[3]):
		rig.pose(dive_pose, fr % n, cf - floorf(cf))
	else:
		fr = mini(fr, n - 1)
		rig.pose(dive_pose, fr, clampf(cf - fr, 0.0, 1.0))


## Someone stood on your head: both hands up holding them by the feet, as you hold a prop (the carry pose standing
## still; walking, running and jumping, the legs keep their own pose and the hands stay up on them).
func _lift_pose(delta: float) -> bool:
	if throw_t > 0.0 or mode == Mode.ROLL or StackSync.rolls_along(self) or not is_instance_valid(carried):
		return false
	var feet := drawn_point(carried.global_position + turned(Vector3(0, -FEET + 0.1, 0)))  # (where the rider's drawn)
	var side := rig.global_basis.z.normalized()
	var inv := rig.global_transform.affine_inverse()
	rig.grip = [inv * (feet + side * 0.2), inv * (feet - side * 0.2)]
	var now := String(sprite.animation).rsplit("_", true, 1)[0]
	if now in ["idle", "pickup", "crouch"]:
		var ca: Array = RigModel.data().anims.get("carry", [0, 1, 8, true])
		_hold_t += delta * float(ca[2]) * 0.4
		rig.pose("carry", int(_hold_t) % maxi(int(ca[1]), 1), _hold_t - floorf(_hold_t))
	else:
		rig.pose(now, sprite.frame, sprite.frame_progress)
	return true


## A pet in your arms (MapFollowers): while it hops up, still knelt down with the arms out for it; once it's in,
## hugged to your chest - the carry pose standing still, the legs their own walking, running and jumping.
func _pet_pose(delta: float) -> bool:
	if throw_t > 0.0 or not is_instance_valid(pet_held):
		return false
	var mid := pet_held.global_position + ground_up * 0.32
	var side := rig.global_basis.z.normalized()
	var inv := rig.global_transform.affine_inverse()
	rig.grip = [inv * (mid + side * 0.3), inv * (mid - side * 0.3)]
	var now := String(sprite.animation).rsplit("_", true, 1)[0]
	if pet_hop < 1.0:
		rig.pose("crouch", 1 if pet_hop > 0.35 else 0, 0.0)
	elif now in ["idle", "pickup", "crouch"]:
		var ca: Array = RigModel.data().anims.get("carry", [0, 1, 8, true])
		_hold_t += delta * float(ca[2]) * 0.4
		rig.pose("carry", int(_hold_t) % maxi(int(ca[1]), 1), _hold_t - floorf(_hold_t))
	else:
		rig.pose(now, sprite.frame, sprite.frame_progress)
	return true


## How far up a rider sits: a 3D figure with its hips on the mount's saddle (its model's "saddle", legs down
## either side, as the levels draw it), a sprite as high as the 2D mounts' backs.
func _sit_height() -> float:
	if rig == null or _mount_model == null or not is_instance_valid(_mount_model):
		return MOUNT_SIT
	var def := BossModel.def_of("mount_" + mount)
	var saddle := float((def.get("saddle", [0, 0, 0]) as Array)[1]) * _mount_model.base_scale if def.has("saddle") 		else 0.62  # (the saucer: on its dome)
	var ends := RigModel.ends_of("ride_map", 0)
	var hips := ends[0].y if not ends.is_empty() else 24.0
	var hip_world := (rig.global_transform.basis * Vector3(0, hips, 0)).y
	return maxf(saddle - hip_world, 0.0) + 0.02


var _mount_style := ""   # the style the mount under you was made in (Styles "pets": a switch makes it again)
var _ride_t := 0.0       # presentation: the 3D rider's bob on its mount (frames of the rig's "ride")


func _show_mount(delta: float, hs: float) -> void:
	if mount == "" and _mount_shown == "":
		return  # (on foot, as nearly everyone nearly always is)
	var style := "%s|%s|%s" % [Styles.of("pets"), RigModel.wanted(), Art.sheet_ink("mount_" + mount)]
	if mount != _mount_shown or style != _mount_style:
		_mount_shown = mount
		_mount_style = style
		for n: Node in [_mount_model, _mount_sprite]:
			if n != null and is_instance_valid(n):
				n.queue_free()
		_mount_model = null
		_mount_sprite = null
		if mount == "":
			return
		if Styles.models("pets") and BossModel.has_model("mount_" + mount):  # (its own style: Pets & mounts)
			_mount_model = BossModel.new("mount_" + mount)
			_mount_model.one_mesh()
			add_child(_mount_model)
			_mount_model.position = Vector3(0, -FEET, 0)
			_mount_model.face_now(face_dir)
		else:
			var sheet := "mount_" + mount
			_mount_sprite = AnimatedSprite3D.new()
			_mount_sprite.sprite_frames = Art.frames(sheet)
			_mount_sprite.set_meta(&"sheet", sheet)
			_mount_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			_mount_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if Art.is_smooth(sheet) else BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_mount_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			_mount_sprite.pixel_size = MapEnemies.PIXEL
			_mount_sprite.offset = Vector2(0, Art.sprite_size(sheet).y * 0.5)
			_mount_sprite.position = Vector3(0, -FEET, 0.02)
			add_child(_mount_sprite)
	if mount == "":
		return
	var air := not grounded()
	var anim := "idle"
	if air:
		anim = "flap" if mount in ["bat", "saucer"] or flutter_t > 0.0 else "jump"
	elif hs > RUN * 0.9:
		anim = "run"
	elif hs > 0.3:
		anim = "walk"
	if _mount_model != null:
		# its own animation for each (as the 2D mount's frames): a gallop at a sprint, legs tucked in a jump, the
		# lizard's flutter / the bat's flaps / the saucer's hover in the air, the turtle's strokes in water
		var has := _mount_model.anims()
		var m_anim := "idle"
		if in_water and has.has("swim"):
			m_anim = "swim"
		elif anim == "flap" and has.has("flap"):
			m_anim = "flap"
		elif air:
			m_anim = "jump" if has.has("jump") else "idle"
		elif anim == "run" and has.has("run"):
			m_anim = "run"
		elif anim in ["walk", "run"]:
			m_anim = "walk" if has.has("walk") else "idle"
		var rate := clampf(hs / WALK, 0.7, 2.4) if m_anim in ["walk", "run", "swim"] else 1.0
		_mount_model.play(m_anim, delta * rate)
		_mount_model.face(face_dir, delta)
		_mount_model.rotation.x = (-0.25 if velocity.y > 0.5 else (0.15 if velocity.y < -0.5 else 0.0)) if air else 0.0
	elif _mount_sprite != null:
		var sf := _mount_sprite.sprite_frames
		var want := anim if sf.has_animation(anim) else ("walk" if anim == "run" and sf.has_animation("walk") else "idle")
		if mount != "" and _sprinting and sf.has_animation("sprint"):
			want = "sprint"
		if _mount_sprite.animation != StringName(want):
			_mount_sprite.play(want)
		var cam := MapSplit.near_camera(get_viewport().get_camera_3d(), global_position)
		var right := cam.global_basis.x if cam != null else Vector3.RIGHT
		_mount_sprite.flip_h = face_dir.dot(right) < -0.1


## Squash on landing, stretch on take-off and when curling up, settling back
## (Player._juice's numbers, in map units). Presentation only.
var _giant := 1.0  # Remix mode's giants: how big they're drawn now


func _juice(delta: float) -> void:
	_dust_t -= delta
	var hs := Vector2(velocity.x, velocity.z).length()
	if grounded() and carrier == null and hs > RUN * 0.85 and _dust_t <= 0.0:  # running: dust behind you (as the levels)
		Vfx.spawn("dust_run", feet_at(), color)
		_dust_t = 0.16
	if wall_normal != Vector3.ZERO:  # sliding down a wall: dust scraped off it, and the scrape (as the levels)
		if not _seen_wall:
			_squash = Vector2(0.86, 1.12)
			_dust_t = 0.0
			_wall_fx_n = 0
		if _dust_t <= 0.0 and velocity.y < -60.0 * MAP_SCALE:
			Vfx.spawn("dust_run", global_position - wall_normal * 0.3 + Vector3(0, 0.1, 0), color, {scale = 0.7})
			_wall_fx_n += 1
			if _wall_fx_n % 2 == 1:
				Sfx.play(&"wall_slide", global_position, 1.0, false)
			_dust_t = 0.11
	_seen_wall = wall_normal != Vector3.ZERO
	if land_t > _seen_land + 0.01 and _seen_vy < -250.0 * MAP_SCALE:
		var k := clampf(-_seen_vy / HARD_LAND_SPEED, 0.3, 1.0)
		_squash = Vector2(1.0 + 0.38 * k, 1.0 - 0.32 * k)
	elif velocity.y > _seen_vy + 350.0 * MAP_SCALE and velocity.y > 300.0 * MAP_SCALE and carrier == null:
		_squash = Vector2(0.76, 1.26)
	if air_roll and not _seen_air_roll:
		_squash = Vector2(1.18, 0.84)
	_seen_air_roll = air_roll
	_seen_land = land_t
	_seen_vy = velocity.y
	_squash = _squash.lerp(Vector2.ONE, 1.0 - DetMath.exp(-13.0 * delta))


func _place_hat(direction: String) -> void:
	var solid := rig != null and hat >= 0 and Hats.three_d()  # a 3D figure, and 3D hats on: the model, not the flat sprite
	if rig != null and rig.hat != (hat if solid else -1):
		rig.set_hat(hat if solid else -1)
	hat_sprite.visible = hat >= 0 and not solid
	if hat < 0 or not hat_sprite.visible:
		return
	var parts := String(sprite.animation).rsplit("_", true, 1)
	if parts.size() != 2:
		return
	var head := Hats.head_map(direction, parts[0], sprite.frame)
	var anchor := Hats.anchor(hat) - Hats.tweak(hat, "map")  # (a few sit better nudged by hand)
	var flip := -1.0 if sprite.flip_h else 1.0
	hat_sprite.position.x = (head.x - 36.0 + 12.0 - anchor.x) * PX * flip
	hat_sprite.position.y = (42.0 - head.y + anchor.y - 12.0) * PX
	hat_sprite.flip_h = sprite.flip_h
	hat_sprite.rotation.z = deg_to_rad(head.z) * flip


func set_stack_nameplate(members: Array[MapPlayer], anchor_y: float) -> void:
	stack_name_anchor_y = anchor_y
	if members.size() == 1 and members[0] == self:  # (on their own, called the same as last tick: nothing to write again)
		var called := Session.tag_of(slot)
		var tint := Session.look_color(color)
		if called == _solo_name and tint == _solo_tint and tag.text == called and stack_name_signature == _solo_sign:
			tag.visible = true
			tag.position.y = anchor_y
			return
		_solo_name = called
		_solo_tint = tint
		_solo_sign = "%s:%s" % [called, tint.to_html()]
	var names: Array[String] = []
	var signature_parts: Array[String] = []
	for member in members:
		var name := Session.tag_of(member.slot)
		names.append(name)
		signature_parts.append("%s:%s" % [name, Session.look_color(member.color).to_html()])  # (a look can change its colour)
	tag.text = " + ".join(names)
	tag.visible = members.size() <= 1
	tag.position.y = anchor_y
	for member in members:
		member.tag.visible = members.size() <= 1

	var signature := "|".join(signature_parts)
	if signature == stack_name_signature:
		return
	stack_names = []
	stack_name_signature = signature
	if members.size() <= 1:
		return

	var tokens: Array[Dictionary] = []
	for i in members.size():
		if i > 0:
			tokens.append({"text": " + ", "color": Color.BLACK, "outline": Color.WHITE, "outline_size": 4})
		var member := members[i]
		var tint := Session.look_color(member.color)
		tokens.append({"text": names[i], "color": tint,  # (a black look's name: white round it, or it can't be read)
			"outline": Color.WHITE if tint.get_luminance() < 0.12 else Color.BLACK, "outline_size": tag.outline_size})
	stack_names = tokens


## Idle dances on the map too (Player._idle_dance's): stand still long enough - a Dancer bot soon - and
## it bounces, sways and spins on the beat. Presentation only.
var _idle_t := 0.0


func _idle_dance(delta: float, state: String) -> void:
	var which := -1
	if dance != "":  # (danced by hand: the figure's own dance, else one of the idle moves)
		which = maxi(Player.MOVES.find(dance), 0)
		if Player.MOVES.find(dance) < 0 and (rig != null or _dancing != ""):
			return
	var still := state == "idle" and carrier == null and carried == null and beam_k <= 0.0 and input.held == 0 		and absf(input.move_x) < 0.2 and absf(input.move_y) < 0.2
	if which < 0 and (not still or not bool(Session.settings.get("idle_dances", true))):
		_idle_t = 0.0
		return
	if which < 0:
		_idle_t += delta
		var wait := Player.DANCER_WAIT if bot_traits & BotBrain.DANCER != 0 and _is_bot() else Player.IDLE_WAIT
		if _idle_t < wait:
			return
		which = int((_idle_t - wait) / Player.EMOTE_LEN) % 3
	var t := float(Engine.get_physics_frames()) / 60.0
	match which:
		0:  # a bounce on the beat, turning one way then the other
			var low := 1.0 - absf(DetMath.sin(t * 5.5))
			sprite.scale = Vector3(sprite.scale.x * (1.0 + 0.16 * low), sprite.scale.y * (1.0 - 0.2 * low), sprite.scale.z)
			if rig != null:
				rig.rotation.y += 0.6 if int(t * 2.75) % 2 == 0 else -0.6
		1:  # a sway from side to side
			sprite.rotation.z = DetMath.sin(t * 6.0) * 0.22
		2:  # a pirouette
			if rig != null:
				rig.rotation.y += fmod(t * 4.0, TAU)
			else:
				sprite.scale = Vector3(sprite.scale.x * DetMath.cos(t * 4.0), sprite.scale.y, sprite.scale.z)


## A dance, or the cheer over a find, on the 2D figure: the island's sheet has no room for them, so the level sheet's
## (facing the camera) stands in for it while they last. Presentation only.
var _dance_view: Sprite3D
var _dancing := ""
var _dance_frame := 0


func _show_dance() -> void:
	if dance == "" and cheer_t <= 0.0 and _dancing == "":
		return
	var was := _dancing
	_dancing = ""
	var t := 0.0
	if rig == null and grounded() and not bubble and not praying and dive_pose == "" and mount == "" and carrier == null and carried == null:
		if dance.begins_with("dance_"):
			_dancing = dance
			t = float(Engine.get_physics_frames()) / 60.0
		elif cheer_t > 0.0:
			_dancing = "dance_cheer"
			t = CHEER_TIME - cheer_t
	if _dancing != "" and not SpriteLibrary.frames().has_animation(_dancing):
		_dancing = ""
	if _dancing == "":
		if was != "":
			_dance_view.visible = false
			sprite.layers = 1 if rig == null else 0
		return
	var tall := DetMath.cos(deg_to_rad(SPRITE_PITCH))  # (as the 3D figure: not foreshortened, so less of the stretch)
	if _dance_view == null:
		_dance_view = Sprite3D.new()
		_dance_view.name = "Dance"
		_dance_view.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_dance_view.shaded = false
		_dance_view.pixel_size = PX / SpriteLibrary.sheet_scale()
		_dance_view.scale = Vector3(1.0, tall, 1.0)
		_dance_view.position = RIG_AT + Vector3(0, (SpriteLibrary.FEET_ROW - SpriteLibrary.FRAME * 0.5) * PX * tall, 0)
		_dance_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		sprite.add_child(_dance_view)
	var sf := SpriteLibrary.frames()
	_dance_frame = int(t * sf.get_animation_speed(_dancing)) % maxi(sf.get_frame_count(_dancing), 1)
	_dance_view.texture = sf.get_frame_texture(_dancing, _dance_frame)
	_dance_view.material_override = SpriteLibrary.material_3d_level(color, costume)
	_dance_view.modulate = sprite.modulate
	_dance_view.visible = true
	sprite.layers = 0
	if hat >= 0 and hat_sprite.visible:  # (the hat on the dancing head)
		var head := Hats.head_2d(StringName(_dancing), _dance_frame)
		var anchor := Hats.anchor(hat) - Hats.tweak(hat, "map")
		hat_sprite.position.x = (head.x - SpriteLibrary.FRAME * 0.5 + 12.0 - anchor.x) * PX
		hat_sprite.position.y = RIG_AT.y + ((SpriteLibrary.FEET_ROW - head.y) * tall + anchor.y - 12.0) * PX
		hat_sprite.rotation.z = deg_to_rad(head.z)


## The pose the 2D figure shows: [animation, frame, facing the camera] (what it wears goes on it: PowerLooks).
func shown_pose() -> Array:
	if _dancing != "":
		return [_dancing, _dance_frame, true]
	return [String(sprite.animation).rsplit("_", true, 1)[0], sprite.frame, false]


## Starts a dance (the dance wheel's pick). False when you can't now (in the air, carried, riding, out).
func start_dance(kind: String) -> bool:
	if not grounded() or bubble or out or carrier != null or mount != "" or kind == "":
		return false
	dance = kind
	dance_t = Player.DANCE_TIME
	if not _is_bot():
		Achievements.add("dances")
	return true


## A bot's player (its roster entry's device): no little UI cues for what it presses.
func _is_bot() -> bool:
	for r: Dictionary in Session.roster:
		if int(r.get("slot", -1)) == slot:
			return BotBrain.is_bot(int(r.get("device", 0)))
	return false
