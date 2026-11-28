"""Dungeon props as real 3D models (they replace the old 2D-drawn dungeon art; seen only from the game camera).

Run headless:
    blender -b -P blender/dungeon/dungeon_props.py
    godot --headless --path . --import
Writes assets/dungeon/props/<name>.glb (+ blender/dungeon/dungeon_props.blend).
STATIC MODEL CONTRACT: as blender/park/park_common.py (origin = footprint centre on the ground, front = Blender -Y
= toward the camera, toon materials by name -> Toon.PALETTE / EMISSIVE, one merged mesh + named Empties).

Replacements (same scene paths in Godot, so maps update in place):
    pillar, pillar_broken          square stone pillars (block, cut from navigation)
    dummy                          straw practice dummy on a post (scenes/props/dummy.tscn: ModelSprite)
    bone_pile_left / _right, blood_pool, chain, moss_patch, puddle, skull     floor decor (no collision)
    portal_ring                    the portal's rune-carved stone ring + base slab (the vortex stays 2D)
New dressing drafts (Map Kit only, awaiting approval):
    crate, crate_stack, barrel, cobweb, bookshelf_broken, chains_hanging
Portal ring numbers are mirrored in scripts/level/portal.gd (RING_CENTRE_M, HOLE_M).
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_me = __file__
__file__ = os.path.join(HERE, "..", "park", "park_common.py")          # park_common / coaster resolve paths from it
exec(open(__file__).read())
__file__ = _me

OUT = os.path.join(REPO, "assets", "dungeon", "props")
TILE = 3.0 / 68.0 * 16                     # 16 px tile = 0.706 m
RING_CENTRE_M = 1.55                       # portal: hole centre height
RING_OUTER = (1.0, 1.45)                   # portal: outer half width / half height
HOLE = (0.66, 1.08)                        # portal: hole half width / half height
RING_DEPTH = 0.34
VIEWS = {"pillar": (112, 1.7), "pillar_broken": (96, 1.0), "dummy": (96, 1.1), "bone_pile_left": (64, 0.3),
         "bone_pile_right": (64, 0.3), "blood_pool": (64, 0.0), "chain": (48, 0.0), "moss_patch": (64, 0.05),
         "puddle": (64, 0.0), "skull": (32, 0.1), "portal_ring": (112, 1.5), "crate": (48, 0.4),
         "crate_stack": (80, 0.8), "barrel": (48, 0.5), "cobweb": (64, 1.0), "bookshelf_broken": (80, 1.0),
         "chains_hanging": (64, 1.6)}

rnd = random.Random(11)


def dungeon_materials():
    park_materials()
    toon_material("DoorStone", (0.03, 0.028, 0.035), (0.13, 0.12, 0.15), (0.32, 0.3, 0.36))
    toon_material("DoorStoneDark", (0.012, 0.01, 0.016), (0.05, 0.045, 0.06), (0.14, 0.13, 0.17))
    toon_material("Moss", (0.008, 0.02, 0.004), (0.04, 0.11, 0.02), (0.12, 0.28, 0.06))
    toon_material("Bone", (0.12, 0.1, 0.07), (0.45, 0.4, 0.3), (0.85, 0.8, 0.66))
    toon_material("Blood", (0.03, 0.0, 0.002), (0.16, 0.005, 0.01), (0.4, 0.03, 0.03), spec=True)
    toon_material("Puddle", (0.006, 0.012, 0.02), (0.03, 0.06, 0.09), (0.25, 0.35, 0.45), spec=True)
    toon_material("Web", (0.18, 0.18, 0.2), (0.5, 0.5, 0.54), (0.85, 0.85, 0.88))
    toon_material("Rope", (0.12, 0.07, 0.03), (0.38, 0.25, 0.1), (0.7, 0.52, 0.26))
    toon_material("RuneGlow", None, None, None, emit=(0.72, 0.42, 1.0))
    toon_material("Book1", (0.05, 0.0, 0.0), (0.25, 0.03, 0.03), (0.5, 0.1, 0.08))
    toon_material("Book2", (0.0, 0.02, 0.05), (0.03, 0.1, 0.25), (0.1, 0.25, 0.5))
    toon_material("Book3", (0.02, 0.03, 0.0), (0.12, 0.16, 0.03), (0.3, 0.38, 0.1))


def jitter_box(loc, half, mat, j=0.03, rot=(0, 0, 0)):
    """A stone block, a little irregular (random scale + tilt) so walls of them read hand-cut."""
    h = tuple(v * rnd.uniform(1 - j * 3, 1 + j) for v in half)
    r = tuple(a + rnd.uniform(-2, 2) for a in rot)
    return cube(loc, h, mat, rot=r)


# ---------------------------------------------------------------- pillars
def pillar_core(objs, top):
    """Plinth, stacked stone drums with dark mortar between, moss round the foot. Returns the shaft top z."""
    objs.append(cube((0, 0, 0.12), (0.62, 0.52, 0.12), "DoorStoneDark"))                 # plinth
    objs.append(cube((0, 0, 0.3), (0.54, 0.45, 0.06), "DoorStone"))
    z = 0.36
    k = 0
    while z < top - 0.05:
        h = min(0.42, top - z)
        objs.append(jitter_box((0, 0, z + h / 2), (0.46, 0.38, h / 2 - 0.025), "DoorStone" if k % 2 == 0 else "DoorStoneDark", j=0.02))
        if z + h < top - 0.06:                                                            # mortar line (none on top)
            objs.append(cube((0, 0, z + h - 0.01), (0.43, 0.35, 0.03), "BoothDark"))
        z += h
        k += 1
    for i in range(7):                                                                    # moss clumps at the foot
        a = rnd.uniform(0, math.tau)
        objs.append(sphere((math.cos(a) * 0.58, math.sin(a) * 0.48 - 0.05, 0.08), rnd.uniform(0.1, 0.17), "Moss", seg=6, rings=4, sz=0.08))
    return z


def build_pillar():
    objs = []
    z = pillar_core(objs, 3.0)
    objs.append(cube((0, 0, z + 0.1), (0.56, 0.47, 0.1), "DoorStone"))                    # capital
    objs.append(cube((0, 0, z + 0.26), (0.62, 0.52, 0.08), "DoorStoneDark"))
    return objs, []


def build_pillar_broken():
    objs = []
    z = pillar_core(objs, 1.6)
    for i in range(6):                                                                    # jagged broken top
        x = rnd.uniform(-0.35, 0.35)
        y = rnd.uniform(-0.28, 0.28)
        h = rnd.uniform(0.08, 0.35)
        objs.append(add("cone", (x, y, z + h / 2), (rnd.uniform(0.12, 0.2), rnd.uniform(0.1, 0.18), h / 2),
                        (rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(0, 90)), "DoorStone", vertices=4))
    for i in range(7):                                                                    # rubble round it
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.62, 0.9)
        s = rnd.uniform(0.07, 0.15)
        objs.append(jitter_box((math.cos(a) * r, math.sin(a) * r * 0.75, s), (s, s * 0.9, s), "DoorStone" if i % 2 else "DoorStoneDark",
                               rot=(rnd.uniform(0, 30), rnd.uniform(0, 30), rnd.uniform(0, 90))))
    return objs, []


# ---------------------------------------------------------------- practice dummy
def build_dummy():
    objs = [cyl((0, 0, 0), 0.34, 0.1, "BoothDark", n=8), cyl((0, 0, 0.1), 0.06, 1.0, "BoothWood", n=6)]   # base + post
    objs.append(loft("Body", [[(math.cos(a) * r * 0.95, math.sin(a) * r * 0.8, z) for a in [math.tau * i / 8 for i in range(8)]]
                              for r, z in ((0.26, 0.95), (0.34, 1.25), (0.32, 1.6), (0.22, 1.82))], "Straw"))
    for z in (1.0, 1.42, 1.78):                                                                # rope bindings
        objs.append(cyl((0, 0, z - 0.03), 0.3 if z > 1.0 else 0.27, 0.06, "Rope", n=8))
    objs.append(box_between("Arms", (-0.6, 0, 1.58), (0.6, 0, 1.58), 0.1, 0.1, "BoothWood", up=Vector((0, 0, 1))))
    for s in (-1, 1):                                                                          # straw tufts at the arm ends
        objs.append(add("cone", (s * 0.68, 0, 1.58), (0.08, 0.08, 0.12), (0, s * 90, 0), "Straw", vertices=6))
    objs.append(sphere((0, 0, 2.03), 0.2, "Straw", seg=8, rings=6, sz=0.21))                  # head
    objs.append(cyl((0, 0, 2.2), 0.07, 0.07, "Rope", n=6))                                     # top knot
    for s in (-1, 1):                                                                          # stitched X eyes
        objs.append(cube((s * 0.08, -0.19, 2.06), (0.04, 0.01, 0.012), "BoothDark", rot=(0, 45, 0)))
        objs.append(cube((s * 0.08, -0.19, 2.06), (0.04, 0.01, 0.012), "BoothDark", rot=(0, -45, 0)))
    objs.append(cyl((0, -0.29, 1.36), 0.17, 0.04, "CoasterRed", rot=(90, 0, 0), n=10))             # red target
    objs.append(cyl((0, -0.31, 1.36), 0.11, 0.04, "CoasterWhite", rot=(90, 0, 0), n=10))
    objs.append(cyl((0, -0.33, 1.36), 0.05, 0.04, "CoasterRed", rot=(90, 0, 0), n=8))
    return objs, []


# ---------------------------------------------------------------- floor decor
def skull_at(objs, loc, s=1.0, yaw=0.0):
    x, y, z = loc
    objs.append(sphere((x, y, z + 0.11 * s), 0.12 * s, "Bone", seg=8, rings=6, sz=0.11 * s))
    objs.append(cube((x, y - 0.07 * s, z + 0.05 * s), (0.07 * s, 0.05 * s, 0.04 * s), "Bone", rot=(0, 0, yaw)))   # jaw
    for k in (-1, 1):                                                                          # eye sockets
        objs.append(cube((x + k * 0.045 * s, y - 0.105 * s, z + 0.12 * s), (0.028 * s, 0.01, 0.025 * s), "BoothDark"))


def bone_at(objs, a, b):
    objs.append(limb("Bone", a, b, 0.03, 0.03, "Bone", n=5, ridge=0))
    for p in (a, b):
        objs.append(sphere(p, 0.05, "Bone", seg=6, rings=4))


def build_bone_pile(side):
    objs = []
    for i in range(16):                                                                        # a heap leaning to one side
        x = rnd.uniform(-0.55, 0.55)
        y = rnd.uniform(-0.35, 0.35)
        h = 0.06 + 0.35 * max(0.0, 1.0 - math.hypot(x * 1.3 + side * 0.25, y * 1.6))
        a = rnd.uniform(0, math.pi)
        d = Vector((math.cos(a), math.sin(a), rnd.uniform(-0.2, 0.2))) * rnd.uniform(0.16, 0.26)
        c = Vector((x, y, h))
        bone_at(objs, tuple(c - d), tuple(c + d))
    for i, (x, y) in enumerate(((-0.12 * side, -0.05), (0.25 * side, -0.18), (-0.38 * side, 0.12))):
        skull_at(objs, (x, y, 0.22 if i == 0 else 0.04), 1.0 if i == 0 else 0.85, rnd.uniform(-20, 20))
    return objs, []


def flat_blob(name, rx, ry, z, mat, n=14, wobble=0.18, seed=0):
    """A flat irregular disc (puddles, blood, moss bases) at height z."""
    r2 = random.Random(seed)
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = 1.0 + r2.uniform(-wobble, wobble)
        pts.append((math.cos(a) * rx * k, math.sin(a) * ry * k, z))
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    top = [bm.verts.new(p) for p in pts]
    bot = [bm.verts.new((p[0], p[1], 0.0)) for p in pts]
    bm.faces.new(top)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(bpy.data.materials[mat])
    return o


def build_blood_pool():
    objs = [flat_blob("Pool", 0.62, 0.42, 0.02, "Blood", seed=3)]
    for i in range(5):                                                                         # splatter drops
        a = rnd.uniform(0, math.tau)
        objs.append(flat_blob(f"Drop{i}", rnd.uniform(0.05, 0.1), rnd.uniform(0.04, 0.08), 0.015, "Blood", n=8, seed=10 + i))
        objs[-1].location = (math.cos(a) * 0.78, math.sin(a) * 0.55, 0)
    return objs, []


def build_puddle():
    objs = [flat_blob("Water", 0.7, 0.4, 0.015, "Puddle", seed=5, wobble=0.12)]
    objs.append(flat_blob("Wet", 0.82, 0.5, 0.008, "BoothDark", seed=6, wobble=0.14))            # dark wet rim
    return objs, []


def build_moss_patch():
    objs = [flat_blob("Base", 0.55, 0.4, 0.02, "Moss", seed=8)]
    for i in range(10):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0, 0.45)
        objs.append(sphere((math.cos(a) * r, math.sin(a) * r * 0.7, 0.03), rnd.uniform(0.08, 0.15), "Moss", seg=6, rings=4, sz=0.06))
    return objs, []


def build_chain():
    objs = []
    p = Vector((-0.55, 0.05, 0.03))
    for i in range(9):                                                                         # links lying on the floor
        a = math.sin(i * 0.8) * 0.4
        d = Vector((math.cos(a), math.sin(a), 0)) * 0.13
        objs.append(add("torus", tuple(p), (0.07, 0.07, 0.07), (90 if i % 2 else 0, 0, math.degrees(a)), "Iron",
                        major_radius=1.0, minor_radius=0.35, major_segments=8, minor_segments=4))
        p += d
    objs.append(cube((0.66, 0.1, 0.05), (0.08, 0.06, 0.05), "Iron"))                          # shackle
    return objs, []


def build_skull():
    objs = []
    skull_at(objs, (0, 0, 0), 1.7)
    bone_at(objs, (-0.32, 0.16, 0.04), (0.12, 0.26, 0.04))
    return objs, []


# ---------------------------------------------------------------- portal ring
def ellipse_ring(name, outer, inner, cz, depth, mat, n=24):
    """A closed elliptical annulus standing in the XZ plane (hole along Y), depth along Y."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for (rx, rz) in (outer, inner):
        for y in (-depth / 2, depth / 2):
            rings.append([bm.verts.new((math.cos(math.tau * i / n) * rx, y, cz + math.sin(math.tau * i / n) * rz)) for i in range(n)])
    of, ob, inf, inb = rings
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((of[i], of[j], inf[j], inf[i]))        # front face
        bm.faces.new((ob[j], ob[i], inb[i], inb[j]))        # back face
        bm.faces.new((ob[i], ob[j], of[j], of[i]))          # outer rim
        bm.faces.new((inf[i], inf[j], inb[j], inb[i]))      # inner rim
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)        # closed manifold: safe
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(bpy.data.materials[mat])
    return o


def build_portal_ring():
    objs = [cube((0, 0, 0.09), (1.2, 0.42, 0.09), "DoorStoneDark"), cube((0, 0, 0.2), (1.08, 0.36, 0.04), "DoorStone")]
    objs.append(ellipse_ring("Ring", RING_OUTER, HOLE, RING_CENTRE_M, RING_DEPTH, "DoorStone"))
    for i in range(12):                                                                        # block joints + runes
        a = math.tau * (i + 0.5) / 12
        rx = (RING_OUTER[0] + HOLE[0]) / 2
        rz = (RING_OUTER[1] + HOLE[1]) / 2
        p = (math.cos(a) * rx, -RING_DEPTH / 2 - 0.005, RING_CENTRE_M + math.sin(a) * rz)
        objs.append(cube(p, (0.02, 0.01, 0.16), "DoorStoneDark", rot=(0, -math.degrees(a) + 90, 0)))
        b = math.tau * i / 12
        q = (math.cos(b) * rx, -RING_DEPTH / 2 - 0.01, RING_CENTRE_M + math.sin(b) * rz)
        objs.append(cube(q, (0.06, 0.012, 0.06), "RuneGlow", rot=(0, 45 + i * 20, 0)))       # a glowing rune
    objs.append(cube((0, -RING_DEPTH / 2 - 0.01, RING_CENTRE_M + RING_OUTER[1] - 0.1), (0.16, 0.03, 0.14), "DoorStoneDark"))  # keystone
    return objs, [empty("light", (0, 0, RING_CENTRE_M))]


# ---------------------------------------------------------------- dressing drafts
def crate_at(objs, loc, s=1.0, yaw=0.0):
    """A wooden crate: light planks inside a chunky dark frame on every edge + an X brace on the front."""
    x, y, z = loc
    h = 0.32 * s
    R = Matrix.Rotation(math.radians(yaw), 4, 'Z')
    def put(o):
        o.matrix_world = Matrix.Translation((x, y, z)) @ R @ Matrix.Translation(-Vector((x, y, z))) @ o.matrix_world
        objs.append(o)
    put(cube((x, y, z + h), (h * 0.96, h * 0.96, h * 0.96), "BoothWood"))
    f = h * 0.16
    for sx in (-1, 1):                                                                         # 12 frame edges
        for sy in (-1, 1):
            put(cube((x + sx * (h - f), y + sy * (h - f), z + h), (f, f, h), "BoothDark"))
            put(cube((x + sx * (h - f), y, z + h + sy * (h - f)), (f, h, f), "BoothDark"))
            put(cube((x, y + sx * (h - f), z + h + sy * (h - f)), (h, f, f), "BoothDark"))
    for ang in (45, -45):                                                                      # X brace on the front
        put(cube((x, y - h - 0.005, z + h), (h * 1.25, 0.012, f * 0.8), "BoothDark", rot=(0, ang, 0)))
    return h * 2


def build_crate():
    objs = []
    crate_at(objs, (0, 0, 0))
    return objs, []


def build_crate_stack():
    objs = []
    crate_at(objs, (-0.36, 0.05, 0), 1.0, 4)
    crate_at(objs, (0.36, -0.02, 0), 0.9, -6)
    crate_at(objs, (0.0, 0.05, 0.64), 0.85, 10)
    return objs, []


def build_barrel():
    objs = [loft("Staves", [[(math.cos(a) * r, math.sin(a) * r, z) for a in [math.tau * i / 10 for i in range(10)]]
                            for r, z in ((0.27, 0.0), (0.33, 0.25), (0.35, 0.45), (0.33, 0.65), (0.27, 0.9))], "BoothWood")]
    for z, r in ((0.16, 0.31), (0.74, 0.31)):                                                  # iron hoops
        objs.append(cyl((0, 0, z - 0.04), r + 0.015, 0.08, "Iron", n=10))
    objs.append(cyl((0, 0, 0.88), 0.25, 0.03, "BoothDark", n=10))                             # lid
    return objs, []


def build_cobweb():
    """A web across a wall corner: strands in a vertical plane set diagonally (-Y = toward the camera)."""
    objs = []
    corner = Vector((0.4, 0.4, 2.2))
    for k in range(5):                                                                         # radial strands
        a = math.radians(180 + k * 22)
        tip = corner + Vector((math.cos(a) * 0.9, -0.0, math.sin(a) * 0.9))
        objs.append(box_between(f"Radial{k}", tuple(corner), tuple(tip), 0.025, 0.012, "Web", up=Vector((0, 1, 0))))
    for r in (0.3, 0.55, 0.8):                                                                 # spiral rings
        pts = [corner + Vector((math.cos(math.radians(180 + k * 22)) * r, 0, math.sin(math.radians(180 + k * 22)) * r)) for k in range(5)]
        for i in range(4):
            objs.append(box_between(f"Ring{r}{i}", tuple(pts[i]), tuple(pts[i + 1]), 0.02, 0.012, "Web", up=Vector((0, 1, 0))))
    objs.append(sphere(tuple(corner + Vector((-0.45, -0.02, -0.5))), 0.06, "BoothDark", seg=6, rings=4))   # a spider
    for o in objs:                                                                             # set the web diagonally, bigger
        o.matrix_world = Matrix.Rotation(math.radians(45), 4, 'Z') @ Matrix.Scale(1.5, 4) @ o.matrix_world
    return objs, []


def build_bookshelf_broken():
    objs = [cube((0, 0.12, 1.0), (0.62, 0.16, 1.0), "BoothDark")]                              # carcass
    objs.append(cube((0, -0.02, 1.0), (0.56, 0.02, 0.94), "BoothWall"))                        # dark back
    for z in (0.08, 0.68, 1.28, 1.88):                                                          # shelves
        objs.append(cube((0, -0.06, z), (0.58, 0.12, 0.03), "BoothWood"))
    for z in (0.11, 0.71, 1.31):
        x = -0.52
        while x < 0.45:
            if rnd.random() < 0.18:                                                            # gaps where books fell out
                x += 0.12
                continue
            w = rnd.uniform(0.05, 0.09)
            h = rnd.uniform(0.32, 0.46)
            tilt = rnd.uniform(-12, 12) if rnd.random() < 0.3 else 0
            objs.append(cube((x + w, -0.1, z + h / 2), (w, 0.1, h / 2), rnd.choice(["Book1", "Book2", "Book3"]), rot=(0, tilt, 0)))
            x += w * 2 + 0.01
    objs.append(cube((0.35, -0.07, 1.6), (0.3, 0.12, 0.03), "BoothWood", rot=(0, 28, 0)))      # a snapped shelf
    for i in range(4):                                                                         # books on the floor
        objs.append(cube((rnd.uniform(-0.5, 0.5), rnd.uniform(-0.45, -0.25), 0.05), (0.14, 0.1, 0.04),
                         rnd.choice(["Book1", "Book2", "Book3"]), rot=(0, 0, rnd.uniform(0, 90))))
    return objs, []


def build_chains_hanging():
    """Wall-mounted: an iron bar ~2.6 m up on the wall face (origin on the ground under it, wall base line) with
    two chains hanging to shackles."""
    objs = [cube((0, 0.02, 2.6), (0.5, 0.05, 0.06), "Iron")]
    for x, n in ((-0.32, 9), (0.3, 6)):
        z = 2.52
        for i in range(n):
            objs.append(add("torus", (x, -0.05, z), (0.065, 0.065, 0.065), (90, 0, 90 if i % 2 else 0), "Iron",
                            major_radius=1.0, minor_radius=0.35, major_segments=8, minor_segments=4))
            z -= 0.13
        objs.append(add("torus", (x, -0.05, z - 0.02), (0.1, 0.1, 0.1), (90, 0, 0), "Iron",
                        major_radius=1.0, minor_radius=0.3, major_segments=8, minor_segments=4))  # shackle ring
    return objs, []


BUILD = {"pillar": build_pillar, "pillar_broken": build_pillar_broken, "dummy": build_dummy,
         "bone_pile_left": lambda: build_bone_pile(-1), "bone_pile_right": lambda: build_bone_pile(1),
         "blood_pool": build_blood_pool, "chain": build_chain, "moss_patch": build_moss_patch, "puddle": build_puddle,
         "skull": build_skull, "portal_ring": build_portal_ring, "crate": build_crate, "crate_stack": build_crate_stack,
         "barrel": build_barrel, "cobweb": build_cobweb, "bookshelf_broken": build_bookshelf_broken,
         "chains_hanging": build_chains_hanging}


if True:
    reset_scene()
    dungeon_materials()
    x = 0.0
    for name, fn in BUILD.items():
        rnd.seed(sum(ord(ch) * (i + 1) for i, ch in enumerate(name)))
        objs, socks = fn()
        m = export_model(OUT, name, objs, socks)
        for o in [m] + list(socks):
            o.location.x += x
            if o in socks:
                o.name = f"{name}.{o.name}"
        x += 3.0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "dungeon_props.blend"))
