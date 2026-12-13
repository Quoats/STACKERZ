# Claude Handoff Document: Stackerz Gameplay Features

## Project Context
**Project**: Stackerz - Cooperative multiplayer platformer (2D levels + 3D world map)
**Location**: `c:\Users\Administrator\Desktop\ProjectPlatformer\rebuild\`
**Engine**: Godot 4.3
**Language**: GDScript

## Original Request
User requested three features:
1. Red interactable goal flags (GRAB to finish, 10s countdown, level migration)
2. Update 2D stack nameplates to match 3D format ("P1 + P2 + P3")
3. NSMBW-style power-up storage menu with animated sprites, color-coded UI, and sharing

## Investigation Results

### Feature 1: Red Interactive Goal Flags ✅ COMPLETE
**Status**: Already fully implemented in codebase, no work needed

**Files Checked**:
- `scripts/game/catalog.gd` - Line 139: `goal_interact` entity defined
- `scripts/entities/pickups.gd` - Lines 56-78: Implementation with red shader
- `scripts/game/world.gd` - Lines 666-695: Countdown logic and finish_player()

**How It Works**:
- Entity type `goal_interact` exists alongside standard `goal`
- Red shader converts green flag sprite to red at runtime
- Requires GRAB button press when near flag to call `world.finish_player(p)`
- Triggers 10-second countdown (`Tuning.GOAL_COUNTDOWN`)
- HUD displays countdown via `hud.set_countdown()`

**Migration Check**: Ran PowerShell script to find levels with pipes after goals - none needed migration (already using appropriate goal types)

### Feature 2: 2D Nameplate Format ✅ COMPLETE
**Status**: Already matches 3D format exactly, no work needed

**Files Checked**:
- `scripts/game/player.gd` - Lines 1457-1516: Tag class implementation
- `scripts/map/map_player.gd` - Lines 622-700: 3D nameplate implementation
- `tests/map_test.gd` - Lines 307-314, 457-466: Test expectations confirming format

**Current Implementation**:
- Tag class (inner class of Player) renders stack nameplates
- Format: "P1 + P2 + P3" with color-coded player names
- Uses `Session.COLORS[color]` for each player
- Black outlined "+" separators (Color.BLACK with Color.WHITE outline, size 4)
- Matches 3D MapPlayer.set_stack_nameplate() format exactly

### Feature 3: Visual Power-Up Storage Menu 🚧 PARTIAL
**Status**: Framework created, needs integration and sharing mechanic

**New File Created**:
- `scripts/ui/power_storage_menu.gd` (213 lines) ✅ CREATED

**What's Implemented**:
```gdscript
class_name PowerStorageMenu extends Control

# Features working:
- Color-coded player panels (border matches Session.COLORS[color])
- Animated player sprites (uses SpriteLibrary.frames_for(color))
- 2x4 storage grid (8 slots per player, Session.STORAGE_MAX)
- Power-up icons (Art.icon("power_" + kind))
- Wallet display (Session.coins_of(slot))
- Semi-transparent overlay background
- Title and instruction labels
```

**What's Missing** (Critical for functionality):

#### 1. Power-Up Sharing Mechanic (Highest Priority)
Currently no drag-and-drop or transfer logic. Need to add:
```gdscript
# Variables to add:
var _drag_start_pos: Vector2
var _drag_source_player: int = -1
var _drag_visual: Control  # Floating icon during drag

# Methods to implement:
func _start_drag(player_idx: int, slot_idx: int, power_kind: String)
func _update_drag_visual(mouse_pos: Vector2)
func _try_drop_on_target(target_player_idx: int) -> bool
func _cancel_drag()

# Logic:
- Player presses GRAB on selected power-up → start drag
- Visual follows mouse/cursor
- Drop on another player's panel → transfer power-up
- Session.use_stored(from_slot, from_index) removes from source
- Session.store_power(to_slot, power_kind) adds to target
- _refresh_all_displays() updates both panels
```

#### 2. Multi-Player Input Integration
Current `_input()` is placeholder using Godot events. Need InputFrame integration:
```gdscript
# Current MapMenus.Storage uses:
func step(f: InputFrame) -> bool:
    # Returns true when menu should close

# PowerStorageMenu needs:
func step(frames: Array[InputFrame]) -> bool:
    for i in frames.size():
        var f = frames[i]
        var player_data = _players[i]
        
        # Navigation (UP/DOWN to move selection)
        # JUMP to use selected power-up
        # GRAB to start sharing drag
        # BACK to close menu
    
    return false  # or true to close
```

#### 3. World Map Integration
Need to replace text-based menu in `scripts/map/world_map.gd`:

**Current Code** (Line 278):
```gdscript
_open_menu(MapMenus.Storage.new(self, p.slot))
```

**Replace With**:
```gdscript
# Option A: Single player (matches current)
var menu = PowerStorageMenu.new()
menu.setup([p.slot])
menu.closed.connect(_on_storage_closed)
add_child(menu)
_menu = menu

# Option B: All players simultaneously (better UX)
var menu = PowerStorageMenu.new()
var active_slots: Array[int] = []
for player in players:
    active_slots.append(player.slot)
menu.setup(active_slots)
menu.closed.connect(_on_storage_closed)
add_child(menu)
_menu = menu
```

#### 4. Visual Polish (Lower Priority)
- Selection animation (pulse/glow effect)
- Power-up use animation (icon flies toward player sprite)
- Drag visual effects (shadow, particle trail)
- Sound effects: Sfx.play("ui_move"), Sfx.play("powerup"), etc.
- Transition animations (fade in/out)

## Key Architecture Notes

### Session Power-Up Management
```gdscript
Session.stored(slot: int) -> Array  # Get player's storage
Session.use_stored(slot: int, index: int) -> String  # Remove and return power
Session.store_power(slot: int, kind: String) -> bool  # Add power (false if full)
Session.queue_power(slot: int, kind: String)  # Queue for next level
Session.queued(slot: int) -> Array  # Powers queued for next level
Session.coins_of(slot: int) -> int  # Player's wallet
Session.STORAGE_MAX = 8  # Max storage slots
```

### Player Colors
```gdscript
Session.COLORS[color_index] -> Color  # Array of player colors
Session.color_index_of(slot: int) -> int  # Slot to color mapping
```

### Art Assets
```gdscript
Art.icon(name: String) -> Texture2D  # Get icon texture
# Examples: "coin", "medal", "power_speed", "power_star", etc.

SpriteLibrary.frames_for(color: int) -> SpriteFrames
# Returns animated sprite frames for player character
# Animations: "idle", "walk", "run", "jump", etc.
```

### Input System
```gdscript
class InputFrame:
    const JUMP := 1
    const RUN := 2
    const GRAB := 4
    const SPIN := 8
    const BACK := 16
    const UP := 32
    const DOWN := 64
    const LEFT := 128
    const RIGHT := 256
    const STORAGE := 8192
    
    func just(flag: int) -> bool  # Just pressed this frame
    func is_held(flag: int) -> bool  # Held down
    var move_x: float  # -1 to 1
    var move_y: float  # -1 to 1
```

## Recommended Next Steps

### Immediate (Complete Feature 3):
1. **Add sharing mechanic** (~80 lines)
   - Drag state management
   - Visual feedback during drag
   - Session API calls for transfer

2. **Implement multi-player input** (~60 lines)
   - step() method with InputFrame array
   - Per-player selection tracking
   - Sound effect integration

3. **Integrate with world map** (~20 lines)
   - Replace MapMenus.Storage instantiation
   - Hook up menu lifecycle

4. **Test with 1-4 players** (critical)
   - Verify layout for different player counts
   - Test power-up transfer between all combinations
   - Verify storage full handling

### Testing Locations:
- World map: Press STORAGE button (default: LB on gamepad)
- Check `scripts/map/world_map.gd` line 275 for current trigger
- Test files: `tests/map_test.gd` (power-up storage tests at line 508+)

### Polish (Optional):
1. Add animations and transitions
2. Particle effects for power-up transfer
3. "Ready" indicator when players finish selecting
4. Preview of queued powers for next level

## Files Reference

**Core Files** (read-only, already working):
- `scripts/game/catalog.gd` - Entity definitions
- `scripts/entities/pickups.gd` - Goal and power-up entities
- `scripts/game/world.gd` - Level state and countdown
- `scripts/game/player.gd` - Player Tag nameplate class
- `scripts/core/session.gd` - Power-up storage management

**Modified/New Files**:
- `scripts/ui/power_storage_menu.gd` ✅ NEW (needs completion)
- `scripts/map/world_map.gd` ⏳ TO MODIFY (integration hook)

**Documentation**:
- `.kiro/implementation_summary.md` - Technical details and code snippets
- `.kiro/requirements.md` - Separate spec for 2D/3D editor parity (unrelated)

## Important Constraints

1. **Don't break existing text menu**: MapMenus.Storage is used in shop and other contexts
2. **Maintain Session API contracts**: Don't change storage/queue behavior
3. **Support 1-4 players**: Layout must work for any player count
4. **No async/await**: Godot 4.3 physics-based netcode - all synchronous
5. **Follow existing patterns**: Match HUD.Chip, MapMenus.Shop code style

## Success Criteria

Power-up storage menu is complete when:
- [x] Visual layout displays correctly
- [ ] Players can use stored power-ups (queues for next level)
- [ ] Players can share power-ups with each other
- [ ] Menu opens from world map (STORAGE button)
- [ ] Menu closes properly (BACK button)
- [ ] Works for 1-4 players simultaneously
- [ ] Integrates with Session storage/queue system
- [ ] Sounds play appropriately

## Questions for User (if needed)

1. Should storage menu be **per-player** (current MapMenus.Storage) or **all-players-simultaneously**?
2. Should power-up sharing require both players to confirm, or instant transfer?
3. Visual style preference: NSMBW exact replica or Stackerz-themed adaptation?

---

**Bottom Line**: Features 1 & 2 are done. Feature 3 has visual framework complete, needs ~150 lines of code for sharing mechanic, input handling, and world map hookup to be fully functional.
