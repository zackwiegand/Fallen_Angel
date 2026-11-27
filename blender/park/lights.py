"""Room doors, light sources and Buck's big stage, as real 3D models (seen only from the game camera).

Run headless:
    blender -b -P blender/park/lights.py
    godot --headless --path . --import
Writes assets/park/props/<name>.glb (+ blender/park/lights.blend).
STATIC PARK MODEL CONTRACT: see park_common.py (origin = footprint centre on the ground unless noted, front =
Blender -Y = toward the camera, toon materials by name).

Doors (origin = centre of the room's 3-tile door gap, on the ground at the wall's base line; the model spans the
gap across X; rotate 90 deg about Z for east / west gaps):
    door_dungeon_frame / door_dungeon_bars   stone arch + iron portcullis      gap 2.12 m, arch ~3.6 m tall
    door_park_frame    / door_park_bars      wrought-iron gate posts + striped arch sign + gate leaf
    The bars are modelled CLOSED; Godot opens them by sliding them up by their height (BARS_H below).
Light sources (Empty `light` = where the Godot light goes; `spot*` Empties: their Godot -Z = beam direction):
    torch_wall    iron sconce + flame ~2 m up on a wall face (origin on the ground under the wall, base line)
    brazier       standing iron fire bowl
    stage_light   par-can on a short floor yoke (`spot`)
    string_pole   striped carnival pole with a cross-arm (`string` = where light strings attach)
    stage_big     Buck's boss stage: 16 x 6 m deck, truss with `spot_0`..`spot_5`, `stand` at deck top centre
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, Quaternion

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "park_common.py")).read())

OUT = os.path.join(REPO, "assets", "park", "props")
TILE = 3.0 / 68.0 * 16                     # 16 px tile = 0.706 m
GAP = 3 * TILE                             # door gap width 2.12 m
D_ARCH_H = 3.6                             # dungeon arch height (fits the 4-row wall face)
D_BARS_H = 2.9                             # portcullis height (Godot slides it up this much to open)
P_GATE_H = 2.0                             # park gate leaf height
VIEWS = {"door_dungeon_frame": (128, 1.8), "door_dungeon_bars": (128, 1.5), "door_park_frame": (128, 1.7),
         "door_park_bars": (128, 1.0), "torch_wall": (64, 1.4), "brazier": (64, 0.8), "stage_light": (64, 0.7),
         "string_pole": (128, 2.4), "stage_big": (480, 4.2)}


def lights_materials():
    park_materials()
    toon_material("DoorStone", (0.03, 0.028, 0.035), (0.13, 0.12, 0.15), (0.32, 0.3, 0.36))
    toon_material("DoorStoneDark", (0.012, 0.01, 0.016), (0.05, 0.045, 0.06), (0.14, 0.13, 0.17))
    toon_material("Flame", None, None, None, emit=(1.0, 0.55, 0.12))
    toon_material("FlameCore", None, None, None, emit=(1.0, 0.9, 0.5))
    toon_material("SpotLens", None, None, None, emit=(1.0, 0.95, 0.8))


def aim_empty(name, loc, direction):
    """An Empty whose Godot -Z axis (= Blender local +Y after the Y-up export) points along `direction`."""
    e = empty(name, loc)
    e.rotation_mode = 'QUATERNION'
    e.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(Vector(direction).normalized())
    return e


def flame(objs, loc, s=1.0):
    x, y, z = loc
    objs.append(add("cone", (x, y, z + 0.16 * s), (0.13 * s, 0.13 * s, 0.24 * s), mat="Flame", vertices=6))
    objs.append(add("cone", (x, y - 0.02, z + 0.12 * s), (0.07 * s, 0.07 * s, 0.15 * s), mat="FlameCore", vertices=5))


# ---------------------------------------------------------------- doors
def build_door_dungeon_frame():
    objs = []
    half = GAP / 2
    pw = 0.42                                                   # pillar width
    for s in (-1, 1):
        x = s * (half + pw / 2)
        objs.append(cube((x, -0.05, (D_ARCH_H - 0.6) / 2), (pw / 2, 0.32, (D_ARCH_H - 0.6) / 2), "DoorStone"))
        for k in range(5):                                      # block joints
            z = 0.55 + 0.6 * k
            objs.append(cube((x, -0.38, z), (pw / 2 + 0.01, 0.012, 0.02), "DoorStoneDark"))
        objs.append(cube((x, -0.05, 0.12), (pw / 2 + 0.06, 0.36, 0.12), "DoorStoneDark"))     # plinth
    # arch: voussoir blocks on a half circle over the gap
    n = 9
    r_in, r_out = half, half + pw
    zc = D_ARCH_H - 0.6 - 0.0
    for i in range(n):
        a0 = math.pi * i / n
        a1 = math.pi * (i + 1) / n
        pts_in = [(math.cos(a) * r_in, math.sin(a) * r_in) for a in (a0, a1)]
        pts_out = [(math.cos(a) * r_out, math.sin(a) * r_out) for a in (a0, a1)]
        verts = []
        for y in (-0.37, 0.27):
            for (px, pz) in (pts_in[0], pts_out[0], pts_out[1], pts_in[1]):
                verts.append((px, y, zc + pz * 0.55))
        me = bpy.data.meshes.new(f"Voussoir{i}")
        faces = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        me.from_pydata(verts, [], faces)
        me.update()
        o = bpy.data.objects.new(f"Voussoir{i}", me)
        bpy.context.collection.objects.link(o)
        o.data.materials.append(bpy.data.materials["DoorStone" if i % 2 == 0 else "DoorStoneDark"])
        objs.append(o)
    objs.append(cube((0, -0.4, zc + r_out * 0.55 - 0.05), (0.22, 0.05, 0.2), "DoorStoneDark"))   # keystone
    return objs, []


def build_door_dungeon_bars():
    objs = []
    half = GAP / 2 - 0.04
    n = 7
    for i in range(n):                                          # vertical bars with spiked feet
        x = -half + 2 * half * (i + 0.5) / n
        objs.append(cube((x, -0.2, D_BARS_H / 2 + 0.1), (0.05, 0.05, D_BARS_H / 2 - 0.1), "Iron"))
        objs.append(add("cone", (x, -0.2, 0.08), (0.06, 0.06, 0.1), (180, 0, 0), "Iron", vertices=4))
    for z in (0.55, 1.45, 2.35):                                # cross bars
        objs.append(cube((0, -0.24, z), (half, 0.04, 0.05), "Iron"))
    for x in (-half, half):
        objs.append(cube((x, -0.2, D_BARS_H / 2), (0.06, 0.06, D_BARS_H / 2), "Iron"))
    return objs, []


def build_door_park_frame():
    objs = []
    half = GAP / 2
    top = 2.7
    for s in (-1, 1):
        x = s * (half + 0.16)
        objs.append(cube((x, -0.05, top / 2), (0.14, 0.14, top / 2), "Iron"))
        objs.append(cube((x, -0.05, 0.12), (0.2, 0.2, 0.12), "Iron"))
        for z in (0.7, 1.6):
            objs.append(cube((x, -0.05, z), (0.16, 0.16, 0.05), "Gold"))
        objs.append(sphere((x, -0.05, top + 0.18), 0.16, "Gold"))
    # striped arch sign (no text) over the gap
    sy = -0.08
    n = 10
    w = 2 * (half + 0.3)
    for i in range(n):
        x0 = -w / 2 + w * i / n
        x1 = -w / 2 + w * (i + 1) / n
        xm = (x0 + x1) / 2
        lift = 0.35 * math.sin(math.pi * (i + 0.5) / n)
        objs.append(cube((xm, sy, top + 0.25 + lift), ((x1 - x0) / 2, 0.06, 0.26), "CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    objs.append(cube((0, sy - 0.07, top + 0.92), (0.24, 0.03, 0.2), "CoasterYellow"))   # a star in the middle
    objs.append(cube((0, sy - 0.08, top + 0.92), (0.24, 0.03, 0.2), "CoasterYellow", rot=(0, 45, 0)))
    for i in range(7):                                          # bulbs along the arch
        x = -w / 2 + 0.2 + (w - 0.4) * i / 6
        objs.append(sphere((x, sy - 0.08, top + 0.55 + 0.35 * math.sin(math.pi * (0.2 + 0.6 * i / 6))), 0.07, "BulbGlow", seg=6, rings=4))
    return objs, []


def build_door_park_bars():
    objs = []
    half = GAP / 2 - 0.04
    n = 9
    for i in range(n):
        x = -half + 2 * half * (i + 0.5) / n
        h = P_GATE_H - 0.15 * abs(math.cos(math.pi * (i + 0.5) / n))     # gently arched top
        objs.append(cube((x, -0.15, h / 2), (0.035, 0.035, h / 2), "Iron"))
        objs.append(add("cone", (x, -0.15, h + 0.08), (0.05, 0.05, 0.1), mat="Gold", vertices=4))
    for z in (0.35, 1.2):
        objs.append(cube((0, -0.18, z), (half, 0.035, 0.04), "Iron"))
    for k in range(4):                                          # curls between the rails
        x = -half * 0.75 + half * 0.5 * k
        objs.append(add("torus", (x, -0.18, 0.78), (0.14, 0.14, 0.14), (90, 0, 0), "Iron"))
    return objs, []


# ---------------------------------------------------------------- lights
def build_torch_wall():
    objs = [cube((0, 0.0, 2.0), (0.12, 0.04, 0.3), "Iron")]                     # back plate on the wall
    objs.append(box_between("Arm", (0, -0.02, 1.9), (0, -0.32, 2.05), 0.06, 0.06, "Iron", up=Vector((1, 0, 0))))
    objs.append(add("cone", (0, -0.34, 2.12), (0.13, 0.13, 0.12), (180, 0, 0), "Iron", vertices=6))     # cup
    objs.append(cyl((0, -0.34, 2.12), 0.08, 0.12, "BoothDark", n=6))                                    # pitch
    flame(objs, (0, -0.34, 2.2), 1.2)
    return objs, [empty("light", (0, -0.34, 2.45))]


def build_brazier():
    objs = []
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        objs.append(box_between(f"Leg{k}", (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.0), (math.cos(a) * 0.2, math.sin(a) * 0.2, 0.85),
                                0.07, 0.07, "Iron"))
    objs.append(add("cone", (0, 0, 0.95), (0.42, 0.42, 0.18), (180, 0, 0), "Iron", vertices=8))
    objs.append(cyl((0, 0, 1.08), 0.42, 0.06, "Iron", n=8))
    objs.append(cyl((0, 0, 1.0), 0.34, 0.1, "BoothDark", n=8))
    for dx, dy, s in ((0, 0, 1.6), (0.16, 0.08, 1.0), (-0.15, -0.06, 1.1), (0.04, -0.16, 0.9)):
        flame(objs, (dx, dy, 1.08), s)
    return objs, [empty("light", (0, 0, 1.6))]


BEAM_DOWN = Vector((0, -math.cos(math.radians(35)), -math.sin(math.radians(35))))


def build_stage_light():
    objs = [cyl((0, 0, 0), 0.32, 0.06, "Iron", n=8)]                          # floor base
    for s in (-1, 1):                                                          # yoke
        objs.append(cube((s * 0.3, 0, 0.42), (0.035, 0.05, 0.36), "Iron"))
    tilt = Matrix.Rotation(math.radians(-35), 4, 'X')                         # can tilted to aim forward + down
    can = cyl((0, 0, 0.72), 0.24, 0.55, "Ebony", rot=(90, 0, 0), n=10)
    can.rotation_euler = (math.radians(90 - 35), 0, 0)
    objs.append(can)
    lens_at = Vector((0, 0, 0.72)) + BEAM_DOWN * 0.28
    lens = cyl(tuple(lens_at), 0.2, 0.03, "SpotLens", n=10)
    lens.rotation_euler = can.rotation_euler
    lens.location = lens_at
    objs.append(lens)
    for k in range(4):                                                          # barn doors
        a = k * math.pi / 2
        off = Vector((math.cos(a) * 0.24, 0, math.sin(a) * 0.24))
        objs.append(cube(tuple(lens_at + off * 1.05), (0.16 if k % 2 else 0.02, 0.02, 0.02 if k % 2 else 0.16), "Iron"))
    return objs, [aim_empty("spot", tuple(lens_at), BEAM_DOWN)]


def build_string_pole():
    objs = []
    h = 4.5
    n = 9
    for i in range(n):                                                          # red / white barber stripes
        z0 = h * i / n
        objs.append(cyl((0, 0, z0), 0.09, h / n, "CoasterRed" if i % 2 == 0 else "CoasterWhite", n=8))
    objs.append(cyl((0, 0, 0), 0.22, 0.14, "Iron", n=8))
    objs.append(cube((0, 0, h - 0.25), (0.7, 0.05, 0.05), "Gold"))              # cross-arm
    for s in (-1, 1):
        objs.append(sphere((s * 0.7, 0, h - 0.25), 0.08, "BulbGlow", seg=6, rings=4))
    objs.append(sphere((0, 0, h + 0.12), 0.14, "Gold"))
    objs.append(add("cone", (0, 0, h + 0.4), (0.1, 0.03, 0.18), (0, 0, 0), "CoasterYellow", vertices=3))   # pennant
    return objs, [empty("string", (0, 0, h - 0.2)), empty("light", (0, 0, h - 0.25))]


# ---------------------------------------------------------------- Buck's big stage
def truss(objs, a, b, w=0.35):
    """A chunky box truss from a to b: 2 rails + zig-zag web (readable at sprite size)."""
    a, b = Vector(a), Vector(b)
    d = (b - a)
    side = Vector((0, 1, 0)) if abs(d.normalized().y) < 0.9 else Vector((1, 0, 0))
    for s in (-1, 1):
        objs.append(box_between("TrussRail", a + side * s * w / 2, b + side * s * w / 2, 0.1, 0.1, "Iron",
                                up=side.cross(d).normalized() if side.cross(d).length > 0 else Vector((0, 0, 1))))
    n = max(2, int(d.length / 0.6))
    for i in range(n):
        p0 = a.lerp(b, i / n) + side * (w / 2 if i % 2 == 0 else -w / 2)
        p1 = a.lerp(b, (i + 1) / n) + side * (-w / 2 if i % 2 == 0 else w / 2)
        objs.append(box_between("TrussWeb", p0, p1, 0.05, 0.05, "Iron", up=d.cross(side).normalized()))


def build_stage_big():
    W2, D2, H = 8.0, 3.0, 1.0
    objs = [cube((0, 0, H / 2), (W2, D2, H / 2), "BoothWood")]
    for k in range(1, 12):                                                      # deck planks
        objs.append(cube((0, -D2 + 2 * D2 * k / 12, H + 0.003), (W2, 0.018, 0.005), "BoothDark"))
    n = 26
    for i in range(n):                                                          # striped skirt
        x = -W2 + 2 * W2 * (i + 0.5) / n
        objs.append(cube((x, -D2 - 0.01, H / 2 - 0.05), (W2 / n, 0.02, H / 2 - 0.08), "CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    objs.append(cube((0, -D2 - 0.03, H - 0.04), (W2 + 0.05, 0.05, 0.06), "Gold"))
    for i in range(24):                                                         # footlights
        objs.append(sphere((-W2 + 0.4 + (2 * W2 - 0.8) * i / 23, -D2 + 0.15, H + 0.07), 0.07, "BulbGlow", seg=6, rings=4))
    for k in range(3):                                                          # wide centre steps
        objs.append(cube((0, -D2 - 0.3 - 0.35 * k, H * (3 - k) / 4 / 2), (1.4, 0.18, H * (3 - k) / 4 / 2), "BoothWood"))
    # backdrop: striped curtain, gold frame, valance, stars
    by = D2 - 0.25
    top = 6.5
    for x in (-W2 + 0.2, W2 - 0.2):
        objs.append(cyl((x, by, H), 0.16, top - H + 0.4, "Gold", n=8))
        objs.append(sphere((x, by, top + 0.55), 0.26, "Gold"))
    n = 20
    for i in range(n):
        x = -W2 + 0.4 + (2 * W2 - 0.8) * (i + 0.5) / n
        objs.append(cube((x, by, (H + top) / 2), ((2 * W2 - 0.8) / n / 2, 0.07, (top - H) / 2),
                         "CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    objs.append(cube((0, by - 0.03, top + 0.1), (W2 - 0.1, 0.12, 0.13), "Gold"))
    scallops(objs, -W2 + 0.4, W2 - 0.4, by - 0.11, top, 20, ["CoasterRed", "CoasterYellow"], depth=0.45)
    for k in range(7):                                                          # big stars
        x = -6.0 + 2.0 * k
        z = 5.2 if k % 2 == 0 else 4.4
        objs.append(cube((x, by - 0.1, z), (0.32, 0.02, 0.32), "CoasterYellow", rot=(0, 45, 0)))
        objs.append(cube((x, by - 0.11, z), (0.32, 0.02, 0.32), "CoasterYellow"))
    for s in (-1, 1):                                                           # speaker stacks
        x = s * (W2 - 1.0)
        for k in range(2):
            z = H + 0.6 + 1.2 * k
            objs.append(cube((x, by - 0.7, z), (0.6, 0.45, 0.58), "Ebony"))
            objs.append(cyl((x, by - 1.16, z + 0.15), 0.32, 0.03, "Iron", rot=(90, 0, 0), n=10))
            objs.append(cyl((x, by - 1.16, z - 0.3), 0.16, 0.03, "Iron", rot=(90, 0, 0), n=10))
    # lighting truss: two towers at the back corners + a top bar high over the deck, a little forward
    tz = 9.6
    ty = 0.6
    for s in (-1, 1):
        truss(objs, (s * (W2 + 0.3), ty, 0.0), (s * (W2 + 0.3), ty, tz))
        objs.append(cube((s * (W2 + 0.3), ty, 0.1), (0.4, 0.4, 0.1), "Iron"))
    truss(objs, (-(W2 + 0.3), ty, tz), ((W2 + 0.3), ty, tz))
    # bunting from the truss bar down to the towers
    for i in range(16):
        x = -W2 + 2 * W2 * (i + 0.5) / 16
        sag = 0.6 * (1 - (2 * (i + 0.5) / 16 - 1) ** 2)
        objs.append(add("cone", (x, ty - 0.25, tz - 0.35 - sag), (0.22, 0.02, 0.28), (180, 0, 0),
                        ["CoasterRed", "CoasterYellow", "CoasterWhite"][i % 3], vertices=3))
    # six spot cans hanging under the bar, aimed at the deck
    socks = []
    for i in range(6):
        x = -6.5 + 13.0 * i / 5
        at = Vector((x, ty - 0.25, tz - 0.45))
        target = Vector((x * 0.45, -0.6, H))
        d = (target - at).normalized()
        objs.append(cube(tuple(at + Vector((0, 0, 0.25))), (0.05, 0.05, 0.2), "Iron"))
        can = add("cylinder", tuple(at), (0.26, 0.26, 0.3), mat="Ebony", vertices=10)
        can.rotation_mode = 'QUATERNION'
        can.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(-d)
        objs.append(can)
        lens = add("cylinder", tuple(at + d * 0.3), (0.21, 0.21, 0.02), mat="SpotLens", vertices=10)
        lens.rotation_mode = 'QUATERNION'
        lens.rotation_quaternion = can.rotation_quaternion
        objs.append(lens)
        socks.append(aim_empty(f"spot_{i}", tuple(at + d * 0.32), d))
    socks.append(empty("stand", (0, 0, H)))
    return objs, socks


BUILD = {"door_dungeon_frame": build_door_dungeon_frame, "door_dungeon_bars": build_door_dungeon_bars,
         "door_park_frame": build_door_park_frame, "door_park_bars": build_door_park_bars,
         "torch_wall": build_torch_wall, "brazier": build_brazier, "stage_light": build_stage_light,
         "string_pole": build_string_pole, "stage_big": build_stage_big}


if True:
    reset_scene()
    lights_materials()
    x = 0.0
    for name, fn in BUILD.items():
        objs, socks = fn()
        m = export_model(OUT, name, objs, socks)
        for o in [m] + list(socks):
            o.location.x += x
            if o in socks:
                o.name = f"{name}.{o.name}"
        x += 22.0 if name == "stage_big" else 4.0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "lights.blend"))
