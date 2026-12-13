# Quick Reference: Stackerz Features Status

## TL;DR
- ✅ Red goal flags: **DONE** (already in codebase)
- ✅ 2D nameplates: **DONE** (already matches 3D)
- 🚧 Visual power menu: **80% DONE** (needs sharing + integration)

## What Was Created
**New File**: `scripts/ui/power_storage_menu.gd` (213 lines)
- Visual NSMBW-style menu framework
- Animated player sprites
- Color-coded panels
- 2x4 storage grid per player

## What's Missing (~150 lines)
1. **Power-up sharing** (drag-and-drop between players) - ~80 lines
2. **Multi-player input** (InputFrame integration) - ~60 lines  
3. **World map hookup** (replace text menu) - ~20 lines

## Where to Start
**File to modify**: `scripts/ui/power_storage_menu.gd`

Add these methods:
```gdscript
func _start_drag(player_idx: int, slot_idx: int, power: String)
func _handle_drop(target_player: int) -> bool
func step(frames: Array[InputFrame]) -> bool
```

**Integration point**: `scripts/map/world_map.gd` line 278
Replace `MapMenus.Storage.new()` with `PowerStorageMenu.new()`

## Session API Cheat Sheet
```gdscript
Session.stored(slot) -> Array        # Get storage
Session.use_stored(slot, idx) -> str # Remove & return
Session.store_power(slot, kind) -> bool # Add (false if full)
Session.queue_power(slot, kind)      # Queue for next level
```

## Full Details
See: `.kiro/HANDOFF.md` (comprehensive technical doc)
