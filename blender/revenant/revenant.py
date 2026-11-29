"""The crowned revenant: the player character that replaces the metal rocker (user, 2026-11-29).

Exec'd by blender/export_gltf.py after the sprite-poc scripts (CHARACTER = "revenant"), so it
overrides their globals in place: bones, materials, body, under-layer, gear slots, posture,
sole points and the run. Bone NAMES stay the rocker's, so the guitar IK, the gear pipeline and
the Godot rig keep working; only the proportions change.

Look: gaunt open-faced skull under a plate skull-cap, iron crown with spikes, green soul-fire
eyes, lighter (gunmetal) plate on the limbs, a dark tabard + long ragged cloak, pointed sabatons.
Proportions: slender and long-legged (hip at 1.0 m of ~2.0 m: legs = half his height, the rocker's
were 43 %), narrow hips/shoulders, small head. Readability (sprite-poc lesson): the arms cross the
body, so the body behind them is the DARK tabard and the arms are the LIGHT plate.

Faces -Y, his left is +X (".L"), like the rocker.
"""
import bpy, bmesh, math
from mathutils import Vector, Matrix

# ---------------------------------------------------------------- proportions / bones
HIP_X = 0.125          # leg spacing (rocker 0.21)
SHOULDER_X = 0.31      # shoulder joint (rocker 0.5)
FOOT_X = 0.13

BONES = {
    "pelvis": ((0, 0, 1.00), (0, 0, 1.10), None),
    "spine":  ((0, 0, 1.10), (0, 0, 1.32), "pelvis"),
    "chest":  ((0, 0, 1.32), (0, 0, 1.64), "spine"),
    "head":   ((0, 0, 1.68), (0, 0, 1.92), "chest"),
}
for _s, _x in (("L", 1), ("R", -1)):
    BONES.update({
        f"upper_arm.{_s}": ((SHOULDER_X * _x, 0, 1.56), (0.35 * _x, 0.05, 1.22), "chest"),
        f"forearm.{_s}":   ((0.35 * _x, 0.05, 1.22), (0.37 * _x, -0.1, 0.9), f"upper_arm.{_s}"),
        f"hand.{_s}":      ((0.37 * _x, -0.1, 0.9), (0.37 * _x, -0.14, 0.82), f"forearm.{_s}"),
        f"thigh.{_s}":     ((HIP_X * _x, 0, 1.00), (0.128 * _x, 0, 0.55), "pelvis"),
        f"shin.{_s}":      ((0.128 * _x, 0, 0.55), (FOOT_X * _x, 0, 0.1), f"thigh.{_s}"),
        f"foot.{_s}":      ((FOOT_X * _x, 0, 0.1), (FOOT_X * _x, -0.12, 0.03), f"shin.{_s}"),   # ankle -> ball
        f"toe.{_s}":       ((FOOT_X * _x, -0.12, 0.03), (FOOT_X * _x, -0.3, 0.028), f"foot.{_s}"),
    })

# poles / guitar hold scaled to the shorter, narrower body
DEFAULT_POLE = {"L": Vector((0.8, 0.35, 1.15)), "R": Vector((-0.9, 0.2, 1.1))}
STRUM_ELBOW_LIFT = Vector((-0.35, 0.12, 0.65))
SPINE_PIVOT = Vector((0, 0, 1.1))
HOLD_POS = Vector((-0.16, -0.36, 1.0))
# upright, menacing: no old-man hunch, chin slightly down
HUNCH = [("spine", 'X', 2), ("chest", 'X', 3), ("head", 'X', 4)]
HUNCH_LEAN = 3
TOE_OUT = 3
SWING_Z = [(t, z - 0.17) for t, z in SWING_Z]             # level cut at his (lower) mid-chest
SWING_R = [(t, r * 0.82) for t, r in SWING_R]             # shorter arms: full extension is closer in
SWING_POLES = {"L": Vector((0.75, 0.2, 0.7)), "R": Vector((-0.75, 0.2, 0.7))}
CAST_KEYS = [(t, (Matrix.Translation(Vector((0, 0.04, -0.12))) @ m) if m is not None else None, e) for t, m, e in CAST_KEYS]

_rocker_stance = stance


def stance(spread=12, bend=20, stagger=8):
    """Narrower, lighter stance than the rocker's bull crouch."""
    return _rocker_stance(spread * 0.55, bend * 0.6, stagger * 0.8)


# sole contact points in rest pose (y, z) per bone; x = FOOT_X (ground_lift / foot_roll use these)
SOLE_POINTS = {"foot": ((0.08, 0.0), (-0.12, 0.0)), "toe": ((-0.3, 0.0),)}


def ground_lift(arm):
    low = 1e9
    for s, x in (("L", 1), ("R", -1)):
        for bone, pts in SOLE_POINTS.items():
            pb = arm.pose.bones[f"{bone}.{s}"]
            to_pose = pb.matrix @ pb.bone.matrix_local.inverted()
            for y, z in pts:
                low = min(low, (to_pose @ Vector((FOOT_X * x, y, z))).z)
    return -low


def _sole_low(arm, side, bones=("foot", "toe")):
    x = 1 if side == "L" else -1
    low = 1e9
    for bone in bones:
        pb = arm.pose.bones[f"{bone}.{side}"]
        to_pose = pb.matrix @ pb.bone.matrix_local.inverted()
        for y, z in SOLE_POINTS[bone]:
            low = min(low, (to_pose @ Vector((FOOT_X * x, y, z))).z)
    return low


# ---------------------------------------------------------------- materials
def rocker_materials():
    mats = {   # name: dark, mid, lite, spec
        "RevPlate": ((0.012, 0.013, 0.018), (0.06, 0.065, 0.08), (0.3, 0.33, 0.4), True),    # gunmetal (lighter than the cloak/tabard)
        "RevIron":  ((0.03, 0.018, 0.01), (0.16, 0.09, 0.045), (0.55, 0.36, 0.17), True),    # rusty iron crown / trim
        "RevBone":  ((0.12, 0.11, 0.075), (0.5, 0.47, 0.37), (0.88, 0.85, 0.72), False),
        "RevVoid":  ((0.002, 0.003, 0.002), (0.006, 0.01, 0.007), (0.02, 0.03, 0.022), False),  # eye sockets
        "RevCloak": ((0.004, 0.006, 0.006), (0.02, 0.028, 0.026), (0.07, 0.095, 0.085), False),
        "RevTabard": ((0.006, 0.012, 0.008), (0.03, 0.06, 0.035), (0.09, 0.17, 0.1), False),   # deep moss
        "RevLeather": ((0.01, 0.006, 0.004), (0.045, 0.026, 0.016), (0.12, 0.075, 0.045), False),
        "Sole":     ((0.004, 0.004, 0.004), (0.014, 0.013, 0.012), (0.04, 0.038, 0.035), False),
        "Cloth":    ((0.006, 0.008, 0.008), (0.025, 0.03, 0.03), (0.08, 0.09, 0.09), False),
    }
    for name, (d, m, l, sp) in mats.items():
        toon_material(name, d, m, l, spec=sp)
    toon_material("SoulFire", None, None, None, emit=(0.3, 1.0, 0.45))


SHARP = {"RevPlate", "RevIron"}


# ---------------------------------------------------------------- gear slots
def slot_of(obj):
    """Name prefix = slot: A_ armour (plate, cloak, crown), F_ boots (sabatons), else body."""
    if obj.name.startswith("F_"):
        return "boots"
    if obj.name.startswith("A_"):
        return "armor"
    return "body"


# ---------------------------------------------------------------- mesh helpers
def sheet(name, rows, mat, thickness=0.02):
    """Open grid through rows of points (all rows the same length), solidified so it has two sides
    (cloth: seen from the front you see its inside, from behind its outside)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    for a, b in zip(vs, vs[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    sol = o.modifiers.new("Solidify", 'SOLIDIFY')
    sol.thickness = thickness
    sol.offset = 0
    return _finish(o, mat, False)


def arc(z, rx, y0, ry, a0, a1, n, x0=0.0):
    """Points on a half-ellipse behind / around the body at height z (angle 0 = +X, 90 = back +Y)."""
    out = []
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / (n - 1))
        out.append((x0 + rx * math.cos(a), y0 + ry * math.sin(a), z))
    return out


# ---------------------------------------------------------------- body
def build_body(arm):
    def B(bone, name, obj):
        bind(arm, obj, bone, name)

    # --- pelvis: two fauld lames, belt, iron buckle; tabard front + back panels
    for i in range(2):
        zt = 1.1 - 0.07 * i
        w = 0.19 + 0.02 * i
        B("pelvis", f"A_Fauld{i}", loft(f"A_Fauld{i}", [keel(zt, w, 0.155 + 0.01 * i, 0.135, 0.02),
                                                         keel(zt - 0.09, w + 0.025, 0.17 + 0.01 * i, 0.145, 0.03)], "RevPlate"))
    B("pelvis", "A_Belt", loft("A_Belt", [keel(1.08, 0.2, 0.165, 0.145, 0.02), keel(1.125, 0.198, 0.165, 0.145, 0.02)], "RevLeather"))
    B("pelvis", "A_Buckle", add("cone", (0, -0.19, 1.1), (0.04, 0.04, 0.015), (90, 45, 0), "RevIron", vertices=4, depth=1))
    # tabard: long front panel from the belt to just above the knees, pointed hem
    B("pelvis", "A_TabardFront", loft("A_TabardFront", [
        [(-0.12, -0.18, 1.08), (0.12, -0.18, 1.08), (0.12, -0.16, 1.08), (-0.12, -0.16, 1.08)],
        [(-0.11, -0.2, 0.78), (0.11, -0.2, 0.78), (0.11, -0.18, 0.78), (-0.11, -0.18, 0.78)],
        [(-0.03, -0.205, 0.62), (0.03, -0.205, 0.62), (0.03, -0.185, 0.64), (-0.03, -0.185, 0.64)]], "RevTabard"))

    # --- abdomen: plackart under the tabard's upper part
    B("spine", "A_Plackart", loft("A_Plackart", [keel(1.1, 0.185, 0.15, 0.13, 0.02), keel(1.22, 0.195, 0.165, 0.135, 0.03),
                                                 keel(1.33, 0.21, 0.175, 0.145, 0.03)], "RevPlate"))
    B("spine", "A_TabardTop", loft("A_TabardTop", [
        [(-0.12, -0.165, 1.12), (0.12, -0.165, 1.12), (0.12, -0.145, 1.12), (-0.12, -0.145, 1.12)],
        [(-0.14, -0.19, 1.38), (0.14, -0.19, 1.38), (0.14, -0.17, 1.38), (-0.14, -0.17, 1.38)]], "RevTabard"))

    # --- chest: narrow keel cuirass, gorget
    B("chest", "A_Cuirass", loft("A_Cuirass", [
        keel(1.31, 0.205, 0.17, 0.145, 0.03), keel(1.43, 0.25, 0.2, 0.165, 0.06),
        keel(1.54, 0.27, 0.2, 0.175, 0.05), keel(1.63, 0.19, 0.14, 0.14, 0.02)], "RevPlate"))
    B("chest", "A_Gorget", limb("A_Gorget", (0, 0, 1.6), (0, 0, 1.68), 0.13, 0.1, "RevIron", n=8, ridge=0.15))
    B("chest", "Neck", limb("Neck", (0, 0.01, 1.62), (0, 0.01, 1.72), 0.06, 0.055, "RevBone", n=6, ridge=0))

    # --- cloak: high collar + mantle on the chest, long ragged fall on the spine (trails when he leans)
    B("chest", "A_Collar", sheet("A_Collar", [arc(1.6, 0.22, 0.0, 0.17, -15, 195, 9),
                                             arc(1.78, 0.2, 0.02, 0.15, -25, 205, 9)], "RevCloak"))
    B("chest", "A_Mantle", sheet("A_Mantle", [arc(1.62, 0.3, 0.0, 0.2, -10, 190, 9),
                                             arc(1.3, 0.27, 0.05, 0.19, 10, 170, 9)], "RevCloak"))
    rag = [0.0, 0.07, -0.02, 0.09, 0.01, 0.1, -0.01, 0.06, 0.0]      # ragged hem: height offsets per column
    B("spine", "A_CloakFall", sheet("A_CloakFall", [
        arc(1.32, 0.27, 0.05, 0.19, 10, 170, 9),
        arc(0.9, 0.25, 0.09, 0.19, 20, 160, 9),
        [(x, y, 0.4 + 1.4 * r) for (x, y, _), r in zip(arc(0.0, 0.25, 0.13, 0.19, 25, 155, 9), rag)]], "RevCloak"))

    # --- head: gaunt skull, open-faced plate skull-cap, iron crown
    B("head", "Skull", add("uv_sphere", (0, 0.01, 1.8), (0.105, 0.12, 0.125), mat="RevBone", smooth=True, segments=12, ring_count=8))
    B("head", "Jaw", loft("Jaw", [
        [(-0.08, -0.03, 1.74), (0.08, -0.03, 1.74), (0.07, -0.11, 1.74), (-0.07, -0.11, 1.74)],
        [(-0.055, -0.02, 1.665), (0.055, -0.02, 1.665), (0.045, -0.12, 1.67), (-0.045, -0.12, 1.67)]], "RevBone"))
    for x in (-1, 1):
        B("head", "Socket", add("cube", (0.042 * x, -0.1, 1.79), (0.034, 0.02, 0.026), mat="RevVoid"))
        B("head", "EyeFire", add("cube", (0.042 * x, -0.118, 1.79), (0.018, 0.006, 0.014), mat="SoulFire"))
        B("head", "Cheekbone", add("cube", (0.07 * x, -0.085, 1.755), (0.03, 0.025, 0.018), (0, 0, 25 * x), "RevBone"))
    B("head", "NoseHole", add("cone", (0, -0.112, 1.755), (0.018, 0.01, 0.022), (-90, 0, 0), "RevVoid", vertices=3))
    B("head", "Teeth", add("cube", (0, -0.112, 1.705), (0.045, 0.01, 0.014), mat="RevBone"))
    B("head", "A_HelmCap", loft("A_HelmCap", [   # skull-cap: brow band to crown, open face
        [(0.12 * math.cos(math.radians(a)), 0.01 + 0.135 * math.sin(math.radians(a)), 1.82) for a in range(-60, 241, 30)],
        [(0.1 * math.cos(math.radians(a)), 0.01 + 0.115 * math.sin(math.radians(a)), 1.9) for a in range(-60, 241, 30)],
        [(0.04 * math.cos(math.radians(a)), 0.01 + 0.05 * math.sin(math.radians(a)), 1.94) for a in range(-60, 241, 30)]],
        "RevPlate"))
    for x in (-1, 1):   # cheek guards frame the skull
        B("head", "A_CheekGuard", loft("A_CheekGuard", [
            [(0.12 * x, -0.06, 1.83), (0.12 * x, 0.06, 1.83), (0.135 * x, 0.06, 1.83), (0.135 * x, -0.06, 1.83)],
            [(0.095 * x, -0.07, 1.7), (0.1 * x, 0.03, 1.7), (0.112 * x, 0.03, 1.7), (0.107 * x, -0.07, 1.7)]], "RevPlate"))
    B("head", "A_CrownBand", limb("A_CrownBand", (0, 0.01, 1.875), (0, 0.01, 1.925), 0.13, 0.128, "RevIron", n=10, ridge=0))
    for k in range(7):   # spikes, tallest at the front
        a = math.radians(-90 + 360 * k / 7)
        h = 0.12 if k == 0 else (0.09 if k in (1, 6) else 0.07)
        B("head", f"A_CrownSpike{k}", add("cone", (0.125 * math.cos(a), 0.01 + 0.125 * math.sin(a), 1.925 + h / 2),
                                          (0.028, 0.028, h / 2), (0, 0, 0), "RevIron", vertices=4, depth=2))

    # --- arms: slim plate, layered pauldrons with a hooked spike, couters, gauntlets
    for s, x in (("L", 1), ("R", -1)):
        ua, fa, h = f"upper_arm.{s}", f"forearm.{s}", f"hand.{s}"
        B(ua, f"A_Pauldron.{s}", add("uv_sphere", (0.31 * x, 0.0, 1.58), (0.13, 0.125, 0.09), mat="RevPlate", segments=7, ring_count=4))
        B(ua, f"A_PauldronLame.{s}", limb(f"A_PauldronLame.{s}", (0.33 * x, 0.0, 1.52), (0.35 * x, 0.01, 1.44), 0.105, 0.085, "RevPlate", n=7, ridge=0.2))
        B(ua, f"A_PauldronTrim.{s}", add("cube", (0.33 * x, 0.0, 1.665), (0.01, 0.1, 0.02), mat="RevIron"))
        B(ua, f"A_PauldronSpike.{s}", add("cone", (0.36 * x, 0.02, 1.72), (0.03, 0.03, 0.1), (0, 28 * x, 0), "RevIron", vertices=4))
        B(ua, f"UnderArm.{s}", limb(f"UnderArm.{s}", (0.33 * x, 0.02, 1.5), (0.35 * x, 0.05, 1.24), 0.05, 0.045, "Cloth", n=6, ridge=0))
        B(ua, f"A_Rerebrace.{s}", limb(f"A_Rerebrace.{s}", (0.335 * x, 0.025, 1.46), (0.35 * x, 0.05, 1.26), 0.062, 0.055, "RevPlate", n=6, ridge=0.2))
        B(fa, f"A_Couter.{s}", add("cone", (0.355 * x, 0.1, 1.22), (0.055, 0.055, 0.05), (-90, 0, 0), "RevIron", vertices=4, depth=1))
        B(fa, f"UnderForearm.{s}", limb(f"UnderForearm.{s}", (0.35 * x, 0.04, 1.2), (0.37 * x, -0.09, 0.92), 0.045, 0.04, "Cloth", n=6, ridge=0))
        B(fa, f"A_Vambrace.{s}", limb(f"A_Vambrace.{s}", (0.352 * x, 0.035, 1.19), (0.37 * x, -0.085, 0.94), 0.058, 0.05, "RevPlate", n=6, ridge=0.25))
        B(fa, f"A_VambraceCuff.{s}", limb(f"A_VambraceCuff.{s}", (0.368 * x, -0.07, 0.97), (0.372 * x, -0.1, 0.91), 0.065, 0.072, "RevIron", n=6, ridge=0))
        B(h, f"Hand.{s}", add("cube", (0.37 * x, -0.13, 0.84), (0.04, 0.05, 0.05), mat="RevBone"))     # bony hand (under)
        B(h, f"A_Gauntlet.{s}", add("cube", (0.37 * x, -0.135, 0.845), (0.058, 0.07, 0.065), mat="RevPlate"))
        B(h, f"A_Knuckles.{s}", add("cube", (0.37 * x, -0.2, 0.84), (0.06, 0.02, 0.052), mat="RevIron"))

    # --- legs: slim cuisses, pointed poleyns, greaves; under-cloth; pointed sabatons (boots slot)
    for s, x in (("L", 1), ("R", -1)):
        th, sh, ft, toe = f"thigh.{s}", f"shin.{s}", f"foot.{s}", f"toe.{s}"
        B(th, f"UnderThigh.{s}", limb(f"UnderThigh.{s}", (HIP_X * x, 0, 0.98), (0.128 * x, 0, 0.58), 0.07, 0.058, "Cloth", n=6, ridge=0))
        B(th, f"A_Cuisse.{s}", limb(f"A_Cuisse.{s}", (HIP_X * x, -0.005, 0.95), (0.128 * x, -0.01, 0.6), 0.08, 0.066, "RevPlate", n=6, ridge=0.3))
        B(sh, f"A_Poleyn.{s}", add("cone", (0.129 * x, -0.075, 0.555), (0.06, 0.06, 0.055), (90, 0, 0), "RevIron", vertices=4, depth=1))
        B(sh, f"A_PoleynWing.{s}", add("cube", (0.185 * x, -0.035, 0.555), (0.01, 0.04, 0.045), (0, 0, -25 * x), "RevPlate"))
        B(sh, f"UnderShin.{s}", limb(f"UnderShin.{s}", (0.129 * x, 0, 0.55), (FOOT_X * x, 0, 0.12), 0.055, 0.045, "Cloth", n=6, ridge=0))
        B(sh, f"A_Greave.{s}", limb(f"A_Greave.{s}", (0.129 * x, -0.005, 0.52), (FOOT_X * x, -0.005, 0.2), 0.064, 0.05,
                                   "RevPlate", n=6, ridge=0.35, mid=(0.3, 0.07)))
        bx = FOOT_X * x
        B(ft, f"UnderFoot.{s}", loft(f"UnderFoot.{s}", [boot_section(bx, 0.07, 0.035, 0.01, 0.1),
                                                       boot_section(bx, -0.12, 0.042, 0.01, 0.06)], "RevBone"))
        B(toe, f"UnderToes.{s}", loft(f"UnderToes.{s}", [boot_section(bx, -0.12, 0.042, 0.01, 0.06),
                                                        boot_section(bx, -0.25, 0.03, 0.01, 0.04)], "RevBone"))
        B(sh, f"F_Cuff.{s}", limb(f"F_Cuff.{s}", (bx, 0, 0.09), (bx, 0, 0.24), 0.058, 0.066, "RevPlate", n=6, ridge=0.1))
        B(ft, f"F_Instep.{s}", loft(f"F_Instep.{s}", [boot_section(bx, 0.085, 0.05, 0.02, 0.15), boot_section(bx, 0.0, 0.056, 0.02, 0.14),
                                                     boot_section(bx, -0.12, 0.058, 0.02, 0.085)], "RevPlate"))
        B(ft, f"F_Heel.{s}", add("cube", (bx, 0.05, 0.012), (0.045, 0.045, 0.012), mat="Sole"))
        B(ft, f"F_SoleMid.{s}", add("cube", (bx, -0.05, 0.012), (0.052, 0.07, 0.01), mat="Sole"))
        B(toe, f"F_Toe.{s}", loft(f"F_Toe.{s}", [boot_section(bx, -0.12, 0.058, 0.02, 0.085), boot_section(bx, -0.22, 0.05, 0.02, 0.07),
                                                 boot_section(bx, -0.31, 0.014, 0.02, 0.035)], "RevPlate"))
        B(toe, f"F_ToeRidge.{s}", add("cube", (bx, -0.2, 0.075), (0.008, 0.07, 0.008), (-8, 0, 0), "RevIron"))
        B(toe, f"F_SoleFront.{s}", add("cube", (bx, -0.2, 0.012), (0.05, 0.09, 0.01), mat="Sole"))


def build_underlayer(arm):
    """The revenant's under-cloth is part of build_body (Under* / Neck / Hand / Skull = body slot)."""
    toon_material("Skin", (0.12, 0.11, 0.075), (0.5, 0.47, 0.37), (0.88, 0.85, 0.72))   # unused; keeps old refs valid


# ---------------------------------------------------------------- run: long, quick strides
# The rocker's run was a heavy older sprint (hunched, weak hip extension, 9 deg toe-out, big hip
# sway) -> "waddle" on a slender body. The revenant runs tall and long: big thigh range, strong
# push-off with the TOE bending at the ball (the boot is no longer one rigid block), feet straight,
# little hip sway, the cloak trailing with the lean.
RUN_STRIDE = (50, 36)            # thigh forward / back swing (deg): long stride, real hip extension
RUN_TUCK = 70                    # swing knee fold: long legs read fine with a higher tuck
RUN_TOE_OFF = 0.3
RUN_LEAN = 9
RUN_FOOT_PITCH = [(0, -16), (0.08, 0), (0.2, 0), (0.33, 42), (0.5, 34), (0.78, 2), (0.92, -14), (1.0, -16)]
RUN_TOE = [(0, -4), (0.1, 0), (0.2, -8), (0.33, -44), (0.42, -20), (0.6, -4), (0.9, -10), (1.0, -4)]   # toe stays on the ground at push-off
RUN_LIFT = [(0, 0.0), (0.1, -0.05), (0.3, 0.0, linear), (0.6, 0.1), (1.0, 0.0)]
RUN_CYCLE = (12, 20)             # 0.6 s per stride (retimed in Godot to the run speed)


def leg_run(side, q, pelvis_yaw=0.0):
    q %= 1.0
    sgn = 1 if side == "L" else -1
    c = math.cos(2 * math.pi * _run_warp(q))
    thigh = -c * (RUN_STRIDE[0] if c > 0 else RUN_STRIDE[1])
    if q < RUN_TOE_OFF:     # stance: loads on contact, drives off straight
        u = q / RUN_TOE_OFF
        knee = 16 + (4 - 16) * u + 16 * bump(q - 0.1, 0.06)
    else:                   # swing: heel tucks up behind, then the shin reaches long for the next contact
        u = (q - RUN_TOE_OFF) / (1.0 - RUN_TOE_OFF)
        knee = 4 + 6 * u + RUN_TUCK * math.sin(math.pi * min(u / 0.78, 1.0)) ** 1.4
    foot = -(thigh + knee) + track(RUN_FOOT_PITCH, q)
    return [(f"thigh.{side}", 'X', thigh), (f"thigh.{side}", 'Y', -1.5 * sgn),
            (f"shin.{side}", 'X', knee), (f"foot.{side}", 'X', foot),
            (f"toe.{side}", 'X', track(RUN_TOE, q)),
            (f"foot.{side}", 'Z', TOE_OUT * sgn - pelvis_yaw)]


def anim_run(p):
    c = math.cos(2 * math.pi * p)
    s2 = (2 * p) % 1.0
    lift = track(RUN_LIFT, s2)
    dip = -lift / 0.05 if lift < 0 else 0.0
    lean = RUN_LEAN + 3 * dip
    twist = 8 * c
    yaw = -6 * c
    rots = HUNCH + [
        ("pelvis", 'Z', yaw), ("pelvis", 'Y', 1.2 * math.sin(2 * math.pi * p)),
        ("spine", 'X', lean), ("chest", 'Z', twist + 4 * c),
        ("head", 'X', -0.6 * lean + 2 * dip), ("head", 'Z', -4 * c),
    ] + leg_run("L", p, yaw) + leg_run("R", p + 0.5, yaw)
    lag = track(RUN_LIFT, (s2 - 0.1) % 1.0)
    guitar = hold_placement(lean, twist, dz=0.4 * lag, pitch=7 * math.sin(2 * math.pi * p), roll=3 * dip)
    return dict(rots=rots, plant=True, lift=lift, guitar=guitar, hands=PLAY_GRIP, body=(lean + 16, twist))


ANIMS["run"] = (lambda p, socks: anim_run(p), RUN_CYCLE[0], RUN_CYCLE[1], 128)


# ---------------------------------------------------------------- plant every clip
# sprite-poc's idle / strum / swing use fixed lifts tuned to the rocker's legs; plant the soles on
# the ground instead (knee bends then lower the body by themselves).
def _planted(fn):
    def g(p, socks):
        f = fn(p, socks)
        if not f.get("plant"):
            f["plant"] = True
            f["lift"] = 0.0
        return f
    return g


for _name in ("idle", "strum", "swing", "walk", "cast"):
    _fn, _n, _fps, _canvas = ANIMS[_name]
    ANIMS[_name] = (_planted(_fn), _n, _fps, _canvas)
