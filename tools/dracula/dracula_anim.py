"""Dracula locomotion clips (Idle, Walk, Run) for dracula.glb, built procedurally in Blender.

Run inside Blender with dracula.glb imported (armature object named "Armature"):
    exec(open(r"<repo>/tools/dracula/dracula_anim.py").read())
It replaces the actions Idle / Walk / Run. Then export a GLB with the armature + mesh selected
(Animation mode Actions, force sampling) and splice the clips into the game's glb:
    python tools/dracula/splice_anims.py <dracula.glb> <export.glb>

Feet are placed by two-bone IK on paths that move backward at the clip's ground speed, so a
planted foot never slides: Walk 1.44 m/s, Run 4.24 m/s (DraculaVisual.gd walk/run_clip_speed).
Every clip loops: all motion is periodic in the clip phase p (0..1) and frame N == frame 0.
Left foot touches down at p = 0 in Walk and Run.
"""
import math
import bpy
from mathutils import Matrix, Quaternion, Vector

FPS = 24
ARM = bpy.data.objects["Armature"]
# Every bone of this rig shares one rest orientation: bone X = side (+X = his left),
# bone Y = up, bone Z = forward. He faces -Y in armature space.
_B = ARM.data.bones["Hips"].matrix_local.to_3x3()
QB = _B.to_quaternion()
QBI = QB.inverted()

HIPS_HEAD = Vector((0.0, 0.0, 0.97))
HIP_OFF_Z = -0.02          # thigh heads sit 2 cm under the Hips head, at x = +-0.095
HIP_X = 0.095
L1, L2 = 0.43, 0.44        # thigh, shin
ANKLE_H = 0.08             # ankle above the sole
BALL, HEEL = 0.12, 0.07    # ball of foot ahead of / heel behind the ankle
FWD = Vector((0.0, -1.0, 0.0))
TAU = math.tau


def rx(a): return Quaternion((1, 0, 0), math.radians(a))
def ry(a): return Quaternion((0, 1, 0), math.radians(a))
def rz(a): return Quaternion((0, 0, 1), math.radians(a))


def E(pitch=0.0, yaw=0.0, roll=0.0):
    """Degrees, armature axes. pitch +: top of an upright bone forward, end of a hanging
    bone back. yaw +: turns toward his left. roll +: top tilts to his left."""
    return rz(yaw) @ rx(pitch) @ ry(roll)


def smooth(u):
    u = min(1.0, max(0.0, u))
    return u * u * (3 - 2 * u)


def rot2(v, a):
    """Rotate (F, z) by a radians."""
    c, s = math.cos(a), math.sin(a)
    return Vector((v.x * c - v.y * s, v.x * s + v.y * c))


def hermite(ts, ps, t, m0, m1):
    """Cubic Hermite through ps at times ts; Catmull-Rom tangents inside, m0/m1 at the ends."""
    n = len(ts)
    ms = [m0] + [(ps[i + 1] - ps[i - 1]) / (ts[i + 1] - ts[i - 1]) for i in range(1, n - 1)] + [m1]
    for i in range(n - 1):
        if t <= ts[i + 1] or i == n - 2:
            h = ts[i + 1] - ts[i]
            u = (t - ts[i]) / h
            h00, h10 = 2 * u**3 - 3 * u**2 + 1, u**3 - 2 * u**2 + u
            h01, h11 = -2 * u**3 + 3 * u**2, u**3 - u**2
            return h00 * ps[i] + h10 * h * ms[i] + h01 * ps[i + 1] + h11 * h * ms[i + 1]


class Gait:
    """One leg's ankle path in the body frame: (F forward of the hips, z height, foot pitch).
    Stance: the flat-foot ankle point moves back at v; the foot rolls heel->flat (th_td < 0)
    or ball->flat (th_td > 0), then rises onto the ball (th_to). Swing: Hermite through
    `swing` points (fraction, F, z) and `pitch` points (fraction, deg), C1 with the stance."""

    def __init__(self, v, frames, duty, td, th_td, th_to, flat_at, rise_at, swing, pitch):
        self.v, self.T, self.duty = v, frames / FPS, duty
        self.st = self.T * duty
        self.td, self.th_td, self.th_to = td, th_td, th_to
        self.flat_at, self.rise_at = flat_at, rise_at
        self.swing, self.pitch = swing, pitch

    def stance(self, t):
        a0 = self.td - self.v * t            # flat-foot ankle F
        u = t / self.st
        if u < self.flat_at:
            th = self.th_td * (1 - smooth(u / self.flat_at))
        elif u < self.rise_at:
            th = 0.0
        else:
            th = self.th_to * smooth((u - self.rise_at) / (1 - self.rise_at))
        if th >= 0:   # on the ball (or flat)
            p = Vector((a0 + BALL, 0.0)) + rot2(Vector((-BALL, ANKLE_H)), -math.radians(th))
        else:         # on the heel
            p = Vector((a0 - HEEL, 0.0)) + rot2(Vector((HEEL, ANKLE_H)), -math.radians(th))
        return Vector((p.x, p.y, th))

    def sample(self, phase):
        t = (phase % 1.0) * self.T
        if t < self.st:
            return self.stance(t)
        eps = 1e-3
        lo, td = self.stance(self.st), self.stance(0.0)
        m0 = (lo - self.stance(self.st - eps)) / eps
        m1 = (self.stance(eps) - td) / eps
        sw = self.T - self.st
        ts = [0.0] + [f * sw for f, _, _ in self.swing] + [sw]
        pos = hermite(ts, [lo.xy] + [Vector((F, z)) for _, F, z in self.swing] + [td.xy],
                      t - self.st, m0.xy, m1.xy)
        tp = [0.0] + [f * sw for f, _ in self.pitch] + [sw]
        th = hermite(tp, [Vector((lo.z, 0))] + [Vector((d, 0)) for _, d in self.pitch] + [Vector((td.z, 0))],
                     t - self.st, Vector((m0.z, 0)), Vector((m1.z, 0)))
        return Vector((pos.x, pos.y, th.x))


def leg_ik(hip, ankle, pole):
    """World (armature-axis) rotations of thigh and shin; knee bends toward pole."""
    d_vec = ankle - hip
    d = min(d_vec.length, L1 + L2 - 1e-4)
    u = d_vec.normalized()
    a = (L1 * L1 - L2 * L2 + d * d) / (2 * d)
    h = math.sqrt(max(0.0, L1 * L1 - a * a))
    w = (pole - u * pole.dot(u)).normalized()
    knee = hip + u * a + w * h
    foot = hip + u * d

    def basis(seg):
        t = seg.normalized()
        f = (pole - t * pole.dot(t)).normalized()
        z, y = -t, -f
        return Matrix((y.cross(z), y, z)).transposed().to_quaternion()

    return basis(knee - hip), basis(foot - knee), d_vec.length / (L1 + L2)


def to_local(q):
    return QBI @ q @ QB


class Pose:
    def __init__(self):
        self.hips_off = Vector()
        self.hips = Quaternion()
        self.rel = {}            # bone -> armature-axis rotation relative to its parent
        self.feet = {}           # "L"/"R" -> (ankle position, foot world rotation, knee pole)


def apply(pose, frame, stats):
    pb = ARM.pose.bones
    pb["Hips"].location = _B.transposed() @ pose.hips_off
    pb["Hips"].rotation_quaternion = to_local(pose.hips)
    for name, q in pose.rel.items():
        pb[name].rotation_quaternion = to_local(q)
    hips_pos = HIPS_HEAD + pose.hips_off
    for side, sx in (("L", 1.0), ("R", -1.0)):
        ankle, qfoot, pole = pose.feet[side]
        hip = hips_pos + pose.hips @ Vector((sx * HIP_X, 0.0, HIP_OFF_Z))
        qt, qs, reach = leg_ik(hip, ankle, pole)
        stats["reach"] = max(stats["reach"], reach)
        pb["Thigh_" + side].rotation_quaternion = to_local(pose.hips.inverted() @ qt)
        pb["Shin_" + side].rotation_quaternion = to_local(qt.inverted() @ qs)
        pb["Foot_" + side].rotation_quaternion = to_local(qs.inverted() @ qfoot)


def cape(pose, base, flutter, sway, p, freq=2):
    """Cape chains (relative to Chest): base lift per segment, a wave that travels down the
    chain at `freq` x the cycle, and a side sway at 1 x that lags the torso."""
    for side, ph in (("L", 0.0), ("R", 0.35)):
        for k in range(4):
            wave = flutter[k] * math.sin(TAU * freq * p - 0.75 * k - ph)
            roll = sway[k] * math.sin(TAU * p - 0.6 * k - 0.4)
            pose.rel["Cape_%s%d" % (side, k + 1)] = E(pitch=base[k] + wave, roll=roll)


def torso(pose, hips_yaw, spine_p, chest_p, neck_p, head_p, twist=(0.6, 0.9), extra_yaw=0.0):
    """Spine and chest counter-rotate against the hips; neck and head cancel what is left."""
    sy, cy = -twist[0] * hips_yaw, -twist[1] * hips_yaw
    rest = hips_yaw + sy + cy
    pose.rel["Spine"] = E(pitch=spine_p, yaw=sy)
    pose.rel["Chest"] = E(pitch=chest_p, yaw=cy)
    pose.rel["Neck"] = E(pitch=neck_p, yaw=-0.5 * rest)
    pose.rel["Head"] = E(pitch=head_p, yaw=-0.5 * rest + extra_yaw)


def arms(pose, f_l, f_r, center, amp, abduct, ab_swing, elbow, elbow_amp, hand, hand_lag_l, hand_lag_r):
    for side, f, sx, lag in (("L", f_l, 1.0, hand_lag_l), ("R", f_r, -1.0, hand_lag_r)):
        pose.rel["UpperArm_" + side] = E(pitch=-(center + amp * f), roll=-sx * (abduct - ab_swing * f))
        pose.rel["Forearm_" + side] = E(pitch=-(elbow + elbow_amp * f))
        pose.rel["Hand_" + side] = E(pitch=hand + lag, roll=sx * 4.0)


def legs(pose, gait, p, x, out_deg=0.0):
    for side, sx, ph in (("L", 1.0, 0.0), ("R", -1.0, 0.5)):
        F, z, th = gait.sample(p + ph)
        yaw = sx * out_deg
        pole = Quaternion((0, 0, 1), math.radians(yaw)) @ FWD
        pose.feet[side] = (Vector((sx * x, -F, z)), rz(yaw) @ rx(th), pole)


RUN = Gait(v=4.24, frames=16, duty=0.27, td=0.32, th_td=10, th_to=40, flat_at=0.25, rise_at=0.55,
           swing=[(0.30, -0.38, 0.50), (0.60, 0.20, 0.42), (0.82, 0.40, 0.24)],
           pitch=[(0.30, 45), (0.60, 10), (0.85, -5)])

WALK = Gait(v=1.44, frames=22, duty=0.58, td=0.363, th_td=-18, th_to=35, flat_at=0.18, rise_at=0.55,
            swing=[(0.35, -0.08, 0.21), (0.70, 0.26, 0.14)],
            pitch=[(0.35, 15), (0.70, -10)])


def run_pose(p):
    pose = Pose()
    mid = RUN.duty / 2
    c1, c2 = math.cos(TAU * (p - mid)), math.cos(2 * TAU * (p - mid))
    pose.hips_off = Vector((0.012 * c1, 0.0, -0.07 - 0.03 * c2))  # lowest at mid-stance
    yaw = -6.0 * math.cos(TAU * p)
    pose.hips = E(pitch=5.0, yaw=yaw, roll=-3.0 * c1)
    torso(pose, yaw, spine_p=5.0 + 1.5 * c2, chest_p=5.0, neck_p=-5.0,
          head_p=-6.0 - 1.5 * math.cos(2 * TAU * (p - mid) - 0.6))
    f_l = -math.cos(TAU * (p - 0.5 - 0.03))
    f_r = -math.cos(TAU * (p - 0.03))
    arms(pose, f_l, f_r, center=18, amp=38, abduct=12, ab_swing=5, elbow=80, elbow_amp=15, hand=-5,
         hand_lag_l=-8 * math.sin(TAU * (p - 0.5)), hand_lag_r=-8 * math.sin(TAU * p))
    legs(pose, RUN, p, x=0.075)
    cape(pose, base=[14, 6, 5, 5], flutter=[3, 5, 7, 10], sway=[2, 3, 4, 5], p=p)
    return pose


def walk_pose(p):
    pose = Pose()
    mid = 0.29
    c1, c2 = math.cos(TAU * (p - mid)), math.cos(2 * TAU * (p - mid))
    pose.hips_off = Vector((0.022 * c1, 0.0, -0.045 + 0.018 * c2))  # highest at mid-stance
    yaw = -7.0 * math.cos(TAU * (p + 0.02))
    pose.hips = E(pitch=2.0, yaw=yaw, roll=-4.0 * c1)
    torso(pose, yaw, spine_p=2.0, chest_p=1.0 - 0.8 * c2, neck_p=-2.0, head_p=-1.0 + 0.6 * c2)
    f_l = -math.cos(TAU * (p - 0.5 - 0.04))
    f_r = -math.cos(TAU * (p - 0.04))
    arms(pose, f_l, f_r, center=4, amp=20, abduct=7, ab_swing=2, elbow=18, elbow_amp=14, hand=-4,
         hand_lag_l=-6 * math.sin(TAU * (p - 0.5)), hand_lag_r=-6 * math.sin(TAU * p))
    legs(pose, WALK, p, x=0.09)
    cape(pose, base=[8, 3, 3, 3], flutter=[2, 3, 4.5, 6], sway=[1.5, 2, 2.5, 3], p=p)
    return pose


def idle_pose(p):
    pose = Pose()
    b = math.sin(TAU * p)               # one slow breath per loop (3 s)
    w = math.sin(TAU * p + 0.3)         # weight shift
    pose.hips_off = Vector((0.012 * w, 0.0, -0.012 + 0.003 * b))
    yaw = 1.5 * math.sin(TAU * p + 1.2)
    pose.hips = E(pitch=1.0, yaw=yaw, roll=1.5 * w)
    torso(pose, yaw, spine_p=-1.0, chest_p=-2.0 - 1.2 * b, neck_p=1.0,
          head_p=-2.0 + 0.6 * math.sin(TAU * p + 1.0), extra_yaw=4.0 * math.sin(TAU * p + 0.5))
    arms(pose, 0.0, 0.0, center=4 + 0.8 * b, amp=0, abduct=8 + 0.8 * b, ab_swing=0, elbow=14, elbow_amp=0,
         hand=-6, hand_lag_l=1.5 * math.sin(TAU * p - 0.8), hand_lag_r=1.5 * math.sin(TAU * p - 1.1))
    pose.feet["L"] = (Vector((0.11, -0.04, ANKLE_H)), rz(7.0), rz(7.0) @ FWD)
    pose.feet["R"] = (Vector((-0.115, 0.05, ANKLE_H)), rz(-7.0), rz(-7.0) @ FWD)
    cape(pose, base=[3, 1, 1, 1], flutter=[0.6, 0.8, 1.0, 1.2], sway=[0.8, 1.2, 1.6, 2.0], p=p, freq=1)
    return pose


CLIPS = (("Idle", 72, idle_pose), ("Walk", WALK.T * FPS, walk_pose), ("Run", RUN.T * FPS, run_pose))


def build():
    ARM.animation_data_create()
    report = {}
    for name, frames, fn in CLIPS:
        frames = int(round(frames))
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        ARM.animation_data.action = act
        for pb in ARM.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pb.location = (0, 0, 0)
            pb.rotation_quaternion = (1, 0, 0, 0)
        prev = {}
        stats = {"reach": 0.0}
        for f in range(frames + 1):
            apply(fn((f % frames) / frames), f, stats)
            for pb in ARM.pose.bones:
                if pb.name == "Root":
                    continue
                q = pb.rotation_quaternion.copy()
                if pb.name in prev and prev[pb.name].dot(q) < 0:   # keep quaternions continuous
                    q.negate()
                    pb.rotation_quaternion = q
                prev[pb.name] = q
                pb.keyframe_insert("rotation_quaternion", frame=f, group=pb.name)
                if pb.name == "Hips":
                    pb.keyframe_insert("location", frame=f, group=pb.name)
        act.use_frame_range = True
        act.frame_range = (0, frames)
        report[name] = (frames, round(stats["reach"], 3))
    return report


if not globals().get("NO_BUILD"):
    print("Dracula clips (frames, max leg reach / full length):", build())
