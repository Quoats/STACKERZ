# Hand-over: catching a new agent up (2026-10-18 - Updated)

Read this first, then `README.md` (the full reference: controls, editors, tools,
architecture). This file is the short version plus what changed most recently.

## The project

- **What:** "STACKERZ", a 1-12 player NSMBW-style co-op platformer. Couch co-op,
  plus online play (ENet host/join, delay-based lockstep).
- **Where:** `ProjectPlatformer/rebuild/` is the live project (Godot **4.7.2**,
  GDScript). The parent folder holds the old Kiro version: reference only, don't edit.
  This is **not** a git repo.
- **Run it:** `rebuild/play.bat` (sets `SDL_JOYSTICK_RAWINPUT=1` so more than 4
  Xbox pads work).
- **Who plays it:** the user and their little brothers. It does **not** need to be
  kid-friendly or fair.

## Rules that matter

1. **Deterministic sim.** Gameplay runs on input frames: no `randf`, no wall clock,
   no reading devices or windows in gameplay, no relying on node order. Any new
   gameplay state goes into `World.state_values()` (the desync hash), and entities add
   theirs through `Entity.snapshot()`. Map-scene state goes into `world_map.state_values()`.
   HUD and visual effects are presentation only and may use `_process` and `delta`.
2. **Generated assets only.** All art, sounds and the font come from Python scripts in
   `tools/` (`make_art.py` runs `make_sprites`, `make_map_art`, `make_figures`,
   `make_ui_icons`, `make_font` and `make_hud_icons`; sounds come from `make_sfx.py`).
   No downloaded or third-party assets.
3. **Content is data.** Levels are `levels/*.json` and maps are `maps/*.json`, both
   edited in the in-game Level Editor and World Editor. **Don't re-run**
   `build_levels.py` or `build_maps.py`: they overwrite in-editor edits and the remix
   passes. `w_4_*` levels and `maps/world_4.json` are the user's own work: leave them alone.
4. **Testing:** run `python tools/run_tests.py` after a change (it runs only the
   suites covering what changed). Run `--all` (~45 s, 8 suites) before handing a build
   back. For screenshots, use
   `godot --path . res://tests/capture.tscn -- <out dir> <what>`, where what is one of
   editor, world_editor, title, showcase, zoo, toasts, hud, `map:maps/x.json` or
   `stage:<level>:<x>`.
5. **New `class_name` scripts or new assets** need `godot --headless --path . --import`
   once before running from the command line.
6. **Editing gotcha:** the Bash tool mangles backslashes in heredocs. Write code with
   the Write/Edit tools, or put a small Python patch script in a quoted heredoc.
7. The user's feel numbers live in `scripts/core/tuning.gd`. Keep editor buttons going
   through `scripts/ui/editor_style.gd` (icons, high contrast, screen-reader names).

## Done recently (newest first)

### Session 2026-10-18 (Latest Updates):

- **Lobby animated background:** Added parallax scrolling background with 3 layers from game themes
  (meadow/frost/spooky, randomly chosen). Sky gradient transitions from dark to light blue,
  layers scroll at different speeds, semi-transparent with dark overlay to keep UI readable.
  Much more visually interesting than the solid blue background.
- **Lobby text wrap fix:** Level info label now wraps to 2 lines with `autowrap_mode` and
  1800px width constraint, preventing text cutoff on the right side (e.g. "Battle" was
  appearing as "Bat").
- **Lobby UI styled to match game:** Converted entire lobby to use the pixel font (`Hud.pixel_label`)
  instead of the generic font, matching the NSMBW-style aesthetic of the in-game HUD. All text
  (title, banners, player cards, settings, controls menu, help text) now uses the same crisp
  pixel font as the rest of the game with consistent Gold headings and color scheme.
- **6 new player colors added:** Added Teal, Gold, Maroon, Navy, Olive, and Magenta to the
  12 original colors, giving **18 cosmetic options total**. All colors adjusted for maximum
  visual distinction. Still max 12 player slots, just more color variety for lobby customization.
- **Controls rebinding in lobby:** Added a "Controls" button to the lobby's bottom bar
  (next to Settings and Achievements). Opens a device selector where you can choose
  Keyboard 1 (WASD), Keyboard 2 (Arrows/Numpad), or any joined gamepad to rebind its
  controls before starting. Uses the same `RebindPage` interface as the in-game pause menu.
- **Lobby UI centering fixed:** Removed conflicting `PRESET_FULL_RECT` on VBoxContainer
  so it properly respects the MarginContainer's 60px left/right margins. Content is now
  centered with no text cutoff.
- **Air roll (reworked):** C / LT / Numpad 5 in mid-air is a safe fast fall that keeps
  your momentum. `Player.air_roll` (hashed in `World.state_values()`) cuts off any rise,
  dives at `AIR_ROLL_FALL`, keeps sideways speed (stick nudges by `AIR_ROLL_STEER`), beats
  enemies like a roll, never hard-lands, and turns into a ground roll on landing if you're
  moving. Animation: the curled "roll" frames at double speed, a puff, a streak and a
  landing burst (presentation only, in `_juice`). The first version used `Mode.ROLL` in the
  air, which `_update_mode` cancelled the next tick, so it did nothing.
- **Controller grab is RB only; RT is ground pound.** New `InputFrame.POUND` (2048) for RT.
  GRAB in the air only ever grabs (keyboard and pad) and reaches further there
  (`AIR_GRAB_RANGE`). On the world map RT still enters levels too; hints say F / RB.
  Ground pound: S / Down / stick down / RT in mid-air.

- **Pause Menu Input Bug Fixed:** W key no longer causes issues in pause menus:
  - Fixed: W navigating up would also trigger menu actions (because W = JUMP)
  - Solution: Added `moved` flag tracking - JUMP/GRAB only process when not navigating
  - Fixed in: `scripts/game/world.gd::_pause_menu_input()` and `_settings_input()`
  - Fixed in: `scripts/map/world_map.gd::_pause_input()`
  - Now: Navigate with W/S, confirm with Space/F when stopped, no accidental triggers

- **3D ? Block Texture Fixed:** World map ? blocks now have proper cubemap textures:
  - Created: `tools/make_map_art.py` - new functions `question_block_face()`, `used_block_face()`, `block_cubemap()`
  - Generated: `assets/gen/question_block_3d.png` and `used_block_3d.png` (3x2 cubemap layout)
  - Updated: `scripts/map/map_builder.gd::block_textures()` to load 3D cubemap textures
  - Enhanced: Added rim lighting (0.4), roughness (0.7), shadows for better 3D appearance
  - Result: ? mark now visible on all 6 cube faces, no stretching

- **Sprout Variants Expanded:** Increased from 8 to 18 unique rescued friend designs:
  - Added 10 new variants with unique tops: star, berries, baby sprout, crystal, unicorn horn,
    wizard hat, deer antlers, snail shell, feather plume, and flower petal crown
  - Code: `tools/make_sprites.py::SPROUTS` list updated, new drawing functions added
  - Updated: `scripts/game/followers.gd::VARIANTS` from 8 to 18
  - Assets: Generated all new `sprout_v8.png` through `sprout_v17.png` sprites
  - Each has 5 frames: idle0, idle1, happy, hop0 (squash), hop1 (stretch)

- **Sprout Following Capacity Increased:** Players can now have up to 12 sprouts following:
  - Changed: `scripts/game/followers.gd::MAX_PER_PLAYER` from 6 to 12
  - Changed: `scripts/game/followers.gd::TRAIL` from 64 to 80 (12 × 6 gap + buffer)
  - HUD updated: `scripts/ui/hud.gd` - icons shown for up to 12 sprouts (graduated sizing)
  - Icon sizes: 34px for 1-8, 30px for 9-10, 26px for 11-12 sprouts
  - The HUD part was reverted by the user; followers.gd keeps 12 and TRAIL 80

### Earlier Session Updates:

- **Pressure plates latch when short-handed:** a plate that asks for more players than
  are playing stays on once reached (`switch.gd::latches()`), and any plate can set
  `latch`. This fixed the 3-2 Creaky Manor solo dead end (that plate now latches).
  `check_levels.py` and the editor's checks warn about a gate only a held plate opens.

- **Colour filter:** the autoload `scripts/core/color_grade.gd` puts a saturation
  filter over the whole frame (`SATURATION = 1.2`). The 3D map also has its own +20%
  in `map_builder.gd`, so it's extra vivid there; the user may want that toned down.
- **Lives heart:** a pixel heart (`tools/make_hud_icons.py` makes
  `assets/gen/hud_heart.png`) sits by the lives count on the player cards and beats
  on a 1-UP.
- **Pixel font:** `tools/make_font.py` hand-draws every glyph and writes
  `assets/gen/hud_font.fnt` and `.png`. It's 12 px a line, so use font sizes in
  multiples of 12. All stage HUD labels use it through `Hud.pixel_label()`; the
  editors keep the default font through `Hud.make_label()`. Don't add fallback fonts
  to it: a fallback's taller line stretches the layout.
- **Notifications:** `Hud.flash(text, seconds, icon, accent)` shows toast cards at
  the top middle of the screen (no longer mid-screen). Up to 4 stack; a repeated
  message refreshes its card instead of adding a copy; the stack moves down under the
  goal countdown. The accent colours are `Hud.INFO`, `Hud.GOOD` and `Hud.BAD`, or the
  player's own `Session.COLORS[p.color]`.
- **World 1-3 maps:** dressed with the newer grounds and props by
  `tools/remix_maps.py`. It can be re-run safely and has `--dry`.
- **The 12 campaign levels:** remixed with the newer tiles, things and enemies by
  `tools/remix_levels.py`. It can be re-run safely and has `--dry`.
- **10 new enemies:** charger, bomber, diver, splitter, mole, jelly, spider, dropper,
  puffer and mimic.
- **Volume:** the volume slider now follows a curve (amplitude = slider squared), so
  10% is quiet.
- **Editors:** the UI was overhauled (icons, accessibility, search no longer steals
  WASD); new tiles (ice, bounce, conveyors, crumble, ladder) and things (bumper, fan,
  P-switch, saw, heart, scenery).

## Open threads

- **Not played yet:** nobody has played the latest HUD, colour and heart changes on a
  real controller. Nobody has played the reworked air roll or the RB grab / RT pound split yet.
- **Planned:** game packs (the long-term goal is level editor + world editor + custom
  packs), an AI bot mode, itch.io Windows export first, then a browser port (ENet
  doesn't run in browsers).

## Key file changes this session

- `scripts/game/player.gd` - Air roll mechanic, ground pound trigger changes
- `scripts/game/world.gd` - Pause menu input fixes with `moved` flag
- `scripts/map/world_map.gd` - World map pause menu input fixes
- `scripts/map/map_builder.gd` - 3D block texture loading and material improvements
- `tools/make_map_art.py` - Cubemap texture generation for ? blocks
- `tools/make_sprites.py` - 10 new sprout variants added to SPROUTS list
- `scripts/game/followers.gd` - VARIANTS increased to 18
- `README.md` - Updated controls documentation for air roll and ground pound
- `assets/gen/question_block_3d.png` - New 3D cubemap texture (generated)
- `assets/gen/used_block_3d.png` - New 3D cubemap texture (generated)
- `assets/gen/sprites/sprout_v8.png` through `sprout_v17.png` - New sprout variants (generated)

## Where things are

```
scripts/core/   tuning, input, session (autoload), sfx, music, color_grade (autoloads)
scripts/game/   world.gd (sim loop), level.gd (tiles), player.gd, entities/, catalog.gd, art.gd
scripts/map/    world_map.gd, map_data.gd, map_builder.gd (2.5D world map)
scripts/net/    lockstep online play
scripts/ui/     hud.gd, editor.gd, world_editor.gd, editor_style.gd, title, lobby
tools/          asset generators, remix passes, check_levels, render_level, run_tests
tests/          the 8 suites + capture.gd (screenshots)
```

## New Controls Summary

**Ground pound:** S / Down / stick down / RT in mid-air.
**Air roll:** C / LT / Numpad 5 in mid-air: a safe fast fall that keeps your speed.
**Grab / throw:** F / RB / Numpad 2, on the ground or in the air.

**Pause Menu:**
- Navigate: W/S (up/down) or stick
- Confirm: Space or F (JUMP or GRAB) - only when not moving
- Settings: Left/Right or Space/F to change values - only when not moving
- This prevents accidental menu actions while navigating
