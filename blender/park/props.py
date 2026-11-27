"""Buck'n Cluck Land props as real 3D models (they replace the flat 2D prop art; seen only from the game camera).

Run headless:
    blender -b -P blender/park/props.py
    godot --headless --path . --import
Writes assets/park/props/<name>.glb (+ blender/park/props.blend): lamp, bench, bin, coop, cart, sign, stage.
STATIC PARK MODEL CONTRACT: see park_common.py (origin = footprint centre on the ground, front = Blender -Y =
toward the camera, collision = ground AABB).
Empties: lamp `light` (the globe centre); stage `stand` (deck top centre = where Buck's feet go).
Recommended views (canvas px, camera target m) are in VIEWS below.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "park_common.py")).read())

OUT = os.path.join(REPO, "assets", "park", "props")
VIEWS = {"lamp": (96, 1.8), "bench": (64, 0.5), "bin": (48, 0.5), "coop": (112, 1.2), "cart": (80, 1.1),
         "sign": (64, 1.2), "stage": (320, 2.4)}


def two_mat(o, mats, pick):
    """Give o a second material and set each face's index with pick(face) -> 0 / 1."""
    o.data.materials.append(bpy.data.materials[mats[1]])
    for p in o.data.polygons:
        p.material_index = pick(p)
    return o


# ---------------------------------------------------------------- lamp
def build_lamp():
    objs = [cyl((0, 0, 0), 0.24, 0.12, "Iron", n=8), cyl((0, 0, 0.12), 0.17, 0.22, "Iron", n=8)]
    objs.append(limb("Pole", (0, 0, 0.3), (0, 0, 3.05), 0.08, 0.065, "Iron", n=8, ridge=0))
    for z in (0.42, 1.2, 2.2):
        objs.append(cyl((0, 0, z), 0.11, 0.08, "Gold", n=8))
    objs.append(cyl((0, 0, 2.98), 0.17, 0.08, "Gold", n=8))                       # globe collar
    objs.append(sphere((0, 0, 3.3), 0.27, "LampGlow", seg=10, rings=7, sz=0.3))
    objs.append(add("cone", (0, 0, 3.66), (0.22, 0.22, 0.12), mat="Iron", vertices=8))   # cap
    objs.append(sphere((0, 0, 3.8), 0.06, "Gold"))
    for s in (-1, 1):                                                             # curly arms under the globe
        objs.append(box_between(f"Arm{s}", (0, 0, 2.7), (s * 0.24, 0, 3.0), 0.05, 0.05, "Iron", up=Vector((0, 1, 0))))
    return objs, [empty("light", (0, 0, 3.3))]


# ---------------------------------------------------------------- bench
def build_bench():
    objs = []
    for k in range(3):                                                            # seat slats
        objs.append(cube((0, -0.16 + 0.14 * k, 0.46), (0.88, 0.055, 0.03), "BoothWood"))
    for k in range(3):                                                            # backrest slats, leaning back
        z = 0.62 + 0.13 * k
        objs.append(cube((0, 0.2 + 0.03 * k, z), (0.88, 0.025, 0.05), "BoothWood", rot=(-12, 0, 0)))
    for x in (-0.78, 0.78):                                                       # cast-iron ends
        objs.append(cube((x, -0.18, 0.22), (0.035, 0.035, 0.22), "Iron"))
        objs.append(cube((x, 0.18, 0.4), (0.035, 0.035, 0.4), "Iron"))
        objs.append(cube((x, 0.0, 0.42), (0.035, 0.2, 0.03), "Iron"))
        objs.append(cube((x, -0.05, 0.68), (0.04, 0.24, 0.03), "Iron"))           # armrest
        objs.append(cube((x, -0.27, 0.6), (0.035, 0.035, 0.1), "Iron"))
    return objs, []


# ---------------------------------------------------------------- bin
def build_bin():
    body = cyl((0, 0, 0.0), 0.3, 0.88, "CoasterRed", n=16)
    def stripe(face):
        if abs(face.normal.z) > 0.9:                                             # caps
            return 0
        a = math.atan2(face.center.y, face.center.x)
        return int((a + math.pi) / (2 * math.pi) * 8) % 2
    two_mat(body, ("CoasterRed", "CoasterWhite"), stripe)
    objs = [body, cyl((0, 0, 0.84), 0.33, 0.07, "Iron", n=16)]
    objs.append(sphere((0, 0, 0.92), 0.28, "Iron", seg=12, rings=6, sz=0.12))      # domed lid
    objs.append(cube((0, 0, 1.06), (0.09, 0.03, 0.03), "Gold"))                   # handle
    objs.append(cyl((0, 0, 0.0), 0.31, 0.05, "Iron", n=16))
    objs.append(sphere((0.14, -0.2, 0.9), 0.05, "Popcorn"))                        # popcorn peeking out
    return objs, []


# ---------------------------------------------------------------- coop
def build_coop():
    W2, D2, Z0, ZW, ZR = 1.1, 0.8, 0.3, 1.55, 2.35                               # half sizes, floor, eave, ridge
    objs = []
    for x in (-W2 + 0.1, W2 - 0.1):
        for y in (-D2 + 0.1, D2 - 0.1):
            objs.append(cube((x, y, Z0 / 2), (0.07, 0.07, Z0 / 2), "BoothDark"))
    objs.append(cube((0, 0, (Z0 + ZW) / 2), (W2, D2, (ZW - Z0) / 2), "BarnRed"))
    for x in (-W2, W2):                                                           # white corner trims
        for y in (-D2, D2):
            objs.append(cube((x, y, (Z0 + ZW) / 2), (0.05, 0.05, (ZW - Z0) / 2), "CoasterWhite"))
    for k in range(1, 6):                                                         # board lines on the front
        x = -W2 + 2 * W2 * k / 6
        objs.append(cube((x, -D2 - 0.005, (Z0 + ZW) / 2), (0.012, 0.01, (ZW - Z0) / 2), "BoothDark"))
    gable = [[(-W2, y, ZW), (0, y, ZR), (W2, y, ZW)] for y in (-D2, D2)]          # front/back gable prism
    objs.append(loft("Gable", gable, "BarnRed"))
    over = 0.15
    for s in (-1, 1):                                                             # shingled roof slopes
        objs.append(box_between(f"Ridge{s}", (0, -D2 - over, ZR + 0.06), (0, D2 + over, ZR + 0.06), 0.1, 0.08, "Iron"))
        a = Vector((s * (W2 + over), 0, ZW - over * 0.7))
        b = Vector((0, 0, ZR + 0.05))
        d = (b - a)
        n = 4
        for k in range(n):                                                        # shingle courses
            p0 = a + d * (k / n)
            p1 = a + d * ((k + 1) / n)
            objs.append(box_between(f"Course{s}{k}", p0, p1, 2 * (D2 + over), 0.07,
                                    "Shingle" if k % 2 == 0 else "Iron"))
    # door with a white X, nest window with straw, a rooster on the ridge
    dy = -D2 - 0.02
    objs.append(cube((0, dy, 0.78), (0.32, 0.02, 0.42), "BoothDark"))
    for a, b in (((-0.3, 0.38), (0.3, 1.18)), ((0.3, 0.38), (-0.3, 1.18))):
        objs.append(box_between("X", (a[0], dy - 0.02, a[1]), (b[0], dy - 0.02, b[1]), 0.07, 0.03, "CoasterWhite",
                                up=Vector((0, -1, 0))))
    for z in (0.38, 1.18):
        objs.append(cube((0, dy - 0.02, z), (0.33, 0.02, 0.035), "CoasterWhite"))
    for x in (-0.32, 0.32):
        objs.append(cube((x, dy - 0.02, 0.78), (0.035, 0.02, 0.42), "CoasterWhite"))
    objs.append(cube((-0.72, dy, 1.15), (0.2, 0.02, 0.15), "Ebony"))
    objs.append(cube((-0.72, dy - 0.03, 1.04), (0.2, 0.03, 0.05), "Straw"))
    objs.append(cube((-0.72, dy - 0.03, 1.31), (0.22, 0.03, 0.03), "CoasterWhite"))
    objs.append(cube((0.0, dy, 1.85), (0.12, 0.02, 0.12), "CoasterWhite", rot=(0, 45, 0)))   # gable vent
    # ramp down to the ground
    objs.append(box_between("Ramp", (0, -D2 - 0.05, Z0 + 0.05), (0, -D2 - 0.75, 0.04), 0.55, 0.05, "BoothWood"))
    for k in range(4):
        t = (k + 0.5) / 4
        objs.append(box_between(f"Cleat{k}", (-0.25, -D2 - 0.05 - 0.7 * t, Z0 + 0.09 - 0.26 * t),
                                (0.25, -D2 - 0.05 - 0.7 * t, Z0 + 0.09 - 0.26 * t), 0.04, 0.03, "BoothDark"))
    objs.append(cube((0.0, 0.0, ZR + 0.15), (0.02, 0.02, 0.12), "Iron"))          # weathervane rooster
    objs.append(cube((0.03, 0.0, ZR + 0.32), (0.1, 0.02, 0.06), "Iron"))
    objs.append(cube((0.1, 0.0, ZR + 0.4), (0.03, 0.02, 0.06), "Iron"))
    objs.append(cube((-0.08, 0.0, ZR + 0.38), (0.03, 0.02, 0.07), "Iron"))
    return objs, []


# ---------------------------------------------------------------- popcorn cart
def build_cart():
    objs = [cube((0, 0, 0.66), (0.62, 0.34, 0.24), "CoasterRed")]
    objs.append(cube((0, 0, 0.9), (0.66, 0.38, 0.03), "Gold"))
    objs.append(cube((0, -0.35, 0.62), (0.5, 0.01, 0.16), "CoasterYellow"))         # front panel
    for x in (-0.25, 0.0, 0.25):                                                  # little stars on it
        objs.append(cube((x, -0.37, 0.62), (0.06, 0.01, 0.06), "CoasterRed", rot=(0, 45, 0)))
    for x in (-0.4, 0.4):                                                         # wagon wheels, faces to the camera
        for y in (-0.4, 0.4):
            objs.append(cyl((x, y, 0.3), 0.3, 0.06, "Iron", rot=(90, 0, 0), n=12))
            objs.append(cyl((x, y - 0.04 * (1 if y < 0 else -1), 0.3), 0.07, 0.05, "Gold", rot=(90, 0, 0), n=8))
            for a in range(2):
                ang = a * math.pi / 2 + math.pi / 4
                dy = -0.04 if y < 0 else 0.04
                objs.append(box_between(f"Spoke{x}{y}{a}", (x - 0.25 * math.cos(ang), y + dy, 0.3 - 0.25 * math.sin(ang)),
                                        (x + 0.25 * math.cos(ang), y + dy, 0.3 + 0.25 * math.sin(ang)), 0.04, 0.03,
                                        "Gold", up=Vector((0, 1, 0))))
    objs.append(box_between("Handle", (0.62, 0.25, 0.85), (0.95, 0.25, 1.0), 0.04, 0.04, "Iron", up=Vector((0, 1, 0))))
    # glass-box frame (no panes: the popcorn shows) heaped with popcorn
    for x in (-0.5, 0.5):
        for y in (-0.27, 0.27):
            objs.append(cube((x, y, 1.2), (0.03, 0.03, 0.28), "Gold"))
    objs.append(cube((0, 0, 1.48), (0.53, 0.3, 0.025), "Gold"))
    objs.append(cube((0, 0, 0.96), (0.5, 0.27, 0.04), "Glass"))
    for k in range(34):
        x = -0.42 + 0.84 * ((k * 0.618) % 1.0)
        y = -0.2 + 0.4 * ((k * 0.382 + 0.1) % 1.0)
        z = 1.02 + 0.22 * (1 - abs(x) / 0.5) * ((k * 0.73) % 1.0)
        objs.append(sphere((x, y, z), 0.07, "Popcorn" if k % 5 else "CoasterYellow", seg=6, rings=4))
    # striped canopy on four posts
    for x in (-0.55, 0.55):
        for y in (-0.3, 0.3):
            objs.append(cyl((x, y, 1.5), 0.025, 0.6, "Gold", n=6))
    stripes_x(objs, -0.7, 0.7, -0.45, 0.45, 2.05, 2.15, 6, ["CoasterRed", "CoasterWhite"])
    scallops(objs, -0.7, 0.7, -0.46, 2.05, 6, ["CoasterRed", "CoasterWhite"], depth=0.14)
    objs.append(sphere((0, 0, 2.25), 0.07, "Gold"))
    return objs, []


# ---------------------------------------------------------------- arrow sign
def build_sign():
    objs = [limb("SignPost", (0, 0.05, 0), (0, 0.05, 2.25), 0.07, 0.06, "BoothWood", n=6, ridge=0)]
    objs.append(cube((0, 0.05, 0.05), (0.14, 0.14, 0.05), "BoothDark"))
    zc = 1.85
    objs.append(cube((0.05, 0, zc), (0.55, 0.05, 0.2), "CoasterYellow"))                       # board
    objs.append(loft("Tip", [[(0.6, y, zc + 0.3), (0.95, y, zc), (0.6, y, zc - 0.3)] for y in (-0.05, 0.05)],
                     "CoasterYellow"))                                                           # arrow head
    objs.append(cube((0.25, -0.06, zc), (0.28, 0.01, 0.045), "CoasterRed"))                     # painted arrow
    objs.append(loft("PaintTip", [[(0.5, y, zc + 0.12), (0.72, y, zc), (0.5, y, zc - 0.12)] for y in (-0.07, -0.06)],
                     "CoasterRed"))
    # flat painted chicken head on the left of the board (no 3D beak: it's a sign)
    hx = -0.3
    objs.append(cyl((hx, -0.07, zc), 0.15, 0.02, "HenFeather", rot=(90, 0, 0), n=10))
    for k, dx in enumerate((-0.06, 0.0, 0.06)):
        objs.append(cube((hx + dx, -0.07, zc + 0.17 + 0.02 * (k == 1)), (0.035, 0.01, 0.05), "ChickenComb"))
    objs.append(loft("Beak", [[(hx - 0.13, y, zc + 0.03), (hx - 0.26, y, zc - 0.02), (hx - 0.13, y, zc - 0.06)]
                              for y in (-0.09, -0.08)], "ChickenBeak"))
    objs.append(cube((hx - 0.05, -0.09, zc + 0.04), (0.025, 0.01, 0.025), "Ebony"))
    objs.append(cube((hx - 0.08, -0.09, zc - 0.12), (0.03, 0.01, 0.04), "ChickenComb"))           # wattle
    for z in (zc + 0.2, zc - 0.2):
        objs.append(cube((0.05, -0.055, z), (0.56, 0.01, 0.015), "BoothWood"))               # frame
    return objs, []


# ---------------------------------------------------------------- Buck's big bandstand
def build_stage():
    W2, D2, H = 4.5, 2.0, 0.8
    objs = [cube((0, 0, H / 2), (W2, D2, H / 2), "BoothWood")]
    for k in range(1, 8):                                                         # deck plank lines
        objs.append(cube((0, -D2 + 2 * D2 * k / 8, H + 0.003), (W2, 0.015, 0.005), "BoothDark"))
    n = 18
    for i in range(n):                                                            # striped skirt
        x = -W2 + 2 * W2 * (i + 0.5) / n
        objs.append(cube((x, -D2 - 0.01, H / 2 - 0.05), (W2 / n, 0.02, H / 2 - 0.08), "CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    objs.append(cube((0, -D2 - 0.03, H - 0.04), (W2 + 0.05, 0.04, 0.05), "Gold"))     # deck edge trim
    for i in range(16):                                                           # footlights
        objs.append(sphere((-W2 + 0.3 + (2 * W2 - 0.6) * i / 15, -D2 + 0.12, H + 0.06), 0.06, "BulbGlow", seg=6, rings=4))
    # steps up the front-left corner
    for k in range(3):
        objs.append(cube((-W2 + 0.9, -D2 - 0.25 - 0.3 * k, H * (3 - k) / 4 / 2), (0.55, 0.15, H * (3 - k) / 4 / 2), "BoothWood"))
    # backdrop: gold posts, striped curtain, scalloped valance, bunting, bulb arch
    by = D2 - 0.2
    top = 5.0
    for x in (-W2 + 0.15, W2 - 0.15):
        objs.append(cyl((x, by, H), 0.12, top - H + 0.3, "Gold", n=8))
        objs.append(sphere((x, by, top + 0.4), 0.2, "Gold"))
    n = 14
    for i in range(n):
        x = -W2 + 0.3 + (2 * W2 - 0.6) * (i + 0.5) / n
        objs.append(cube((x, by, (H + top) / 2), ((2 * W2 - 0.6) / n / 2, 0.06, (top - H) / 2),
                         "CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    objs.append(cube((0, by - 0.02, top + 0.08), (W2 - 0.1, 0.1, 0.1), "Gold"))
    scallops(objs, -W2 + 0.3, W2 - 0.3, by - 0.09, top, 14, ["CoasterRed", "CoasterYellow"], depth=0.35)
    for i in range(13):                                                           # bulbs along the top bar
        objs.append(sphere((-W2 + 0.6 + (2 * W2 - 1.2) * i / 12, by - 0.12, top + 0.08), 0.07, "BulbGlow", seg=6, rings=4))
    for k in range(5):                                                            # big painted stars on the curtain
        x = -3.2 + 1.6 * k
        z = 3.8 if k % 2 == 0 else 3.2
        objs.append(cube((x, by - 0.08, z), (0.22, 0.02, 0.22), "CoasterYellow", rot=(0, 45, 0)))
        objs.append(cube((x, by - 0.09, z), (0.22, 0.02, 0.22), "CoasterYellow"))
    for s in (-1, 1):                                                             # side speaker stacks
        x = s * (W2 - 0.6)
        objs.append(cube((x, by - 0.45, H + 0.55), (0.4, 0.3, 0.55), "Ebony"))
        objs.append(cyl((x, by - 0.75, H + 0.75), 0.22, 0.03, "Iron", rot=(90, 0, 0), n=10))
        objs.append(cyl((x, by - 0.75, H + 0.3), 0.14, 0.03, "Iron", rot=(90, 0, 0), n=10))
    return objs, [empty("stand", (0, 0, H))]


BUILD = {"lamp": build_lamp, "bench": build_bench, "bin": build_bin, "coop": build_coop, "cart": build_cart,
         "sign": build_sign, "stage": build_stage}


if True:
    reset_scene()
    park_materials()
    x = 0.0
    for name, fn in BUILD.items():
        objs, socks = fn()
        m = export_model(OUT, name, objs, socks)
        for o in [m] + list(socks):
            o.location.x += x
            if o in socks:
                o.name = f"{name}.{o.name}"
        x += 10.0 if name == "stage" else 3.0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "props.blend"))
