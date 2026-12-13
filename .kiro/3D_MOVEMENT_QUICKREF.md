# 3D Movement Polish - Quick Reference

## 🎯 Goal
Make 3D world map movement **identical to** (and even better than) 2D platformer movement.

## 📊 Current Status: 85% Complete

### ✅ What's Working
- Walk/run with acceleration
- Double & triple jumps
- Ground pound, spin, roll, slide
- 8-directional billboarded sprites
- Player stacking

### ❌ What's Missing (Priority Order)

#### HIGH PRIORITY (~10 hours)
1. **Skid animation** - Direction reversal visual
2. **Speed parity** - Walk 15% too fast, run 10% too slow
3. **Jump arc tuning** - Match 2D height/timing exactly

#### MEDIUM PRIORITY (~15 hours)
4. **16-direction sprites** - Smoother rotation (current: 8 dirs)
5. **Carry animations** - Distinct hold/walk/run states
6. **Squash/stretch polish** - Match 2D timing curves

#### LOW PRIORITY (~15 hours)
7. **Water/swimming** - Entire system missing
8. **Advanced effects** - Motion blur, trails, particles

## 🎨 Frame Generation: 16 Directions

### Current: 8 Directions (45° sectors)
```
S, SE, E, NE, N, NW, W, SW
```

### Proposed: 16 Directions (22.5° sectors)
```
S, SSE, SE, ESE, E, ENE, NE, NNE,
N, NNW, NW, WNW, W, WSW, SW, SSW
```

### Generation Methods

**Option A: Interpolation** (Fastest - ~4 hours)
- Blend adjacent 8-direction frames
- Good enough for most cases
- Some perspective artifacts

**Option B: Manual Cleanup** (Best Quality - ~2 days)
- Interpolate then hand-touch each frame
- Fix perspective issues
- Professional result

**Option C: 3D Pipeline** (Future-proof - ~1 week setup)
- Convert sprites to 3D voxel models
- Render from 16 camera angles
- Perfect perspective every time
- Enables 32+ directions later

## 🚀 Quick Wins (30 minutes)

### Fix 1: Speed Parity
```gdscript
# map_player.gd line 11-12
const WALK := 4.0  # was 4.6 (now matches 200px/s)
const RUN := 8.0   # was 7.2 (now matches 400px/s)
```

### Fix 2: Add Skid Detection
```gdscript
# In _process(), after line 540:
elif is_on_floor() and hs > RUN * 0.7:
    var wish := Vector2(dir.x, dir.z).normalized()
    var vel := Vector2(velocity.x, velocity.z).normalized()
    if dir.length() > 0.5 and wish.dot(vel) < -0.3:
        state = "skid"
```

### Fix 3: Match Acceleration
```gdscript
# Line 281, replace:
hv = hv.lerp(target, 1.0 - exp(-rate * dt))

# With (matches 2D):
hv = hv.lerp(target, rate * dt * 60.0)
```

## 📋 Animation Checklist

### States Present in 2D
- [x] idle, walk, run
- [x] jump, double_jump, triple_jump, fall
- [x] land, land_hard
- [x] crouch, crawl, slide, roll, recover
- [x] spin, pound_windup, pound_drop
- [x] pickup, throw
- [ ] **skid** ❌
- [ ] **carry** (partial - uses walk/run)
- [ ] **swim/water** ❌

## 🧪 Testing Checklist

### Movement Feel
- [ ] Walk speed matches (200 px/s)
- [ ] Run speed matches (400 px/s)
- [ ] Acceleration feels identical
- [ ] Jump reaches same height
- [ ] Air control feels right
- [ ] Landing impact matches

### Visual Quality
- [ ] Smooth rotation (no jitter)
- [ ] Clean state transitions
- [ ] Squash/stretch on landing
- [ ] Direction changes look natural
- [ ] Stacking animations sync

### Edge Cases
- [ ] 4-player stack moves correctly
- [ ] Skid triggers at right threshold
- [ ] Chain jumps work while turning
- [ ] Pound impact on other players
- [ ] Throw while running

## 📐 Constants Reference

### Conversion Factor
- 2D: pixels (200 walk, 400 run)
- 3D: world units × 50 = pixels
- Formula: `3D_value = 2D_value / 50.0`

### Key Timings
```
Coyote Time: 0.1s (both)
Jump Buffer: 0.12s (3D) vs 0.15s (2D) ⚠️
Chain Window: 0.28s (3D) vs 0.2s (2D) ⚠️
Spin Time: 0.45s (3D) vs 0.6s (2D) ⚠️
```

## 🛠️ Frame Generation Tool

### Location
`tools/make_figures.py`

### Generate 16 Directions
```python
# Add to make_figures.py:
ANGLES_16 = [i * 22.5 for i in range(16)]
DIR_NAMES_16 = [
    "S", "SSE", "SE", "ESE",
    "E", "ENE", "NE", "NNE",
    "N", "NNW", "NW", "WNW",
    "W", "WSW", "SW", "SSW"
]

for angle in ANGLES_16:
    rotated = rotate_sprite(frame, angle)
    # Optionally blend with neighbors for smoothness
    if angle % 45.0 != 0:
        prev = rotate_sprite(frame, angle - 22.5)
        next = rotate_sprite(frame, angle + 22.5)
        rotated = blend(prev, rotated, next, weights=[0.2, 0.6, 0.2])
    save_frame(rotated, state, DIR_NAMES_16[i])
```

### Run Generation
```bash
cd tools
python make_figures.py --directions 16 --output ../assets/map/figures/
```

## ⏱️ Time Estimates

| Task | Time | Impact |
|------|------|--------|
| Speed fixes | 30m | High |
| Skid animation | 4-6h | High |
| Jump tuning | 2-3h | High |
| 16-dir generation | 8-12h | Medium |
| Carry animations | 6-8h | Medium |
| Water system | 12-16h | Low |
| **Total to 1:1 parity** | **~40h** | - |

## 🎯 Success Metrics

### Minimum Viable Parity
- Movement speeds match within 5%
- All 2D states have 3D equivalent
- Players can't feel difference blind

### Polish Excellence
- 16 directions implemented
- Buttery smooth rotation
- Advanced visual effects
- Better than 2D feel

## 📚 Full Documentation
See: `.kiro/3D_MOVEMENT_PARITY_GUIDE.md`
