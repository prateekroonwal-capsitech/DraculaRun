"""Author the villager's animation clips in Blender and export them (in place, no root motion).

    blender -b --factory-startup -P tools/villager/villager_anim.py -- game/assets/models/villager/villager.glb <anims.glb>
    python tools/dracula/splice_anims.py game/assets/models/villager/villager.glb <anims.glb>

Poses are written in the model's own space: +X his left, +Y up, +Z in front of him; metres and
degrees. Feet, knees and elbows are solved (two-bone IK), so planted feet stay put. The walk and
run are authored at WALK_SPEED / RUN_SPEED: keep VillagerController.walk_clip_speed /
run_clip_speed equal to them, or the feet slide.
"""
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 30
WALK_SPEED, WALK_TIME, WALK_STANCE = 1.4, 27 / FPS, 0.6
RUN_SPEED, RUN_TIME, RUN_STANCE = 4.4, 17 / FPS, 0.34

HIPS, THIGH, LEG = Vector((0, 0.9, 0)), Vector((0.1, -0.02, 0)), 0.4
ANKLE = 0.08                 # ankle height of a flat foot
HEEL, BALL = -0.06, 0.10     # where the foot rolls, ahead of the ankle
FORK_BUTT = 0.62             # from the grip down to the butt of the pitchfork
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def rot(e):
    """(pitch, yaw, roll) in degrees: + leans forward, + turns to his left, + leans to his right."""
    p, y, r = (math.radians(v) for v in e)
    return Quaternion(Y, y) @ Quaternion(X, p) @ Quaternion(Z, r)


def frame(d, hinge):
    d = d.normalized()
    h = (hinge - d * hinge.dot(d)).normalized()
    return Matrix((d, h, d.cross(h))).transposed()


def aim(rest, d, hinge):
    return (frame(d, hinge) @ frame(rest, X).transposed()).to_quaternion()


def two_bone(root, target, a, b, pole):
    """Directions of both bones so the chain reaches `target`, its joint toward `pole`."""
    v = target - root
    n = min(max(v.length, abs(a - b) + 0.01), (a + b) * 0.999)
    u = v.normalized()
    k = (a * a + n * n - b * b) / (2 * a * n)
    side = (pole - u * pole.dot(u)).normalized()
    joint = u * (a * k) + side * (a * math.sqrt(max(0.0, 1 - k * k)))
    return joint, u * n - joint


# ── One pose ────────────────────────────────────────────────────────────────

BASE = dict(
    hip=(0, -0.014, 0), hipr=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0),
    fl=(0.11, ANKLE, 0, 0, 8), fr=(-0.11, ANKLE, 0, 0, -8),   # ankle x y z, pitch, yaw
    hl=(0.06, -0.3, 0.25), hr=(-0.12, -0.42, 0.06),           # hands, from the shoulder, in the chest's frame
    fork=(0, 0, 0, 0), lan=(0, 0),                            # pitch yaw roll + 1 = butt on the ground; lantern swing
    knee=(0, 0), elbow=(-0.8,),                               # 1 = knee points up (lying, sitting); elbow pole behind him
    forkat=(0, 0, 0, 0), lanat=(0, 0, 0, 0),                  # 1 + x y z: let go of it, it lies there
)


def pose(**kw):
    p = dict(BASE)
    p.update(kw)
    return p


def solve(p):
    """Local bone rotations (quaternions) and the two moving offsets of a pose."""
    q, off = {}, {"Hips": Vector(p["hip"])}
    hips = rot(p["hipr"])
    q["Hips"] = hips
    for n in ("spine", "chest", "neck", "head"):
        q[n.capitalize()] = rot(p[n])
    hp = HIPS + Vector(p["hip"])
    chest = hips @ q["Spine"] @ q["Chest"]
    cp = hp + hips @ Vector((0, 0.12, 0)) + hips @ q["Spine"] @ Vector((0, 0.2, 0))
    reach = 0.0
    for side, s in (("L", 1), ("R", -1)):
        x, y, z, pitch, yaw = p["f" + side.lower()]
        root = hp + hips @ Vector((s * THIGH.x, THIGH.y, 0))
        pole = (rot((0, yaw, 0)) @ Z).lerp(Y + X * (0.35 * s), p["knee"][0 if s > 0 else 1])
        d1, d2 = two_bone(root, Vector((x, y, z)), LEG, LEG, pole)
        reach = max(reach, (Vector((x, y, z)) - root).length - 0.8)
        thigh, shin = aim(-Y, d1, pole.cross(d1)), aim(-Y, d2, pole.cross(d1))
        q["Thigh_" + side] = hips.inverted() @ thigh
        q["Shin_" + side] = thigh.inverted() @ shin
        q["Foot_" + side] = shin.inverted() @ rot((pitch, yaw, 0))
        # arm
        shoulder = cp + chest @ Vector((s * 0.215, 0.18, 0))
        hand = shoulder + chest @ Vector(p["h" + side.lower()])
        r1, r2 = Vector((s * 0.02, -0.25, 0)), Vector((s * 0.005, -0.22, 0))
        pole = chest @ Vector((s * 0.55, -0.35, p["elbow"][0]))
        d1, d2 = two_bone(shoulder, hand, r1.length, r2.length, pole)
        hinge = d1.cross(pole)
        upper, fore = aim(r1, d1, hinge), aim(r2, d2, hinge)
        q["UpperArm_" + side] = chest.inverted() @ upper
        q["Forearm_" + side] = upper.inverted() @ fore
        q["Hand_" + side] = Quaternion()
        wrist = shoulder + d1 + d2
        if side == "L":
            fork = rot(p["fork"][:3])
            q["Pitchfork"] = fore.inverted() @ fork
            grip = wrist + fore @ Vector((0, -0.05, 0))
            shaft = fork @ Y
            slide = p["fork"][3] * (FORK_BUTT - grip.y / max(shaft.y, 0.3))
            at = Vector(p["forkat"][1:]) - grip
            off["Pitchfork"] = fore.inverted() @ (shaft * slide).lerp(at, p["forkat"][0])
        else:
            q["Lantern"] = fore.inverted() @ rot((p["lan"][0], 0, p["lan"][1]))
            at = Vector(p["lanat"][1:]) - (wrist + fore @ Vector((0, -0.06, 0)))
            off["Lantern"] = fore.inverted() @ (at * p["lanat"][0])
    return q, off, reach


# ── Walk / run ──────────────────────────────────────────────────────────────

def smooth(u):
    u = min(max(u, 0.0), 1.0)
    return u * u * (3 - 2 * u)


def foot(p, speed, time, stance, front, heel, toe, lift, mid):
    """Ankle (y, z) and pitch at cycle phase p (0 = this foot lands `front` m ahead)."""
    def planted(u):
        z = front - speed * time * stance * u
        pitch = -heel * (1 - smooth(u / 0.22)) + toe * smooth((u - 0.5) / 0.5)
        pivot = HEEL if pitch < 0 else BALL
        a = math.radians(pitch)
        return (pivot * 0 + (ANKLE * math.cos(a) + (pivot * math.sin(a))),
                z + pivot + (ANKLE * math.sin(a) - pivot * math.cos(a)), pitch)
    p %= 1.0
    if p < stance:
        return planted(p / stance)
    u = (p - stance) / (1 - stance)
    y0, z0, a0 = planted(1.0)
    y1, z1, a1 = planted(0.0)
    m = -speed * time * (1 - stance) * 0.55          # leaves and lands moving with the ground
    h = u * u * (3 - 2 * u)
    z = z0 + (z1 - z0) * h + m * (u * (1 - u) ** 2 - u * u * (1 - u))
    y = y0 + (y1 - y0) * h + lift * math.sin(math.pi * u ** 0.8)
    pitch = a0 + (a1 - a0) * smooth(u) + mid * math.sin(math.pi * u) ** 2
    return y, z, pitch


def walk(t):
    p = t / WALK_TIME
    w = lambda k, ph: math.cos(2 * math.pi * k * (p - ph))
    out = {}
    for key, s, ph in (("fl", 1, 0.0), ("fr", -1, 0.5)):
        y, z, pitch = foot(p + ph, WALK_SPEED, WALK_TIME, WALK_STANCE, 0.33, 22, 42, 0.07, 6)
        out[key] = (s * 0.085, y, z, pitch, s * 7)
    return pose(
        hip=(0.022 * w(1, 0.3), -0.044 + 0.02 * w(2, 0.32), 0), hipr=(3, -7 * w(1, 0.02), 2.5 * w(1, 0.2)),
        spine=(2, 4 * w(1, 0.04), -2 * w(1, 0.2)), chest=(1, 8 * w(1, 0.06), -1.5 * w(1, 0.2)),
        neck=(-1, -3 * w(1, 0.06), 0), head=(-4 + 1.2 * w(2, 0.4), -2 * w(1, 0.08), 0),
        hl=(0.03, -0.21 + 0.012 * w(2, 0.4), 0.22 - 0.02 * w(1, 0.05)),     # pitchfork over the shoulder
        fork=(-33 + 2 * w(2, 0.45), 3 * w(1, 0.06), -3 + 1.5 * w(1, 0.25), 0),
        hr=(-0.13, -0.4, 0.1 + 0.13 * w(1, 0.05)), lan=(14 * w(1, 0.25), 4 * w(1, 0.4)), **out)


def run(t):
    p = t / RUN_TIME
    w = lambda k, ph: math.cos(2 * math.pi * k * (p - ph))
    out = {}
    for key, s, ph in (("fl", 1, 0.0), ("fr", -1, 0.5)):
        y, z, pitch = foot(p + ph, RUN_SPEED, RUN_TIME, RUN_STANCE, 0.3, 8, 55, 0.3, 25)
        out[key] = (s * 0.075, y, z, pitch, s * 4)
    return pose(
        hip=(0.015 * w(1, 0.17), -0.075 - 0.04 * w(2, 0.15), 0), hipr=(9, -11 * w(1, 0), 4 * w(1, 0.14)),
        spine=(6, 6 * w(1, 0.02), -3 * w(1, 0.14)), chest=(5, 11 * w(1, 0.03), -2 * w(1, 0.14)),
        neck=(-6, -4 * w(1, 0.03), 0), head=(-12 + 2 * w(2, 0.25), -2 * w(1, 0.05), 0),
        hl=(0.05, -0.27 + 0.02 * w(2, 0.3), 0.18 - 0.07 * w(1, 0)),         # pitchfork levelled at him
        fork=(76 + 4 * w(2, 0.3), -4 + 4 * w(1, 0.03), 0, 0),
        hr=(-0.12 - 0.02 * w(1, 0), -0.24 + 0.1 * w(1, 0), 0.14 + 0.24 * w(1, 0)), lan=(28 * w(1, 0.27), 8 * w(1, 0.45)), **out)


# ── Posed clips ─────────────────────────────────────────────────────────────

PLANT = dict(hl=(0.09, -0.24, 0.24), fork=(0, 0, 2, 1))     # standing, fork butt on the ground
STAND = pose(spine=(1, 0, 0), chest=(1, 0, 0), fl=(0.13, ANKLE, 0.04, 0, 12), fr=(-0.12, ANKLE, -0.03, 0, -14), **PLANT)


def keyed(keys):
    """Smooth, non-overshooting curve through {time: pose} (monotone cubic)."""
    times = sorted(keys)

    def at(t):
        t = min(max(t, times[0]), times[-1])
        i = max(k for k in range(len(times)) if times[k] <= t)
        if i == len(times) - 1:
            return keys[times[i]]
        t0, t1 = times[i], times[i + 1]
        h, u, out = t1 - t0, (t - t0) / (t1 - t0), {}
        for name in BASE:
            vals = []
            for c in range(len(BASE[name])):
                g = lambda k: keys[times[k]][name][c]

                def tangent(k):
                    if k == 0 or k == len(times) - 1:
                        return 0.0
                    a = (g(k) - g(k - 1)) / (times[k] - times[k - 1])
                    b = (g(k + 1) - g(k)) / (times[k + 1] - times[k])
                    return 0.0 if a * b <= 0 else 2 * a * b / (a + b)
                m0, m1 = tangent(i) * h, tangent(i + 1) * h
                a, b = g(i), g(i + 1)
                vals.append((2 * u ** 3 - 3 * u ** 2 + 1) * a + (u ** 3 - 2 * u * u + u) * m0 + (3 * u * u - 2 * u ** 3) * b + (u ** 3 - u * u) * m1)
            out[name] = tuple(vals)
        return out
    return at


def add(p, **kw):
    """Pose p with the given channels added on."""
    p = dict(p)
    for k, v in kw.items():
        p[k] = tuple(a + b for a, b in zip(p[k], v))
    return p


def idle(t):
    w = lambda k, ph=0.0: math.sin(2 * math.pi * (k * t / 3.0 - ph))
    return add(STAND, hip=(0.018 * w(1), -0.004 - 0.004 * w(2, 0.1), 0), hipr=(0, 1.5 * w(1), -1.2 * w(1)),
               spine=(0.6 * w(2), 0, 0.8 * w(1)), chest=(-1.5 * w(2), 1.5 * w(1, 0.08), 0), head=(1.2 * w(2, 0.15), 5 * w(1, 0.12), 1.5 * w(1, 0.1)),
               hl=(0, 0.004 * w(2), 0), hr=(0, 0.006 * w(2), 0), lan=(2.5 * w(1, 0.2), 2 * w(1, 0.35)))


LIFT = dict(hr=(-0.1, 0.02, 0.36))      # lantern held up to see by
_look = add(pose(**{**STAND, **LIFT}), hip=(0, -0.02, 0.02), chest=(4, 0, 0))
_left = add(_look, hip=(0.02, 0, 0), hipr=(0, 10, 0), spine=(2, 12, 0), chest=(0, 14, 0), neck=(2, 10, 0), head=(4, 22, 3), hr=(0.12, 0.05, 0.02), lan=(0, 7))
_right = add(_look, hip=(-0.02, 0, 0), hipr=(0, -10, 0), spine=(2, -12, 0), chest=(0, -14, 0), neck=(2, -10, 0), head=(4, -22, -3), hr=(-0.06, 0.03, -0.02), lan=(0, -7))
look_around = keyed({0: _look, 0.75: _left, 1.1: add(_left, head=(-2, 3, 0), lan=(3, -5)), 1.6: add(_left, head=(2, -2, 0)),
                     2.5: _right, 2.85: add(_right, head=(-2, -3, 0), lan=(-3, 5)), 3.35: add(_right, head=(2, 2, 0)), 4.0: _look})


# Bitten: he faints backwards, lies breathing on his back, then sits up, kneels and stands.
_FORK, _LAN = (0.5, 0.03, 0.12), (-0.5, 0.21, 0.22)         # where the pitchfork and lantern land


def down(fork_down, lan_down, **kw):
    """A pose with the pitchfork / lantern in hand (0) or on the ground (1)."""
    return pose(**{**dict(fork=(90, 14, 0, 1) if fork_down else STAND["fork"]), **kw,
                   "forkat": (fork_down, *_FORK), "lanat": (lan_down, *_LAN)})


LIE = down(1, 1, hip=(0, -0.775, 0.06), hipr=(-88, 0, 0), spine=(1, 0, 0), chest=(1, 2, 2), neck=(4, -6, 4), head=(3, -24, 8),
           fl=(0.17, 0.075, 0.86, -62, 30), fr=(-0.2, 0.08, 0.62, -22, -28), knee=(0.6, 0.8),
           hl=(0.28, -0.32, -0.06), hr=(-0.3, 0.06, -0.06), elbow=(0.0,))
_stand = down(0, 0, **{k: STAND[k] for k in BASE if k not in ("forkat", "lanat")})
_sit = down(1, 1, hip=(0, -0.775, 0.06), hipr=(-24, 0, 0), spine=(16, 0, 0), chest=(14, 0, 0), neck=(6, 0, 0), head=(8, -6, 0),
            fl=(0.16, 0.08, 0.64, -35, 18), fr=(-0.15, ANKLE, 0.44, 0, -12), knee=(0.9, 1), hl=(0.18, -0.4, -0.2), hr=(-0.16, -0.4, -0.16))
bitten = keyed({
    0: _stand,
    0.13: add(_stand, hip=(0, -0.01, 0.06), spine=(-7, 0, 0), chest=(-12, 4, 0), neck=(-10, 0, 0), head=(-18, -8, -4), hr=(-0.08, 0.2, 0.2), lan=(-20, 0)),
    0.4: add(_stand, hip=(0, -0.05, 0.02), hipr=(0, 0, 2), chest=(5, -8, -3), neck=(0, 0, -8), head=(4, -14, -12), hr=(0.26, 0.48, 0.04), lanat=(1, 0, 0, 0)),
    0.68: add(down(0.35, 1, **{k: STAND[k] for k in ("fl", "fr", "hl", "fork")}), hip=(0.04, -0.25, -0.06), hipr=(-4, 4, 4), spine=(8, 0, -3), chest=(10, 0, -4), neck=(8, 0, -6), head=(14, -6, -8),
              fork=(30, 5, 12, 0), hr=(0.24, 0.43, 0.04)),
    0.98: down(1, 1, hip=(0.02, -0.6, -0.12), hipr=(-22, 2, 2), spine=(14, 0, 0), chest=(10, 0, 0), neck=(6, 0, -4), head=(10, -8, -6),
               fl=(0.15, ANKLE, 0.22, -8, 16), fr=(-0.15, ANKLE, 0.18, -4, -18), knee=(0.4, 0.4), hl=(0.22, -0.36, -0.1), hr=(0, -0.2, 0.22)),
    1.2: down(1, 1, hip=(0, -0.77, 0), hipr=(-50, 0, 0), spine=(8, 0, 0), chest=(6, 0, 0), neck=(8, 0, 0), head=(12, -6, 0),
              fl=(0.16, 0.09, 0.62, -30, 22), fr=(-0.17, ANKLE, 0.5, -8, -20), knee=(1, 1), hl=(0.26, -0.32, -0.1), hr=(-0.16, -0.14, 0.18), elbow=(-0.4,)),
    1.42: add(LIE, hip=(0, 0, -0.02), neck=(-4, 4, -4), head=(-6, 20, -8), fl=(0, 0.04, -0.06, 8, 0), hl=(0, 0, 0.04), hr=(0, 0, 0.1)),
    1.52: add(LIE, hip=(0, 0.012, 0), neck=(3, 3, 0), head=(4, 12, -4), hr=(0, 0, 0.02)),
    1.75: LIE, 1.9: LIE,
})


def lying(t):
    b = 1 - math.cos(2 * math.pi * t / 4.0)          # out cold, breathing slowly
    return add(LIE, chest=(-1.6 * b, 0, 0), spine=(0.8 * b, 0, 0), head=(0.8 * b, 1.5 * b, 0), hl=(0, 0.004 * b, 0))


get_up = keyed({
    0: LIE,
    0.35: add(LIE, neck=(8, 3, 0), head=(8, 10, -6), fr=(0, 0, -0.08, 12, 8), hr=(0.06, -0.2, 0.02)),
    0.9: _sit,
    1.15: add(_sit, hipr=(6, 0, 0), chest=(5, 0, 0), head=(8, 10, 5), hr=(0.2, 0.36, 0.28)),      # a hand to his sore neck
    1.6: down(1, 1, hip=(0, -0.6, 0.14), hipr=(14, 0, -4), spine=(18, 0, 0), chest=(12, 0, 0), neck=(-4, 0, 0), head=(-8, 4, 0),
              fl=(0.17, ANKLE, 0.4, 0, 14), fr=(-0.2, 0.13, 0.1, 40, -20), knee=(0.5, 0.2), hl=(0.18, -0.4, 0.1), hr=(-0.14, -0.41, 0.14)),
    2.0: down(0, 1, hip=(0, -0.44, 0.07), hipr=(12, 0, -4), spine=(14, 0, -6), chest=(10, -8, -6), neck=(-4, 4, 0), head=(-6, 8, 0),
              fl=(0.15, ANKLE, 0.36, 0, 12), fr=(-0.13, 0.11, -0.27, 65, -8), hl=(0.1, -0.22, 0.3), fork=(4, 0, 3, 1), hr=(-0.14, -0.44, 0.12)),
    2.15: add(down(0, 0, hip=(0, -0.42, 0.07), hipr=(13, 0, -2), spine=(12, 0, -2), chest=(9, 0, 0), head=(-8, 0, 0),
              fl=(0.15, ANKLE, 0.36, 0, 12), fr=(-0.13, 0.11, -0.27, 65, -8), hl=(0.1, -0.22, 0.3), fork=(4, 0, 3, 1), hr=(-0.13, -0.42, 0.1)), lan=(8, 0)),
    2.6: add(_stand, hip=(0, -0.13, 0.12), hipr=(16, 0, 0), spine=(8, 0, 0), chest=(6, 0, 0), head=(-8, 0, 0), fl=(0, 0, 0.2, 0, 0), fr=(0, 0.06, -0.1, 25, 0), fork=(3, 0, 0, 0), lan=(-10, 0)),
    2.95: add(_stand, hip=(0, -0.02, 0.01), chest=(4, 0, 0), head=(8, -18, 0), fl=(0, 0.02, 0.04, 0, 0), lan=(6, 4)),
    3.15: add(_stand, head=(6, 16, 0), lan=(-3, -3)), 3.5: _stand,
})

# Guard: side on, weight low, fork levelled, lantern high.
GUARD = pose(hip=(0, -0.1, -0.03), hipr=(4, -22, 0), spine=(5, -6, 0), chest=(5, 0, 0), neck=(0, 12, 0), head=(-4, 16, 0),
             fl=(0.16, ANKLE, -0.24, 0, 35), fr=(-0.14, ANKLE, 0.24, 0, -8),
             hl=(0.05, -0.28, 0.1), fork=(84, 0, 0, 0), hr=(-0.16, 0.06, 0.34), lan=(4, 0))
alert = keyed({
    0: pose(**{**STAND, "hl": (0.03, -0.21, 0.22), "fork": (-25, 0, 0, 0)}),
    0.1: pose(hip=(0, -0.09, 0.01), spine=(8, 0, 0), chest=(6, 0, 0), head=(8, 0, 0), fl=STAND["fl"], fr=STAND["fr"], hl=(0.03, -0.24, 0.2), fork=(-30, 0, 0, 0), hr=(-0.14, -0.42, -0.02), lan=(-12, 0)),
    0.27: pose(hip=(0, 0.02, -0.1), hipr=(-6, -12, 0), spine=(-6, -4, 0), chest=(-9, 0, 0), neck=(-2, 6, 0), head=(-8, 8, 0),
               fl=(0.16, 0.16, -0.22, 25, 25), fr=(-0.14, 0.14, 0.12, -12, -8), hl=(0.14, -0.12, 0.24), fork=(18, 0, -14, 0), hr=(-0.3, 0.12, 0.22), lan=(26, -10)),
    0.42: add(GUARD, hip=(0, -0.05, -0.02), spine=(4, 0, 0), head=(6, 0, 0), fork=(10, 0, 0, 0), hr=(0, -0.04, 0), lan=(-18, 6)),
    0.58: add(GUARD, hip=(0, 0.015, 0), fork=(-4, 0, 0, 0), lan=(9, -3)),
    0.9: GUARD,
})

# The pitchfork thrust: hit at 0.45 s (VillagerController.attack_hit_time); then he gapes up at the bats.
_wind = pose(hip=(0.02, -0.12, -0.15), hipr=(2, 28, 0), spine=(0, 12, 0), chest=(-2, 16, 0), neck=(2, -18, 0), head=(2, -28, 0),
             fl=(0.17, ANKLE, -0.3, 0, 40), fr=(-0.13, ANKLE, 0.2, 0, -4),
             hl=(0.1, -0.2, -0.2), fork=(86, -2, 0, 0), hr=(-0.12, -0.04, 0.4), lan=(-14, 0))
_hit = pose(hip=(-0.02, -0.21, 0.25), hipr=(16, -30, 0), spine=(10, -14, 0), chest=(8, -18, 0), neck=(-8, 18, 0), head=(-14, 28, 0),
            fl=(0.16, 0.15, -0.29, 45, 18), fr=(-0.12, ANKLE, 0.58, 0, -2),
            hl=(0.38, -0.14, 0.22), fork=(91, -3, 0, 0), hr=(-0.26, -0.22, -0.28), lan=(38, 0))
_gape = pose(hip=(0, -0.05, 0.22), hipr=(-4, -6, 0), spine=(-5, 0, 0), chest=(-7, -4, 0), neck=(-12, 2, 0), head=(-20, 4, 0),
             fl=(0.15, ANKLE, 0.0, 0, 16), fr=(-0.13, ANKLE, 0.5, 0, -10),
             hl=(0.08, -0.2, 0.28), fork=(28, 4, -8, 0), hr=(-0.24, -0.1, 0.26), lan=(6, 0))
attack = keyed({
    0: GUARD,
    0.22: _wind, 0.3: add(_wind, hip=(0, -0.01, -0.015), hl=(0, 0, -0.02)),
    0.37: add(_wind, hip=(-0.01, 0, 0.22), hipr=(6, -20, 0), chest=(4, -14, 0), head=(-6, 20, 0), fr=(0, 0.1, 0.26, -12, 0), fl=(0, 0.03, 0, 14, 0), hl=(0.12, 0.04, 0.22)),
    0.45: _hit, 0.5: add(_hit, hip=(0, -0.015, 0.03), spine=(2, 0, 0)), 0.66: add(_hit, hip=(0, 0.02, -0.02), spine=(-3, 0, 0), lan=(-50, 0)),
    0.85: add(_gape, hip=(0, -0.05, 0.02), spine=(10, 0, 0), head=(16, 0, 0), fl=(0, 0.05, -0.14, 18, 0), fork=(30, 0, 0, 0), lan=(-16, 0)),
    1.1: _gape, 1.3: add(_gape, head=(-2, -14, 0), neck=(0, -4, 0), lan=(-4, 0)), 1.6: add(_gape, hip=(0, -0.006, 0), head=(-4, 12, 0), neck=(0, 4, 0)),
})

CLIPS = {"Idle": (idle, 3.0), "Walk": (walk, WALK_TIME), "Run": (run, RUN_TIME), "LookAround": (look_around, 4.0),
         "Alert": (alert, 0.9), "Attack": (attack, 1.6), "Bitten": (bitten, 1.9), "Lying": (lying, 4.0), "GetUp": (get_up, 3.5)}


def main():
    src, out = sys.argv[sys.argv.index("--") + 1:][:2]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=src, bone_heuristic="BLENDER")   # bones keep the file's own axes
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.animation_data_clear()
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    arm.animation_data_create()
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    for name, (fn, length) in CLIPS.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        arm.animation_data.action = action
        last, worst = {}, 0.0
        for f in range(round(length * FPS) + 1):
            q, off, reach = solve(fn(f / FPS))
            worst = max(worst, reach)
            q["Neck"] = q["Neck"] @ rot((0.6 * math.sin(math.pi * f / round(length * FPS)), 0, 0))
            for bone, v in q.items():
                if bone in last and last[bone].dot(v) < 0:
                    v = -v
                last[bone] = v
                pb = arm.pose.bones[bone]
                pb.rotation_quaternion = v
                pb.keyframe_insert("rotation_quaternion", frame=f)
            # Every clip must move every channel a little: splicing and Godot drop the still ones, and a
            # dropped channel keeps the last clip's value (the pitchfork would hang off his hand).
            still = 0.006 * math.sin(math.pi * f / round(length * FPS))
            off["Pitchfork"].y += still
            off["Lantern"].y += still
            for bone, v in off.items():
                pb = arm.pose.bones[bone]
                pb.location = v
                pb.keyframe_insert("location", frame=f)
        print("CLIP %s %d frames, leg overreach %.3f m" % (name, f, max(worst, 0)))
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        arm.animation_data.action = None
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_optimize_animation_size=False, export_frame_range=False)


if __name__ == "__main__":
    main()
