"""Buck'n Cluck Land dressing DRAFTS (awaiting the user's approval; Map Kit only, not placed in maps).

Run headless:
    blender -b -P blender/park/dressing.py
    godot --headless --path . --import
Writes assets/park/props/<name>.glb: balloon_cart, ticket_booth (Empty `light` in its lit window),
cotton_candy_stand. STATIC PARK MODEL CONTRACT: see park_common.py.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "park_common.py")).read())

OUT = os.path.join(REPO, "assets", "park", "props")
VIEWS = {"balloon_cart": (96, 1.4), "ticket_booth": (96, 1.4), "cotton_candy_stand": (80, 1.0)}
BALLOONS = ["CoasterRed", "CoasterYellow", "AwningBlue", "AwningGreen", "AwningPurple", "PlushPink"]


def wheel(objs, x, y, r=0.24):
    objs.append(cyl((x, y, r), r, 0.06, "Iron", rot=(90, 0, 0), n=12))
    objs.append(cyl((x, y - 0.035 * (1 if y < 0 else -1), r), 0.06, 0.05, "Gold", rot=(90, 0, 0), n=8))


def build_balloon_cart():
    objs = [cube((0, 0, 0.55), (0.42, 0.28, 0.2), "CoasterWhite")]
    stripes_x(objs, -0.42, 0.42, -0.29, -0.28, 0.36, 0.74, 6, ["CoasterRed", "CoasterWhite"])
    objs.append(cube((0, 0, 0.77), (0.45, 0.31, 0.03), "Gold"))
    for x in (-0.3, 0.3):
        wheel(objs, x, -0.3)
        wheel(objs, x, 0.3)
    objs.append(box_between("Handle", (0.42, 0.2, 0.7), (0.72, 0.2, 0.85), 0.035, 0.035, "Iron", up=Vector((0, 1, 0))))
    objs.append(cyl((0, 0.05, 0.8), 0.04, 0.9, "Iron"))                       # pole the strings tie to
    # a bunch of balloons on strings: chunky spheres, distinct colours, strings converging on the pole top
    rnd = [(-0.45, -0.1, 2.25), (0.0, -0.2, 2.45), (0.42, -0.05, 2.3), (-0.22, 0.2, 2.05), (0.25, 0.22, 2.1),
           (-0.05, 0.05, 2.75), (0.5, 0.25, 2.65), (-0.5, 0.25, 2.6)]
    for k, (x, y, z) in enumerate(rnd):
        mat = BALLOONS[k % len(BALLOONS)]
        objs.append(sphere((x, y, z), 0.2, mat, seg=10, rings=8, sz=0.24))
        objs.append(cube((x, y, z - 0.25), (0.035, 0.035, 0.03), mat))             # the knot
        objs.append(box_between(f"String{k}", (0, 0.05, 1.7), (x, y, z - 0.27), 0.008, 0.008, "CoasterWhite",
                                up=Vector((0, 1, 0))))
    return objs, []


def build_ticket_booth():
    W2, D2 = 0.75, 0.65
    objs = [cube((0, 0, 1.05), (W2, D2, 1.05), "CoasterWhite")]
    stripes_x(objs, -W2, W2, -D2 - 0.01, -D2, 0.0, 2.1, 7, ["CoasterRed", "CoasterWhite"])
    objs.append(cube((0, -D2 - 0.02, 1.35), (0.45, 0.02, 0.35), "BoothDark"))     # window frame
    objs.append(cube((0, -D2 - 0.035, 1.35), (0.38, 0.01, 0.28), "LampGlow"))     # the lit window
    for x in (-0.13, 0.13):                                                         # window bars
        objs.append(cube((x, -D2 - 0.05, 1.35), (0.015, 0.01, 0.28), "Gold"))
    objs.append(cube((0, -D2 - 0.12, 0.95), (0.5, 0.12, 0.03), "BoothWood"))      # counter
    objs.append(cube((0, -D2 - 0.02, 0.2), (0.3, 0.02, 0.12), "BoothDark"))       # coin slot plate
    # pointy striped roof with a gold ball + a little pennant
    objs.append(cube((0, 0, 2.12), (W2 + 0.12, D2 + 0.12, 0.05), "Gold"))
    for k in range(4):
        z = 2.2 + k * 0.18
        s = 1.0 - k * 0.24
        objs.append(cube((0, 0, z), ((W2 + 0.08) * s, (D2 + 0.08) * s, 0.09), "CoasterRed" if k % 2 == 0 else "CoasterWhite"))
    objs.append(sphere((0, 0, 3.0), 0.1, "Gold", seg=8, rings=6))
    objs.append(cyl((0, 0, 3.05), 0.02, 0.4, "Iron"))
    objs.append(cube((0.13, 0, 3.35), (0.12, 0.01, 0.07), "CoasterYellow"))
    for x in (-W2 - 0.02, W2 + 0.02):                                               # bulbs down the corners
        for z in (0.5, 0.9, 1.3, 1.7):
            objs.append(sphere((x, -D2 - 0.02, z), 0.05, "BulbGlow", seg=6, rings=4))
    return objs, [empty("light", (0, -D2 - 0.3, 1.35))]


def build_cotton_candy_stand():
    objs = [cyl((0, 0, 0.45), 0.42, 0.9, "CoasterWhite", n=14)]                   # round cart body
    for k in range(8):                                                              # vertical pink stripes
        a = k * math.pi / 4
        objs.append(cube((0.425 * math.cos(a), 0.425 * math.sin(a), 0.45), (0.05, 0.05, 0.44), "PlushPink",
                         rot=(0, 0, math.degrees(a))))
    objs.append(cyl((0, 0, 0.92), 0.47, 0.05, "Gold", n=14))
    objs.append(cyl((0, 0, 1.05), 0.3, 0.22, "Glass", n=12))                      # the spinning bowl
    objs.append(sphere((0, 0, 1.16), 0.2, "PlushPink", seg=10, rings=6, sz=0.1))  # candy floss inside
    # umbrella on a pole
    objs.append(cyl((0, 0.18, 1.0), 0.03, 1.3, "Iron"))
    objs.append(add("cone", (0, 0.18, 2.25), (0.8, 0.8, 0.22), (0, 0, 30), "PlushPink", vertices=6))
    objs.append(cyl((0, 0.18, 2.05), 0.78, 0.05, "PlushTeal", n=6))               # teal rim
    objs.append(sphere((0, 0.18, 2.48), 0.06, "Gold", seg=6, rings=4))
    # cones of candy floss in a rack at the front
    for x in (-0.22, 0.0, 0.22):
        objs.append(cyl((x, -0.46, 0.95), 0.025, 0.2, "CoasterWhite", n=6))
        objs.append(sphere((x, -0.46, 1.12), 0.1, "PlushPink" if x != 0 else "PlushTeal", seg=8, rings=5))
    return objs, []


BUILD = {"balloon_cart": build_balloon_cart, "ticket_booth": build_ticket_booth,
         "cotton_candy_stand": build_cotton_candy_stand}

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
        x += 3.0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "dressing.blend"))
