"""Buck'n Cluck Land roller coaster: modular track pieces + cars, assembled by hand in Godot.

Run headless:
    blender -b -P blender/park/coaster.py
    godot --headless --path . --import
Writes assets/park/coaster/<piece>.glb (static, no rig) (+ blender/park/coaster.blend with every piece laid out).

COASTER CONTRACT
- Grid: square ground cell CELL = 1.9492 m (= 2 floor tiles deep: 32 game px down the screen, ~52 px across).
  Square in metres, so a piece rotated by 90 deg still fills one cell. Editor grid for placing: 52 x 32 px.
- Piece origin = centre of its cell on the ground (z = 0). Every piece is entered from its +Y edge travelling
  -Y (Blender; = towards the camera when unrotated in Godot, glTF +Z), at height H0 above its own ground.
- Sockets: Empties `in` and `out` at the track centre line, rail-top height. Each Empty's local -Y (Blender) /
  +Z (Godot) points along the travel direction, so the next piece = rotate until its `in` heading matches the
  previous `out` heading, then move its `in` onto that `out`.
- Heights: H0 = 0.55 m rail top for a level-0 piece. LEVEL = 0.9 m per level. slope_up exits at H0 + LEVEL,
  slope_down enters at H0 + LEVEL and exits at H0 (its origin is still on the ground of its cell). A piece at level
  k is the same GLB raised by k * LEVEL, with k `support` pieces (one LEVEL-tall post, origin at its foot) stacked
  under each of its `post0`, `post1`... Empties (feet of the piece's own posts, at z = 0). Every track piece has
  its own posts down to its z = 0.
- Track: gauge GAUGE = 0.7 m between rail centres, rail radius 0.06 (chunky: ~2 px), ties every ~0.5 m, a spine
  tube under the ties. Materials: CoasterRed (rails), CoasterWhite (ties, trims), CoasterYellow (posts, supports),
  CoasterWood (platform deck), plus the chicken car's HenFeather / ChickenComb / ChickenBeak / Ebony.
- Pieces: straight, curve_left, curve_right (quarter turns; left = +X for a rider going -Y), slope_up, slope_down,
  station (straight + platforms both sides + striped canopy), support (one LEVEL of posts).
- Cars: car_chicken (front car with a big chicken head), car (trailing). Origin = car centre on the track centre
  line at rail-top height, facing -Y. Length CAR_LEN = 1.05 m along the track (~1.6 cars per cell), so the ride
  spaces car origins CAR_GAP = 1.15 m apart along the path.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

SRC = "/Users/patriciabrewer/dev/sprite-poc"
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(REPO, "assets", "park", "coaster")
for _f in ("pipeline.py", "rocker.py"):                # mesh helpers only (add, loft, limb, toon_material ...)
    exec(open(f"{SRC}/{_f}").read())

CELL = 2 * 0.6 / math.sin(math.radians(38))           # 1.9492 m: 2 floor tiles deep
H0 = 0.55
LEVEL = 0.9
GAUGE = 0.7
RAIL_R = 0.06
TIE_STEP = 0.5
CAR_LEN = 1.05
CAR_GAP = 1.15


def materials():
    toon_material("CoasterRed", (0.16, 0.0, 0.005), (0.7, 0.02, 0.025), (1.0, 0.14, 0.1))
    toon_material("CoasterWhite", (0.3, 0.28, 0.25), (0.78, 0.75, 0.7), (1.0, 0.98, 0.93))
    toon_material("CoasterYellow", (0.25, 0.12, 0.0), (0.8, 0.5, 0.03), (1.0, 0.85, 0.2))
    toon_material("CoasterWood", (0.06, 0.03, 0.012), (0.22, 0.12, 0.05), (0.45, 0.28, 0.13))
    toon_material("HenFeather", (0.25, 0.22, 0.17), (0.62, 0.58, 0.48), (0.95, 0.92, 0.82))
    toon_material("ChickenComb", (0.12, 0.0, 0.0), (0.55, 0.01, 0.01), (0.95, 0.08, 0.05))
    toon_material("ChickenBeak", (0.2, 0.07, 0.0), (0.7, 0.33, 0.02), (1.0, 0.66, 0.1))
    toon_material("Ebony", (0.004, 0.004, 0.005), (0.02, 0.02, 0.022), (0.08, 0.08, 0.09))
    toon_material("ChickenEye", None, None, None, emit=(1.0, 0.06, 0.02))


# ---------------------------------------------------------------- track paths: f(t) -> point, t in 0..1
def smooth(t):
    return t * t * (3 - 2 * t)


def path_straight(t):
    return Vector((0, CELL / 2 - CELL * t, H0))


def path_curve(side):
    """Quarter turn: enter at (0, +C/2) going -Y, leave at (side * C/2, 0) going side * X."""
    c = Vector((side * CELL / 2, CELL / 2, 0))
    def f(t):
        a = t * math.pi / 2
        return c + Vector((-side * math.cos(a) * CELL / 2, -math.sin(a) * CELL / 2, H0))
    return f


def path_slope(up):
    def f(t):
        h = smooth(t) if up else 1 - smooth(t)
        return Vector((0, CELL / 2 - CELL * t, H0 + LEVEL * h))
    return f


def samples(f, n):
    pts = [f(i / n) for i in range(n + 1)]
    tans = []
    for i in range(n + 1):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, n)]
        tans.append((b - a).normalized())
    return pts, tans


def frame(t):
    """Side (right of travel) and up vectors for a travel tangent."""
    side = t.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(t).normalized()
    return side, up


def tube_along(name, pts, r, mat, n=6):
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side, up = frame(d)
        rings.append([tuple(p + r * (math.cos(2 * math.pi * k / n) * side + math.sin(2 * math.pi * k / n) * up))
                      for k in range(n)])
    return loft(name, rings, mat)


def box_between(name, a, b, w, h, mat, up=Vector((0, 0, 1))):
    """Box from a to b (centre line), width w (across), height h (along up)."""
    a, b = Vector(a), Vector(b)
    d = (b - a)
    L = d.length
    d.normalize()
    side = d.cross(up).normalized()
    u = side.cross(d).normalized()
    m = Matrix((side, d, u)).transposed().to_4x4()
    m.translation = (a + b) / 2
    o = add("cube", (0, 0, 0), (1, 1, 1), mat=mat)
    o.scale = (w / 2, L / 2, h / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.matrix_world = m
    o.name = name
    return o


def post(name, top, mat="CoasterYellow", r=0.075):
    top = Vector(top)
    return limb(name, top, Vector((top.x, top.y, 0.0)), r, r * 1.1, mat, n=6, ridge=0)


def track(f, n=16, posts=(0.5,)):
    """Rails, spine, ties and posts along path f (rail-top height = path height)."""
    pts, tans = samples(f, n)
    objs = []
    for s in (-1, 1):
        rail = [p + frame(t)[0] * (s * GAUGE / 2) + Vector((0, 0, -RAIL_R)) for p, t in zip(pts, tans)]
        objs.append(tube_along(f"Rail{s}", rail, RAIL_R, "CoasterRed"))
    spine = [p + Vector((0, 0, -0.26)) for p in pts]
    objs.append(tube_along("Spine", spine, 0.09, "CoasterRed"))
    length = sum((b - a).length for a, b in zip(pts, pts[1:]))
    k = max(2, round(length / TIE_STEP))
    fine_pts, fine_tans = samples(f, 200)
    for i in range(k):
        j = round((i + 0.5) / k * 200)
        p, t = fine_pts[j], fine_tans[j]
        side = frame(t)[0]
        objs.append(box_between(f"Tie{i}", p - side * (GAUGE / 2 + 0.1) + Vector((0, 0, -0.15)),
                                p + side * (GAUGE / 2 + 0.1) + Vector((0, 0, -0.15)), 0.12, 0.08, "CoasterWhite"))
        objs.append(box_between(f"Strut{i}", p + Vector((0, 0, -0.17)), p + Vector((0, 0, -0.27)), 0.08, 0.06,
                                "CoasterWhite", up=t))
    for i, u in enumerate(posts):
        p = f(u)
        objs.append(post(f"Post{i}", p + Vector((0, 0, -0.3))))
        objs.append(add("cylinder", (p.x, p.y, 0.03), (0.16, 0.16, 0.03), mat="CoasterYellow", vertices=8))
    return objs


def sockets(f):
    for name, t in (("in", 0.0), ("out", 1.0)):
        p = f(t)
        d = f(t + 1e-4) - f(t - 1e-4)                        # exact tangent (paths extend past 0..1)
        d.z = 0
        d.normalize()
        e = bpy.data.objects.new(name, None)
        e.empty_display_size = 0.2
        bpy.context.collection.objects.link(e)
        e.location = p
        e.rotation_euler = (0, 0, math.atan2(d.x, -d.y))    # local -Y along the travel direction
        yield e


# ---------------------------------------------------------------- pieces
def post_empties(f, posts):
    """`post0`, `post1`... at each post's foot (z = 0): stack `support` pieces here under a raised piece."""
    for i, u in enumerate(posts):
        p = f(u)
        e = bpy.data.objects.new(f"post{i}", None)
        e.empty_display_size = 0.15
        bpy.context.collection.objects.link(e)
        e.location = (p.x, p.y, 0)
        yield e


def build_track_piece(name, f, posts=(0.5,)):
    objs = track(f, posts=posts)
    return objs, list(sockets(f)) + list(post_empties(f, posts))


def build_station():
    objs, socks = build_track_piece("station", path_straight, posts=(0.2, 0.8))
    for s in (-1, 1):                         # platforms both sides + railings + canopy posts
        x = s * (GAUGE / 2 + 0.45)
        objs.append(add("cube", (x, 0, 0.22), (0.32, CELL / 2, 0.22), mat="CoasterWood"))
        objs.append(add("cube", (x + s * 0.3, 0, 0.62), (0.03, CELL / 2, 0.03), mat="CoasterWhite"))
        for y in (-CELL / 2 + 0.15, CELL / 2 - 0.15):
            objs.append(limb(f"CanopyPost{s}{y}", (x + s * 0.28, y, 0.44), (x + s * 0.28, y, 1.95), 0.05, 0.05,
                             "CoasterWhite", n=6, ridge=0))
    # striped canopy roof: alternating red / white panels across the track
    n = 6
    span = GAUGE + 1.6
    for i in range(n):
        x0 = -span / 2 + span * i / n
        objs.append(add("cube", (x0 + span / n / 2, 0, 2.0 + 0.12 * math.sin(math.pi * (i + 0.5) / n)),
                        (span / n / 2, CELL / 2 + 0.05, 0.035), mat="CoasterRed" if i % 2 == 0 else "CoasterWhite"))
    for y in (-1, 1):                          # scalloped valance edge
        for i in range(n):
            x0 = -span / 2 + span * (i + 0.5) / n
            objs.append(add("cone", (x0, y * (CELL / 2 + 0.05), 1.9), (span / n / 2, 0.02, 0.1), (180, 0, 0),
                            "CoasterRed" if i % 2 == 0 else "CoasterWhite", vertices=4))
    return objs, socks


def build_support():
    """One LEVEL of support posts (+ a cross brace), origin at its bottom centre; stack under raised pieces."""
    objs = [limb("SupPost", (0, 0, 0), (0, 0, LEVEL), 0.075, 0.075, "CoasterYellow", n=6, ridge=0)]
    objs.append(box_between("Brace", (-0.25, 0, LEVEL * 0.15), (0.25, 0, LEVEL * 0.85), 0.05, 0.05, "CoasterYellow",
                            up=Vector((0, 1, 0))))
    objs.append(box_between("Brace2", (0.25, 0, LEVEL * 0.15), (-0.25, 0, LEVEL * 0.85), 0.05, 0.05, "CoasterYellow",
                            up=Vector((0, 1, 0))))
    objs.append(add("cylinder", (0, 0, 0.03), (0.16, 0.16, 0.03), mat="CoasterYellow", vertices=8))
    return objs, []


def car_body(objs, front):
    L, W = CAR_LEN, 0.86
    z = 0.12                                   # floor above rail top (wheels below)
    objs.append(add("cube", (0, 0, z + 0.2), (W / 2, L / 2, 0.2), mat="CoasterRed"))
    objs.append(add("cube", (0, 0.06, z + 0.36), (W / 2 - 0.08, L / 2 - 0.2, 0.08), mat="Ebony"))         # seat well
    objs.append(add("cube", (0, 0.3, z + 0.55), (W / 2 - 0.1, 0.08, 0.2), mat="CoasterWhite"))             # backrest
    objs.append(add("cube", (0, -0.36, z + 0.45), (W / 2 - 0.05, 0.05, 0.08), mat="CoasterYellow"))       # lap bar
    for s in (-1, 1):
        objs.append(add("cube", (s * W / 2, 0, z + 0.32), (0.03, L / 2, 0.05), mat="CoasterYellow"))       # trim
        for y in (-L / 2 + 0.2, L / 2 - 0.2):
            objs.append(add("cylinder", (s * GAUGE / 2, y, -0.02), (0.09, 0.09, 0.05), (0, 90, 0), "Ebony",
                            vertices=8))
    if front:                                  # big chicken head on the nose
        objs.append(add("uv_sphere", (0, -L / 2 - 0.05, z + 0.62), (0.3, 0.3, 0.32), mat="HenFeather",
                        segments=8, ring_count=6))
        objs.append(add("cone", (0, -L / 2 - 0.42, z + 0.6), (0.13, 0.11, 0.2), (95, 0, 0), "ChickenBeak", vertices=4))
        for i, (y, h) in enumerate(((-0.25, 0.16), (-0.08, 0.22), (0.08, 0.18))):
            objs.append(add("cone", (0, -L / 2 - 0.05 + y, z + 0.94 + h * 0.4), (0.07, 0.08, h * 0.6), (-10 - 8 * i, 0, 0),
                            "ChickenComb", vertices=4))
        objs.append(add("uv_sphere", (0, -L / 2 - 0.32, z + 0.4), (0.07, 0.07, 0.11), mat="ChickenComb",
                        segments=5, ring_count=4))
        for s in (-1, 1):
            objs.append(add("cube", (s * 0.2, -L / 2 - 0.28, z + 0.7), (0.04, 0.04, 0.05), (0, 0, 20 * s), "ChickenEye"))
            objs.append(add("cube", (s * 0.18, -L / 2 - 0.3, z + 0.8), (0.1, 0.05, 0.03), (0, -25 * s, 0), "Ebony"))
    else:
        objs.append(add("cube", (0, -L / 2 + 0.02, z + 0.3), (W / 2, 0.04, 0.16), mat="CoasterWhite"))


def build_car(front):
    objs = []
    car_body(objs, front)
    return objs, []


PIECES = {
    "straight": lambda: build_track_piece("straight", path_straight),
    "curve_left": lambda: build_track_piece("curve_left", path_curve(1)),
    "curve_right": lambda: build_track_piece("curve_right", path_curve(-1)),
    "slope_up": lambda: build_track_piece("slope_up", path_slope(True), posts=(0.25, 0.75)),
    "slope_down": lambda: build_track_piece("slope_down", path_slope(False), posts=(0.25, 0.75)),
    "station": build_station,
    "support": build_support,
    "car_chicken": lambda: build_car(True),
    "car": lambda: build_car(False),
}


def export_piece(name, objs, socks):
    for o in objs:
        o.select_set(False)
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


if not globals().get("COASTER_LIBRARY_ONLY"):
    reset_scene()
    materials()
    layout = []
    for i, (name, fn) in enumerate(PIECES.items()):
        objs, socks = fn()
        m = export_piece(name, objs, socks)
        off = Vector(((i % 5) * CELL * 1.4, -(i // 5) * CELL * 1.6, 0))       # spread out in the .blend
        for o in [m] + socks:
            o.location += off
            o.name = f"{name}.{o.name}" if o in socks else o.name
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(REPO, "blender", "park", "coaster.blend"))
