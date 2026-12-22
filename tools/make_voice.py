"""Records the game's read-aloud lines with a natural voice (Kokoro, voice af_heart: warm and gentle).

    godot --headless --path . res://tools/voice_lines.tscn -- lines.json
    <venv with kokoro-onnx, soundfile>/python tools/make_voice.py lines.json <model dir>

Writes assets/voice/<hash>.ogg (one per sentence) and assets/voice/index.json (Voice.key -> file), which
Voice.say plays. Sentences already recorded are kept; ones no longer used are deleted.
"""
import hashlib, json, os, re, sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

VOICE, SPEED, LANG = "af_heart", 0.9, "en-us"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "voice")
TAIL = 0.3  # seconds of quiet after each sentence (they play back to back)

# Sentences with a player's name ({n}): read without it (the name's on screen). None: not read.
NAMED = {
    "{n}": None, "{n} {n}": None,
    "{n} believes": "They believe!",
    "{n} chose the way of the dark": "They chose the way of the Dark.",
    "{n} is forgiven": "Forgiven!",
    "{n} knocked out {n} hurting others": "Knocking out a friend is hurting others.",
    "{n} left {n} in their bubble with no help": "Leaving a friend in their bubble with no help:",
    "{n} s book is opened": "Their Book is opened.",
    "{n} threw a pet into harm": "Throwing a pet into harm:",
    "{n} threw {n} into harm": "Throwing a friend into harm:",
    "{n} took a fruit without paying": "Taking fruit without paying:",
    "{n} took the deceiver s fake gold a lie": "Taking the Deceiver's fake gold. That was a lie!",
    "{n} took the deceiver s gold": "Taking the Deceiver's gold.",
}
SKIP = re.compile(r"^(\{n\}|\d+|light|dark|\s)+$")  # (the Book's counts: "Light: 3  Dark: 5")


def audio_text(key, text):
    if "{n}" in key:
        return NAMED.get(key)  # (KeyError-free: an unknown named sentence isn't read)
    t = text.replace("LORD", "Lord").replace("THE END", "The end")
    return t


def main():
    lines = json.load(open(sys.argv[1], encoding="utf-8"))
    k = Kokoro(os.path.join(sys.argv[2], "kokoro-v1.0.onnx"), os.path.join(sys.argv[2], "voices-v1.0.bin"))
    os.makedirs(OUT, exist_ok=True)
    index, keep = {}, set()
    for key, text in sorted(lines.items()):
        if SKIP.match(key):
            continue
        say = audio_text(key, text)
        if not say:
            continue
        name = hashlib.sha1(f"{VOICE}|{SPEED}|{say}".encode()).hexdigest()[:12] + ".ogg"
        index[key] = name
        keep.add(name)
        path = os.path.join(OUT, name)
        if os.path.exists(path):
            continue
        s, sr = k.create(say, voice=VOICE, speed=SPEED, lang=LANG)
        s = np.asarray(s, dtype=np.float32)
        loud = np.nonzero(np.abs(s) > 0.01)[0]
        if loud.size:
            s = s[max(0, loud[0] - int(0.03 * sr)): loud[-1] + int(0.08 * sr)]
        s = np.concatenate([s, np.zeros(int(TAIL * sr), np.float32)])
        sf.write(path, s, sr, format="OGG", subtype="VORBIS")
        print(f"{name}  {say}", flush=True)
    for f in os.listdir(OUT):
        if f.endswith(".ogg") and f not in keep:
            os.remove(os.path.join(OUT, f))
            if os.path.exists(os.path.join(OUT, f + ".import")):
                os.remove(os.path.join(OUT, f + ".import"))
    json.dump(index, open(os.path.join(OUT, "index.json"), "w", encoding="utf-8"), indent=1, sort_keys=True)
    print(f"{len(index)} sentences recorded")


if __name__ == "__main__":
    main()
