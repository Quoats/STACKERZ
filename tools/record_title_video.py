"""Make a new STACKERZ title video (the browser build's title backdrop), start to finish, in one go:

    python tools/record_title_video.py            (about 6-10 minutes; nothing opens on screen)

It exports the web build to a temp folder, records every title island there in a hidden (headless) Chrome
at a fixed 24 frames a second (title.gd ?titlecap), then encodes assets/video/title.mp4
(make_title_video.py - its options pass through: --islands 1 --use 3 --width 1280 --crf 26). By default only
the first island is recorded and made into a simple forward-and-back loop; --islands 8 records them all.
Run it when the islands have changed enough to be worth it; exports never run it by themselves.
"""
import http.server
import os
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import export_beta  # noqa: E402

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
PORT = 8077


def main() -> None:
    islands = 1
    for i, arg in enumerate(sys.argv):
        if arg == "--islands" and i + 1 < len(sys.argv):
            islands = int(sys.argv[i + 1])
    work = tempfile.mkdtemp(prefix="stackerz_titlevid_")
    web, frames = os.path.join(work, "web"), os.path.join(work, "frames")
    os.makedirs(web)
    os.makedirs(frames)
    print("exporting the web build...")
    export_beta.export("Web", os.path.join(web, "index.html"))
    page = os.path.join(web, "index.html")
    html = open(page, encoding="utf-8").read()
    html = html.replace('"args":[]', '"args":["--fixed-fps","24"]').replace("serviceWorker", "__noSW")
    open(page, "w", encoding="utf-8").write(html)

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *a, **k):
            super().__init__(*a, directory=web, **k)

        def log_message(self, *a):
            pass

        def do_POST(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            n = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(n) if n else b""
            if "done" in q:
                open(os.path.join(frames, "DONE"), "w").write(q["done"][0])
            elif "n" in q:
                open(os.path.join(frames, "%05d.png" % int(q["n"][0])), "wb").write(body)
            self.send_response(200)
            self.end_headers()

    server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print("recording the islands (hidden Chrome)...")
    chrome = subprocess.Popen([CHROME, "--headless=new", "--mute-audio", "--user-data-dir=" + os.path.join(work, "profile"),
        "--no-first-run", "--no-default-browser-check", "--disable-background-timer-throttling",
        "--disable-renderer-backgrounding", "--use-angle=d3d11", "--enable-gpu", "--ignore-gpu-blocklist",
        "--window-size=1296,815", "http://localhost:%d/?titlecap&maps=%d" % (PORT, islands)],  # (1296 x 815: a 1280 x 720 page)
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        start = time.time()
        while not os.path.exists(os.path.join(frames, "DONE")):
            if time.time() - start > 1800:
                sys.exit("timed out recording")
            time.sleep(5)
            got = len(os.listdir(frames))
            print("\r  %d frames" % got, end="", flush=True)
        time.sleep(2)  # (the last frames' uploads)
        print()
    finally:
        chrome.terminate()
        server.shutdown()
    subprocess.run([sys.executable, os.path.join(HERE, "make_title_video.py"), frames] + sys.argv[1:], check=True)
    time.sleep(2)
    shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
