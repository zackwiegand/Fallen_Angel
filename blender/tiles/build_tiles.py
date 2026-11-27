"""3D sources for the tile atlases (every visual asset derives from 3D).

Run headless:
    blender -b -P blender/tiles/build_tiles.py
    godot --headless --path . --import
    godot --path . -s tools/bake_tiles.gd            # renders them into assets/env/*_tiles.png (+ _n.png)

Writes assets/tiles_src/<name>.glb: small periodic surfaces, one block each, authored so that copies placed side
by side (the bake renders 3x3 copies and keeps the middle) join without seams. Blender axes: x right, y AWAY from
the game camera, z up; glTF turns that into Godot's x right, -z away, y up.

Scale = the game's: METRES_PER_PX = 3/68, camera 38 deg down, so a 16 px tile is
    TILE_W = 16 * MPP                    wide (x)
    TILE_D = 16 * MPP / sin(38)          deep on the ground (y)
    TILE_H = 16 * MPP / cos(38)          tall on a wall face (z)
Pieces may straddle a block edge: the bake places 3x3 copies of the block (one period apart), so the
neighbour copy completes them. Blocks (4 x 4 tiles = one 64 x 64 atlas block):
    cobble_{base,worn,damaged}   ground block 4 x 4 tiles (same stone layout, so variants mix seamlessly)
    grass_base, dirt_base        ground, period ONE tile (any variant may sit next to any other)
    grass_tufts_<v>, dirt_pebbles_<v>   interior detail per variant (kept off the tile edges)
    board_{red,cream}[_worn]     one plaza board (one tile)
    dungeon_wall                 stone wall, 4 tiles wide, face 4 tiles tall + cap 1 tile deep
    park_hedge                   hedge, 4 tiles wide, face 2 tiles tall + top 1 tile deep
    park_fence, park_fence_side  iron fence across the view (4 tiles wide) / running away (1 tile deep)
Materials are only names; tools/bake_tiles.gd gives them toon colours (its TILE_PALETTE).
"""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(REPO, "assets", "tiles_src")
MPP = 3.0 / 68.0
E = math.radians(38.0)
TILE_W = 16 * MPP
TILE_D = 16 * MPP / math.sin(E)
TILE_H = 16 * MPP / math.cos(E)
BW, BD = 4 * TILE_W, 4 * TILE_D


# ------------------------------------------------------------------ helpers
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_mats = {}


def mat(name):
    if name not in _mats:
        _mats[name] = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    return _mats[name]


class Builder:
    """Collects geometry into one mesh. Each primitive is built in its own small bmesh with every face given
    its material, then merged in (bmesh reuses freed slots, so "faces after index n" isn't reliable)."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mat_index = {}
        self._tmp_mesh = bpy.data.meshes.new("_tmp")

    def _mi(self, m):
        if m not in self.mat_index:
            self.mat_index[m] = len(self.mat_index)
        return self.mat_index[m]

    def _merge(self, part, m):
        i = self._mi(m)
        for f in part.faces:
            f.material_index = i
            f.smooth = False
        part.to_mesh(self._tmp_mesh)
        part.free()
        self.bm.from_mesh(self._tmp_mesh)

    def box(self, center, size, m, bevel=0.0, rot_z=0.0):
        part = bmesh.new()
        r = bmesh.ops.create_cube(part, size=1.0)
        verts = r["verts"]
        bmesh.ops.scale(part, vec=Vector(size), verts=verts)
        if rot_z:
            bmesh.ops.rotate(part, cent=Vector((0, 0, 0)), matrix=Matrix.Rotation(rot_z, 3, 'Z'), verts=verts)
        bmesh.ops.translate(part, vec=Vector(center), verts=verts)
        if bevel > 0:
            bmesh.ops.bevel(part, geom=list(part.edges), offset=bevel, segments=1, affect='EDGES', profile=0.5)
        self._merge(part, m)

    def blob(self, center, radius, m, subdiv=1, squash=1.0):
        """Faceted rounded lump (icosphere), radius = (rx, ry, rz) or a number."""
        if not isinstance(radius, (tuple, list)):
            radius = (radius, radius, radius * squash)
        part = bmesh.new()
        r = bmesh.ops.create_icosphere(part, subdivisions=subdiv, radius=1.0)
        bmesh.ops.scale(part, vec=Vector(radius), verts=r["verts"])
        bmesh.ops.translate(part, vec=Vector(center), verts=r["verts"])
        self._merge(part, m)

    def cone(self, center, r, h, m, segs=4):
        part = bmesh.new()
        res = bmesh.ops.create_cone(part, cap_ends=True, segments=segs, radius1=r, radius2=0.0, depth=h)
        bmesh.ops.translate(part, vec=Vector(center) + Vector((0, 0, h / 2)), verts=res["verts"])
        self._merge(part, m)

    def heightfield(self, w, d, nx, ny, fn, m, z0=0.0):
        """Grid over [0,w] x [0,d] with z = z0 + fn(x, y), facing up."""
        part = bmesh.new()
        verts = [[part.verts.new((w * i / nx, d * j / ny, z0 + fn(w * i / nx, d * j / ny))) for i in range(nx + 1)]
                 for j in range(ny + 1)]
        for j in range(ny):
            for i in range(nx):
                part.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
        self._merge(part, m)

    def build(self, name):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for mname, _ in sorted(self.mat_index.items(), key=lambda kv: kv[1]):
            me.materials.append(mat(mname))
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        bpy.data.meshes.remove(self._tmp_mesh)
        return ob


def export(ob, name):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True,
                              export_yup=True, export_animations=False, export_image_format='NONE')
    bpy.data.objects.remove(ob)
    print("wrote", path)


def periodic(fn_terms, w, d):
    """z(x, y) = sum a * sin(2 pi (kx x / w + ky y / d) + ph): integer kx, ky => periodic over w x d."""
    def f(x, y):
        return sum(a * math.sin(2 * math.pi * (kx * x / w + ky * y / d) + ph) for a, kx, ky, ph in fn_terms)
    return f


def wrapped(pos, w, d):
    """Just the position: the bake renders periodic copies of the whole block, so a piece straddling the block
    edge is completed by its neighbour copy (copying it here too would double it)."""
    return [(pos[0], pos[1])]


# ------------------------------------------------------------------ cobbles (dungeon floor)
def cobbles(variant):
    """8 rows x 6 stones per 4x4-tile block, alternate rows offset half a stone; same layout every variant."""
    rng = random.Random(41)
    b = Builder()
    b.box((BW / 2, BD / 2, -0.02), (BW, BD, 0.04), "Mortar")          # the mortar bed (periodic: flat)
    rows, cols = 8, 6
    pw, pd = BW / cols, BD / rows
    vr = random.Random(97 + {"base": 0, "worn": 1, "damaged": 2}[variant])
    for j in range(rows):
        for i in range(cols):
            cx = (i + 0.5 + (0.5 if j % 2 else 0.0)) * pw + rng.uniform(-0.05, 0.05)
            cy = (j + 0.5) * pd + rng.uniform(-0.04, 0.04)
            rx = pw * rng.uniform(0.5, 0.56)
            ry = pd * rng.uniform(0.5, 0.56)
            h = rng.uniform(0.09, 0.13)
            m, dz, skip, crack = "Cobble", 0.0, False, False
            roll = vr.random()
            if variant == "worn" and roll < 0.35:
                m, dz = "CobbleWorn", -0.035
            if variant == "damaged":
                if roll < 0.14:
                    skip = True
                elif roll < 0.3:
                    crack = True
            for (x, y) in wrapped((cx, cy), BW, BD):
                if skip:
                    b.blob((x, y, -0.03), (rx * 0.7, ry * 0.7, 0.02), "Hole")
                    continue
                if crack:                                              # two halves, split along x
                    for s in (-1, 1):
                        b.blob((x + s * rx * 0.5, y, dz - 0.015), (rx * 0.47, ry * 0.95, h * 0.85), m, subdiv=2)
                else:
                    b.blob((x, y, dz - 0.02), (rx, ry, h), m, subdiv=2)
    if variant == "damaged":
        mr = random.Random(5)
        for k in range(16):                                             # moss in the joints
            x, y = mr.uniform(0, BW), mr.uniform(0, BD)
            for (px, py) in wrapped((x, y), BW, BD):
                b.blob((px, py, 0.0), (0.09, 0.07, 0.03), "Moss")
    return b.build("cobble_" + variant)


# ------------------------------------------------------------------ grass / dirt (park ground)
GRASS_TERMS = [(0.018, 1, 0, 0.3), (0.014, 0, 1, 1.1), (0.012, 1, 1, 2.0), (0.01, 2, -1, 0.7), (0.008, -1, 2, 4.1)]
DIRT_TERMS = [(0.008, 1, 0, 0.9), (0.007, 0, 1, 2.2), (0.006, 1, -1, 1.3)]


def ground_base(name, terms, m):
    b = Builder()
    b.heightfield(TILE_W, TILE_D, 12, 18, periodic(terms, TILE_W, TILE_D), m)
    return b.build(name)


def interior(rng, margin_x=0.14, margin_y=0.2):
    return (rng.uniform(margin_x, TILE_W - margin_x), rng.uniform(margin_y, TILE_D - margin_y))


def grass_tufts(v):
    """Short bumpy clumps; variants 5/6 add a dark matted clump, 7 clover dots. Kept off the tile edges."""
    rng = random.Random(300 + v)
    b = Builder()
    n = 3 + (v % 3) * 2
    for k in range(n):
        x, y = interior(rng)
        for c in range(rng.randint(2, 4)):                           # a clump of round tufts
            b.blob((x + rng.uniform(-0.05, 0.05), y + rng.uniform(-0.06, 0.06), 0.02),
                   (rng.uniform(0.035, 0.055), rng.uniform(0.035, 0.055), rng.uniform(0.04, 0.07)), "GrassTuft")
    if v in (5, 6):
        x, y = TILE_W / 2, TILE_D / 2
        b.blob((x, y, 0.0), (0.16, 0.22, 0.025), "GrassDark")
    if v == 7:
        for k in range(3):
            x, y = interior(rng)
            b.blob((x, y, 0.035), (0.03, 0.03, 0.02), "Clover")
    if not b.mat_index:
        b.blob((TILE_W / 2, TILE_D / 2, -0.2), 0.01, "GrassTuft")
    return b.build("grass_tufts_%d" % v)


def dirt_pebbles(v):
    """Gravel: pebbles of a few sizes; variants 1/3 add a cart rut."""
    rng = random.Random(500 + v)
    b = Builder()
    for k in range(14 + v * 2):
        x, y = interior(rng, 0.06, 0.1)
        r = rng.uniform(0.03, 0.06)
        b.blob((x, y, 0.0), (r, r * rng.uniform(0.9, 1.4), r * 0.8), "Pebble" if k % 3 else "PebbleDark")
    for k in range(10):                                                 # fine grit
        x, y = interior(rng, 0.05, 0.08)
        b.blob((x, y, 0.005), (0.018, 0.022, 0.014), "Grit")
    if v % 2 == 1:
        b.box((TILE_W / 2, TILE_D * 0.55, -0.005), (TILE_W - 0.12, 0.09, 0.01), "DirtDark")
    return b.build("dirt_pebbles_%d" % v)


# ------------------------------------------------------------------ plaza boards
def board(color, worn):
    b = Builder()
    b.box((TILE_W / 2, TILE_D / 2, -0.03), (TILE_W, TILE_D, 0.04), "BoardGap")
    b.box((TILE_W / 2, TILE_D / 2, 0.0), (TILE_W - 0.05, TILE_D - 0.09, 0.12), "Board" + color, bevel=0.05)
    if worn:
        rng = random.Random(77 if color == "Red" else 78)
        for k in range(4):
            x, y = interior(rng, 0.12, 0.18)
            b.blob((x, y, 0.06), (0.06, 0.045, 0.012), "BoardScuff")
    return b.build("board_%s%s" % (color.lower(), "_worn" if worn else ""))


# ------------------------------------------------------------------ dungeon wall: 4 tiles wide, 4 tall, cap 1 deep
def dungeon_wall():
    rng = random.Random(11)
    b = Builder()
    H, D = 4 * TILE_H, TILE_D
    b.box((BW / 2, D / 2, H / 2), (BW, D, H), "WallMortar")            # core (the mortar shows in the joints)
    course_h = TILE_H / 2                                                # 8 courses
    y = 0.0
    for c in range(8):
        z0 = c * course_h
        x = rng.uniform(0, 0.35) + (0.0 if c % 2 == 0 else 0.3)
        while x < BW:
            w = rng.uniform(0.5, 0.85)
            bx = min(w, BW - x + 0.0001)
            cx = x + w / 2
            for (px, _) in wrapped((cx, 0), BW, 0):
                b.box((px, -0.035, z0 + course_h / 2), (w - 0.05, 0.11, course_h - 0.06),
                      "WallStone" if rng.random() > 0.15 else "WallStoneDark", bevel=0.03)
            x += w
    x = 0.0                                                             # cap: flat slabs on top, slight lip
    while x < BW:
        w = rng.uniform(0.55, 0.9)
        cx = x + w / 2
        for (px, _) in wrapped((cx, 0), BW, 0):
            b.box((px, D / 2 - 0.04, H + 0.05), (w - 0.04, D + 0.06, 0.1), "WallCap", bevel=0.025)
        x += w
    return b.build("dungeon_wall")


# ------------------------------------------------------------------ park hedge: 4 wide, face 2 tall, top 1 deep
def park_hedge():
    rng = random.Random(23)
    b = Builder()
    H, D = 2 * TILE_H, TILE_D
    b.box((BW / 2, D / 2 + 0.05, H / 2 - 0.02), (BW, D + 0.1, H - 0.04), "HedgeCore")
    for k in range(90):                                                 # leaf clumps on the face
        x, z = rng.uniform(0, BW), rng.uniform(0.15, H - 0.05)
        r = rng.uniform(0.09, 0.17)
        for (px, _) in wrapped((x, 0), BW, 0):
            b.blob((px, -0.02 + rng.uniform(-0.03, 0.03), z), (r, r * 0.7, r), "Hedge")
    for k in range(70):                                                 # ... and on top
        x, y = rng.uniform(0, BW), rng.uniform(0.0, D)
        r = rng.uniform(0.1, 0.18)
        for (px, _) in wrapped((x, 0), BW, 0):
            b.blob((px, y, H - 0.05), (r, r, r * 0.7), "HedgeTop")
    return b.build("park_hedge")


# ------------------------------------------------------------------ park fence
FENCE_H = 0.72


def _fence_run(b, length, along_x, n_bars):
    step = length / n_bars
    for k in range(n_bars):
        t = (k + 0.5) * step
        tall = FENCE_H if k % 2 == 0 else FENCE_H - 0.06
        p = (t, 0.0) if along_x else (0.0, t)
        b.box((p[0], p[1], tall / 2), (0.06, 0.06, tall), "Iron", bevel=0.01)
        b.cone((p[0], p[1], tall), 0.05, 0.12, "Gold")
    for zr in (0.24, 0.56):                                             # rails
        size = (length + 0.002, 0.05, 0.05) if along_x else (0.05, length + 0.002, 0.05)
        c = (length / 2, 0.0, zr) if along_x else (0.0, length / 2, zr)
        b.box(c, size, "Iron")


def park_fence():
    b = Builder()
    _fence_run(b, BW, True, 16)
    return b.build("park_fence")


def park_fence_side():
    b = Builder()
    _fence_run(b, TILE_D, False, 4)
    return b.build("park_fence_side")


# ------------------------------------------------------------------
def main():
    reset()
    for v in ("base", "worn", "damaged"):
        export(cobbles(v), "cobble_" + v)
    export(ground_base("grass_base", GRASS_TERMS, "Grass"), "grass_base")
    export(ground_base("dirt_base", DIRT_TERMS, "Dirt"), "dirt_base")
    for v in range(8):
        export(grass_tufts(v), "grass_tufts_%d" % v)
    for v in range(4):
        export(dirt_pebbles(v), "dirt_pebbles_%d" % v)
    for c in ("Red", "Cream"):
        for w in (False, True):
            export(board(c, w), "board_%s%s" % (c.lower(), "_worn" if w else ""))
    export(dungeon_wall(), "dungeon_wall")
    export(park_hedge(), "park_hedge")
    export(park_fence(), "park_fence")
    export(park_fence_side(), "park_fence_side")


main()
