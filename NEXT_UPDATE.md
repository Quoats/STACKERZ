# Next update: the spec

The user's notes for the next update (2026-10-18), rewritten and confirmed. Every
item is green-lit, including the suggestions marked *(suggestion)*. Build order is
at the bottom; tick items off as they land.

## 1. Fixes and polish

- [x] **Hats in the lobby:** the hat you pick shows on your character in the lobby
  preview, like it does in levels and on the map.
- [x] **Power-up stacking:** today a second power-up overwrites the first. Movement
  power-ups whose effects don't overlap (double/triple jump, speed, spring shoes,
  moon boots, spurs, parrot, wings...) **stack**: you keep all of them. Power-ups
  that use the same button (lasso, sun disc, blaster, cutlass, bubble blaster, bow:
  the "spin" weapons) replace each other. A hit takes the most recent one first.
- [x] **Sprouts follow evenly:** rescued sprouts spread out in a tidy line behind
  their player instead of bunching up and cluttering the screen.
- [x] **World map collisions:** players can't walk or clip slightly into pipes,
  level pedestals, houses, props or each other's spots on the 2.5D map.

## 2. Settings and controls

- [x] **Rebind controls:** a Settings page where each keyboard/mouse player and each
  controller can remap every action, with reset to defaults. Saved per device.
- [x] **PvP toggle (friendly fire):** PvP is always part of the game, but players
  only hurt each other while it's on: stomps, spins, pounds, throws and power-up
  shots then knock other players back or out.
- [x] **No collision toggle:** players pass through each other: no standing on
  heads, no side pushing.

## 3. PvP and Battle mode

- [x] **PvP revamp:** works with the existing controls. Clear hit feedback,
  knockback, a short invincibility after a hit, knock-out counts.
- [x] **Battle mode:** a fleshed-out versus mode with all the power-ups and items:
  item boxes that spawn power-ups, arenas, stock or timed rules, a scoreboard.

## 4. World map and progression

- [x] **Separate wallets:** every player has their own coins, in levels, on the map
  and in the shop (replaces the shared bank).
- [x] **Coin shop:** spend your coins on cosmetics (hats, colours, extras),
  power-ups for your storage and other items. A shop on the maps and in the lobby.
- [x] **Power-up storage menu (NSMB style):** open your stored power-ups on the map
  and pick one to start the next level with.
- [x] **Toad houses (NSMBW style):** map houses with a quick game for a prize:
  pick-a-chest / slots for power-ups, a 1-up house, minigame houses.
- [x] **New-world cutscenes:** the first time you reach a world, the camera sweeps
  over its map, the world's name comes up, and its boss gets a teaser. Skippable.
- [x] **Secret level:** unlocks once every campaign medal is found.
- [x] **Hidden easter eggs and cosmetics:** secret hats/cosmetics hidden in levels,
  plus easter eggs.
- [x] **Speedrun mode:** timer starts on the first input, per-level splits in a world
  run, best times per level and world, quick restart, and a **ghost of your best
  run** (the sim replays exactly from inputs).

## 5. Mechanics, rides and power-ups

- [x] **Swimming:** real underwater swimming for everyone (strokes with jump, water
  physics), with a swimmable water tile separate from the deadly liquids.
- [x] **Bubble Blaster** power-up: bubbles trap enemies and float them away, and
  work as bouncy platforms.
- [x] **Bow and arrow** power-up: arrows in an arc that hit enemies, targets, switches.
- [ ] **Motorcycle** ride (City).
- [ ] **Mini monster trucks** ride (Monster Truck world).

## 6. Worlds

Each new world gets: theme art, music + ambience, enemies, 4 levels, a map, a boss.

- [ ] **Spooky Hollow expansion (cemetery):** more levels, **zombies** (and more
  enemies fleshed out), and a second boss: the **Witch** with potions.
- [ ] **Sherwood Forest** (forest + archery combined): bow power-up, archery
  accuracy minigame. *(suggestion: bandits, boars, a Sheriff boss)*
- [ ] **Ocean** (underwater, swimming): fish, eels, pufferfish, jellyfish; boss
  *Giant Kraken*.
- [ ] **Candy Land:** gumdrops, candy-cane hoppers, gummy bears; boss
  *Gingerbread King*.
- [ ] **Dinosaur world:** raptors, pterodactyls, charging triceratops; boss *T-Rex*.
- [ ] **Mount Olympus & the Coliseum:** gladiators, lions, chariots; boss **Zeus in
  a cloud, shooting lightning birds**. Gladiator waves minigame.
- [ ] **Demon world:** imps, hellhounds, fire spirits; boss *Demon Lord*.
- [ ] **City:** motorcycle ride, robbers, traffic, rooftops; boss *Mob Boss in an
  armoured van*.
- [ ] **Robot Factory** (the sci-fi world): robots, laser turrets, drones, conveyor
  belts; boss *Mega Robot*. Laser tag lives here.
- [ ] **Monster Truck world:** dirt derby, ramps, rideable mini trucks; boss **Big
  Monster Truck**.

## 7. Minigames

- [x] **The Floor Is Lava, revamped:** a climbing race. Lava rises steadily up a
  tall level of platforms; last one above it (or first to the top) wins.
- [x] **Dodgeball:** better ball physics (bounces, arcs, rolling, spin).
- [x] **Hot Potato Tag:** "it" holds a ticking bomb and passes it by touch.
- [x] **Gladiator waves:** survive waves of enemies in the Coliseum.
- [x] **Laser Tag:** shoot each other in a maze arena for points.
- [ ] **Archery accuracy:** shoot targets (fixed, moving, far) for points.
- [x] **Racing:** race across a course (on rides too).
- [x] **Rugby:** two teams carry/throw a ball into the other end zone.
- [ ] *(suggestion)* **Monster Truck Derby:** smash each other in mini trucks.

## Build order

1. Fixes: hats, power stacking, sprouts, map clipping.
2. Settings: rebinding, PvP toggle, no collision.
3. PvP revamp and Battle mode.
4. Wallets, coin shop, storage menu, Toad houses.
5. Cutscenes, secret level, easter eggs, speedrun mode.
6. Minigames.
7. Swimming, Bubble Blaster, bow, motorcycle, mini trucks.
8. Spooky Hollow expansion, Sherwood Forest.
9. Ocean, Candy Land, Dinosaur, Olympus & Coliseum.
10. Demon, City, Robot Factory, Monster Truck.
11. Tests, README, screenshots.

Rules that hold throughout: deterministic sim (new state into `World.state_values()`
and `Entity.snapshot()`), generated original art and sound, online play keeps
working, don't re-run the `build_*` scripts over editor edits.

## 7. World map movement: 1:1 with the levels

Kiro's `.kiro/3D_MOVEMENT_*.md` docs are the design checklist. The numbers below
were checked against the code (several in the docs were off).

- [x] **Same timings as the levels:** accel/decel/air control (2D lerp factors
  0.18 / 0.35 / 0.12 per tick = exponential rates ~11.9 / 25.8 / 7.7 per second;
  the map uses 14 / 18 / 6), jump buffer 0.15 s (map 0.12), chain window 0.2 s
  (map 0.28), spin 0.6 s (map 0.45), same airtime (2D ~0.9 s, map ~0.64 s), and
  the same 1 : 1.13 : 1.28 triple-jump steps.
- [x] **Same proportions:** walk is half of run in 2D (map: 4.6 vs 7.2), and jump
  height vs. run speed matches, all scaled by one factor to the map's size.
- [x] **Skid:** the rig already has a `skid` pose (levels). Add it to the map
  animations and play it when reversing at speed.
- [x] **16 directions:** the figures are rendered from the 3D rig at any angle
  (make_figures.py `MAP_DIRS`), so this means adding 8 angles. No blending or
  hand cleanup needed. Sheets go from 672 to 1344 px tall.
- [x] **Squash and stretch** on landings and pounds, timed like the levels.
- [x] **Air roll** reads clearly on the map.
- [x] Already done (docs said missing): carry and ride animations on the map.
- [ ] Swimming on the map: only if a map gets swimmable water (none do yet).
- [x] Tests: map_test checks matching speeds, airtime, chain heights and skid.

## 8. Player looks: one model, live materials, custom colours

Why: the 21 colours are 21 pre-rendered sprite sets (the map ones are ~58 MB of
video memory each, so up to ~700 MB with 12 players), and similar colours (Gold,
Yellow, Bronze, Brown) still read alike because they only differ in palette.

**Phase A: material sprites (also the low-spec "pixel mode")** - done 2026-10-25
- [x] The rig is rendered once, colour-free: light/shade, specular sheen, rim and
  outline, body part. One shared sheet instead of 21 per view.
- [x] Double the pixel resolution (level frames 128 -> 256 px, figure ~60 -> ~120 px,
  drawn at the same size in game): more pixels for shading and metal.
- [x] A player-look shader colours it live from a **look**: base colour, metallic,
  roughness, emissive. Metallic = dark shadows, hard sheen, tinted highlights;
  roughness = how sharp/wide the sheen is; emissive = glows (with the levels' bloom).
  Same shader for level sprites and map billboards, so they always match.
- [x] The 21 colours become built-in presets (Gold/Silver/Bronze/Rose Gold as metals).
- [x] **Look editor** in the lobby: colour wheel + metallic / roughness / emissive
  sliders, live preview, name and save your own looks (per machine), pick from
  presets or your saved ones. Online, each player's look syncs with the roster.
- [x] Name tags, HUD cards, trails etc. take the look's colour.

**Phase B: live 3D rig (high-definition mode)** - done 2026-10-25
- [x] The same mannequin built live in Godot (capsule limbs on a joint hierarchy,
  the Python poses ported), toon-shaded with an outline, using the look as its
  material. Real 3D on the world map; in levels each player is drawn through a
  small viewport, lit by the level's lights.
- [x] Auto fallback: measures frame time when a match starts and switches anyone
  who can't keep up to Phase A sprites (plus a Settings override).
- As built: poses aren't ported, they're exported (`assets/gen/rig.json` from
  make_figures, so rig and sprites can't drift); capsules are separate meshes,
  not a joint hierarchy. Levels: one shared SubViewport (`RigStage`, a 4x4 grid
  of 256 px cells), shown on each player's sprite; lit by the 2D lights after
  the fact, not inside the 3D view. Emissive doesn't bloom on the level rigs
  (the cell is LDR). Lobby, title and power menu still show sprites.

**Phase A as built** (2026-10-25; README "Player looks" has the user-facing side)
- Sheets: `assets/gen/chars/char_mat.png` (4096 x 1536, 256 px frames) and
  `sprites/mapchar_mat.png` (16 dirs). R = diffuse light, G = sheen stored as
  1 - (1 - half.n) * 8, B = 0.5 + 0.5 * n.y, A = class (0 empty, 85 rim, 170 ink,
  212 far limb, 255 body). make_figures writes their .import (lossless, no
  mipmaps, never VRAM-compressed). Atlas entries: `sheet`, `scale` (texels per
  game pixel), `w`/`h`/`heads` still in game pixels.
- `SpriteLibrary`: `frames()` / `map_frames()` (shared), `material_for(i)` /
  `material_3d(i)` (cached per look index, refreshed on `Session.look_changed`),
  `look_material(look)` (a fresh one), `dress(sprite, i)`, `crop(...)`,
  `portrait(i)` (baked on the CPU by a port of the shader's texel function).
- Palette uniforms are **sRGB** for both shaders: Godot converts them (and, with
  HDR 2D, a canvas item's output) itself; linear values came out doubly dark.
- `ShaderMaterial.duplicate()` on these code-made materials wipes the original's
  parameters (Godot 4.7): always build a new one (`look_material`).
- Looks: `Session.look(i)` / `look_color(i)` / `look_name(i)`; COLORS stays the 21
  presets. A player's own look gets the first free index past the presets
  (`Net._free_look_index`, per lobby entry, so slots shifting doesn't move it);
  lobby and roster entries carry `look`, and `Session.sync_looks` writes them into
  `custom_looks` on every machine (lobby state, round start). Net PROTOCOL 4.
- Look editor: `scripts/ui/look_editor.gd`, opened from the lobby (LT / C / the
  card's Look button) on its own CanvasLayer; `Net.lobby_look(device, look or
  {preset = i})` on close. Capture modes `looks`, `map_looks`, `look_editor`.
