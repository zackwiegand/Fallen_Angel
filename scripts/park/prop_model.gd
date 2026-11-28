@tool
class_name PropModel
extends StaticBody2D
## A static 3D prop (a GLB from blender/park/props.py or booths.py) shown as one outlined pixel sprite at the
## game's pixel scale, with collision from its ground footprint, so the level bakes it out of the navigation.
## Contract (see those scripts): origin = centre of the ground footprint, front faces the camera.
## The canvas is sized from the model's bounds. Light sources come from the model's Empties: `light*` = a
## point light (+ a small glow halo), `spot*` = a stage spot whose beam (the Empty's -Z axis) pools on the floor.
## Any other Empty can be looked up with point() (e.g. the stage's `stand`, where Buck's feet go).

@export var model: PackedScene:
	set(v):
		model = v
		if is_inside_tree():
			_build()
## Quarter turns (0 = front faces the camera).
@export_range(0, 3) var turns := 0:
	set(v):
		turns = v
		if is_inside_tree():
			_build()
## Collision footprint as a fraction of the model's ground bounds (awnings overhang; 0 = no collision).
@export_range(0.0, 1.0) var footprint := 0.85:
	set(v):
		footprint = v
		if is_inside_tree():
			_build()
## Soft stepped shade on the ground around the footprint, so the prop sits on the floor instead of floating
## (docs/art/texture_principles.md rule 7). Flat models (puddles, stains) never get one.
@export var contact_shadow := true:
	set(v):
		contact_shadow = v
		queue_redraw()
@export var glow_color := Color(1.0, 0.75, 0.35, 0.22)
@export var glow_radius_px := 22.0
@export_group("Lights")
## Make real 2D lights at the model's light* / spot* Empties.
@export var emit_light := true:
	set(v):
		emit_light = v
		if is_inside_tree():
			_build()
@export var light_color := Color(1.0, 0.72, 0.42)
@export var light_radius_px := 80.0
@export var light_energy := 1.0
## 0 = steady (lamps), ~0.35 = fire (torches, braziers).
@export_range(0.0, 1.0) var flicker := 0.0
@export var spot_color := Color(1.0, 0.93, 0.8)
@export var spot_pool_px := 34.0

var view: ModelView
var _shape: CollisionShape2D
var _glows: Node2D
var _points := {}                 # Empty name -> 3D position (m, model space after the turn)
var _xforms := {}                 # Empty name -> Transform3D (model space after the turn)
var _lights: Array[Node] = []
var _shadow := Rect2()            # ground footprint on screen (px), empty = none
const SHADOW_MIN_HEIGHT := 0.08   # m: lower models are flat (decals) and cast no contact shadow
const SHADOW_MIN_PX := Vector2i(14, 6)


func _ready() -> void:
	_build()


func _build() -> void:
	if view == null:
		view = ModelView.new()
		view.name = "View"
		add_child(view, false, Node.INTERNAL_MODE_FRONT)
		_shape = CollisionShape2D.new()
		_shape.shape = RectangleShape2D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
		_glows = Node2D.new()
		_glows.name = "Glows"
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glows.material = add
		_glows.draw.connect(_draw_glows)
		add_child(_glows, false, Node.INTERNAL_MODE_BACK)
	view.clear()
	_points.clear()
	_xforms.clear()
	for l in _lights:
		l.queue_free()
	_lights.clear()
	_shadow = Rect2()
	queue_redraw()
	if model == null:
		_shape.disabled = true
		return
	var basis := Basis(Vector3.UP, turns * PI * 0.5)
	var m := view.add_model(model, Transform3D(basis, Vector3.ZERO))
	var box := _bounds(m)
	for n: Node in m.find_children("*", "Node3D", true, false):
		if n.get_class() == "Node3D":                   # Empties import as plain Node3D
			_xforms[String(n.name)] = _rel_xform(n as Node3D, m)
			_points[String(n.name)] = _xforms[String(n.name)].origin
	# canvas: everything from the front edge of the footprint up to the top of the back edge
	var e: float = ModelView.PlayerScript.ELEVATION
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	var half_x := maxf(absf(box.position.x), absf(box.end.x))
	var top_px := (box.end.y * cos(e) - box.position.z * sin(e)) / mpp + 4.0
	var bottom_px := (box.end.z * sin(e) - minf(box.position.y, 0.0) * cos(e)) / mpp + 4.0
	view.canvas = Vector2i(int(ceil(half_x * 2.0 / mpp)) + 10, int(ceil(top_px + bottom_px)) + 6)
	view.cam_target_y = ((top_px - bottom_px) * 0.5) * mpp / cos(e)
	# collision: the ground footprint, shrunk by `footprint`
	var r := _shape.shape as RectangleShape2D
	r.size = Vector2(box.size.x, box.size.z * sin(e)) / mpp * footprint
	_shape.position = Vector2(box.get_center().x, box.get_center().z * sin(e)) / mpp
	_shape.disabled = footprint <= 0.0
	if box.size.y >= SHADOW_MIN_HEIGHT:
		_shadow = Rect2(Vector2(box.position.x, box.position.z * sin(e)) / mpp, Vector2(box.size.x, box.size.z * sin(e)) / mpp)
	queue_redraw()
	_glows.queue_redraw()
	if emit_light:
		_make_lights()


## Point lights at light* (a little toward the floor under them, so the ground pool sits right) and floor
## pools where each spot*'s beam lands (on the deck if the model has a `stand`, else the ground).
func _make_lights() -> void:
	var floor_y: float = (_points["stand"] as Vector3).y if _points.has("stand") else 0.0
	for k: String in _xforms:
		var t: Transform3D = _xforms[k]
		var l: PointLight2D = null
		if k.begins_with("light"):
			var col := light_color
			if k.contains("cool"):
				col = Color(0.6, 0.75, 1.0)
			l = LightKit.point(col, light_radius_px, light_energy, flicker)
			var ground := Vector3(t.origin.x, 0.0, t.origin.z)
			l.position = ModelView.project(ground.lerp(t.origin, 0.35)).round()
		elif k.begins_with("spot"):
			var dir := -t.basis.z.normalized()
			if dir.y > -0.05:
				continue
			var hit := t.origin + dir * ((floor_y - t.origin.y) / dir.y)
			l = LightKit.pool(spot_color, spot_pool_px, 1.3)
			l.position = ModelView.project(hit).round()
		if l:
			l.name = "Light_" + k
			add_child(l, false, Node.INTERNAL_MODE_BACK)
			_lights.append(l)


## A named Empty of the model (e.g. &"stand"), relative to this node, in screen px (height included).
func point(empty_name: String) -> Vector2:
	return ModelView.project(_points.get(empty_name, Vector3.ZERO))


func has_point(empty_name: String) -> bool:
	return _points.has(empty_name)


## Contact shadow: two stepped layers (pixel look), the outer one with clipped corners. Drawn by this node,
## so it lies under the model's sprite (an internal child drawn after it).
func _draw() -> void:
	if not contact_shadow or _shadow.size == Vector2.ZERO:
		return
	var inner := Rect2(_shadow.position.round(), _shadow.size.round()).grow(1.0)
	var grow := (Vector2(SHADOW_MIN_PX) - inner.size).max(Vector2.ZERO) * 0.5     # thin posts: still a shadow
	inner = inner.grow_individual(grow.x, grow.y, grow.x, grow.y)
	var outer := inner.grow_individual(3.0, 1.0, 3.0, 2.0)
	var c := 2.0
	draw_colored_polygon(PackedVector2Array([outer.position + Vector2(c, 0), Vector2(outer.end.x - c, outer.position.y),
			Vector2(outer.end.x, outer.position.y + c), outer.end - Vector2(0, c), outer.end - Vector2(c, 0),
			Vector2(outer.position.x + c, outer.end.y), Vector2(outer.position.x, outer.end.y - c),
			outer.position + Vector2(0, c)]), Color(0.02, 0.01, 0.05, 0.25))
	draw_rect(inner, Color(0.02, 0.01, 0.05, 0.3))


func _draw_glows() -> void:
	for k: String in _points:
		if k.begins_with("light"):
			var c := point(k)
			for i in 4:                                  # stepped rings: no smooth gradient (pixel look)
				var rr := glow_radius_px * (1.0 - i * 0.22)
				_glows.draw_circle(c.round(), round(rr), Color(glow_color, glow_color.a * (0.35 + i * 0.22)))


static func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return root.transform * t


static func _rel(n: Node3D, root: Node3D) -> Vector3:
	var t := n.transform
	var p := n.get_parent()
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return (root.transform * t).origin


## Bounds of every mesh under `root`, in the root's parent space (the view's stage = model space).
static func _bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := mi.transform
		var p := mi.get_parent()
		while p != root.get_parent() and p is Node3D:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b := t * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
