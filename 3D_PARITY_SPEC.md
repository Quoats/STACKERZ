# 3D world parity spec (2026-11-23)

Goal: the 3D world map plays 1:1 like a 2D level. Later, full 3D levels will play the same way, and a
3D level can still lead into a 2D one. Everything below must stay lockstep-safe for online play:
simulation only, no randomness, no clock, and every new piece of state goes into `state_values()`.

## Where it stands

| Area | 2D levels | 3D map now |
|---|---|---|
| Player code | `game/player.gd` (2,150 lines) | `map/map_player.gd` (1,235 lines), same tuning numbers scaled by MAP_SCALE |
| Enemies | 44 types, each its own script with its own AI | the same 44 types, sorted into 15 shared brains (`map/map_enemies.gd`) |
| Hazards | cannon, fire bar, saw | there (`map/map_things.gd`) |
| Power-ups | 20+, each doing something | held and shown, but only Star does anything |

## 1. Player moveset

Already 1:1 on the map:
- walk and run speed curves;
- jump, variable jump height, coyote time, jump buffer;
- the triple-jump chain;
- wall slide and wall jump;
- crouch, crawl, slide;
- roll, roll jump, bonk;
- air roll;
- spin;
- ground pound and pound jump;
- stepping up small ledges;
- stacking and throwing friends.

Missing (port these):

| Move | 2D source | Port plan |
|---|---|---|
| Hurt: dizzy and blink | `Player.knock_t`, `dizzy_t`, invulnerability blink | Same timers on MapPlayer; blink the billboard and the 3D figure while invulnerable |
| Lift and throw rocks and pots | `prop.gd`, `World._lift_prop` | Map props from the builder's decor; reuse the throw numbers scaled; dotted arc as in 2D |
| Swimming | `Player._swim_physics`, `_swim_stroke` | Map water cells: sink slowly, Jump strokes, leap out at the surface. Today map water only respawns you |
| Ladders | `Player._ladder_step` | A ladder map cell; needs a map-editor tile |
| Knock-out bubble and lives | `World._bubble_up`, `_update_bubbles` | Optional: the map respawns you at the nearest stop today. Decide whether the map should use lives |
| Mounts (lizard, bat, saucer, turtle, yak, horse) | `Player.mount_on`, `_mount_air` | Spec only for now: they need 3D riding animation. Do this with full 3D levels |

## 2. Power-ups (spec: port them all)

Movement power-ups only change numbers, so they port directly:

| Power-up | Effect to copy | Notes |
|---|---|---|
| speed | run speed x SPEED_MULT | MapPlayer has no multiplier yet |
| jump | jump x JUMP_MULT | |
| triple_jump, wings | one more air jump each; wings also glide (hold Jump while falling) | `Player.max_jumps`, `_gliding` |
| moon_boots | lower gravity and fall cap, higher jump | `grav_mult`, `MOON_*` |
| claws | grab any wall, climb it, kick off it repeatedly | `can_wall_jump`, `_update_wall` |
| jetpack | hold Jump with jumps spent to fly up while fuel lasts | `_jetpack` |
| spurs | dash | `dash_t` |
| magnet | coins nearby fly to you | map coins are things in `map_things.gd` |
| ankh | instead of a knock-out, back to the last safe ground | `_ankh_save`; the map's `last_safe` exists |
| parrot | (check the 2D effect) | |
| star | already works | |

Weapons (the Spin button) fire things, so each needs a 3D projectile. One shared projectile system
in `map_enemies.gd` (it already has `shots`) can carry all of them:

| Weapon | 3D version |
|---|---|
| fire_flower | a bouncing fireball along the facing direction |
| blaster | a fast straight laser |
| bow | an arrow arc (the same lift as 2D) |
| hammer | a high arc |
| sun_disc | a boomerang that comes back |
| bubbles | a slow bubble that traps an enemy |
| lasso | a rope ray: knocks out the first enemy in reach, or pulls a friend to you |
| cutlass | a wider, longer spin hit |

Each one hits enemies with the same rules as 2D's `Enemy.hit(how)`: what each enemy type shrugs off,
what knocks it out, and what bosses take.

## 3. Enemies

### Facing (the visible bug)

`MapEnemies.tick` sets `flip_h = dir.x > 0`, which is the world's x axis. The billboard faces the
camera, and the camera turns, so from most angles an enemy faces the wrong way. Fix:
- flip by which side of the camera's view the enemy is heading to: `dir` dotted with the camera's right
  vector;
- it's presentation only, so each machine flips by its own camera;
- every brain that targets a player (chase, charge, shoot, dive, mole, blink, ghost, bosses) turns
  `dir` toward that player while winding up and attacking, not only while moving, so it always looks at
  who it's attacking;
- the same for idle shooters: they face their target between shots.

### Hits, made 1:1 with 2D

2D enemies take `stomp`, `spin`, `pound`, `throw`, `roll`, `shell`, `star`, `bump` and the weapons, each
type with its own rules. Today the map checks a flat circle against the player's feet. Changes:
- each foe gets a hit box (radius and height) from its 2D sprite's size, not one shared `reach`;
- the spin's reach and height match 2D's spin box, scaled;
- **pound shock**: landing a pound bumps nearby enemies over and opens cages and chests, as in
  `World._pound_shock`. Missing on the map;
- **bump from below**: a block hit from below knocks over what's standing on it. Needs map blocks;
- thrown friends and thrown props hit on contact, along their path;
- a kicked shell and a sliding pile hit other foes (exists) and players (check);
- enemies that are stunned or piled can be picked up and thrown, if 2D allows it for that type.

### AI made closer to 2D, per type

**Done (2026-11-24).** Items 1-5 below are ported: the shooters' tells and lead (`MapEnemies._shooter`,
`TELLS`, `LEAD`), the bandit's level-only straight shot, the plant's cycle (`_plant`), the drake's spit,
the dropper (`_dropper`), the charger (`_charge`, `_wall_ahead`), the werewolf (`_werewolf`, and a spin's
shove), hoppers, splitters (halves with `grace`) and tumbleweeds (`_hop`). Every boss runs its level
script's states in `map/map_bosses.gd` (`MapBosses.think`, `touch`, `take_hit`), with the arena replaced
by the boss's home: it wakes within `WAKE`, keeps within `ARENA`, and the arena's edge counts as a wall.
Differences from 2D, on purpose:
- El Toro and the Frost Golem are also dazed (shorter) when a charge runs out (`CHARGE_MAX`), since a map
  may have no wall to slam into.
- The Sky Dragon's back isn't a platform you stand on: you bounce on it, and pounds there count
  (`_pound_back`, `SYNC_POUND_WINDOW`). Riding it waits for moving platforms in full 3D levels.
- A pound landing right by the Skeleton King's pile counts as a pound on it.
- Fire rain, icicles and ghost fire fall over the arena's long axis in two staggered lines.

The 15 shared brains were a simplification. In this order:
1. **Shooters** (thrower, bandit, cobra, plant, drake, dropper): wind-up animation, then the shot;
   aim leads the target slightly, as in 2D.
2. **Charger and werewolf**: wind up facing the target, charge in a straight line, skid and turn.
3. **Hoppers and splitters**: hop toward the nearest player when one is near.
4. **Ghost**: already copies 2D (moves only while your back is turned); make "your back" mean your
   facing as seen in 3D (it uses `face_dir` now, which is fine).
5. **Bosses**: their 2D attack patterns (each boss script's states), scaled. The biggest single job.

## 4. Full 3D levels later

- A 3D level would be a map-format file played with the same MapPlayer and MapEnemies, but with a goal,
  checkpoints and the level's own rules (lives, crowns), the way `World` does them in 2D.
- A pipe or door in it can lead to a 2D level (the map already does that) and back to the same spot.
- The 2D level editor's entity list becomes the shared catalog for both; each entity needs a 3D
  version, or a "2D only" flag the 3D editor hides.

## Order of work

1. Enemy facing, and facing the target while attacking.
2. Per-type hit boxes, the spin box, pound shock.
3. Movement power-ups, dizzy and blink.
4. Swimming, then lifting and throwing props.
5. Weapons, through one 3D projectile system.
6. Per-type AI, then bosses. (done)
7. Mounts and ladders, with full 3D levels.

## Boss models (2026-11-24)

The nine bosses are live 3D models on the map when 3D models are on (`map/boss_model.gd`, the "models"
setting with `RigModel.wanted()`; `MapEnemies.set_models` swaps them, and RigModel.watch's slow-machine
fallback swaps them back to billboards). Presentation only: the billboard keeps running unseen (layers 0)
and the model copies its animation, blink and flashes. The regular enemies followed the same day
(`map/enemy_models.gd`, keyed by sprite sheet; `like`/`recolor`, `eyes` and `mark` shortcuts), with
`MapEnemies.MODEL_FAR` swapping far-off enemies back to billboards.

Each step gets tests in `map_test` and a check that `net_test` and `net_soak` still pass on the map.
