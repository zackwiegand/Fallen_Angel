"""Buck'n Cluck Land sky ride: chicken-bucket gondolas on a cable strung between towers.

Run headless:
    blender -b -P blender/park/sky_bucket.py
    godot --headless --path . --import
Writes assets/park/sky_bucket/bucket.glb and tower.glb (static) (+ blender/park/sky_bucket.blend).

SKY BUCKET CONTRACT
- bucket.glb: a striped chicken bucket (flat painted chicken emblem on its front, -Y Blender / +Z Godot) hanging
  from a yellow yoke and a cable grip. Origin = bucket bottom centre. Empty `cable` = the grip point where the
  cable passes (BUCKET_HANG above the origin): put `cable` on the cable line and the bucket hangs below it.
  Buckets ride facing sideways to the cable or along it, the Godot side's choice.
- tower.glb: a tapered four-leg lattice pylon with a crossbar on top (along X) and a sheave wheel at each end.
  Origin = base centre on the ground. Empties `cable` (wheel at +X) and `cable_return` (wheel at -X) at the top of
  the wheels = where the outbound and return cables pass, CABLE_H above the ground, CABLE_SPAN apart.
  A line = towers in a row along their local Y (Blender) / Z (Godot), cables running wheel to wheel.
- Sizes: bucket ~1.0 m wide, 0.95 m tall + 1.35 m yoke; tower CABLE_H 6.2 m (~131 px tall on screen: render it in a
  >= 192 px canvas, or as a one-off static view).
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

COASTER_LIBRARY_ONLY = True
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "coaster.py")).read())

OUT_DIR = os.path.join(REPO, "assets", "park", "sky_bucket")
BUCKET_H, BUCKET_R0, BUCKET_R1 = 0.95, 0.42, 0.52
BUCKET_HANG = BUCKET_H + 1.35          # grip point above the bucket's bottom
CABLE_H = 6.2
CABLE_SPAN = 2.0                        # distance between the outbound and return cables


def quads(name, faces, mat):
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


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.2
    bpy.context.collection.objects.link(e)
    e.location = loc
    return e


def build_bucket():
    objs = []
    n = 8
    stripes = {"CoasterRed": [], "CoasterWhite": []}
    for i in range(n):
        a0, a1 = 2 * math.pi * (i - 0.5) / n, 2 * math.pi * (i + 0.5) / n
        r0, r1 = BUCKET_R0, BUCKET_R1
        f = [(math.sin(a0) * r0, -math.cos(a0) * r0, 0), (math.sin(a1) * r0, -math.cos(a1) * r0, 0),
             (math.sin(a1) * r1, -math.cos(a1) * r1, BUCKET_H), (math.sin(a0) * r1, -math.cos(a0) * r1, BUCKET_H)]
        stripes["CoasterWhite" if i % 2 == 0 else "CoasterRed"].append(f)      # white stripe front centre
    for m, fs in stripes.items():
        objs.append(quads(f"Bucket{m}", fs, m))
    objs.append(add("cylinder", (0, 0, 0.01), (BUCKET_R0, BUCKET_R0, 0.01), mat="CoasterWhite", vertices=16))
    objs.append(add("cylinder", (0, 0, BUCKET_H - 0.12), (BUCKET_R1 * 0.95, BUCKET_R1 * 0.95, 0.01), mat="CoasterRed",
                    vertices=16))
    objs.append(add("torus", (0, 0, BUCKET_H), (1, 1, 1), mat="CoasterWhite", major_radius=BUCKET_R1,
                    minor_radius=0.04, major_segments=16, minor_segments=4))
    # flat painted chicken emblem on the front (nothing sticks out): shapes drawn in (u = arc length around the
    # bucket, z = height) and wrapped onto the tapered surface, each layer a hair further out (no z-fighting):
    # yellow badge, white head, red comb + wattle, orange beak, black eye
    def wrap(name, pts2d, lift, mat):
        pts = []
        for u, z in pts2d:
            r = BUCKET_R0 + (BUCKET_R1 - BUCKET_R0) * z / BUCKET_H + lift
            a = u / r
            pts.append((math.sin(a) * r, -math.cos(a) * r, z))
        return quads(name, [pts], mat)

    def disc(cu, cz, ru, rz, n=14):
        return [(cu + math.cos(2 * math.pi * k / n) * ru, cz + math.sin(2 * math.pi * k / n) * rz) for k in range(n)]
    cz = 0.47
    objs.append(wrap("LogoBadge", disc(0, cz, 0.3, 0.36), 0.006, "Ebony"))
    for k, (u, z, r) in enumerate(((-0.1, cz + 0.2, 0.07), (0.0, cz + 0.24, 0.08), (0.09, cz + 0.2, 0.07))):
        objs.append(wrap(f"LogoComb{k}", disc(u, z, r, r), 0.009, "ChickenComb"))      # behind the head
    objs.append(wrap("LogoHead", disc(-0.03, cz - 0.02, 0.19, 0.22), 0.012, "CoasterWhite"))
    objs.append(wrap("LogoBeak", [(0.12, cz + 0.04), (0.29, cz - 0.04), (0.12, cz - 0.12)], 0.018, "ChickenBeak"))
    objs.append(wrap("LogoWattle", disc(0.1, cz - 0.17, 0.045, 0.07), 0.018, "ChickenComb"))
    objs.append(wrap("LogoEye", disc(0.03, cz + 0.05, 0.045, 0.05, n=8), 0.018, "Ebony"))
    # yoke: two arms from the rim sides meeting above the centre, a bar up to the cable grip
    top = Vector((0, 0, BUCKET_H + 0.85))
    for s in (-1, 1):
        objs.append(limb(f"Arm{s}", (s * (BUCKET_R1 + 0.02), 0, BUCKET_H - 0.05), (s * (BUCKET_R1 + 0.02), 0, BUCKET_H + 0.35),
                         0.045, 0.045, "CoasterYellow", n=6, ridge=0))
        objs.append(limb(f"Arm2{s}", (s * (BUCKET_R1 + 0.02), 0, BUCKET_H + 0.35), tuple(top), 0.045, 0.045,
                         "CoasterYellow", n=6, ridge=0))
    objs.append(limb("Hanger", tuple(top), (0, 0, BUCKET_HANG - 0.08), 0.05, 0.05, "CoasterYellow", n=6, ridge=0))
    objs.append(add("cube", (0, 0, BUCKET_HANG - 0.02), (0.08, 0.16, 0.08), mat="Chrome"))               # cable grip
    return objs, [empty("cable", (0, 0, BUCKET_HANG))]


def build_tower():
    objs = []
    base, topw = 0.7, 0.22                           # half widths of the leg square at the bottom / top
    zt = CABLE_H - 0.55
    corners = [(1, 1), (1, -1), (-1, -1), (-1, 1)]
    for i, (cx, cy) in enumerate(corners):
        objs.append(limb(f"Leg{i}", (cx * base, cy * base, 0), (cx * topw, cy * topw, zt), 0.07, 0.055, "CoasterYellow",
                         n=6, ridge=0))
    # zig-zag braces on every face
    levels = 5
    for k in range(levels):
        z0, z1 = zt * k / levels, zt * (k + 1) / levels
        w0 = base + (topw - base) * k / levels
        w1 = base + (topw - base) * (k + 1) / levels
        for i in range(4):
            (ax, ay), (bx, by) = corners[i], corners[(i + 1) % 4]
            a = Vector((ax * w0, ay * w0, z0))
            b = Vector((bx * w1, by * w1, z1))
            if k % 2:
                a, b = Vector((bx * w0, by * w0, z0)), Vector((ax * w1, ay * w1, z1))
            objs.append(box_between(f"Brace{k}{i}", a, b, 0.05, 0.05, "CoasterRed",
                                    up=Vector((0, 0, 1)) if abs((b - a).normalized().z) < 0.9 else Vector((1, 0, 0))))
    objs.append(add("cube", (0, 0, 0.08), (base + 0.25, base + 0.25, 0.08), mat="CoasterWhite"))      # footing
    # top: crossbar along X, sheave wheels at both ends, a pennant
    objs.append(add("cube", (0, 0, zt + 0.05), (CABLE_SPAN / 2 + 0.25, 0.12, 0.1), mat="CoasterRed"))
    for s in (-1, 1):
        wc = Vector((s * CABLE_SPAN / 2, 0, CABLE_H - 0.25))
        objs.append(add("torus", tuple(wc), (1, 1, 1), (90, 0, 0), "Ebony", major_radius=0.22, minor_radius=0.06,
                        major_segments=12, minor_segments=4))
        objs.append(add("cylinder", tuple(wc), (0.08, 0.08, 0.1), (90, 0, 0), "Chrome", vertices=8))
        objs.append(box_between(f"WheelArm{s}", Vector((s * CABLE_SPAN / 2, 0, zt + 0.1)), wc, 0.08, 0.08, "CoasterRed",
                                up=Vector((0, 1, 0))))
    objs.append(limb("Mast", (0, 0, zt + 0.15), (0, 0, CABLE_H + 0.75), 0.03, 0.03, "CoasterWhite", n=5, ridge=0))
    objs.append(quads("Pennant", [[(0, 0, CABLE_H + 0.72), (0.5, 0, CABLE_H + 0.6), (0, 0, CABLE_H + 0.42)]],
                      "CoasterRed"))
    return objs, [empty("cable", (CABLE_SPAN / 2, 0, CABLE_H)), empty("cable_return", (-CABLE_SPAN / 2, 0, CABLE_H))]


def export_static(name, objs, socks):
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs):
        bpy.ops.object.join()
    m = objs[0]
    m.name = m.data.name = name
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    m.select_set(True)
    for e in socks:
        e.select_set(True)
    bpy.context.view_layer.objects.active = m
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, name + ".glb"), export_format='GLB',
                              use_selection=True, export_apply=True, export_yup=True, export_animations=False,
                              export_image_format='NONE')
    print("wrote", name)
    return m


reset_scene()
materials()
toon_material("Chrome", (0.08, 0.08, 0.09), (0.4, 0.4, 0.42), (0.92, 0.92, 0.95), spec=True)
for i, (name, fn) in enumerate((("bucket", build_bucket), ("tower", build_tower))):
    objs, socks = fn()
    m = export_static(name, objs, socks)
    for o in [m] + socks:
        o.location.x += i * 3.5
        if o in socks:
            o.name = f"{name}.{o.name}"
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "sky_bucket.blend"))
