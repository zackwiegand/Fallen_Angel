@tool
class_name SkyTower
extends StaticBody2D
## A sky-ride cable tower (assets/park/sky_bucket/tower.glb, SKY BUCKET CONTRACT in blender/park/sky_bucket.py).
## Put towers under a SkyLine in ride order and drag them anywhere: the line turns each tower to face along
## the cable and strings the cables. Its legs block the player (and are cut out of the navigation).

const MODEL := preload("res://assets/park/sky_bucket/tower.glb")

## Set by the SkyLine: yaw (radians) so the tower's crossbar is across the line.
var yaw := 0.0:
	set(v):
		if is_equal_approx(v, yaw) and _model:
			return
		yaw = v
		if _model:
			_model.rotation.y = yaw
			view.refresh()

var view: ModelView
var _model: Node3D
static var _cable := {}            # "cable" / "cable_return" -> local position (m)


static func cable_local(which: String) -> Vector3:
	if _cable.is_empty():
		var root: Node3D = MODEL.instantiate()
		for n: Node in root.find_children("cable*", "Node3D", true, false):
			var t := (n as Node3D).transform
			var p := n.get_parent()
			while p != root and p is Node3D:
				t = (p as Node3D).transform * t
				p = p.get_parent()
			_cable[String(n.name)] = t.origin
		root.free()
	return _cable.get(which, Vector3(0, 6.2, 0))


func _ready() -> void:
	if view != null:
		return
	view = ModelView.new()
	view.name = "View"
	view.canvas = Vector2i(112, 224)
	view.cam_target_y = 3.3
	add_child(view, false, Node.INTERNAL_MODE_FRONT)
	_model = view.add_model(MODEL, Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO))
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(30, 14)
	shape.shape = r
	shape.position = Vector2(0, -2)
	add_child(shape, false, Node.INTERNAL_MODE_FRONT)


## Ground position of this tower in metres (x right, z toward the camera), from its 2D position.
func ground_m() -> Vector3:
	var e: float = ModelView.PlayerScript.ELEVATION
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	return Vector3(position.x * mpp, 0, position.y * mpp / sin(e))
