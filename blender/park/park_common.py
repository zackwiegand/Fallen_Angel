"""Shared helpers for Buck'n Cluck Land's static park models (booths.py, props.py): exec'd by them.

Mesh helpers (add, loft, limb, toon_material, reset_scene) come from the sprite-poc scripts (exec'd, untouched);
box_between / export come from coaster.py (library mode).

STATIC PARK MODEL CONTRACT (booths + props; the Godot side relies on it)
- Static mesh, no rig, one merged mesh per GLB (+ named Empties where noted).
- Origin = centre of the ground footprint at z = 0. Front faces the camera = Blender -Y (glTF +Z).
- Collision on the Godot side = the mesh's ground footprint (AABB in x / z), so overhangs are kept small.
- Toon materials by name (Toon.PALETTE / Toon.EMISSIVE in scripts/toon.gd).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

COASTER_LIBRARY_ONLY = True
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "coaster.py")).read())


def park_materials():
    materials()                                   # coaster set: CoasterRed / White / Yellow / Wood, chicken, Ebony
    toon_material("BoothWood", (0.08, 0.035, 0.012), (0.3, 0.15, 0.06), (0.58, 0.34, 0.15))
    toon_material("BoothDark", (0.012, 0.006, 0.004), (0.05, 0.025, 0.014), (0.14, 0.075, 0.04))
    toon_material("BoothWall", (0.012, 0.003, 0.016), (0.055, 0.014, 0.07), (0.16, 0.05, 0.2))
    toon_material("AwningBlue", (0.0, 0.02, 0.1), (0.02, 0.13, 0.5), (0.12, 0.38, 0.95))
    toon_material("AwningGreen", (0.0, 0.05, 0.01), (0.02, 0.3, 0.06), (0.15, 0.7, 0.2))
    toon_material("AwningPurple", (0.025, 0.0, 0.05), (0.16, 0.02, 0.32), (0.45, 0.12, 0.75))
    toon_material("AwningOrange", (0.2, 0.04, 0.0), (0.75, 0.22, 0.01), (1.0, 0.55, 0.1))
    toon_material("Iron", (0.006, 0.006, 0.01), (0.03, 0.03, 0.045), (0.12, 0.12, 0.16), spec=True)
    toon_material("Gold", (0.2, 0.09, 0.0), (0.6, 0.36, 0.03), (1.0, 0.8, 0.25), spec=True)
    toon_material("PlushPink", (0.25, 0.04, 0.1), (0.75, 0.25, 0.45), (1.0, 0.6, 0.78))
    toon_material("PlushTeal", (0.0, 0.1, 0.1), (0.05, 0.45, 0.42), (0.35, 0.85, 0.78))
    toon_material("PlushLilac", (0.1, 0.06, 0.2), (0.35, 0.25, 0.65), (0.7, 0.6, 0.95))
    toon_material("BowlWater", (0.0, 0.05, 0.12), (0.05, 0.3, 0.6), (0.4, 0.75, 1.0))
    toon_material("BowlGreen", (0.0, 0.08, 0.04), (0.06, 0.45, 0.25), (0.4, 0.9, 0.6))
    toon_material("Goldfish", (0.3, 0.06, 0.0), (0.9, 0.3, 0.0), (1.0, 0.6, 0.15))
    toon_material("Basketball", (0.18, 0.04, 0.0), (0.72, 0.24, 0.02), (1.0, 0.5, 0.15))
    toon_material("Shingle", (0.01, 0.008, 0.014), (0.05, 0.04, 0.06), (0.15, 0.12, 0.17))
    toon_material("BarnRed", (0.08, 0.0, 0.0), (0.38, 0.02, 0.02), (0.7, 0.08, 0.05))
    toon_material("Straw", (0.25, 0.15, 0.01), (0.7, 0.5, 0.1), (1.0, 0.85, 0.35))
    toon_material("Popcorn", (0.4, 0.33, 0.15), (0.85, 0.78, 0.45), (1.0, 0.97, 0.78))
    toon_material("Glass", (0.12, 0.18, 0.22), (0.35, 0.48, 0.55), (0.75, 0.9, 0.95), spec=True)
    toon_material("LampGlow", None, None, None, emit=(1.0, 0.78, 0.38))
    toon_material("BulbGlow", None, None, None, emit=(1.0, 0.9, 0.55))


def cyl(loc, r, h, mat, rot=(0, 0, 0), n=10):
    """Cylinder with its base at loc (z up) unless rotated."""
    x, y, z = loc
    if rot == (0, 0, 0):
        return add("cylinder", (x, y, z + h / 2), (r, r, h / 2), mat=mat, vertices=n)
    return add("cylinder", loc, (r, r, h / 2), rot, mat, vertices=n)


def sphere(loc, r, mat, seg=8, rings=6, sz=None):
    return add("uv_sphere", loc, (r, r, sz or r), mat=mat, segments=seg, ring_count=rings)


def cube(loc, half, mat, rot=(0, 0, 0)):
    return add("cube", loc, half, rot, mat)


def stripes_x(objs, x0, x1, y0, y1, z0, z1, n, mats, thick=0.04):
    """A flat panel from (y0, z0) to (y1, z1) across x0..x1, striped along X (alternating mats)."""
    for i in range(n):
        xa = x0 + (x1 - x0) * i / n
        xb = x0 + (x1 - x0) * (i + 1) / n
        xm = (xa + xb) / 2
        objs.append(box_between(f"Stripe{i}", (xm, y0, z0), (xm, y1, z1), xb - xa, thick, mats[i % len(mats)]))


def scallops(objs, x0, x1, y, z, n, mats, depth=0.18):
    """Scalloped valance: downward triangles along an edge."""
    w = (x1 - x0) / n
    for i in range(n):
        objs.append(add("cone", (x0 + w * (i + 0.5), y, z - depth / 2), (w / 2, 0.02, depth / 2), (180, 0, 0),
                        mats[i % len(mats)], vertices=4))


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.2
    bpy.context.collection.objects.link(e)
    e.location = loc
    return e


def export_model(out_dir, name, objs, socks=()):
    global OUT_DIR
    OUT_DIR = out_dir
    return export_piece(name, objs, list(socks))
