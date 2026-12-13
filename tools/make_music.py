"""Composes and renders the game's music and ambience loops into assets/music/*.ogg.

A tiny chiptune sequencer: every track below is written out by hand as
chords + melody (one token per eighth note), and rendered with simple
oscillators (pulse lead, pulse harmony, arpeggios, triangle bass, bells,
soft pads, noise drums). All loops are seamless. Needs numpy + ffmpeg.

    python tools/make_music.py            # everything
    python tools/make_music.py meadow     # one track

Melody notation: "C5 - E5 G5 . ." -> each token is an eighth note;
"-" holds the previous note, "." is a rest. Bars are separated by "|".
Chords are one per bar, or two per bar separated by a space ("C D").
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "music")
rng = np.random.default_rng(1234)

NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    n = NOTE[name[0]]
    i = 1
    while i < len(name) and name[i] in "#b":
        n += 1 if name[i] == "#" else -1
        i += 1
    return n + 12 * (int(name[i:]) + 1)


def freq(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


QUALITY = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11),
           "dim": (0, 3, 6), "sus": (0, 5, 7), "aug": (0, 4, 8)}


def chord(sym):
    root = sym[0]
    i = 1
    if i < len(sym) and sym[i] in "#b":
        root += sym[i]
        i += 1
    q = sym[i:]
    base = NOTE[root[0]] + (1 if "#" in root else -1 if "b" in root else 0)
    return base % 12, QUALITY.get(q, QUALITY[""])


# ============================================================================
# Instruments (each returns a mono numpy buffer)
# ============================================================================

def t_of(n):
    return np.arange(n) / SR


def adsr(n, a=0.005, d=0.08, s=0.7, r=0.04):
    t = t_of(n)
    dur = n / SR
    e = np.ones(n) * s
    e = np.where(t < a, t / max(a, 1e-6), e)
    dm = (t >= a) & (t < a + d)
    e = np.where(dm, 1.0 - (1.0 - s) * (t - a) / max(d, 1e-6), e)
    rel = t > dur - r
    e = np.where(rel, e * np.clip((dur - t) / max(r, 1e-6), 0, 1), e)
    return e


def pulse(f, n, duty=0.5, vib=0.0):
    t = t_of(n)
    fv = f * (1 + vib * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) * 4, 0, 1))
    ph = np.cumsum(fv / SR) % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def tri(f, n):
    ph = (np.arange(n) * f / SR) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def sine(f, n):
    return np.sin(2 * np.pi * f * t_of(n))


def lead(f, n, duty=0.5):
    return pulse(f, n, duty, vib=0.005) * adsr(n, 0.004, 0.1, 0.65, 0.05) * 0.16


def harm(f, n):
    return pulse(f, n, 0.125) * adsr(n, 0.004, 0.08, 0.5, 0.04) * 0.08


def arp(f, n):
    return pulse(f, n, 0.25) * np.exp(-t_of(n) * 18) * 0.07


def bass(f, n):
    return tri(f, n) * adsr(n, 0.003, 0.15, 0.75, 0.03) * 0.30


def bell(f, n):
    t = t_of(n)
    s = sine(f, n) + 0.4 * sine(f * 2.76, n) * np.exp(-t * 6) + 0.2 * sine(f * 5.4, n) * np.exp(-t * 10)
    return s * np.exp(-t * 2.6) * adsr(n, 0.002, 0.0, 1.0, 0.03) * 0.15


def pad(f, n):
    s = sum(sine(f * k * (1 + 0.002 * k), n) / k ** 1.4 for k in range(1, 7))
    return s * adsr(n, 0.25, 0.3, 0.8, 0.3) * 0.05


def organ(f, n):
    s = sine(f, n) + 0.5 * sine(f * 2, n) + 0.3 * sine(f * 3, n) + 0.2 * pulse(f, n, 0.5) * 0.5
    return s * adsr(n, 0.01, 0.05, 0.9, 0.05) * 0.07


def smooth(x, k):
    return np.convolve(x, np.ones(k) / k, mode="same")


def kick(n):
    t = t_of(n)
    f = 45 + 110 * np.exp(-t * 35)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) * 0.55


def snare(n):
    t = t_of(n)
    nz = rng.uniform(-1, 1, n)
    return (nz * 0.7 + sine(185, n) * 0.4) * np.exp(-t * 22) * 0.30


def hat(n, open_=False):
    nz = rng.uniform(-1, 1, n)
    hp = nz - smooth(nz, 6)
    return hp * np.exp(-t_of(n) * (9 if open_ else 55)) * 0.14


INSTR = {"lead": lead, "lead25": lambda f, n: lead(f, n, 0.25), "lead12": lambda f, n: lead(f, n, 0.125),
         "harm": harm, "arp": arp, "bass": bass, "bell": bell, "pad": pad, "organ": organ}


# ============================================================================
# Sequencer
# ============================================================================

def parse_melody(text):
    """-> list of (start_eighth, length_eighths, midi) and total eighths."""
    notes = []
    pos = 0
    cur = None
    for tok in text.replace("|", " ").split():
        if tok == "-":
            if cur is not None:
                cur[1] += 1
        elif tok == ".":
            cur = None
        else:
            cur = [pos, 1, midi(tok)]
            notes.append(cur)
        pos += 1
    return notes, pos


def bar_chords(spec):
    """'C | Am | F G' -> per bar: list of chord symbols."""
    return [b.split() for b in spec.split("|")]


def render(track):
    bpm = track["bpm"]
    eighth = 60.0 / bpm / 2
    sec = track["sections"]
    order = track["order"]
    bars_total = sum(len(bar_chords(sec[s]["chords"])) for s in order)
    total = int(round(bars_total * 8 * eighth * SR))
    tail = int(SR * 2.5)
    L = np.zeros(total + tail)
    R = np.zeros(total + tail)

    def put(buf, x, at, gain=1.0):
        i = int(round(at * SR))
        j = min(i + len(x), len(buf))
        if i < len(buf):
            buf[i:j] += x[: j - i] * gain

    def put2(x, at, pan=0.0, gain=1.0):
        put(L, x, at, gain * (1 - max(pan, 0)))
        put(R, x, at, gain * (1 + min(pan, 0)))

    lead_i = INSTR[track.get("lead", "lead")]
    t0 = 0.0
    for si, s in enumerate(order):
        S = sec[s]
        chords = bar_chords(S["chords"])
        nbars = len(chords)
        # melody
        notes, _ = parse_melody(S["melody"])
        for start, ln, m in notes:
            m += track.get("transpose", 0)
            n = int(ln * eighth * SR * 0.95)
            put2(lead_i(freq(m), n), t0 + start * eighth, pan=-0.05)
            if track.get("double"):
                put2(INSTR[track["double"]](freq(m + 12 * track.get("double_oct", 0)), n), t0 + start * eighth, pan=0.35, gain=0.8)
        # counter melody
        if "counter" in S:
            cn, _ = parse_melody(S["counter"])
            for start, ln, m in cn:
                n = int(ln * eighth * SR * 0.95)
                put2(harm(freq(m), n), t0 + start * eighth, pan=-0.35)
        for b in range(nbars):
            bt = t0 + b * 8 * eighth
            syms = chords[b]
            for ci, sym in enumerate(syms):
                root, ivs = chord(sym)
                seg = 8 // len(syms)
                st = bt + ci * seg * eighth
                # bass
                style = track.get("bass", "root5")
                broot = root + 36 + (12 if root < 4 else 0)
                if style == "root5":
                    pat = [(0, 0, 2), (2, 7, 2), (4, 0, 2), (6, 7, 2)]
                elif style == "pump":
                    pat = [(i, 0, 1) for i in range(8)]
                elif style == "walk":
                    pat = [(0, 0, 2), (2, ivs[1], 2), (4, 7, 2), (6, 12 if len(ivs) < 4 else ivs[3], 2)]
                elif style == "octave":
                    pat = [(i, 12 * (i % 2), 1) for i in range(8)]
                elif style == "long":
                    pat = [(0, 0, 8)]
                else:
                    pat = [(0, 0, 4), (4, 7, 4)]
                for (p, iv, ln) in pat:
                    if p >= seg:
                        continue
                    ln = min(ln, seg - p)
                    put2(bass(freq(broot + iv), int(ln * eighth * SR * 0.92)), st + p * eighth)
                # arpeggio (16ths)
                if track.get("arp"):
                    tones = [root + 60 + iv for iv in ivs] + [root + 72]
                    for k in range(seg * 2):
                        m = tones[(k if track["arp"] == "up" else (k * 2) % len(tones)) % len(tones)]
                        put2(arp(freq(m), int(eighth / 2 * SR)), st + k * eighth / 2, pan=0.4)
                # pad / organ chords
                for pi_name in ("pad", "organ"):
                    if track.get(pi_name):
                        for iv in ivs[:3]:
                            put2(INSTR[pi_name](freq(root + 60 + iv - 12 * (pi_name == "organ")), int(seg * eighth * SR * 0.98)), st, pan=0.0)
            # drums
            dr = track.get("drums")
            if dr:
                pats = DRUMS[dr]
                step = eighth / 2
                for k in range(16):
                    at = bt + k * step
                    if pats["k"][k] == "x":
                        put2(kick(int(0.3 * SR)), at)
                    if pats["s"][k] == "x":
                        put2(snare(int(0.25 * SR)), at, pan=0.1)
                    if pats["h"][k] in "xo":
                        put2(hat(int(0.2 * SR), pats["h"][k] == "o"), at, pan=0.25)
        t0 += nbars * 8 * eighth
    # wrap the tail into the start: seamless loop
    L[:tail] += L[total:]
    R[:tail] += R[total:]
    return master(L[:total], R[:total])


DRUMS = {
    "rock": {"k": "x.......x.x.....", "s": "....x.......x...", "h": "x.x.x.x.x.x.x.xo"},
    "drive": {"k": "x...x...x...x...", "s": "....x.......x..x", "h": "xxxxxxxxxxxxxxxx"},
    "light": {"k": "x.......x.......", "s": "........x.......", "h": "..x...x...x...x."},
    "march": {"k": "x...x...x...x...", "s": "..x...x...x..xx.", "h": "x.x.x.x.x.x.x.x."},
    "party": {"k": "x..x..x.x..x..x.", "s": "....x.......x...", "h": "xxoxxxoxxxoxxxox"},
    "sparse": {"k": "x...............", "s": "........x.......", "h": "....x.......x..."},
    "gallop": {"k": "x..x..x.x..x..x.", "s": "....x.......x...", "h": "xx.xxx.xxx.xxx.x"},
    "shanty": {"k": "x.......x.......", "s": "....x..x....x..x", "h": "x..x..x.x..x..x."},
    "barnyard": {"k": "x...x...x.x.x...", "s": "....x.......x..x", "h": "x.xxx.x.x.xxx.x."},
    "darbuka": {"k": "x.....x...x.....", "s": "...x....x..x..x.", "h": "x.x.x.x.x.x.x.x."},
    "space": {"k": "x.....x...x.....", "s": "........x.......", "h": "..x...x.x.x...xo"},
}


def master(L, R):
    st = np.stack([L, R], axis=1)
    rms = np.sqrt(np.mean(st ** 2)) + 1e-9
    st = st * (0.16 / rms)
    st = np.tanh(st * 1.2) / np.tanh(1.2)
    peak = np.max(np.abs(st))
    if peak > 0.95:
        st *= 0.95 / peak
    return st


def write_ogg(name, st):
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = tf.name
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((st * 32767).astype("<i2").tobytes())
    dst = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    os.remove(tmp)
    print(f"{name:10s} {len(st) / SR:5.1f}s  {os.path.getsize(dst) // 1024} KB")


# ============================================================================
# The tracks
# ============================================================================

TRACKS = {
    "title": dict(bpm=120, lead="lead", double="bell", double_oct=1, bass="root5", arp="up", drums="rock", order="AABA", sections={
        "A": dict(chords="C | G | Am | F | C | G | F G | C",
                  melody="E5 - G5 - C6 - G5 - | D5 - G5 - B5 - G5 - | C5 - E5 - A5 - E5 - | F5 - - - A5 - - - | "
                         "G5 - E5 - C5 - E5 - | D5 - B4 - G4 - B4 - | C5 - A4 - B4 - D5 - | C5 - - - - - . ."),
        "B": dict(chords="Am | Em | F | G | Am | Em | F G | C",
                  melody="A5 - - G5 E5 - - - | G5 - - E5 B4 - - - | A5 - G5 - F5 - E5 - | D5 - - - G5 - - - | "
                         "A5 - - B5 C6 - - - | B5 - - G5 E5 - - - | F5 - A5 - G5 - B5 - | C6 - - - . . . ."),
    }),
    "map": dict(bpm=104, lead="lead25", bass="walk", arp="alt", drums="light", order="ABAB", sections={
        "A": dict(chords="F | Dm | Bb | C | F | Dm | Gm C | F",
                  melody="A4 - C5 - F5 - E5 - | D5 - - - A4 - - - | Bb4 - D5 - F5 - D5 - | C5 - E5 - G5 - - - | "
                         "A4 - C5 - F5 - A5 - | G5 - F5 - D5 - - - | G4 - Bb4 - C5 - E5 - | F5 - - - - - . ."),
        "B": dict(chords="Bb | C | Am | Dm | Bb | C | F | F",
                  melody="D5 - F5 - D5 - Bb4 - | E5 - G5 - E5 - C5 - | C5 - E5 - A5 - G5 - | F5 - - - D5 - - - | "
                         "D5 - F5 - Bb5 - A5 - | G5 - E5 - C5 - E5 - | F5 - - - C5 - A4 - | F4 - - - . . . ."),
    }),
    "meadow": dict(bpm=140, lead="lead", bass="root5", arp="up", drums="rock", order="AABA", sections={
        "A": dict(chords="G | Em | C | D | G | Em | C D | G",
                  melody="D5 - B4 - G4 - B4 D5 | E5 - - D5 B4 - G4 - | C5 - E5 - G5 - E5 C5 | D5 - - - A4 - - - | "
                         "D5 - B4 - G4 - B4 D5 | G5 - - E5 D5 - B4 - | C5 - E5 - D5 - F#5 - | G5 - - - - - . .",
                  counter="B4 - - - G4 - - - | B4 - - - G4 - - - | E4 - - - G4 - - - | F#4 - - - D4 - - - | "
                          "B4 - - - G4 - - - | B4 - - - G4 - - - | E4 - - - F#4 - - - | G4 - - - - - . ."),
        "B": dict(chords="C | D | Bm | Em | C | D | G | G",
                  melody="E5 - G5 - E5 - C5 - | F#5 - A5 - F#5 - D5 - | D5 - F#5 - B5 - A5 - | G5 - - - E5 - . . | "
                         "E5 - G5 - C6 - B5 - | A5 - - F#5 D5 - A5 - | B5 - - A5 G5 - D5 - | G5 - - - . . . ."),
    }),
    "cave": dict(bpm=100, lead="lead12", double="bell", double_oct=1, bass="long", arp="alt", pad=True, drums="sparse", order="ABAB", sections={
        "A": dict(chords="Dm | Dm | Bb | A | Dm | Dm | Gm A | Dm",
                  melody="D5 - . . F5 - . . | A5 - - - G5 - F5 - | F5 - . . D5 - . . | E5 - - - C#5 - - - | "
                         "D5 - . . F5 - A5 - | D6 - - - C6 - A5 - | Bb5 - - - A5 - - - | D5 - - - - - . ."),
        "B": dict(chords="Gm | Dm | Bb | A | Gm | Dm | E A | A",
                  melody="G5 - Bb5 - D6 - . . | A5 - - - F5 - . . | F5 - G5 - Bb5 - A5 - | A5 - - - E5 - . . | "
                         "G5 - Bb5 - D6 - E6 - | F6 - - - D6 - . . | E6 - - - D6 - C#6 - | A5 - - - . . . ."),
    }),
    "snow": dict(bpm=116, lead="bell", double="lead12", double_oct=0, bass="root5", pad=True, drums="light", order="ABAB", sections={
        "A": dict(chords="Em | C | G | D | Em | C | Am B | Em",
                  melody="B4 - E5 - G5 - F#5 - | E5 - - - G5 - - - | D5 - G5 - B5 - A5 - | F#5 - - - D5 - - - | "
                         "B4 - E5 - G5 - B5 - | C6 - - B5 G5 - - - | A5 - - - B5 - D#5 - | E5 - - - - - . ."),
        "B": dict(chords="C | D | G | Em | C | D | B | B",
                  melody="G5 - C6 - E6 - D6 - | A5 - D6 - F#6 - E6 - | D6 - B5 - G5 - B5 - | E6 - - - B5 - - - | "
                         "C6 - E6 - G6 - E6 - | D6 - F#6 - A6 - F#6 - | D#6 - - - B5 - F#5 - | B5 - - - . . . ."),
    }),
    "castle": dict(bpm=132, lead="lead", bass="pump", organ=True, drums="march", order="AABA", sections={
        "A": dict(chords="Cm | Ab | Bb | G | Cm | Ab | Fm G | Cm",
                  melody="C5 - Eb5 - G5 - Eb5 - | Ab5 - - - G5 - F5 - | Bb5 - - - F5 - D5 - | G5 - - - B4 - D5 - | "
                         "C6 - G5 - Eb5 - G5 - | Ab5 - C6 - Eb6 - C6 - | F5 - Ab5 - G5 - B5 - | C6 - - - - - . ."),
        "B": dict(chords="Fm | Cm | Ab | G | Fm | Cm | Db G | G",
                  melody="F5 - Ab5 - C6 - Ab5 - | G5 - - - Eb5 - - - | Ab5 - Bb5 - C6 - Eb6 - | D6 - - - B5 - - - | "
                         "F6 - Eb6 - C6 - Ab5 - | G5 - - - Eb5 - C5 - | Db6 - - - B5 - D6 - | G5 - - - . . . ."),
    }),
    "haunt": dict(bpm=92, lead="bell", double="lead12", bass="long", pad=True, arp="alt", drums="sparse", order="ABAB", sections={
        "A": dict(chords="Am | F | E | Am | Dm | Am | E | E",
                  melody="E5 - . A5 - . C6 - | B5 - - A5 F5 - - - | G#5 - . B5 - . E6 - | C6 - - - A5 - - - | "
                         "D6 - . F6 - . A5 - | C6 - B5 - A5 - E5 - | F5 - E5 - D#5 - E5 - | G#5 - - - . . . ."),
        "B": dict(chords="F | E | Dm | E | F | E | Am | Am",
                  melody="A5 - - - C6 - F6 - | E6 - - - B5 - G#5 - | F5 - A5 - D6 - C6 - | B5 - - - G#5 - E5 - | "
                         "A5 - C6 - F6 - E6 - | D#6 - E6 - B5 - G#5 - | A5 - - - E5 - C5 - | A4 - - - . . . ."),
    }),
    "manor": dict(bpm=84, lead="lead12", double="bell", double_oct=1, bass="root5", organ=True, drums="sparse", order="ABAB", sections={
        "A": dict(chords="Am | Dm | E | Am | F | Dm | E | E",
                  melody="A4 - C5 - E5 - D#5 - | D5 - F5 - A5 - G#5 - | G#5 - - - B5 - - - | A5 - - - E5 - - - | "
                         "F5 - A5 - C6 - B5 - | A5 - F5 - D5 - F5 - | E5 - G#5 - B5 - D6 - | C6 - B5 - Bb5 - A5 -"),
        "B": dict(chords="Dm | Am | Dm | E | F | E | Am E | Am",
                  melody="F5 - - - E5 - D5 - | C5 - - - E5 - A5 - | F5 - A5 - D6 - C6 - | B5 - - - G#5 - - - | "
                         "A5 - C6 - F6 - E6 - | D6 - C6 - B5 - G#5 - | A5 - E5 - G#5 - B5 - | A5 - - - . . . ."),
    }),
    # World 5: a whistled spaghetti-western tune on a galloping beat
    "west": dict(bpm=126, lead="lead25", double="bell", double_oct=0, bass="walk", drums="gallop", order="AABA", sections={
        "A": dict(chords="Am | G | F | E | Am | G | F E | Am",
                  melody="A4 - - E5 - - A5 - | G5 - - D5 - - B4 - | C5 - A4 - F4 - A4 C5 | B4 - - - G#4 - . . | "
                         "A4 - - E5 - - A5 C6 | B5 - A5 - G5 - D5 - | F5 - E5 - D5 - G#4 - | A4 - - - . . . ."),
        "B": dict(chords="Dm | Am | Dm | E | F | G | E | E",
                  melody="D5 - F5 - A5 - F5 - | E5 - - - C5 - A4 - | D5 - F5 - A5 - D6 - | B5 - - - G#5 - E5 - | "
                         "F5 - A5 - C6 - A5 - | G5 - B5 - D6 - B5 - | G#5 - - B5 E6 - - - | E5 - - - . . . ."),
    }),
    # World 6: a sea shanty with an accordion-ish organ
    "pirate": dict(bpm=112, lead="lead", bass="root5", organ=True, drums="shanty", order="AABA", sections={
        "A": dict(chords="Dm | C | Dm | A | Dm | F | C A | Dm",
                  melody="A4 - D5 - D5 E5 F5 - | E5 - C5 - C5 D5 E5 - | F5 - E5 - D5 - A4 - | C#5 - - - E5 - - - | "
                         "A4 - D5 - D5 E5 F5 - | A5 - G5 - F5 - C5 - | E5 - G5 - E5 - C#5 - | D5 - - - . . . ."),
        "B": dict(chords="F | C | Dm | A | F | C | Gm A | Dm",
                  melody="F5 - A5 - C6 - A5 - | G5 - E5 - C5 - E5 - | F5 - - E5 D5 - A4 - | E5 - - - C#5 - - - | "
                         "C6 - A5 - F5 - A5 - | G5 - - E5 C5 - E5 - | D5 - Bb4 - C#5 - E5 - | D5 - - - . . . ."),
    }),
    # World 7: E phrygian dominant over a darbuka rhythm
    "desert": dict(bpm=108, lead="lead12", double="bell", double_oct=1, bass="long", arp="alt", drums="darbuka", order="ABAB", sections={
        "A": dict(chords="E | F | E | Dm | E | F | G F | E",
                  melody="E5 - F5 - G#5 - - - | A5 - G#5 - F5 - E5 - | G#5 - F5 - E5 - B4 - | D5 - - - F5 - - - | "
                         "E5 - F5 - G#5 - B5 - | C6 - B5 - A5 - G#5 - | B5 - D6 - C6 - A5 - | G#5 - F5 - E5 - - -"),
        "B": dict(chords="Am | G | F | E | Am | G | F | E",
                  melody="A5 - - C6 B5 - A5 - | G5 - - B5 D6 - B5 - | A5 - G#5 - F5 - A5 - | G#5 - - - E5 - - - | "
                         "E5 - A5 - C6 - E6 - | D6 - B5 - G5 - D6 - | C6 - A5 - F5 - G#5 - | E5 - - - . . . ."),
    }),
    # World 8: eerie augmented chords, a bell lead and a pad
    "alien": dict(bpm=96, lead="bell", double="lead12", double_oct=-1, bass="octave", arp="up", pad=True, drums="space", order="ABAB", sections={
        "A": dict(chords="Cm | Ab | Bb | Gaug | Cm | Ab | Faug G | Cm",
                  melody="C5 - G5 - Eb5 - G5 - | Ab5 - - - C6 - Eb6 - | D6 - - - F5 - Bb5 - | B5 - - - D#5 - - - | "
                         "C6 - G5 - Eb5 - C5 - | Eb5 - Ab5 - C6 - Ab5 - | A5 - C#6 - B5 - D6 - | C6 - - - . . . ."),
        "B": dict(chords="Ab | Bb | Gm | Cm | Ab | Bb | Daug G | G",
                  melody="C6 - - Eb6 Ab5 - - - | D6 - - F6 Bb5 - - - | G5 - Bb5 - D6 - Bb5 - | C6 - - - G5 - - - | "
                         "Ab5 - C6 - Eb6 - C6 - | Bb5 - D6 - F6 - D6 - | F#5 - A#5 - B5 - D6 - | G5 - - - . . . ."),
    }),
    "boss": dict(bpm=160, lead="lead", double="lead25", double_oct=-1, bass="octave", arp="up", drums="drive", order="AABB", sections={
        "A": dict(chords="Em | Em | C | D | Em | Em | C B | B",
                  melody="E5 E5 . E5 G5 - E5 - | B5 - A5 - G5 - F#5 - | G5 G5 . G5 E5 - C5 - | D5 - F#5 - A5 - D6 - | "
                         "E6 - D6 - B5 - G5 - | E5 - G5 - B5 - E6 - | C6 - - - B5 - - - | D#6 - B5 - F#5 - D#5 -"),
        "B": dict(chords="Am | Em | Am | B | Am | Em | C | B",
                  melody="A5 - C6 - E6 - C6 - | B5 - G5 - E5 - G5 - | A5 - - - E6 - - - | D#6 - - - F#6 - - - | "
                         "E6 - - D6 C6 - - B5 | B5 - - G5 E5 - - - | C6 - D6 - E6 - G6 - | F#6 - - - D#6 - - -"),
    }),
    # Each boss's own theme (World.BOSS_TRACK), in its world's style; it starts with the arena's intro.
    "boss_blob": dict(bpm=150, lead="lead25", double="bell", double_oct=1, bass="octave", arp="up", drums="rock", order="AABB", sections={
        "A": dict(chords="Gm | Gm | Eb | F | Gm | Gm | Eb F | D",
                  melody="G4 - Bb4 - D5 - Bb4 - | G4 G4 A4 Bb4 C5 - D5 - | Eb5 - D5 - C5 - Bb4 - | F5 - - - C5 - - - | "
                         "G5 - F5 - D5 - Bb4 - | G4 - Bb4 - D5 - G5 - | Eb5 - - - F5 - - - | F#5 - D5 - A4 - F#4 -"),
        "B": dict(chords="Cm | Gm | Cm | D | Eb | Bb | Cm D | Gm",
                  melody="C5 - Eb5 - G5 - Eb5 - | D5 - Bb4 - G4 - Bb4 - | C5 - - - G5 - - - | F#5 - - - A5 - - - | "
                         "G5 - - F5 Eb5 - - D5 | D5 - - Bb4 F4 - - - | C5 - Eb5 - D5 - F#5 - | G5 - - - . . . ."),
    }),
    "boss_golem": dict(bpm=140, lead="bell", double="lead12", double_oct=-1, bass="octave", pad=True, drums="march", order="AABB", sections={
        "A": dict(chords="Dm | Bb | Gm | A | Dm | Bb | Gm A | Dm",
                  melody="D5 - - F5 A5 - - - | Bb5 - A5 - G5 - F5 - | G5 - - Bb5 D6 - - - | C#6 - - - A5 - - - | "
                         "D6 - C6 - A5 - F5 - | Bb5 - - - D6 - - - | G5 - Bb5 - A5 - C#6 - | D6 - - - . . . ."),
        "B": dict(chords="Gm | Dm | Bb | A | Gm | Dm | Bb A | A",
                  melody="G5 - Bb5 - D6 - Bb5 - | A5 - F5 - D5 - F5 - | Bb5 - - A5 G5 - - F5 | E5 - - - C#5 - - - | "
                         "D6 - - C6 Bb5 - - A5 | A5 - - F5 D5 - - - | F5 - G5 - A5 - Bb5 - | C#6 - - - E6 - - -"),
    }),
    "boss_phantom": dict(bpm=132, lead="lead12", double="bell", double_oct=1, bass="root5", organ=True, drums="march", order="AABB", sections={
        "A": dict(chords="Cm | Ab | Fm | G | Cm | Ab | Fm G | Cm",
                  melody="C5 - Eb5 - G5 - C6 - | Ab5 - G5 - F5 - Eb5 - | F5 - Ab5 - C6 - Ab5 - | B5 - - - G5 - - - | "
                         "C6 - Bb5 - G5 - Eb5 - | Ab5 - - - C6 - - - | F5 - Ab5 - G5 - B5 - | C6 - - - . . . ."),
        "B": dict(chords="Fm | Cm | Ab | G | Fm | Cm | Db G | G",
                  melody="F5 - - Ab5 C6 - - - | Eb6 - D6 - C6 - G5 - | Ab5 - C6 - Eb6 - C6 - | D6 - - - B5 - - - | "
                         "F6 - Eb6 - C6 - Ab5 - | G5 - - - Eb5 - - - | Db6 - C6 - B5 - D6 - | G5 - - - B5 - D6 -"),
    }),
    "boss_skeleton": dict(bpm=168, lead="lead25", double="bell", double_oct=1, bass="pump", drums="drive", order="AABB", sections={
        "A": dict(chords="Am | E | Am | E | F | G | E | Am",
                  melody="A4 C5 E5 A5 G#5 - E5 - | B4 D5 E5 G#5 B5 - G#5 - | A5 - C6 - B5 - A5 - | G#5 - - - E5 - - - | "
                         "F5 - A5 - C6 - A5 - | G5 - B5 - D6 - B5 - | E5 - G#5 - B5 - D6 - | A5 - - - . . . ."),
        "B": dict(chords="Dm | Am | Dm | E | Dm | Am | F E | E",
                  melody="D5 - F5 - A5 - D6 - | C6 - B5 - A5 - E5 - | F5 - - - D6 - - - | B5 - - - G#5 - - - | "
                         "A5 - D6 - F6 - D6 - | E6 - C6 - A5 - E5 - | F5 - A5 - G#5 - B5 - | E6 - - - . . . ."),
    }),
    "boss_dragon": dict(bpm=150, lead="lead", double="lead25", double_oct=-1, bass="octave", pad=True, drums="gallop", order="AABB", sections={
        "A": dict(chords="Fm | Db | Eb | C | Fm | Db | Bbm C | Fm",
                  melody="F5 - - C5 F5 - Ab5 - | Ab5 - - F5 Db5 - - - | G5 - - Eb5 Bb5 - G5 - | E5 - - - C5 - - - | "
                         "F5 - Ab5 - C6 - F6 - | Eb6 - Db6 - C6 - Ab5 - | Bb5 - Db6 - C6 - E6 - | F6 - - - . . . ."),
        "B": dict(chords="Db | Eb | Fm | C | Db | Eb | C | C",
                  melody="Ab5 - - - F5 - Db5 - | Bb5 - - - G5 - Eb5 - | C6 - - Ab5 F5 - - - | E5 - G5 - C6 - E6 - | "
                         "F6 - - Eb6 Db6 - - C6 | Bb5 - - G5 Eb5 - - - | C6 - Bb5 - G5 - E5 - | C5 - - - . . . ."),
    }),
    "boss_bull": dict(bpm=144, lead="lead12", double="bell", double_oct=1, bass="walk", drums="gallop", order="AABB", sections={
        "A": dict(chords="Dm | Dm | C | A | Dm | Bb | Gm A | Dm",
                  melody="D5 - - A4 D5 - F5 - | E5 - D5 - A4 - - - | G5 - - E5 C5 - E5 - | C#5 - - - A4 - - - | "
                         "D5 - F5 - A5 - D6 - | C6 - Bb5 - F5 - D5 - | G5 - Bb5 - A5 - C#6 - | D6 - - - . . . ."),
        "B": dict(chords="Gm | Dm | Bb | A | Gm | Dm | Eb A | A",
                  melody="G5 - - - Bb5 - D6 - | D6 - C6 - A5 - F5 - | Bb5 - - A5 G5 - F5 - | E5 - - - A5 - - - | "
                         "Bb5 - A5 - G5 - D5 - | F5 - E5 - D5 - A4 - | Eb5 - G5 - C#5 - E5 - | A5 - - - . . . ."),
    }),
    "boss_captain": dict(bpm=138, lead="lead", bass="root5", organ=True, drums="shanty", order="AABB", sections={
        "A": dict(chords="Em | D | Em | B | Em | G | Am B | Em",
                  melody="B4 - E5 - E5 F#5 G5 - | F#5 - D5 - D5 E5 F#5 - | G5 - F#5 - E5 - B4 - | D#5 - - - F#5 - - - | "
                         "B4 - E5 - E5 F#5 G5 - | B5 - A5 - G5 - D5 - | C5 - E5 - D#5 - F#5 - | E5 - - - . . . ."),
        "B": dict(chords="C | G | Am | B | C | G | Am B | B",
                  melody="G5 - B5 - E6 - B5 - | A5 - F#5 - D5 - F#5 - | E5 - - D5 C5 - - - | D#5 - - - B4 - - - | "
                         "E6 - D6 - C6 - B5 - | B5 - - A5 G5 - - - | A5 - C6 - B5 - D#6 - | F#5 - - - B5 - - -"),
    }),
    "boss_pharaoh": dict(bpm=132, lead="lead12", double="bell", double_oct=1, bass="long", arp="alt", drums="darbuka", order="AABB", sections={
        "A": dict(chords="E | F | E | F | E | Dm | F | E",
                  melody="E5 F5 G#5 - B5 - G#5 - | A5 - G#5 - F5 - E5 - | E5 - - B4 E5 F5 G#5 - | A5 - - - C6 - - - | "
                         "B5 - A5 - G#5 - F5 - | F5 - D5 - A4 - D5 - | C5 - - D5 F5 - - G#5 | E5 - - - . . . ."),
        "B": dict(chords="Am | G | F | E | Am | G | F | E",
                  melody="A5 - C6 - E6 - C6 - | B5 - D6 - B5 - G5 - | A5 - F5 - C6 - A5 - | G#5 - - - B5 - - - | "
                         "E6 - - D6 C6 - - B5 | B5 - - G5 D5 - - - | F5 - A5 - C6 - B5 - | G#5 - - - E5 - - -"),
    }),
    # King Clucksworth: a frantic barnyard hoedown - pecking repeated notes, a strutting B section
    "boss_chicken": dict(bpm=160, lead="lead25", double="bell", double_oct=1, bass="pump", arp="up", drums="barnyard", order="AABB", sections={
        "A": dict(chords="G | G | C | D | G | Em | C D | G",
                  melody="G5 G5 . G5 B5 - G5 . | D6 - B5 - G5 - D5 - | E5 E5 . E5 G5 - C6 - | B5 - A5 - F#5 - D5 - | "
                         "G5 G5 . B5 D6 - B5 - | E6 - D6 - B5 - G5 - | A5 - C6 - B5 - D6 - | G6 - - - . . . ."),
        "B": dict(chords="Em | C | G | D | Em | C | A D | D",
                  melody="B5 - E6 - B5 - G5 - | C6 - - B5 A5 - G5 - | G5 B5 D6 - B5 - G5 - | F#5 - A5 - D6 - - - | "
                         "E6 E6 . E6 D6 - B5 - | C6 - E6 - C6 - A5 - | C#6 - E6 - D6 - F#6 - | A6 - - - D6 - - -"),
    }),
    "boss_ufo": dict(bpm=140, lead="lead25", double="lead12", double_oct=-1, bass="octave", arp="up", pad=True, drums="space", order="AABB", sections={
        "A": dict(chords="Cm | Gaug | Ab | Bb | Cm | Gaug | Ab Bb | Cm",
                  melody="C5 - G5 - C6 - G5 - | B5 - - - D#6 - - - | C6 - Ab5 - Eb5 - Ab5 - | D6 - - - Bb5 - - - | "
                         "Eb6 - D6 - C6 - G5 - | B5 - D#6 - G6 - D#6 - | C6 - Eb6 - D6 - F6 - | C6 - - - . . . ."),
        "B": dict(chords="Fm | Cm | Daug | G | Fm | Cm | Ab G | G",
                  melody="F5 - Ab5 - C6 - F6 - | Eb6 - C6 - G5 - Eb5 - | F#5 - - - A#5 - - - | B5 - - - D6 - - - | "
                         "C6 - Ab5 - F5 - C5 - | Eb5 - G5 - C6 - Eb6 - | Ab5 - C6 - B5 - D6 - | G5 - - - . . . ."),
    }),
    "minigame": dict(bpm=150, lead="lead", double="bell", double_oct=1, bass="octave", arp="up", drums="party", order="AB", sections={
        "A": dict(chords="F | Bb | C | F | F | Bb | C | C",
                  melody="F5 - A5 C6 - A5 F5 - | D5 - F5 Bb5 - F5 D5 - | E5 - G5 C6 - G5 E5 - | F5 - - - C5 - - - | "
                         "A5 - C6 F6 - C6 A5 - | Bb5 - D6 F6 - D6 Bb5 - | C6 - Bb5 A5 G5 - E5 - | G5 - - - . . . ."),
        "B": dict(chords="Dm | Bb | C | F | Dm | Bb | C | C7",
                  melody="F5 - - - A5 - D6 - | D6 - C6 - Bb5 - F5 - | G5 - - - C6 - E6 - | F6 - - - C6 - - - | "
                         "A5 - - - D6 - F6 - | F6 - E6 - D6 - Bb5 - | C6 - D6 - E6 - G6 - | F6 - - - . . . ."),
    }),
    "bonus": dict(bpm=128, lead="lead25", double="bell", double_oct=1, bass="root5", drums="light", order="AA", sections={
        "A": dict(chords="C | Am | F | G | C | Am | F G | C",
                  melody="E5 G5 C6 G5 E5 G5 C6 G5 | E5 A5 C6 A5 E5 A5 C6 A5 | F5 A5 C6 A5 F5 A5 C6 A5 | G5 B5 D6 B5 G5 B5 D6 B5 | "
                         "C6 - - - B5 - A5 - | A5 - - - G5 - E5 - | F5 - A5 - G5 - B5 - | C6 - - - . . . ."),
    }),
}


# ============================================================================
# Ambience (30 s seamless loops)
# ============================================================================


# ---------------------------------------------------------------------------- the islands' own themes (exploring)
# World 1's island keeps "map"; each other island plays island_<theme> (Music.island_track): calmer than its
# levels' music, in another key and feel, so wandering an island sounds like that island.
TRACKS.update({
    "island_snow": dict(bpm=88, lead="bell", double="lead12", double_oct=-1, bass="long", arp="alt", pad=True, drums="light", order="ABAB", sections={
        "A": dict(chords="D | Bm | G | A | D | F#m | G A | D",
                  melody="F#5 - A5 - D6 - A5 - | B5 - - - F#5 - D5 - | G5 - B5 - D6 - B5 - | A5 - - - E5 - C#5 - | "
                         "F#5 - A5 - D6 - E6 - | F#6 - - - C#6 - A5 - | B5 - - A5 G5 - E5 - | D5 - - - - - . ."),
        "B": dict(chords="G | A | F#m | Bm | G | A | Em A | D",
                  melody="D6 - B5 - G5 - B5 - | C#6 - A5 - E5 - A5 - | A5 - - F#5 C#5 - F#5 - | D6 - - - B5 - . . | "
                         "G5 - B5 - D6 - G6 - | E6 - - - C#6 - A5 - | G5 - - E5 C#5 - E5 - | D5 - - - . . . ."),
    }),
    "island_haunt": dict(bpm=84, lead="lead12", double="bell", double_oct=1, bass="walk", pad=True, drums="sparse", order="ABAB", sections={
        "A": dict(chords="Em | C | Am | B7 | Em | C | F#dim B7 | Em",
                  melody="E5 - . G5 B5 - . G5 | C6 - - B5 G5 - E5 - | A5 - . C6 E6 - . C6 | D#6 - - - B5 - F#5 - | "
                         "E5 - G5 - B5 - E6 - | D6 - C6 - B5 - G5 - | A5 - - F#5 D#5 - F#5 - | E5 - - - - - . ."),
        "B": dict(chords="Am | Em | Am | B | C | G | Am B7 | Em",
                  melody="C6 - . B5 A5 - . E5 | G5 - - - B4 - . . | A5 - . C6 E6 - . A5 | F#6 - - - D#6 - B5 - | "
                         "E6 - D6 - C6 - G5 - | B5 - - - D5 - G5 - | A5 - C6 - B5 - D#5 - | E5 - - - . . . ."),
    }),
    "island_castle": dict(bpm=104, lead="lead25", double="bell", double_oct=1, bass="root5", pad=True, drums="light", order="AABA", sections={
        "A": dict(chords="Dm | Bb | F | C | Dm | Bb | Gm A | Dm",
                  melody="D5 - - A4 D5 - F5 - | F5 - - - D5 - Bb4 - | C5 - F5 - A5 - C6 - | G5 - - - E5 - C5 - | "
                         "D5 - - A4 D5 - F5 - | Bb5 - - A5 G5 - F5 - | G5 - Bb5 - A5 - C#5 - | D5 - - - - - . ."),
        "B": dict(chords="Bb | C | F | Dm | Bb | C | A | A",
                  melody="D6 - - C6 Bb5 - F5 - | E6 - - D6 C6 - G5 - | F6 - - E6 C6 - A5 - | D6 - - - A5 - . . | "
                         "Bb5 - D6 - F6 - D6 - | C6 - E6 - G6 - E6 - | C#6 - - - E6 - - - | A5 - - - . . . ."),
    }),
    "island_west": dict(bpm=100, lead="lead12", double="bell", double_oct=0, bass="root5", arp="alt", drums="light", order="AABA", sections={
        "A": dict(chords="G | G | C | G | G | Em | A7 D7 | G",
                  melody="D5 - - B4 D5 - G5 - | B5 - A5 - G5 - - - | E5 - - G5 C6 - B5 - | A5 - G5 - D5 - - - | "
                         "D5 - - B4 D5 - G5 - | B5 - - A5 G5 - E5 - | C#5 - E5 - F#5 - A5 - | G5 - - - - - . ."),
        "B": dict(chords="C | G | D | G | C | G | D7 | G",
                  melody="E5 - G5 - C6 - - - | B5 - G5 - D5 - - - | F#5 - A5 - D6 - C6 - | B5 - - - G5 - . . | "
                         "G5 - C6 - E6 - D6 - | D6 - B5 - G5 - B5 - | A5 - - F#5 C6 - A5 - | G5 - - - . . . ."),
    }),
    "island_pirate": dict(bpm=96, lead="lead25", double="bell", double_oct=0, bass="octave", arp="up", drums="light", order="ABAB", sections={
        "A": dict(chords="F | C | Dm | Bb | F | C | Bb C | F",
                  melody="A5 - . C6 - . A5 F5 | G5 - - - E5 - C5 - | F5 - . A5 - . F5 D5 | D5 - - - Bb4 - . . | "
                         "A5 - . C6 - . F6 E6 | D6 - C6 - G5 - E5 - | F5 - D5 - E5 - G5 - | F5 - - - - - . ."),
        "B": dict(chords="Bb | F | Gm | C | Bb | F | Gm C | F",
                  melody="D6 - - Bb5 F5 - Bb5 - | C6 - - A5 F5 - . . | Bb5 - - G5 D5 - G5 - | E5 - G5 - C6 - . . | "
                         "D6 - F6 - D6 - Bb5 - | C6 - A5 - F5 - A5 - | G5 - Bb5 - E5 - G5 - | F5 - - - . . . ."),
    }),
    "island_desert": dict(bpm=88, lead="harm", double="bell", double_oct=1, bass="long", pad=True, drums="darbuka", order="ABAB", sections={
        "A": dict(chords="Dm | C | Bb | A | Dm | Gm | Bb A | Dm",
                  melody="D5 - E5 F5 A5 - - - | G5 - F5 E5 C5 - - - | F5 - E5 D5 Bb4 - D5 - | C#5 - - - A4 - - - | "
                         "D5 - F5 - A5 - D6 - | Bb5 - A5 G5 D5 - G5 - | F5 - E5 D5 C#5 - E5 - | D5 - - - - - . ."),
        "B": dict(chords="Gm | Dm | Bb | A | Gm | Dm | Bb A | A",
                  melody="G5 - Bb5 - D6 - - - | C6 - Bb5 A5 F5 - - - | D6 - C6 Bb5 F5 - Bb5 - | A5 - - - C#6 - E6 - | "
                         "D6 - Bb5 - G5 - Bb5 - | A5 - F5 - D5 - F5 - | E5 - F5 E5 C#5 - A4 - | A4 - - - . . . ."),
    }),
    "island_alien": dict(bpm=90, lead="lead25", double="bell", double_oct=1, bass="long", arp="up", pad=True, drums="space", order="ABAB", sections={
        "A": dict(chords="Cmaj7 | D | Cmaj7 | D | Am7 | Bm7 | Cmaj7 D | Em",
                  melody="E5 - G5 - B5 - - - | A5 - F#5 - D5 - - - | E5 - G5 - B5 - E6 - | D6 - - - A5 - . . | "
                         "C6 - B5 - A5 - E5 - | F#5 - - - D5 - B4 - | C5 - E5 - F#5 - A5 - | G5 - - - - - . ."),
        "B": dict(chords="Fmaj7 | Ebmaj7 | Fmaj7 | G | Am7 | Fmaj7 | Dm7 G | C",
                  melody="A5 - C6 - E6 - - - | D6 - Bb5 - G5 - - - | A5 - C6 - F6 - E6 - | D6 - - - B5 - . . | "
                         "C6 - E6 - G6 - E6 - | F6 - - - C6 - A5 - | D6 - C6 - B5 - G5 - | C6 - - - . . . ."),
    }),
})


def amb_buffer(sec=30.0):
    return np.zeros(int(SR * sec) + SR * 3)


def wind(n, depth=0.6, speed=0.07, cutoff=6):
    nz = rng.uniform(-1, 1, n)
    w = smooth(smooth(nz, cutoff * 10), cutoff * 10)
    t = t_of(n)
    return w * (0.5 + depth * 0.5 * np.sin(2 * np.pi * speed * t) + 0.2 * np.sin(2 * np.pi * speed * 2.7 * t)) * 6


def chirp(n):
    t = t_of(n)
    f0 = rng.uniform(2600, 4200)
    f = f0 * (1 + 0.25 * np.sin(2 * np.pi * rng.uniform(18, 30) * t))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 18)


def drip(n):
    t = t_of(n)
    f = rng.uniform(900, 1500) * (1 + 1.2 * np.exp(-t * 40))
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 30)
    out = s.copy()
    for k, g in ((int(0.09 * SR), 0.35), (int(0.19 * SR), 0.18)):
        out[k:] += s[: n - k] * g
    return out


def ambience(kind):
    sec = 30.0
    total = int(SR * sec)
    buf = amb_buffer(sec)
    n = len(buf)
    if kind in ("meadow", "map"):
        buf += wind(n, 0.4, 0.05) * 0.25
        for _ in range(26 if kind == "meadow" else 14):
            at = int(rng.uniform(0, sec) * SR)
            for k in range(int(rng.integers(2, 5))):
                c = chirp(int(0.09 * SR)) * 0.10
                i = at + int(k * 0.13 * SR)
                buf[i:i + len(c)] += c[: max(0, min(len(c), n - i))]
    elif kind == "cave":
        buf += wind(n, 0.3, 0.03, 12) * 0.25
        buf += np.sin(2 * np.pi * 42 * t_of(n)) * 0.03
        for _ in range(22):
            at = int(rng.uniform(0, sec) * SR)
            d = drip(int(0.5 * SR)) * 0.12
            buf[at:at + len(d)] += d[: max(0, min(len(d), n - at))]
    elif kind == "snow":
        buf += wind(n, 0.9, 0.06, 4) * 0.45
        for _ in range(6):
            at = int(rng.uniform(0, sec) * SR)
            b = bell(freq(rng.choice([88, 91, 95, 100])), int(1.5 * SR)) * 0.4
            buf[at:at + len(b)] += b[: max(0, min(len(b), n - at))]
    elif kind == "castle":
        buf += np.sin(2 * np.pi * 55 * t_of(n)) * 0.04 + np.sin(2 * np.pi * 82.5 * t_of(n)) * 0.02
        for _ in range(240):
            at = int(rng.uniform(0, sec) * SR)
            c = rng.uniform(-1, 1, int(0.01 * SR)) * np.exp(-t_of(int(0.01 * SR)) * 300) * rng.uniform(0.05, 0.25)
            buf[at:at + len(c)] += c[: max(0, min(len(c), n - at))]
    elif kind == "haunt":
        buf += wind(n, 0.9, 0.04, 6) * 0.4
        for _ in range(5):
            at = int(rng.uniform(0, sec) * SR)
            b = bell(freq(rng.choice([57, 60, 64, 63])), int(3 * SR)) * 0.45
            buf[at:at + len(b)] += b[: max(0, min(len(b), n - at))]
        for _ in range(4):
            at = int(rng.uniform(0, sec) * SR)
            hn = int(0.5 * SR)
            hoot = np.sin(2 * np.pi * 420 * t_of(hn) * (1 - 0.1 * t_of(hn))) * np.sin(np.pi * t_of(hn) / 0.5) * 0.05
            for k in (0, int(0.6 * SR)):
                i = at + k
                buf[i:i + hn] += hoot[: max(0, min(hn, n - i))]
    elif kind == "manor":
        for i in range(int(sec)):
            at = int(i * SR)
            tk = rng.uniform(-1, 1, int(0.008 * SR)) * 0.08
            buf[at:at + len(tk)] += tk
        for _ in range(5):
            at = int(rng.uniform(0, sec) * SR)
            cn = int(0.8 * SR)
            f = 70 + 30 * np.sin(2 * np.pi * 1.3 * t_of(cn))
            creak = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * t_of(cn) / 0.8) * 0.03
            buf[at:at + cn] += creak[: max(0, min(cn, n - at))]
        buf += wind(n, 0.5, 0.03, 10) * 0.15
    elif kind == "west":  # dry gusts and a hawk now and then
        buf += wind(n, 1.0, 0.05, 5) * 0.4
        for _ in range(4):
            at = int(rng.uniform(0, sec) * SR)
            hn = int(0.9 * SR)
            f = 2300 - 900 * t_of(hn) / 0.9
            cry = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t_of(hn) / 0.9) ** 2 * 0.05
            buf[at:at + hn] += cry[: max(0, min(hn, n - at))]
    elif kind == "pirate":  # waves rolling in, gulls, a creaking hull
        t = t_of(n)
        buf += wind(n, 0.2, 0.03, 3) * 0.35 * (0.6 + 0.4 * np.sin(2 * np.pi * t / 6.0))
        for _ in range(7):
            at = int(rng.uniform(0, sec) * SR)
            for k in range(int(rng.integers(2, 4))):
                gn = int(0.22 * SR)
                f = rng.uniform(1300, 1700) * (1 + 0.3 * np.exp(-t_of(gn) * 12))
                gull = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t_of(gn) * 9) * 0.05
                i = at + int(k * 0.28 * SR)
                buf[i:i + gn] += gull[: max(0, min(gn, n - i))]
        for _ in range(3):
            at = int(rng.uniform(0, sec) * SR)
            cn = int(0.9 * SR)
            f = 60 + 25 * np.sin(2 * np.pi * 1.1 * t_of(cn))
            creak = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.sin(np.pi * t_of(cn) / 0.9) * 0.025
            buf[at:at + cn] += creak[: max(0, min(cn, n - at))]
    elif kind == "desert":  # hot wind and hissing sand
        buf += wind(n, 0.8, 0.04, 7) * 0.35
        hiss = rng.uniform(-1, 1, n)
        buf += (hiss - smooth(hiss, 6)) * 0.02 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.05 * t_of(n)))
    elif kind == "alien":  # a low hum and warbling bleeps
        t = t_of(n)
        buf += np.sin(2 * np.pi * 48 * t) * 0.04 + np.sin(2 * np.pi * 72.5 * t) * 0.02
        buf += wind(n, 0.4, 0.02, 14) * 0.15
        for _ in range(12):
            at = int(rng.uniform(0, sec) * SR)
            bn = int(rng.uniform(0.2, 0.6) * SR)
            f0 = rng.uniform(500, 1400)
            f = f0 * (1 + 0.5 * np.sin(2 * np.pi * rng.uniform(5, 12) * t_of(bn)))
            bl = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t_of(bn) / (bn / SR)) * 0.04
            buf[at:at + bn] += bl[: max(0, min(bn, n - at))]
    buf[: n - total] += buf[total:]
    st = np.stack([buf[:total], np.roll(buf[:total], int(0.011 * SR))], axis=1)
    st *= 0.06 / (np.sqrt(np.mean(st ** 2)) + 1e-9)
    return np.clip(st, -0.9, 0.9)


AMBIENCE = ["meadow", "cave", "snow", "castle", "haunt", "manor", "map", "west", "pirate", "desert", "alien"]


if __name__ == "__main__":
    want = sys.argv[1:]
    for name, tr in TRACKS.items():
        if not want or name in want:
            write_ogg(name, render(tr))
    for kind in AMBIENCE:
        if not want or ("amb_" + kind) in want or kind in want:
            write_ogg("amb_" + kind, ambience(kind))
