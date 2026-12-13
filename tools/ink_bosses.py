"""The bosses in the ink style: bigger, finer, scarier than the regular enemies.

Same frame groups, counts and pose parameters as make_bosses.py (the boss scripts play
those animations by name and length), drawn as our own designs:

  blob_king      the Bog Sovereign: a murky crowned slime with bones drifting inside it
  frost_golem    a hulking ice-and-rock golem with a glowing core (faces RIGHT)
  phantom_king   a tall hooded wraith-monarch with a bone-antler crown and claws
  skeleton_king  a giant crowned skeleton in a torn cape, ember heart, skull sceptre
  el_toro        a black demon bull with huge horns and a branded flank
  captain        an undead sea captain with a flintlock and a braided beard
  pharaoh        a floating mummy-lich pharaoh, wrappings trailing
  mothership     a ribbed alien saucer, many-eyed pilot under the dome
  sky_dragon     a crimson dragon, 704x320 on screen (faces RIGHT)

"Higher pixel depth": the plan grid is drawn with u < 1, so lines, halftone and rims are
finer relative to the body than on regular enemies: more detail per boss.
"""
import math

import make_bosses
from inkstyle import CURSE_RED, Sprite, mix, union

wave, ramp = make_bosses.wave, make_bosses.ramp

DET = dict(ink=False, outline=False, halftone=False, rim=False, shade=False)
SOFT = dict(halftone=False)
GOLD = "#c8a43a"
BONE = "#e6dcc8"


def boss(w, h, flash=False, out_k=2, u=0.72):
    return Sprite(w, h, out_k=out_k, u=u, flash=flash, outer_ink=1.35, inner_ink=0.65, bottom_ink=0.45)


def star(s, x, y, r=1.6, col="#f2c84b"):
    s.part(s.poly([(x, y - r), (x + r * 0.3, y - r * 0.3), (x + r, y), (x + r * 0.3, y + r * 0.3), (x, y + r),
                   (x - r * 0.3, y + r * 0.3), (x - r, y), (x - r * 0.3, y - r * 0.3)]), col, **SOFT)


def stars(s, cx, cy, rx, ry, phase, n=3):
    for i in range(n):
        a = phase + i * math.tau / n
        star(s, cx + math.cos(a) * rx, cy + math.sin(a) * ry, 1.7 if math.sin(a) > 0 else 1.3)


def crown(s, cx, base_y, w, h, tilt=0.0, col=GOLD, gem=CURSE_RED, points=4, broken=False):
    """A spiked, battered crown. tilt shears it (positive leans right)."""
    pts = [(cx - w / 2, base_y)]
    for i in range(points * 2 + 1):
        x = cx - w / 2 + w * i / (points * 2)
        tip = i % 2 == 1
        hh = h * (0.55 if broken and i == 3 else 1.0)
        y = base_y - (hh if tip else h * 0.35)
        pts.append((x + tilt * (base_y - y) * 0.3, y))
    pts.append((cx + w / 2, base_y))
    pts.append((cx + w / 2 + tilt * 0.2, base_y + h * 0.3))
    pts.append((cx - w / 2 + tilt * 0.2, base_y + h * 0.3))
    s.part(s.poly(pts), col, depth=0.35)
    s.part(s.blob(cx + tilt * 0.4, base_y - h * 0.05, h * 0.18, h * 0.18, seed=7), gem, **DET)
    s.glow(cx + tilt * 0.4, base_y - h * 0.05, h * 0.5, gem, 0.5)


# ============================================================================ Bog Sovereign (64x60)

def blob_pose(squash=0.0, flash=False, blink=0.0, drip=0.0):
    s = boss(64, 60, flash)
    slime = "#5f8a3a"
    rx, ry = 25 + squash * 1.4, 20 - squash * 1.6
    floor = 58.4
    cy = floor - ry
    body = union(s.blob(32, cy, rx, ry, seed=1, flat_bottom=floor),
                 s.blob(32, floor - 0.9, rx + 1.2, 1.4, seed=2, flat_bottom=floor),
                 s.drop(32 - rx * 0.78, cy + ry * 0.45, 2.6, 4.0 + drip * 4.0, seed=3),
                 s.drop(32 + rx * 0.7, cy + ry * 0.55, 2.0, 3.0 + (1 - drip) * 3.0, seed=4))
    s.part(body, slime, depth=0.22)
    murk = mix(slime, "#3a2244", 0.55)
    # what it has swallowed: a skull and bones drifting in the murk
    s.part(s.blob(19, cy + 7, 3.8, 3.4, seed=5), BONE, alpha=95, **DET)
    s.part(s.blob(18, cy + 6.6, 1.0, 1.1, seed=6), murk, alpha=140, **DET)
    s.part(s.blob(20.8, cy + 6.6, 1.0, 1.1, seed=7), murk, alpha=140, **DET)
    s.part(s.tube([(40, cy + 10), (47, cy + 5)], 1.4), BONE, alpha=90, **DET)
    s.part(s.tube([(43, cy + 12), (49, cy + 12.6)], 1.2), BONE, alpha=80, **DET)
    for x, y, r in ((12, cy + 2, 1.2), (49, cy - 4, 0.9), (27, cy + 13, 0.8), (36, cy - 10, 0.7)):
        s.part(s.blob(x, y, r, r, seed=int(x)), mix(slime, "#fff1c8", 0.4), alpha=170, **DET)
    s.gloss(19, cy - ry * 0.62, 5.0, 1.6)
    # crown sunk into the top, tilted, one spike snapped
    crown(s, 37, cy - ry + 3.6, 15, 7.6, tilt=1.4, broken=True)
    # face
    ey = cy - 3.0
    if blink > 0.5:
        for x in (23, 41):
            s.stroke([(x - 4, ey), (x, ey + 1.2), (x + 4, ey)], 1.0, 0.7)
    else:
        for x in (23, 41):
            s.part(s.blob(x, ey, 4.6, 4.0, seed=int(x)), "#1f1420", **DET)
            s.evil_eye(x, ey + 0.3, 3.2, 2.8 * (1 - blink * 0.8), color="#d8f04a")
    s.stroke([(17, ey - 6.0), (28, ey - 2.4)], 1.2, 0.6)  # brows: furious
    s.stroke([(47, ey - 6.0), (36, ey - 2.4)], 1.2, 0.6)
    my = cy + 7 + squash * 0.3
    s.part(s.blob(32, my, 12.0, 4.0 - squash * 0.4, seed=8, flat_bottom=my + 3.4), "#2a1420", **DET)
    s.teeth(21, 43, my - 3.2, 9, 3.0)
    s.teeth(22.5, 41.5, my + 3.0, 7, 2.2, down=False)
    s.brand(51, cy - 5, 1.7, 0.9)
    return s


def blob_king():
    idle = [blob_pose(squash=wave(10, i, 0.0, 2.2), blink=(0.85 if i == 5 else 0.0), drip=wave(10, i, 0, 1, 0.8))
            for i in range(10)]
    jump = [blob_pose(squash=q) for q in (2.6, 1.2, -1.0, -2.6, -3.4)]
    hurt = [blob_pose(squash=q, flash=fl) for q, fl in ((2.5, True), (0.0, False), (1.5, True), (0.5, True))]
    return idle + jump + hurt


# ============================================================================ Frost Golem (60x64, faces RIGHT)

def golem_pose(lean=0.0, step=0.0, arm=0.0, bob=0.0, dazed=-1.0, flash=False):
    s = boss(60, 64, flash)
    ice, rock, core = "#a8d8f0", "#4a6a8a", "#7fe0ff"
    # legs
    for hip, foot in (((23, 46 + bob), (21 + step, 61.0)), ((37, 46 + bob), (39 - step, 61.0))):
        s.part(s.tube([hip, foot], 9.0, 8.0), rock)
        s.part(s.blob(foot[0], 61.4, 6.0, 2.4, seed=int(foot[0]), flat_bottom=63.2), rock)
    # back arm
    s.part(s.tube([(16 + lean * 0.5, 27 + bob), (11, 37 + bob), (11 + lean * 0.4, 45 + bob)], 7.0, 6.0), rock)
    s.part(s.blob(11 + lean * 0.4, 47 + bob, 5.0, 4.4, seed=11), ice)
    # torso: craggy ice slab over rock
    tx = 30 + lean
    s.part(s.blob(tx - lean * 0.4, 35 + bob, 17.0, 14.0, seed=12, flat_bottom=48 + bob), ice, depth=0.2)
    s.part(s.spikes(tx - 9, 23 + bob, 3, 10, 3, -math.pi * 0.95, -math.pi * 0.55, seed=13), ice, **SOFT)
    s.part(s.spikes(tx + 9, 23 + bob, 3, 10, 3, -math.pi * 0.45, -math.pi * 0.05, seed=14), ice, **SOFT)
    crack = mix(ice, "#1c2838", 0.6)
    for pts in (((tx - 10, 26 + bob), (tx - 5, 33 + bob), (tx - 8, 40 + bob)), ((tx + 6, 38 + bob), (tx + 11, 44 + bob))):
        s.stroke(list(pts), 0.7, 0.3, crack)
    s.glow(tx, 36 + bob, 13, core, 0.55)
    s.part(s.blob(tx, 36 + bob, 3.6, 4.2, seed=15), core, **DET)
    s.part(s.blob(tx - 0.8, 35 + bob, 1.4, 1.8, seed=16), "#f4fcff", **DET)
    # head sunk between the shoulders
    hx, hy = 33 + lean * 1.4, 15 + bob
    s.part(s.blob(hx, hy, 9.0, 8.0, seed=17), rock)
    s.part(s.spikes(hx, hy - 2, 5, 11, 4, -math.pi * 0.85, -math.pi * 0.15, seed=18), ice, **SOFT)
    if dazed >= 0:
        for x in (hx - 2, hx + 4):
            s.x_eye(x, hy - 0.6, 1.4, 0.8)
        stars(s, hx, hy - 9, 8, 2.6, dazed)
    else:
        s.part(s.poly([(hx - 6, hy - 3.6), (hx + 8, hy - 2.4), (hx + 7, hy + 1.4), (hx - 5, hy + 1.4)]), "#0e1420",
               **DET)
        s.evil_eye(hx - 1.6, hy - 0.8, 1.7, 1.4, color=core)
        s.evil_eye(hx + 4.4, hy - 0.6, 1.7, 1.4, color=core)
    s.teeth(hx - 4, hx + 6, hy + 3.4, 5, 2.0, color="#dff4ff")
    # front arm: hangs, or lifts an ice boulder overhead to throw
    sh = (44 + lean, 27 + bob)
    hand = (50 - 4 * arm + lean * 0.5, 46 - 38 * arm + bob)
    elbow = (56 - 2 * arm + lean * 0.3, 37 - 22 * arm + bob)
    s.part(s.tube([sh, elbow, hand], 7.4, 6.4), rock)
    if arm > 0.3:
        s.part(s.blob(hand[0] - 2, hand[1] - 5, 7.0, 6.2, seed=19), ice)
        s.part(s.spikes(hand[0] - 2, hand[1] - 5, 5, 9, 5, seed=20), ice, **SOFT)
    s.part(s.blob(hand[0], hand[1] + 1.4, 5.0, 4.4, seed=21), ice)
    s.brand(tx - 9, 41 + bob, 1.6, 0.9)
    return s


def frost_golem():
    idle = [golem_pose(bob=wave(8, i, 0.0, 1.5)) for i in range(8)]
    throw = [golem_pose(arm=ramp(5, i)) for i in range(5)]
    charge = [golem_pose(lean=4, step=wave(8, i, -2.5, 2.5), bob=abs(math.sin(i * math.pi / 4)) * 1.2) for i in range(8)]
    dazed = [golem_pose(dazed=i * 2 * math.pi / 8, bob=1.5) for i in range(8)]
    return idle + throw + charge + dazed


# ============================================================================ Wraith-Monarch (64x64, faces LEFT)

def phantom_pose(bob=0.0, tilt=0.0, arms=0.0, tail=0.0, dazed=-1.0, flash=False):
    s = boss(64, 64, flash)
    robe, void, claw = "#3a2450", "#0a0610", "#c8c0d8"
    lean = -tilt

    def X(x, y):  # the swoop leans the top forward (left)
        return x + lean * (1 - y / 64) * 1.4

    hem = [(X(10, 50), 50)]
    for i in range(9):
        x = 10 + i * 5.5
        wob = math.sin(tail + i * 1.3) * 2.0
        hem += [(X(x + 2.75, 62.6 + wob * 0.4 - (i % 2) * 2.4), 62.6 + wob * 0.4 - (i % 2) * 2.4), (X(x + 5.5, 56 + wob), 56 + wob)]
    robe_pts = [(X(22, 22 + bob), 22 + bob), (X(42, 22 + bob), 22 + bob), (X(55, 50), 50)] + hem[::-1] + [(X(9, 50), 50)]
    s.part(s.poly(robe_pts), robe, depth=0.2)
    for x in (22, 32, 42):
        s.stroke([(X(x, 28 + bob), 28 + bob), (X(x - 1, 54), 54)], 0.6, 0.2, mix(robe, "#0a0610", 0.5))
    # arms: bony claws out of the sleeves; cast raises them with witch-fire
    for side, sx in ((-1, 20), (1, 44)):
        hand = (sx + side * 8, 40 - 26 * arms + bob)
        s.part(s.tube([(X(sx, 26 + bob), 26 + bob), ((X(sx, 26 + bob) + hand[0]) / 2 + side * 3, (26 + hand[1]) / 2 + bob),
                       (hand[0], hand[1] - 2)], 5.0, 3.4), robe, **SOFT)
        for d in (-1.4, 0.0, 1.4):
            s.part(s.tube([(hand[0], hand[1] - 1), (hand[0] + d * 1.2 + side * 0.6, hand[1] + 3.4)], 0.9, 0.3), claw, **SOFT)
        if arms > 0.5:
            s.glow(hand[0], hand[1] - 4, 9, "#c86aff", 0.75)
            s.part(s.blob(hand[0], hand[1] - 4, 2.2, 2.2, seed=31), "#f0d8ff", **DET)
    # hood + void face
    hx, hy = X(31, 15 + bob), 15 + bob
    s.part(s.blob(hx, hy, 9.6, 10.4, seed=32, flat_bottom=hy + 8), robe)
    s.part(s.blob(hx - 0.8, hy + 2.0, 6.4, 6.8, seed=33), void, **DET)
    if dazed >= 0:
        s.x_eye(hx - 3.0, hy + 1.6, 1.3, 0.7)
        s.x_eye(hx + 1.8, hy + 1.6, 1.3, 0.7)
        stars(s, hx, hy - 10, 10, 2.6, dazed)
    else:
        s.evil_eye(hx - 3.0, hy + 1.6, 1.5, 1.2, color="#ff5a4a")
        s.evil_eye(hx + 1.8, hy + 1.6, 1.5, 1.2, color="#ff5a4a")
        s.teeth(hx - 3.0, hx + 1.4, hy + 5.0, 4, 1.4, color=BONE)
    # bone-antler crown over the hood
    for side in (-1, 1):
        base = (hx + side * 4.0, hy - 7.6)
        s.part(s.tube([base, (base[0] + side * 3.4, base[1] - 4.4), (base[0] + side * 2.6, base[1] - 8.0)], 1.6, 0.7),
               BONE, **SOFT)
        s.part(s.tube([(base[0] + side * 3.0, base[1] - 3.8), (base[0] + side * 6.6, base[1] - 5.6)], 1.1, 0.5),
               BONE, **SOFT)
    s.part(s.tube([(hx, hy - 9.4), (hx + 0.4, hy - 14.0)], 1.4, 0.5), BONE, **SOFT)
    s.part(s.blob(hx, hy - 9.4, 1.4, 1.2, seed=34), CURSE_RED, **DET)
    s.glow(hx, hy - 9.4, 4, CURSE_RED, 0.6)
    s.brand(X(46, 44), 44, 1.5, 0.8)
    return s


def phantom_king():
    idle = [phantom_pose(bob=wave(10, i, 0.0, 2.5), tail=i * 2 * math.pi / 10) for i in range(10)]
    cast = [phantom_pose(arms=ramp(5, i), bob=1.0 - ramp(5, i), tail=i * 0.8) for i in range(5)]
    swoop = [phantom_pose(tilt=ramp(4, i, 0, 6), tail=i * 1.2) for i in range(4)]
    dazed = [phantom_pose(dazed=i * 2 * math.pi / 8, bob=2, tail=i * 0.6) for i in range(8)]
    hurt = [phantom_pose(flash=fl, bob=b) for fl, b in ((True, 0), (False, 1), (True, 2), (True, 1))]
    return idle + cast + swoop + dazed + hurt


# ============================================================================ Skeleton King (48x56, faces LEFT)

def _king_skull(s, cx, cy, crack=True):
    s.part(s.blob(cx, cy, 7.0, 6.4, seed=41), BONE)
    s.part(s.blob(cx + 0.6, cy + 6.0, 4.4, 2.4, seed=42), BONE, **SOFT)
    s.teeth(cx - 3.0, cx + 4.0, cy + 4.6, 5, 1.6, color=BONE)
    for dx in (-2.8, 2.4):
        s.part(s.blob(cx + dx, cy + 0.6, 1.9, 2.2, seed=43), "#140a14", **DET)
        s.evil_eye(cx + dx - 0.2, cy + 0.8, 0.9, 0.9, color=CURSE_RED, slit=False)
    s.part(s.poly([(cx - 0.4, cy + 3.0), (cx + 0.6, cy + 3.0), (cx + 0.1, cy + 4.4)]), "#140a14", **DET)
    if crack:
        s.stroke([(cx + 3.0, cy - 6.0), (cx + 1.6, cy - 3.0), (cx + 2.6, cy - 1.4)], 0.6, 0.3)


def skel_pose(step=0.0, arm=0.0, crouch=0.0, flash=False, bob=0.0):
    s = boss(48, 56, flash)
    cape = "#4a2a6a"
    y0 = crouch + bob
    knee = crouch * 0.5
    # legs
    for hip, foot, kx in (((21, 36 + y0), (19 + step * 3, 54.6), -knee), ((27, 36 + y0), (29 - step * 3, 54.6), knee)):
        mid = ((hip[0] + foot[0]) / 2 + kx, (hip[1] + foot[1]) / 2)
        s.part(s.tube([hip, mid, foot], 2.2, 1.8), BONE, **SOFT)
        s.part(s.blob(foot[0] - 1.0, 54.8, 3.0, 1.4, seed=int(foot[0])), BONE, **SOFT)
    # torn cape behind
    pts = [(14, 18 + y0), (34, 18 + y0), (41, 49 + y0 * 0.3)]
    for i in range(6):
        x = 41 - i * 6
        pts += [(x - 3, 53 - (i % 2) * 3 + y0 * 0.2), (x - 6, 48 + y0 * 0.3)]
    s.part(s.poly(pts + [(7, 49 + y0 * 0.3)]), cape, depth=0.2)
    # ribcage with an ember heart
    s.part(s.blob(24, 27 + y0, 6.4, 7.4, seed=44), "#1a1020", **DET)
    s.glow(24, 27 + y0, 8, "#ff6a2a", 0.6)
    s.part(s.blob(24.6, 27 + y0, 1.8, 2.0, seed=45), "#ffb43a", **DET)
    s.part(s.tube([(24, 19 + y0), (24, 36 + y0)], 1.8), BONE, **SOFT)
    for i in range(4):
        y = 21 + y0 + i * 3.4
        s.stroke([(18, y + 1.0), (24, y), (30, y + 1.0)], 1.2, 0.9, BONE)
    s.part(s.blob(24, 36 + y0, 5.0, 1.8, seed=46), BONE, **SOFT)  # pelvis
    # sceptre arm (back)
    s.part(s.tube([(31, 20 + y0), (35, 29 + y0)], 1.8, 1.6), BONE, **SOFT)
    s.part(s.tube([(37, 8 + y0), (37, 52)], 1.4), GOLD, **SOFT)
    s.part(s.blob(37, 6.4 + y0, 2.8, 2.6, seed=47), BONE)
    s.glow(37, 6.4 + y0, 7, CURSE_RED, 0.5)
    s.part(s.blob(36.2, 6.2 + y0, 0.8, 0.9, seed=48), "#140a14", **DET)
    s.part(s.blob(38.0, 6.2 + y0, 0.8, 0.9, seed=49), "#140a14", **DET)
    # throwing arm (front): down -> wound back -> flung forward
    hand = (12 - 6 * arm, 32 - 24 * math.sin(arm * math.pi * 0.6) + y0)
    s.part(s.tube([(17, 20 + y0), (12 - arm * 2, 26 + y0 - arm * 6), hand], 1.8, 1.6), BONE, **SOFT)
    if 0.2 < arm < 0.95:
        s.part(s.tube([(hand[0] - 3, hand[1] - 2), (hand[0] + 3, hand[1] + 2)], 1.6), BONE, **SOFT)
    _king_skull(s, 24, 10.6 + y0)
    crown(s, 24.6, 5.4 + y0, 13, 6.4, tilt=-0.6)
    s.brand(15.0, 44 + y0 * 0.3, 1.3, 0.8)
    return s


def skel_pile(shake=0.0):
    s = boss(48, 56)
    for (x0, y0, x1, y1) in ((6, 52, 22, 48), (14, 54, 34, 50), (10, 49, 28, 53), (26, 47, 42, 53), (30, 51, 40, 46)):
        s.part(s.tube([(x0 + shake, y0), (x1 + shake, y1)], 2.0), BONE, **SOFT)
        for x, y in ((x0, y0), (x1, y1)):
            s.part(s.blob(x + shake, y, 1.6, 1.6, seed=x), BONE, **SOFT)
    s.part(s.poly([(4, 54.6), (44, 54.6), (40, 50), (10, 50)]), "#4a2a6a", **SOFT)
    _king_skull(s, 22 + shake * 2, 43)
    crown(s, 24 + shake * 2, 37.6, 12, 5.6, tilt=2.0, broken=True)
    s.brand(38, 49, 1.2, 0.7)
    return s


def skeleton_king():
    walk = [skel_pose(step=math.sin(i * 2 * math.pi / 10), bob=abs(math.sin(i * 2 * math.pi / 10)) * -1.0)
            for i in range(10)]
    throw = [skel_pose(arm=ramp(5, i)) for i in range(5)]
    pile = [skel_pile(q) for q in (0.0, 0.6, -0.6, 0.0)]
    rise = [skel_pose(crouch=cr) for cr in (12, 9, 6, 3, 1)]
    hurt = [skel_pose(flash=fl, crouch=cr) for fl, cr in ((True, 2), (False, 1), (True, 1), (True, 0))]
    return walk + throw + pile + rise + hurt


# ============================================================================ El Toro (64x46, faces LEFT)

def bull_pose(step=0.0, low=0.0, scrape=0.0, dust=-1.0, dazed=-1.0, flash=False, bob=0.0):
    s = boss(64, 46, flash)
    hide, muzzle, horn = "#3a2420", "#6a4a40", "#e6d8b8"
    # legs (back pair first)
    for x, ph in ((44, 1), (52, -1), (20, -1), (28, 1)):
        sx = step * ph + (scrape if x == 20 else 0)
        s.part(s.tube([(x, 26 + bob), (x + sx, 37), (x + sx * 1.2, 43.4)], 4.4, 3.4), hide)
        s.part(s.blob(x + sx * 1.2, 43.8, 2.6, 1.2, seed=x, flat_bottom=45), "#1a0e08", **SOFT)
    # tail
    s.part(s.tube([(56, 18 + bob), (61, 22 + bob), (61.6, 30 + bob)], 1.4, 0.8), hide, **SOFT)
    s.part(s.blob(61.6, 31.4 + bob, 1.6, 2.4, seed=51), "#1a0e08", **SOFT)
    # body + hump with bristles
    s.part(s.blob(37, 21 + bob, 21.0, 11.4, seed=52), hide, depth=0.2)
    s.part(s.spikes(28, 14 + bob, 6, 12, 7, -math.pi * 0.85, -math.pi * 0.3, seed=53), "#1a0e08", **SOFT)
    for x in (34, 40, 46):
        s.stroke([(x, 15 + bob), (x - 2, 25 + bob)], 0.5, 0.2, "#5a3a32")  # old scars
    # the brand on its flank, big
    s.brand(44, 20 + bob, 3.0, 1.2)
    # head lowers for the charge
    hx, hy = 11, 20 + low * 6 + bob
    s.part(s.blob(hx, hy, 8.4, 7.6, seed=54), hide)
    s.part(s.blob(hx - 4.4, hy + 3.6, 4.4, 3.4, seed=55), muzzle)
    s.part(s.blob(hx - 6.0, hy + 3.4, 0.8, 0.9, seed=56), "#140a08", **DET)
    s.part(s.blob(hx - 3.6, hy + 3.6, 0.8, 0.9, seed=57), "#140a08", **DET)
    s.stroke([(hx - 7.0, hy + 4.6), (hx - 5.0, hy + 7.4), (hx - 3.0, hy + 4.8)], 0.8, 0.8, GOLD)  # nose ring
    for side, (bx, tx) in ((-1, (hx - 4, hx - 12)), (1, (hx + 4, hx + 8))):
        s.part(s.tube([(bx, hy - 5), (bx + side * 4, hy - 9), (tx, hy - 13 + low * 2)], 3.0, 0.6), horn, **SOFT)
    if dazed >= 0:
        s.x_eye(hx - 1.0, hy - 1.0, 1.2, 0.7)
        stars(s, hx, hy - 12, 8, 2.4, dazed)
    else:
        s.evil_eye(hx - 1.0, hy - 1.0, 1.4, 1.1, color=CURSE_RED)
        s.stroke([(hx - 4.0, hy - 3.6), (hx + 1.6, hy - 2.0)], 0.9, 0.5)
    if low > 0.6:
        for i in range(2):
            s.part(s.blob(hx - 10 - i * 1.6, hy + 2 - i * 2.6, 1.4 + i * 0.6, 1.2 + i * 0.5, seed=58 + i), "#ece4d4",
                   alpha=150, **DET)
    if dust >= 0:
        for i in range(3):
            t = (dust + i * 2) % 6 / 6
            s.part(s.blob(50 + t * 12, 42 - t * 6, 2 + t * 3, 1.6 + t * 2, seed=60 + i), "#c8b89a",
                   alpha=int(200 * (1 - t)), **DET)
    return s


def el_toro():
    walk = [bull_pose(step=2 * math.sin(i * 2 * math.pi / 8), bob=abs(math.sin(i * 2 * math.pi / 8)) * -0.8)
            for i in range(8)]
    paw = [bull_pose(low=ramp(3, i)) for i in range(3)] + [bull_pose(low=1, scrape=q) for q in (-2, 1, -2, 1)]
    charge = [bull_pose(low=1, step=2.5 * math.sin(i * 2 * math.pi / 6), dust=i * 1.0,
                        bob=abs(math.sin(i * 2 * math.pi / 6)) * -1.2) for i in range(6)]
    dazed = [bull_pose(dazed=i * 2 * math.pi / 8) for i in range(8)]
    hurt = [bull_pose(flash=fl, low=0.3) for fl in (True, False, True, True)]
    return walk + paw + charge + dazed + hurt


# ============================================================================ Captain (40x58, faces LEFT)

def captain_pose(step=0.0, tuck=0.0, aim=0.0, bang=False, dazed=-1.0, flash=False, bob=0.0):
    s = boss(40, 58, flash)
    coat, skin, hat, beard = "#6a1e2a", "#b4c4a8", "#1f1a24", "#3a3440"
    lift = tuck * 8
    for hip, foot in (((16, 36 + bob), (15 + step * 3, 56.6 - lift)), ((23, 36 + bob), (24 - step * 3, 56.6 - lift))):
        knee = ((hip[0] + foot[0]) / 2 - tuck * 3, (hip[1] + foot[1]) / 2)
        s.part(s.tube([hip, knee, foot], 3.6, 3.2), "#2a2430", **SOFT)
        s.part(s.blob(foot[0] - 1.0, foot[1] + 0.4, 3.2, 1.6, seed=int(foot[0])), "#140e10", **SOFT)
    # long coat
    s.part(s.poly([(11, 19 + bob), (29, 19 + bob), (33, 44 + bob), (25, 41 + bob), (20, 45 + bob), (14, 41 + bob),
                   (7, 44 + bob)]), coat, depth=0.2)
    s.part(s.poly([(17.6, 20 + bob), (22.4, 20 + bob), (21.6, 40 + bob), (18.4, 40 + bob)]), "#2a2430", **SOFT)
    for y in (24, 29, 34):
        s.part(s.blob(17.0, y + bob, 0.8, 0.8, seed=y), GOLD, **DET)
    for x in (10.6, 29.4):  # epaulettes
        s.part(s.blob(x, 20 + bob, 3.2, 1.6, seed=int(x)), GOLD, **SOFT)
        for d in (-1.8, 0, 1.8):
            s.stroke([(x + d, 21.2 + bob), (x + d, 23.6 + bob)], 0.5, 0.3, GOLD)
    # back arm: a hook
    s.part(s.tube([(29, 21 + bob), (31, 30 + bob)], 3.4, 3.0), coat, **SOFT)
    s.stroke([(31, 31 + bob), (31, 34 + bob), (33.6, 35.4 + bob), (34.6, 33.0 + bob)], 1.0, 0.6, "#c8ccd8")
    # gun arm
    a = aim
    hand = (12 - 6 * a, 31 - 7 * a + bob)  # (aimed out ahead, its muzzle flash still in the frame)
    s.part(s.tube([(11, 21 + bob), ((11 + hand[0]) / 2 - 1, (21 + bob + hand[1]) / 2 + 2), hand], 3.4, 3.0), coat,
           **SOFT)
    if a > 0.3:
        gx, gy = hand
        s.part(s.poly([(gx + 0.6, gy - 0.8), (gx - 7.4, gy - 1.6), (gx - 7.6, gy + 0.2), (gx - 1.0, gy + 0.8),
                       (gx - 0.4, gy + 3.2), (gx + 1.4, gy + 2.8)]), "#4a3226", **SOFT)
        if bang:
            s.glow(gx - 7, gy - 0.8, 6, "#ffb43a", 0.85)
            s.part(s.poly([(gx - 7.6, gy - 3.4), (gx - 12.6, gy - 0.8), (gx - 7.6, gy + 1.8), (gx - 9.0, gy - 0.8)]),
                   "#fff1c8", **DET)
            for i in range(3):
                s.part(s.blob(gx - 8 - i * 1.0, gy - 4 - i * 2.6, 1.4 + i * 0.6, 1.2 + i * 0.5, seed=70 + i),  # (curling up)
                       "#b9b0c8", alpha=150, **DET)
    # head: grey-green, braided beard, eye patch + one glowing eye
    hx, hy = 19, 12 + bob
    s.part(s.blob(hx, hy, 5.4, 5.6, seed=71), skin)
    s.part(s.poly([(hx - 4.6, hy + 3.4), (hx - 1.4, hy + 4.4), (hx + 1.4, hy + 4.4), (hx + 4.6, hy + 3.4),
                   (hx + 3.6, hy + 9), (hx, hy + 10.6), (hx - 3.6, hy + 9)]), beard, **SOFT)
    for bx in (hx - 2.0, hx + 2.0):
        s.part(s.tube([(bx, hy + 9), (bx - 0.4, hy + 13)], 1.2, 0.8), beard, **SOFT)
        s.part(s.blob(bx - 0.4, hy + 13.2, 0.8, 0.6, seed=72), GOLD, **DET)
    s.part(s.blob(hx - 2.4, hy - 0.4, 1.6, 1.4, seed=73), "#140e10", **DET)
    s.stroke([(hx - 5.4, hy - 3.0), (hx + 4.6, hy - 1.0)], 0.4, 0.4)
    s.evil_eye(hx + 2.2, hy - 0.4, 1.0, 0.9, color="#ffd23a")
    s.teeth(hx - 2.4, hx + 2.6, hy + 3.0, 4, 1.0, color="#d8c890")
    if dazed >= 0:
        s.stroke([(hx - 3.0, hy - 5.0), (hx + 1.6, hy - 3.2)], 0.5, 0.3, "#5a6a58")  # scar on the bald head
        stars(s, hx, hy - 9, 8, 2.2, dazed)
    else:
        s.part(s.poly([(hx - 10.4, hy - 3.4), (hx + 10.4, hy - 3.4), (hx + 7, hy - 6.6), (hx + 3, hy - 11.6),
                       (hx - 3, hy - 11.6), (hx - 7, hy - 6.6)]), hat)
        s.part(s.blob(hx, hy - 7.6, 1.8, 1.6, seed=74), BONE, **SOFT)
        s.stroke([(hx - 1.8, hy - 5.4), (hx + 1.8, hy - 4.2)], 0.4, 0.4, BONE)
        s.stroke([(hx + 1.8, hy - 5.4), (hx - 1.8, hy - 4.2)], 0.4, 0.4, BONE)
    s.brand(27, 38 + bob, 1.2, 0.7)
    return s


def captain():
    walk = [captain_pose(step=math.sin(i * 2 * math.pi / 8), bob=abs(math.sin(i * 2 * math.pi / 8)) * -1.0)
            for i in range(8)]
    fire = [captain_pose(aim=ramp(3, i)) for i in range(3)] + [captain_pose(aim=1, bang=True), captain_pose(aim=1)]
    hatless = [captain_pose(dazed=i * 2 * math.pi / 8, bob=1) for i in range(8)]
    hurt = [captain_pose(flash=fl) for fl in (True, False, True, True)]
    jump = [captain_pose(tuck=ramp(4, i)) for i in range(4)]
    return walk + fire + hatless + hurt + jump


# ============================================================================ Pharaoh (44x62, faces LEFT, floats)

def pharaoh_pose(wave_x=0.0, bob=0.0, cast=0.0, flash=False):
    s = boss(44, 62, flash)
    linen, lapis, face, glowc = "#d8c8a0", "#2c3f8f", "#4a3a2a", "#6af0e0"
    y = bob
    # trailing wrappings instead of feet
    for i, x in enumerate((15, 20, 25, 30)):
        sw = wave_x * (1.4 + i * 0.5)
        s.part(s.tube([(x, 46 + y), (x + sw, 53 + y), (x + sw * 1.6 - 1, 61.0)], 3.0, 1.0), linen, **SOFT)
    # robe body
    s.part(s.poly([(13, 22 + y), (31, 22 + y), (34, 48 + y), (10, 48 + y)]), linen, depth=0.2)
    line = mix(linen, "#3a2244", 0.45)
    for yy in (30, 36, 42):
        s.stroke([(11.5, yy + y), (32.5, yy + 1.4 + y)], 0.5, 0.3, line)
    # broad collar
    s.part(s.blob(22, 22 + y, 10.4, 4.4, seed=81, flat_bottom=25 + y), GOLD, halftone=False)
    for i in range(7):
        s.part(s.blob(13.4 + i * 2.9, 24.0 + y, 0.9, 0.9, seed=i), lapis, **DET)
    # arms: crossed with crook and flail, or raised with spirit-fire
    if cast < 0.3:
        s.part(s.tube([(13, 26 + y), (19, 33 + y), (27, 30 + y)], 3.2, 2.8), linen, **SOFT)
        s.part(s.tube([(31, 26 + y), (25, 33 + y), (17, 30 + y)], 3.2, 2.8), linen, **SOFT)
        s.part(s.tube([(15, 22 + y), (19, 38 + y)], 1.4), GOLD, **SOFT)                     # crook
        s.stroke([(15, 22 + y), (13.4, 20.4 + y), (11.6, 21.6 + y)], 1.4, 1.2, GOLD)
        s.part(s.tube([(29, 22 + y), (25, 38 + y)], 1.4), lapis, **SOFT)                    # flail
        for d in (-1.4, 0.0, 1.4):
            s.stroke([(29, 22 + y), (30.4 + d, 17.6 + y)], 0.8, 0.5, GOLD)
    else:
        for side, sx in ((-1, 13), (1, 31)):
            hand = (sx + side * 6, 26 - 16 * cast + y)
            s.part(s.tube([(sx, 26 + y), hand], 3.2, 2.6), linen, **SOFT)
            s.glow(hand[0], hand[1] - 2, 9 * cast, glowc, 0.75)
            s.part(s.blob(hand[0], hand[1] - 2, 2.0, 2.0, seed=82), "#e0fff8", **DET)
    # nemes headdress
    hx, hy = 21, 12 + y
    s.part(s.poly([(hx - 10.6, hy + 9), (hx - 8.6, hy - 6), (hx, hy - 9.4), (hx + 8.6, hy - 6), (hx + 10.6, hy + 9),
                   (hx + 6, hy + 11), (hx - 6, hy + 11)]), GOLD, depth=0.25)
    for i in range(6):
        yy = hy - 6 + i * 2.8
        s.stroke([(hx - 9.6 + i * 0.2, yy), (hx - 6.0, yy + 0.6)], 0.9, 0.9, lapis)
        s.stroke([(hx + 6.0, yy + 0.6), (hx + 9.6 - i * 0.2, yy)], 0.9, 0.9, lapis)
    s.part(s.tube([(hx, hy - 9.0), (hx - 0.6, hy - 12.6), (hx - 2.4, hy - 13.0)], 1.4, 0.8), GOLD, **SOFT)  # uraeus
    # withered face, glowing eyes, false beard
    s.part(s.blob(hx - 0.6, hy + 1.6, 5.4, 6.6, seed=83), face)
    s.part(s.blob(hx - 3.0, hy + 0.6, 1.6, 1.4, seed=84), "#140a08", **DET)
    s.part(s.blob(hx + 1.6, hy + 0.6, 1.6, 1.4, seed=85), "#140a08", **DET)
    s.evil_eye(hx - 3.0, hy + 0.6, 1.0, 0.8, color=glowc, slit=False)
    s.evil_eye(hx + 1.6, hy + 0.6, 1.0, 0.8, color=glowc, slit=False)
    s.stroke([(hx - 2.4, hy + 4.6), (hx - 0.4, hy + 5.4), (hx + 1.4, hy + 4.6)], 0.5, 0.4)
    s.part(s.tube([(hx - 0.6, hy + 7.4), (hx - 0.6, hy + 11.6)], 2.0, 1.4), GOLD, **SOFT)
    s.brand(28.6, 40 + y, 1.2, 0.7)
    return s


def pharaoh():
    floating = [pharaoh_pose(wave_x=math.sin(i * 2 * math.pi / 10), bob=wave(10, i, 0, 1.5, 1.0)) for i in range(10)]
    cast = [pharaoh_pose(cast=ramp(5, i), bob=-ramp(5, i)) for i in range(5)]
    hurt = [pharaoh_pose(flash=fl) for fl in (True, False, True, True)]
    return floating + cast + hurt


# ============================================================================ Mothership (80x42)

def ufo_pose(lights=0.0, bob=0.0, hatch=0.0, flash=False):
    s = boss(80, 42, flash)
    hull, under, dome = "#5a6078", "#2a2c3e", "#9fe8c8"
    y = bob
    if hatch > 0:
        s.glow(40, 34 + y, 10 + hatch * 10, "#8fff6a", 0.4 + hatch * 0.4)
    # dome + pilot
    s.part(s.blob(40, 16 + y, 14.0, 11.0, seed=91, flat_bottom=22 + y), dome, alpha=190, halftone=False)
    s.part(s.blob(40, 16 + y, 7.4, 7.0, seed=92), "#8a9a7a")   # the pilot: a bulging brain-head
    for x0, y0, x1, y1 in ((35, 12, 38, 14), (42, 11, 45, 13.6), (38, 9, 40, 10.6)):
        s.stroke([(x0, y0 + y), (x1, y1 + y)], 0.4, 0.3, mix("#8a9a7a", "#3a2244", 0.5))
    for x, yy, r in ((36.4, 17, 1.4), (43.6, 17, 1.4), (40, 19.4, 1.0)):
        s.evil_eye(x, yy + y, r, r * 0.9, color="#d8f04a")
    s.gloss(33, 10 + y, 3.4, 1.4)
    # hull with ribs
    s.part(s.blob(40, 26 + y, 38.0, 7.6, seed=93, flat_bottom=31 + y), hull, depth=0.25)
    s.part(s.blob(40, 31 + y, 24.0, 4.4, seed=94), under)
    for i in range(9):
        x = 8 + i * 8
        s.stroke([(x, 21.6 + y + abs(x - 40) * 0.04), (x + (x - 40) * 0.08, 30 + y)], 0.6, 0.4,
                 mix(hull, "#1f1420", 0.5))
    for i in range(8):
        x = 9 + i * 8.9
        on = (int(lights) + i) % 3 == 0
        col = ("#f2c84b", "#ff5ad8", "#7fe0ff")[(i + int(lights)) % 3]
        s.part(s.blob(x, 27 + y, 1.3, 1.1, seed=i), col if on else mix(col, "#2a2c3e", 0.7), **DET)
        if on:
            s.glow(x, 27 + y, 4, col, 0.5)
    # the hatch opening underneath
    if hatch > 0:
        s.part(s.blob(40, 33.6 + y, 9 * hatch + 1, 2.4 * hatch + 0.4, seed=95), "#c8ff8a", **DET)
    s.brand(60, 23 + y, 1.5, 0.8)
    return s


def mothership():
    fly = [ufo_pose(lights=i * 4 / 8 * 2, bob=wave(8, i, 0, 1)) for i in range(8)]
    beam = [ufo_pose(hatch=ramp(4, i), lights=i) for i in range(4)]
    hurt = [ufo_pose(flash=fl) for fl in (True, False, True, True)]
    return fly + beam + hurt


# ============================================================================ Sky Dragon (176x80 plan, 704x320 on screen, faces RIGHT)

def dragon_pose(flap=30.0, jaw=0.0, flame=0.0, flash=False):
    s = boss(176, 80, flash, out_k=4, u=0.62)
    scale, belly, membrane = "#a8243a", "#e6a05a", "#5a1a2e"
    far = mix(membrane, "#1f1420", 0.35)
    tip_y = flap

    def wing(dx, col):
        sh = (100 + dx, 34)
        elbow = (78 + dx, (34 + tip_y) / 2 - 8)
        tip = (22 + dx, tip_y)
        pts = [sh, elbow, tip, (36 + dx, tip_y + 8 + (46 - tip_y) * 0.45), (50 + dx, 48), (64 + dx, 42), (78 + dx, 50),
               (92 + dx, 46)]
        s.part(s.poly(pts), col, depth=0.18)
        for f in (0.35, 0.6, 0.85):
            s.stroke([elbow, (tip[0] + (64 + dx - tip[0]) * f, tip_y + (46 - tip_y) * f)], 0.9, 0.4,
                     mix(col, "#1f1420", 0.5))
        s.part(s.tube([sh, elbow, tip], 3.6, 1.2), scale, **SOFT)

    wing(12, far)   # the far wing, behind
    # tail sweeping off to the left, barbed
    s.part(s.tube([(70, 50), (44, 58), (22, 54), (8, 44)], 13.0, 2.6), scale)
    s.part(s.poly([(9, 44), (1.4, 39.0), (3.0, 47.0)]), CURSE_RED, **SOFT)
    s.part(s.spikes(40, 64, 10, 14, 5, -math.pi * 0.62, -math.pi * 0.38, seed=101), BONE, **SOFT)
    # hind leg
    s.part(s.tube([(74, 54), (68, 64), (72, 72)], 11.0, 6.0), scale)
    for d in (-2.6, 0.0, 2.6):
        s.part(s.tube([(72 + d, 72), (74 + d * 1.4, 76.6)], 1.6, 0.4), BONE, **SOFT)
    # body
    s.part(s.blob(88, 45, 32.0, 18.0, seed=102), scale, depth=0.22)
    s.part(s.blob(90, 54, 24.0, 7.6, seed=103), belly, ink=False, outline=False, halftone=False)
    for x in range(72, 110, 6):
        s.stroke([(x, 48), (x + 1, 60)], 0.6, 0.4, mix(belly, "#3a2244", 0.45))
    s.part(s.spikes(88, 45, 16, 23.0, 8, -math.pi * 0.86, -math.pi * 0.2, seed=104), BONE, **SOFT)
    # fore leg
    s.part(s.tube([(108, 52), (112, 64), (118, 70)], 10.0, 5.4), scale)
    for d in (-2.4, 0.0, 2.4):
        s.part(s.tube([(118 + d, 70), (122 + d, 74.6)], 1.3, 0.4), BONE, **SOFT)
    # neck + head
    s.part(s.tube([(106, 40), (126, 32), (142, 26)], 18.0, 11.0), scale)
    s.part(s.spikes(126, 32, 4, 9, 4, -math.pi * 0.85, -math.pi * 0.45, seed=105), BONE, **SOFT)
    hx, hy = 151, 24
    s.part(s.poly([(hx - 4, hy + 4), (hx + 18, hy + 3 + jaw * 0.8), (hx + 16, hy + 7 + jaw * 1.2), (hx - 2, hy + 9)]),
           scale)                                                                          # lower jaw
    if jaw > 0:
        s.part(s.poly([(hx + 1, hy + 3), (hx + 16, hy + 2.6), (hx + 15, hy + 3 + jaw * 0.9), (hx + 1, hy + 6)]),
               "#2a0a14", **DET)
    s.part(s.blob(hx, hy, 12.0, 8.6, seed=106), scale)
    s.part(s.poly([(hx + 6, hy - 4), (hx + 20, hy), (hx + 19, hy + 3.4), (hx + 6, hy + 4)]), scale)  # snout
    s.teeth(hx + 6, hx + 18, hy + 3.2, 5, 2.2)
    if jaw > 0:
        s.teeth(hx + 5, hx + 16, hy + 3 + jaw * 1.0, 4, 2.0, down=False)
    for side in (0, 1):  # swept-back horns
        b = (hx - 4 + side * 4, hy - 5)
        s.part(s.tube([b, (b[0] - 8, b[1] - 8), (b[0] - 18 + side * 3, b[1] - 10)], 3.2, 0.6), BONE, **SOFT)
    s.part(s.blob(hx + 18, hy - 0.4, 0.8, 0.7, seed=107), "#2a0a14", **DET)  # nostril
    s.part(s.blob(hx + 2.6, hy - 2.6, 3.0, 2.0, seed=108), "#1f1420", **DET)
    s.evil_eye(hx + 3.0, hy - 2.6, 2.2, 1.5, color="#ffd23a")
    s.stroke([(hx - 2.0, hy - 6.4), (hx + 7.0, hy - 3.6)], 1.2, 0.6)
    if flame > 0:
        fx, fy = 170.4, hy + 3.6 + jaw * 0.4
        s.glow(fx, fy, 10 + flame * 5, "#ff7a2a", 0.85)
        s.part(s.blob(fx, fy, 2.6 + flame * 1.2, 2.0 + flame * 0.9, seed=109), "#ffb43a", **DET)
        s.part(s.blob(fx + 0.6, fy, 1.2 + flame * 0.6, 1.0 + flame * 0.4, seed=110), "#fff1c8", **DET)
    wing(0, membrane)   # the near wing, over the body
    s.brand(80, 40, 2.6, 1.2)
    return s


def sky_dragon():
    fly = [dragon_pose(flap=wave(12, i, 4, 52, math.pi)) for i in range(12)]
    breath = [dragon_pose(flap=wave(6, i, 14, 26), jaw=6, flame=wave(6, i, 0, 2.5)) for i in range(6)]
    hurt = [dragon_pose(flash=True, flap=30), dragon_pose(flash=False, flap=28)]
    return fly + breath + hurt


# ============================================================================ King Clucksworth (88x96, faces LEFT)

def chicken_pose(step=0.0, peck=0.0, flap=0.0, squash=0.0, lay=0.0, dazed=-1.0, flash=False, bob=0.0):
    s = boss(88, 96, flash)
    white, white_d, leg, comb = "#f6f1e4", "#d8cdb6", "#f0a03a", "#e8343a"
    cape, cape_d = "#b8243a", "#7a1426"
    sq = squash * 8
    by = 54 + bob + sq * 0.6
    for lx, ph in ((52, -1), (36, 1)):  # legs (far one first) with three toes and a spur
        off = step * ph
        s.part(s.tube([(lx, by + 12), (lx + off * 0.4, by + 26), (lx + off, 87)], 4.6, 3.6), leg, depth=0.2)
        for tx in (-7, 0, 6):
            s.part(s.tube([(lx + off, 87), (lx + off + tx, 92.6)], 1.8, 1.0), leg, **SOFT)
        s.part(s.tube([(lx + off + 2, 82), (lx + off + 8, 84)], 1.2, 0.4), "#d88a2a", **SOFT)
    for i, (tx, ty) in enumerate(((70, 10), (78, 14), (84, 22), (86, 32), (82, 42))):  # the tail fan
        tip = (tx + flap * 2, ty - flap * 3 + sq)
        s.part(s.tube([(64, by - 2), tip], 5.0, 2.6), white if i % 2 == 0 else white_d, depth=0.18)
        s.part(s.blob(tip[0] + 1, tip[1] + 1, 2.6, 2.6, seed=200 + i), GOLD, **SOFT)
    s.part(s.poly([(26, by - 22), (64, by - 18 + sq), (70, by + 16), (40, by + 20)]), cape_d)  # the cape
    s.part(s.poly([(28, by - 22), (62, by - 18 + sq), (66, by + 12), (38, by + 16)]), cape)
    s.part(s.blob(41, by - 23 + sq * 0.3, 16, 3.6, seed=210), "#fbf8ee", **SOFT)
    for x in range(30, 54, 6):
        s.part(s.blob(x, by - 23 + sq * 0.3, 0.7, 1.0, seed=211 + x), "#1a1018", **DET)
    s.part(s.blob(44, by, 30, 24 - sq, seed=220), white, depth=0.26)  # the chest
    s.part(s.blob(42, by + 10 - sq * 0.5, 22, 11 - sq * 0.5, seed=221), white_d, **SOFT)
    for x in (30, 38, 46):
        s.stroke([(x, by + 2), (x - 3, by + 9)], 0.5, 0.2, "#b8ab92")
    wy = by - 4 - flap * 14  # the near wing
    s.part(s.poly([(40, by - 8), (66, wy - 6), (72, wy + 6), (60, by + 12), (42, by + 10)]), white_d)
    for k in range(3):
        s.stroke([(48 + k * 7, by + 8), (64 + k * 3, wy + k * 3)], 0.5, 0.25, "#a89a80")
    if lay > 0.0:
        s.part(s.blob(58, 86 - lay * 4, 7, 9, seed=230), "#f4e6c8")
        s.gloss(56, 83 - lay * 4, 1.6, 2.4)
    hx, hy = 20 - peck * 6, 26 + peck * 18 + bob + sq  # neck and head (a peck lunges down more than out: in the frame)
    s.part(s.tube([(34, by - 14), (hx + 8, hy + 6)], 9.0, 7.0), white, **SOFT)
    s.part(s.blob(hx + 4, hy, 13, 12.4, seed=240), white)
    for i, (cx, cy) in enumerate(((hx - 2, hy - 12), (hx + 4, hy - 15), (hx + 10, hy - 12))):
        s.part(s.blob(cx, cy, 4.2 - i * 0.4, 4.4 - i * 0.4, seed=241 + i), comb, **SOFT)
    crown(s, hx + 4, hy - 17, 16, 9, tilt=-0.08)
    s.part(s.poly([(hx - 8, hy), (hx - 20, hy + 3), (hx - 8, hy + 6)]), leg)
    s.part(s.blob(hx - 5, hy + 11, 3.5, 5, seed=245), comb, **SOFT)
    if dazed >= 0:
        s.x_eye(hx - 2, hy - 2, 2.4, 0.8)
        stars(s, hx + 4, hy - 30, 12, 3, dazed)
    else:
        s.evil_eye(hx - 2, hy - 2, 2.6, 2.4, color="#e8a020")
        s.stroke([(hx - 7, hy - 7), (hx + 2, hy - 5)], 1.0, 0.6)
    return s


def king_chicken():
    strut = [chicken_pose(step=3 * math.sin(i * 2 * math.pi / 8), peck=0.15 * max(0.0, math.sin(i * 2 * math.pi / 8)),
                          bob=abs(math.sin(i * 2 * math.pi / 8)) * -1.2) for i in range(8)]
    peck = [chicken_pose(step=4 * math.sin(i * 2 * math.pi / 6), peck=0.5 + 0.5 * abs(math.sin(i * 2 * math.pi / 6)),
                         bob=abs(math.sin(i * 2 * math.pi / 6)) * -1.5) for i in range(6)]
    flap = [chicken_pose(flap=wave(6, i, 0.0, 1.0), bob=-wave(6, i, 0.0, 2.0)) for i in range(6)]
    slam = [chicken_pose(squash=q) for q in (1.0, 0.6, 0.2)]
    lay = [chicken_pose(lay=ramp(4, i), squash=0.3 * ramp(4, i)) for i in range(4)]
    dazed = [chicken_pose(dazed=i * 2 * math.pi / 8, squash=0.2) for i in range(8)]
    hurt = [chicken_pose(flash=fl, flap=0.3) for fl in (True, False, True, True)]
    return strut + peck + flap + slam + lay + dazed + hurt


# name -> function returning the list of Sprites (all frames, in sheet order)
BOSSES = {
    "blob_king": blob_king, "frost_golem": frost_golem, "phantom_king": phantom_king,
    "skeleton_king": skeleton_king, "el_toro": el_toro, "captain": captain, "pharaoh": pharaoh,
    "mothership": mothership, "sky_dragon": sky_dragon, "king_chicken": king_chicken,
}
