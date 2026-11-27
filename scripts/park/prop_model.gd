@tool
class_name PropModel
extends StaticBody2D
## A static 3D prop (a GLB from blender/park/props.py or booths.py) shown as one outlined pixel sprite at the
## game's pixel scale, with collision from its ground footprint, so the level bakes it out of the navigation.
## Contract (see those scripts): origin = centre of the ground footprint, front faces the camera.
## The canvas is sized from the model's bounds; Empties named `light*` get a warm additive glow; any other
## Empty can be looked up with point() (e.g. the stage's `stand`, where Buck's feet go).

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
@export var glow_color := Color(1.0, 0.75, 0.35, 0.22)
@export var glow_radius_px := 22.0

var view: ModelView
var _shape: CollisionShape2D
var _glows: Node2D
var _points := {}                 # Empty name -> 3D position (m, model space after the turn)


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
	if model == null:
		_shape.disabled = true
		return
	var basis := Basis(Vector3.UP, turns * PI * 0.5)
	var m := view.add_model(model, Transform3D(basis, Vector3.ZERO))
	var box := _bounds(m)
	for n: Node in m.find_children("*", "Node3D", true, false):
		if n.get_class() == "Node3D":                   # Empties import as plain Node3D
			_points[String(n.name)] = _rel(n as Node3D, m)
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
	_glows.queue_redraw()


## A named Empty of the model (e.g. &"stand"), relative to this node, in screen px (height included).
func point(empty_name: String) -> Vector2:
	return ModelView.project(_points.get(empty_name, Vector3.ZERO))


func has_point(empty_name: String) -> bool:
	return _points.has(empty_name)


func _draw_glows() -> void:
	for k: String in _points:
		if k.begins_with("light"):
			var c := point(k)
			for i in 4:                                  # stepped rings: no smooth gradient (pixel look)
				var rr := glow_radius_px * (1.0 - i * 0.22)
				_glows.draw_circle(c.round(), round(rr), Color(glow_color, glow_color.a * (0.35 + i * 0.22)))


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
