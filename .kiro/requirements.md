# Requirements: 2D/3D Editor Parity - Complete Entity & Feature Unification

**Project**: Stackerz - Multiplayer Platformer
**Feature**: Full parity between Level Editor (2D) and World Editor (3D)
**Priority**: High
**Status**: Draft

---

## Executive Summary

Enable creators to build fully-featured game experiences by ensuring all entities, hazards, platforms, NPCs, and gameplay mechanics available in the 2D Level Editor are also available in the 3D World Editor, and vice versa. This creates a unified game where 2D levels and 3D world maps have equivalent creative capabilities.

---

## Background

### Current System

**Stackerz** is a cooperative multiplayer platformer featuring:
- **2D Side-scrolling Levels**: Classic platformer stages (Mario-style) with enemies, bosses, puzzles
- **3D Isometric World Maps**: Overworld navigation (Mario 3D World-style) connecting levels
- **Dual Editor System**:
  - **Level Editor** (`scripts/ui/editor.gd`) - Creates 2D levels saved as `levels/*.json`
  - **World Editor** (`scripts/ui/world_editor.gd`) - Creates 3D maps saved as `maps/*.json`

### The Problem

The two editors have **incomplete feature parity**:

**World Editor Limitations:**
- ❌ Cannot place enemies (no hazards on world maps)
- ❌ Cannot place moving platforms or interactive elements
- ❌ Cannot create puzzle mechanics (switches, gates, pressure plates)
- ❌ Cannot define boss encounters or arenas
- ❌ Cannot place NPC characters or dialogue
- ❌ Limited to 18 static prop types (trees, rocks, decorations)

**Level Editor Limitations:**
- ❌ No height/elevation system (purely flat 2D)
- ❌ Cannot create world map navigation nodes
- ❌ No path/unlock progression system
- ❌ No 3D perspective or isometric view

### Business Case

**Why This Matters:**
1. **Creative Freedom**: Enables dynamic, dangerous world maps with enemies and hazards
2. **Gameplay Variety**: 3D overworlds become playable challenges, not just navigation
3. **Feature Consistency**: Players expect the same mechanics everywhere
4. **Content Creation**: Empowers community to create richer experiences
5. **Future-Proofing**: Unified system easier to maintain and extend

---

## Goals & Non-Goals

### In Scope ✅

1. **All Catalog entities available in World Editor**
   - 40+ enemy types (walker, spiky, turtle, flyer, hopper, plant, ghost, etc.)
   - All platforms (mover, falling, spring, bumper, fan, geyser)
   - All items (powerups, coins, medals, mounts, checkpoints)
   - All puzzles (pressure plates, levers, switches, gates)
   - All bosses with arena support
   - All NPCs (guides, signs, captives, helpers)
   - All hazards (crushers, cannons, firebars, saws)
   - All decorations and secrets

2. **World Editor entity placement system**
   - Click/drag to place entities on 3D map cells
   - Entity property inspector (same as Level Editor)
   - Entity rendering in both edit mode and 3D preview
   - Entity persistence in map JSON format

3. **3D entity rendering**
   - Entities appear correctly in isometric 3D view
   - Proper positioning on height levels (0-4)
   - Appropriate scaling and orientation
   - Visual consistency with existing props

4. **Entity behavior in 3D world maps**
   - Enemies patrol and attack on world maps
   - Platforms move players in 3D space
   - Puzzles trigger channels and open gates
   - NPCs interact with players
   - Hazards damage players

5. **Height system in Level Editor** (optional/stretch)
   - Add elevation layers to 2D levels
   - Entities interact with height-based collision
   - Visual depth cues for different heights

6. **Cross-editor compatibility**
   - Entity definitions in `Catalog.gd` work in both contexts
   - Shared data structures for entity properties
   - Unified entity spawning system (`World.spawn()`)

### Out of Scope ❌

1. ❌ Redesigning existing entity behaviors
2. ❌ Adding new entity types not in current Catalog
3. ❌ Changing map file format structure
4. ❌ Overhauling editor UI/UX (minor additions OK)
5. ❌ Modifying network/multiplayer systems
6. ❌ Performance optimization (unless critical)
7. ❌ Asset creation (reuse existing sprites/models)

---

## User Stories & Acceptance Criteria

### Epic 1: World Editor Entity Placement

#### Story 1.1: Place Any Enemy on World Map
**As a** level creator
**I want to** place enemies (walker, spiky, turtle, etc.) on 3D world maps
**So that** the overworld has hazards and challenges

**Acceptance Criteria:**
- [ ] All 40+ enemy types appear in World Editor palette
- [ ] Click enemy type, click map cell → enemy placed at that position
- [ ] Enemies respect height levels (placed on current elevation)
- [ ] Enemy properties editable in inspector (dir, speed, range, etc.)
- [ ] Enemies visible in 3D preview with correct orientation
- [ ] Enemies saved in map JSON under `"entities"` array
- [ ] Enemies spawn and function when map loads in game
- [ ] Right-click deletes placed enemies

#### Story 1.2: Place Platforms on World Map
**As a** level creator
**I want to** place moving platforms, springs, fans on world maps
**So that** players can navigate complex 3D terrain

**Acceptance Criteria:**
- [ ] Platform entities (mover, falling, spring, bumper, fan, geyser) in World Editor palette
- [ ] Platform properties editable (path, speed, channel)
- [ ] Movers follow 3D paths (x, y, z coordinates)
- [ ] Platforms render correctly in isometric view
- [ ] Players can ride platforms on world map
- [ ] Springs/bumpers work in 3D space

#### Story 1.3: Place Puzzle Elements on World Map
**As a** level creator
**I want to** add pressure plates, levers, gates, switches to world maps
**So that** I can create puzzle sequences on the overworld

**Acceptance Criteria:**
- [ ] Puzzle entities (plate, lever, pswitch, gate, quake_block) in palette
- [ ] Channel system works on world maps
- [ ] Pressure plates detect players in 3D
- [ ] Gates open/close vertically or as barriers
- [ ] Switches trigger via player interaction
- [ ] Channel connections visualized in editor

#### Story 1.4: Place NPCs on World Map
**As a** level creator
**I want to** place guide NPCs, signs, captives on world maps
**So that** I can tell stories and give hints on the overworld

**Acceptance Criteria:**
- [ ] NPC entities (guide, sign, captive, helper) in palette
- [ ] Dialogue bubbles display in 3D space
- [ ] NPCs face players when nearby
- [ ] Captive cages can be broken to rescue NPCs
- [ ] Helper entity groups players in 3D

#### Story 1.5: Place Boss Arenas on World Map
**As a** level creator
**I want to** define boss encounters on world maps
**So that** bosses can be fought in 3D overworld spaces

**Acceptance Criteria:**
- [ ] Arena entity placeable in World Editor
- [ ] Arena defines 3D bounding box (x, y, z, w, h, depth)
- [ ] Boss entities (blob, golem, phantom, etc.) placeable inside arena
- [ ] Camera locks to arena in 3D during boss fight
- [ ] Arena doors close when fight starts
- [ ] All 9 boss types functional in 3D space

### Epic 2: World Editor UI Enhancements

#### Story 2.1: Entity Palette in World Editor
**As a** level creator
**I want** a searchable palette of all entities organized by category
**So that** I can easily find and place any entity type

**Acceptance Criteria:**
- [ ] Left panel shows entity categories: Enemies, Hazards, Platforms, Items, Puzzles, Bosses, NPCs, Secrets, Decor
- [ ] Click category → expand to show entity list with icons
- [ ] Search box filters entities by name/category
- [ ] Each entity shows icon, name, tooltip with description
- [ ] Selected entity highlights with border
- [ ] Quick number keys (1-9) select common entities

#### Story 2.2: Entity Inspector in World Editor
**As a** level creator
**I want** to edit entity properties after placing them
**So that** I can configure behaviors without editing JSON

**Acceptance Criteria:**
- [ ] Click placed entity → right panel shows inspector
- [ ] Inspector displays all entity properties (matching Level Editor format)
- [ ] Property types: int sliders, bool checkboxes, string text fields, dropdowns
- [ ] Property changes update entity immediately (live preview)
- [ ] Inspector shows entity position (x, y, height)
- [ ] "Delete" button in inspector removes entity

#### Story 2.3: Entity Visualization in 3D Preview
**As a** level creator
**I want** placed entities visible in the 3D preview (V key)
**So that** I can see how the map looks during gameplay

**Acceptance Criteria:**
- [ ] Enemies render as 3D sprites in preview
- [ ] Platforms, gates, switches render correctly
- [ ] NPCs, bosses, items visible
- [ ] Entity icons appear in edit mode (top-down)
- [ ] Preview matches actual gameplay appearance
- [ ] Height-appropriate rendering (entities on elevated terrain)

### Epic 3: Entity System Unification

#### Story 3.1: Unified Entity Spawning
**As a** developer
**I want** `World.spawn()` to work identically for maps and levels
**So that** entity code doesn't need separate 2D/3D logic

**Acceptance Criteria:**
- [ ] `World.spawn(type, position, props)` supports 3D Vector3 positions
- [ ] Catalog definitions include `"map_compatible": true` flag
- [ ] Entities auto-detect 2D vs 3D context
- [ ] Entity positioning uses world coordinates (not grid cells in 3D)
- [ ] All 60+ entity types spawn correctly in both contexts

#### Story 3.2: Entity Behavior in 3D Space
**As a** developer
**I want** enemy AI to work in 3D movement (x, y, z)
**So that** entities function on world maps without rewriting

**Acceptance Criteria:**
- [ ] Walker enemies patrol in 3D (follow terrain curves)
- [ ] Flyer enemies patrol 3D patrol boxes
- [ ] Thrower/cannon projectiles fly in 3D
- [ ] Collision detection works in 3D
- [ ] Entities respect height layers
- [ ] Enemy facing direction updates based on 3D player position

#### Story 3.3: Height-Aware Collision
**As a** developer
**I want** entities only collide with players on same height level
**So that** elevation provides tactical gameplay

**Acceptance Criteria:**
- [ ] Entity hitboxes include height range
- [ ] Player-entity collision checks height match
- [ ] Projectiles only hit targets at same elevation
- [ ] Platforms only carry players within height threshold
- [ ] Visual indicator shows entity height in editor

### Epic 4: Data Structure & Persistence

#### Story 4.1: Map JSON Entity Storage
**As a** developer
**I want** map files to store entity data like level files
**So that** entity configurations persist correctly

**Acceptance Criteria:**
- [ ] Map JSON has `"entities": []` array (currently only has `"nodes"` and `"props"`)
- [ ] Each entity stored as: `{"type": "walker", "x": 10, "y": 12, "h": 2, "dir": -1, "speed": 60}`
- [ ] Position stored as grid cell (x, y) + height (h: 0-4)
- [ ] All entity properties from Catalog saved
- [ ] Map loading instantiates entities from JSON
- [ ] Backward compatible (existing maps still load)

#### Story 4.2: Catalog Extension for 3D
**As a** developer
**I want** Catalog entries to specify 3D rendering hints
**So that** entities appear correctly in isometric view

**Acceptance Criteria:**
- [ ] Catalog adds optional fields: `"scale_3d": 1.0`, `"offset_3d": Vector3(0,0,0)`, `"billboard": true`
- [ ] Entities with `"billboard": true` face camera in 3D
- [ ] Scale adjusts entity size in isometric view
- [ ] Offset positions entity relative to cell center
- [ ] Default values work for most entities (minimal config needed)

### Epic 5: Level Editor Height System (Stretch Goal)

#### Story 5.1: Add Height Layers to 2D Levels
**As a** level creator
**I want** multiple elevation layers in 2D side-scrolling levels
**So that** I can create foreground/background depth

**Acceptance Criteria:**
- [ ] Level Editor has height slider (0-4 like World Editor)
- [ ] Tiles painted at selected height layer
- [ ] Entities placed at selected height
- [ ] Visual depth cues (darker = further back, brighter = closer)
- [ ] Player can move between heights via slopes/stairs
- [ ] Collision only with tiles at player's current height

---

## Technical Requirements

### TR-1: Entity Catalog Compatibility
- All entities in `scripts/game/catalog.gd` TYPES dictionary must work in both 2D and 3D
- No entity type should be editor-exclusive
- Shared property definitions across contexts

### TR-2: Coordinate System Unification
- World Editor uses grid cells (Vector2i) + height (int 0-4)
- Level Editor uses pixel coordinates (Vector2)
- Convert between systems: `cell_to_world(cell: Vector2i, h: int) -> Vector3`
- Entity positions stored in JSON as grid coordinates for consistency

### TR-3: Rendering Pipelines
- 2D entities render as AnimatedSprite2D (current system)
- 3D entities render as Sprite3D with billboard mode
- Both use same sprite sheets from `Art.sprite()`
- Height offset: `position.y -= height * TILE_HEIGHT`

### TR-4: Collision System
- 2D: Area2D with rectangular collision shapes (current)
- 3D: Area3D with box collision shapes
- Height-based collision: `abs(entity.height - player.height) <= threshold`

### TR-5: Performance
- World maps with 50+ entities must maintain 60 FPS
- Entity LOD: distant entities update at lower frequency
- Culling: off-screen entities don't process AI

### TR-6: Backward Compatibility
- Existing level JSON files load without changes
- Existing map JSON files load without changes
- New `"entities"` field in maps is optional (empty array if missing)

---

## Data Requirements

### DR-1: Map File Format Extension
```json
{
  "name": "World 1 - Meadow Valley",
  "theme": "meadow",
  "size": [32, 24],
  "ground": "gggggg...",
  "height": [0,0,0,1,1,2...],
  "nodes": [...],
  "props": [...],
  "entities": [
    {
      "type": "walker",
      "x": 10,
      "y": 12,
      "h": 1,
      "dir": -1,
      "speed": 60,
      "edge_turn": true
    },
    {
      "type": "gate",
      "x": 15,
      "y": 8,
      "h": 0,
      "channel": 1,
      "h_gate": 3,
      "invert": false
    }
  ]
}
```

### DR-2: Entity Position Schema
- **x, y**: Grid cell coordinates (0-based, x = column, y = row)
- **h**: Height layer (0-4, where 0 = ground level, 4 = highest)
- Properties: Same as Level Editor entity definitions

### DR-3: Catalog 3D Extensions
```gdscript
"walker": {
  "script": "walker.gd",
  "group": "Enemies",
  "icon": "walker_slime",
  "help": "Walks back and forth. Stomp it.",
  "props": {"dir": -1, "edge_turn": false, "speed": 60},
  "map_compatible": true,          // NEW: Works in World Editor
  "scale_3d": 1.0,                 // NEW: Size in isometric view
  "billboard": true,               // NEW: Face camera in 3D
  "offset_3d": [0, 0, 0]          // NEW: Position offset in 3D
}
```

---

## User Experience Requirements

### UX-1: Discoverability
- New World Editor users immediately see entity palette
- Tooltip on palette: "Place enemies, platforms, and NPCs just like the Level Editor"
- Tutorial map demonstrates entity placement

### UX-2: Consistency
- Entity icons identical between Level Editor and World Editor
- Property inspector layout matches exactly
- Same keyboard shortcuts (E for eraser, Alt+click to pick, etc.)

### UX-3: Visual Clarity
- Entities have distinct icons on map grid
- Selected entity highlights with colored outline
- Height layer indicated by transparency/color tint
- Entity placement preview before click-to-confirm

### UX-4: Error Handling
- Cannot place entity on water tile (show error message)
- Cannot place entity outside map bounds
- Warn if entity count exceeds 200 per map
- Validation errors shown in inspector panel (like Level Editor)

---

## Constraints & Assumptions

### Constraints
1. Must not break existing levels or maps
2. Must maintain 60 FPS with 50+ entities on map
3. Must work with current multiplayer/netcode (no changes)
4. Must fit in existing editor UI without major redesign
5. Entity behaviors cannot be redesigned (use existing AI)

### Assumptions
1. Existing `World.spawn()` system can be extended for 3D
2. Godot's Sprite3D can render all entity sprites
3. Current collision system can be adapted for height layers
4. Players expect 3D world maps to be playable challenges
5. Entity count <200 per map is reasonable limit

---

## Success Metrics

### Completion Criteria
- [ ] All 60+ Catalog entities placeable in World Editor
- [ ] Entity inspector fully functional in World Editor
- [ ] Entities render correctly in 3D preview and gameplay
- [ ] All entity behaviors work in 3D space (AI, collision, interactions)
- [ ] Map JSON saves and loads entity data
- [ ] No regressions in Level Editor functionality
- [ ] Backward compatible with existing content

### Quality Metrics
- **Performance**: 60 FPS with 50 entities on screen
- **Usability**: User can place entity in <5 clicks
- **Reliability**: Zero crashes when placing/editing entities
- **Compatibility**: 100% of existing maps/levels still load

### User Acceptance
- Community creators successfully use entities in world maps
- No confusion about which entities work where (all work everywhere)
- Positive feedback on creative possibilities

---

## Open Questions

1. **Entity AI in 3D**: Do enemies pathfind in 3D or follow simple patrol patterns?
   - *Proposal*: Start with simple patrols (walk along path), add pathfinding later

2. **Height transitions**: How do players move between height layers on world map?
   - *Proposal*: Slopes auto-transition, or use jump/fall mechanics

3. **Boss arenas in 3D**: Camera behavior during 3D boss fights?
   - *Proposal*: Lock to isometric view of arena bounds, similar to 2D

4. **Performance limits**: What's max entity count per map?
   - *Proposal*: 200 entities limit (validated via profiling)

5. **Entity removal**: Should World Editor have entity search/filter like Level Editor?
   - *Proposal*: Yes, add search box above entity palette

6. **Undo/Redo**: Should entity placement be undoable?
   - *Proposal*: Yes, extend existing undo system to cover entities

---

## Dependencies

### Internal
- `scripts/game/catalog.gd` - Entity definitions
- `scripts/game/world.gd` - Entity spawning and management
- `scripts/ui/world_editor.gd` - World Editor code
- `scripts/ui/editor.gd` - Level Editor reference implementation
- `scripts/map/map_data.gd` - Map data structures

### External
- No external dependencies

---

## Risk Assessment

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|------------|
| Performance degradation with many entities | Medium | High | Entity culling, LOD system, profiling |
| 3D collision bugs | High | Medium | Extensive testing, debug visualization |
| UI clutter in World Editor | Low | Medium | Collapsible sections, search filter |
| Backward compatibility break | Low | Critical | Thorough migration testing, fallback logic |
| Entity behavior inconsistencies 2D vs 3D | Medium | High | Shared behavior code, behavior tests |
| Map file size explosion | Low | Low | Compress entity data, validate limits |

---

## Future Enhancements (Post-MVP)

1. **Entity templates**: Save/load entity configurations as presets
2. **Entity scripting**: Custom behaviors via visual node editor
3. **3D pathfinding**: Enemies navigate around obstacles intelligently
4. **Dynamic height**: Platforms that change elevation
5. **Particle effects**: Visual effects for entities in 3D
6. **Entity groups**: Move/edit multiple entities at once
7. **Smart placement**: Auto-rotate/scale entities based on terrain

---

## Appendix A: Entity Type Inventory

### Enemies (34 types)
walker, spiky, turtle, flyer, hopper, plant, ghost, skeleton, thrower, charger, bomber, diver, splitter, mole, jelly, spider, dropper, puffer, mimic, drake, shellback, vampire, werewolf, ghoul, bandit, tumbleweed, pirate, shark, mummy, cobra, blinker, tripod

### Hazards (5 types)
ember, crusher, cannon, firebar, saw

### Platforms (6 types)
mover, falling, spring, bumper, fan, geyser

### Items (9 types)
coin, medal, powerup, item_box, secret_hat, heart, checkpoint, mount, goal

### Puzzles (5 types)
plate, lever, pswitch, quake_block, gate

### NPCs (4 types)
guide, sign, captive, helper

### Secrets (3 types)
warp, hill, room

### Bosses (10 types)
arena, boss_blob, boss_golem, boss_phantom, boss_skeleton, boss_dragon, boss_bull, boss_captain, boss_pharaoh, boss_ufo

### Decor (1 type)
scenery

**Total: 77 entity types** (all must work in both editors)

---

## Appendix B: World Editor Current Props

**Currently Available (18 types):**
tree, pine, palm, bush, rock, hedge, cactus, mushroom, crystal, flower, snowman, fence, lamp, grave, sign, block, coin, decor

**Missing Entities (59 types):**
All enemies, all platforms, all puzzles, all bosses, all NPCs (except sign), mounts, powerups, secrets

**Gap**: 77% of entity types unavailable in World Editor

---

## Approval & Sign-off

**Requirements Author**: Kiro AI Agent
**Date**: 2025-01-XX
**Status**: Draft - Awaiting User Approval

**Stakeholders**:
- [ ] User (Project Owner)
- [ ] Implementation Agent
- [ ] QA/Testing

---

**Next Steps**:
1. User reviews and approves requirements
2. Create Design Document (technical architecture)
3. Create Tasks Document (implementation breakdown)
4. Begin development phase

---

*This requirements document defines the WHAT (not the HOW). The Design Document will specify the technical implementation approach.*
