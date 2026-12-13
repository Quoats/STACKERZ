"""The browser build's title backdrop: frames recorded from the game -> assets/video/title.mp4 (H.264:
the page plays it under the see-through game canvas, decoded by the phone / PC itself).

Recording (title.gd ?titlecap): export the web build, set its index.html "args" to ["--fixed-fps","24"],
serve it with a POST /frame?n=N handler that saves each body as NNNNN.png, and open
http://localhost:PORT/?titlecap in a 1280 x 720 page (headless Chrome is fine). Every island in
Title.MAPS is recorded for Title.CAP_SECONDS with the logo and UI hidden; /frame?done=N comes last.

    python tools/make_title_video.py <frames dir> [--islands 1] [--use 3] [--width 1280] [--crf 26]

The default is a simple loop: the first island's middle stretch played forward then back (no seam, no
black, a few MB). --islands 8 strings every island together instead, each dipping in and out of black
(as the live title dips between islands).
"""
import argparse
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "video", "title.mp4")
DIP = 0.5  # seconds of black fade at each end of an island's stretch


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("frames")
    ap.add_argument("--seconds", type=float, default=7.5)
    ap.add_argument("--fps", type=int, default=24)
    ap.add_argument("--islands", type=int, default=1, help="how many islands: 1 = a simple forward-and-back loop")
    ap.add_argument("--use", type=float, default=3.0, help="seconds of each island's stretch to keep (from its middle)")
    ap.add_argument("--width", type=int, default=1280, help="the video's width (16:9)")
    ap.add_argument("--crf", type=int, default=26, help="H.264 quality: lower is sharper and bigger (the grass is busy)")
    a = ap.parse_args()
    total = len([f for f in os.listdir(a.frames) if f.endswith(".png")])
    per = round(a.seconds * a.fps)
    maps = min(total // per, a.islands)
    if maps == 0:
        sys.exit("no frames")
    if maps == 1:  # the simple loop: forward, then the same frames backwards
        use = min(round(a.use * a.fps), per)
        first = (per - use) // 2
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(a.fps), "-start_number", str(first),
            "-i", os.path.join(a.frames, "%05d.png"), "-frames:v", str(use), "-filter_complex",
            "[0:v]scale={w}:-2:flags=lanczos,split[a][b];[b]reverse[r];[a][r]concat=n=2:v=1[v]".format(w=a.width), "-map", "[v]",
            "-c:v", "libx264", "-preset", "slow", "-crf", str(a.crf), "-pix_fmt", "yuv420p", "-profile:v", "main",
            "-g", str(a.fps * 2), "-movflags", "+faststart", "-an", OUT], check=True)
        print("%s: a %.1f s loop, %.1f MB" % (os.path.normpath(OUT), use * 2 / a.fps, os.path.getsize(OUT) / 1e6))
        return
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        parts = []
        for m in range(maps):
            part = os.path.join(tmp, "part%d.mkv" % m)
            use = min(round(a.use * a.fps), per)
            first = m * per + (per - use) // 2
            fade = "scale={w}:-2:flags=lanczos,fade=t=in:st=0:d={d},fade=t=out:st={o}:d={d}".format(w=a.width, d=DIP, o=use / a.fps - DIP)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(a.fps), "-start_number", str(first),
                "-i", os.path.join(a.frames, "%05d.png"), "-frames:v", str(use), "-vf", fade,
                "-c:v", "ffv1", part], check=True)
            parts.append(part)
        listing = os.path.join(tmp, "list.txt")
        with open(listing, "w") as f:
            f.writelines("file '%s'\n" % p.replace("\\", "/") for p in parts)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", listing,
            "-c:v", "libx264", "-preset", "slow", "-crf", str(a.crf), "-pix_fmt", "yuv420p", "-profile:v", "main",
            "-g", str(a.fps * 2), "-movflags", "+faststart", "-an", OUT], check=True)
    print("%s: %d islands x %.1f s, %.1f MB" % (os.path.normpath(OUT), maps, min(a.use, a.seconds), os.path.getsize(OUT) / 1e6))


if __name__ == "__main__":
    main()
