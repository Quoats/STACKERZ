# Documentation Index - Stackerz Project

## 📚 Complete Documentation Suite

### 🎮 3D Movement System (NEW)
**Goal**: Achieve 1:1 parity between 2D platformer and 3D world map movement, plus enhancements

1. **3D_MOVEMENT_PARITY_GUIDE.md** (Primary Technical Doc)
   - Complete movement constant comparison
   - Animation state analysis (20 in 2D, 15 in 3D)
   - Missing features breakdown
   - Three frame generation approaches
   - ~40 hour implementation roadmap
   - Testing protocol and success criteria

2. **3D_MOVEMENT_QUICKREF.md** (Quick Reference)
   - TL;DR status overview
   - 30-minute quick wins
   - Priority-ordered action items
   - Time estimates per task
   - Testing checklists

3. **3D_MOVEMENT_VISUAL.md** (Visual Diagrams)
   - Side-by-side comparison charts
   - 8-dir vs 16-dir rotation diagrams
   - Physics curve visualizations
   - Frame generation pipeline
   - Progress dashboard (85% complete)

**Key Findings:**
- ✅ 85% complete - mostly functional
- ⚠️ Walk 15% too fast, run 10% too slow
- ❌ Missing: skid animation, carry states, swimming
- 🎨 8 directions work, 16 would be smoother
- ⏱️ ~40 hours to full parity, ~60 to excellence

---

### ⚡ Gameplay Features (Power-Up Menu, Goal Flags, Nameplates)

4. **HANDOFF.md** (Comprehensive Handoff)
   - Investigation results for 3 requested features
   - Feature 1: Red goal flags ✅ COMPLETE (already in codebase)
   - Feature 2: 2D nameplates ✅ COMPLETE (already matches 3D)
   - Feature 3: Visual power-up menu 🚧 80% COMPLETE
   - Architecture notes (Session API, InputFrame, Art)
   - ~150 lines of code remaining
   - Integration instructions

5. **QUICKREF.md** (Quick Status)
   - TL;DR: 2 of 3 features done
   - Power menu framework created
   - Missing: sharing, input, integration
   - Session API cheat sheet

6. **implementation_summary.md** (Technical Details)
   - What's implemented vs. what remains
   - Code snippets for missing work
   - Testing checklist

---

### 📋 Other Specifications

7. **requirements.md**
   - Full 2D/3D editor parity requirements
   - Separate feature (not related to above)

---

## 🎯 Quick Navigation

### For New Claude Sessions:

**Working on 3D Movement?**
→ Start with `3D_MOVEMENT_QUICKREF.md`
→ Deep dive: `3D_MOVEMENT_PARITY_GUIDE.md`
→ Visual reference: `3D_MOVEMENT_VISUAL.md`

**Working on Power-Up Menu?**
→ Start with `QUICKREF.md`
→ Full context: `HANDOFF.md`
→ Implementation: `implementation_summary.md`

**Starting Fresh?**
→ Read `HANDOFF.md` for gameplay features status
→ Read `3D_MOVEMENT_PARITY_GUIDE.md` for movement system

---

## 📊 Project Status Summary

### Completed ✅
- Red interactive goal flags with 10s countdown
- 2D player stack nameplates (matches 3D format)
- 3D world map movement (85% parity with 2D)
- Visual power-up menu framework

### In Progress 🚧
- Power-up sharing mechanic (~80 lines)
- Multi-player input integration (~60 lines)
- World map menu hookup (~20 lines)

### Planned 📋
- 3D movement polish to 1:1 parity (~40 hours)
- 16-direction sprite generation (~8-12 hours)
- Missing animation states (skid, carry, swim)
- Visual effects and polish

---

## 🛠️ Key Files Reference

### Movement System
- `scripts/game/player.gd` - 2D player (1523 lines)
- `scripts/map/map_player.gd` - 3D player (700+ lines)
- `scripts/core/tuning.gd` - Movement constants
- `tools/make_figures.py` - Frame generation tool

### UI & Menus
- `scripts/ui/hud.gd` - HUD and player chips
- `scripts/ui/power_storage_menu.gd` - NEW visual menu
- `scripts/map/map_menus.gd` - World map menus
- `scripts/map/world_map.gd` - Integration point

### Game State
- `scripts/core/session.gd` - Player data, storage API
- `scripts/core/input_frame.gd` - Input system
- `scripts/game/catalog.gd` - Entity definitions
- `scripts/entities/pickups.gd` - Goal flags, power-ups

---

## 💡 Implementation Priorities

### Immediate (High Value, Low Effort)
1. 3D speed tuning (30 minutes)
2. Skid animation (4-6 hours)
3. Power-up sharing mechanic (8-10 hours)

### Short Term (1-2 Weeks)
4. 16-direction sprite generation (8-12 hours)
5. Power-up menu integration (4-6 hours)
6. Jump arc refinement (2-3 hours)

### Medium Term (2-4 Weeks)
7. Carry animation system (6-8 hours)
8. Squash/stretch polish (4-6 hours)
9. Visual effects pass (8-12 hours)

### Long Term (1-2 Months)
10. Water/swimming system (12-16 hours)
11. Advanced effects (motion blur, trails)
12. Performance optimization

---

## 📈 Success Metrics

**3D Movement Parity:**
- [ ] Walk/run speeds match within 5%
- [ ] Acceleration curves feel identical
- [ ] Jump arcs reach same heights
- [ ] All 2D states have 3D equivalents
- [ ] 16-direction rotation implemented
- [ ] Blind playtest: <30% can distinguish

**Power-Up Menu:**
- [x] Visual framework created
- [x] Color-coded player panels
- [x] Animated sprites
- [ ] Power-up sharing works
- [ ] Multi-player input integrated
- [ ] Menu opens from world map

---

**Last Updated**: Session with Claude Sonnet 4.5
**Project**: Stackerz (Godot 4.3)
**Location**: `c:\Users\Administrator\Desktop\ProjectPlatformer\rebuild\`
