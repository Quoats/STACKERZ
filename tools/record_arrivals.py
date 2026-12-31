"""A phone's films of arriving on each island (scripts/map/arrival_movie.gd) -> assets/video/arrive_<map>.mp4:

    python tools/record_arrivals.py [world_1 wild_west ...]        (every island: 10 to 15 minutes, most of it shaders being built; nothing opens on screen)

Builds the tests' browser build, flies over each island in a hidden Chrome (tests/arrival_record.gd), a few at once, and
encodes what it saw. The picture's as wide as the widest phone's and as high as the game's, so whatever a narrower
screen cuts off the sides is what the game itself wouldn't show there, and the film ends exactly on the game's own view.
Run it when the islands have changed enough to be worth it; exports never run it by themselves.
"""
import concurrent.futures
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
OUT = os.path.join(HERE, "..", "assets", "video")
WEB = os.path.join(HERE, "..", "..", "dist", "web_bench")
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
PORT = 8078
MAPS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
W, H = 1720, 784
BIGGER = 1.25     # (drawn larger, then brought down: smoother edges)


def main() -> None:
    maps = [a for a in sys.argv[1:] if a in MAPS] or MAPS
    if "--built" not in sys.argv:
        subprocess.run([sys.executable, os.path.join(HERE, "web_bench.py"), "--scene=res://tests/arrival_record.tscn"], check=True)
    page = open(os.path.join(WEB, "index.html"), encoding="utf-8").read()
    page = page.replace('"args":["--"', '"args":["--fixed-fps","30","--"', 1).replace("serviceWorker", "__noSW")
    work = tempfile.mkdtemp(prefix="stackerz_arrivals_")
    for m in maps:
        os.makedirs(os.path.join(work, m))
    done = {}

    class Handler(http.server.SimpleHTTPRequestHandler):
        def __init__(self, *a, **k):
            super().__init__(*a, directory=WEB, **k)

        def log_message(self, *a):
            pass

        def do_GET(self):
            if urllib.parse.urlparse(self.path).path != "/":
                return super().do_GET()
            body = page.encode()
            self.send_response(200)
            self.send_header("Content-Type", "text/html")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
            m = q["map"][0]
            if m in maps and "done" in q:
                done[m] = int(q["done"][0])
            elif m in maps:
                with open(os.path.join(work, m, "%05d.jpg" % int(q["n"][0])), "wb") as f:
                    f.write(body)
            self.send_response(200)
            self.send_header("Content-Length", "0")
            self.end_headers()

    server = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    def film(m):
        t = time.time()
        chrome = subprocess.Popen([CHROME, "--headless=new", "--mute-audio", "--user-data-dir=" + os.path.join(work, "profile_" + threading.current_thread().name),
            "--no-first-run", "--no-default-browser-check", "--disable-background-timer-throttling", "--force-device-scale-factor=1",
            "--disable-renderer-backgrounding", "--use-angle=d3d11", "--enable-gpu", "--ignore-gpu-blocklist", "--hide-scrollbars",
            "--window-size=%d,%d" % (W * BIGGER + 16, H * BIGGER + 95), "http://localhost:%d/?map=%s" % (PORT, m)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            while m not in done and time.time() - t < 1200:
                time.sleep(1)
        finally:
            subprocess.run(["taskkill", "/PID", str(chrome.pid), "/T", "/F"], capture_output=True)
        got = len(os.listdir(os.path.join(work, m)))
        if done.get(m) != got:
            return "%s: FAILED, %d of %s frames" % (m, got, done.get(m))
        out = os.path.join(OUT, "arrive_%s.mp4" % m)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "30", "-i", os.path.join(work, m, "%05d.jpg"),
            "-vf", "scale=%d:%d:force_original_aspect_ratio=increase:flags=lanczos,crop=%d:%d" % (W, H, W, H), "-c:v", "libx264", "-preset", "slow", "-crf", "25",
            "-maxrate", "6M", "-bufsize", "8M", "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.0",
            "-movflags", "+faststart", "-an", out], check=True)
        return "%s: %d frames, %.1f MB, %d s" % (m, got, os.path.getsize(out) / 1e6, time.time() - t)

    bad = False
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        for line in pool.map(film, maps):
            print(line, flush=True)
            bad = bad or "FAILED" in line
    server.shutdown()
    if "--keep" in sys.argv:
        print(work)
    else:
        time.sleep(2)
        shutil.rmtree(work, ignore_errors=True)
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
