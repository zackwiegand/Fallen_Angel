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
    pillar, pillar_broken        dungeon pillar (2 tiles wide, 1 deep, 4 tall / broken at ~2), atlas cols 4-7
    curb_{top,bottom,left,right} park plaza curb strips (one tile, stone along one edge)
Decals (decal_<name>): small objects lying on the ground inside an N x M tile footprint, x in [0, N*TILE_W],
y in [0, M*TILE_D] (no wrapping; the bake renders them once). Kept low (a few cm) and clear of the far edge so
nothing sticks out of the cell on screen. Layouts: see DECALS_DUNGEON / DECALS_PARK below.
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
    """Detail follows docs/art/texture_principles.md: dark stones come in clumps (a smooth, x-periodic field), the
    bottom courses (where wall meets floor) and the top course get more dark stones and chipped corners, the
    middle stays calm; bricks sit at slightly different depths so the toon bands vary stone to stone."""
    rng = random.Random(11)
    b = Builder()
    H, D = 4 * TILE_H, TILE_D
    b.box((BW / 2, D / 2, H / 2), (BW, D, H), "WallMortar")            # core (the mortar shows in the joints)
    course_h = TILE_H / 2                                                # 8 courses
    for c in range(8):
        z0 = c * course_h
        x = rng.uniform(0, 0.35) + (0.0 if c % 2 == 0 else 0.3)
        edge = c < 2 or c == 7                                           # detail pockets: base + top
        while x < BW:
            w = rng.uniform(0.5, 0.85)
            cx = x + w / 2
            clump = 0.5 + 0.5 * math.sin(2 * math.pi * cx / BW + 1.3) * math.cos(math.pi * c / 3.5 + 0.4)
            dark = 0.04 + 0.35 * max(0.0, clump - 0.45) / 0.55 + (0.22 if c < 2 else 0.0)
            m = "WallStoneDark" if rng.random() < dark else "WallStone"
            yy = -0.035 + rng.uniform(-0.014, 0.014)
            chip = rng.random() < (0.5 if edge else 0.08)
            for (px, _) in wrapped((cx, 0), BW, 0):
                _wall_stone(b, rng, px, yy, z0, w, course_h, m, chip)
            x += w
    x = 0.0                                                             # cap: flat slabs on top, slight lip
    while x < BW:
        w = rng.uniform(0.55, 0.9)
        cx = x + w / 2
        for (px, _) in wrapped((cx, 0), BW, 0):
            b.box((px, D / 2 - 0.04, H + 0.05 + rng.uniform(-0.008, 0.008)), (w - 0.04, D + 0.06, 0.1), "WallCap",
                  bevel=0.025)
        x += w
    return b.build("dungeon_wall")


def _wall_stone(b, rng, cx, y, z0, w, h, m, chip):
    """One wall stone; `chip` knocks a top corner off (an L of two boxes), so the mortar shows in the notch."""
    sw, sh = w - 0.05, h - 0.06
    if not chip:
        b.box((cx, y, z0 + h / 2), (sw, 0.11, sh), m, bevel=0.03)
        return
    side = rng.choice((-1, 1))
    cw, ch = rng.uniform(0.07, 0.12), rng.uniform(0.06, 0.09)
    b.box((cx - side * cw / 2, y, z0 + h / 2), (sw - cw, 0.11, sh), m, bevel=0.03)
    b.box((cx + side * (sw - cw) / 2, y, z0 + 0.03 + (sh - ch) / 2), (cw, 0.11, sh - ch), m, bevel=0.015)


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
    for k in range(7):                                                  # sunlit clumps in small groups on the
        g = BW * (k + rng.uniform(0.0, 0.5)) / 7                        # top (highlights on top edges, clustered)
        for j in range(rng.randint(2, 3)):
            x, r = g + rng.uniform(-0.15, 0.15), rng.uniform(0.09, 0.13)
            for (px, _) in wrapped((x, 0), BW, 0):
                b.blob((px, rng.uniform(0.05, D * 0.6), H + 0.03), (r, r, r * 0.7), "HedgeLite")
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




# ------------------------------------------------------------------ dungeon pillars + park curbs (tile atlas)
def pillar(broken):
    """Square stone pillar: 2 tiles wide, 1 tile deep, 4 tiles of face (broken: ~2 with a jagged top)."""
    rng = random.Random(61 if broken else 60)
    b = Builder()
    W, D = 2 * TILE_W, TILE_D
    H = (2.0 if broken else 4.0) * TILE_H
    b.box((W / 2, D / 2, H / 2), (W - 0.02, D - 0.02, H), "WallMortar")
    course = TILE_H / 2
    c = 0
    while (c + 1) * course <= H + 0.001:
        z0 = c * course
        x = -0.25 if c % 2 else 0.0
        while x < W:
            w = rng.uniform(0.45, 0.7)
            x0, x1 = max(x, 0.0), min(x + w, W)
            if x1 - x0 > 0.08:
                b.box(((x0 + x1) / 2, -0.03, z0 + course / 2), (x1 - x0 - 0.04, 0.1, course - 0.05),
                      "WallStone" if rng.random() > 0.2 else "WallStoneDark", bevel=0.025)
            x += w
        c += 1
    if broken:                                   # jagged broken top: uneven chunks, fresh lit stone
        for k in range(7):
            x = (k + 0.5) * W / 7
            h = rng.uniform(0.05, 0.55)
            b.box((x, D / 2, H + h / 2), (W / 7 + 0.02, D * rng.uniform(0.6, 1.0), h), "PillarBreak", bevel=0.02)
    else:
        b.box((W / 2, D / 2, H + 0.05), (W + 0.06, D + 0.06, 0.1), "WallCap", bevel=0.025)
    return b.build("pillar_broken" if broken else "pillar")


def curb(side):
    """A stone curb along one edge of a tile (park plaza border): top = far edge, bottom = near, left, right."""
    b = Builder()
    t = 0.12
    if side in ("top", "bottom"):
        y = TILE_D - t / 2 if side == "top" else t / 2
        for k in range(2):
            b.box((TILE_W * (k + 0.5) / 2, y, 0.04), (TILE_W / 2 - 0.02, t, 0.08), "Curb", bevel=0.015)
    else:
        x = t / 2 if side == "left" else TILE_W - t / 2
        for k in range(2):
            b.box((x, TILE_D * (k + 0.5) / 2, 0.04), (t, TILE_D / 2 - 0.02, 0.08), "Curb", bevel=0.015)
    return b.build("curb_" + side)


# ------------------------------------------------------------------ decals
def foot(n=1, m=1):
    return n * TILE_W, m * TILE_D


def inside(rng, n=1, m=1, mx=0.08, near=0.1, far=0.22):
    w, d = foot(n, m)
    return rng.uniform(mx, w - mx), rng.uniform(near, d - far)


def flat_blob(b, x, y, rx, ry, m, z=0.004, h=0.01):
    b.blob((x, y, z), (rx, ry, h), m, subdiv=1)


def stroke(b, pts, width, m, z=0.003, h=0.012):
    """Thin raised strip along a polyline (cracks, streaks, tracks)."""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        b.box(((x0 + x1) / 2, (y0 + y1) / 2, z), (L + width * 0.6, width, h), m, rot_z=math.atan2(y1 - y0, x1 - x0))


def bone(b, a, c, r, m="Bone"):
    """A long bone between two ground points: shaft + knobbly ends."""
    (x0, y0), (x1, y1) = a, c
    L = math.hypot(x1 - x0, y1 - y0)
    b.box(((x0 + x1) / 2, (y0 + y1) / 2, r), (L, r * 1.4, r * 1.4), m, rot_z=math.atan2(y1 - y0, x1 - x0))
    for (x, y) in (a, c):
        b.blob((x, y, r * 1.1), (r * 1.5, r * 1.5, r * 1.3), m)


def skull(b, x, y, s=1.0, m="Bone"):
    b.blob((x, y, 0.07 * s), (0.11 * s, 0.13 * s, 0.08 * s), m, subdiv=2)         # cranium
    b.blob((x, y - 0.09 * s, 0.035 * s), (0.07 * s, 0.05 * s, 0.035 * s), m)     # jaw / face
    for sx in (-1, 1):                                                   # eye sockets on the face (toward camera)
        b.blob((x + sx * 0.045 * s, y - 0.118 * s, 0.075 * s), (0.032 * s, 0.022 * s, 0.03 * s), "Socket")
    b.blob((x, y - 0.13 * s, 0.045 * s), (0.014 * s, 0.014 * s, 0.014 * s), "Socket")        # nose


def moss_tuft(v):
    rng = random.Random(800 + v)
    b = Builder()
    cx, cy = TILE_W / 2 + rng.uniform(-0.05, 0.05), TILE_D * 0.42
    for k in range(6 + v):
        x, y = cx + rng.uniform(-0.2, 0.2), cy + rng.uniform(-0.26, 0.24)
        r = rng.uniform(0.07, 0.12)
        b.blob((x, y, 0.0), (r, r * 1.15, r * 0.45), "MossLite" if k % 3 == 0 else "Moss")
    return b.build("decal_moss_tuft_%d" % v)


def moss_patch():
    rng = random.Random(820)
    b = Builder()
    w, d = foot(2, 2)
    for k in range(46):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random())
        x, y = w / 2 + math.cos(a) * r * w * 0.36, d * 0.44 + math.sin(a) * r * d * 0.3
        rr = rng.uniform(0.1, 0.17) * (1.25 - r * 0.6)
        b.blob((x, y, 0.0), (rr, rr * 1.1, rr * 0.4), "MossLite" if k % 4 == 0 else "Moss")
    return b.build("decal_moss_patch")


def wall_moss(v):
    """Moss creeping along the far edge (the cell under a wall base)."""
    rng = random.Random(840 + v)
    b = Builder()
    for k in range(10):
        x = rng.uniform(0.05, TILE_W - 0.05)
        y = TILE_D - rng.uniform(0.22, 0.42) * (1.0 if k % 2 else 0.7)
        r = rng.uniform(0.07, 0.11)
        b.blob((x, y, 0.0), (r, r * 1.3, r * 0.3), "Moss" if k % 3 else "MossLite")
    return b.build("decal_wall_moss_%d" % v)


def blood_splat(v):
    rng = random.Random(860 + v)
    b = Builder()
    cx, cy = TILE_W / 2, TILE_D * 0.45
    flat_blob(b, cx, cy, 0.2, 0.26, "Blood")
    for k in range(7):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.22, 0.34)
        flat_blob(b, cx + math.cos(a) * r * 0.8, cy + math.sin(a) * r * 1.1, rng.uniform(0.04, 0.07), rng.uniform(0.05, 0.08), "Blood")
    flat_blob(b, cx - 0.05, cy + 0.06, 0.07, 0.06, "BloodWet", z=0.01)
    return b.build("decal_blood_splat_%d" % v)


def blood_smear():
    b = Builder()
    pts = [(0.08, 0.14), (0.22, 0.32), (0.36, 0.5), (0.5, 0.66), (0.62, 0.8)]
    stroke(b, pts, 0.16, "Blood", h=0.01)
    flat_blob(b, 0.1, 0.16, 0.11, 0.12, "Blood")
    flat_blob(b, 0.16, 0.22, 0.05, 0.04, "BloodWet", z=0.012)
    return b.build("decal_blood_smear")


def blood_pool():
    rng = random.Random(880)
    b = Builder()
    w, d = foot(2, 1)
    flat_blob(b, w / 2, d * 0.45, w * 0.42, d * 0.32, "Blood", h=0.012)
    for k in range(5):
        flat_blob(b, w / 2 + rng.uniform(-0.55, 0.55), d * 0.45 + rng.uniform(-0.3, 0.22), 0.08, 0.08, "Blood")
    flat_blob(b, w * 0.42, d * 0.52, 0.18, 0.07, "BloodWet", z=0.012)     # wet sheen
    return b.build("decal_blood_pool")


def crack(v, m="Crack"):
    rng = random.Random(900 + v)
    b = Builder()
    x, y = rng.uniform(0.06, 0.14), rng.uniform(0.15, 0.3)
    pts = [(x, y)]
    for k in range(5):
        x = min(TILE_W - 0.05, x + rng.uniform(0.08, 0.13))
        y = min(TILE_D - 0.25, max(0.08, y + rng.uniform(-0.1, 0.18)))
        pts.append((x, y))
    stroke(b, pts, 0.06, m, z=0.004, h=0.006)
    if v % 2 == 0:                                                       # a branch
        i = len(pts) // 2
        bx, by = pts[i]
        stroke(b, [(bx, by), (bx + 0.08, by + 0.2)], 0.05, m, z=0.004, h=0.006)
    return b.build("decal_%s_%d" % (m.lower(), v))


def puddle(name):
    b = Builder()
    w, d = foot(2, 1)
    flat_blob(b, w / 2, d * 0.45, w * 0.42, d * 0.3, "WaterDeep", h=0.008)
    flat_blob(b, w / 2 + 0.02, d * 0.5, w * 0.33, d * 0.2, "Water", z=0.008, h=0.006)
    flat_blob(b, w * 0.4, d * 0.56, 0.13, 0.035, "WaterSheen", z=0.014, h=0.004)   # sky sheen
    return b.build(name)


def loose_bones(v):
    rng = random.Random(920 + v)
    b = Builder()
    for k in range(2):
        x, y = inside(rng, mx=0.22, near=0.25, far=0.4)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(0.34, 0.46)
        bone(b, (x - math.cos(a) * L / 2, y - math.sin(a) * L / 2), (x + math.cos(a) * L / 2, y + math.sin(a) * L / 2), 0.032)
    return b.build("decal_loose_bones_%d" % v)


def chain():
    b = Builder()
    w, d = foot(2, 1)
    n = 8
    for k in range(n):
        x = 0.14 + k * (w - 0.28) / (n - 1)
        y = d * 0.45 + math.sin(k * 0.9) * 0.1
        if k % 2 == 0:                                                   # link lying flat: a ring of 4 bars
            for (dx, dy, sx, sy) in ((0, 0.055, 0.15, 0.035), (0, -0.055, 0.15, 0.035), (0.065, 0, 0.035, 0.11), (-0.065, 0, 0.035, 0.11)):
                b.box((x + dx, y + dy, 0.02), (sx, sy, 0.035), "Iron")
        else:                                                            # link standing on edge
            b.box((x, y, 0.05), (0.15, 0.035, 0.09), "Iron")
    return b.build("decal_chain")


def rubble(v):
    rng = random.Random(940 + v)
    b = Builder()
    for k in range(4 + v):
        x, y = inside(rng, mx=0.12, near=0.14, far=0.35)
        r = rng.uniform(0.07, 0.13)
        b.blob((x, y, r * 0.35), (r, r * rng.uniform(0.8, 1.3), r * 0.6), "RubbleStone" if k % 3 else "RubbleDark")
    return b.build("decal_rubble_%d" % v)


def bone_pile():
    """A heap of bones and skulls piled into a corner: a low dark bed, bones and skulls on top, higher to the right."""
    rng = random.Random(960)
    b = Builder()
    w, d = foot(3, 2)
    b.blob((w * 0.55, d * 0.42, -0.02), (w * 0.4, d * 0.3, 0.05), "BoneDark", subdiv=2)   # dirt / dark bed
    for k in range(26):
        x, y = rng.uniform(0.2, w - 0.2), rng.uniform(0.2, d * 0.75)
        up = 0.03 + 0.06 * (x / w)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(0.28, 0.42)
        bx, by = math.cos(a) * L / 2, math.sin(a) * L / 2
        b.box((x, y, up + 0.03), (L, 0.05, 0.05), "Bone", rot_z=a)
        b.blob((x - bx, y - by, up + 0.035), (0.045, 0.045, 0.04), "Bone")
        b.blob((x + bx, y + by, up + 0.035), (0.045, 0.045, 0.04), "Bone")
    for (fx, fy, s) in ((0.3, 0.42, 1.5), (0.58, 0.3, 1.7), (0.8, 0.5, 1.4)):
        skull(b, w * fx, d * fy, s)
    return b.build("decal_bone_pile")


DECAL_TINTS = {"red": ("PetalRed", "PetalRedLite"), "yellow": ("PetalYellow", "PetalYellowLite"),
               "white": ("PetalWhite", "PetalWhiteLite")}


def flowers(v):
    rng = random.Random(1000 + v)
    b = Builder()
    kinds = ["red", "yellow", "white"]
    for k in range(4):
        x, y = inside(rng, mx=0.14, near=0.18, far=0.36)
        kind = kinds[v] if v < 3 else kinds[k % 3]
        dark, lite = DECAL_TINTS[kind]
        b.box((x, y + 0.03, 0.04), (0.02, 0.02, 0.08), "Stem")
        for a in range(5):
            ang = a * math.tau / 5 + 0.4
            b.blob((x + math.cos(ang) * 0.05, y + math.sin(ang) * 0.06, 0.085), (0.045, 0.045, 0.022), dark)
        b.blob((x, y, 0.1), (0.03, 0.03, 0.02), lite)
        b.blob((x + 0.06, y + 0.1, 0.01), (0.06, 0.035, 0.012), "Stem")                # leaf
    return b.build("decal_flowers_%d" % v)


def popcorn(v):
    rng = random.Random(1020 + v)
    b = Builder()
    for k in range(13):
        x, y = inside(rng, mx=0.1, near=0.12, far=0.3)
        r = rng.uniform(0.04, 0.055)
        b.blob((x, y, r * 0.8), (r, r * 1.1, r * 0.9), "Popcorn" if k % 4 else "PopcornDark")
    if v == 0:                                                           # the tipped striped box
        for i in range(4):
            b.box((0.12 + i * 0.05, 0.3, 0.07), (0.05, 0.22, 0.13), "BoxRed" if i % 2 == 0 else "BoxWhite")
    return b.build("decal_popcorn_%d" % v)


def confetti(v):
    rng = random.Random(1040 + v)
    b = Builder()
    cols = ["ConfettiRed", "ConfettiYellow", "ConfettiBlue", "ConfettiPink", "PetalWhiteLite"]
    for k in range(16):
        x, y = inside(rng, mx=0.05, near=0.06, far=0.14)
        b.box((x, y, 0.004), (0.05, 0.05, 0.006), cols[k % len(cols)], rot_z=rng.uniform(0, math.pi))
    return b.build("decal_confetti_%d" % v)


def feathers(v, kind):
    rng = random.Random(1060 + v + (10 if kind == "russet" else 0))
    b = Builder()
    m = "FeatherWhite" if kind == "white" else "FeatherRusset"
    for k in range(3):
        x, y = inside(rng, mx=0.18, near=0.2, far=0.34)
        a = rng.uniform(0, math.pi)
        part = 0.14
        for s in range(3):                                               # a feather: tapering flat segments
            t = (s - 1) * part * 0.7
            b.box((x + math.cos(a) * t, y + math.sin(a) * t, 0.01), (part * 0.8, 0.075 - s * 0.017, 0.016), m, rot_z=a)
        b.box((x, y, 0.02), (part * 2.2, 0.014, 0.012), "FeatherQuill", rot_z=a)
    return b.build("decal_feathers_%s_%d" % (kind, v))


def tickets(v):
    rng = random.Random(1080 + v)
    b = Builder()
    for k in range(2):
        x, y = inside(rng, mx=0.16, near=0.18, far=0.3)
        a = rng.uniform(-0.6, 0.6)
        b.box((x, y, 0.006), (0.22, 0.11, 0.01), "Ticket", rot_z=a)
        b.box((x + math.cos(a) * 0.085, y + math.sin(a) * 0.085, 0.011), (0.05, 0.11, 0.008), "TicketRed", rot_z=a)
    return b.build("decal_tickets_%d" % v)


def tracks(v):
    """Chicken footprints: three-toed impressions in a line."""
    b = Builder()
    for k in range(3):
        x = 0.14 + k * 0.19
        y = 0.2 + k * 0.2 + (k % 2) * 0.08
        for a in (-0.6, 0.0, 0.6):
            stroke(b, [(x, y), (x + math.sin(a) * 0.09, y + math.cos(a) * 0.11)], 0.035, "Track", z=0.002, h=0.004)
        stroke(b, [(x, y), (x, y - 0.06)], 0.035, "Track", z=0.002, h=0.004)
    return b.build("decal_tracks_%d" % v)


def litter_cup():
    b = Builder()
    for i in range(4):                                                   # striped paper cup on its side
        b.box((0.2 + i * 0.07, 0.4, 0.07), (0.07, 0.16, 0.14), "BoxRed" if i % 2 == 0 else "BoxWhite", bevel=0.015)
    b.blob((0.48, 0.4, 0.07), (0.03, 0.08, 0.07), "Socket")             # its open mouth
    return b.build("decal_litter_cup")


def litter_wrapper():
    rng = random.Random(1100)
    b = Builder()
    for k in range(6):
        b.blob((0.32 + rng.uniform(-0.1, 0.1), 0.4 + rng.uniform(-0.08, 0.08), 0.04),
               (0.08, 0.07, 0.045), "Wrapper" if k % 2 else "WrapperDark")
    return b.build("decal_litter_wrapper")


def drumsticks():
    b = Builder()
    for (x, y, a) in ((0.14, 0.32, 0.5), (0.3, 0.18, -0.2)):
        bone(b, (x, y), (x + math.cos(a) * 0.28, y + math.sin(a) * 0.28), 0.028)
        b.blob((x + math.cos(a) * 0.28, y + math.sin(a) * 0.28, 0.05), (0.07, 0.06, 0.05), "BoneDark")
    return b.build("decal_drumsticks")


def park_tufts(v):
    rng = random.Random(1120 + v)
    b = Builder()
    for k in range(3 + v % 2):
        x, y = inside(rng, mx=0.14, near=0.18, far=0.34)
        for c in range(4):
            b.blob((x + rng.uniform(-0.05, 0.05), y + rng.uniform(-0.05, 0.05), 0.04),
                   (0.05, 0.05, 0.07), "GrassTuft")
    return b.build("decal_park_tufts_%d" % v)


def balloon(v):
    b = Builder()
    m = ["BalloonRed", "BalloonYellow", "BalloonBlue", "BalloonPink"][v]
    b.blob((TILE_W / 2, TILE_D * 0.45, 0.05), (0.13, 0.15, 0.07), m, subdiv=2)        # a half-deflated balloon
    b.blob((TILE_W / 2 - 0.04, TILE_D * 0.47, 0.11), (0.035, 0.03, 0.015), "BalloonShine")
    b.cone((TILE_W / 2, TILE_D * 0.3, 0.0), 0.025, 0.03, m)              # knot
    stroke(b, [(TILE_W / 2, TILE_D * 0.28), (TILE_W / 2 + 0.06, 0.12), (TILE_W / 2 - 0.02, 0.04)], 0.016, "String",
           z=0.005, h=0.006)
    return b.build("decal_balloon_%d" % v)


# cell (col, row) of the atlas -> (glb name, footprint cells)
DECALS_DUNGEON = {
    (0, 0): ("decal_moss_tuft_0", (1, 1)), (1, 0): ("decal_moss_tuft_1", (1, 1)),
    (2, 0): ("decal_moss_tuft_2", (1, 1)), (3, 0): ("decal_moss_tuft_3", (1, 1)),
    (4, 0): ("decal_moss_patch", (2, 2)),
    (6, 0): ("decal_wall_moss_0", (1, 1)), (7, 0): ("decal_wall_moss_1", (1, 1)),
    (0, 1): ("decal_blood_splat_0", (1, 1)), (1, 1): ("decal_blood_splat_1", (1, 1)),
    (2, 1): ("decal_blood_splat_2", (1, 1)), (3, 1): ("decal_blood_smear", (1, 1)),
    (6, 1): ("decal_blood_pool", (2, 1)),
    (0, 2): ("decal_crack_0", (1, 1)), (1, 2): ("decal_crack_1", (1, 1)),
    (2, 2): ("decal_crack_2", (1, 1)), (3, 2): ("decal_crack_3", (1, 1)),
    (4, 2): ("decal_puddle_dungeon", (2, 1)),
    (7, 2): ("decal_skull", (1, 1)),
    (0, 3): ("decal_loose_bones_0", (1, 1)), (1, 3): ("decal_loose_bones_1", (1, 1)),
    (2, 3): ("decal_chain", (2, 1)),
    (4, 3): ("decal_rubble_0", (1, 1)), (5, 3): ("decal_rubble_1", (1, 1)),
    (6, 3): ("decal_rubble_2", (1, 1)), (7, 3): ("decal_rubble_3", (1, 1)),
    (0, 4): ("decal_bone_pile", (3, 2)),
    (3, 4): ("decal_bone_pile", (3, 2)),          # the left-corner pile: the bake mirrors it
}
DECALS_PARK = {
    (0, 0): ("decal_flowers_0", (1, 1)), (1, 0): ("decal_flowers_1", (1, 1)),
    (2, 0): ("decal_flowers_2", (1, 1)), (3, 0): ("decal_flowers_3", (1, 1)),
    (4, 0): ("decal_popcorn_0", (1, 1)), (5, 0): ("decal_popcorn_1", (1, 1)),
    (6, 0): ("decal_confetti_0", (1, 1)), (7, 0): ("decal_confetti_1", (1, 1)),
    (0, 1): ("decal_feathers_white_0", (1, 1)), (1, 1): ("decal_feathers_white_1", (1, 1)),
    (2, 1): ("decal_feathers_russet_0", (1, 1)), (3, 1): ("decal_feathers_russet_1", (1, 1)),
    (4, 1): ("decal_tickets_0", (1, 1)), (5, 1): ("decal_tickets_1", (1, 1)),
    (6, 1): ("decal_tracks_0", (1, 1)), (7, 1): ("decal_tracks_1", (1, 1)),
    (0, 2): ("decal_pathcrack_0", (1, 1)), (1, 2): ("decal_pathcrack_1", (1, 1)),
    (2, 2): ("decal_puddle_park", (2, 1)),
    (4, 2): ("decal_litter_cup", (1, 1)), (5, 2): ("decal_litter_wrapper", (1, 1)),
    (6, 2): ("decal_drumsticks", (1, 1)),
    (0, 3): ("decal_park_tufts_0", (1, 1)), (1, 3): ("decal_park_tufts_1", (1, 1)),
    (2, 3): ("decal_park_tufts_2", (1, 1)), (3, 3): ("decal_park_tufts_3", (1, 1)),
    (4, 3): ("decal_balloon_0", (1, 1)), (5, 3): ("decal_balloon_1", (1, 1)),
    (6, 3): ("decal_balloon_2", (1, 1)), (7, 3): ("decal_balloon_3", (1, 1)),
}


def build_decals():
    for v in range(4):
        export(moss_tuft(v), "decal_moss_tuft_%d" % v)
        export(crack(v), "decal_crack_%d" % v)
        export(rubble(v), "decal_rubble_%d" % v)
        export(flowers(v), "decal_flowers_%d" % v)
        export(park_tufts(v), "decal_park_tufts_%d" % v)
        export(balloon(v), "decal_balloon_%d" % v)
    export(moss_patch(), "decal_moss_patch")
    for v in range(2):
        export(wall_moss(v), "decal_wall_moss_%d" % v)
        export(loose_bones(v), "decal_loose_bones_%d" % v)
        export(popcorn(v), "decal_popcorn_%d" % v)
        export(confetti(v), "decal_confetti_%d" % v)
        export(feathers(v, "white"), "decal_feathers_white_%d" % v)
        export(feathers(v, "russet"), "decal_feathers_russet_%d" % v)
        export(tickets(v), "decal_tickets_%d" % v)
        export(tracks(v), "decal_tracks_%d" % v)
        export(crack(v, "PathCrack"), "decal_pathcrack_%d" % v)
    for v in range(3):
        export(blood_splat(v), "decal_blood_splat_%d" % v)
    export(blood_smear(), "decal_blood_smear")
    export(blood_pool(), "decal_blood_pool")
    export(puddle("decal_puddle_dungeon"), "decal_puddle_dungeon")
    export(puddle("decal_puddle_park"), "decal_puddle_park")
    b = Builder()
    skull(b, TILE_W / 2, TILE_D * 0.5, 2.1)
    export(b.build("decal_skull"), "decal_skull")
    export(chain(), "decal_chain")
    export(bone_pile(), "decal_bone_pile")
    export(litter_cup(), "decal_litter_cup")
    export(litter_wrapper(), "decal_litter_wrapper")
    export(drumsticks(), "decal_drumsticks")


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
    export(pillar(False), "pillar")
    export(pillar(True), "pillar_broken")
    for side in ("top", "bottom", "left", "right"):
        export(curb(side), "curb_" + side)
    build_decals()


main()
