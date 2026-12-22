"""Player characters for the levels and the world map, rendered from one 3D rig
(imported by make_art.py).

The original project's characters were lanky, solid-colored mannequins with a
black outline and a white rim, animated limb by limb. These keep that look with
32-bit-era depth: light bands, a gloss sheen, far limbs a shade darker, and dark
lines where a limb passes in front of the body.

Every frame is a pose of the same rig: joint angles are keyframed per
animation, the rig is built from tapered capsules and ray-marched as a signed
distance field from any direction. The level sprites are the side view at
double resolution; the map sprites are 16 directions seen from above, so a
player is the same figure in both. The sheets hold no colour at all, just the
light, sheen and outlines (see C_*): the player-look shader colours them live
from a look (base colour, metallic, roughness, emissive), so every colour and
every custom look shares one sheet per view.

Run alone for a preview sheet:  python tools/make_figures.py preview.png
"""
import colorsys
import json
import math
import os
import sys

import numpy as np
from PIL import Image

# a few of Session.LOOK_PRESETS' colours, for the preview
COLORS = [
    (1.0, 0.0, 0.0),    # 00 Red
    (0.05, 0.42, 0.1),  # 01 Green   - evergreen
    (0.44, 0.63, 0.97), # 02 Blue    - cornflower
    (1.0, 0.95, 0.12),  # 03 Yellow  - clean lemon
    (1.0, 0.45, 0.0),   # 04 Orange
    (0.25, 0.25, 0.25), # 05 Black
    (0.97, 0.97, 0.97), # 06 White
    (0.55, 0.1, 1.0),   # 07 Purple
    (0.0, 1.0, 0.95),   # 08 Cyan    - bright
    (1.0, 0.55, 0.78),  # 09 Pink    - vivid
    (0.45, 0.25, 0.1),  # 10 Brown
    (0.75, 1.0, 0.0),   # 11 Lime    - neon
    (0.18, 0.58, 0.52), # 12 Teal    - muted blue-green
    (0.95, 0.68, 0.1),  # 13 Gold    - deep amber, shaded like metal (GOLD_RAMP)
    (0.42, 0.04, 0.1),  # 14 Maroon  - burgundy
    (0.06, 0.06, 0.42), # 15 Navy    - dark
    (0.38, 0.48, 0.08), # 16 Olive   - dirty green
    (1.0, 0.0, 0.65),   # 17 Magenta
    (0.76, 0.78, 0.84), # 18 Silver    - chrome (METAL_RAMPS)
    (0.64, 0.36, 0.16), # 19 Bronze    - (METAL_RAMPS)
    (0.84, 0.52, 0.66), # 20 Rose Gold - purply pink (METAL_RAMPS)
]

# --- rig (pixels; feet on y = 0, facing +x, +z is the character's right side) ---
ANKLE = 2.0
SHIN = 12.5
THIGH = 13.0
HIP_H = ANKLE + SHIN + THIGH
HIP_W = 2.9
TORSO = 14.0
SH_W = 5.0
SH_DROP = 2.4
UPPER = 10.5
FORE = 9.5
NECK = 2.2
GROUPS = 5            # 0 body + head, 1 right leg, 2 left leg, 3 right arm, 4 left arm
BLEND = [2.0, 1.2, 1.2, 1.0, 1.0]

EMPTY, LINE, DEEP, SHADOW, BASE, LIGHT, HI, RIM = range(8)

# The sheets are colour-free: a player-look shader (shaders/player_look*.gdshader)
# colours them live. Per pixel: R = diffuse light (0..1), G = sheen (half-vector
# . normal, stored as 1 - (1 - h) * SPEC_K so the top end keeps its precision),
# B = 0.5 + 0.5 * normal.y (what a metal reflects: sky above, ground below),
# A = what the pixel is (the C_* classes).
C_EMPTY, C_RIM, C_LINE, C_FAR, C_BODY = 0, 85, 170, 212, 255

# The parts sheets (same layout as the material sheets) say what each body pixel
# is, for costumes (scripts/game/costumes.gd): R = part * PART_STEP (the PART_*
# ids below), G = how far along that part (0 at the joint nearer the body, 1 at
# its far end: a hand, a foot, the top of the head), B = how much it faces the
# front (0.5 + 0.5 * normal . forward), A = 255 on the figure.
PART_HEAD, PART_NECK, PART_CHEST, PART_BELLY, PART_HIPS = 1, 2, 3, 4, 5
PART_THIGH, PART_SHIN, PART_FOOT, PART_UPPER, PART_FORE, PART_HAND = 6, 7, 8, 9, 10, 11
PART_STEP = 20
# rig() capsule order -> part: hip ball, hip-belly, belly-chest, chest-neck, neck, head, then
# each leg (thigh, shin, foot) and each arm (upper, fore, hand)
PART_OF = np.array([PART_HIPS, PART_HIPS, PART_BELLY, PART_CHEST, PART_NECK, PART_HEAD]
                   + [PART_THIGH, PART_SHIN, PART_FOOT] * 2 + [PART_UPPER, PART_FORE, PART_HAND] * 2)
SPEC_K = 8.0
BANDS = (0.36, 0.58, 0.82)          # light -> DEEP / SHADOW / BASE / LIGHT (the shader uses the same)
BAND_MID = (0.2, 0.47, 0.7, 0.91)

POSE = dict(lift=0.0, x=0.0, lean=0.0, spine=0.0, head=0.0, twist=0.0, spin=0.0,
            hipR=0.0, kneeR=0.0, ankR=0.0, abdR=3.0, hipL=0.0, kneeL=0.0, ankL=0.0, abdL=3.0,
            shR=0.0, elbR=8.0, sabR=8.0, shL=0.0, elbL=8.0, sabL=8.0)


def _dir(angle, abd, side):
    """Limb direction: `angle` degrees from straight down toward the front, `abd` out to the side."""
    a, b = math.radians(angle), math.radians(abd)
    return np.array([math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), side * math.sin(b)])


def rig(pose):
    """Pose -> list of (group, a, b, r1, r2) tapered capsules, standing on y = 0."""
    d = dict(POSE)
    d.update(pose)
    lean = math.radians(d["lean"])
    lean2 = lean + math.radians(d["spine"])
    hang = lean2 + math.radians(d["head"])
    up = np.array([math.sin(lean), math.cos(lean), 0.0])
    up2 = np.array([math.sin(lean2), math.cos(lean2), 0.0])
    hd = np.array([math.sin(hang), math.cos(hang), 0.0])
    face = np.array([math.cos(hang), -math.sin(hang), 0.0])
    tw = math.radians(d["twist"])

    def lat(side, w, t):
        return np.array([-side * w * math.sin(t), 0.0, side * w * math.cos(t)])

    hip = np.array([d["x"], HIP_H, 0.0])
    belly = hip + up * (TORSO * 0.45)
    neck = belly + up2 * (TORSO * 0.55)
    chest = neck - up2 * 3.2
    ntop = neck + hd * NECK
    jaw = ntop + hd * 3.0 + face * 0.7
    crown = jaw + hd * 2.8 - face * 0.9
    prims = [(0, hip + up * 0.6, hip + up * 0.6, 3.9, 3.9), (0, hip, belly, 3.8, 3.9), (0, belly, chest, 3.9, 4.7),
             (0, chest, neck, 4.7, 2.4), (0, neck - up2 * 0.5, ntop, 1.6, 1.6), (0, jaw, crown, 4.0, 4.8)]
    for side, s, g in ((1, "R", 1), (-1, "L", 2)):
        hj = hip + lat(side, HIP_W, -tw * 0.5) - np.array([0.0, 0.6, 0.0])
        h, k, ab = d["hip" + s], d["knee" + s], d["abd" + s]
        knee = hj + _dir(h, ab, side) * THIGH
        ankle = knee + _dir(h - k, ab, side) * SHIN
        fd = _dir(h - k + 90.0 - d["ank" + s], 0.0, side)
        prims += [(g, hj, knee, 2.8, 2.2), (g, knee, ankle, 2.2, 1.6), (g, ankle - fd * 0.8, ankle + fd * 4.0, 1.7, 1.35)]
    for side, s, g in ((1, "R", 3), (-1, "L", 4)):
        sh = neck - up2 * SH_DROP + lat(side, SH_W, tw)
        a, e, ab = d["sh" + s], d["elb" + s], d["sab" + s]
        elbow = sh + _dir(a, ab, side) * UPPER
        fd = _dir(a + e, ab, side)
        hand = elbow + fd * FORE
        prims += [(g, sh, elbow, 1.9, 1.6), (g, elbow, hand, 1.6, 1.35), (g, hand + fd * 0.9, hand + fd * 0.9, 1.75, 1.75)]

    if d["spin"]:
        piv = hip + up * 5.0
        th = -math.radians(d["spin"])
        c, sn = math.cos(th), math.sin(th)

        def rot(p):
            q = p - piv
            return piv + np.array([q[0] * c - q[1] * sn, q[0] * sn + q[1] * c, q[2]])
        prims = [(g, rot(a), rot(b), r1, r2) for g, a, b, r1, r2 in prims]
    low = min(min(a[1] - r1, b[1] - r2) for _, a, b, r1, r2 in prims)
    shift = np.array([0.0, d["lift"] - low, 0.0])
    return [(g, a + shift, b + shift, r1, r2) for g, a, b, r1, r2 in prims]


# --- rendering -------------------------------------------------------------

def _round_cone(px, py, pz, a, b, r1, r2):
    """Exact distance to a capsule whose radius tapers from r1 at a to r2 at b (after Inigo Quilez)."""
    bax, bay, baz = b - a
    l2 = bax * bax + bay * bay + baz * baz
    pax, pay, paz = px - a[0], py - a[1], pz - a[2]
    if l2 < 1e-6:
        return np.sqrt(pax * pax + pay * pay + paz * paz) - r1
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    y = pax * bax + pay * bay + paz * baz
    z = y - l2
    qx, qy, qz = pax * l2 - bax * y, pay * l2 - bay * y, paz * l2 - baz * y
    x2 = qx * qx + qy * qy + qz * qz
    y2 = y * y * l2
    z2 = z * z * l2
    k = math.copysign(1.0, rr) * rr * rr * x2 if rr != 0 else np.zeros_like(x2)
    out = (np.sqrt(np.maximum(x2 * a2 * il2, 0.0)) + y * rr) * il2 - r1
    out = np.where(np.sign(y) * a2 * y2 < k, np.sqrt(x2 + y2) * il2 - r1, out)
    out = np.where(np.sign(z) * a2 * z2 > k, np.sqrt(x2 + z2) * il2 - r2, out)
    return out


def _field(prims, px, py, pz):
    """Distance to the figure and which group is nearest."""
    gd = np.full((GROUPS, px.size), np.inf)
    for g, a, b, r1, r2 in prims:
        d = _round_cone(px, py, pz, a, b, r1, r2)
        cur = gd[g]
        k = BLEND[g]
        h = np.clip(k - np.abs(cur - d), 0.0, None) / k
        h = np.where(np.isfinite(cur), h, 0.0)
        gd[g] = np.minimum(cur, d) - h * h * k * 0.25
    return gd.min(0), gd.argmin(0)


def render(pose, yaw, pitch, w, h, ox, oy, scale=1, parts=False):
    """Pose seen from `yaw` (0 = side view facing right, 90 = facing the camera) and
    `pitch` degrees above -> material map (h, w, 4) uint8 (see C_*), `scale`
    pixels per rig unit (outlines and the rim stay one rig unit wide). With
    `parts`: (material map, parts map) (see PART_*)."""
    ya, pa = math.radians(yaw), math.radians(pitch)
    cy, sy, cp, sp = math.cos(ya), math.sin(ya), math.cos(pa), math.sin(pa)

    def view(p):
        x1 = p[0] * cy - p[2] * sy
        z1 = p[0] * sy + p[2] * cy
        return np.array([x1, p[1] * cp - z1 * sp, p[1] * sp + z1 * cp])
    prims = [(g, view(a), view(b), r1, r2) for g, a, b, r1, r2 in rig(pose)]

    gx, gy = np.meshgrid((np.arange(w) + 0.5 - ox) / scale, (oy - (np.arange(h) + 0.5)) / scale)
    gx, gy = gx.ravel(), gy.ravel()
    near = np.zeros(gx.size, bool)
    for _, a, b, r1, r2 in prims:   # pixels close to some capsule's outline
        ab = b[:2] - a[:2]
        l2 = float(ab @ ab)
        t = np.clip(((gx - a[0]) * ab[0] + (gy - a[1]) * ab[1]) / l2, 0, 1) if l2 > 1e-6 else 0.0
        near |= np.hypot(gx - a[0] - ab[0] * t, gy - a[1] - ab[1] * t) <= max(r1, r2) + 1.0
    idx = np.nonzero(near)[0]
    z_top = max(max(a[2], b[2]) + max(r1, r2) for _, a, b, r1, r2 in prims) + 1.0
    z_low = min(min(a[2], b[2]) - max(r1, r2) for _, a, b, r1, r2 in prims) - 1.0
    z = np.full(idx.size, z_top)
    hit = np.zeros(idx.size, bool)
    alive = np.arange(idx.size)
    for _ in range(120):
        if alive.size == 0:
            break
        d, _g = _field(prims, gx[idx[alive]], gy[idx[alive]], z[alive])
        done = d < 0.03
        hit[alive[done]] = True
        z[alive] -= np.maximum(d, 0.01)
        alive = alive[~done & (z[alive] > z_low)]
    idx, z = idx[hit], z[hit]
    hx, hy = gx[idx], gy[idx]
    _, grp = _field(prims, hx, hy, z)
    e = 0.3
    n = np.stack([_field(prims, hx + e, hy, z)[0] - _field(prims, hx - e, hy, z)[0],
                  _field(prims, hx, hy + e, z)[0] - _field(prims, hx, hy - e, z)[0],
                  _field(prims, hx, hy, z + e)[0] - _field(prims, hx, hy, z - e)[0]])
    n /= np.maximum(np.linalg.norm(n, axis=0), 1e-6)

    light = np.array([-0.62, 0.68, 0.42])
    light /= np.linalg.norm(light)
    half = light + np.array([0.0, 0.0, 1.0])
    half /= np.linalg.norm(half)
    lam = 0.5 + 0.5 * (light @ n)
    hn = np.clip(half @ n, 0.0, 1.0)
    # limbs on the far side of the body are a shade darker (the shader does that)
    gdepth = np.zeros(GROUPS)
    for g in range(GROUPS):
        zs = [(a[2] + b[2]) * 0.5 for gg, a, b, _, _ in prims if gg == g]
        gdepth[g] = np.mean(zs)
    far = gdepth < gdepth[0] - 1.8

    L = np.zeros(h * w)
    D = np.full(h * w, -np.inf)
    G = np.full(h * w, -1)
    L[idx], D[idx], G[idx] = lam, z, grp
    L, D, G = L.reshape(h, w), D.reshape(h, w), G.reshape(h, w)
    inside = G >= 0
    # single stray pixels of one light band inside another take their neighbours' band
    T = np.where(inside, DEEP + np.digitize(L, BANDS), EMPTY).astype(np.uint8)
    was = T.copy()
    _clean(T)
    moved = T != was
    L[moved] = np.array(BAND_MID)[T[moved] - DEEP]

    out = np.zeros((h, w, 4), np.uint8)
    flat = out.reshape(-1, 4)
    flat[idx, 1] = np.round(np.clip(1.0 - (1.0 - hn) * SPEC_K, 0.0, 1.0) * 255)
    flat[idx, 2] = np.round((0.5 + 0.5 * n[1]) * 255)
    out[..., 0] = np.round(np.clip(L, 0.0, 1.0) * 255) * inside
    out[..., 3] = np.where(inside, np.where(far[np.maximum(G, 0)], C_FAR, C_BODY), C_EMPTY)
    # a dark line on the far side where one part passes in front of another
    line = np.zeros_like(inside)
    for s in range(1, scale + 1):
        for dy, dx in ((0, s), (0, -s), (s, 0), (-s, 0)):
            Dn = np.roll(D, (dy, dx), (0, 1))
            Gn = np.roll(G, (dy, dx), (0, 1))
            line |= inside & (Gn >= 0) & (Gn != G) & (Dn > D + 2.0)
    filled = inside.copy()
    for _ in range(scale):
        filled = _grow(filled)
    out[line | (filled & ~inside)] = (0, 0, 0, C_LINE)
    rim = filled.copy()
    for _ in range(scale):
        rim = _grow(rim)
    out[rim & ~filled] = (0, 0, 0, C_RIM)
    if not parts:
        return out
    # which capsule each hit is nearest (unblended), how far along it, and how frontal
    A = np.array([a for _g, a, _b, _r1, _r2 in prims])
    B = np.array([b for _g, _a, b, _r1, _r2 in prims])
    dist = np.stack([_round_cone(hx, hy, z, a, b, r1, r2) for _g, a, b, r1, r2 in prims])
    pi = dist.argmin(0)
    ab = B[pi] - A[pi]
    pa = np.stack([hx, hy, z], 1) - A[pi]
    l2 = (ab * ab).sum(1)
    t = np.where(l2 > 1e-6, np.clip((pa * ab).sum(1) / np.maximum(l2, 1e-6), 0.0, 1.0), 0.5)
    fwd = view(np.array([1.0, 0.0, 0.0]))
    fwd /= max(np.linalg.norm(fwd), 1e-6)
    front = 0.5 + 0.5 * (fwd @ n)
    pm = np.zeros((h * w, 4), np.uint8)
    pm[idx, 0] = PART_OF[pi] * PART_STEP
    pm[idx, 1] = np.round(t * 255)
    pm[idx, 2] = np.round(np.clip(front, 0.0, 1.0) * 255)
    pm[idx, 3] = 255
    return out, pm.reshape(h, w, 4)


def _grow(m):
    o = m.copy()
    o[1:] |= m[:-1]
    o[:-1] |= m[1:]
    o[:, 1:] |= m[:, :-1]
    o[:, :-1] |= m[:, 1:]
    return o


def _clean(T):
    """Single stray pixels of one shade inside another become their neighbors' shade."""
    P = np.pad(T, 1)
    nb = np.stack([P[:-2, 1:-1], P[2:, 1:-1], P[1:-1, :-2], P[1:-1, 2:]])
    same = (nb == nb[0]).all(0) & (nb[0] > 0)
    stray = (T > 0) & same & (T != nb[0])
    T[stray] = nb[0][stray]


# --- palette ---------------------------------------------------------------

def _toward(h, target, amount):
    return (h + (((target - h + 0.5) % 1.0) - 0.5) * amount) % 1.0


def _hsv(h, s, v):
    r, g, b = colorsys.hsv_to_rgb(h, min(max(s, 0.0), 1.0), min(max(v, 0.0), 1.0))
    return (round(r * 255), round(g * 255), round(b * 255), 255)


def ramp(color):
    """Tone index -> RGBA: shadows lean toward violet, lights toward warm yellow
    (what the player-look shader does for a non-metal; used by the preview)."""
    h, s, v = colorsys.rgb_to_hsv(*color)
    grey = s < 0.15
    if grey and v > 0.9:
        v = 0.86   # leave the white character room for highlights
    hs = 0.68 if grey else h
    return np.array([
        (0, 0, 0, 0),
        _hsv(_toward(hs, 0.72, 0.2), (0.25 if grey else min(1.0, s * 0.9 + 0.2)), max(0.06, v * 0.14)),
        _hsv(_toward(hs, 0.72, 0.13), (0.14 if grey else min(1.0, s * 1.1)), v * 0.46),
        _hsv(_toward(hs, 0.72, 0.07), (0.09 if grey else min(1.0, s * 1.05)), v * 0.70),
        _hsv(h, s, v),
        _hsv(_toward(h, 0.15, 0.08), s * 0.82, min(1.0, v * 1.15 + 0.06)),
        _hsv(_toward(h, 0.15, 0.14), s * 0.45, min(1.0, v * 1.25 + 0.2)),
        (255, 255, 255, 255),
    ], np.uint8)


# --- animation -------------------------------------------------------------

def _cyc(i, n, off=0.0):
    return 2.0 * math.pi * i / n + off


def idle(i, n=8):
    ph = _cyc(i, n)
    s = math.sin(ph)
    return dict(lean=1.0, spine=1.5 * s, head=-2.0 * s, hipR=5, hipL=-4, kneeR=4 + 3 * (1 - math.cos(ph)), kneeL=4 + 3 * (1 - math.cos(ph)),
                shR=3 + 4 * s, shL=-3 + 4 * math.sin(ph + 0.7), elbR=10 + 5 * s, elbL=10 + 5 * math.sin(ph + 0.7),
                sabR=9 + 2 * s, sabL=9 + 2 * s)


def walk(i, n=12):
    ph = _cyc(i, n)
    p = dict(lean=4.0, head=-3.0, twist=7.0 * math.sin(ph))
    for s, off in (("R", 0.0), ("L", math.pi)):
        q = ph + off
        p["hip" + s] = 24.0 * math.sin(q)
        p["knee" + s] = 5.0 + 50.0 * max(0.0, math.cos(q + 0.35)) ** 1.5
        p["ank" + s] = 18.0 * max(0.0, -math.sin(q - 0.5)) ** 2 - 8.0 * max(0.0, math.cos(q))
        arm = -22.0 * math.sin(q)
        p["sh" + s] = arm
        p["elb" + s] = 12.0 + 22.0 * max(0.0, arm / 22.0)
    return p


def run(i, n=12):
    ph = _cyc(i, n)
    p = dict(lean=15.0, head=-12.0, twist=10.0 * math.sin(ph), lift=4.0 * max(0.0, -math.cos(2 * ph)))
    for s, off in (("R", 0.0), ("L", math.pi)):
        q = ph + off
        p["hip" + s] = 8.0 + 42.0 * math.sin(q)
        p["knee" + s] = 18.0 + 88.0 * max(0.0, math.cos(q + 0.45)) ** 1.2
        p["ank" + s] = 25.0 * max(0.0, -math.sin(q - 0.6)) - 10.0 * max(0.0, math.cos(q))
        arm = -48.0 * math.sin(q) + 10.0
        p["sh" + s] = arm
        p["elb" + s] = 80.0 + 12.0 * math.sin(q)
        p["sab" + s] = 6.0
    return p


def skid(i, n=4):
    t = min(1.0, (i + 1) / 2.0)
    wob = (i % 2) * 6.0
    return dict(lean=-18.0 * t, head=8.0 * t, hipR=40.0 * t, kneeR=2.0, ankR=-20.0 * t, hipL=-6.0 * t, kneeL=10 + 45.0 * t,
                shR=40.0 + 40.0 * t + wob, elbR=30.0, shL=-20.0 - 30.0 * t - wob, elbL=40.0, sabR=20, sabL=25)


def jump(i, n=6):
    keys = [
        dict(lean=6, head=-6, hipR=-4, kneeR=6, ankR=30, hipL=-16, kneeL=22, ankL=35, shR=150, elbR=20, shL=120, elbL=25, sabR=14, sabL=14),
        dict(lean=4, head=-6, hipR=40, kneeR=60, ankR=10, hipL=-10, kneeL=35, ankL=30, shR=165, elbR=15, shL=140, elbL=20, sabR=16, sabL=16),
        dict(lean=3, head=-4, hipR=60, kneeR=90, ankR=5, hipL=10, kneeL=70, ankL=20, shR=150, elbR=30, shL=125, elbL=30, sabR=18, sabL=18),
        dict(lean=2, head=-2, hipR=70, kneeR=100, ankR=0, hipL=30, kneeL=90, ankL=15, shR=135, elbR=40, shL=110, elbL=40, sabR=20, sabL=20),
        dict(lean=2, head=-2, hipR=72, kneeR=104, ankR=0, hipL=36, kneeL=96, ankL=12, shR=128, elbR=46, shL=104, elbL=44, sabR=22, sabL=22),
        dict(lean=1, head=0, hipR=68, kneeR=100, ankR=0, hipL=34, kneeL=92, ankL=12, shR=124, elbR=48, shL=100, elbL=46, sabR=24, sabL=24),
    ]
    return keys[i]


TUCK = dict(lean=30, head=25, hipR=100, kneeR=135, hipL=95, kneeL=130, shR=55, elbR=70, shL=50, elbL=70, sabR=12, sabL=12)


def double_jump(i, n=10):
    if i < 8:
        return dict(TUCK, spin=45.0 * (i + 1))
    return [dict(jump(2), spin=0), dict(jump(4), spin=0)][i - 8]


def triple_jump(i, n=12):
    if i < 8:
        t = i / 7.0
        return dict(TUCK, lean=38.0, head=18.0, hipR=78.0 - 16.0 * t, kneeR=145.0,
                    hipL=112.0 + 14.0 * t, kneeL=118.0, shR=72.0, shL=42.0,
                    spin=45.0 * (i + 1))
    return [dict(jump(1), spin=0), dict(jump(2), spin=0),
            dict(jump(3), spin=0), dict(jump(4), spin=0)][i - 8]


def fall(i, n=6):
    ph = _cyc(i, n)
    s, c = math.sin(ph), math.cos(ph)
    # windmilling: one arm up in front, the other up behind, legs pedaling
    return dict(lean=-4, head=-10, hipR=18 + 12 * s, kneeR=40 + 16 * s, ankR=15, hipL=-4 - 12 * s, kneeL=26 - 12 * s, ankL=20,
                shR=130 + 28 * s, elbR=25 + 12 * c, sabR=30, shL=225 + 20 * s, elbL=20 - 10 * c, sabL=30)


def _squat(t, arms=None):
    """t = 0 standing .. 1 deep squat."""
    p = dict(lean=35.0 * t, head=-18.0 * t, hipR=4 + 92.0 * t, kneeR=6 + 128.0 * t, ankR=-10.0 * t, hipL=-2 + 88.0 * t,
             kneeL=6 + 124.0 * t, ankL=-10.0 * t, shR=10 + 40.0 * t, elbR=12 + 40.0 * t, shL=-4 + 36.0 * t, elbL=12 + 40.0 * t)
    if arms:
        p.update(arms)
    return p


def land(i, n=4):
    return _squat([0.6, 0.45, 0.25, 0.08][i])


def land_hard(i, n=7):
    t = [0.95, 1.0, 1.0, 0.8, 0.55, 0.3, 0.1][i]
    hands = dict(shR=35, elbR=0, sabR=24, shL=30, elbL=0, sabL=24) if i < 4 else None
    return _squat(t, hands)


def crouch(i, n=3):
    return _squat([0.4, 0.75, 0.9][i])


def crawl(i, n=8):
    ph = _cyc(i, n)
    p = dict(lean=74.0, head=-62.0, twist=4.0 * math.sin(ph))
    for s, off in (("R", 0.0), ("L", math.pi)):
        q = ph + off
        p["hip" + s] = 12.0 + 14.0 * math.sin(q)
        p["knee" + s] = p["hip" + s] + 88.0 + 10.0 * max(0.0, math.cos(q))
        p["ank" + s] = -30.0
        arm = 48.0 - 16.0 * math.sin(q)
        p["sh" + s] = arm
        p["elb" + s] = 8.0 + 18.0 * max(0.0, math.cos(q))
        p["sab" + s] = 6.0
    return p


def roll(i, n=8):
    return dict(TUCK, spin=45.0 * i)


def stunned(i, n=8):
    """Bonked: sat down hard, legs out in front, propped on the hands, the head
    lolling round in a slow dizzy circle."""
    ph = _cyc(i, n)
    s, c = math.sin(ph), math.cos(ph)
    return dict(lean=-16.0 + 3.0 * s, spine=5.0 * s, head=12.0 * s, twist=7.0 * c,
                hipR=84.0, kneeR=14.0 + 4.0 * c, ankR=12.0, abdR=12.0, hipL=78.0, kneeL=28.0 - 4.0 * c, ankL=8.0, abdL=12.0,
                shR=-40.0 + 5.0 * s, elbR=10.0, sabR=24.0, shL=-34.0 - 5.0 * s, elbL=12.0, sabL=24.0)


def recover(i, n=4):
    return _squat([0.8, 0.55, 0.3, 0.1][i])


def pickup(i, n=6):
    poses = [
        _squat(0.35, dict(shR=38, elbR=55, shL=26, elbL=48)),
        _squat(0.55, dict(shR=55, elbR=38, shL=42, elbL=35)),
        dict(lean=8, head=-8, hipR=8, kneeR=12, hipL=-8, kneeL=12, shR=118, elbR=12,
             shL=102, elbL=12, sabR=16, sabL=16),
        dict(lean=2, head=-5, hipR=2, kneeR=8, hipL=-2, kneeL=8, shR=145, elbR=8,
             shL=125, elbL=8, sabR=18, sabL=18),
        dict(lean=0, head=0, hipR=0, kneeR=4, hipL=0, kneeL=4, shR=152, elbR=12,
             shL=132, elbL=12, sabR=18, sabL=18),
        dict(lean=0, head=0, hipR=0, kneeR=4, hipL=0, kneeL=4, shR=150, elbR=14,
             shL=130, elbL=14, sabR=18, sabL=18),
    ]
    return poses[i]


def carry(i, n=6):
    sway = math.sin(_cyc(i, n))
    return dict(lean=2.0 + 1.5 * sway, head=-8.0, hipR=2.0, kneeR=5.0, hipL=-2.0, kneeL=5.0,
                shR=145.0 + 4.0 * sway, elbR=22.0, shL=128.0 - 4.0 * sway, elbL=22.0,
                sabR=18.0, sabL=18.0)


def carry_walk(i, n=12):
    """Walking with something held up overhead (the levels): the walk's legs, the carry's arms."""
    p = dict(walk(i, n))
    sway = math.sin(_cyc(i, n))
    p.update(head=-8.0, shR=145.0 + 4.0 * sway, elbR=22.0, shL=128.0 - 4.0 * sway, elbL=22.0, sabR=18.0, sabL=18.0)
    return p


def _carry_arms(p, i, n):
    sway = math.sin(_cyc(i, n))
    p.update(head=-8.0, shR=145.0 + 4.0 * sway, elbR=22.0, shL=128.0 - 4.0 * sway, elbL=22.0, sabR=18.0, sabL=18.0)
    return p


def carry_jump(i, n=6):
    """Jumping with something held up overhead (the levels): the jump's legs, the carry's arms."""
    return _carry_arms(dict(jump(i, n)), 0, 6)


def carry_fall(i, n=6):
    """Falling with something held up overhead: the fall's pedalling legs, the carry's arms."""
    return _carry_arms(dict(fall(i, n)), i, n)


def ride(i, n=6):
    sway = math.sin(_cyc(i, n))
    return dict(lean=18.0 + 2.0 * sway, head=-12.0, hipR=58.0, kneeR=72.0, ankR=8.0,
                hipL=45.0, kneeL=82.0, ankL=10.0, shR=142.0 + 5.0 * sway, elbR=26.0,
                shL=218.0 - 5.0 * sway, elbL=24.0, sabR=16.0, sabL=16.0)


def throw_pose(i, n=8):
    poses = [
        dict(lean=4, head=-4, hipR=12, kneeR=10, hipL=-12, kneeL=8, shR=65, elbR=38, shL=38, elbL=30),
        dict(lean=12, head=-8, hipR=22, kneeR=16, hipL=-20, kneeL=12, shR=45, elbR=45, shL=22, elbL=35),
        dict(lean=20, head=-12, hipR=28, kneeR=22, hipL=-26, kneeL=14, shR=12, elbR=28, shL=-8, elbL=24),
        dict(lean=12, head=-8, hipR=10, kneeR=12, hipL=-12, kneeL=8, shR=-28, elbR=8, shL=-18, elbL=12),
        dict(lean=0, head=0, hipR=-6, kneeR=8, hipL=8, kneeL=8, shR=-5, elbR=12, shL=5, elbL=14),
        dict(lean=-4, head=2, hipR=-8, kneeR=8, hipL=8, kneeL=8, shR=18, elbR=22, shL=14, elbL=20),
        dict(lean=-2, head=1, hipR=-4, kneeR=6, hipL=4, kneeL=6, shR=35, elbR=30, shL=28, elbL=28),
        dict(lean=0, head=0, hipR=0, kneeR=4, hipL=0, kneeL=4, shR=28, elbR=32, shL=22, elbL=30),
    ]
    return poses[i]


def slide(i, n=4):
    t = (i + 1) / n
    return dict(lean=-22.0, head=14.0, hipR=55.0, kneeR=18.0, ankR=-18.0, hipL=-20.0, kneeL=74.0,
                ankL=22.0, shR=34.0 + 8.0 * t, elbR=65.0, shL=-12.0, elbL=48.0, sabR=18.0, sabL=18.0)


def spin(i, n=8):
    return dict(POSE, lean=4.0, spin=45.0 * i, shR=150.0, shL=120.0, elbR=20.0, elbL=20.0)


def pound_windup(i, n=4):
    return dict(_squat(0.35 + 0.15 * i), shR=135.0, elbR=12.0, shL=125.0, elbL=12.0, head=-8.0)


def pound_drop(i, n=4):
    t = i / (n - 1)
    return dict(TUCK, lean=15.0 + 12.0 * t, spin=180.0 + 20.0 * t, shR=42.0, shL=40.0)


def wall_slide(i, n=4):
    """Sliding down a wall that's behind you (Mario style): one hand up on it, one
    foot dragging on it, the other arm and leg out front; a judder as it scrapes."""
    j = (0.0, 1.0, 0.3, -0.7)[i % 4]
    return dict(lean=-14.0 + 1.5 * j, spine=-2.0, head=-2.0 - 2.0 * j, twist=6.0,
                shR=-150.0 + 3.0 * j, elbR=55.0, sabR=14.0,          # the hand flat on the wall, above the shoulder
                shL=45.0 - 4.0 * j, elbL=45.0, sabL=24.0,            # the other arm out for balance
                hipR=-18.0, kneeR=50.0 + 3.0 * j, ankR=-10.0,         # the foot dragging on the wall
                hipL=22.0 + 2.0 * j, kneeL=40.0, ankL=10.0)


def _crawl_arm(q):
    """A front-crawl arm through its stroke at phase q: reach ahead, pull down under the body, push back,
    then swing back over the top to the front. Returns (shoulder angle, elbow bend)."""
    q = q % (2.0 * math.pi)
    if q < math.pi:   # the pull: ahead -> down -> back along the body
        t = q / math.pi
        return 95.0 - 165.0 * t, 20.0 + 40.0 * math.sin(t * math.pi)
    t = (q - math.pi) / math.pi   # the recovery: back -> up over the shoulder -> ahead, elbow high
    return -70.0 - 195.0 * t, 25.0 + 70.0 * math.sin(t * math.pi)


def swim(i, n=10):
    """Swimming underwater: lying flat, breaststroke - both arms reach, sweep out and pull back to the
    chest, then shoot forward again - with a frog kick."""
    ph = _cyc(i, n)
    t = (1.0 - math.cos(ph)) * 0.5          # 0 reached out .. 1 pulled in
    kick = (1.0 - math.cos(ph + 1.2)) * 0.5   # the legs a little behind the arms
    p = dict(lean=84.0, spine=-3.0, head=-38.0 - 6.0 * t, lift=2.0 * math.sin(ph))
    for s in ("R", "L"):
        p["sh" + s] = 98.0 - 70.0 * t
        p["elb" + s] = 6.0 + 104.0 * t
        p["sab" + s] = 10.0 + 55.0 * math.sin(t * math.pi)
        p["hip" + s] = -80.0 + 18.0 * kick
        p["knee" + s] = 6.0 + 96.0 * kick
        p["abd" + s] = 6.0 + 24.0 * kick
        p["ank" + s] = 40.0
    return p


def swim_surface(i, n=10):
    """Swimming along the surface: front crawl, the body slanted and the head up out of the water,
    the arms turning over in turn, a flutter kick."""
    ph = _cyc(i, n)
    p = dict(lean=68.0, spine=-6.0, head=-62.0, twist=12.0 * math.sin(ph))
    for s, off in (("R", 0.0), ("L", math.pi)):
        a, e = _crawl_arm(ph + off)
        p["sh" + s] = a
        p["elb" + s] = e
        p["sab" + s] = 14.0
        q = 2.0 * ph + off   # (two kicks a stroke)
        p["hip" + s] = -62.0 + 16.0 * math.sin(q)
        p["knee" + s] = 10.0 + 18.0 * max(0.0, math.sin(q + 0.6))
        p["ank" + s] = 45.0
    return p


def tread(i, n=8):
    """Treading water at the surface: upright, the arms sculling out at the sides, the legs cycling."""
    ph = _cyc(i, n)
    s, c = math.sin(ph), math.cos(ph)
    return dict(lean=6.0, head=-4.0, lift=1.5 * s,
                shR=70.0 + 14.0 * s, elbR=34.0 + 10.0 * c, sabR=46.0,
                shL=70.0 - 14.0 * s, elbL=34.0 - 10.0 * c, sabL=46.0,
                hipR=24.0 + 20.0 * s, kneeR=44.0 + 26.0 * c, ankR=20.0,
                hipL=24.0 - 20.0 * s, kneeL=44.0 - 26.0 * c, ankL=20.0)


# --- dances (the lobby cards, the emote wheel, a find held up: facing you, in the level sheet too) ---

def _bounce(ph, depth=16.0):
    k = depth * (0.5 - 0.5 * math.cos(2.0 * ph))
    return dict(hipR=4.0 + k * 0.55, kneeR=k + 4.0, ankR=k * 0.35, hipL=4.0 + k * 0.55, kneeL=k + 4.0, ankL=k * 0.35, lean=2.0 + k * 0.12)


def dance_cheer(i, n=12):
    """Both arms up in a V, pumping in turn, bouncing on the knees."""
    ph = _cyc(i, n)
    s = math.sin(ph)
    return dict(_bounce(ph), head=-4.0 * s, twist=6.0 * s,
                shR=10.0, sabR=142.0 + 18.0 * s, elbR=14.0 + 14.0 * max(0.0, s),
                shL=10.0, sabL=142.0 - 18.0 * s, elbL=14.0 + 14.0 * max(0.0, -s))


def dance_disco(i, n=12):
    """One hand on the hip, the other pointing up to the sky and down across, the hips twisting."""
    ph = _cyc(i, n)
    up = 0.5 + 0.5 * math.cos(ph)  # (1: pointing up, 0: down across the body)
    return dict(_bounce(ph * 2.0, 10.0), twist=14.0 * math.sin(ph), head=-6.0 * up,
                shR=8.0 + 28.0 * (1.0 - up), sabR=18.0 + 128.0 * up, elbR=6.0,
                shL=-24.0, sabL=38.0, elbL=104.0)


def dance_shuffle(i, n=12):
    """Stepping in place with the elbows bent, the arms pumping like a runner's, a twist each step."""
    ph = _cyc(i, n)
    s = math.sin(ph)
    p = dict(twist=12.0 * s, head=-3.0, lean=3.0)
    for side, off in (("R", 0.0), ("L", math.pi)):
        q = max(0.0, math.sin(ph + off))
        p["hip" + side] = 6.0 + 34.0 * q
        p["knee" + side] = 6.0 + 62.0 * q
        p["ank" + side] = 10.0 * q
        p["sh" + side] = 62.0 - 34.0 * math.sin(ph + off)
        p["elb" + side] = 78.0
        p["sab" + side] = 22.0
    return p


def dance_jacks(i, n=12):
    """Star jumps: arms and legs out and in, a little hop each time."""
    ph = _cyc(i, n)
    t = 0.5 - 0.5 * math.cos(ph)
    return dict(lift=5.0 * abs(math.sin(ph)), head=-2.0, lean=1.0,
                sabR=10.0 + 150.0 * t, sabL=10.0 + 150.0 * t, shR=4.0, shL=4.0, elbR=10.0, elbL=10.0,
                abdR=3.0 + 17.0 * t, abdL=3.0 + 17.0 * t, kneeR=6.0 + 10.0 * (1.0 - t), kneeL=6.0 + 10.0 * (1.0 - t),
                hipR=4.0, hipL=4.0)


def climb(i, n=8):
    """Up a ladder (facing it, +x): hands reaching up in turn, knees stepping up in turn."""
    ph = _cyc(i, n)
    s_ = math.sin(ph)
    p = dict(lean=-2.0, head=-10.0)
    for side, sg in (("R", 1.0), ("L", -1.0)):
        k = 0.5 + 0.5 * sg * s_  # (1: this hand up high, this knee up)
        p["sh" + side] = 118.0 + 42.0 * k
        p["elb" + side] = 60.0 - 30.0 * k
        p["sab" + side] = 14.0
        p["hip" + side] = 18.0 + 52.0 * (1.0 - k)
        p["knee" + side] = 30.0 + 70.0 * (1.0 - k)
        p["ank" + side] = 10.0
    return p


# (rig.json's own, on top of the map's: the map sheet has no room for them - a 2D figure there dances with the level
# sheet's frames, MapPlayer._show_dance)
RIG_ONLY = {
    "dance_cheer": (dance_cheer, 12, 9, True), "dance_disco": (dance_disco, 12, 6, True),
    "dance_shuffle": (dance_shuffle, 12, 10, True), "dance_jacks": (dance_jacks, 12, 8, True),
    "climb": (climb, 8, 8, True),
}


# name: (pose function, frame count, fps, loop)
ANIMS = {
    "idle": (idle, 8, 7, True), "walk": (walk, 12, 16, True), "run": (run, 12, 22, True), "skid": (skid, 4, 14, False),
    "jump": (jump, 6, 14, False), "double_jump": (double_jump, 10, 26, False), "fall": (fall, 6, 10, True),
    "land": (land, 4, 18, False), "land_hard": (land_hard, 7, 14, False), "crouch": (crouch, 3, 18, False),
    "crawl": (crawl, 8, 12, True), "roll": (roll, 8, 18, True), "recover": (recover, 4, 12, False),
    "wall_slide": (wall_slide, 4, 12, True), "stunned": (stunned, 8, 8, True),
    "swim": (swim, 10, 11, True), "swim_surface": (swim_surface, 10, 12, True), "tread": (tread, 8, 8, True),
    "pickup": (pickup, 6, 18, False), "carry": (carry, 6, 8, True), "carry_walk": (carry_walk, 12, 16, True),
    "throw": (throw_pose, 8, 22, False), "carry_jump": (carry_jump, 6, 14, False), "carry_fall": (carry_fall, 6, 10, True),
    # (last, so the rest keep their places in the sheet)
    "dance_cheer": (dance_cheer, 12, 9, True), "dance_disco": (dance_disco, 12, 6, True),
    "dance_shuffle": (dance_shuffle, 12, 10, True), "dance_jacks": (dance_jacks, 12, 8, True),
}


def yaw_2d(name):
    """The way a level animation is seen: from the side, but a dance from the front."""
    return 90.0 if name.startswith("dance_") else 0.0


# (the map's own frame counts: every direction's frames fit 3 rows of MAX_TEX // MW, so a few loops are
# shorter here than in the levels; the fps are cut to match so they take as long)
MAP_ANIMS = {
    "idle": (idle, 6, 6, True), "walk": (walk, 10, 14, True), "run": (run, 10, 19, True), "skid": (skid, 4, 14, False),
    "jump": (jump, 6, 14, False), "double_jump": (double_jump, 10, 26, False),
    "triple_jump": (triple_jump, 12, 26, False), "fall": (fall, 6, 10, True),
    "land": (land, 4, 18, False), "land_hard": (land_hard, 7, 14, False), "crouch": (crouch, 3, 18, False),
    "crawl": (crawl, 6, 9, True), "slide": (slide, 4, 14, True), "roll": (roll, 6, 14, True),
    "recover": (recover, 4, 12, False), "pickup": (pickup, 6, 18, False),
    "carry": (carry, 6, 8, True), "ride": (ride, 6, 8, True),
    "throw": (throw_pose, 8, 22, False), "spin": (spin, 8, 18, True),
    "pound_windup": (pound_windup, 4, 16, False), "pound_drop": (pound_drop, 4, 20, True),
    "wall_slide": (wall_slide, 4, 12, True), "stunned": (stunned, 6, 6, True),
    "swim": (swim, 6, 7, True), "swim_surface": (swim_surface, 6, 8, True), "tread": (tread, 6, 6, True),
}
# 16 directions, 22.5 degrees apart, so turning on the map is smooth
MAP_DIRS = {"S": 90.0, "SSE": 67.5, "SE": 45.0, "ESE": 22.5, "E": 0.0, "ENE": -22.5, "NE": -45.0, "NNE": -67.5,
            "N": -90.0, "NNW": -112.5, "NW": -135.0, "WNW": -157.5, "W": 180.0, "WSW": 157.5, "SW": 135.0,
            "SSW": 112.5}
MAP_PITCH = 38.0

# level sprites: 128 x 128 game pixels, feet at row 112, centered on x = 64 (what the
# Player node expects), rendered at double resolution and drawn at half scale
FW, FH, FOX, FOY, COLS = 128, 128, 64, 112, 16
FSCALE = 2
# map sprites: smaller frames, feet at row 74, one texel per game pixel
MW, MH, MOX, MOY = 72, 84, 36, 74
# Phones (WebGL) can't load a texture wider or taller than 4096 (some PCs 8192): each direction's
# frames wrap onto MAP_WRAP rows of at most MAP_COLS, so the map sheet stays inside 4096 x 4096.
MAX_TEX = 4096
SHEET_2D = "chars/char_mat.png"
SHEET_MAP = "sprites/mapchar_mat.png"
PARTS_2D = "chars/char_parts.png"
PARTS_MAP = "sprites/mapchar_parts.png"
SHEET_2D_INK = "chars/char_mat_ink.png"       # the ink-style twins (the "art_style" setting)
SHEET_MAP_INK = "sprites/mapchar_mat_ink.png"


INK_RINGS_2D = (2, 4, 4)   # texels: the level sheet is 2 per game pixel -> thin ink, broad white, medium ink
INK_RINGS_MAP = (1, 2, 2)  # the small map figures, 1 texel per pixel
C_EDGE = 140   # ink sheets only: the inner ink ring against the silhouette
C_OUTER = 60   # ink sheets only: the outer ink ring (C_RIM, between them, is the white one)


def ink_sheet(sheet, cw, ch, rings):
    """The ink style's material sheet: the same outline for every look, a sandwich of
    ink (C_EDGE) / white (C_RIM) / ink (C_OUTER), `rings` texels wide each, e.g. (2, 4, 3):
    a thin ink line, a broad white one, a medium ink one outside, so a figure pops on any
    background in any colour. Grown per frame (cw x ch), so nothing bleeds into a neighbour.
    Lines inside the figure stay C_LINE (ink); body texels are untouched (costumes line up)."""
    out = sheet.copy()
    for y0 in range(0, sheet.shape[0], ch):
        for x0 in range(0, sheet.shape[1], cw):
            a = sheet[y0:y0 + ch, x0:x0 + cw, 3]
            o = out[y0:y0 + ch, x0:x0 + cw]
            core = (a == C_FAR) | (a == C_BODY)   # the figure itself (the old outline is redrawn)
            masks, m = [], core.copy()
            for w in rings:
                for _ in range(w):
                    m = _grow(m)
                masks.append(m.copy())
            o[masks[0] & ~core] = (0, 0, 0, C_EDGE)       # (lines between parts land here too: ink)
            o[masks[1] & ~masks[0]] = (0, 0, 0, C_RIM)
            o[masks[2] & ~masks[1]] = (0, 0, 0, C_OUTER)
            o[~masks[2]] = (0, 0, 0, C_EMPTY)
    return out


def head_anchor(pose, yaw, pitch, ox, oy):
    """Where a hat sits in a frame: the top of the head (pixel x, y in the frame)
    and the head's tilt in degrees (0 = upright, + = leaning toward the facing
    side), seen the same way render() sees the pose."""
    ya, pa = math.radians(yaw), math.radians(pitch)
    cy, sy, cp, sp = math.cos(ya), math.sin(ya), math.cos(pa), math.sin(pa)

    def view(p):
        x1 = p[0] * cy - p[2] * sy
        z1 = p[0] * sy + p[2] * cy
        return np.array([x1, p[1] * cp - z1 * sp])
    _g, jaw, crown, _r1, r2 = rig(pose)[5]  # the head: jaw -> crown capsule
    a, b = view(jaw), view(crown)
    up = b - a
    n = float(np.hypot(up[0], up[1]))
    up = up / n if n > 1e-6 else np.array([0.0, 1.0])
    top = b + up * r2
    tilt = math.degrees(math.atan2(up[0], up[1])) - _REST_TILT  # the head capsule slants back by design
    return [round(float(top[0] + ox), 2), round(float(oy - top[1]), 2), round(tilt, 1)]


_REST_TILT = 0.0
_g, _jaw, _crown, _r1, _r2 = rig({})[5]
_REST_TILT = math.degrees(math.atan2(_crown[0] - _jaw[0], _crown[1] - _jaw[1]))  # an upright head's slant


def _heads_2d():
    return [head_anchor(fn(i), yaw_2d(name), 0.0, FOX, FOY) for name, (fn, n, _fps, _loop) in ANIMS.items() for i in range(n)]


def _heads_map():
    return [[head_anchor(fn(i), yaw, MAP_PITCH, MOX, MOY) for name, (fn, n, _fps, _loop) in MAP_ANIMS.items() for i in range(n)]
            for _d, yaw in MAP_DIRS.items()]


def _mats_2d(parts=False):
    out = []
    for name, (fn, n, _fps, _loop) in ANIMS.items():
        for i in range(n):
            out.append(render(fn(i, n), yaw_2d(name), 0.0, FW * FSCALE, FH * FSCALE, FOX * FSCALE, FOY * FSCALE, FSCALE, parts))
    return out


def _mats_map(parts=False):
    rows = []
    for _d, yaw in MAP_DIRS.items():
        row = []
        for name, (fn, n, _fps, _loop) in MAP_ANIMS.items():
            for i in range(n):
                row.append(render(fn(i, n), yaw, MAP_PITCH, MW, MH, MOX, MOY, 1, parts))
        rows.append(row)
    return rows


# The classes in the alpha channel must survive import exactly: lossless, no
# mipmaps, and never VRAM-compressed (the map sheet is used by a 3D material).
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=false
process/premult_alpha=false
detect_3d/compress_to=0
"""


def _save_sheet(out, rel, sheet):
    path = os.path.join(out, rel)
    Image.fromarray(sheet, "RGBA").save(path)
    imp = path + ".import"
    if not os.path.exists(imp):
        with open(imp, "w", newline="\n") as f:
            f.write(IMPORT)
    return "res://assets/gen/" + rel


RIG_FILE = "rig.json"


def _save_rig(out):
    """The rig itself for the live 3D players (scripts/game/rig_model.gd): every
    capsule's group and radii, and per frame of every map animation (a superset
    of the level ones) its two end points in rig units (feet on y = 0, facing +x,
    +z the character's right)."""
    anims, frames, k = {}, [], 0
    prims = None
    for name, (fn, n, fps, loop) in {**MAP_ANIMS, **RIG_ONLY}.items():
        anims[name] = [k, n, fps, loop]
        for i in range(n):
            caps = rig(fn(i, n))
            if prims is None:
                prims = [[g, round(r1, 2), round(r2, 2)] for g, _a, _b, r1, r2 in caps]
            frames.append([round(float(v), 2) for _g, a, b, _r1, _r2 in caps for v in (*a, *b)])
        k += n
    with open(os.path.join(out, RIG_FILE), "w") as f:
        json.dump({"prims": prims, "anims": anims, "frames": frames}, f, separators=(",", ":"))
    return "res://assets/gen/" + RIG_FILE


def build(out):
    """Writes the two material sheets; returns (chars2d, mapchars) atlas entries."""
    os.makedirs(os.path.join(out, "chars"), exist_ok=True)
    os.makedirs(os.path.join(out, "sprites"), exist_ok=True)
    m2d = _mats_2d(True)
    mmap = _mats_map(True)
    fw, fh = FW * FSCALE, FH * FSCALE
    rows2d = (len(m2d) + COLS - 1) // COLS
    sheet2d = np.zeros((rows2d * fh, COLS * fw, 4), np.uint8)
    parts2d = np.zeros_like(sheet2d)
    for k, (m, pm) in enumerate(m2d):
        r, c = divmod(k, COLS)
        sheet2d[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw] = m
        parts2d[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw] = pm
    per_dir = len(mmap[0])
    mcols = min(per_dir, MAX_TEX // MW)
    mwrap = (per_dir + mcols - 1) // mcols
    mcols = (per_dir + mwrap - 1) // mwrap   # (evened out: the last row of a direction isn't nearly empty)
    sheetmap = np.zeros((len(mmap) * mwrap * MH, mcols * MW, 4), np.uint8)
    assert max(sheetmap.shape[:2]) <= MAX_TEX, f"map sheet {sheetmap.shape[1]} x {sheetmap.shape[0]} is over {MAX_TEX}"
    partsmap = np.zeros_like(sheetmap)
    for r, row in enumerate(mmap):
        for k, (m, pm) in enumerate(row):
            y, c = r * mwrap + k // mcols, k % mcols
            sheetmap[y * MH:(y + 1) * MH, c * MW:(c + 1) * MW] = m
            partsmap[y * MH:(y + 1) * MH, c * MW:(c + 1) * MW] = pm
    for old in os.listdir(os.path.join(out, "chars")):   # the per-colour sheets this replaced
        if old.startswith("char_") and old[5:7].isdigit():
            os.remove(os.path.join(out, "chars", old))
    for old in os.listdir(os.path.join(out, "sprites")):
        if old.startswith("mapchar_") and old[8:10].isdigit():
            os.remove(os.path.join(out, "sprites", old))
    s2d = _save_sheet(out, SHEET_2D, sheet2d)
    smap = _save_sheet(out, SHEET_MAP, sheetmap)
    s2d_ink = _save_sheet(out, SHEET_2D_INK, ink_sheet(sheet2d, fw, fh, INK_RINGS_2D))
    smap_ink = _save_sheet(out, SHEET_MAP_INK, ink_sheet(sheetmap, MW, MH, INK_RINGS_MAP))
    p2d = _save_sheet(out, PARTS_2D, parts2d)
    pmap = _save_sheet(out, PARTS_MAP, partsmap)
    rig = _save_rig(out)
    anims, k = {}, 0
    for name, (_fn, n, fps, loop) in ANIMS.items():
        anims[name] = [k, n, fps, loop]
        k += n
    manims, k = {}, 0
    for name, (_fn, n, fps, loop) in MAP_ANIMS.items():
        manims[name] = [k, n, fps, loop]
        k += n
    print(f"characters: {len(m2d)} level frames at {FSCALE}x, {len(mmap)} x {len(mmap[0])} map frames")
    # w, h, heads: game pixels (heads per frame in sheet order: [x, y, tilt], where hats
    # sit, see make_hats.py); scale: texels per game pixel in the sheet
    return ({"w": FW, "h": FH, "scale": FSCALE, "cols": COLS, "sheet": s2d, "sheet_ink": s2d_ink, "parts": p2d,
             "anims": anims, "heads": _heads_2d(), "rig": rig},
            {"w": MW, "h": MH, "scale": 1, "cols": mcols, "wrap": mwrap, "dirs": list(MAP_DIRS), "sheet": smap, "sheet_ink": smap_ink, "parts": pmap,
             "anims": manims, "heads": _heads_map()})


def shade(m, color):
    """A material map coloured the way the shader colours a non-metal look (preview only)."""
    a = m[..., 3]
    t = DEEP + np.digitize(m[..., 0] / 255.0, BANDS)
    h = 1.0 - (1.0 - m[..., 1] / 255.0) / SPEC_K
    t = np.where(h ** 28 > 0.55, HI, t)
    t = np.where(a == C_FAR, np.clip(t - 1, DEEP, BASE), t)
    t = np.select([a == C_EMPTY, a == C_RIM, a == C_LINE], [EMPTY, RIM, LINE], t)
    return ramp(color)[t.astype(np.uint8)]


def preview(path, colors=(0, 3, 6), scale=2):
    """Every level animation in a few colors plus the map directions, on a sky-blue background."""
    m2d = _mats_2d()
    mmap = _mats_map()
    crop = [v * FSCALE for v in (24, 8, 104, 120)]    # x0, y0, x1, y1 of the interesting part of a level frame
    cw, ch = crop[2] - crop[0], crop[3] - crop[1]
    per_row = max(n for _f, n, _a, _b in ANIMS.values())
    rows = []
    k = 0
    for name, (_fn, n, _fps, _loop) in ANIMS.items():
        rows.append(m2d[k:k + n])
        k += n
    W = max(per_row * cw, len(mmap[0]) * MW)
    H = len(colors) * (len(rows) * ch) + len(mmap) * MH * 2
    img = Image.new("RGBA", (W, H), (92, 140, 200, 255))
    y = 0
    for ci in colors:
        for row in rows:
            for x, m in enumerate(row):
                img.alpha_composite(Image.fromarray(shade(m[crop[1]:crop[3], crop[0]:crop[2]], COLORS[ci]), "RGBA"), (x * cw, y))
            y += ch
    for ci in colors[:2]:
        for row in mmap:
            for x, m in enumerate(row):
                img.alpha_composite(Image.fromarray(shade(m, COLORS[ci]), "RGBA"), (x * MW, y))
            y += MH
    img = img.resize((W * scale, H * scale), Image.NEAREST)
    img.save(path)
    print("preview:", path)


if __name__ == "__main__":
    preview(sys.argv[1] if len(sys.argv) > 1 else "figures_preview.png")
