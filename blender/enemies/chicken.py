"""Buck's Clucks: evil hen and rooster (one rig, same clips; the rooster adds a red comb + wattle).

Run headless:
    blender -b -P blender/enemies/chicken.py
    godot --headless --path . --import
Writes assets/enemies/chicken/hen.glb and rooster.glb (rig + body + clips), loaded by
scripts/enemies/chicken_rig.gd (+ blender/enemies/chicken.blend = the rooster, for inspection).

Size: head top ~0.75 m (the gremlin is 0.78 m to its horn tips), the rooster's comb adds ~0.15 m.
Readability at ~20 px: big round body, thick yellow legs, big beak, glowing red eyes under an angry brow.
Hen = cream white; rooster = russet with a dark green-black tail and wings. Faces -Y, left = +X, ground z = 0.

Clips (seconds; event times are mirrored in ChickenRig.ANIM_EVENTS):
    idle 1.6 loop    head snaps / looks around, cluck bob, tail flick
    walk 0.6 loop    waddle with the head-bob                               (WALK_SPEED m/s)
    run 0.36 loop    wings half out, leaning forward                        (RUN_SPEED m/s)
    peck 0.8         beak hits the ground at 0.35 s (peck)
    crow 0.9         chest out, wings flap, beak open; shout at 0.2 s (crow)
    kick 1.1         crouch + wings up, launch at 0.30 s (kick_launch), flying kick feet first
                     (body leans back, right leg extended, root up ~0.5 m), lands at 0.75 s (kick_land)
    hit 0.4          flinch
    death 1.0        keels over, legs in the air (holds the last frame)
"""
import bpy, math, os, random
from mathutils import Vector, Matrix

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "enemy_common.py")).read())

OUT_DIR = os.path.join(ASSETS, "enemies", "chicken")
VARIANT = "rooster"          # set per build below

# ---------------------------------------------------------------- materials
def chicken_materials():
    toon_material("HenFeather", (0.25, 0.22, 0.17), (0.62, 0.58, 0.48), (0.95, 0.92, 0.82))
    toon_material("RoosterFeather", (0.06, 0.015, 0.004), (0.32, 0.09, 0.02), (0.75, 0.32, 0.07))
    toon_material("RoosterTail", (0.003, 0.01, 0.008), (0.012, 0.05, 0.035), (0.05, 0.17, 0.11))
    toon_material("ChickenBeak", (0.2, 0.07, 0.0), (0.7, 0.33, 0.02), (1.0, 0.66, 0.1))
    toon_material("ChickenComb", (0.12, 0.0, 0.0), (0.55, 0.01, 0.01), (0.95, 0.08, 0.05))
    toon_material("Ebony", (0.004, 0.004, 0.005), (0.02, 0.02, 0.022), (0.08, 0.08, 0.09))
    toon_material("ChickenEye", None, None, None, emit=(1.0, 0.06, 0.02))


# ---------------------------------------------------------------- rig
BONES = {
    "root":    ((0, 0, 0), (0, 0.1, 0), None),
    "hips":    ((0, 0.06, 0.36), (0, -0.06, 0.38), "root"),        # the whole round body
    "neck":    ((0, -0.12, 0.46), (0, -0.17, 0.6), "hips"),
    "head":    ((0, -0.17, 0.6), (0, -0.29, 0.62), "neck"),
    "beak_lo": ((0, -0.26, 0.612), (0, -0.33, 0.61), "head"),
    "tail":    ((0, 0.18, 0.42), (0, 0.28, 0.56), "hips"),
}
for _s, _x in (("L", 1), ("R", -1)):
    BONES.update({
        f"wing.{_s}":  ((0.15 * _x, -0.08, 0.46), (0.16 * _x, 0.16, 0.39), "hips"),
        f"thigh.{_s}": ((0.08 * _x, 0.03, 0.3), (0.09 * _x, -0.05, 0.17), "hips"),
        f"shin.{_s}":  ((0.09 * _x, -0.05, 0.17), (0.09 * _x, 0.01, 0.05), f"thigh.{_s}"),
        f"foot.{_s}":  ((0.09 * _x, 0.01, 0.05), (0.09 * _x, -0.09, 0.01), f"shin.{_s}"),
    })
ANKLE = {s: Vector((0.09 * x, 0.01, 0.05)) for s, x in (("L", 1), ("R", -1))}
IK_CHAINS = [(f"shin.{s}", ANKLE[s], (0.09 * x, -0.45, 0.22)) for s, x in (("L", 1), ("R", -1))]   # knees forward
ORIENT = ["foot.L", "foot.R"]


def part_group(bone):
    for key, grp in (("wing", "arm"), ("thigh", "leg"), ("shin", "leg"), ("foot", "leg")):
        if bone.startswith(key):
            return f"{grp}.{bone[-1]}"
    return "body"


# ---------------------------------------------------------------- model
def build_model(rig):
    chicken_materials()
    rooster = VARIANT == "rooster"
    F = "RoosterFeather" if rooster else "HenFeather"
    W = "RoosterTail" if rooster else "HenFeather"          # wings: dark on the rooster for contrast
    K, Y = "Ebony", "ChickenBeak"

    def B(bone, name, obj):
        bind(rig, obj, bone, name)

    # FAT body (round like a hen, not a duck): deep breast, round belly, wide back rising into a fluffy rump;
    # a short thick neck sunk into the shoulders
    B("hips", "Body", loft("Body", [ring_y(-0.22, 0.47, 0.08, 0.08, n=8), ring_y(-0.16, 0.42, 0.18, 0.17, n=8, flat=0.1),
                                    ring_y(-0.03, 0.39, 0.235, 0.2, n=8, flat=0.15), ring_y(0.1, 0.4, 0.22, 0.185, n=8, flat=0.15),
                                    ring_y(0.21, 0.45, 0.13, 0.12, n=8), ring_y(0.26, 0.48, 0.05, 0.05, n=8)], F))
    B("hips", "Breast", add("uv_sphere", (0, -0.15, 0.4), (0.17, 0.13, 0.16), mat=F, segments=8, ring_count=6))
    B("hips", "Rump", add("uv_sphere", (0, 0.17, 0.47), (0.13, 0.1, 0.11), mat=F, segments=8, ring_count=5))
    B("neck", "Neck", limb("Neck", (0, -0.13, 0.46), (0, -0.18, 0.61), 0.105, 0.075, F, n=7, ridge=0.04))
    if rooster:                     # golden hackle ruff around the neck base
        B("neck", "Hackle", add("cone", (0, -0.14, 0.51), (0.135, 0.12, 0.075), (-20, 0, 0), "ChickenBeak", vertices=7))

    # head: round, big beak, angry brows over glowing red eyes
    B("head", "Skull", add("uv_sphere", (0, -0.21, 0.645), (0.078, 0.088, 0.08), mat=F, segments=8, ring_count=6))
    B("head", "Beak", add("cone", (0, -0.315, 0.632), (0.036, 0.03, 0.065), (97, 0, 0), Y, vertices=4))
    B("beak_lo", "BeakLow", add("cone", (0, -0.3, 0.607), (0.026, 0.02, 0.045), (80, 0, 0), Y, vertices=4))
    for x in (-1, 1):
        B("head", "Eye", add("cube", (0.064 * x, -0.255, 0.655), (0.012, 0.02, 0.018), (0, 0, 20 * x), "ChickenEye"))
        B("head", "Brow", add("cube", (0.058 * x, -0.262, 0.684), (0.026, 0.024, 0.011), (0, -28 * x, 0), K))
    if rooster:
        # the red "mohawk": five jagged points front to back, plus a double wattle under the beak
        for i, (y, h) in enumerate(((-0.27, 0.075), (-0.235, 0.11), (-0.195, 0.13), (-0.155, 0.115), (-0.12, 0.085))):
            B("head", f"Comb{i}", add("cone", (0, y, 0.712 + h * 0.5), (0.026, 0.03, h * 0.62), (-12 - 7 * i, 0, 0),
                                      "ChickenComb", vertices=4))
        B("head", "CombBase", add("cube", (0, -0.198, 0.72), (0.024, 0.085, 0.025), mat="ChickenComb"))
        for x in (-1, 1):
            B("head", "Wattle", add("uv_sphere", (0.016 * x, -0.285, 0.565), (0.02, 0.022, 0.035), mat="ChickenComb",
                                    segments=5, ring_count=4))

    # wings: flattened ovals on the flanks
    for s, x in (("L", 1), ("R", -1)):
        B(f"wing.{s}", f"Wing.{s}", add("uv_sphere", (0.215 * x, 0.03, 0.43), (0.05, 0.17, 0.11), (-14, 0, 0), W,
                                        segments=6, ring_count=5))
        if rooster:
            B(f"wing.{s}", f"WingTip.{s}", add("cone", (0.215 * x, 0.2, 0.4), (0.035, 0.06, 0.04), (-80, 0, 0), W,
                                               vertices=4))

    # tail: a small fan on the hen, tall dark sickle feathers on the rooster
    if rooster:
        rnd = random.Random(3)
        for i, (sx, h) in enumerate(((-0.05, 0.3), (0.0, 0.34), (0.05, 0.3), (-0.02, 0.24), (0.03, 0.26))):
            pts = [(sx * 0.4, 0.22, 0.46), (sx, 0.27, 0.44 + h * 0.6), (sx * 1.3, 0.34, 0.44 + h * 0.85),
                   (sx * 1.4, 0.42, 0.44 + h * 0.7)]
            B("tail", f"Sickle{i}", tube(f"Sickle{i}", pts, [0.03, 0.03, 0.022, 0.006], "RoosterTail", n=4,
                                         twist=rnd.uniform(-20, 20)))
    else:
        for i, sx in enumerate((-0.05, 0.0, 0.05)):
            B("tail", f"TailFan{i}", add("cone", (sx * 1.3, 0.25, 0.55), (0.06, 0.03, 0.12), (-30, sx * 300, 0), F,
                                         vertices=4))

    # legs: feathered drumsticks, thick yellow shanks, splayed toes
    for s, x in (("L", 1), ("R", -1)):
        hp, kn, an = Vector((0.08 * x, 0.03, 0.3)), Vector((0.09 * x, -0.05, 0.17)), ANKLE[s]
        B(f"thigh.{s}", f"Drumstick.{s}", add("uv_sphere", tuple(hp.lerp(kn, 0.4)), (0.08, 0.09, 0.095), mat=F,
                                               segments=6, ring_count=4))
        B(f"shin.{s}", f"Shank.{s}", limb(f"Shank.{s}", kn, an, 0.03, 0.026, Y, n=5, ridge=0.0))
        B(f"foot.{s}", f"Ankle.{s}", add("uv_sphere", tuple(an), (0.03, 0.03, 0.03), mat=Y, segments=5, ring_count=4))
        for k in (-1, 0, 1):
            B(f"foot.{s}", f"Toe{k}.{s}", add("cone", (0.09 * x + 0.035 * k, -0.04, 0.02), (0.018, 0.018, 0.06),
                                               (95, 0, 28 * k * x * -1), Y, vertices=4))
        B(f"foot.{s}", f"Spur.{s}", add("cone", (0.09 * x, 0.05, 0.025), (0.014, 0.014, 0.035), (-95, 0, 0), Y,
                                         vertices=4))


# ---------------------------------------------------------------- animation helpers
def T(rig, name):
    return bpy.data.objects[f"IK.{name}"]


def plant_legs(rig, offsets=None):
    """IK targets at the rest ankles + per-leg (dy, dz) offsets ("L", "R")."""
    offsets = offsets or {}
    for s in ("L", "R"):
        dy, dz = offsets.get(s, (0, 0))
        T(rig, f"shin.{s}").location = ANKLE[s] + Vector((0, dy, dz))


def leg_to(rig, s, w, offset, orient=1.0):
    """Blend leg s from its current target to hip + rig-space offset (weight w), e.g. legs in flight."""
    hip = rig.pose.bones[f"thigh.{s}"].head.copy()
    t = T(rig, f"shin.{s}")
    t.location = t.location.lerp(hip + Vector(offset), w)
    rig.pose.bones[f"foot.{s}"].constraints["Orient"].influence = orient


def body(rig, z=0.0, y=0.0, pitch=0.0, roll=0.0, yaw=0.0, neck=0.0, head=(0.0, 0.0, 0.0), tail=0.0,
         wings=0.0, spread=0.0, beak=0.0):
    """Whole-body pose: root offset, body pitch (+: front dips), neck (+: head thrusts forward/down),
    head (pitch, yaw, roll; held level unless told otherwise), tail lift, wings (lift out, 0..1 ~ 70 deg),
    spread (feathers open), beak (open, deg)."""
    pb = rig.pose.bones["root"]
    rot_pivot(rig, "root", 'Z', yaw, (0, 0, 0))
    rot_pivot(rig, "root", 'Y', roll, (0, 0, 0.3))
    if z or y:
        pb.matrix = Matrix.Translation((0, y, z)) @ pb.matrix
        bpy.context.view_layer.update()
    rot_pivot(rig, "hips", 'X', pitch)
    rot_pivot(rig, "neck", 'X', neck)
    hp, hy, hr = head
    rot_pivot(rig, "head", 'X', hp - pitch - neck)
    rot_pivot(rig, "head", 'Z', hy)
    rot_pivot(rig, "head", 'Y', hr)
    rot_pivot(rig, "beak_lo", 'X', beak)
    rot_pivot(rig, "tail", 'X', -tail)
    for s, x in (("L", 1), ("R", -1)):
        rot_pivot(rig, f"wing.{s}", 'Y', -70 * wings * x)
        rot_pivot(rig, f"wing.{s}", 'Z', -25 * spread * x)


def wave(p, k=1.0, ph=0.0):
    return math.sin(2 * math.pi * (k * p + ph))


# ---------------------------------------------------------------- clips
# Locomotion is in place; speed = excursion / (duty * duration).
WALK_T, WALK_DUTY, WALK_EXC = 0.6, 0.6, 0.16
RUN_T, RUN_DUTY, RUN_EXC = 0.36, 0.4, 0.3
WALK_SPEED = WALK_EXC / (WALK_DUTY * WALK_T)
RUN_SPEED = RUN_EXC / (RUN_DUTY * RUN_T)
PECK_T, PECK_HIT = 0.8, 0.35
CROW_T, CROW_AT = 0.9, 0.2
KICK_T, KICK_LAUNCH, KICK_LAND = 1.1, 0.30, 0.75


def anim_idle(p, rig):
    br = wave(p)
    look = track([(0, 0), (0.18, 0), (0.21, 35, ease_out), (0.42, 35), (0.45, -25, ease_out), (0.66, -25),
                  (0.69, 0, ease_out), (1, 0)], p)                    # jerky head snaps
    tilt = track([(0, 0), (0.45, 0), (0.48, 18, ease_out), (0.62, 18), (0.65, 0), (1, 0)], p)
    cluck = track([(0, 0), (0.78, 0), (0.82, 14, ease_out), (0.86, 0), (0.9, 12, ease_out), (0.94, 0), (1, 0)], p)
    flick = track([(0, 0), (0.05, 0), (0.09, 20, ease_out), (0.16, -6), (0.24, 0), (1, 0)], p)
    body(rig, z=0.006 * br, pitch=-2 * br, neck=cluck - 3 * br, head=(0, look, tilt), tail=flick,
         wings=0.04 * (1 + br), beak=cluck * 1.6)
    plant_legs(rig)


def anim_walk(p, rig):
    off = {s: gait(p + ph, WALK_DUTY, WALK_EXC, 0.06) for s, ph in (("L", 0.0), ("R", 0.5))}
    bob = wave(p, 2, -0.05)
    body(rig, z=0.012 * bob - 0.012, pitch=3 + 2 * wave(p, 2), roll=7 * wave(p, 1, 0.05), yaw=5 * wave(p, 1, 0.3),
         neck=12 * wave(p, 2, 0.15) + 4, head=(0, -4 * wave(p, 1, 0.3), 0), tail=6 * wave(p, 2, 0.3),
         wings=0.06 + 0.04 * wave(p, 2))
    plant_legs(rig, off)


def anim_run(p, rig):
    off = {}
    for s, ph in (("L", 0.0), ("R", 0.5)):
        dy, dz = gait(p + ph, RUN_DUTY, RUN_EXC, 0.1)
        off[s] = (dy - 0.03, dz)
    body(rig, z=0.03 * max(0.0, wave(p, 2, -0.2)) - 0.01, pitch=16 + 3 * wave(p, 2), roll=5 * wave(p, 1),
         neck=18 + 6 * wave(p, 2, 0.2), head=(0, 0, 0), tail=-8, wings=0.45 + 0.3 * wave(p, 2), spread=0.6)
    plant_legs(rig, off)


def anim_peck(p, rig):
    h = PECK_HIT / PECK_T
    k = track([(0, 0), (0.2, -0.15), (h, 1, ease_in), (h + 0.08, 0.85), (h + 0.14, 1), (0.8, 0.2), (1, 0)], p)
    body(rig, z=-0.02 * k, pitch=30 * k, neck=60 * k, head=(55 * k, 0, 0), tail=12 * k, wings=0.08 * k,
         beak=track([(0, 0), (h - 0.05, 14), (h, 0), (1, 0)], p))
    plant_legs(rig)


def anim_crow(p, rig):
    c = CROW_AT / CROW_T
    up = track([(0, 0), (c, 1, ease_out), (0.75, 1), (1, 0)], p)
    flap = track([(0, 0), (c - 0.08, 0.2), (c, 1, ease_out), (0.4, 0.4), (0.5, 1), (0.6, 0.4), (0.7, 0.9), (0.85, 0.1),
                  (1, 0)], p)
    beak = track([(0, 0), (c - 0.05, 0), (c, 38, ease_out), (0.7, 32), (0.8, 0), (1, 0)], p)
    body(rig, z=0.03 * up, y=0.02 * up, pitch=-24 * up, neck=-22 * up, head=(-38 * up, 0, 6 * wave(p, 3) * up),
         tail=20 * up, wings=flap, spread=flap, beak=beak)
    plant_legs(rig)


def anim_kick(p, rig):
    L0, L1 = KICK_LAUNCH / KICK_T, KICK_LAND / KICK_T
    crouch = track([(0, 0), (L0 - 0.04, 1, ease_out), (L0, 0.4), (L0 + 0.03, 0), (L1, 0), (L1 + 0.04, 0.8, ease_out),
                    (0.88, 0.3), (1, 0)], p)
    air = 0.0 if p <= L0 or p >= L1 else math.sin(math.pi * (p - L0) / (L1 - L0))
    pose = track([(0, 0), (L0 - 0.02, 0), (L0 + 0.08, 1, ease_out), (L1 - 0.08, 1), (L1, 0), (1, 0)], p)   # kick shape
    flap = track([(0, 0), (L0 - 0.06, 0.9), (L0, 0.5), (L0 + 0.08, 1), (0.5, 0.5), (0.6, 1), (L1, 0.4), (0.85, 0.1),
                  (1, 0)], p)
    body(rig, z=-0.09 * crouch + 0.5 * air, pitch=18 * crouch - 55 * pose, yaw=-18 * pose, roll=-8 * pose,
         neck=12 * crouch - 18 * pose, head=(-10 * pose, 14 * pose, 0), tail=25 * pose + 10 * crouch,
         wings=flap, spread=flap)
    plant_legs(rig)
    # flight: right leg shoots forward (feet first), left leg tucks under the body
    leg_to(rig, "R", pose, (0, -0.32, -0.02), orient=1 - pose)
    leg_to(rig, "L", pose, (0, 0.06, -0.12), orient=1 - pose)


def anim_hit(p, rig):
    k = track([(0, 0), (0.15, 1, ease_out), (0.45, 0.6), (1, 0)], p)
    body(rig, z=0.04 * k, y=0.05 * k, pitch=-22 * k, roll=6 * k, neck=-20 * k, head=(-25 * k, 12 * k, -10 * k),
         tail=30 * k, wings=0.8 * k, spread=k, beak=30 * k)
    plant_legs(rig, {"L": (0.03 * k, 0.05 * k)})


def anim_death(p, rig):
    jolt = track([(0, 0), (0.12, 1, ease_out), (0.3, 0), (1, 0)], p)
    fall = track([(0, 0), (0.12, 0), (0.55, 1, ease_in), (0.65, 0.92), (0.75, 1), (1, 1)], p)   # small bounce
    body(rig, z=0.08 * jolt - 0.1 * fall, pitch=-20 * jolt, roll=-100 * fall, neck=-30 * jolt + 30 * fall,
         head=(-20 * jolt + 30 * fall, 0, -20 * fall), tail=-15 * fall, wings=0.9 * jolt + 0.5 * fall, beak=35 * fall)
    plant_legs(rig)
    stiff = track([(0, 0), (0.2, 0), (0.6, 1), (1, 1)], p)
    for s in ("L", "R"):                    # legs go stiff and stick out (cartoon dead bird)
        for c in rig.pose.bones[f"shin.{s}"].constraints:
            c.influence = 1 - stiff
        for c in rig.pose.bones[f"foot.{s}"].constraints:
            c.influence = 1 - stiff


CHICKEN_ANIMS = {
    "idle": (anim_idle, 1.6), "walk": (anim_walk, WALK_T), "run": (anim_run, RUN_T), "peck": (anim_peck, PECK_T),
    "crow": (anim_crow, CROW_T), "kick": (anim_kick, KICK_T), "hit": (anim_hit, 0.4), "death": (anim_death, 1.0),
}

if not globals().get("CHICKEN_LIBRARY_ONLY"):
    print(f"WALK_SPEED {WALK_SPEED:.3f} m/s, RUN_SPEED {RUN_SPEED:.3f} m/s")
    for VARIANT in ("hen", "rooster"):
        build_enemy(VARIANT.capitalize(), BONES, IK_CHAINS, ORIENT, build_model, part_group, CHICKEN_ANIMS,
                    os.path.join(OUT_DIR, f"{VARIANT}.glb"),
                    os.path.join(REPO, "blender", "enemies", "chicken.blend") if VARIANT == "rooster" else None)
