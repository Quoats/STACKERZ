"""Runs only the test suites that cover what changed, fast, with short output.

    python tools/run_tests.py            # suites for files changed since the last green run
    python tools/run_tests.py --all      # everything
    python tools/run_tests.py sim net    # just these (prefixes work: sim, move, net, map, editor, world, smoke, levels)
    python tools/run_tests.py --list     # show what would run, run nothing
    python tools/run_tests.py --jobs 1   # one suite at a time (default: several at once, see JOBS)
    python tools/run_tests.py net_soak   # the online soak (every stage on two machines, ~4 min):
                                         # only when named, or with --soak (--all --soak: everything)
    python tools/run_tests.py net_slow   # a PC with a phone-speed guest on a laggy link, in real time (~4 min):
                                         # stalls, frame pacing, desyncs (tools/net_slow_soak.py); only when named
    python tools/run_tests.py net_crossplay  # the browser build (headless Chrome as a slow phone) against the
                                         # native build (tools/net_crossplay.py, ~6 min); only when named

Speed: suites run with `--fixed-fps 60`, which drops real-time pacing: the
simulation is identical (fixed 60 Hz steps), it just doesn't wait for the clock
(sim_test 140 s -> 6 s, net_test 42 s -> 4 s). And several run at once (JOBS):
each in a lane with its own user data folder (APPDATA), so their saves and
settings never meet; the online suites share one lane (their ports).

"Changed" means a different modification time from the last run where every
selected suite passed (tests/.last_green.json). A new script triggers a
`--import` first, so new class_name types are known. Output is one line per
suite plus any FAIL / SCRIPT ERROR lines.
"""
import fnmatch
import json
import os
import re
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor, as_completed

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
STAMP = os.path.join(ROOT, "tests", ".last_green.json")
GODOT = os.environ.get("GODOT", "godot")
JOBS = max(1, min(4, (os.cpu_count() or 4) // 3))  # suites at once (each Godot uses a few cores)
LANES = os.path.normpath(os.path.join(ROOT, "..", "dist", "test_lanes"))  # each lane's own user data (outside the repo)
_lane = threading.local()  # (this thread's lane: its APPDATA)
WATCH = ("scripts", "scenes", "tests", "levels", "maps", "tools", "project.godot", "assets/gen/atlas.json")

# Every suite, in the order they run (fastest first).
SUITES = ["check_levels", "moveset_test", "sim_test", "editor_flow", "map_test", "style_switch_test", "world_editor_flow", "ui_nav_test", "phone_fit", "mode3d_test", "levels3d_test", "goals_test", "pets_test", "bots_test",
          "net_test", "net_relay", "level_smoke", "net_soak", "net_soak24", "net_slow", "net_crossplay"]
# net_relay: net_test again over the online relay (room codes), with a relay of its own on RELAY_PORT
RELAY_JS = os.path.normpath(os.path.join(ROOT, "..", "..", "QuoatsSite", "relay.js"))
if not os.path.isfile(RELAY_JS):  # (a worktree: rebuild/.claude/worktrees/NAME, further down)
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from net_slow_soak import find_relay
    RELAY_JS = find_relay() or RELAY_JS
RELAY_PORT = 47124
OPT_IN = ["net_soak", "net_soak24", "net_slow", "net_crossplay"]
# about how long each takes (seconds; the slow ones start first when several run at once)
SLOW = {"map_test": 300, "bots_test": 60, "level_smoke": 180, "ui_nav_test": 80, "sim_test": 65, "mode3d_test": 30, "world_editor_flow": 16,
        "levels3d_test": 10, "phone_fit": 8}
# Suites that are a Python script of their own (they start their own relay, proxy, browser...)
PY_SUITES = {"net_slow": "net_slow_soak.py", "net_crossplay": "net_crossplay.py"}  # slow: runs only when named or with --soak (net_soak24: only when named)
# net_soak24: the soak again, with 24 players on two machines, on a few stages (a level, a minigame, a map)
SOAK24 = ["--", "--players=24", "--ticks=600", "--only=w1_1,minigame coin_rush,minigame dodgeball,map world_1"]

# Which suites cover which files (first match wins; anything else under scripts/ runs sim_test).
RULES = [
    (["scripts/game/bot_*.gd", "scripts/game/map_party_bot.gd", "scripts/game/map_boss_bot.gd", "scripts/game/map_nav.gd", "scripts/game/stack_sync.gd", "scripts/ui/bot*.gd",
      "scripts/ui/name_editor.gd", "tests/bots_test.gd"], ["bots_test", "moveset_test", "map_test", "mode3d_test", "sim_test", "ui_nav_test", "net_test"]),
    (["scripts/core/pet_growth.gd", "scripts/game/pet_*.gd", "scripts/map/pet_sanctuary.gd", "tests/pets_test.gd"], ["pets_test", "sim_test", "map_test"]),
    (["scripts/game/followers.gd", "scripts/map/map_followers.gd"], ["pets_test", "sim_test", "map_test"]),
    (["scripts/core/goals.gd", "scripts/game/remix.gd", "scripts/map/map_visitors.gd", "scripts/ui/night_podium.gd", "tests/goals_test.gd"],
     ["goals_test", "map_test", "sim_test"]),
    (["scripts/game/art.gd", "scripts/game/styles.gd", "scripts/game/vfx.gd", "tests/style_switch_test.gd", "tests/style_audit.gd",
      "assets/vfx/vfx.json"], ["style_switch_test", "sim_test", "map_test"]),
    (["scripts/ui/hud*.gd", "scripts/ui/icon_studio.gd", "scripts/ui/ui_cache.gd"],  # (the HUD: the islands' and the 3D levels' too)
     ["map_test", "ui_nav_test", "phone_fit", "levels3d_test", "sim_test"]),
    (["scripts/ui/*", "scripts/core/*_bridge.gd", "scripts/core/input_*.gd", "scripts/core/bindings.gd", "tests/ui_nav_test.gd"], ["ui_nav_test", "phone_fit", "net_test", "sim_test"]),
    (["tests/phone_fit.gd", "scripts/core/display_layout.gd"], ["phone_fit"]),
    (["tests/levels/moveset.json", "tests/moveset_test.gd", "scripts/game/player.gd", "scripts/game/stacking.gd",
      "scripts/core/tuning.gd", "scripts/core/input_*.gd", "scripts/core/*_bridge.gd", "scripts/core/bindings.gd"], ["moveset_test", "sim_test"]),
    (["scripts/net/*", "scripts/core/session.gd", "scripts/core/content.gd", "scripts/ui/lobby.gd",
      "tests/net_test.gd", "tests/maps/*"], ["net_test", "net_relay", "goals_test"]),
    (["scripts/game/world.gd"], ["sim_test", "net_test", "moveset_test", "goals_test"]),
    (["tests/levels3d_test.gd", "levels/*_3d.json"], ["levels3d_test", "check_levels"]),
    (["scripts/map/map_game.gd", "tests/mode3d_test.gd", "tools/make_3d_modes.py", "levels/minigames/*_3d.json"], ["mode3d_test", "map_test", "levels3d_test"]),
    (["scripts/map/world_map.gd"], ["map_test", "net_test", "mode3d_test", "levels3d_test"]),
    (["scripts/ui/world_editor.gd", "tests/world_editor_flow.gd"], ["world_editor_flow"]),
    (["scripts/map/*", "maps/*", "tests/map_test.gd", "tools/build_maps.py"], ["map_test", "world_editor_flow"]),
    (["scripts/ui/editor*.gd", "scripts/ui/creator.gd", "tests/editor_flow.gd"], ["editor_flow", "world_editor_flow"]),
    (["scripts/game/level.gd", "scripts/game/catalog.gd"], ["sim_test", "editor_flow", "moveset_test", "level_smoke"]),
    (["levels/*", "tools/build_levels.py", "tools/check_levels.py"], ["check_levels", "level_smoke", "editor_flow"]),
    (["scripts/entities/*"], ["sim_test", "level_smoke"]),
    (["tests/level_smoke.gd"], ["level_smoke"]),
    (["tests/sim_test.gd", "tests/levels/*"], ["sim_test"]),
    (["tests/net_soak.gd"], ["net_soak"]),
    (["project.godot", "scenes/*", "assets/gen/atlas.json"], ["sim_test", "editor_flow", "map_test"]),
    (["scripts/*"], ["sim_test"]),
]


def files_now():
    out = {}
    for w in WATCH:
        top = os.path.join(ROOT, w)
        if os.path.isfile(top):
            out[w] = os.path.getmtime(top)
            continue
        for d, _, names in os.walk(top):
            for n in names:
                if n.endswith((".gd", ".tscn", ".json", ".py", ".godot")) and not n.startswith("."):
                    rel = os.path.relpath(os.path.join(d, n), ROOT).replace("\\", "/")
                    out[rel] = os.path.getmtime(os.path.join(d, n))
    return out


def load_stamp():
    try:
        with open(STAMP) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def suites_for(changed):
    want = set()
    for path in changed:
        if path.startswith("tools/") and path not in ("tools/build_levels.py", "tools/check_levels.py", "tools/build_maps.py"):
            continue  # art / sound generators and this runner: nothing to test
        for pats, suites in RULES:
            if any(fnmatch.fnmatch(path, p) for p in pats):
                want.update(suites)
                break
    return [s for s in SUITES if s in want]


def lane_env():
    """This thread's lane's environment: its own APPDATA (Godot's user:// on Windows), or the usual one."""
    d = getattr(_lane, "dir", None)
    if not d:
        return None
    env = dict(os.environ)
    env["APPDATA"] = d
    env["STACKERZ_TEST_LANE"] = os.path.basename(d)  # (wall-clock checks know the machine is shared)
    return env


def run_godot(args, timeout=600):
    cmd = [GODOT, "--headless", "--fixed-fps", "60", "--path", ROOT] + args
    # Its output goes to a file as it runs (tests/logs, to look at live or after a hang). A script error stops a
    # suite's checks without ending it, so that ends it here too, rather than after the whole timeout.
    logs = os.path.join(LANES, "logs")
    os.makedirs(logs, exist_ok=True)
    scene = next((os.path.basename(a)[:-5] for a in args if a.endswith(".tscn")), "import")
    path = os.path.join(logs, scene + ("_relay" if any("--relay" in a for a in args) else "_24" if args[1:] == SOAK24 else "") + ".log")
    with open(path, "wb") as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT, env=lane_env())
        t0 = time.time()
        size, quiet = -1, time.time()
        note = ""
        while p.poll() is None:
            time.sleep(0.25)
            now = os.path.getsize(path)
            if now != size:
                size, quiet = now, time.time()
            if time.time() - t0 > timeout:
                note = "\nTIMED OUT after %d s" % timeout
            elif time.time() - quiet > 60 and b"SCRIPT ERROR" in open(path, "rb").read():
                note = "\nTIMED OUT: stopped, a script error and then nothing for a minute"
            if note:
                p.kill()
                p.wait()
                break
    out = open(path, encoding="utf-8", errors="replace").read()
    return (-1 if note else p.returncode), out + note


def run_suite(name):
    t0 = time.time()
    if name == "check_levels":
        p = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "check_levels.py")], capture_output=True, text=True,
                           env=lane_env())
        lines = [l for l in p.stdout.splitlines() if l.strip()]
        wip = [l for l in lines if "in progress" in l]  # levels still being built (no goal yet)
        bad = [l for l in lines if not l.rstrip().endswith("OK") and l not in wip]
        if p.returncode != 0 and not bad:
            bad = (p.stderr.strip().splitlines() or ["check_levels.py failed"])[-3:]
        return not bad, "%d levels checked%s" % (len(lines) - len(wip), ", %d in progress skipped" % len(wip) if wip else ""), \
            bad, time.time() - t0
    if name in PY_SUITES:
        try:
            p = subprocess.run([sys.executable, os.path.join(ROOT, "tools", PY_SUITES[name]), "--quiet"] if name == "net_slow" else
                               [sys.executable, os.path.join(ROOT, "tools", PY_SUITES[name])],
                               capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=2400, env=lane_env())
            out, code = p.stdout + p.stderr, p.returncode
        except subprocess.TimeoutExpired as e:
            out, code = (e.stdout or "") + "\nTIMED OUT", -1
        lines = out.splitlines()
        problems = [l.strip() for l in lines if re.search(r"\bFAIL\b|SCRIPT ERROR|TIMED OUT", l)]
        summary = next((l.strip() for l in reversed(lines) if re.search(r"\d+ passed, \d+ failed", l)), "")
        detail = next((l.strip() for l in lines if l.startswith(("net_slow:", "crossplay:"))), "")
        m = re.search(r"(\d+) failed", summary)
        ok = code == 0 and m is not None and m.group(1) == "0"
        return ok, (summary + ("  [" + detail + "]" if detail else "")) or "exit code %d" % code, problems[:15], time.time() - t0
    relay = None
    extra = SOAK24 if name == "net_soak24" else []
    if name == "net_relay":
        if not os.path.isfile(RELAY_JS):
            return False, "no relay", ["net_relay needs " + RELAY_JS], 0.0
        relay = subprocess.Popen(["node", RELAY_JS, str(RELAY_PORT)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                 env=lane_env())
        time.sleep(0.5)
        extra = ["--", "--relay=ws://127.0.0.1:%d/relay" % RELAY_PORT]
    scene = {"net_soak24": "net_soak", "net_relay": "net_test"}.get(name, name)
    try:
        code, out = run_godot(["res://tests/%s.tscn" % scene] + extra, timeout=1500 if name in ["net_soak", "net_soak24"] else (1100 if name == "map_test" else 600))  # (the soak plays every stage, the 3D levels too)
    finally:
        if relay:
            relay.kill()
    lines = out.splitlines()
    problems = [l.strip() for l in lines if re.search(r"\bFAIL\b|SCRIPT ERROR|Parse Error|TIMED OUT|^\s+at: .*res://", l)]
    summary = next((l.strip() for l in reversed(lines) if re.search(r"\d+ (passed|failed)", l)), "")
    if name == "level_smoke":
        rows = [l for l in lines if "furthest x" in l]
        summary = "%d levels ran" % len(rows)
        ok = code == 0 and len(rows) > 0 and not problems
    else:
        m = re.search(r"(\d+) failed", summary)
        ok = code == 0 and m is not None and m.group(1) == "0" and not any("SCRIPT ERROR" in l for l in problems)
    return ok, summary or "exit code %d" % code, problems[:15], time.time() - t0


def main():
    args = sys.argv[1:]
    now = files_now()
    stamp = load_stamp()
    if "--all" in args:
        chosen = [s for s in SUITES if s not in OPT_IN]
    elif [a for a in args if not a.startswith("--")]:
        names = [a for a in args if not a.startswith("--")]
        chosen = [s for s in SUITES if any(s.startswith(n) or n in s for n in names)]
        if "net_soak" in names:  # (the plain soak: not its 24 player cousin too)
            chosen = [s for s in chosen if s != "net_soak24" or "net_soak24" in names]
        chosen = [s for s in chosen if s not in OPT_IN or any(n in s for n in names if len(n) > 3)]
    else:
        changed = sorted(p for p, t in now.items() if stamp.get(p) != t)
        chosen = [n for n in suites_for(changed) if n not in OPT_IN]  # (the slow soaks: only when named; the export's
        # --verify runs the soak on the real build anyway)
        if not stamp:
            chosen = [s for s in SUITES if s not in OPT_IN]
            print("no record of a green run yet: running everything")
        elif changed:
            print("changed: %s%s" % (", ".join(changed[:8]), " (+%d more)" % (len(changed) - 8) if len(changed) > 8 else ""))
    if "--soak" in args and "net_soak" not in chosen:
        chosen.append("net_soak")
    if not chosen:
        print("nothing to run: no tested files changed since the last green run")
        return 0
    if "--list" in args:
        print("would run: " + ", ".join(chosen))
        return 0
    new_scripts = [p for p in now if p.endswith(".gd") and p not in stamp]
    if stamp and new_scripts:
        run_godot(["--import"], timeout=900)
    all_ok = True
    total = time.time()
    jobs = JOBS
    for a in args:
        if a.startswith("--jobs"):
            jobs = max(1, int(a.split("=", 1)[1] if "=" in a else args[args.index(a) + 1]))
    # the online suites in one lane, one after another (their ports); every other suite a lane of its own, so many at once
    online = [n for n in chosen if n.startswith("net_")]
    rest = [n for n in chosen if not n.startswith("net_")]
    rest.sort(key=lambda n: -SLOW.get(n, 1))  # (the longest first: they set how long the whole run takes)
    groups = ([online] if online else []) + [[n] for n in rest]
    print_lock = threading.Lock()

    def run_group(i, names):
        _lane.dir = os.path.join(LANES, names[0]) if jobs > 1 else None  # (a suite keeps its own: its caches stay warm)
        if _lane.dir:
            os.makedirs(_lane.dir, exist_ok=True)
        out = []
        for name in names:
            ok, summary, problems, secs = run_suite(name)
            with print_lock:
                print("%s  %-18s %s (%.0f s)" % ("ok  " if ok else "FAIL", name, summary, secs), flush=True)
                for l in problems:
                    print("        " + l, flush=True)
            out.append(ok)
        return out

    with ThreadPoolExecutor(max_workers=jobs) as pool:
        futures = [pool.submit(run_group, i, g) for i, g in enumerate(groups)]
        for f in as_completed(futures):
            all_ok = all(f.result()) and all_ok
    print("%s in %.0f s" % ("all green" if all_ok else "FAILURES", time.time() - total))
    if all_ok:  # mark files green only if every suite covering them just passed
        ran = set(chosen)
        for p, t in now.items():
            if stamp.get(p) != t and set(suites_for([p])) <= ran:
                stamp[p] = t
        with open(STAMP, "w") as f:
            json.dump(stamp, f)
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
