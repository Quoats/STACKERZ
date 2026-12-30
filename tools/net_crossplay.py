"""Crossplay check, PC build against the browser build dressed as a slow phone, in real time, on one PC.

    python tools/net_crossplay.py                       # exports the web build, a few stages, ~3 min
    python tools/net_crossplay.py --web DIR             # use a web export already in DIR (its index.html)
    python tools/net_crossplay.py --only "w1_1,map world_1" --cpu 6 --lag 80 --jitter 60

The host is this PC's Godot (headless, the native build: what the download runs) running net_soak with
every player on it (--external-guest). The guest is the browser build (the Compatibility renderer, wasm,
Emscripten's maths) in a hidden Chrome that looks like an Android phone (its user agent, touch, a
phone's screen: Session.phone_web) with its processor slowed down (DevTools CPU throttling, --cpu), and
its link to a local relay goes through tools/lag_proxy.js (lag, jitter, spikes). The guest has no players
of its own, but it simulates every stage along with the host and sends its frames and state hashes, so:
  - a stage whose simulation comes out differently in wasm than native shows up as a desync (FAIL);
  - the host's stalls and frame pacing show how a slow phone feels to the PC player.
Ports: the page is served on 8060 (the relay lets that origin in) and the relay and proxy pick free ones.
"""
import argparse
import http.server
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
GODOT = os.environ.get("GODOT", "godot")
sys.path.insert(0, HERE)
from net_slow_soak import find_relay, free_port  # noqa: E402

PAGE_PORT = 8060


def kill_tree(p):
    if p is None or p.poll() is not None:
        return
    if os.name == "nt":
        subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    else:
        p.kill()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--web", default="", help="a web export to use (else one is exported to a temp folder)")
    ap.add_argument("--only", default="w1_1,minigame coin_rush,map world_1")
    ap.add_argument("--ticks", type=int, default=900)
    ap.add_argument("--players", type=int, default=2)
    ap.add_argument("--cpu", type=float, default=4.0, help="Chrome CPU slow-down (1: none)")
    ap.add_argument("--desktop", action="store_true", help="a desktop browser, not a phone")
    ap.add_argument("--lag", type=int, default=60)
    ap.add_argument("--jitter", type=int, default=40)
    ap.add_argument("--spike", type=int, default=200)
    ap.add_argument("--spike-every", type=int, default=5000)
    ap.add_argument("--hitch", action="store_true", help="the browser says what its long frames were (scripts/core/hitch_log.gd): see --keep")
    ap.add_argument("--keep", default="", help="copy the browser's console log here")
    ap.add_argument("--host", default="", help="host with this exported game (../dist/verify/STACKERZ_tests.exe: the same "
                    "build as --web, or it's turned away), not the project")
    a = ap.parse_args()
    relay_js = find_relay()
    if relay_js is None:
        print("FAIL needs QuoatsSite/relay.js\n0 passed, 1 failed")
        return 1
    work = tempfile.mkdtemp(prefix="stackerz_crossplay_")
    web = os.path.join(work, "web")
    if a.web:  # (a copy: the page is changed below, and this one may be about to be published)
        shutil.copytree(a.web, web)
    else:
        os.makedirs(web, exist_ok=True)  # (Godot won't make the folder)
        print("exporting the web build...")
        p = subprocess.run([GODOT, "--headless", "--path", ROOT, "--export-release", "Web", os.path.join(web, "index.html")],
                           capture_output=True, text=True, encoding="utf-8", errors="replace")
        if not os.path.isfile(os.path.join(web, "index.html")):
            print("FAIL web export\n" + (p.stdout + p.stderr)[-2000:] + "\n0 passed, 1 failed")
            return 1
    page = os.path.join(web, "index.html")
    html = open(page, encoding="utf-8").read()
    if "serviceWorker" in html:  # (no service worker: it would keep serving an older export)
        open(page, "w", encoding="utf-8").write(html.replace("serviceWorker", "__noSW"))

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *args, **kw):
            super().__init__(*args, directory=web, **kw)

        def end_headers(self):
            self.send_header("Cross-Origin-Opener-Policy", "same-origin")
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
            self.send_header("Cache-Control", "no-store")
            super().end_headers()

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(("127.0.0.1", PAGE_PORT), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    relay_port, proxy_port = free_port(), free_port()
    room = os.path.join(work, "room.txt")
    browser_log = os.path.join(work, "browser.log")
    procs = []
    host = guest = None
    try:
        procs.append(subprocess.Popen(["node", relay_js, str(relay_port)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        procs.append(subprocess.Popen(["node", os.path.join(HERE, "lag_proxy.js"), str(proxy_port), str(relay_port),
                                       str(a.lag), str(a.jitter), str(a.spike), str(a.spike_every)],
                                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL))
        time.sleep(0.7)
        host_out = os.path.join(work, "host.log")
        hf = open(host_out, "w", encoding="utf-8")
        run = [a.host, "--headless", "--max-fps", "60", "--", "--scene=res://tests/net_soak.tscn"] if a.host else \
            [GODOT, "--headless", "--max-fps", "60", "--path", ROOT, "res://tests/net_soak.tscn", "--"]
        host = subprocess.Popen(run + [
                                 "--relay=ws://127.0.0.1:%d/relay" % relay_port, "--external-guest=" + room,
                                 "--only=" + a.only, "--ticks=%d" % a.ticks, "--stage-limit=%d" % (120 if a.desktop else 240), "--players=%d" % a.players],
                                stdout=hf, stderr=subprocess.STDOUT)
        for _ in range(600):
            if os.path.isfile(room) and open(room).read().strip():
                break
            time.sleep(0.1)
        code = open(room).read().strip()
        url = "http://127.0.0.1:%d/?join=%s&relay=ws://127.0.0.1:%d/relay" % (PAGE_PORT, code, proxy_port) + ("&hitch" if a.hitch else "")
        print("room %s; the browser joins as a %s at cpu x%s, link %d ms + %d jitter" % (
            code, "desktop" if a.desktop else "phone", a.cpu, a.lag, a.jitter))
        guest = subprocess.Popen(["node", os.path.join(HERE, "web_guest.js"), url, browser_log, str(a.cpu),
                                  "0" if a.desktop else "1", "1500"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(1000):  # (turned away, or never got there: say so now, not in half an hour)
            if host.poll() is not None:
                break
            seen = open(host_out, encoding="utf-8", errors="replace").read()
            if "Out of bounds get index '0'" in seen or re.search(r"different version|can't play together", seen):
                print("FAIL the browser never joined: is the host the same build?")
                break
            time.sleep(1.0)
        hf.close()
    finally:
        kill_tree(guest)
        kill_tree(host)
        for q in procs:
            kill_tree(q)
        server.shutdown()
    out = open(host_out, encoding="utf-8", errors="replace").read()
    blog = open(browser_log, encoding="utf-8", errors="replace").read() if os.path.isfile(browser_log) else ""
    if not a.keep and "DESYNC in round" in out + blog:  # (rare ones may not come again: both sides' states, to compare)
        a.keep = os.path.join(ROOT, "..", "dist", "desync_%s.log" % time.strftime("%m%d_%H%M%S"))
        print("both sides' logs kept: " + os.path.normpath(a.keep))
    if a.keep:
        shutil.copy(browser_log, a.keep)
        shutil.copy(host_out, a.keep + ".host.log")
    for l in out.splitlines():
        if re.search(r"^\s+(ok|FAIL)\s|pace round|pacing:|DESYNC|SCRIPT ERROR|\bFAIL\b|joined from", l):
            print("host    | " + l.strip())
    for l in blog.splitlines():
        if re.search(r"smoothness|over here|DESYNC|SCRIPT ERROR|EXCEPTION|offline|web_guest", l):
            print("browser | " + l.strip())
    desyncs = len(re.findall(r"DESYNC in round", out)) + len(re.findall(r"DESYNC in round", blog))
    m = re.search(r"(\d+) passed, (\d+) failed", out)
    print("crossplay: %d desyncs (host + browser), host stalls %d; %s" % (
        desyncs, sum(int(x) for x in re.findall(r"stalls\s+(\d+)", out)),
        (re.search(r"host pacing: .*", out) or re.search(r"$", "")).group(0)))
    passed, failed = (int(m.group(1)), int(m.group(2))) if m else (0, 1)
    if desyncs and failed == 0:
        failed = 1
    print("%d passed, %d failed" % (passed, failed))
    shutil.rmtree(work, ignore_errors=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
