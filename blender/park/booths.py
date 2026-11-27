"""Buck'n Cluck Land carnival game booths: one shared booth dressed four ways.

Run headless:
    blender -b -P blender/park/booths.py
    godot --headless --path . --import
Writes assets/park/booths/booth_<kind>.glb (+ blender/park/booths.blend), kinds: water_gun, fishbowl,
basketball, pins. STATIC PARK MODEL CONTRACT: see park_common.py (origin = footprint centre on the ground,
front = Blender -Y = toward the camera, collision = ground AABB).

The booth: ~3.5 m wide x 2.5 m deep x ~3.9 m to the top of the sign. Front counter (y -1.25..-0.85, 1.05 m
high), an empty aisle behind it for the carnie zombie (y -0.85..~0), the game dressing at the back, a back wall
with a striped awning hanging off its top (front edge at y 0.35, z 2.75) and a blank sign board with bulbs on
top. Camera note: the game camera looks down 38 deg from the front, so anything high over the front would hide
the back wall; that's why the awning hangs off the BACK wall and only a thin beam (bunting + hanging plush
prizes) spans the front posts.
Recommended view: 160 px canvas, camera target 1.7 m (ModelView / tools/model_shots.gd).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "park_common.py")).read())

OUT = os.path.join(REPO, "assets", "park", "booths")
W, D = 3.5, 2.5
FRONT, BACK = -D / 2, D / 2
COUNTER_H = 1.05
AWNING = {"water_gun": ("CoasterRed", "CoasterWhite"), "fishbowl": ("AwningBlue", "CoasterYellow"),
          "basketball": ("AwningGreen", "CoasterWhite"), "pins": ("AwningPurple", "CoasterYellow")}
PLUSH = ["PlushPink", "PlushTeal", "PlushLilac", "CoasterYellow", "PlushPink"]


def plush(objs, x, z, mat, y=FRONT + 0.08, string=True):
    """A plush toy: round body, big head, ears; hung on a string from the front beam, or sitting."""
    if string:
        objs.append(cyl((x, y, z + 0.32), 0.012, 0.28, "Ebony", n=4))
    objs.append(sphere((x, y, z), 0.15, mat, sz=0.17))
    objs.append(sphere((x, y, z + 0.22), 0.12, mat))
    for s in (-1, 1):
        objs.append(sphere((x + s * 0.09, y, z + 0.33), 0.05, mat))
        objs.append(cube((x + s * 0.045, y - 0.11, z + 0.24), (0.02, 0.01, 0.02), "Ebony"))


def booth_base(kind):
    a, b = AWNING[kind]
    objs = []
    objs.append(cube((0, 0, 0.05), (W / 2, D / 2, 0.05), "BoothDark"))                       # floor
    # front counter: striped front panels, wooden top
    objs.append(cube((0, FRONT + 0.2, COUNTER_H / 2), (W / 2, 0.2, COUNTER_H / 2), "BoothWood"))
    n = 9
    for i in range(n):
        x = -W / 2 + W * (i + 0.5) / n
        objs.append(cube((x, FRONT - 0.01, 0.52), (W / n / 2, 0.02, 0.4), a if i % 2 == 0 else b))
    objs.append(cube((0, FRONT + 0.2, COUNTER_H), (W / 2 + 0.06, 0.26, 0.045), "BoothWood"))
    objs.append(cube((0, FRONT - 0.03, 0.08), (W / 2 + 0.02, 0.03, 0.08), "BoothDark"))     # kick board
    # back wall + trim
    objs.append(cube((0, BACK - 0.08, 1.58), (W / 2, 0.08, 1.53), "BoothWall"))
    objs.append(cube((0, BACK - 0.08, 3.12), (W / 2 + 0.05, 0.1, 0.05), "BoothWood"))
    # low side walls + front corner posts up to the bunting beam
    for s in (-1, 1):
        objs.append(cube((s * (W / 2 - 0.05), 0.15, 0.6), (0.05, D / 2 - 0.15, 0.55), "BoothWood"))
        objs.append(limb(f"Post{s}", (s * (W / 2 - 0.05), FRONT + 0.1, COUNTER_H), (s * (W / 2 - 0.05), FRONT + 0.1, 2.95),
                         0.07, 0.07, "BoothWood", n=6, ridge=0))
        objs.append(sphere((s * (W / 2 - 0.05), FRONT + 0.1, 3.0), 0.09, "Gold"))
    objs.append(cube((0, FRONT + 0.1, 2.85), (W / 2, 0.05, 0.05), "BoothWood"))               # front beam
    flags = 10
    for i in range(flags):                                                                     # bunting flags
        x = -W / 2 + W * (i + 0.5) / flags
        objs.append(add("cone", (x, FRONT + 0.06, 2.7), (0.13, 0.02, 0.12), (180, 0, 0), a if i % 2 == 0 else b,
                        vertices=4))
    # prizes kept to the sides (the camera looks down through the middle onto the game)
    for i, s in enumerate((-1, 1)):
        plush(objs, s * 1.45, 2.3, PLUSH[i])                                                   # hanging by a post
        for k, y in enumerate((-0.45, 0.15, 0.75)):                                            # sitting on the side wall
            plush(objs, s * (W / 2 - 0.05), 1.32, PLUSH[(i * 3 + k + 1) % 5], y=y, string=False)
    # awning off the back wall top, scalloped front edge
    stripes_x(objs, -W / 2 - 0.05, W / 2 + 0.05, BACK, 0.35, 3.15, 2.75, 10, [a, b])
    scallops(objs, -W / 2 - 0.05, W / 2 + 0.05, 0.33, 2.75, 10, [a, b])
    # blank sign board with a bulb border on top of the back wall
    sy = BACK - 0.1
    objs.append(cube((0, sy, 3.55), (1.35, 0.06, 0.38), "CoasterYellow"))
    for z in (3.15, 3.95):
        objs.append(cube((0, sy - 0.02, z), (1.4, 0.07, 0.05), "CoasterRed"))
    for x in (-1.4, 1.4):
        objs.append(cube((x, sy - 0.02, 3.55), (0.05, 0.07, 0.42), "CoasterRed"))
    for i in range(9):
        x = -1.2 + 2.4 * i / 8
        for z in (3.15, 3.95):
            objs.append(sphere((x, sy - 0.1, z), 0.05, "BulbGlow", seg=6, rings=4))
    return objs


# ---------------------------------------------------------------- dressings
def dress_water_gun(objs):
    cols = ["CoasterRed", "AwningBlue", "CoasterYellow"]
    for i, x in enumerate((-1.1, 0.0, 1.1)):
        wy = BACK - 0.17
        fz = 1.5                                       # the visible band of the back wall is ~1.15-2.2 m
        objs.append(cyl((x, wy + 0.03, fz), 0.36, 0.03, "CoasterRed", rot=(90, 0, 0), n=12))   # rim (behind)
        objs.append(cyl((x, wy - 0.02, fz), 0.32, 0.06, "CoasterWhite", rot=(90, 0, 0), n=12))  # clown face
        objs.append(sphere((x, wy - 0.08, fz + 0.03), 0.07, "CoasterRed"))                      # nose
        objs.append(cyl((x, wy - 0.06, fz - 0.15), 0.09, 0.03, "Ebony", rot=(90, 0, 0), n=8))   # mouth = target
        for s in (-1, 1):
            objs.append(cube((x + s * 0.11, wy - 0.06, fz + 0.14), (0.04, 0.02, 0.05), "Ebony"))  # eyes
            objs.append(sphere((x + s * 0.34, wy - 0.02, fz + 0.12), 0.1, "AwningOrange"))     # hair tufts
        objs.append(cube((x, wy - 0.02, fz + 0.36), (0.09, 0.03, 0.05), cols[i]))              # hat
        objs.append(cyl((x, wy - 0.03, fz + 0.36), 0.025, 0.08, "Iron", n=6))                   # pipe up
        objs.append(sphere((x, wy - 0.06, fz + 0.56), 0.14, cols[i], sz=0.16))                  # balloon
        # water pistol on a swivel on the counter, aimed at its clown
        px, pz = x, COUNTER_H + 0.05
        objs.append(cyl((px, FRONT + 0.2, COUNTER_H), 0.05, 0.12, "Iron", n=6))
        objs.append(cube((px, FRONT + 0.18, pz + 0.17), (0.07, 0.15, 0.08), cols[(i + 1) % 3]))
        objs.append(cyl((px, FRONT + 0.45, pz + 0.19), 0.04, 0.22, "Iron", rot=(90, 0, 0), n=6))
        objs.append(cube((px, FRONT + 0.06, pz + 0.05), (0.05, 0.05, 0.1), "Ebony"))           # grip
    return "AwningBlue"


def dress_fishbowl(objs):
    waters = ["BowlWater", "BowlGreen", "PlushPink", "BowlWater", "BowlGreen"]
    for t, (y, h) in enumerate(((0.05, 0.72), (0.45, 0.92), (0.85, 1.12))):
        objs.append(cube((0, y, h / 2), (1.45, 0.2, h / 2), "BoothWood"))
        objs.append(cube((0, y - 0.2, h - 0.03), (1.47, 0.02, 0.03), "Gold"))
        for k in range(5):
            x = -1.12 + 0.56 * k
            m = waters[(k + t) % 5]
            objs.append(sphere((x, y, h + 0.13), 0.15, m, seg=10, rings=6, sz=0.13))
            objs.append(cyl((x, y, h + 0.22), 0.1, 0.04, "CoasterWhite", n=10))                # rim
            objs.append(add("cone", (x + 0.03, y - 0.14, h + 0.12), (0.04, 0.02, 0.07), (0, 90, 0), "Goldfish",
                            vertices=4))                                                        # fish
    bx = 1.2                                                                                    # ball bucket
    objs.append(cyl((bx, FRONT + 0.2, COUNTER_H), 0.18, 0.26, "CoasterRed", n=10))
    objs.append(cyl((bx, FRONT + 0.2, COUNTER_H + 0.24), 0.19, 0.04, "CoasterWhite", n=10))
    for k in range(6):
        a = k * math.tau / 6
        objs.append(sphere((bx + 0.09 * math.cos(a), FRONT + 0.2 + 0.09 * math.sin(a), COUNTER_H + 0.3), 0.05,
                           "CoasterWhite", seg=6, rings=4))
    return "Goldfish"


def dress_basketball(objs):
    for x in (-0.85, 0.85):
        bz = 1.75
        objs.append(cube((x, BACK - 0.19, bz), (0.48, 0.03, 0.32), "CoasterWhite"))            # backboard
        for z in (bz - 0.26, bz + 0.26):
            objs.append(cube((x, BACK - 0.23, z), (0.2, 0.02, 0.02), "CoasterRed"))
        for dx in (-0.2, 0.2):
            objs.append(cube((x + dx, BACK - 0.23, bz), (0.02, 0.02, 0.28), "CoasterRed"))
        objs.append(cube((x, BACK - 0.35, bz - 0.24), (0.04, 0.14, 0.03), "Iron"))            # bracket
        ry = BACK - 0.6
        objs.append(add("torus", (x, ry, bz - 0.26), (0.22, 0.22, 0.22), mat="CoasterRed", major_segments=12,
                        minor_segments=4, major_radius=1.0, minor_radius=0.18))                 # rim
        objs.append(add("cone", (x, ry, bz - 0.46), (0.2, 0.2, 0.18), (0, 0, 0), "CoasterWhite", vertices=8,
                        radius1=0.6, radius2=1.0))                                             # net
    for s in (-1, 1):                                                                          # net enclosure
        x = s * (W / 2 - 0.05)
        for z in (1.4, 1.8, 2.2, 2.6):
            objs.append(cube((x, 0.15, z), (0.025, D / 2 - 0.25, 0.025), "Ebony"))
        for y in (-0.6, -0.1, 0.4, 0.9):
            objs.append(cube((x, y, 2.0), (0.025, 0.025, 0.6), "Ebony"))
    rx = -1.15                                                                                 # ball rack
    objs.append(cube((rx, FRONT + 0.2, COUNTER_H + 0.06), (0.42, 0.1, 0.02), "Iron"))
    for k in range(3):
        objs.append(sphere((rx - 0.28 + 0.28 * k, FRONT + 0.2, COUNTER_H + 0.21), 0.14, "Basketball"))
    for k, (x, y) in enumerate(((-0.4, 0.75), (0.5, 0.85), (1.2, 0.6))):                      # loose balls
        objs.append(sphere((x, y, 0.24), 0.14, "Basketball"))
    return "Basketball"


def milk_bottle(objs, x, y, z):
    objs.append(cyl((x, y, z), 0.075, 0.2, "CoasterWhite", n=8))
    objs.append(cyl((x, y, z + 0.1), 0.08, 0.05, "CoasterRed", n=8))
    objs.append(cyl((x, y, z + 0.2), 0.045, 0.08, "CoasterWhite", n=8))


def dress_pins(objs):
    for x in (-1.05, 0.0, 1.05):
        y = 0.55
        objs.append(cyl((x, y, 0.1), 0.26, 0.85, "BoothDark", n=8))
        objs.append(cyl((x, y, 0.93), 0.3, 0.05, "Gold", n=8))
        top = 0.98
        for k in (-1, 0, 1):
            milk_bottle(objs, x + k * 0.16, y, top)
        objs.append(cube((x, y, top + 0.29), (0.2, 0.09, 0.012), "BoothWood"))
        for k in (-0.5, 0.5):
            milk_bottle(objs, x + k * 0.16, y, top + 0.3)
        objs.append(cube((x, y, top + 0.59), (0.12, 0.09, 0.012), "BoothWood"))
        milk_bottle(objs, x, y, top + 0.6)
    objs.append(cube((1.15, FRONT + 0.22, COUNTER_H + 0.07), (0.3, 0.12, 0.025), "BoothWood"))  # softball tray
    for k in range(3):
        objs.append(sphere((0.92 + 0.23 * k, FRONT + 0.22, COUNTER_H + 0.16), 0.08, "CoasterWhite", seg=8, rings=5))
    return "CoasterWhite"


def sign_icon(objs, kind, mat):
    """A chunky picture on the blank sign board (no text): what the game is."""
    y = BACK - 0.2
    z = 3.55
    if kind == "water_gun":
        objs.append(sphere((0, y, z - 0.08), 0.17, mat))
        objs.append(add("cone", (0, y, z + 0.16), (0.15, 0.06, 0.18), mat=mat, vertices=6))
    elif kind == "fishbowl":
        objs.append(sphere((-0.08, y, z), 0.26, mat, sz=0.16))
        objs.append(add("cone", (0.27, y, z), (0.16, 0.05, 0.14), (0, 90, 0), mat, vertices=3))
        objs.append(cube((-0.2, y - 0.08, z + 0.04), (0.035, 0.02, 0.035), "Ebony"))
    elif kind == "basketball":
        objs.append(sphere((0, y, z), 0.27, mat, seg=10))
        objs.append(cube((0, y - 0.25, z), (0.26, 0.02, 0.015), "Ebony"))
        objs.append(cube((0, y - 0.25, z), (0.015, 0.02, 0.26), "Ebony"))
    else:
        milk_bottle(objs, -0.18, y, z - 0.2)
        milk_bottle(objs, 0.18, y, z - 0.2)
        objs.append(sphere((0, y - 0.05, z + 0.17), 0.11, "CoasterRed"))


DRESS = {"water_gun": dress_water_gun, "fishbowl": dress_fishbowl, "basketball": dress_basketball, "pins": dress_pins}


if __name__ == "__main__" or True:
    reset_scene()
    park_materials()
    for i, kind in enumerate(DRESS):
        objs = booth_base(kind)
        icon_mat = DRESS[kind](objs)
        sign_icon(objs, kind, icon_mat)
        m = export_model(OUT, "booth_" + kind, objs)
        m.location.x += i * (W + 1.5)                     # spread out in the .blend
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "booths.blend"))
