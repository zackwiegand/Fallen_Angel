"""Buck: Buck'n Cluck Land's boss. Very tall, thin, eerie; red-and-white striped bucket on his head, pale
featureless mask, dark long coat, white gloves, playing the "Goobson" (white single-cut, red arcade buttons).

Run headless:
    blender -b -P blender/enemies/buck.py
    godot --headless --path . --import
Writes assets/enemies/buck/buck.glb (rig + body + guitar + clips) (+ blender/enemies/buck.blend).

Pose: a spider squat in every clip: very long thin limbs, hips dropped SQUAT, feet planted wide (FEET), knees
splayed out to the sides, elbows flared, torso hunched HUNCH deg over the guitar, head tilted back up at you.
Guitar: his white signature Les Paul, modelled at real size (single cut, carved top, black/white binding, oversized
open-book headstock 3+3, black unmarked board, 2 humbuckers, tune-o-matic + stop bar, 4 knobs + toggle, 2 red
arcade kill-switch buttons), scaled by G. No logo.
Size: GIANT, 2-3 storeys: modelled at "human" proportions (bucket top 3.25 m) and exported with the whole rig
scaled by GIANT (2.5) -> bucket top ~8.1 m = 3.4x the rocker (head top 2.36 m). One pixel scale: he is big in 3D,
never scaled as a sprite. Needs a 256 px canvas, camera target ~4.0 m (see BuckRig).
Bucket: worn straight on the head like a helmet, pulled down to the brow; plain white mask face below it
(dark eye holes, faint nose, mouth line). Hands: the IK targets are corrected each frame so the PALM (not the
wrist) lands on the guitar's fret / strum points.
Faces -Y, left = +X, ground z = 0. The guitar is a rigid prop on the `guitar` bone (child of `spine`); both hands
are IK'd to its sockets every frame (FRET on the neck, STRUM over the body), sprite-poc style.

Clips (seconds):
    idle 3.2 loop    eerie slow sway, head tilts, fingers barely moving on the neck
    shred 0.8 loop   fast tremolo picking, fret hand runs up and down the neck, head nods, body rocks
No events (no boss fight yet).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "enemy_common.py")).read())

OUT = os.path.join(ASSETS, "enemies", "buck", "buck.glb")


# ---------------------------------------------------------------- materials
def buck_materials():
    toon_material("BuckSuit", (0.006, 0.006, 0.012), (0.03, 0.03, 0.05), (0.1, 0.1, 0.16))
    toon_material("BuckMask", (0.22, 0.22, 0.24), (0.62, 0.62, 0.64), (0.93, 0.93, 0.9))
    toon_material("BuckGlove", (0.3, 0.3, 0.32), (0.75, 0.75, 0.76), (1.0, 1.0, 0.98))
    toon_material("BuckRed", (0.2, 0.0, 0.005), (0.75, 0.025, 0.025), (1.0, 0.13, 0.09))
    toon_material("BuckWhite", (0.3, 0.27, 0.24), (0.78, 0.74, 0.68), (1.0, 0.98, 0.92))
    toon_material("GoobsonWhite", (0.32, 0.32, 0.35), (0.8, 0.8, 0.82), (1.0, 1.0, 1.0), spec=True)
    toon_material("Ebony", (0.004, 0.004, 0.005), (0.02, 0.02, 0.022), (0.08, 0.08, 0.09))
    toon_material("Chrome", (0.08, 0.08, 0.09), (0.4, 0.4, 0.42), (0.92, 0.92, 0.95), spec=True)
    toon_material("BuckButton", None, None, None, emit=(1.0, 0.05, 0.04))


# ---------------------------------------------------------------- rig
UP = 0.45                                            # torso raised by this vs the old rig: longer legs
BONES = {
    "root":   ((0, 0, 0), (0, 0.1, 0), None),
    "hips":   ((0, 0, 1.45 + UP), (0, 0, 1.6 + UP), "root"),
    "spine":  ((0, 0, 1.6 + UP), (0, 0, 2.3 + UP), "hips"),
    "head":   ((0, 0, 2.34 + UP), (0, 0, 2.6 + UP), "spine"),
    "guitar": ((-0.05, -0.3, 1.5 + UP), (-0.05, -0.3, 1.6 + UP), "spine"),
}
# long thin spider limbs: arms ~0.72 m per segment, legs ~0.92 m (human scale, before GIANT)
SHOULDER = {s: Vector((0.25 * x, 0.0, 2.26 + UP)) for s, x in (("L", 1), ("R", -1))}
ELBOW = {s: Vector((0.33 * x, 0.02, 1.98 + UP - 0.45)) for s, x in (("L", 1), ("R", -1))}
WRIST = {s: Vector((0.33 * x, -0.02, 1.27)) for s, x in (("L", 1), ("R", -1))}
HIP = {s: Vector((0.12 * x, 0.0, 1.47 + UP)) for s, x in (("L", 1), ("R", -1))}
KNEE = {s: Vector((0.14 * x, -0.03, 1.0)) for s, x in (("L", 1), ("R", -1))}
ANKLE = {s: Vector((0.14 * x, 0.0, 0.09)) for s, x in (("L", 1), ("R", -1))}
for _s, _x in (("L", 1), ("R", -1)):
    BONES.update({
        f"upper_arm.{_s}": (tuple(SHOULDER[_s]), tuple(ELBOW[_s]), "spine"),
        f"forearm.{_s}":   (tuple(ELBOW[_s]), tuple(WRIST[_s]), f"upper_arm.{_s}"),
        f"hand.{_s}":      (tuple(WRIST[_s]), (0.33 * _x, -0.02, 1.09), f"forearm.{_s}"),
        f"thigh.{_s}":     (tuple(HIP[_s]), tuple(KNEE[_s]), "hips"),
        f"shin.{_s}":      (tuple(KNEE[_s]), tuple(ANKLE[_s]), f"thigh.{_s}"),
        f"foot.{_s}":      (tuple(ANKLE[_s]), (0.14 * _x, -0.22, 0.02), f"shin.{_s}"),
    })
IK_CHAINS = []
for _s, _x in (("L", 1), ("R", -1)):
    IK_CHAINS += [(f"forearm.{_s}", WRIST[_s], (1.3 * _x, 0.3, 1.5)),            # elbows flared out wide, below the shoulders in the squat
                  (f"shin.{_s}", ANKLE[_s], (1.3 * _x, -0.55, 1.1))]           # knees splay out to the sides
ORIENT = ["foot.L", "foot.R"]

# the spider squat (every clip): hips dropped, feet planted wide, torso hunched over the guitar
SQUAT = 0.78                                         # root drop (m, human scale)
FEET = {s: Vector((0.5 * x, -0.08, 0.09)) for s, x in (("L", 1), ("R", -1))}
HUNCH = 26                                           # forward lean of the spine (deg)

# guitar frame: body centre at GUITAR_AT, neck along local +X tilted up toward his left shoulder. The guitar is
# modelled at REAL Les Paul size (body 0.44 x 0.33 m) and scaled by G as a whole.
GUITAR_AT = Vector((-0.05, -0.3, 1.5 + UP))
GUITAR_TILT = -34                                    # about Y: neck rises to the left (+X)
GUITAR_M = Matrix.Translation(GUITAR_AT) @ Matrix.Rotation(math.radians(GUITAR_TILT), 4, 'Y')
G = 2.1                                              # big and chunky: the guitar must read at a glance
GIANT = 2.5                                          # export scale of the whole rig (see the header)
PALM = 0.07                                          # palm centre below the wrist along the hand
STRUM_AT = Vector((-0.01 * G, -0.09, 0.0))           # picking hand over the strings between the pickups
FRET_RUN = (0.33 * G, 0.58 * G)                      # neck range for the fret hand (local x)


def part_group(bone):
    for key, grp in (("upper_arm", "arm"), ("forearm", "arm"), ("hand", "arm"),
                     ("thigh", "leg"), ("shin", "leg"), ("foot", "leg")):
        if bone.startswith(key):
            return f"{grp}.{bone[-1]}"
    return "body"


def quads(name, faces, mat):
    """Mesh from a list of quads/polys (each a list of 3D points), no shared vertices."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    for f in faces:
        bm.faces.new([bm.verts.new(p) for p in f])      # winding as given (counter-clockwise = outward);
    # no recalc_face_normals: on loose faces it guesses and flipped the bucket stripes inside out
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(bpy.data.materials[mat])
    return o


def ring_z(z, w, d, n=8, x0=0.0, y0=0.0):
    return [(x0 + math.sin(2 * math.pi * i / n) * w, y0 - math.cos(2 * math.pi * i / n) * d, z) for i in range(n)]


def in_guitar(obj):
    obj.matrix_world = GUITAR_M @ obj.matrix_world
    return obj


# ---------------------------------------------------------------- model
def build_model(rig):
    buck_materials()

    def B(bone, name, obj):
        bind(rig, obj, bone, name)

    S = "BuckSuit"
    # long coat: skirt to the knees on the hips, narrow torso + square shoulders on the spine
    u = UP
    # short coat skirt (tails to just below the hips: the splayed legs come out from under it)
    B("hips", "CoatSkirt", loft("CoatSkirt", [ring_z(1.42 + u - 0.12, 0.23, 0.17), ring_z(1.5 + u, 0.2, 0.15),
                                              ring_z(1.6 + u, 0.16, 0.12)], S))
    B("spine", "CoatTorso", loft("CoatTorso", [ring_z(1.58 + u, 0.16, 0.12), ring_z(1.95 + u, 0.19, 0.12),
                                               ring_z(2.22 + u, 0.27, 0.12), ring_z(2.32 + u, 0.2, 0.1),
                                               ring_z(2.38 + u, 0.07, 0.06)], S))
    B("spine", "Tie", add("cone", (0, -0.125, 2.1 + u), (0.035, 0.02, 0.2), (180, 0, 0), "BuckRed", vertices=4))
    B("spine", "Collar", add("cone", (0, -0.1, 2.3 + u), (0.08, 0.04, 0.05), (180, 0, 0), "BuckWhite", vertices=4))

    # head: pale featureless egg under the bucket
    B("head", "Mask", add("uv_sphere", (0, -0.01, 2.45 + u), (0.13, 0.14, 0.21), mat="BuckMask", segments=8, ring_count=6))
    B("head", "Neck", limb("Neck", (0, 0, 2.3 + u), (0, 0, 2.42 + u), 0.05, 0.05, "BuckMask", n=6, ridge=0))
    # mask face: eye holes, faint nose, small mouth line (expressionless)
    for x in (-1, 1):
        B("head", "EyeHole", add("uv_sphere", (0.05 * x, -0.13, 2.49 + u), (0.032, 0.014, 0.024), mat="Ebony",
                                 segments=6, ring_count=4))
    B("head", "Nose", add("cone", (0, -0.152, 2.43 + u), (0.018, 0.014, 0.035), (0, 0, 0), "BuckMask", vertices=4))
    B("head", "Mouth", add("cube", (0, -0.135, 2.355 + u), (0.04, 0.008, 0.007), mat="Ebony"))
    # bucket helmet: worn upside down, straight, pulled down to the brow: the wide opening rings the head, the
    # narrower closed bottom is the top of the helmet. 12 vertical red / white stripes, a red lid (a red one dead centre
    # front). The rim sits high enough that the eyes show under it from the 38 deg camera.
    n, z0, z1, r0, r1 = 12, 2.63 + u, 3.3 + u, 0.24, 0.185
    stripes = {"BuckRed": [], "BuckWhite": []}
    for i in range(n):
        a0, a1 = 2 * math.pi * (i - 0.5) / n, 2 * math.pi * (i + 0.5) / n
        f = [(math.sin(a0) * r0, -math.cos(a0) * r0, z0), (math.sin(a1) * r0, -math.cos(a1) * r0, z0),
             (math.sin(a1) * r1, -math.cos(a1) * r1, z1), (math.sin(a0) * r1, -math.cos(a0) * r1, z1)]
        stripes["BuckRed" if i % 2 == 0 else "BuckWhite"].append(f)
    for m, fs in stripes.items():
        B("head", f"Bucket{m}", quads(f"Bucket{m}", fs, m))
    B("head", "BucketTop", add("cylinder", (0, 0, z1 - 0.012), (r1 * 0.98, r1 * 0.98, 0.012), mat="BuckRed", vertices=16))
    B("head", "BucketInside", add("cylinder", (0, 0, z0 + 0.01), (r0 * 0.97, r0 * 0.97, 0.01), mat="Ebony", vertices=16))
    B("head", "BucketRim", add("torus", (0, 0, z1), (1, 1, 1), mat="BuckWhite", major_radius=r1, minor_radius=0.022,
                               major_segments=16, minor_segments=4))
    B("head", "BucketBand", add("torus", (0, 0, z0), (1, 1, 1), mat="BuckWhite", major_radius=r0, minor_radius=0.016,
                                major_segments=16, minor_segments=4))

    # arms: thin coat sleeves, white gloves with long fingers
    for s, x in (("L", 1), ("R", -1)):
        sh, el, wr = SHOULDER[s], ELBOW[s], WRIST[s]
        B(f"upper_arm.{s}", f"Sleeve.{s}", limb(f"Sleeve.{s}", sh, el, 0.055, 0.045, S, n=6, ridge=0))
        B(f"forearm.{s}", f"Forearm.{s}", limb(f"Forearm.{s}", el, wr, 0.045, 0.04, S, n=6, ridge=0))
        B(f"forearm.{s}", f"Cuff.{s}", limb(f"Cuff.{s}", el.lerp(wr, 0.9), wr, 0.05, 0.05, "BuckWhite", n=6, ridge=0))
        B(f"hand.{s}", f"Palm.{s}", add("cube", tuple(wr + Vector((0, -0.01, -0.06))), (0.04, 0.025, 0.06), mat="BuckGlove"))
        for k in range(4):
            B(f"hand.{s}", f"Finger{k}.{s}", add("cone", tuple(wr + Vector((0.025 * (k - 1.5), -0.015, -0.17))),
                                                  (0.011, 0.011, 0.07), (180, 0, 0), "BuckGlove", vertices=4))

    # legs: thin trousers, pointed shoes
    for s, x in (("L", 1), ("R", -1)):
        th, kn, an = HIP[s], KNEE[s], ANKLE[s]
        B(f"thigh.{s}", f"Thigh.{s}", limb(f"Thigh.{s}", th, kn, 0.065, 0.05, S, n=6, ridge=0))
        B(f"shin.{s}", f"Knee.{s}", add("uv_sphere", tuple(kn), (0.06, 0.06, 0.06), mat=S, segments=6, ring_count=4))
        B(f"shin.{s}", f"Shin.{s}", limb(f"Shin.{s}", kn, an, 0.05, 0.04, S, n=6, ridge=0))
        B(f"foot.{s}", f"Shoe.{s}", loft(f"Shoe.{s}", [ring_y(0.06, 0.05, 0.055, 0.05, n=6, x0=0.14 * x),
                                                         ring_y(-0.1, 0.035, 0.05, 0.035, n=6, x0=0.14 * x),
                                                         ring_y(-0.24, 0.02, 0.015, 0.015, n=6, x0=0.14 * x)], "Ebony"))

    build_les_paul(B)


# Les Paul body outline (real metres, guitar-local x along the neck, z across; +z = bass side, up when played):
# round lower bout at the butt, waist, smaller upper bout; on the treble side (-z) the single cutaway scoops in
# to the neck heel with the blunt treble horn.
LP_OUTLINE = [(-0.22, 0.0), (-0.212, 0.06), (-0.188, 0.11), (-0.148, 0.148), (-0.095, 0.165), (-0.04, 0.16),
              (0.005, 0.138), (0.04, 0.124), (0.075, 0.127), (0.115, 0.122), (0.155, 0.105), (0.19, 0.078),
              (0.212, 0.045), (0.22, 0.026),                                   # bass side up to the neck heel
              (0.205, -0.026), (0.17, -0.03), (0.145, -0.04), (0.132, -0.058),   # the cutaway
              (0.142, -0.08), (0.16, -0.095), (0.14, -0.112),                  # blunt treble horn
              (0.1, -0.124), (0.055, -0.126), (0.02, -0.13), (-0.02, -0.145),
              (-0.07, -0.162), (-0.12, -0.162), (-0.17, -0.132), (-0.205, -0.08)]
# "open book" headstock (oversized), from the nut (x 0.64) to the top: two lobes with a dip in the middle
LP_HEAD = [(0.64, -0.027), (0.71, -0.05), (0.8, -0.062), (0.845, -0.05), (0.83, 0.0),
           (0.845, 0.05), (0.8, 0.062), (0.71, 0.05), (0.64, 0.027)]
GS = Matrix.Scale(G, 4)


def lp(obj):
    """Place a real-size guitar part: scale by G, then into the guitar frame."""
    obj.matrix_world = GUITAR_M @ GS @ obj.matrix_world
    return obj


def _ring(pts, y, k=1.0, cx=0.0):
    return [(cx + (x - cx) * k, y, z * k) for x, z in pts]


def build_les_paul(B):
    W = "GoobsonWhite"
    # body: flat back, white sides, carved (arched) top
    B("guitar", "LpBody", lp(loft("LpBody", [_ring(LP_OUTLINE, 0.03), _ring(LP_OUTLINE, -0.018),
                                             _ring(LP_OUTLINE, -0.032, 0.8)], W)))
    # black-and-white multi-ply binding: a black band just inside the top edge (the white edge is the body)
    B("guitar", "LpBinding", lp(loft("LpBinding", [_ring(LP_OUTLINE, -0.0205, 0.975), _ring(LP_OUTLINE, -0.0235, 0.94)],
                                     "Ebony", caps=(False, False))))
    # neck (black ebony board, unmarked) with white binding down both edges
    B("guitar", "LpNeck", lp(add("cube", (0.43, -0.006, 0.0), (0.215, 0.012, 0.024), mat="Ebony")))
    for zz in (-1, 1):
        B("guitar", "LpNeckBind", lp(add("cube", (0.43, -0.017, 0.0245 * zz), (0.215, 0.004, 0.0028), mat=W)))
    # oversized open-book headstock: black face, white binding, 3 + 3 chrome tuners
    big = [(0.64 + (x - 0.64) * 1.12, z * 1.12) for x, z in LP_HEAD]
    B("guitar", "LpHead", lp(loft("LpHead", [_ring(big, 0.008), _ring(big, -0.008)], "Ebony")))
    B("guitar", "LpHeadBind", lp(loft("LpHeadBind", [_ring(big, -0.0085, 1.0, 0.64), _ring(big, -0.0085, 0.93, 0.64)],
                                      W, caps=(False, False))))
    for k in range(3):
        for zz in (-1, 1):
            x = 0.7 + 0.045 * k
            B("guitar", "LpTuner", lp(add("cylinder", (x, 0.0, zz * 0.072), (0.009, 0.009, 0.018), (0, 0, 0), "Chrome",
                                          vertices=6)))
            B("guitar", "LpKey", lp(add("cube", (x, 0.0, zz * 0.092), (0.011, 0.004, 0.008), mat="Chrome")))
    # two humbuckers (black, chrome surround), tune-o-matic bridge + stop tailpiece (chrome)
    for px in (0.045, -0.062):
        B("guitar", "LpRing", lp(add("cube", (px, -0.034, 0.0), (0.024, 0.003, 0.042), mat="Chrome")))
        B("guitar", "LpPickup", lp(add("cube", (px, -0.038, 0.0), (0.019, 0.004, 0.036), mat="Ebony")))
    B("guitar", "LpBridge", lp(add("cube", (-0.105, -0.037, 0.0), (0.006, 0.005, 0.04), mat="Chrome")))
    B("guitar", "LpTail", lp(add("cube", (-0.145, -0.036, 0.0), (0.008, 0.005, 0.044), mat="Chrome")))
    # four knobs (lower bout, treble side) + the toggle switch (upper bout, bass side)
    for kx, kz in ((-0.085, -0.085), (-0.13, -0.068), (-0.115, -0.122), (-0.16, -0.104)):
        B("guitar", "LpKnob", lp(add("cylinder", (kx, -0.04, kz), (0.013, 0.013, 0.009), (90, 0, 0), "Ebony", vertices=8)))
    B("guitar", "LpToggle", lp(add("cylinder", (0.125, -0.036, 0.09), (0.012, 0.012, 0.004), (90, 0, 0), "Ebony", vertices=8)))
    B("guitar", "LpToggleTip", lp(add("cylinder", (0.125, -0.05, 0.09), (0.004, 0.004, 0.014), (90, 0, 0), "Chrome",
                                      vertices=6)))
    # the two red arcade kill-switch buttons: chunky, black bezel, lower bout bass side (under the picking hand)
    for bx, bz in ((-0.11, 0.105), (-0.05, 0.118)):
        B("guitar", "LpButtonRing", lp(add("cylinder", (bx, -0.036, bz), (0.03, 0.03, 0.005), (90, 0, 0), "Ebony",
                                           vertices=12)))
        B("guitar", "LpButton", lp(add("cylinder", (bx, -0.046, bz), (0.022, 0.022, 0.009), (90, 0, 0), "BuckButton",
                                       vertices=12)))


# ---------------------------------------------------------------- animation helpers
def T(rig, name):
    return bpy.data.objects[f"IK.{name}"]


def guitar_space(rig):
    """Rest -> posed transform of the guitar bone (rig space): moves the sockets with the body."""
    pb = rig.pose.bones["guitar"]
    return pb.matrix @ pb.bone.matrix_local.inverted()


def _palm(rig, s):
    pb = rig.pose.bones[f"hand.{s}"]
    return pb.head + (pb.tail - pb.head).normalized() * PALM


def _reach(rig, s, goal, iters=4):
    """IK the arm so the palm centre (not the wrist) lands on goal: correct the wrist target by the miss."""
    t = T(rig, f"forearm.{s}")
    t.location = goal.copy()
    for _ in range(iters):
        bpy.context.view_layer.update()
        miss = goal - _palm(rig, s)
        if miss.length < 0.002:
            break
        t.location = t.location + miss


def hands(rig, fret_x, pick):
    """Fret hand gripping the neck at local x fret_x, picking hand over the strings + pick offset (local x, z),
    both following the guitar; palms land exactly on the guitar's front."""
    M = guitar_space(rig)
    _reach(rig, "L", M @ (GUITAR_M @ Vector((fret_x, -0.07, 0.0))))
    _reach(rig, "R", M @ (GUITAR_M @ (STRUM_AT + Vector((pick[0], 0.0, pick[1])))))


def body(rig, z=0.0, roll=0.0, yaw=0.0, lean=0.0, spine_roll=0.0, head=(0.0, 0.0, 0.0)):
    pb = rig.pose.bones["root"]
    rot_pivot(rig, "root", 'Z', yaw, (0, 0, 0))
    rot_pivot(rig, "root", 'Y', roll, (0, 0, 0))
    if z:
        pb.matrix = Matrix.Translation((0, 0, z)) @ pb.matrix
        bpy.context.view_layer.update()
    rot_pivot(rig, "spine", 'X', lean)
    rot_pivot(rig, "spine", 'Y', spine_roll)
    hp, hy, hr = head
    rot_pivot(rig, "head", 'X', hp)
    rot_pivot(rig, "head", 'Z', hy)
    rot_pivot(rig, "head", 'Y', hr)


def plant(rig):
    """Feet planted wide (the squat stance), whatever the body does above them."""
    for s in ("L", "R"):
        T(rig, f"shin.{s}").location = FEET[s]


def wave(p, k=1.0, ph=0.0):
    return math.sin(2 * math.pi * (k * p + ph))


# ---------------------------------------------------------------- clips
def anim_idle(p, rig):
    """Crouched like a spider: slow creepy bob down into the squat and a sideways sway, head ticking around."""
    sway = wave(p)
    bob = wave(p, 2, 0.1)
    tilt = track([(0, 0), (0.3, 0), (0.38, 18), (0.6, 18), (0.68, -10), (0.88, -10), (0.95, 0), (1, 0)], p)
    body(rig, z=-SQUAT + 0.05 * bob, roll=3.5 * sway, yaw=4 * wave(p, 1, 0.25), lean=HUNCH + 3 * bob,
         spine_roll=-4 * sway, head=(-HUNCH - 6, 10 * wave(p, 1, 0.3), tilt))
    plant(rig)
    hands(rig, FRET_RUN[0] + 0.06 + 0.03 * wave(p, 2), (0.0, 0.012 * wave(p, 4)))


def anim_shred(p, rig):
    """Deeper in the squat, rocking side to side, fast tremolo picking, fret hand racing up and down the neck."""
    body(rig, z=-SQUAT - 0.06 + 0.03 * wave(p, 4), roll=4 * wave(p, 1), yaw=5 * wave(p, 1, 0.25),
         lean=HUNCH + 6 + 4 * wave(p, 2, 0.1), spine_roll=-5 * wave(p, 1),
         head=(-HUNCH + 4 + 6 * wave(p, 2, 0.15), -8, 5 * wave(p, 1, 0.25)))
    plant(rig)
    run = track([(0, 0), (0.25, 1), (0.5, 0.3), (0.75, 0.85), (1, 0)], p)
    fx = FRET_RUN[0] + (FRET_RUN[1] - FRET_RUN[0]) * run
    hands(rig, fx, (0.0, 0.04 * wave(p, 8)))                       # tremolo picking


BUCK_ANIMS = {"idle": (anim_idle, 3.2), "shred": (anim_shred, 0.8)}

def build_giant():
    """build_enemy (enemy_common.py) with the export rig scaled by GIANT before export."""
    reset_scene()
    ctrl = build_rig("BuckCtrl", BONES)
    build_model(ctrl)
    add_constraints(ctrl, IK_CHAINS, ORIENT)
    rig = build_rig("Buck", BONES)
    reset_pose(ctrl)
    mesh = skin_parts(ctrl, rig, "BuckBody", part_group)
    bake(ctrl, rig, BUCK_ANIMS)
    rig.scale = (GIANT, GIANT, GIANT)
    bpy.context.view_layer.update()
    export(OUT, [rig, mesh])
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "enemies", "buck.blend"))


if not globals().get("BUCK_LIBRARY_ONLY"):
    build_giant()
