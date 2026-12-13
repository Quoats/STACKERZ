"""The slow-peer soak: online play between a PC and a phone-speed machine on a bad connection, in real time.

    python tools/net_slow_soak.py                 # a few stages; about 2 minutes
    python tools/net_slow_soak.py --only "w1_1,minigame coin_rush,map world_1" --slow 18,3,180 --lag 70 --jitter 50
    python tools/net_slow_soak.py --fast          # no throttle, no lag: the baseline

The host is this PC's Godot (headless, on the clock, 60 frames a second). The guest is a second headless
Godot that joins over a local relay through tools/lag_proxy.js (lag, jitter and spikes on its link) and
runs slowly on purpose (net_soak --slow: a phone's frame cost, tick cost and garbage-collection
hiccups). Both run net_soak's bots on the same stages and compare state hashes. Prints, for each
machine: stalls (ticks spent waiting for the other), desyncs, and frame pacing (frames the game stood
still in, the longest it stood still). Fails on any desync, a stage that didn't run, or pacing worse
than the limits (--max-frozen, --max-freeze-ms). run_tests.py runs it as the suite `net_slow`.
"""
import argparse
import os
import re
import socket
import subprocess
import sys
import time

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GODOT = os.environ.get("GODOT", "godot")


def find_relay():
    d = ROOT
    for _ in range(8):  # (rebuild/../../QuoatsSite, from a worktree too)
        p = os.path.join(d, "QuoatsSite", "relay.js")
        if os.path.isfile(p):
            return p
        d = os.path.dirname(d)
    return None


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    port = s.getsockname()[1]
    s.close()
    return port


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="w1_1,minigame coin_rush,map world_1")
    ap.add_argument("--ticks", type=int, default=900)
    ap.add_argument("--slow", default="14,2,150", help="guest FRAME_MS,TICK_MS,HICCUP_MS")
    ap.add_argument("--lag", type=int, default=60)
    ap.add_argument("--jitter", type=int, default=40)
    ap.add_argument("--spike", type=int, default=200)
    ap.add_argument("--spike-every", type=int, default=5000)
    ap.add_argument("--fast", action="store_true", help="no throttle and no lag (the baseline)")
    ap.add_argument("--max-frozen", type=float, default=8.0, help="%% of the host's frames the game may stand still in")
    ap.add_argument("--max-freeze-ms", type=int, default=400, help="longest the host may stand still (after the start)")
    ap.add_argument("--players", type=int, default=3)
    ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()
    relay_js = find_relay()
    if relay_js is None:
        print("FAIL net_slow needs QuoatsSite/relay.js\n0 passed, 1 failed")
        return 1
    relay_port, proxy_port = free_port(), free_port()
    procs = []
    try:
        procs.append(subprocess.Popen(["node", relay_js, str(relay_port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        lag = [0, 0, 0, 0] if a.fast else [a.lag, a.jitter, a.spike, a.spike_every]
        procs.append(subprocess.Popen(["node", os.path.join(ROOT, "tools", "lag_proxy.js"), str(proxy_port), str(relay_port)]
                                      + [str(x) for x in lag], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        time.sleep(0.7)
        args = ["--", "--relay=ws://127.0.0.1:%d/relay" % relay_port, "--guest-relay=ws://127.0.0.1:%d/relay" % proxy_port,
                "--realtime", "--only=" + a.only, "--ticks=%d" % a.ticks, "--players=%d" % a.players]
        if not a.fast:
            args.append("--slow=" + a.slow)
        cmd = [GODOT, "--headless", "--max-fps", "60", "--path", ROOT, "res://tests/net_soak.tscn"] + args
        t0 = time.time()
        p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=1500)
        out = p.stdout + p.stderr
    finally:
        for q in procs:
            q.kill()
    guest_log = ""
    m = re.search(r"guest log: (.*)", out)
    if m and os.path.isfile(m.group(1).strip()):
        guest_log = open(m.group(1).strip(), encoding="utf-8", errors="replace").read()
    lines = out.splitlines()
    if not a.quiet:
        for l in lines:
            if re.search(r"^\s+(ok|FAIL)\s|pace round|pacing:|smoothness|DESYNC|SCRIPT ERROR|\bFAIL\b|input delay", l):
                print("host  | " + l.strip())
        for l in guest_log.splitlines():
            if re.search(r"pace round|pacing:|smoothness|DESYNC|SCRIPT ERROR|desyncs seen|slow machine|offline", l):
                print("guest | " + l.strip())
    passed = failed = 0
    m = re.search(r"(\d+) passed, (\d+) failed", out)
    if m:
        passed, failed = int(m.group(1)), int(m.group(2))
    else:
        failed += 1
        print("  FAIL the soak didn't finish (exit %d)" % p.returncode)
    hp = re.search(r"host pacing: (\d+) rounds, ([\d.]+) ticks a second, (\d+) of (\d+) frames hitched \(([\d.]+)%\), longest freeze (\d+) ms", out)
    gp = re.search(r"guest pacing: .*", guest_log)
    desyncs = len(re.findall(r"DESYNC in round", out)) + len(re.findall(r"DESYNC in round", guest_log))
    stalls = sum(int(x) for x in re.findall(r"stalls\s+(\d+)", out))
    print("net_slow: host stalls %d, desyncs %d; host %s; %s" % (stalls, desyncs, hp.group(0) if hp else "no pacing", gp.group(0) if gp else "guest: no pacing"))
    if desyncs:
        failed += 1
        print("  FAIL %d desyncs" % desyncs)
    if hp and float(hp.group(5)) > a.max_frozen:
        failed += 1
        print("  FAIL the host hitched in %s%% of its frames (limit %s%%)" % (hp.group(5), a.max_frozen))
    else:
        passed += 1
    if hp and int(hp.group(6)) > a.max_freeze_ms:
        failed += 1
        print("  FAIL the host stood still for %s ms once (limit %d ms)" % (hp.group(6), a.max_freeze_ms))
    else:
        passed += 1
    print("%d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
