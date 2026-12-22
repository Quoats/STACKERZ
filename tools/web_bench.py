"""Export a browser build that starts in tests/web_bench.tscn (the "Web (bench)" preset: the game plus tests/).

    python tools/web_bench.py [--players=8] [--scene=res://tests/cosmetic_compare.tscn]

Writes it to dist/web_bench (never dist/web, the build the site gets). Serve it with
    python -m http.server 8061 --directory dist/web_bench
and open http://localhost:8061/ : the table shows up in the browser console (BENCH lines) and in window.__bench.
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(os.path.dirname(ROOT), "dist", "web_bench")
GODOT = os.environ.get("GODOT", "godot")


def main():
    scene = next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--scene=")), "res://tests/web_bench.tscn")
    args = ["--", "--scene=" + scene] + [a for a in sys.argv[1:] if a.startswith("--players=") or a.startswith("--quality=") or a.startswith("--only=") or a.startswith("--page=")]
    os.makedirs(OUT, exist_ok=True)
    html = os.path.join(OUT, "index.html")
    p = subprocess.run([GODOT, "--headless", "--path", ROOT, "--export-release", "Web (bench)", html],
                       capture_output=True, text=True)
    if not os.path.exists(html):
        print(p.stdout[-3000:], p.stderr[-3000:])
        sys.exit("export failed")
    page = open(html, encoding="utf-8").read()
    page, n = re.subn(r'"args":\[\]', '"args":' + json.dumps(args), page, count=1)
    if n != 1:
        sys.exit("couldn't set the start arguments in index.html")
    open(html, "w", encoding="utf-8").write(page)
    print("ok:", OUT, args)


if __name__ == "__main__":
    main()
