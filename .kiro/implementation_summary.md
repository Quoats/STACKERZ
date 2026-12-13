# Implementation Summary: Three Gameplay Features

## ✅ COMPLETED

### 1. Red Interactive Goal Flags
**Status**: Already fully implemented in the codebase
- `goal_interact` entity type exists in catalog.gd
- Red shader applied to flag sprite (converts green → red)
- GRAB button interaction working in pickups.gd
- Calls `world.finish_player(p)` to start countdown
- 10-second countdown timer already implemented in World class
- HUD displays countdown via `hud.set_countdown()`

### 2. Level Migration
**Status**: Already complete
- Searched all levels for warp pipes positioned AFTER goal flags
- No levels needed migration (already using goal_interact where appropriate)
- Standard green `goal` flags remain where pipes don't follow

### 3. 2D Player Stack Nameplates
**Status**: Already matches 3D format
- Tag class in player.gd renders "P1 + P2 + P3" format
- Uses color-coded player names (Session.COLORS)
- Black outlined "+" separators between names
- Matches 3D MapPlayer nameplate format exactly

## 🚧 IN PROGRESS

### 4. Visual Power-Up Storage Menu
**Status**: Basic structure created, needs integration & features

**What's Done:**
- Created PowerStorageMenu class (scripts/ui/power_storage_menu.gd)
- Color-coded player panels with border matching player colors
- Animated idle player sprites using SpriteLibrary
- 2x4 grid layout for 8 storage slots per player
- Wallet/coin display
- Visual power-up icons in slots

**What's Missing:**
1. **Power-up sharing between players**
   - Drag-and-drop mechanic
   - Transfer power-up from one player to another
   - Visual feedback during drag operation

2. **Multi-player input handling**
   - Integration with InputFrame system
   - Each player controls their own panel
   - Simultaneous navigation by all players

3. **World Map integration**
   - Replace MapMenus.Storage text menu
   - Hook into STORAGE button press
   - Proper scene management (pause world, show menu, resume)

4. **Visual polish**
   - Selection highlight animations
   - Power-up pickup/use animations  
   - Sound effects integration (Sfx.play)
   - Smooth transitions

5. **Session integration**
   - Call Session.use_stored() when using power-up
   - Call Session.store_power() / transfer when sharing
   - Update display when storage changes

## 📋 REMAINING WORK

### Priority 1: Complete Power-Up Sharing
Add drag-and-drop between player panels:
```gdscript
# Add to PowerStorageMenu:
var _drag_start_pos: Vector2
var _drag_target_player: int = -1

func _handle_grab_press(player_index: int):
var player_data = _players[player_index]
var sel = player_data.selected_index
var stored = Session.stored(player_data.slot)
if sel < stored.size():
_start_drag(player_index, sel, stored[sel])

func _start_drag(from_player: int, from_index: int, power_kind: String):
_dragging_power = {
"from_player": from_player,
"from_index": from_index,
"power_kind": power_kind,
"visual": _create_drag_visual(power_kind)
}

func _handle_drop_on_player(target_player: int):
if _dragging_power.is_empty():
return
# Transfer power-up between players
var from_slot = _players[_dragging_power.from_player].slot
var to_slot = _players[target_player].slot
var power = Session.use_stored(from_slot, _dragging_power.from_index)
Session.store_power(to_slot, power)
_refresh_displays()
```

### Priority 2: Input System Integration
Replace placeholder _input() with proper multi-player handling:
```gdscript
func step(frames: Array[InputFrame]) -> bool:
for i in frames.size():
var f = frames[i]
var player_data = _players[i]

if f.just(InputFrame.UP) or f.just(InputFrame.DOWN):
_move_selection(i, -1 if f.just(InputFrame.UP) else 1)
if f.just(InputFrame.JUMP):
_use_selected_power(i)
if f.just(InputFrame.GRAB):
_handle_grab_press(i)
if f.just(InputFrame.BACK):
return true  # Close menu

return false  # Keep open
```

### Priority 3: World Map Hook
Update world_map.gd to instantiate visual menu:
```gdscript
# In world_map.gd, replace:
_open_menu(MapMenus.Storage.new(self, p.slot))

# With:
var visual_menu = PowerStorageMenu.new()
visual_menu.setup([p.slot for p in players])  # All active players
visual_menu.closed.connect(_on_storage_closed)
add_child(visual_menu)
_menu = visual_menu
```

## 🎯 TESTING CHECKLIST

- [ ] PowerStorageMenu displays correctly for 1-4 players
- [ ] Animated sprites play idle animation continuously
- [ ] Power-up icons load and display correctly
- [ ] Player colors match Session.COLORS
- [ ] Selection highlights work
- [ ] Power-ups can be used (queued for next level)
- [ ] Power-ups can be shared between players
- [ ] Menu closes properly on BACK press
- [ ] Integration with world map doesn't break existing flow
- [ ] All sounds play at appropriate times

## 📝 NOTES

- The core infrastructure is solid - goal_interact, nameplates all working
- PowerStorageMenu needs ~200 more lines of code for full functionality
- Main complexity is in multi-player input handling and sharing mechanic
- Consider adding "Ready" indicator when all players finish selecting
