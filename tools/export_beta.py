"""Exports the shareable Windows build: ../dist/STACKERZ.exe and a zip to send to friends.

    python tools/export_beta.py                     # version "beta YYYY-MM-DD"
    python tools/export_beta.py --version "beta 2"

Needs Godot's export templates for the Godot version in use (in the editor: Editor >
Manage Export Templates > Download and Install; or the .tpz from godotengine.org
unpacked into %APPDATA%/Godot/export_templates/<version>.stable/).

It stamps scripts/core/build_info.gd with the version and a hash of what the game
runs on (scripts, scenes, levels, maps, project settings, sprite atlas), so online the
host turns away anyone on a different build instead of desyncing, then exports with
the "Windows Desktop" preset (export_presets.cfg: one exe with the game packed in)
and puts build_info.gd back to "dev". The zip holds the exe and tools/beta_readme.txt.

    python tools/export_beta.py --verify            # and test the exported binary online

--verify also exports ../dist/verify/STACKERZ_tests.exe (the same build with tests/
packed in, the "Windows Desktop (tests)" preset) and runs net_test and net_soak with
it: host and guest are the exported release binary, so a desync that only shows up
in exported builds (script compilation, missing files) fails here. Not for sharing.
"""
import concurrent.futures
import argparse
import datetime
import hashlib
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DIST = os.path.normpath(os.path.join(ROOT, "..", "dist"))
INFO = os.path.join(ROOT, "scripts", "core", "build_info.gd")
GUIDE = os.path.join(ROOT, "tools", "beta_readme.txt")
GODOT = os.environ.get("GODOT", "godot")
HASHED_DIRS = ("scripts", "scenes", "levels", "maps")
HASHED_FILES = ("project.godot", "assets/gen/atlas.json")
HASHED_EXT = (".gd", ".tscn", ".tres", ".json")


def build_id():
    """Hash of every file whose contents could change what the game simulates."""
    files = list(HASHED_FILES)
    for top in HASHED_DIRS:
        for d, _, names in os.walk(os.path.join(ROOT, top)):
            for n in names:
                if n.endswith(HASHED_EXT):
                    files.append(os.path.relpath(os.path.join(d, n), ROOT).replace("\\", "/"))
    h = hashlib.sha1()
    for rel in sorted(set(files)):
        path = os.path.join(ROOT, rel)
        if os.path.normpath(path) == os.path.normpath(INFO):
            continue
        h.update(rel.encode())
        h.update(open(path, "rb").read().replace(b"\r\n", b"\n"))
    return h.hexdigest()[:12]


def stamp(text, version, bid):
    text = re.sub(r'const VERSION := "[^"]*"', 'const VERSION := "%s"' % version, text)
    return re.sub(r'const ID := "[^"]*"', 'const ID := "%s"' % bid, text)


def export(preset, exe):
    """Runs one export; returns (ok, output lines worth showing)."""
    before = os.path.getmtime(exe) if os.path.exists(exe) else 0.0
    os.makedirs(os.path.dirname(exe), exist_ok=True)
    p = subprocess.run([GODOT, "--headless", "--path", ROOT, "--export-release", preset, exe],
                       capture_output=True, text=True, encoding="utf-8", errors="replace")
    out = (p.stdout + p.stderr).splitlines()
    problems = [l for l in out if re.search(r"ERROR|No export template|SCRIPT ERROR", l)]
    ok = p.returncode == 0 and os.path.exists(exe) and os.path.getmtime(exe) > before
    video = os.path.join(ROOT, "assets", "video")
    if ok and preset == "Web":  # (the title's backdrop and a phone's island arrivals: the page plays them)
        for f in os.listdir(video):
            if f.endswith(".mp4"):
                shutil.copy2(os.path.join(video, f), os.path.join(os.path.dirname(exe), f))
    return ok, problems if problems or ok else out[-20:]


def verify(test_exe):
    """The online tests, run by the exported release binary itself (host and guest)."""
    all_ok = True
    for suite in ("net_test", "net_soak"):
        p = subprocess.run([test_exe, "--headless", "--fixed-fps", "60", "--", "--scene=res://tests/%s.tscn" % suite],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=1500)
        lines = (p.stdout + p.stderr).splitlines()
        summary = next((l.strip() for l in reversed(lines) if re.search(r"\d+ passed, \d+ failed", l)), "no result")
        ok = p.returncode == 0 and summary.endswith(" 0 failed") and not any("SCRIPT ERROR" in l for l in lines)
        all_ok = all_ok and ok
        print("    %s %-9s %s" % ("ok  " if ok else "FAIL", suite, summary))
        for l in [l for l in lines if re.search(r"\bFAIL\b|SCRIPT ERROR", l)][:10]:
            print("        " + l.strip())
    return all_ok


def bake_islands():
    """The islands' ground, shores and prop shapes, made ahead of time (tools/bake_islands.gd: into assets/gen/islands),
    an island each side by side. One that fails is only built on the player's machine instead, as it used to be."""
    out = os.path.join(ROOT, "assets", "gen", "islands")
    shutil.rmtree(out, ignore_errors=True)  # (all made again: nothing left of an island that's gone)
    maps = [n[:-5] for n in sorted(os.listdir(os.path.join(ROOT, "maps"))) if n.endswith(".json")]
    def one(arg):
        p = subprocess.run([GODOT, "--headless", "--path", ROOT, "res://tools/bake_islands.tscn", "--", arg],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
        done = [l for l in (p.stdout + p.stderr).splitlines() if l.startswith("baked") or "SCRIPT ERROR" in l]
        return done or ["NOTE: nothing baked for %s" % arg]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for lines in pool.map(one, ["--map=" + m for m in maps] + ["--props", "--pictures"]):
            print("    " + "; ".join(lines))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", default="beta " + datetime.date.today().isoformat())
    ap.add_argument("--verify", action="store_true",
                    help="also export ../dist/verify/STACKERZ_tests.exe (the same build plus tests/) and run "
                         "net_test and net_soak with it, so the exported binary itself is checked online")
    ap.add_argument("--web", action="store_true",
                    help="also export the browser build to ../dist/web/ (plays online with the download by room code)")
    ap.add_argument("--publish-web", action="store_true",
                    help="with --web: after the checks pass, put the browser build on GitHub Pages "
                         "(the gh-pages branch of %s: %s)" % ("Quoats/STACKERZ", "https://quoats.github.io/STACKERZ/"))
    ap.add_argument("--shader-print", action="store_true", help="just what tools/web_shaders.json is compared with")
    args = ap.parse_args()
    if args.shader_print:
        print(shader_print())
        return 0
    version = args.version.replace('"', "'")
    # (the far islands' heights, for the maps as they are now: an island changed since is worked out live, only slower)
    subprocess.run([GODOT, "--headless", "--path", ROOT, "res://tools/far_heights.tscn"], capture_output=True)
    # (and their trails, planned ahead the same way)
    subprocess.run([GODOT, "--headless", "--path", ROOT, "res://tools/bake_trails.tscn"], capture_output=True)
    bake_islands()
    bid = build_id()
    exe = os.path.join(DIST, "STACKERZ.exe")
    test_exe = os.path.join(DIST, "verify", "STACKERZ_tests.exe")

    original = open(INFO, "rb").read()
    try:
        open(INFO, "wb").write(stamp(original.decode("utf-8"), version, bid).encode("utf-8"))
        print("exporting %s (build %s)..." % (version, bid))
        ok, problems = export("Windows Desktop", exe)
        test_ok, test_problems = export("Windows Desktop (tests)", test_exe) if ok and args.verify else (True, [])
        web_ok, web_problems = export("Web", os.path.join(DIST, "web", "index.html")) if ok and args.web else (True, [])
        if web_ok and args.web:
            brand_web(os.path.join(DIST, "web"))
        if not web_ok:
            print("web export FAILED")
            for l in web_problems[:20]:
                print("  " + l)
    finally:
        open(INFO, "wb").write(original)  # back to "dev"
    if not ok or not test_ok:
        print("export FAILED")
        for l in (problems if not ok else test_problems)[:20]:
            print("  " + l)
        return 1

    slug = re.sub(r"[^A-Za-z0-9.-]+", "-", version).strip("-")
    zip_path = os.path.join(DIST, "STACKERZ-%s.zip" % slug)
    guide = open(GUIDE, encoding="utf-8").read().replace("{VERSION}", "%s (%s)" % (version, bid[:8]))
    # the Wii Remote helper goes beside the exe (the game starts it): built with the compiler Windows has
    helper_dir = os.path.join(ROOT, "tools", "wiimote_helper")
    subprocess.run([sys.executable, os.path.join(helper_dir, "build.py")], check=False)
    helper = os.path.join(helper_dir, "bin", "wiimote_helper.exe")
    test_tool = os.path.join(helper_dir, "bin", "wiimote_test.exe")
    if os.path.exists(helper):
        import shutil
        shutil.copy(helper, os.path.join(DIST, "wiimote_helper.exe"))
        shutil.copy(os.path.join(helper_dir, "bin", "keyboard_helper.exe"), os.path.join(DIST, "keyboard_helper.exe"))
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(exe, "STACKERZ/STACKERZ.exe")
        if os.path.exists(helper):
            z.write(helper, "STACKERZ/wiimote_helper.exe")
            z.write(test_tool, "STACKERZ/wiimote_test.exe")
            z.write(os.path.join(helper_dir, "bin", "wiimote_pair.exe"), "STACKERZ/wiimote_pair.exe")
            z.write(os.path.join(helper_dir, "bin", "keyboard_helper.exe"), "STACKERZ/keyboard_helper.exe")
            z.write(os.path.join(helper_dir, "bin", "keyboard_test.exe"), "STACKERZ/keyboard_test.exe")
        z.writestr("STACKERZ/HOW TO PLAY.txt", guide.replace("\n", "\r\n"))
        # what the game's auto-updater (scripts/core/updater.gd) checks a download against and swaps in
        import json
        short = re.search(r"v\d+[\w.]*", version)
        z.writestr("STACKERZ/update.json", json.dumps({"version": short.group(0) if short else version, "build": bid[:12],
                                                        "files": [n[len("STACKERZ/"):] for n in z.namelist()]}))
    print("ok: %s (%.0f MB)" % (exe, os.path.getsize(exe) / 1e6))
    print("    %s (%.0f MB) - send this one to friends" % (zip_path, os.path.getsize(zip_path) / 1e6))
    for l in problems[:10]:
        print("    note: " + l)
    if args.verify:
        print("verifying the exported build online (two processes, a few minutes)...")
        if not verify(test_exe):
            print("VERIFY FAILED: don't share this build")
            return 1
        print("verified")
    if args.web and web_ok:
        print("    %s (the browser build)" % os.path.join(DIST, "web"))
        if args.publish_web:
            publish_web(version)
    return 0


## Godot's own icon and logo out of the browser build, ours in (tools/make_app_icon.py): the
## home screen icon (Apple touch icon), the tab's icon, and the logo while it loads.
def brand_web(web_dir):
    import shutil
    assets = os.path.join(ROOT, "assets")
    shutil.copy(os.path.join(assets, "app_icon_180.png"), os.path.join(web_dir, "index.apple-touch-icon.png"))
    shutil.copy(os.path.join(assets, "app_icon_144.png"), os.path.join(web_dir, "index.icon.png"))
    shutil.copy(os.path.join(assets, "gen", "logo.png"), os.path.join(web_dir, "index.png"))
    fresh_updates(web_dir)


SHADERS = os.path.join(ROOT, "tools", "web_shaders.json")  # (in tools/: not packed into the game)


def shader_print():
    """What the shader list was made from: every file with a shader in it (tools/record_shaders.js runs this too:
    python tools/export_beta.py --shader-print)."""
    h = hashlib.sha256()
    for d, _, names in sorted(w for top in ("scripts", "shaders") for w in os.walk(os.path.join(ROOT, top))):
        for n in sorted(names):
            if n.endswith((".gd", ".gdshader", ".gdshaderinc")):
                t = open(os.path.join(d, n), "rb").read().replace(b"\r\n", b"\n")
                if n.endswith(".gd"):  # (just the lines of a script's shaders, near enough: the ones that end in ;)
                    if b"shader_type" not in t:
                        continue
                    t = b"\n".join(l for l in t.split(b"\n") if l.rstrip().endswith((b";", b"{", b"}")))
                h.update(t)
    return h.hexdigest()


def fresh_updates(web_dir):
    """A new release takes over at once. Godot's offline service worker serves its cached copy
    first and only swaps in a new build once every tab using the old one is closed - and the
    website keeps its tab open - so players kept getting the last version. The new worker skips
    the wait and takes over; the page checks for a newer build before its engine starts, so any
    update is one reload on the loading screen - never a second load once the game's up."""
    sw = os.path.join(web_dir, "index.service.worker.js")
    s = open(sw, encoding="utf-8").read()
    old_install = "\tevent.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));"
    old_activate = "\t\treturn ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}));"
    assert s.count(old_install) == 1 and s.count(old_activate) == 1, "Godot's service worker changed: update fresh_updates()"
    s = s.replace(old_install, "\tself.skipWaiting();\n" + old_install)
    # ...and takes over the open pages (clients.claim) - but never reloads them: a reload under someone
    # who's already at the menu was the browser build's "second load". The page itself checks for a new
    # build before its engine starts (window.__szReady, below), so updating happens on the loading screen.
    assert s.count("\t\t\t// Remove old caches.\n") == 1, "Godot's service worker changed: update fresh_updates()"
    s = s.replace(old_activate, old_activate[:-4] + "\n\t}).then(() => self.clients.claim()));")
    open(sw, "w", encoding="utf-8").write(s)
    html = os.path.join(web_dir, "index.html")
    h = open(html, encoding="utf-8").read()
    # Every update happens in the first load, never after the game's up: the page asks version.json
    # (no cache) BEFORE the engine starts - the engine waits on window.__szReady, a couple of seconds
    # at most - and if this copy is old it clears it and reloads onto the new build while it's still on
    # the loading screen. (It used to start the cached old build at once and let the new service worker
    # reload the page under the menu a few seconds later: a second load for no reason anyone could see.)
    # Once started it only ever shows a bar to tap: coming back to the tab, and every few minutes, it
    # looks again (a phone resumes an open tab instead of reloading it).
    js = ""
    import time
    stamp = str(int(time.time()))
    open(os.path.join(web_dir, "build_stamp.txt"), "w").write(stamp)
    js += ("<script>(function(){var ME='" + stamp + "',t0=Date.now(),shown=false,started=false,go_on=null;"
           "window.__szReady=new Promise(function(r){go_on=function(){if(!started){started=true;r();}};});"
           "setTimeout(function(){go_on();},2500);"
           "function fresh(){var p=[];try{if(window.caches)p.push(caches.keys().then(function(k){"
           "return Promise.all(k.map(function(n){return caches.delete(n);}));}));"
           "var sw=navigator.serviceWorker;if(sw)p.push(sw.getRegistrations().then(function(r){"
           "return Promise.all(r.map(function(x){return x.unregister();}));}));}catch(e){}"
           "var go=function(){location.replace(location.pathname+'?u='+Date.now());};"
           "Promise.all(p).then(go,go);}"
           "function bar(){if(shown)return;shown=true;var b=document.createElement('div');"
           "b.textContent='A new version of STACKERZ is out. Tap here to update.';"
           "b.style.cssText='position:fixed;left:50%;bottom:12px;transform:translateX(-50%);z-index:99999;"
           "background:#ffd23a;color:#14101c;font:bold 16px sans-serif;padding:10px 18px;border-radius:10px;"
           "box-shadow:0 2px 10px #0008;cursor:pointer;max-width:92vw;text-align:center';"
           "b.onclick=fresh;document.body.appendChild(b);}"
           "function check(){fetch('version.json?t='+Date.now(),{cache:'no-store'}).then(function(r){return r.json();})"
           ".then(function(v){if(!v||!v.stamp||String(v.stamp)===ME){go_on();return;}"
           "var tried=0;try{tried=+sessionStorage.getItem('sz_fresh')||0;}catch(e){}"
           "if(!started&&Date.now()-tried>120000){try{sessionStorage.setItem('sz_fresh',Date.now());}catch(e){}fresh();}"
           "else{go_on();bar();}}).catch(function(){go_on();});}"
           "check();document.addEventListener('visibilitychange',function(){if(!document.hidden)check();});"
           "setInterval(check,300000);})();</script>")
    # the shaders the engine will ask for, built in the background first (tools/web_shaders.js)
    import shutil
    shutil.copy(SHADERS, os.path.join(web_dir, "web_shaders.json"))
    js += "<script>" + open(os.path.join(ROOT, "tools", "web_shaders.js"), encoding="utf-8").read() + "</script>"
    # ...and the ones it never draws with made light (tools/web_lean.js: after the above, which sees their text too)
    js += "<script>" + open(os.path.join(ROOT, "tools", "web_lean.js"), encoding="utf-8").read() + "</script>"
    if shader_print() != open(SHADERS + ".print").read().strip():
        print("    NOTE: shaders changed since tools/web_shaders.json was made: run tools/record_shaders.js again (see its top)")
    assert "</head>" in h
    h = h.replace("</head>", js + "</head>", 1)
    # (the engine starts once that check says this copy is the newest, or it timed out)
    start_old = "\t\tsetStatusMode('progress');\n\t\tengine.startGame({"
    end_old = "\t\t}, displayFailureNotice);\n\t}\n}());"
    assert h.count(start_old) == 1 and h.count(end_old) == 1, "Godot's web shell changed: update fresh_updates()"
    h = h.replace(start_old, "\t\tsetStatusMode('progress');\n"
                  "\t\tconst begin = engine.start;\n"
                  "\t\tengine.start = (...a) => window.__szShaders.then(() => begin.apply(engine, a));\n"
                  "\t\t(window.__szReady || Promise.resolve()).then(() => engine.startGame({", 1)
    h = h.replace(end_old, "\t\t}, displayFailureNotice));\n\t}\n}());", 1)
    open(html, "w", encoding="utf-8").write(h)


PAGES_REPO = "https://github.com/Quoats/STACKERZ.git"


def publish_web(version):
    """The browser build onto the repo's gh-pages branch (GitHub Pages serves it at
    https://quoats.github.io/STACKERZ/, the site's Play in browser). One commit, replaced each
    release, so the repo doesn't fill up with old builds; the main branch is never touched."""
    import shutil
    import tempfile
    work = tempfile.mkdtemp(prefix="stackerz_pages_")
    try:
        for f in os.listdir(os.path.join(DIST, "web")):
            shutil.copy(os.path.join(DIST, "web", f), work)
        open(os.path.join(work, ".nojekyll"), "w").close()
        with open(os.path.join(work, "version.txt"), "w") as f:
            f.write(version + chr(10))
        # what the website's Game page reads to show its Play in browser button (QuoatsSite server.js)
        import json
        size = sum(os.path.getsize(os.path.join(work, f)) for f in os.listdir(work) if f.startswith("index."))
        with open(os.path.join(work, "version.json"), "w") as f:
            short = re.search(r"v\d+[\w.]*", version)  # ("beta 24 players v12" -> "v12", like the Windows badge)
            stamp_file = os.path.join(DIST, "web", "build_stamp.txt")  # (fresh_updates: the page compares it)
            stamp = open(stamp_file).read().strip() if os.path.exists(stamp_file) else ""
            import hashlib  # (the updater keeps only a download with this checksum: scripts/core/updater.gd)
            with open(os.path.join(DIST, "STACKERZ-%s.zip" % version), "rb") as z:
                sha = hashlib.sha256(z.read()).hexdigest()
            json.dump({"version": short.group(0) if short else version, "build": build_id()[:12], "size": size,
                       "stamp": stamp, "sha256": sha}, f)
        run = lambda *a: subprocess.run(["git", *a], cwd=work, check=True, capture_output=True, text=True)
        run("init", "-q", "-b", "gh-pages")
        run("add", "-A")
        run("-c", "user.name=Quoats", "-c", "user.email=quoats@local", "commit", "-q", "-m",
            "STACKERZ in the browser: %s" % version)
        run("push", "-q", "-f", PAGES_REPO, "gh-pages")
        print("    published: https://quoats.github.io/STACKERZ/ (live in a minute or two)")
    except subprocess.CalledProcessError as e:
        print("    publishing FAILED: %s" % (e.stderr or e))
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
