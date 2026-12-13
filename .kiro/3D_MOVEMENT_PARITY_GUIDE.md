# 3D World Map Movement System - Polish & Parity Guide

## Project Context
**Project**: Stackerz - Cooperative multiplayer platformer
**Location**: `c:\Users\Administrator\Desktop\ProjectPlatformer\rebuild\`
**Files**: 
- 2D Player: `scripts/game/player.gd` (1523 lines)
- 3D Player: `scripts/map/map_player.gd` (700+ lines)
- Movement Tuning: `scripts/core/tuning.gd`

## Overview

The 3D world map movement system (`MapPlayer`) was designed to **mirror the 2D platformer feel** (`Player`) with the same acceleration, jumps, and actions. It's ~85% complete but needs polish to achieve 1:1 parity and visual excellence.

### Current Status
✅ **Working Well:**
- Basic movement (walk/run with acceleration/deceleration)
- Double jump with coyote time and jump buffering
- Triple jump chain system
- Ground pound (windup + drop)
- Spin attack with hop
- Roll and slide mechanics
- Player stacking (carrying/throwing)
- 8-directional sprite rendering

🚧 **Needs Work:**
- Missing several 2D animations/states
- Limited to 8 directions (could be smoother with 16)
- Some movement feel differences
- Visual polish and transitions

---

## Movement Constants Comparison

### 2D Player (Tuning.gd - pixels/second)
```gdscript
WALK_SPEED := 200.0
RUN_SPEED := 400.0
GRAVITY := 2000.0
MAX_FALL := 1500.0
JUMP_VELOCITY := -900.0
GROUND_ACCEL := 0.18    # lerp factor
GROUND_DECEL := 0.35
AIR_ACCEL := 0.12
```

### 3D Player (MapPlayer.gd - world units/second)
```gdscript
WALK := 4.6             # ~230 px/s equivalent
RUN := 7.2              # ~360 px/s equivalent
GRAVITY := 28.0
MAX_FALL := 30.0
JUMP := 9.0
ACCEL := 14.0           # different approach (exponential)
DECEL := 18.0
AIR_ACCEL := 6.0
```

### Conversion Factor
- 3D uses world units: `PX := 0.025` (40 pixels per unit)
- 1 world unit ≈ 50 pixels (sprite height ~55px = ~1.1 units)

### ⚠️ Discrepancies to Fix
1. **Walk speed**: 3D is ~15% faster than 2D
2. **Run speed**: 3D is ~10% slower than 2D  
3. **Acceleration method**: 2D uses `lerp(vel, target, factor)`, 3D uses `lerp(vel, target, 1.0 - exp(-rate * dt))`
4. **Jump arc**: Different gravity/velocity ratios affect feel

---

## Animation States Comparison

### 2D Player States (Complete - 20 states)
**Locomotion:**
- `idle` - Standing still
- `walk` - Moving slowly
- `run` - Moving fast (>250 px/s)
- `skid` - Reversing direction at speed

**Airborne:**
- `jump` - First jump ascending
- `double_jump` - Second jump / air jump
- `triple_jump` - Third chain jump (cartwheel)
- `fall` - Falling / descending

**Landing:**
- `land` - Normal landing
- `land_hard` - High-speed landing

**Crouching:**
- `crouch` - Stationary crouch
- `crawl` - Crawling horizontally
- `slide` - Sliding after run
- `roll` - Rolling (faster, can attack)
- `recover` - Getting up from roll

**Actions:**
- `spin` - Spin attack
- `pound_windup` - Ground pound charge
- `pound_drop` - Ground pound falling
- `pickup` - Grabbing/lifting
- `throw` - Throwing
- `carry` - Holding something (optional)

**Special:**
- `ladder` - Uses jump animation for climbing

### 3D Player States (Partial - ~15 states)
**Currently Implemented:**
- `idle`, `walk`, `run` ✅
- `jump`, `double_jump`, `triple_jump`, `fall` ✅
- `land`, `land_hard` ✅
- `crouch`, `crawl`, `slide`, `roll`, `recover` ✅
- `spin` ✅
- `pound_windup`, `pound_drop` ✅
- `pickup`, `throw` ✅

**Missing from 3D:**
- ❌ `skid` - Direction reversal animation
- ❌ `carry` - Continuous holding state (uses idle/walk/run instead)
- ❌ Better transition blending between states

---

## Directional Animation System

### Current System (8 Directions)
```gdscript
const DIR_NAMES := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
# Animation naming: "{state}_{direction}"
# Examples: "idle_N", "walk_SE", "jump_NW"

# Direction calculation:
var sector := wrapi(roundi(atan2(face_dir.x, face_dir.z) / (PI / 4.0)), 0, 8)
```

**How it works:**
- Player's `face_dir` tracks last horizontal movement direction
- 360° divided into 8 sectors (45° each)
- Sprite animations generated for each state × 8 directions
- Tool `make_figures.py` generates frames from 2D sprites rotated

### 🎨 Proposed Enhancement: 16 Directions

**Why 16 directions?**
- Smoother rotation during movement
- More natural diagonal transitions
- Professional look (many isometric games use 16)
- Modern platformers like Sonic use 16-24 directions

**Implementation:**
```gdscript
# New direction names
const DIR_NAMES := [
    "S",   "SSE", "SE",  "ESE",
    "E",   "ENE", "NE",  "NNE",
    "N",   "NNW", "NW",  "WNW", 
    "W",   "WSW", "SW",  "SSW"
]

# Finer angle sectors (22.5° each)
var sector := wrapi(roundi(atan2(face_dir.x, face_dir.z) / (PI / 8.0)), 0, 16)
var dir_name: String = DIR_NAMES[sector]
sprite.flip_h = sector >= 9  # Mirror for left-facing
```

**Generation Strategy:**
1. Generate full 8 directions from 2D sprites
2. Interpolate in-between frames (blend adjacent angles)
3. OR: Use perspective projection for precise angles
4. Store as `{state}_S`, `{state}_SSE`, etc.

**Trade-offs:**
- ✅ Much smoother visual rotation
- ✅ Better diagonal movement feel
- ⚠️ 2x animation memory (16 vs 8 dirs)
- ⚠️ More generation time (can be automated)

---

## Missing Features for 1:1 Parity

### 1. ❌ Skid Animation
**2D Implementation:**
```gdscript
# In _pick_animation():
if speed > Tuning.SKID_SPEED and absf(input.move_x) > 0.5 \
    and signf(input.move_x) != signf(velocity.x):
    return &"skid"
```

**What's Needed in 3D:**
```gdscript
# In _process():
var wish_dir := Vector2(dir.x, dir.z).normalized()
var vel_dir := Vector2(velocity.x, velocity.z).normalized()
if hs > RUN * 0.8 and dir.length() > 0.5 \
    and wish_dir.dot(vel_dir) < -0.5:  # Moving opposite to velocity
    state = "skid"
```

**Assets Needed:**
- Skid animation frames for 8 (or 16) directions

### 2. ⚠️ Carry State Distinction
**2D**: Has dedicated carry animations for walking/running while holding
**3D**: Uses standard walk/run animations when carrying

**Implementation:**
```gdscript
# Modify state selection:
if carried != null:
    state = "carry_run" if hs > RUN * 0.8 else "carry_walk" if hs > 0.3 else "carry"
```

**Assets Needed:**
- `carry_idle`, `carry_walk`, `carry_run` for each direction
- OR: Composite approach (base animation + overlay sprite for held object)

### 3. ⚠️ Movement Feel Tuning

**Acceleration Parity:**
```gdscript
# 2D approach (in Tuning.gd):
velocity.x = lerpf(velocity.x, target, GROUND_ACCEL)

# 3D current (exponential smoothing):
hv = hv.lerp(target, 1.0 - exp(-rate * dt))

# Proposed: Match 2D exactly
hv = hv.lerp(target, ACCEL * dt * 60.0)  # Convert to 60Hz factor
```

**Speed Matching:**
```gdscript
# Adjust to match 2D pixel speeds:
const WALK := 4.0    # 200 px/s ÷ 50 px/unit
const RUN := 8.0     # 400 px/s ÷ 50 px/unit
```

### 4. ❌ Air Roll Visual
**2D**: Shows roll animation while curled in air
**3D**: Has air_roll state but could be more distinct

**Enhancement:**
```gdscript
# Current just uses "roll", could add rotation:
if air_roll:
    sprite.rotation.z += dt * 12.0  # Spin rapidly while diving
    state = "roll"
```

### 5. ⚠️ Landing Impact Polish
**2D**: Squash & stretch effects via `fx.scale`
**3D**: Has basic squash but could match 2D exactly

**Parity Enhancement:**
```gdscript
# In _process() during pound impact:
if pound_impact_t > 0.0:
    var squash := sin(PI * (1.0 - pound_impact_t / POUND_IMPACT_TIME))
    sprite.scale = Vector3(
        1.0 + 0.25 * squash,           # Wider
        STRETCH * (1.0 - 0.35 * squash), # Shorter
        1.0
    )
```

### 6. ❌ Water/Swimming States
**2D Has:**
```gdscript
if swim:
    return &"walk" if absf(velocity.x) > 10.0 else &"fall"  # Treading water
if in_water and not grounded:
    return &"walk" if moving else (&"jump" if rising else &"fall")
```

**3D Lacks:** Water detection and swim animations entirely

**Implementation Needed:**
- Water plane detection in world map
- Swim animation states
- Altered movement physics (slower, floaty)

---

## Visual Polish Checklist

### Animation Improvements
- [ ] Add skid animation and detection logic
- [ ] Create carry-specific animations or overlay system
- [ ] Generate 16-direction sprites for smoother rotation
- [ ] Add in-between frame interpolation
- [ ] Implement rotation effect for air roll
- [ ] Match squash/stretch timings to 2D

### Movement Feel
- [ ] Tune WALK/RUN speeds to match 2D exactly
- [ ] Align acceleration curves (lerp vs exponential)
- [ ] Match jump arc heights and durations
- [ ] Verify coyote time/buffer timings match
- [ ] Test chain jump feel (spacing, height, timing)

### Camera & Presentation
- [ ] Ensure sprite billboard stretching matches 2D aspect
- [ ] Verify shadow positioning and scaling
- [ ] Polish hat positioning for all angles/states
- [ ] Test nameplate rendering in all scenarios

### Missing Systems
- [ ] Implement water/swimming mechanics
- [ ] Add ladder climbing (if needed on world map)
- [ ] Power-up visual effects (star, wings, etc.)
- [ ] Mount riding animations (if mounts exist on map)

---

## Frame Generation Guide

### Current Generation Tool
**Location**: `tools/make_figures.py`
**What it does:** 
- Takes 2D sprite sheets
- Rotates them for 8 cardinal/diagonal directions
- Exports as 3D-ready animation frames

### Expanding to 16 Directions

**Option A: Rotation Interpolation**
```python
# In make_figures.py
ANGLES_16 = [0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5,
             180, 202.5, 225, 247.5, 270, 292.5, 315, 337.5]

for angle in ANGLES_16:
    rotated = rotate_sprite(source_frame, angle)
    # Apply perspective skew for isometric look
    if angle in [22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5]:
        rotated = blend_adjacent_angles(rotated, angle)
    export_frame(rotated, state, direction_name(angle))
```

**Option B: 3D Projection**
```python
# More advanced: render from actual 3D voxel/model
- Convert 2D sprites to 3D voxel model (MagicaVoxel, etc.)
- Render from 16 camera angles
- Maintains pixel-art style with precise angles
- Best quality but more setup work
```

**Option C: Neural Interpolation**
```python
# Use AI to generate in-between frames
- Train on existing 8-direction sprites
- Generate smooth 16 directions
- Requires ML setup (Stable Diffusion, ControlNet, etc.)
- Fastest generation once trained
```

### Recommended Approach
**Phase 1**: Rotation interpolation (quick wins)
- Blend adjacent 8-direction frames for 16 total
- ~2-4 hours of tool work

**Phase 2**: Manual cleanup (quality pass)
- Touch up interpolated frames
- Fix perspective issues
- ~1-2 days of pixel art work

**Phase 3** (Optional): 3D pipeline
- Full voxel conversion for perfect angles
- Future-proof for 32 directions if needed

---

## Action Items for Full Parity

### High Priority (Core Feel)
1. **Match Movement Speeds** (2-3 hours)
   - Adjust WALK, RUN constants
   - Align acceleration curves
   - Test feel across all player counts

2. **Add Skid Animation** (4-6 hours)
   - Generate 8-direction skid frames
   - Implement detection logic
   - Polish transition timing

3. **Fix Jump Arc** (2-3 hours)
   - Tune GRAVITY and JUMP to match 2D heights
   - Test coyote time windows
   - Verify buffer timing

### Medium Priority (Visual Quality)
4. **Generate 16-Direction Sprites** (8-12 hours)
   - Update make_figures.py
   - Generate all animation states
   - Test in-game rotation smoothness

5. **Improve Squash/Stretch** (3-4 hours)
   - Match 2D timing curves
   - Add to all landing types
   - Polish pound impact

6. **Carry State Animations** (6-8 hours)
   - Design carry animation style
   - Generate frames
   - Implement state switching

### Low Priority (Nice to Have)
7. **Water/Swimming System** (12-16 hours)
   - Add water plane detection
   - Create swim animations
   - Tune underwater physics

8. **Advanced Polish** (8-12 hours)
   - Rotation blur effects
   - Motion trails for fast movement
   - Particle effects (dust, splash, etc.)

---

## Testing Protocol

### Movement Feel Tests
```gdscript
# Test script to compare 2D vs 3D feel:
- Start at rest, press forward
  → Measure time to reach max speed (should match)
- Release input while running
  → Measure deceleration distance (should match)
- Jump from standstill
  → Measure jump height and arc duration
- Jump while running
  → Compare horizontal distance covered
- Chain three jumps in a row
  → Verify heights: normal < double < triple
```

### Animation Coverage Tests
```
For each state in 2D:
  ✓ Verify 3D has equivalent state
  ✓ Test transition from every other state
  ✓ Check all 8 (or 16) directions render correctly
  ✓ Verify frame timing matches (speed_scale)
```

### Edge Case Tests
- Stack of 4 players moving at RUN speed
- Mid-air direction reversal (skid detection)
- Rapid crouch → roll → recover → run sequence
- Pound landing on another player's head
- Throw while moving at different speeds

---

## Success Criteria

### 1:1 Parity Achieved When:
- ✅ All 2D animation states have 3D equivalents
- ✅ Movement speeds match within 5%
- ✅ Acceleration/deceleration feels identical
- ✅ Jump arcs have same height and timing
- ✅ Transitions between states are smooth
- ✅ Visual polish matches or exceeds 2D

### "Even Better" Achieved When:
- ✅ 16-direction sprites implemented
- ✅ Rotation is buttery smooth
- ✅ Advanced effects (motion blur, trails)
- ✅ Camera dynamically frames action
- ✅ Players can't tell 3D from enhanced 2D

---

## Technical Notes

### Performance Considerations
- 16 directions = 2x animation memory
  - Estimate: ~8MB per character with all states
  - Acceptable for modern hardware
- Sprite frame count: 20 states × 16 dirs × 4-8 frames ≈ 1280-2560 frames per character
- Use texture atlasing to minimize draw calls

### Maintainability
```
Animation Pipeline:
1. Update 2D sprite (source of truth)
2. Run make_figures.py (automated)
3. Export to res://assets/map/figures/
4. SpriteLibrary.frames_for() loads dynamically
5. MapPlayer picks direction in _process()

Adding new states:
1. Add to 2D Player first
2. Add to MapPlayer state enum
3. Regenerate 3D frames
4. Test in both contexts
```

---

## References

### Key Files
- `scripts/game/player.gd` - 2D reference implementation
- `scripts/map/map_player.gd` - 3D current implementation  
- `scripts/core/tuning.gd` - Movement constants
- `scripts/game/sprite_library.gd` - Animation loading
- `tools/make_figures.py` - Frame generation tool

### Comparison Table

| Feature | 2D Status | 3D Status | Priority |
|---------|-----------|-----------|----------|
| Basic movement | ✅ Complete | ✅ Complete | - |
| Double jump | ✅ Complete | ✅ Complete | - |
| Triple jump chain | ✅ Complete | ✅ Complete | - |
| Ground pound | ✅ Complete | ✅ Complete | - |
| Roll/Slide | ✅ Complete | ✅ Complete | - |
| Skid animation | ✅ Complete | ❌ Missing | HIGH |
| Carry animations | ✅ Complete | ⚠️ Basic | MED |
| Water/Swimming | ✅ Complete | ❌ Missing | LOW |
| 8 directions | N/A | ✅ Complete | - |
| 16 directions | N/A | ❌ Missing | HIGH |
| Squash/Stretch | ✅ Complete | ⚠️ Basic | MED |
| Speed parity | ✅ - | ⚠️ Close | HIGH |

---

## Quick Start: First Steps

**To immediately improve 3D feel:**

1. **Adjust speeds** (5 minutes):
```gdscript
# In map_player.gd, change:
const WALK := 4.0  # was 4.6
const RUN := 8.0   # was 7.2
```

2. **Add skid detection** (15 minutes):
```gdscript
# In _process(), before state selection:
elif is_on_floor() and hs > RUN * 0.7:
    var wish := Vector2(dir.x, dir.z).normalized()
    var vel := Vector2(velocity.x, velocity.z).normalized()
    if dir.length() > 0.5 and wish.dot(vel) < -0.3:
        state = "skid"
```

3. **Test and iterate** (30 minutes):
- Play both 2D level and 3D map
- Compare feel directly
- Adjust until indistinguishable

**Total time to close parity: ~40 hours** (1 week of focused work)

---

**End of Guide**

Questions? Check the source files or run comparison tests!
