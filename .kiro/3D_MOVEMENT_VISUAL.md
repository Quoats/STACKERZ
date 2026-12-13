# 3D Movement System: Visual Comparison

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    2D PLATFORMER (Source)                    │
├─────────────────────────────────────────────────────────────┤
│  Player.gd (CharacterBody2D)                                │
│  • 1523 lines of code                                       │
│  • 20 animation states                                      │
│  • Pixel-based physics (px/s)                               │
│  • Single viewing angle                                     │
│  • Tuning.gd constants                                      │
└─────────────────────────────────────────────────────────────┘
                            ↓
                     (Mirrored in)
                            ↓
┌─────────────────────────────────────────────────────────────┐
│                3D WORLD MAP (Implementation)                 │
├─────────────────────────────────────────────────────────────┤
│  MapPlayer.gd (CharacterBody3D)                             │
│  • 700+ lines of code                                       │
│  • ~15 animation states (85% coverage)                      │
│  • World unit physics (units/s)                             │
│  • 8 directional angles (45° sectors)                       │
│  • Converted constants                                      │
└─────────────────────────────────────────────────────────────┘
```

## Movement Speed Comparison Chart

```
                 2D (px/s)    3D (units/s)   3D (px equiv)   Δ
─────────────────────────────────────────────────────────────────
Walk Speed       200          4.6            230             +15% ⚠️
Run Speed        400          7.2            360             -10% ⚠️
Gravity          2000         28.0           1400            -30% ⚠️
Max Fall         1500         30.0           1500            ✓
Jump Velocity    -900         9.0            -450            -50% ⚠️
Roll Speed       240          7.5            375             +56% ⚠️
Crawl Speed      160          1.8            90              -44% ⚠️

Legend: ✓ = matches  ⚠️ = needs tuning
Conversion: 1 world unit ≈ 50 pixels (character is ~55px tall)
```

## Animation State Matrix

```
State              2D    3D    Priority   Est. Hours
─────────────────────────────────────────────────────
idle               ✓     ✓     -          -
walk               ✓     ✓     -          -
run                ✓     ✓     -          -
jump               ✓     ✓     -          -
double_jump        ✓     ✓     -          -
triple_jump        ✓     ✓     -          -
fall               ✓     ✓     -          -
land               ✓     ✓     -          -
land_hard          ✓     ✓     -          -
skid               ✓     ❌    HIGH       4-6
crouch             ✓     ✓     -          -
crawl              ✓     ✓     -          -
slide              ✓     ✓     -          -
roll               ✓     ✓     -          -
recover            ✓     ✓     -          -
spin               ✓     ✓     -          -
pound_windup       ✓     ✓     -          -
pound_drop         ✓     ✓     -          -
pickup             ✓     ✓     -          -
throw              ✓     ✓     -          -
carry              ✓     ⚠️    MEDIUM     6-8
swim/water         ✓     ❌    LOW        12-16
─────────────────────────────────────────────────────
TOTALS            22    18    -          22-30 hrs
```

## Directional Sprite Rendering

### Current: 8 Directions

```
                    N (0°)
                     ↑
                     │
        NW (315°) ╱  │  ╲ NE (45°)
                ╱    │    ╲
              ╱      │      ╲
            ╱        │        ╲
    W (270°) ────────●──────── E (90°)
            ╲        │        ╱
              ╲      │      ╱
                ╲    │    ╱
        SW (225°) ╲  │  ╱ SE (135°)
                     │
                     ↓
                   S (180°)

8 sectors × 20 states = 160 animation sets
Sector size: 45° (noticeable jumps)
```

### Proposed: 16 Directions

```
                    N (0°)
                     ↑
                     │
                  NNW│NNE
             NW ──╱  │  ╲── NE
                ╱ WNW│ENE ╲
          W ──╱      │      ╲── E
             ╲  WSW  │  ESE ╱
             SW ──╲  │  ╱── SE
                  SSW│SSE
                     │
                     ↓
                   S (180°)

16 sectors × 20 states = 320 animation sets
Sector size: 22.5° (smooth rotation)
Memory: ~2x increase (~8MB per character)
```

## Visual Smoothness Comparison

```
8 Directions (Current):
┌────┬────┬────┬────┬────┬────┬────┬────┐
│ S  │ SE │ E  │ NE │ N  │ NW │ W  │ SW │  Rotation feels...
└────┴────┴────┴────┴────┴────┴────┴────┘  ⚠️ Slightly jerky
      ↑         ↑         ↑         ↑
   45° jump  45° jump  45° jump  45° jump

16 Directions (Proposed):
┌──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┬──┐
│S │  │SE│  │E │  │NE│  │N │  │NW│  │W │  │SW│  │  Rotation feels...
└──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┴──┘  ✓ Buttery smooth
   ↑    ↑    ↑    ↑    ↑    ↑    ↑    ↑
  22.5° 22.5° 22.5° 22.5° 22.5° 22.5° 22.5° 22.5°
```

## Physics Curve Comparison

### Acceleration (0 → Max Speed)

```
2D Approach (Linear Lerp):
velocity.x = lerp(velocity.x, target, 0.18)

Speed
 400 ┤                              ╭─────
     │                          ╭───╯
 300 ┤                      ╭───╯
     │                  ╭───╯
 200 ┤              ╭───╯
     │          ╭───╯
 100 ┤      ╭───╯
     │  ╭───╯
   0 └──┴───┴───┴───┴───┴───┴───┴───┴──→ Time
     0  0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8s

3D Approach (Exponential Decay):
velocity.x = lerp(velocity.x, target, 1.0 - exp(-14.0 * dt))

Speed
 400 ┤                         ╭──────────
     │                    ╭────╯
 300 ┤                ╭───╯
     │             ╭──╯
 200 ┤         ╭───╯
     │     ╭───╯
 100 ┤  ╭──╯
     │╭─╯
   0 └┴───┴───┴───┴───┴───┴───┴───┴───┴──→ Time
     0  0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8s

Difference: 3D reaches max speed ~0.1s faster (feels snappier)
```

## Jump Arc Comparison

```
2D Jump Arc (JUMP_VELOCITY = -900, GRAVITY = 2000):

 200 px ┤       ╭───╮                Height: ~202 px
        │      ╱     ╲               Duration: ~0.9s
 150    │     ╱       ╲              Horizontal: ~180-360 px
        │    ╱         ╲
 100    │   ╱           ╲
        │  ╱             ╲
  50    │ ╱               ╲
        │╱                 ╲
   0    └────────────────────╲─────→
        0  0.2  0.4  0.6  0.8  1.0s

3D Jump Arc (JUMP = 9.0, GRAVITY = 28.0):

 4 units┤       ╭───╮                Height: ~4.0 units (200px)
        │      ╱     ╲               Duration: ~0.65s ⚠️
 3      │     ╱       ╲              Horizontal: ~3-6 units
        │    ╱         ╲
 2      │   ╱           ╲
        │  ╱             ╲
 1      │ ╱               ╲
        │╱                 ╲
   0    └────────────────────╲─────→
        0  0.2  0.4  0.6  0.8  1.0s

Difference: 3D jump is ~28% shorter duration (feels rushed)
```

## Frame Generation Pipeline

```
┌──────────────────────────────────────────────────────────┐
│  Step 1: Source 2D Sprites                               │
│  ─────────────────────────────────────────────────────── │
│  res://assets/sprites/player_{color}/                    │
│    idle.png, walk.png, run.png, jump.png, etc.          │
│  (Side-view, pixel art, 4-8 frames per animation)       │
└──────────────────────────────────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────────┐
│  Step 2: Frame Generator (tools/make_figures.py)        │
│  ─────────────────────────────────────────────────────── │
│  For each animation state:                               │
│    For each angle in [0°, 22.5°, 45°, ... 337.5°]:     │
│      • Rotate sprite to angle                           │
│      • Apply isometric perspective skew                 │
│      • (Optional) Blend with neighbors for smoothness   │
│      • Export as state_DIR.png                          │
└──────────────────────────────────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────────┐
│  Step 3: Animation Sheets                                │
│  ─────────────────────────────────────────────────────── │
│  res://assets/map/figures/player_{color}/                │
│    idle_N.png, idle_NNE.png, idle_NE.png, ...           │
│    walk_N.png, walk_NNE.png, walk_NE.png, ...           │
│    (16 directions × 20 states × 4-8 frames)              │
└──────────────────────────────────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────────┐
│  Step 4: Runtime Loading (SpriteLibrary.gd)             │
│  ─────────────────────────────────────────────────────── │
│  func frames_for(color: int) -> SpriteFrames:           │
│    • Load all animation sheets into SpriteFrames        │
│    • Cache per player color                             │
│    • MapPlayer picks direction in _process()            │
└──────────────────────────────────────────────────────────┘
```

## Priority Action Map

```
┌─────────────────────────────────────────────────────────┐
│             CRITICAL PATH TO 1:1 PARITY                 │
├─────────────────────────────────────────────────────────┤
│                                                         │
│  Week 1: Core Feel (HIGH PRIORITY)                     │
│  ├─ Day 1-2: Speed & acceleration tuning (10h)         │
│  │   └─→ Match 2D physics curves exactly               │
│  ├─ Day 3-4: Skid animation implementation (6h)        │
│  │   └─→ Generate frames + detection logic             │
│  └─ Day 5: Jump arc refinement (3h)                    │
│      └─→ Test feel until indistinguishable             │
│                                                         │
│  Week 2: Visual Polish (MEDIUM PRIORITY)               │
│  ├─ Day 1-3: Generate 16-direction sprites (12h)       │
│  │   └─→ Run make_figures.py with new angles           │
│  ├─ Day 4: Carry animation system (8h)                 │
│  │   └─→ Design + implement distinct states            │
│  └─ Day 5: Squash/stretch polish (4h)                  │
│      └─→ Match 2D landing impact timing                │
│                                                         │
│  Week 3: Complete Features (LOW PRIORITY)              │
│  ├─ Day 1-2: Water/swimming system (16h)               │
│  │   └─→ Detection + physics + animations              │
│  └─ Day 3-5: Advanced effects (12h)                    │
│      └─→ Motion blur, trails, particles                │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

## Testing Methodology

```
┌──────────────────────────────────────────────────────────┐
│  COMPARATIVE TESTING PROTOCOL                            │
├──────────────────────────────────────────────────────────┤
│                                                          │
│  Setup: Side-by-side 2D level and 3D world map          │
│                                                          │
│  Test 1: Acceleration                                   │
│  ├─ Start at rest, press forward                        │
│  ├─ Measure time to reach max speed                     │
│  └─ Goal: <0.1s difference                              │
│                                                          │
│  Test 2: Deceleration                                   │
│  ├─ Run at max speed, release input                     │
│  ├─ Measure distance to stop                            │
│  └─ Goal: <10% difference                               │
│                                                          │
│  Test 3: Jump Height                                    │
│  ├─ Jump from standstill                                │
│  ├─ Measure peak height in pixels                       │
│  └─ Goal: Identical (±5px)                              │
│                                                          │
│  Test 4: Jump Distance                                  │
│  ├─ Run + jump                                          │
│  ├─ Measure horizontal travel                           │
│  └─ Goal: <15% difference                               │
│                                                          │
│  Test 5: Chain Jumps                                    │
│  ├─ Execute triple jump sequence                        │
│  ├─ Verify heights: J1 < J2 < J3                        │
│  └─ Goal: Same relative heights                         │
│                                                          │
│  Test 6: Blind Playtest                                 │
│  ├─ Players test both without knowing which             │
│  ├─ Ask: "Can you tell the difference?"                 │
│  └─ Goal: <30% can distinguish                          │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

## Success Dashboard

```
╔═══════════════════════════════════════════════════════════╗
║          1:1 PARITY ACHIEVEMENT TRACKER                   ║
╠═══════════════════════════════════════════════════════════╣
║                                                           ║
║  Movement Feel:                                           ║
║  ┌─────────────────────────────────┐                     ║
║  │ Walk Speed Match       [▓▓▓░░░░] 40%                  ║
║  │ Run Speed Match        [▓▓▓░░░░] 45%                  ║
║  │ Acceleration Curve     [▓▓▓▓░░░] 60%                  ║
║  │ Jump Arc Feel          [▓▓▓░░░░] 50%                  ║
║  │ Landing Impact         [▓▓▓▓▓░░] 70%                  ║
║  └─────────────────────────────────┘                     ║
║                                                           ║
║  Animation Coverage:                                      ║
║  ┌─────────────────────────────────┐                     ║
║  │ State Parity           [▓▓▓▓▓▓░] 85%                  ║
║  │ Direction Smoothness   [▓▓▓▓░░░] 50% (8 of 16)        ║
║  │ Transition Quality     [▓▓▓▓░░░] 60%                  ║
║  │ Visual Polish          [▓▓▓▓░░░] 55%                  ║
║  └─────────────────────────────────┘                     ║
║                                                           ║
║  Overall Progress:         [▓▓▓▓▓▓░] 85% Complete        ║
║                                                           ║
║  Estimated to 100%:        ~40 hours                      ║
║  Estimated to "Better":    ~60 hours                      ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝
```

---

**For detailed implementation guides, see:**
- `3D_MOVEMENT_PARITY_GUIDE.md` (full technical specs)
- `3D_MOVEMENT_QUICKREF.md` (quick reference)
