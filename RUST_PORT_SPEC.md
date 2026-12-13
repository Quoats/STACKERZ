# Would STACKERZ run better in Rust? (spec, 2026-11-23)

**Short answer: not enough to be worth a full port.** The game's own code is not what makes online
play feel laggy, and a full port would cost months and put the browser build at risk. If one part
turns out to be slow, move just that part to native code later (see "What to do instead").

## What the game is made of today

| Part | Size |
|---|---|
| Game code (GDScript, `scripts/`) | 53,500 lines in about 190 files |
| Tests (`tests/`) | 12,200 lines |
| Build tools, art and level generators (`tools/`, Python) | about 40 scripts |
| Engine | Godot 4.7.2: physics, drawing, UI, audio, networking, web export |

The heavy lifting (2D and 3D physics, drawing, sound, the network) is already done by Godot itself,
which is C++. Only the game rules, the bots, the menus and the HUD run as GDScript.

## What I measured

`tests/perf_probe.tscn`, headless on this PC (no drawing). Each case ran 600 ticks with P1 standing
still and everyone else a bot. A tick has 16.7 ms to fit in (60 a second).

- **Game tick:** the game's own code each tick, including the physics calls it makes.
- **Physics frame:** the whole physics frame, which adds Godot's own physics step.

The 3D map has no separate game-tick timer, so its row shows the whole physics frame.

| Stage | Players | Game tick, average | Game tick, 95% of ticks under | Physics frame, average | Load |
|---|---|---|---|---|---|
| w1_1 | 1 | 0.9 ms | 1.4 ms | 2.1 ms | 662 ms (first stage) |
| w1_1 | 4 | 3.1 ms | 6.1 ms | 17.9 ms | 90 ms |
| w1_1 | 12 | 4.5 ms | 8.8 ms | 17.2 ms | 267 ms |
| w1_1 | 24 | 6.7 ms | 10.0 ms | 16.7 ms | 108 ms |
| w3_4 (boss) | 24 | 6.1 ms | 9.3 ms | 11.3 ms | 76 ms |
| w6_2 | 4 | 1.9 ms | 3.0 ms | 9.1 ms | 78 ms |
| w6_2 | 24 | 5.5 ms | 7.5 ms | 11.8 ms | 85 ms |
| 3D map, world 1 | 4 | | | 5.0 ms | 89 ms |
| 3D map, world 1 | 24 | | | 5.9 ms | 142 ms |

What this says:
- With the usual 1-4 players, the game's own code takes 1-3 ms of the 16.7 ms a tick has. Making
  that 10 times faster would save 1-3 ms nobody can feel.
- At 24 players it is 5.5-7 ms. Even all bots, which think every tick, fit easily on this PC.
- The browser runs the same code slower, roughly 1.5-2.5 times by the usual WebAssembly numbers
  (not measured here). That puts 24 players at about 10-17 ms there: tight on a slow laptop. With
  4 players it is still only 2-8 ms.
- Ticks occasionally spike to 25-120 ms (stage starts, first use of an effect). Those spikes come
  from loading and setup, which a port to Rust wouldn't change.

## Why online feels laggy (and why Rust doesn't touch it)

From the v28 crossplay runs over the site's relay:
1. **The internet round trip.** Every machine waits for everyone's input (lockstep). The wait is the
   connection's delay plus a few ticks of safety, and it's the same in any language. v28 already
   shrinks it per machine (`Lockstep.lead`).
2. **Stage loads.** Most of the waiting happened while a stage loaded on one machine. That is
   Godot reading files and building the stage, mostly C++ already.
3. **The browser's frame timing.** A browser hands out frames in bursts, so a browser player sends
   input unevenly. That's how browsers schedule frames, not slow code.

None of these get faster in Rust. The fixes for them are network and loading work (see below).

## The options, compared

| Option | Gain | Cost | Risk |
|---|---|---|---|
| **A. Full port to a Rust engine** (Bevy or similar) | The game's own code becomes 10-50x faster, but that's 1-7 ms out of 16.7 ms | Rewrite all 53,500 lines, the menus, the HUD, the level and world editors, the tests and the web build; also replace Godot's physics, so every jump and stack must be retuned to feel the same. Many months | Very high. Lockstep needs both builds to agree bit for bit, so all of `DetMath`, the map grid and the corrections would have to be rebuilt and re-proven |
| **B. Keep Godot, move code to Rust** (godot-rust, GDExtension) | The same speed-up, for the parts moved | Weeks per part moved, plus the glue code | High for the site: Rust in Godot's browser build is still marked experimental. It needs special export templates and a pinned old emscripten. Online, both builds must run the same code, so Windows-only Rust isn't an option |
| **C. Keep Godot, speed up the hot spots in GDScript** | Usually 2-5x on the part fixed | Days | Low, and the tests already cover determinism |
| **D. If C isn't enough: one hot spot as native code built into the engine** | 10-50x for that part | A week or two, plus building custom web and Windows export templates | Medium. An engine module is the most reliable route that also works in the browser build |

## Recommendation

1. **Don't port the whole project.** The measured cost of the game's own code is small at normal
   player counts. The lag people feel comes from the network, loading and browser timing.
2. **Next, measure in the browser.** Run `perf_probe` in the web build on a weak laptop, to learn
   the real slowdown there instead of the 1.5-2.5x guess.
3. **Work on what people feel first:**
   - Load the next stage in the background while the current one ends, so nobody waits at load.
   - Flag a slow machine to the host.
   - Smooth the browser's input bursts.
4. **Profile before touching code.** If 24 players in a browser is ever too slow, find the slowest
   part (probably bot thinking or entity updates), rewrite it in GDScript first (option C), and
   move it to native code only if that isn't enough (option D).

## If we ever do it anyway

Port in this order, each step behind the existing tests (`sim_test`, `net_test`, `net_soak`):
1. Fixed-point maths and the input format (`DetMath`, `InputFrame`). Small, and pure maths.
2. Bot thinking (`BotBrain`, `BotTactics`). It costs the most when the game is full of bots, and it
   doesn't draw anything.
3. Entity updates in levels.

Leave the menus, HUD, editors and drawing in Godot. Rust gains nothing there, and they're most of
the code.

Sources: [godot-rust: Export to Web](https://godot-rust.github.io/book/toolchain/export-web.html),
[godot-rust 2025 in review](https://godot-rust.github.io/dev/godot-rust-2025-review),
[Godot docs: Exporting for the Web](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_web.html),
[bevy_ggrs](https://github.com/gschup/bevy_ggrs).
