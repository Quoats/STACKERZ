class_name Tuning

## Every gameplay number lives here so feel can be tuned in one place.
## Values carried over from the original project unless noted.

# --- Movement (px, px/s, px/s^2) ---
const WALK_SPEED := 200.0
const RUN_SPEED := 400.0
const GRAVITY := 2000.0
const MAX_FALL := 1500.0
const GROUND_ACCEL := 0.18      # lerp factor per 60 Hz tick
const GROUND_DECEL := 0.35
const AIR_ACCEL := 0.12
const AIR_DECEL := 0.06
const STOP_SPEED := 15.0
const RUN_ANIM_SPEED := 250.0
const SKID_SPEED := 220.0       # reversing above this plays the skid animation

# --- Jumping ---
const JUMP_VELOCITY := -900.0
const JUMP_CUT := 0.5           # velocity multiplier when jump is released early
const MIN_JUMP_VELOCITY := -450.0
const JUMP_MIN_HOLD := 0.08     # jump can't be cut before this (protects quick taps)
const MAX_JUMPS := 2            # double jump is part of the base kit
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.15
const DROP_THROUGH_TIME := 0.25 # crouch + jump on a one-way platform

# --- Player body ---
const BODY_W := 28.0
const BODY_H := 40.0
const CROUCH_H := 24.0
const FEET_Y := 12.0            # feet are 12 px below the origin
const SPRITE_OFFSET := Vector2(0, -36)

# --- Crouch family (hold crouch on the ground) ---
const CRAWL_STICK := 0.25     # sideways stick (after the deadzone) that turns a crouch into a crawl
const CRAWL_SPEED := 160.0
const ROLL_SPEED := 240.0
const ROLL_TIME := 0.5
const RECOVER_TIME := 0.35
const SLIDE_FRICTION := 0.05
const ROLL_ENTRY_SPEED := 100.0  # was 200: a part-tilted pad stick runs slower than a keyboard
const ROLL_SLOPE_ACCEL := 1400.0 # rolling downhill: px/s^2 gained, times the slope's steepness (floor normal x)
const ROLL_SLOPE_MAX := 700.0
const ROLL_CARRY := 0.02         # how fast extra speed (slopes, boosts) bleeds off on the flat (lerp per tick)
const ROLL_BOOST := 150.0        # the roll button (C / LT) or RUN pressed mid-roll: this much faster, and the roll starts over...
const ROLL_BOOST_MAX := 600.0    # ...up to this on the flat (mash it to keep rolling, Odyssey style)
const ROLL_UPHILL_DRAG := 420.0  # rolling uphill: px/s^2 lost, times the slope's steepness...
const ROLL_STALL := 60.0         # ...and the roll gives out below this speed
const ROLL_BRAKE := 900.0        # stick held against the roll: px/s^2 of braking...
const ROLL_TURN_SPEED := 130.0   # ...until it swings round and rolls back the other way this fast
const ROLL_JUMP_VELOCITY := -720.0  # Jump mid-roll: a long, low leap (a ground jump is -900)...
const ROLL_JUMP_BOOST := 1.15    # ...forward speed x this (at least ROLL_SPEED)...
const ROLL_JUMP_MAX := 820.0     # ...up to this...
const ROLL_JUMP_TIME := 1.2      # ...kept through the air (no air drag) for up to this long
const ROLL_POUND_SPEED := 620.0  # the roll button (or RUN) held as a ground pound lands: straight into a roll this fast
const POUND_ROLL_WINDOW := 0.12  # (s after the landing it still counts)
const BONK_TIME := 1.0           # a roll into a medium enemy: you and it are both stunned this long...
const BONK_KNOCK := Vector2(220.0, -320.0)  # ...and you're knocked back off it like this
const ROLL_WALL_BONK := 216.0    # rolling at least this fast head-on into a solid wall bonks you too
const POUND_JUMP_WINDOW := 0.22  # Jump this soon after a ground pound lands...
const POUND_JUMP_VELOCITY := -1250.0  # ...springs you up this high (~390 px), air jump still to come
const AIR_ROLL_FALL := 1100.0     # air roll (C / LT in mid-air): the speed it dives at...
const AIR_ROLL_PULL := 5000.0     # ...reached this fast (px/s^2), so it stops a rise almost at once
const AIR_ROLL_STEER := 500.0     # px/s^2 the stick nudges you sideways while curled up
const SLIDE_ENTRY_SPEED := 50.0
const SLIDE_ATTACK_SPEED := 260.0  # sliding faster than this bowls enemies over like a roll

# --- Ground pound (down / crouch in mid-air) ---
const POUND_WINDUP := 0.2       # hang in the air, flipping, before the drop
const POUND_SPEED := 1500.0
const POUND_REACH := 110.0      # the landing bumps enemies / bounces players this far to each side
const POUND_BOUNCE := -480.0    # players caught in it get thrown up this hard
const POUND_HEAD_BOUNCE := -700.0  # pounding onto someone's head bounces you this high...
const SYNC_POUND_WINDOW := 0.25   # friends' pounds landing this close together (s) are in sync...
const SYNC_POUND_REACH := 200.0   # ...if they're this close side to side (px)...
const SYNC_POUND_STEP := 64.0     # ...and about level with each other
const SYNC_POUND_RADIUS := 360.0  # a synced pound knocks out every enemy this close (2 players)...
const SYNC_POUND_RADIUS_EACH := 70.0  # ...and this much further for every extra friend in it
const SLAB_REACH := 260.0         # a quake slab breaks to a synced pound landing this close to it
const DIZZY_TIME := 0.9         # ...and leaves them squashed flat this long

# --- Jump chain (Mario-style triple jump: three timed ground jumps in a row) ---
const CHAIN_WINDOW := 0.2       # land, then jump again within this to chain (the jump buffer adds 0.15 before)
const CHAIN_MIN_SPEED := 180.0  # moving at least this fast, the way you face (walking is 200)
const CHAIN_JUMP_2 := -1020.0   # ~260 px (a normal jump is ~202)
const CHAIN_JUMP_3 := -1150.0   # ~330 px, a cartwheel, and no air jump after it
const CHAIN_BOOST := 1.15       # third jump: forward speed x this (at least run speed)
const CARTWHEEL_TIME := 0.55

# --- Wall slide and wall jump (Mario style) ---
const WALL_SLIDE_SPEED := 200.0  # falling against a wall while pushing into it: slide down no faster than this...
const WALL_SLIDE_GRIP := 0.3     # ...eased to it this fast (lerp per tick)
const WALL_PUSH := 0.3           # how far the stick must push into the wall to hold on
const WALL_COYOTE := 0.1         # a wall jump still works this long after letting go of the wall
const WALL_JUMP_X := 360.0       # the kick off the wall: this fast away from it...
const WALL_JUMP_Y := -880.0      # ...and up (a ground jump is -900)
const WALL_JUMP_LOCK := 0.16     # no steering back toward the wall for this long after a kick

# --- The extra power-ups: Fire Flower, Hammer, Climbing Claws, Jetpack, Coin Magnet ---
const FIRE_SPEED := 520.0        # a fireball rolls ahead this fast...
const FIRE_DROP := 200.0         # ...thrown a little downward...
const FIRE_BOUNCE := -430.0      # ...and hops off the floor this hard
const FIRE_GRAVITY := 2600.0
const FIRE_LIFE := 1.6
const FIRE_MAX := 2              # fireballs out at once (each player)
const FIRE_COOLDOWN := 0.18
const HAMMER_VX := 300.0         # a hammer's toss: forward...
const HAMMER_VY := -820.0        # ...and up, a high arc
const HAMMER_GRAVITY := 2000.0
const HAMMER_MAX := 2
const HAMMER_COOLDOWN := 0.45
const CLAW_CLIMB := 170.0        # Climbing Claws: on a wall, holding up climbs this fast (down: 1.5x)
const JET_THRUST := 3600.0       # Jetpack: px/s^2 up while Jump is held...
const JET_MAX_RISE := -420.0     # ...up to this rising speed...
const JET_FUEL := 1.1            # ...for this long in all, refilled on the ground
const MAGNET_REACH := 260.0      # Coin Magnet: coins this close fly to you...
const MAGNET_SPEED := 900.0      # ...this fast

# --- Coin drop (the "coin_drop" rule): a hit knocks coins out, Sonic style ---
const COIN_DROP_MAX := 20        # coins knocked out by one hit at most (a quarter of the wallet, at least 3)
const COIN_DROP_SPEED := 340.0   # how hard they burst out
const COIN_DROP_LIFE := 5.0      # seconds before a loose coin blinks away
const COIN_DROP_GRACE := 0.35    # nobody can grab one for this long (so it can fly out first)

# --- Spin (Y / E) ---
const SPIN_TIME := 0.6          # one spin; hold SPIN to keep spinning (and floating down) as long as you like
const SPIN_HOLD_COOLDOWN := 0.25  # after letting go of a held spin, this long before the next
const SPIN_COOLDOWN := 0.8
const SPIN_HOP := -500.0
const GLIDE_FALL := 170.0       # Dragon Wings: gliding falls no faster than this
# --- the new worlds' power-ups ---
const LASSO_REACH := 340.0      # Lasso (spin): how far the rope reaches
const LASSO_COOLDOWN := 0.5
## Power-up attacks on a boss (Enemy.power_hit): each one that lands is only a chip - the boss flashes red -
## and this many chips make one real hit, so it takes a LOT of fireballs to beat a boss that way
## (Mario's fireballs on Bowser). Chips closer together than BOSS_CHIP_GAP ticks count once (its
## damage ticks, like Minecraft's), so a spray of shots can't melt it.
const BOSS_CHIPS := 8
## Spin attacks (not power-ups) on ordinary enemies, with the "spin_kills" rule off (the default): crowd
## control. Each spin is a red damage tick and a hard shove (not a throw), and it takes SPIN_HITS of them
## to knock one out: small, medium, big (Enemy.roll_tier). Power-up attacks still knock out in one.
const SPIN_HITS: Array[int] = [2, 3, 3]
## Hunting enemies (Enemy.hunting: Gladiator Waves, the "enemies_follow" rule, and the ghoul and the mummy
## always): they go for the nearest player, hop up onto platforms after them, jump walls and gaps in the
## way and drop off ledges to get at them below.
const HUNT_SPEED := 95.0     # px/s at least, while hunting
const HUNT_JUMP := 900.0     # a hop up: about three tiles
const HUNT_RANGE := 14       # tiles, in a level (Waves: the whole arena)
const SPIN_HIT_GAP := 21           # ticks: one spin counts once (it attacks for 0.3 s)
const SPIN_SHOVE_SPEED := 520.0    # px/s, away from the spinner, slowing to a stop...
const SPIN_SHOVE_TIME := 0.3       # ...over this long (dazed and harmless meanwhile)
## A roll into an enemy too big to bowl over: it's shoved back and stunned, more the faster you're rolling
## (your speed over ROLL_SPEED, between ROLL_HIT_MIN and ROLL_HIT_MAX times a spin's shove), and your roll
## loses ROLL_HIT_DRAG of its speed. A big one (the tripod, the crusher) takes a lighter shove and bonks you.
const ROLL_HIT_MIN := 0.6
const ROLL_HIT_MAX := 2.6
const ROLL_HIT_STUN := 0.7         # stunned this long (times the same factor) once the shove's done
const ROLL_HIT_DRAG := 0.45
const ROLL_HIT_BIG := 0.45         # a big enemy's share of the shove
const BOSS_CHIP_GAP := 12    # ticks (0.2 s)
const BOSS_CHIP_FLASH := 8   # ticks it shows red
const LASSO_PULL := 700.0       # a lassoed friend is yanked toward you this fast
const SPURS_SPEED := 820.0      # Spurs: RUN in mid-air dashes this fast...
const SPURS_TIME := 0.2         # ...for this long, once per jump
const CUTLASS_REACH := 1.9      # Cutlass: the spin's reach times this, and it beats anything
const PARROT_FLAPS := 3         # Parrot: this many extra flaps after your jumps...
const PARROT_FLAP := -560.0     # ...each this strong
const FAITH_SHOES := 1.1         # the Shoes of Peace (MapFaith): this much faster on your feet
const ANKH_INVULN := 2.0        # Ankh: saved from a knock-out / pit, back on solid ground, blinking
const DISC_SPEED := 760.0       # Sun Disc (spin): flies out...
const DISC_OUT := 0.42          # ...this long, then comes back to you
const BLASTER_SPEED := 1350.0   # Blaster (spin): a bolt this fast...
const BLASTER_LIFE := 0.65      # ...for this long
const BLASTER_COOLDOWN := 0.22
const BUBBLE_SHOT_SPEED := 520.0  # Bubble Blaster (spin): a bubble puffs out this fast...
const BUBBLE_DRAG := 900.0      # ...slowing by this much a second...
const BUBBLE_RISE := 70.0       # ...then drifting up this fast
const BUBBLE_LIFE := 6.0        # an empty bubble pops after this long...
const BUBBLE_HOLD := 5.0        # ...one with an enemy inside lets it out after this long
const BUBBLE_BOUNCES := 3       # landing on an empty bubble bounces you; this many, then it pops
const BUBBLE_BOUNCE := -1350.0
const BUBBLE_BOUNCE_HELD := -1650.0  # (holding jump)
const BUBBLE_COOLDOWN := 0.45
const BUBBLE_MAX := 3           # bubbles one player can have out at once
const ARROW_SPEED := 980.0      # Bow (spin): an arrow flies out this fast...
const ARROW_LIFT := -240.0      # ...rising this fast at first (an arc)...
const ARROW_LIFT_UP := -620.0   # ...or this fast holding up (a lob)
const ARROW_GRAVITY := 1300.0
const ARROW_STICK := 0.6        # stuck in a wall (or a target) this long
const BOW_COOLDOWN := 0.4
const MOON_GRAVITY := 0.5       # Moon Boots: gravity times this...
const MOON_JUMP := 0.8          # ...jumps times this (higher and floatier all the same)
const MOON_FALL := 0.55         # ...and the fall cap times this
const SPIN_MAX_FALL := 220.0    # new: spinning in the air slows your fall, NSMBW style
const SPIN_TURNS_PER_SEC := 2.4

# --- Stacking / carrying ---
const HEAD_OFFSET := Vector2(0, -36)
const HEAD_LAND_GRACE := 0.12   # window to bounce off a head instead of riding it
const HEAD_BOUNCE := -950.0     # was -700: jumping off a friend should beat a solo jump
const RIDE_JUMP := -950.0       # (2-tower + ride jump + double jump reaches ~7 tiles)
const DISMOUNT := Vector2(150, -300)
const GRAB_RANGE := 65.0
const AIR_GRAB_RANGE := 100.0   # grabbing from mid-air reaches further: lining up a jump is hard
const THROW := Vector2(1100, -700)
const TOWER_THROW := Vector2(600, -800)
const THROW_UP := Vector2(220, -1150)  # holding up while throwing: high, for ledges (and dragons)
# Passing: a throw aims at a friend ahead holding GRAB ("hands up"), who catches it.
const PASS_RANGE := 900.0       # how far a pass can go
const PASS_SPEED := 1100.0      # flight time = distance / this...
const PASS_TIME_MIN := 0.3      # ...kept between these (s)
const PASS_TIME_MAX := 0.8
const PASS_LEAD := 0.6          # aim this share of where a moving catcher is heading
const PASS_MAX_SPEED := 1800.0
const PASS_DROP_MAX := 160.0     # a falling catcher is assumed to drop no further than this (they land)
const CATCH_RANGE := 90.0       # a thrown friend this close to someone holding GRAB gets caught
const CATCH_COOLDOWN := 0.15    # after a catch, before you can throw again
const TOWER_THROW_STEP := -50.0 # each higher player gets extra lift so they fan out
const PICKUP_COOLDOWN := 0.4
const THROW_COOLDOWN := 0.5
const TOWER_THROW_COOLDOWN := 1.0
const CLIMB_TIME := 0.35        # tall stacks: picked-up player climbs to the top
const SNAP_TIME := 0.08
const CARRY_WEIGHT := 0.1       # jump power lost per player stacked on you past the first (one rides free)
const CARRY_WEIGHT_MIN := 0.4   # the weakest a tall stack makes your jump

# --- Player vs player ---
const PUSH_SHARE := 0.7         # how much horizontal velocity is shared on a bump

# --- Power-ups (seconds / multipliers) ---
const STAR_TIME := 8.0
const MAX_POWERS := 4           # power-ups you can hold at once (movement ones stack; each hit costs one)
const MAX_TWINS := 4            # Twin Berry: copies of you at once (World.add_twin)
const TWIN_OFFSCREEN := 3.0     # ...a copy left off the screen this long pops
const TWIN_GAP := 40.0          # ...and each new one appears this far beside you (or the last copy)

# --- PvP (the "pvp" rule, and Battle) ---
const PVP_KNOCK_X := 520.0      # a hit knocks you this fast sideways (times the attack's strength)...
const PVP_KNOCK_Y := -480.0     # ...and up
const PVP_KNOCK_TIME := 0.35    # ...and you can't steer for this long
const PVP_INVULN := 1.0         # then you blink this long
const PVP_KO_CREDIT := 4.0      # knocked out within this long of a hit: it's the hitter's KO
const HURT_INVULN := 1.5
const DEATH_TIME := 1.3          # popped by an enemy -> respawn delay
const PIT_TIME := 0.8            # fell in a pit / liquid -> respawn delay
const SPEED_MULT := 1.35
const JUMP_MULT := 1.2

# --- Mounts (one per world theme: scripts/entities/mount.gd) ---
const MOUNT_RAISE := 28.0       # the rider sits this high: the body grows by it
const MOUNT_HOP := -650.0       # GRAB hops you off...
const MOUNT_HOP_BACK := 220.0   # ...backwards, so you land beside it
const MOUNT_WALK := 0.8         # a mount's own pace (no RUN): a little slower than on foot...
const MOUNT_SPRINT := 1.15      # ...and holding RUN it sprints, faster than you run
const LIZARD_JUMP := 1.08
const FLUTTER_TIME := 0.7       # lizard: hold jump while falling to flutter, this long per jump
const FLUTTER_RISE := -170.0
const YAK_SPEED := 1.15
const YAK_JUMP := 0.94
const RAM_SPEED := 330.0        # yak: faster than this rams through enemies and bricks (horse: enemies)
const BAT_FLAPS := 4            # bat: this many extra air jumps...
const BAT_FLAP := -640.0        # ...each this strong
const BAT_GLIDE := 170.0        # bat: holding jump caps the fall at this
const HORSE_SPEED := 1.3        # horse: the fastest mount (it rams enemies past RAM_SPEED too)...
const HORSE_JUMP := 1.05        # ...and leaps a little higher
const TURTLE_SINK := 6.0        # turtle: swims, its feet floating this deep under the surface (plus the bob)...
const TURTLE_SPRING := 10.0     # ...pulled there at this px/s per px of depth...
const TURTLE_DIVE := -300.0     # ...unless rising faster than this (a jump out)
const PADDLE_TIME := 3.0        # turtle knocked out from under you by a hit: you tread water this long, then sink...
const PADDLE_SINK := 12.0       # ...floating lower (feet this deep), still jumping off the water...
const PADDLE_SPEED := 0.7       # ...and swimming slower than you walk
# Swimming in water ("w" tiles; "~" liquids stay deadly)
const SWIM_PROBE := 24.0        # you swim while this far above your position (your chest) is in water
const SWIM_MAX_FALL := 160.0    # ...sinking no faster than this...
const SWIM_BRAKE := 6000.0      # diving in faster: the water slows you down at this px/s^2
const SWIM_STROKE := -400.0     # Jump in water: a stroke up (about two tiles), as often as you like
const SWIM_LEAP := -820.0       # Jump with open air just above: leap out
const SWIM_LEAP_ROOM := 52.0    # (how far above your chest counts as just above)
const SWIM_SPEED := 0.65        # moving in water, times your speed
## Swimming with a surface (Player._swim_physics): at the top you float, head out, and paddle along; hold
## Down to dive, then swim any way the stick points; let go and you hover there until you swim back up.
const SWIM_SURFACE_BAND := 30.0 # your chest this close under the surface (and not diving): you're at the top...
const SWIM_FLOAT := 10.0        # ...where you float with your chest this far under it...
const SWIM_FLOAT_SPRING := 9.0  # ...pulled back to it this hard (per second)
const SWIM_ACCEL := 1500.0      # px/s^2 your up / down speed changes by, underwater
const SWIM_DIVE_SPEED := 320.0  # holding down: diving this fast
const SWIM_UP_SPEED := 320.0    # holding up: swimming up this fast
const SWIM_RISE := 0.0          # letting go underwater: you hover where you are (swim back up yourself)
const SWIM_STROKE_SIDE := 240.0 # Jump underwater with the stick to the side: a push that way
const SWIM_RAISE := 30.0        # (presentation) a swimming sprite lies along its frame's feet: lifted this much
const CAMEL_HOPS := 2           # camel: this many air hops (one per hump); spikes don't hurt its feet
const SAUCER_HOVER := 1.6       # saucer: hold jump in the air to hover level this long per jump...
const SAUCER_BRAKE := 4000.0    # ...braking a fall at this px/s^2 (gravity is 2000)

# --- Terrain & level things (the editor's newer tiles and objects) ---
const CONVEYOR_SPEED := 150.0   # a belt carries whoever stands on it this fast
const BOUNCE_LAUNCH := -1250.0  # landing on a bounce block "N"...
const BOUNCE_HELD := -1550.0    # ...holding jump...
const BOUNCE_POUND := -1800.0   # ...or ground-pounding it
const CLIMB_SPEED := 230.0      # ladders: up / down
const CLIMB_SIDE := 140.0       # ...and sideways along a wide ladder
const LADDER_TOP_HOP := -480.0  # climbing off the top: a hop up onto the ledge
const BUMPER_SPEED := 820.0     # a bumper throws you away from its middle this fast
const FAN_LIFT := 3400.0        # px/s^2 a fan's wind pushes up (gravity is 2000)
const FAN_MAX_RISE := -520.0    # ...up to this rising speed

# --- Lives & bubbles (NSMBW rules; the "lives" setting turns them off) ---
const START_LIVES := 5          # each knock-out costs one; losing the last sits you out the level
const MAX_LIVES := 99
const COINS_PER_LIFE := 100     # every 100 coins: a 1-up for the whole team
const STOMP_1UP := 8            # the 8th stomp in a row without landing (and every one after) is a 1-up
const BUBBLE_SPEED := 280.0     # a bubble drifts toward the nearest player at up to this
const BUBBLE_STEER := 0.05      # lerp per tick toward that drift
## The one inside flies it like a plane (not inverted: push where you want to go): it turns toward the
## stick at BUBBLE_TURN, speeds up along where it's headed, and glides on after you let go.
const BUBBLE_FLY_SPEED := 430.0
const BUBBLE_TURN := 4.2        # rad/s at a full push
const BUBBLE_THRUST := 900.0    # px/s^2 toward full speed along the heading
const BUBBLE_GLIDE := 0.55      # let go: speed lost per second (a fraction, so it coasts a good while)
const BUBBLE_IDLE_DRIFT := 1.4  # left alone this long, it starts drifting to the nearest friend again
const BUBBLE_MIN_TIME := 0.6    # a fresh bubble can't be popped this soon
const BUBBLE_RADIUS := 42.0
const BUBBLE_POP_HOP := -520.0
const WIPE_TIME := 3.2          # the whole team down: "Too bad!" for this long, then retry or game over
const GAME_OVER_TIME := 4.0

# --- Session ---
const RESPAWN_INVULN := 1.5
const GOAL_COUNTDOWN := 10.0
const RESULTS_TIME := 4.0
const BOSS_INTRO := 3.2          # a boss arena's intro: everyone held while the boss shows off (Jump skips)
const BOSS_INTRO_SKIP := 0.6     # ...skippable after this long
const FALL_MARGIN := 200.0
