"""Synthesizes the game's retro sound effects into assets/sfx/*.wav.

Every sound is generated from oscillators and noise, so they're all original
(no licensing). Tweak a recipe below and re-run:

    python tools/make_sfx.py

Godot re-imports the WAVs the next time the editor (or `godot --import`) runs.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(7)  # fixed seed: regenerating gives identical files


# --- building blocks -------------------------------------------------------

def secs(d):
    return np.arange(int(SR * d)) / SR


def sweep(f0, f1, d, curve="exp"):
    t = secs(d) / d
    if curve == "exp":
        return f0 * (f1 / f0) ** t
    return f0 + (f1 - f0) * t


def osc(freq, shape="square", duty=0.5):
    freq = np.asarray(freq, dtype=float)
    phase = np.cumsum(freq / SR) % 1.0
    if shape == "square":
        return np.where(phase < duty, 1.0, -1.0)
    if shape == "triangle":
        return 4.0 * np.abs(phase - 0.5) - 1.0
    if shape == "saw":
        return 2.0 * phase - 1.0
    return np.sin(2 * np.pi * phase)


def noise(d):
    return rng.uniform(-1, 1, int(SR * d))


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be a number or a per-sample array."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def env(n, attack=0.004, decay=6.0, hold=0.0):
    """Short linear attack, optional hold, then exponential decay (rate per second)."""
    t = np.arange(n) / SR
    e = np.minimum(t / max(attack, 1e-6), 1.0)
    after = np.clip(t - attack - hold, 0, None)
    return e * np.exp(-decay * after)


def fade_out(x, d=0.01):
    n = min(len(x), int(SR * d))
    x[-n:] *= np.linspace(1, 0, n)
    return x


def note(name):
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3,
             "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + 12 * (octave - 4)) / 12)


def tone(freq, d, shape="square", duty=0.5, decay=8.0, attack=0.003, vibrato=0.0):
    t = secs(d)
    f = np.full(len(t), float(freq)) if np.isscalar(freq) else freq
    if vibrato:
        f = f * (1 + vibrato * np.sin(2 * np.pi * 6.0 * t))
    return osc(f, shape, duty) * env(len(t), attack, decay)


def seq(*parts):
    return np.concatenate(parts)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def delay(x, d, gain):
    pad = np.zeros(int(SR * d))
    return mix(x, seq(pad, x * gain))


def arp(notes, step, shape="square", duty=0.5, decay=10.0, tail=0.0):
    parts = [tone(note(n), step, shape, duty, decay) for n in notes[:-1]]
    parts.append(tone(note(notes[-1]), step + tail, shape, duty, decay * 0.5))
    return seq(*parts)


# --- the sounds ------------------------------------------------------------

def jump():
    d = 0.16
    f = sweep(240, 640, d)
    return osc(f, "square", 0.25) * env(len(f), 0.003, 9) * 0.55 + osc(f / 2, "triangle") * env(len(f), 0.003, 9) * 0.3


def double_jump():
    d = 0.13
    f = sweep(520, 1300, d)
    a = osc(f, "square", 0.125) * env(len(f), 0.002, 10)
    return delay(a * 0.5, 0.06, 0.45)


def land():
    d = 0.09
    thump = osc(sweep(110, 45, d), "sine") * env(int(SR * d), 0.001, 30)
    dust = lowpass(noise(d), 900) * env(int(SR * d), 0.001, 40)
    return thump * 0.7 + dust * 0.9


def land_hard():
    d = 0.3
    thump = osc(sweep(85, 30, d), "sine") * env(int(SR * d), 0.001, 12)
    rumble = lowpass(noise(d), 450) * env(int(SR * d), 0.001, 14)
    return thump * 0.9 + rumble * 1.6


def skid():
    d = 0.2
    t = secs(d)
    n = noise(d)
    band = lowpass(n, 3500) - lowpass(n, 900)
    return band * (0.6 + 0.4 * np.sin(2 * np.pi * 32 * t)) * env(len(t), 0.01, 10) * 1.4


def spin():
    d = 0.36
    t = secs(d)
    f = (380 + 240 * np.sin(2 * np.pi * 14 * t)) * (1 + t * 1.6)
    whirl = osc(f, "triangle") * env(len(t), 0.01, 5) * 0.45
    air = lowpass(noise(d), 2500 + 1500 * np.sin(2 * np.pi * 7 * t)) * env(len(t), 0.02, 6) * 0.5
    return whirl + air


def grab():
    return seq(tone(note("D5"), 0.04, "square", 0.25, 18), tone(note("A5"), 0.06, "square", 0.25, 14)) * 0.45


def throw():
    d = 0.28
    t = secs(d)
    cutoff = 400 + 3800 * np.sin(np.pi * t / d)
    whoosh = lowpass(noise(d), cutoff) * np.sin(np.pi * t / d) * 1.1
    zip_ = osc(sweep(750, 220, 0.12), "square", 0.25) * env(int(SR * 0.12), 0.002, 14) * 0.35
    return mix(whoosh, zip_)


def bounce():
    d = 0.3
    t = secs(d)
    f = sweep(170, 760, d) * (1 + 0.12 * np.exp(-t * 8) * np.sin(2 * np.pi * 26 * t))
    return osc(f, "sine") * env(len(t), 0.003, 7) * 0.8 + osc(f, "square", 0.5) * env(len(t), 0.003, 12) * 0.12


def ride():
    d = 0.08
    return osc(sweep(360, 210, d), "triangle") * env(int(SR * d), 0.002, 22) * 0.7


def dismount():
    d = 0.12
    return osc(sweep(640, 300, d), "square", 0.25) * env(int(SR * d), 0.002, 14) * 0.4


def bump():
    d = 0.12
    body = osc(sweep(140, 90, d), "square", 0.5) * env(int(SR * d), 0.001, 26) * 0.4
    knock = lowpass(noise(d), 1200) * env(int(SR * d), 0.001, 45) * 1.0
    return body + knock


def item_appear():
    notes = ["C5", "E5", "G5", "C6", "E6", "G6"]
    return arp(notes, 0.045, "square", 0.5, 6, tail=0.08) * 0.32


def powerup():
    notes = ["G5", "B5", "D6", "G6", "B6", "D7"]
    a = arp(notes, 0.04, "square", 0.25, 6, tail=0.12) * 0.3
    return delay(a, 0.07, 0.3)


def star():
    notes = ["C6", "G5", "E6", "C6", "G6", "E6", "C7"]
    return delay(arp(notes, 0.05, "triangle", 0.5, 4, tail=0.15) * 0.55, 0.09, 0.35)


def checkpoint():
    def bell(n, d):
        f = note(n)
        t = secs(d)
        return (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2.01 * t)) * env(len(t), 0.002, 7)
    return seq(bell("E6", 0.11), bell("A6", 0.45)) * 0.42


def goal():
    lead = seq(*(tone(note(n), 0.1, "square", 0.5, 5) for n in ["C5", "E5", "G5", "C6"]),
               tone(note("G5"), 0.1, "square", 0.5, 5),
               tone(note("C6"), 0.55, "square", 0.5, 2.5, vibrato=0.012))
    bass = seq(*(tone(note(n), 0.2, "triangle", 0.5, 3) for n in ["C3", "G3"]),
               tone(note("C3"), 0.65, "triangle", 0.5, 2))
    return fade_out(mix(lead * 0.3, bass * 0.5), 0.05)


def clear():
    up = arp(["C5", "E5", "G5", "C6", "E6", "G6", "C7"], 0.07, "square", 0.25, 5, tail=0.5) * 0.28
    bass = seq(tone(note("C3"), 0.28, "triangle", 0.5, 3), tone(note("F3"), 0.21, "triangle", 0.5, 3),
               tone(note("G3"), 0.21, "triangle", 0.5, 3), tone(note("C3"), 0.5, "triangle", 0.5, 2))
    return fade_out(mix(up, bass * 0.5), 0.05)


def fall():
    d = 0.6
    t = secs(d)
    f = sweep(950, 110, d) * (1 + 0.03 * np.sin(2 * np.pi * 11 * t))
    return fade_out(osc(f, "square", 0.5) * env(len(t), 0.005, 2.5) * 0.32)


def respawn():
    a = arp(["E6", "B6", "E7"], 0.035, "sine", 0.5, 8, tail=0.06)
    return delay(a * 0.45, 0.05, 0.4)


def ui_move():
    return tone(880, 0.04, "triangle", 0.5, 30) * 0.45


def ui_confirm():
    return seq(tone(note("E5"), 0.04, "square", 0.25, 20), tone(note("B5"), 0.07, "square", 0.25, 14)) * 0.38


def ui_back():
    return seq(tone(note("B4"), 0.04, "square", 0.25, 20), tone(note("E4"), 0.07, "square", 0.25, 14)) * 0.36


def join():
    return arp(["C5", "G5", "C6"], 0.05, "triangle", 0.5, 10, tail=0.06) * 0.6


def ready():
    return seq(tone(note("G5"), 0.05, "square", 0.5, 16), tone(note("C6"), 0.12, "square", 0.5, 9)) * 0.35


def pause():
    return seq(tone(note("B5"), 0.06, "square", 0.25, 14), tone(note("G5"), 0.06, "square", 0.25, 14),
               tone(note("B5"), 0.1, "square", 0.25, 10)) * 0.36


def start():
    lead = seq(*(tone(note(n), 0.07, "square", 0.25, 9) for n in ["G4", "C5", "E5"]),
               tone(note("G5"), 0.3, "square", 0.25, 4))
    return fade_out(mix(lead * 0.33, tone(note("C3"), 0.5, "triangle", 0.5, 3) * 0.45), 0.04)


def beep():
    return tone(1180, 0.07, "square", 0.5, 18) * 0.3




def stomp():
    d = 0.1
    squish = osc(sweep(420, 140, d), "square", 0.5) * env(int(SR * d), 0.001, 22) * 0.4
    thump = lowpass(noise(d), 700) * env(int(SR * d), 0.001, 35) * 0.9
    return squish + thump


def kick():
    d = 0.09
    hit = lowpass(noise(d), 2500) * env(int(SR * d), 0.001, 45) * 0.8
    zip_ = osc(sweep(220, 700, 0.07), "square", 0.25) * env(int(SR * 0.07), 0.001, 20) * 0.35
    return mix(hit, zip_)


def hurt():
    return arp(["B5", "G5", "E5", "C5", "G4"], 0.055, "square", 0.5, 14, tail=0.08) * 0.32


def die():
    pop = osc(sweep(900, 1800, 0.05), "sine") * env(int(SR * 0.05), 0.001, 30) * 0.5
    fall_ = osc(sweep(700, 140, 0.55), "square", 0.25) * env(int(SR * 0.55), 0.003, 3) * 0.3
    return fade_out(seq(pop, fall_))


def coin():
    return seq(tone(note("B5"), 0.05, "square", 0.5, 4), tone(note("E6"), 0.28, "square", 0.5, 9)) * 0.28


def medal():
    a = arp(["C6", "E6", "G6", "C7", "E7"], 0.05, "square", 0.25, 6, tail=0.2) * 0.26
    b = arp(["C5", "G5", "C6"], 0.08, "triangle", 0.5, 4, tail=0.2) * 0.4
    return delay(mix(a, b), 0.08, 0.3)


def rescue():
    a = arp(["G5", "C6", "E6", "G6", "C7"], 0.07, "square", 0.5, 5, tail=0.25) * 0.28
    return delay(mix(a, respawn() * 0.6), 0.1, 0.25)


def switch():
    click = lowpass(noise(0.02), 4000) * env(int(SR * 0.02), 0.0005, 120) * 0.6
    return seq(click, tone(note("A5"), 0.05, "square", 0.25, 18) * 0.3, tone(note("E6"), 0.09, "square", 0.25, 12) * 0.3)


def gate():
    d = 0.55
    t = secs(d)
    grind = lowpass(noise(d), 500) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * t)) * env(len(t), 0.03, 3) * 1.2
    hum = osc(np.full(len(t), 62.0), "square", 0.5) * env(len(t), 0.03, 4) * 0.18
    return fade_out(grind + hum, 0.06)


def spring():
    d = 0.3
    t = secs(d)
    f = sweep(200, 900, d) * (1 + 0.15 * np.sin(2 * np.pi * 30 * t) * np.exp(-t * 6))
    return osc(f, "sine") * env(len(t), 0.002, 6) * 0.75


def cannon():
    d = 0.35
    boom = osc(sweep(90, 35, d), "sine") * env(int(SR * d), 0.001, 9) * 0.9
    blast = lowpass(noise(d), 900) * env(int(SR * d), 0.001, 14) * 1.2
    return boom + blast


def thud():
    d = 0.32
    return osc(sweep(75, 28, d), "sine") * env(int(SR * d), 0.001, 9) + lowpass(noise(d), 300) * env(int(SR * d), 0.001, 12) * 1.8


def boss_hit():
    crunch = osc(sweep(320, 90, 0.16), "square", 0.5) * env(int(SR * 0.16), 0.001, 12) * 0.4
    hit = lowpass(noise(0.12), 1800) * env(int(SR * 0.12), 0.001, 25) * 0.9
    ding = tone(note("E6"), 0.25, "triangle", 0.5, 8) * 0.35
    return mix(crunch, hit, ding)


def boss_down():
    boom = lowpass(noise(0.7), 600) * env(int(SR * 0.7), 0.002, 4) * 1.4
    down = arp(["G5", "E5", "C5", "G4", "C4"], 0.09, "square", 0.5, 6, tail=0.3) * 0.3
    return fade_out(mix(boom, down), 0.08)


def roar():
    d = 0.7
    t = secs(d)
    growl = osc(np.full(len(t), 85.0) * (1 + 0.08 * np.sin(2 * np.pi * 5 * t)), "saw") * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t))
    body = lowpass(growl, 900) * env(len(t), 0.05, 2.5) * 1.2
    air = lowpass(noise(d), 1200) * env(len(t), 0.05, 3) * 0.6
    return fade_out(body + air, 0.08)


def talk():
    return tone(640, 0.045, "triangle", 0.5, 25) * 0.4

def pipe():
    """Going down a warp pipe: three falling pulses."""
    parts = []
    for f in (330, 247, 165):
        d = 0.09
        parts.append(osc(sweep(f, f * 0.8, d), "square", 0.5) * env(int(SR * d), 0.002, 9) * 0.38)
        parts.append(np.zeros(int(SR * 0.03)))
    return seq(*parts)


def secret():
    """Found something hidden: a bright rising chime."""
    notes = ["G5", "F#5", "D#5", "A4", "G#4", "E5", "G#5", "C6"]
    a = arp(notes, 0.07, "square", 0.25, 5, tail=0.2) * 0.3
    return delay(a, 0.09, 0.25)


def bubble():
    """Wrapped in a bubble: a soft wobbling rise."""
    d = 0.35
    t = secs(d)
    f = sweep(300, 700, d) * (1 + 0.06 * np.sin(2 * np.pi * 14 * t))
    return osc(f, "sine") * env(len(t), 0.01, 5) * 0.55


def lens_open():
    """A straggler's magnifying lens opening: a glassy rising shimmer with a soft whoosh."""
    d = 0.32
    t = secs(d)
    glass = osc(sweep(900, 1800, d), "sine") * env(len(t), 0.01, 7) * 0.4
    shimmer = osc(sweep(2600, 3400, d) * (1 + 0.03 * np.sin(2 * np.pi * 30 * t)), "triangle") * env(len(t), 0.02, 9) * 0.18
    whoosh = lowpass(noise(d), 2500) * env(len(t), 0.03, 8) * 0.25
    return mix(glass, shimmer, whoosh)


def lens_tick():
    """The countdown, once a second: a sharp warning blip with a low heartbeat thump (pitched up in game)."""
    blip = tone(1250, 0.09, "square", 0.3, decay=28) * 0.45
    thump = osc(sweep(140, 70, 0.12), "sine") * env(int(SR * 0.12), 0.002, 22) * 0.8
    return mix(blip, thump)


def lens_break():
    """Time's up: the lens shatters (a bright crack, falling glass bits, a low boom)."""
    crack = lowpass(noise(0.06), 9000) * env(int(SR * 0.06), 0.0005, 60) * 0.9
    bits = mix(*[seq(np.zeros(int(SR * (0.02 + 0.035 * k))), tone(2200 + 500 * (k % 3), 0.05, "triangle", decay=45) * 0.25) for k in range(7)])
    boom = osc(sweep(200, 45, 0.4), "sine") * env(int(SR * 0.4), 0.002, 7) * 0.7
    return mix(crack, bits, boom)


def bubble_swoosh():
    """A bubble swung round hard: an airy, wobbly whoosh."""
    d = 0.3
    t = secs(d)
    air = lowpass(noise(d), 1800) * env(len(t), 0.05, 6) * 0.55
    wob = osc(sweep(380, 620, d) * (1 + 0.08 * np.sin(2 * np.pi * 11 * t)), "sine") * env(len(t), 0.04, 8) * 0.25
    return mix(air, wob)


def bubble_bonk():
    """A bubble bumping the edge of the screen: a soft rubbery boing."""
    d = 0.22
    t = secs(d)
    f = 260 * (1 + 0.35 * np.exp(-t * 18) * np.sin(2 * np.pi * 9 * t))
    return osc(f, "sine") * env(len(t), 0.002, 12) * 0.7


def pop():
    """A bubble bursting."""
    d = 0.08
    snap = osc(sweep(1400, 500, d), "sine") * env(int(SR * d), 0.0005, 40) * 0.7
    air = lowpass(noise(0.05), 5000) * env(int(SR * 0.05), 0.0005, 70) * 0.5
    return mix(snap, air)


def one_up():
    """Extra life: a bouncy major run."""
    a = arp(["E5", "G5", "E6", "C6", "D6", "G6"], 0.075, "square", 0.25, 7, tail=0.15) * 0.3
    return delay(a, 0.08, 0.2)


def lose():
    """Whole team down: a sad little fall."""
    a = arp(["C5", "B4", "A#4", "A4"], 0.18, "square", 0.5, 4, tail=0.35) * 0.3
    b = arp(["C4", "B3", "A#3", "A3"], 0.18, "triangle", 0.5, 3, tail=0.35) * 0.35
    return fade_out(mix(a, b), 0.1)


def game_over():
    """Everyone out of lives."""
    a = arp(["G4", "D#4", "C4", "G3"], 0.28, "square", 0.5, 2.5, tail=0.6) * 0.3
    b = arp(["C3", "C3", "G2", "C2"], 0.28, "triangle", 0.5, 2, tail=0.6) * 0.4
    return fade_out(mix(a, b), 0.15)


def pound():
    """Ground pound: a whoosh into a heavy thump."""
    whoosh = lowpass(noise(0.12), sweep(800, 3000, 0.12)) * env(int(SR * 0.12), 0.05, 3) * 0.5
    hit = thud() * 1.1
    return seq(whoosh, hit)


def mount():
    """Climbing onto a mount."""
    return arp(["C5", "G5", "C6"], 0.06, "square", 0.25, 9, tail=0.08) * 0.32


def flutter():
    """A mount's flutter / flap."""
    d = 0.12
    t = secs(d)
    f = 420 + 80 * np.sin(2 * np.pi * 40 * t)
    return osc(f, "triangle") * env(len(t), 0.002, 14) * 0.45


def cheer():
    """Little sprouts cheering."""
    parts = [tone(note(n), 0.06, "square", 0.125, 18) * 0.22 for n in ("A6", "C7", "A6", "E7")]
    return seq(*parts)


def boom():
    """A bomber going off: a deep thump under a rumble of noise."""
    d = 0.75
    t = secs(d)
    cutoff = 180 + 3200 * np.exp(-t * 9)
    rumble = lowpass(noise(d), cutoff) * env(len(t), 0.002, 4.5) * 1.4
    thump = osc(sweep(120, 35, 0.35), "sine") * env(int(SR * 0.35), 0.002, 9) * 0.9
    return mix(rumble, thump)


def snort():
    """A charger pawing the ground: two short huffs."""
    d = 0.11
    huff = lowpass(noise(d), 900) * env(int(SR * d), 0.004, 20) * 0.9
    return seq(huff, np.zeros(int(SR * 0.05)), huff * 0.8)


def puff():
    """A pufferfish blowing up: a wobbling rise."""
    d = 0.26
    t = secs(d)
    f = sweep(220, 560, d) * (1 + 0.08 * np.sin(2 * np.pi * 30 * t))
    return osc(f, "triangle") * env(len(t), 0.01, 6) * 0.7 + lowpass(noise(d), 1500) * env(len(t), 0.005, 10) * 0.3


def crumble():
    """A crumble block starting to give way: a gritty crackle."""
    d = 0.32
    t = secs(d)
    grit = lowpass(noise(d), 2600) * env(len(t), 0.002, 9) * 0.9
    ticks = sum(np.roll(lowpass(noise(d), 5000) * env(len(t), 0.001, 60), int(SR * k * 0.05)) for k in range(5)) * 0.25
    return grit + ticks


def bumper():
    """Pinball bumper: a bright ding with a springy bend."""
    d = 0.22
    t = secs(d)
    f = 880 * (1 + 0.3 * np.exp(-t * 30))
    return osc(f, "square", 0.25) * env(len(t), 0.001, 16) * 0.3 + osc(f * 1.5, "sine") * env(len(t), 0.001, 10) * 0.4


def beam_out():
    """Fast travel, leaving: a shimmering sweep up with sparkles on top (beamed up)."""
    d = 0.6
    t = secs(d)
    body = osc(sweep(220, 1760, d), "triangle") * (0.6 + 0.4 * np.sin(2 * np.pi * 28 * t)) * env(len(t), 0.03, 2.5) * 0.4
    shimmer = lowpass(noise(d), sweep(1500, 7000, d)) * env(len(t), 0.05, 3.0) * 0.22
    sparkle = arp(["C6", "E6", "G6", "C7", "E7"], 0.08, "square", 0.25, 9, tail=0.15) * 0.16
    return mix(body, shimmer, seq(np.zeros(int(SR * 0.12)), sparkle))


def beam_in():
    """Fast travel, arriving: a sweep down that lands on a bright chime."""
    d = 0.42
    t = secs(d)
    body = osc(sweep(1760, 330, d), "triangle") * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t)) * env(len(t), 0.01, 3.0) * 0.38
    shimmer = lowpass(noise(d), sweep(6000, 1200, d)) * env(len(t), 0.01, 5.0) * 0.18
    chime = delay(arp(["G5", "C6", "G6"], 0.06, "square", 0.25, 6, tail=0.25) * 0.22, 0.08, 0.3)
    return mix(body, shimmer, seq(np.zeros(int(SR * 0.3)), chime))


def tp_join():
    """Someone drops in: beamed down onto the map, landing on a bright rising hello."""
    d = 0.35
    t = secs(d)
    body = osc(sweep(1400, 520, d), "triangle") * (0.6 + 0.4 * np.sin(2 * np.pi * 30 * t)) * env(len(t), 0.01, 3.5) * 0.34
    shimmer = lowpass(noise(d), sweep(6500, 1500, d)) * env(len(t), 0.01, 6.0) * 0.16
    hello = delay(arp(["C5", "E5", "G5", "C6", "E6"], 0.055, "square", 0.25, 7, tail=0.22) * 0.24, 0.07, 0.3)
    return mix(body, shimmer, seq(np.zeros(int(SR * 0.24)), hello))


def tp_leave():
    """Someone drops out: a falling goodbye, then beamed up and away."""
    bye = arp(["E6", "C6", "G5", "E5"], 0.06, "square", 0.25, 8, tail=0.12) * 0.22
    d = 0.5
    t = secs(d)
    body = osc(sweep(330, 2200, d), "triangle") * (0.6 + 0.4 * np.sin(2 * np.pi * 26 * t)) * env(len(t), 0.04, 3.0) * 0.36
    shimmer = lowpass(noise(d), sweep(1200, 7500, d)) * env(len(t), 0.06, 3.5) * 0.2
    return mix(bye, seq(np.zeros(int(SR * 0.16)), mix(body, shimmer)))


def wall_slide():
    # the scrape of a hand and a shoe dragging down a wall: gritty, rough noise
    d = 0.2
    t = secs(d)
    n = noise(d)
    band = lowpass(n, 2600) - lowpass(n, 500)
    grit = (np.abs(np.sin(2 * np.pi * 47 * t)) ** 3) * 0.6 + 0.4
    return band * grit * env(len(t), 0.015, 9) * 1.3


def wall_jump():
    # a kick off the wall (a thud and a slap), then up and away
    d = 0.06
    slap = lowpass(noise(d), 3000) * env(int(SR * d), 0.001, 55) * 0.8
    thud = osc(sweep(160, 70, d), "sine") * env(int(SR * d), 0.001, 35) * 0.6
    f = sweep(300, 900, 0.14)
    up = osc(f, "square", 0.25) * env(len(f), 0.004, 10) * 0.4 + osc(f / 2, "triangle") * env(len(f), 0.004, 10) * 0.25
    return mix(slap, thud, seq(np.zeros(int(SR * 0.025)), up))


def fireball():
    # a little whoosh of flame, flicking off your hand
    d = 0.14
    t = secs(d)
    roar = lowpass(noise(d), 1800 + 1200 * np.exp(-t * 20)) * env(len(t), 0.004, 14) * 0.9
    pop = osc(sweep(600, 260, 0.06), "square", 0.25) * env(int(SR * 0.06), 0.002, 30) * 0.3
    return mix(roar, pop)


def hammer():
    # a heavy wooden swish as it's tossed, end over end
    d = 0.22
    t = secs(d)
    swish = lowpass(noise(d), 900 + 700 * np.abs(np.sin(2 * np.pi * 9 * t))) * env(len(t), 0.02, 9) * 1.1
    clack = osc(sweep(220, 150, 0.05), "triangle") * env(int(SR * 0.05), 0.001, 40) * 0.5
    return mix(clack, swish)


def jet():
    # a burst of jetpack roar
    d = 0.18
    t = secs(d)
    n = noise(d)
    roar = (lowpass(n, 1400) - lowpass(n, 120)) * (0.75 + 0.25 * np.sin(2 * np.pi * 30 * t))
    return roar * env(len(t), 0.02, 6) * 1.2


def coins_lost():
    # coins spilling out of your pockets: a bright jangle tumbling down, with a shimmer
    notes = ["B6", "G6", "E6", "C6", "A5", "G5", "E5"]
    spill = arp(notes, 0.035, "square", 0.25, 16, tail=0.12) * 0.35
    shimmer = delay(arp(["E7", "C7", "A6"], 0.03, "triangle", 0.5, 20) * 0.25, 0.05, 0.6)
    hit = lowpass(noise(0.05), 3500) * env(int(SR * 0.05), 0.001, 50) * 0.5
    return mix(hit, spill, seq(np.zeros(int(SR * 0.02)), shimmer))


def boss_sting():
    # a boss arena's intro: a low boom, then a stabbed minor chord swelling over a timpani roll
    d = 1.6
    t = secs(d)
    boom = osc(sweep(90, 38, 0.6), "triangle") * env(int(SR * 0.6), 0.002, 4) * 1.0
    roll = lowpass(noise(0.9), 260) * (0.6 + 0.4 * np.sin(2 * np.pi * 18 * secs(0.9))) * env(int(SR * 0.9), 0.3, 3) * 0.9
    chord = sum(tone(note(n), d, "square", 0.25, decay=1.6, attack=0.01) for n in ("E3", "G3", "B3", "E4", "A#4")) * 0.16
    swell = chord * np.minimum(1.0, t / 0.12)
    return mix(boom, seq(np.zeros(int(SR * 0.05)), swell), roll)


def pound_jump():
    """Jumping off a ground pound: a springy boing rising into a bright sparkle."""
    boing = osc(sweep(180, 900, 0.22), "square", 0.3) * env(int(SR * 0.22), 0.004, 5) * 0.32
    ring = sum(tone(note(n), 0.25, "triangle", 0.5, 9) for n in ("C6", "G6", "C7")) * 0.16
    whoosh = lowpass(noise(0.2), sweep(600, 4000, 0.2)) * env(int(SR * 0.2), 0.02, 6) * 0.35
    return mix(boing, whoosh, seq(np.zeros(int(SR * 0.08)), ring))


def roll_boost():
    """A roll boost: a quick tumbling whoosh with a little rev."""
    d = 0.16
    whoosh = lowpass(noise(d), sweep(500, 2600, d)) * env(int(SR * d), 0.01, 10) * 0.55
    rev = osc(sweep(140, 320, d), "saw") * env(int(SR * d), 0.004, 12) * 0.18
    return mix(whoosh, rev)


def sprint_on():
    """The sprint key pressed: a short, light rising whoosh with a soft two-note blip (quiet: it's frequent)."""
    d = 0.14
    whoosh = lowpass(noise(d), sweep(900, 4200, d)) * env(int(SR * d), 0.012, 14) * 0.45
    blip = seq(tone(note("E5"), 0.035, "triangle", decay=30), tone(note("B5"), 0.06, "triangle", decay=26)) * 0.3
    return mix(whoosh, blip)


def bonk():
    """A roll into something too big: a hollow clonk, then a little dizzy warble."""
    clonk = osc(sweep(420, 160, 0.12), "square", 0.4) * env(int(SR * 0.12), 0.002, 14) * 0.5
    knock = lowpass(noise(0.08), 900) * env(int(SR * 0.08), 0.001, 30) * 0.6
    d = 0.5
    t = secs(d)
    warble = osc(900 + 220 * np.sin(2 * np.pi * 7 * t), "triangle") * env(len(t), 0.02, 3) * 0.18
    return mix(clonk, knock, seq(np.zeros(int(SR * 0.08)), warble))


def alarm():
    """A disaster's coming (Last One Standing): two quick rising square-wave whoops."""
    d = 0.16
    whoop = osc(sweep(520, 980, d), "square", 0.35) * env(int(SR * d), 0.005, 5) * 0.32
    return seq(whoop, np.zeros(int(SR * 0.04)), whoop)


def zap():
    """A lightning strike: a sharp crack, a buzzing tail and a low rumble."""
    crack = noise(0.05) * env(int(SR * 0.05), 0.001, 40) * 0.9
    d = 0.35
    t = secs(d)
    buzz = osc(110 + 60 * np.sign(np.sin(2 * np.pi * 37 * t)), "saw") * env(len(t), 0.002, 9) * 0.3
    rumble = lowpass(noise(0.6), 180) * env(int(SR * 0.6), 0.01, 4) * 0.8
    return mix(crack, seq(np.zeros(int(SR * 0.01)), buzz), rumble)


def stump_thwomp():
    """Sucked down into a tree stump: a rising slurp of air, then a big hollow THWOMP dropping away under you."""
    d1 = 0.16
    slurp = lowpass(noise(d1), 2400) * np.linspace(0.0, 1.0, int(SR * d1)) ** 2 * 0.35
    slurp += osc(sweep(260, 520, d1), "triangle") * np.linspace(0.0, 1.0, int(SR * d1)) * 0.18
    d2 = 0.62
    t = secs(d2)
    boom = osc(sweep(190, 38, d2), "sine") * env(len(t), 0.004, 5.5) * 0.95
    body = osc(sweep(380, 76, d2), "triangle") * env(len(t), 0.002, 9) * 0.3
    air = lowpass(noise(d2), 600) * env(len(t), 0.003, 7) * 0.4
    tail = delay(mix(boom, body, air), 0.07, 0.3)  # (a hollow log's ring)
    return seq(slurp, tail)


# ---- the mounts' own sprint calls and ground-pound landings (MountFx) ----

def _thud(f0=120, f1=45, d=0.25, gain=0.9):
    return osc(sweep(f0, f1, d), "triangle") * env(int(SR * d), 0.002, 7) * gain


def mount_lizard_sprint():
    d = 0.22
    t = secs(d)
    trill = osc(1400 + 260 * np.sin(2 * np.pi * 28 * t), "triangle") * env(len(t), 0.01, 7) * 0.32
    return mix(trill, lowpass(noise(d), 1600) * env(len(t), 0.01, 12) * 0.25)


def mount_lizard_pound():
    smack = lowpass(noise(0.09), 2400) * env(int(SR * 0.09), 0.001, 30) * 0.8
    return mix(_thud(160, 60, 0.22, 0.7), smack)


def mount_yak_sprint():
    d = 0.32
    snort = lowpass(noise(d), sweep(300, 900, d)) * env(int(SR * d), 0.03, 6) * 0.9
    grunt = osc(sweep(95, 70, d), "saw") * env(int(SR * d), 0.02, 7) * 0.22
    return mix(snort, grunt)


def mount_yak_pound():
    d = 0.6
    t = secs(d)
    rumble = lowpass(noise(d), 180) * (0.7 + 0.3 * np.sin(2 * np.pi * 14 * t)) * env(len(t), 0.004, 3.5) * 1.1
    return mix(_thud(90, 32, 0.45, 1.0), rumble)


def mount_bat_sprint():
    d = 0.16
    t = secs(d)
    screech = osc(sweep(2600, 3600, d), "square", 0.2) * (0.6 + 0.4 * np.sin(2 * np.pi * 60 * t)) * env(len(t), 0.004, 10) * 0.2
    flap = lowpass(noise(d), 900) * env(len(t), 0.002, 20) * 0.4
    return mix(screech, flap)


def mount_bat_pound():
    whomp = osc(sweep(300, 70, 0.2), "square", 0.4) * env(int(SR * 0.2), 0.002, 10) * 0.4
    ring = delay(tone(note("E6"), 0.12, "triangle", 0.5, 14) * 0.2, 0.06, 0.5)
    return mix(_thud(140, 50, 0.2, 0.6), whomp, ring)


def mount_horse_sprint():
    d = 0.42
    t = secs(d)
    whinny = osc(sweep(700, 1100, d) + 90 * np.sin(2 * np.pi * 16 * t), "saw") * env(len(t), 0.02, 5) * 0.16
    clop = mix(*[seq(np.zeros(int(SR * k) + 1), lowpass(noise(0.03), 2000) * env(int(SR * 0.03), 0.001, 60) * 0.5)
                 for k in (0.0, 0.09, 0.18)])
    return mix(lowpass(whinny, 2600), clop)


def mount_horse_pound():
    clang = sum(tone(note(n), 0.3, "square", 0.3, 10) for n in ("A5", "D#6")) * 0.16
    return mix(_thud(150, 55, 0.25, 0.8), clang)


def mount_turtle_sprint():
    blips = arp(["C5", "E5", "G5"], 0.05, "triangle", 0.5, 18) * 0.3
    return mix(blips, lowpass(noise(0.15), 700) * env(int(SR * 0.15), 0.01, 12) * 0.3)


def mount_turtle_pound():
    d = 0.4
    t = secs(d)
    splash = (lowpass(noise(d), 3000) - lowpass(noise(d), 400)) * env(len(t), 0.003, 6) * 0.9
    return mix(_thud(120, 50, 0.25, 0.7), splash)


def mount_camel_sprint():
    d = 0.35
    t = secs(d)
    grumble = osc(110 + 25 * np.sin(2 * np.pi * 9 * t), "saw") * env(len(t), 0.03, 5) * 0.2
    return mix(lowpass(grumble, 900), lowpass(noise(d), 1200) * env(len(t), 0.02, 8) * 0.3)


def mount_camel_pound():
    d = 0.5
    sand = lowpass(noise(d), sweep(2500, 400, d)) * env(int(SR * d), 0.003, 5) * 0.8
    return mix(_thud(110, 40, 0.3, 0.8), sand)


def mount_saucer_sprint():
    d = 0.3
    t = secs(d)
    whirr = osc(sweep(300, 1200, d) + 40 * np.sin(2 * np.pi * 40 * t), "square", 0.3) * env(len(t), 0.02, 4) * 0.18
    return whirr


def mount_saucer_pound():
    zap = osc(sweep(2400, 200, 0.18), "square", 0.5) * env(int(SR * 0.18), 0.002, 9) * 0.3
    return mix(_thud(100, 36, 0.35, 0.9), zap)


def twin_split():
    """The Twin Berry: a bubbly pop, then the same little run twice, the copy a fifth higher (no noise)."""
    pop = osc(sweep(300, 1400, 0.08), "sine") * env(int(SR * 0.08), 0.002, 20) * 0.4
    a = arp(["E5", "G5", "B5", "E6"], 0.04, "square", 0.25, 7, tail=0.06) * 0.28
    b = arp(["B5", "D6", "F#6", "B6"], 0.04, "triangle", 0.5, 7, tail=0.12) * 0.4
    return mix(pop, seq(np.zeros(int(SR * 0.03)), a), seq(np.zeros(int(SR * 0.14)), b))


def fire(d, lo, hi, swell):
    """Rising fire: noise opening up from lo to hi Hz, swelling to its peak at `swell` (0..1)."""
    n = int(SR * d)
    t = np.linspace(0, 1, n)
    x = noise(d)
    x = lowpass(x, lo * (hi / lo) ** np.minimum(t / swell, 1.0)) - lowpass(x, 120.0)
    e = np.where(t < swell, (t / swell) ** 1.6, np.exp(-5.0 * (t - swell) / (1 - swell)))
    return x * e


def sync_start():
    # a stack falls into step: it catches fire (a whoomph), and a warm fifth under it
    d = 0.5
    low = osc(sweep(70, 150, d), "sine") * env(int(SR * d), 0.05, 7) * 0.6
    chord = mix(tone(note("D4"), d, "triangle", 0.5, 6, 0.03), tone(note("A4"), d, "triangle", 0.5, 6, 0.06)) * 0.22
    return mix(fire(d, 300, 3800, 0.35) * 1.3, low, chord)


def sync_up():
    # it grows: a lick of flame with a bright bell on it (played higher at each step)
    d = 0.42
    bell = mix(tone(note("D5"), d, "sine", 0.5, 7), tone(note("D6"), d, "sine", 0.5, 10) * 0.4, tone(note("A5"), d, "triangle", 0.5, 9) * 0.35)
    return mix(fire(d, 700, 5200, 0.25) * 0.7, delay(bell * 0.42, 0.07, 0.35))


def sync_full():
    # as hot as it gets: a big burst and the whole chord ringing
    d = 0.95
    boom = osc(sweep(150, 42, 0.4), "sine") * env(int(SR * 0.4), 0.003, 9) * 0.8
    notes = [note(n) for n in ("D4", "A4", "D5", "F#5", "A5", "D6")]
    chord = mix(*[seq(np.zeros(int(SR * 0.028 * i)), tone(f, d - 0.03 * i, "triangle", 0.5, 3.6, 0.004)) for i, f in enumerate(notes)]) * 0.17
    return mix(fire(d, 500, 7000, 0.12) * 1.1, boom, delay(chord, 0.11, 0.3))


def sync_stop():
    # out of step: the fire's blown out, a sigh going down
    d = 0.5
    n = int(SR * d)
    x = noise(d)
    hiss = (lowpass(x, sweep(4200, 260, d)) - lowpass(x, 90.0)) * env(n, 0.01, 7)
    fall = osc(sweep(note("A4"), note("D4") * 0.5, d), "triangle") * env(n, 0.01, 7) * 0.32
    return mix(hiss * 1.2, fall)


def sync_loop():
    # the fire while it burns, round and round: a soft roar and crackles (its end melts into its start)
    d, x_d = 2.4, 0.4
    n, xn = int(SR * d), int(SR * x_d)
    raw = rng.uniform(-1, 1, n + xn)
    t = np.arange(n + xn) / SR
    roar = (lowpass(raw, 620.0) - lowpass(raw, 110.0)) * 1.5 * (0.8 + 0.2 * np.sin(2 * np.pi * 3.1 * t) * np.sin(2 * np.pi * 1.3 * t))
    snaps = np.zeros(n + xn)
    for at in rng.uniform(0.02, d + x_d - 0.05, 34):
        i, m = int(at * SR), int(SR * rng.uniform(0.004, 0.018))
        snaps[i:i + m] += rng.uniform(-1, 1, m) * np.exp(-np.linspace(0, 6, m)) * rng.uniform(0.15, 0.55)
    y = roar + lowpass(snaps, 5200.0)
    k = np.linspace(0, 1, xn)
    y[:xn] = y[:xn] * np.sqrt(k) + y[n:n + xn] * np.sqrt(1 - k)
    return y[:n]


def _seed(a, b, ring, shape="triangle", duty=0.5, tap=0.0, fall=9.0):
    """A seed picked up: two quick notes going up, as all of them, each world's own notes and voice; `tap` (Hz): a knock first."""
    x = seq(tone(note(a), 0.045, shape, duty, 5), tone(note(b), ring, shape, duty, fall)) * 0.34
    if tap > 0:
        n = int(SR * 0.05)
        x = mix(x, osc(sweep(tap * 1.6, tap, 0.05), "sine") * env(n, 0.001, 70) * 0.6)
    return x


def seed_acorn():  # (a woody tock)
    return _seed("G5", "D6", 0.2, tap=420)


def seed_pinecone():  # (crisp, an icy ring over it)
    return mix(_seed("A5", "E6", 0.22, "sine"), seq(np.zeros(int(SR * 0.05)), tone(note("E7"), 0.2, "sine", 0.5, 14)) * 0.14)


def seed_pip():  # (a soft plop)
    n = int(SR * 0.07)
    return mix(_seed("D5", "A5", 0.22, "sine"), osc(sweep(260, 780, 0.07), "sine") * env(n, 0.002, 26) * 0.34)


def seed_ember():  # (a warm buzz and a spit of fire)
    n = int(SR * 0.12)
    return mix(_seed("E5", "B5", 0.22, "saw") * 0.55, (lowpass(noise(0.12), 5200.0) - lowpass(noise(0.12), 900.0)) * env(n, 0.004, 26) * 0.3)


def seed_cactus():  # (a twang, bent up at the end)
    t = secs(0.24)
    twang = osc(note("C6") * (1 + 0.02 * np.exp(-9 * t) * np.sin(2 * np.pi * 17 * t)), "square", 0.2) * env(len(t), 0.002, 11) * 0.2
    return seq(tone(note("F5"), 0.045, "square", 0.2, 5) * 0.2, twang)


def seed_coconut():  # (two hollow knocks)
    def knock(f):
        n = int(SR * 0.09)
        return osc(sweep(f * 1.25, f, 0.09), "sine") * env(n, 0.001, 34) * 0.62
    return mix(seq(knock(520), knock(780)), _seed("C5", "G5", 0.2) * 0.4)


def seed_date():  # (a plucked string, a grace note before it)
    return seq(tone(note("A5"), 0.03, "saw", 0.5, 6) * 0.17, tone(note("A#5"), 0.03, "saw", 0.5, 6) * 0.17, lowpass(tone(note("D6"), 0.24, "saw", 0.5, 11), 4200.0) * 0.32)


def seed_spore():  # (glassy, wobbling)
    t = secs(0.28)
    glow = osc(note("F#6") * (1 + 0.012 * np.sin(2 * np.pi * 14 * t)), "sine") * env(len(t), 0.004, 9) * 0.3
    return seq(tone(note("B5"), 0.045, "sine", 0.5, 4) * 0.3, glow)


SEED_SOUNDS = [seed_acorn, seed_pinecone, seed_pip, seed_ember, seed_cactus, seed_coconut, seed_date, seed_spore]


MOUNT_SOUNDS = [mount_lizard_sprint, mount_lizard_pound, mount_yak_sprint, mount_yak_pound, mount_bat_sprint,
                mount_bat_pound, mount_horse_sprint, mount_horse_pound, mount_turtle_sprint, mount_turtle_pound,
                mount_camel_sprint, mount_camel_pound, mount_saucer_sprint, mount_saucer_pound]


SOUNDS = [jump, double_jump, land, land_hard, skid, spin, grab, throw, bounce, ride, dismount,
          bump, item_appear, powerup, star, checkpoint, goal, clear, fall, respawn,
          ui_move, ui_confirm, ui_back, join, ready, pause, start, beep,
          stomp, kick, hurt, die, coin, medal, rescue, switch, gate, spring, cannon, thud,
          boss_hit, boss_down, roar, talk, pipe, secret, bubble, pop, lens_open, lens_tick, lens_break, bubble_swoosh, bubble_bonk, one_up, lose, game_over,
          pound, mount, flutter, cheer, crumble, bumper, boom, snort, puff, beam_out, beam_in, tp_join, tp_leave,
          wall_slide, wall_jump, fireball, hammer, jet, coins_lost, boss_sting, pound_jump, roll_boost, bonk] + MOUNT_SOUNDS + [sprint_on, alarm, zap, stump_thwomp, twin_split,
                                                                                                sync_start, sync_up, sync_full, sync_stop, sync_loop] + SEED_SOUNDS  # (new ones at the end: the noise seed keeps the rest identical)


def write(name, x):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x))
    if peak > 0.95:
        x = x * (0.95 / peak)
    x = fade_out(x.copy(), 0.004)
    pcm = (x * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for fn in SOUNDS:
        write(fn.__name__, fn())
        print(f"{fn.__name__:12s} written")
