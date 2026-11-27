@tool
class_name CoasterPiece
extends StaticBody2D
## One roller-coaster piece (assets/park/coaster/<kind>.glb, COASTER CONTRACT in blender/park/coaster.py).
## Put pieces under a CoasterTrack, in ride order: the track snaps each one onto the previous piece's exit,
## so you only pick the kind here (and reorder / duplicate pieces in the Scene tree). Don't move pieces by
## hand: the track places them. A raised piece gets its support posts automatically.
## The cell blocks the player and is cut out of the enemies' navigation (StaticBody2D under Props), except the
## station, whose platform you walk onto to board the train.

const DIR := "res://assets/park/coaster/"
const KINDS := ["straight", "curve_left", "curve_right", "slope_up", "slope_down", "station"]
const CELL := 1.9492                    # coaster.py CELL (m, square)
const H0 := 0.55                        # rail top of a level-0 piece
const LEVEL := 0.9                      # m per level
const CANOPY := 2.6                     # tallest part above the rail-top origin (station canopy) + margin

@export_enum("straight", "curve_left", "curve_right", "slope_up", "slope_down", "station") var kind := "straight":
	set(v):
		kind = v
		changed.emit()

## The track sets these: this piece's 3D transform in the track's space (metres) and its level.
var xform := Transform3D.IDENTITY
var level := 0

var view: ModelView
var _shape: CollisionShape2D

signal changed

## Socket data per kind: {"in": Transform3D, "out": Transform3D, "posts": [Vector3]} (relative to the GLB root).
static var _sockets := {}


static func sockets(k: String) -> Dictionary:
	if not _sockets.has(k):
		var root: Node3D = load(DIR + k + ".glb").instantiate()
		var d := {"posts": []}
		for n: Node in root.find_children("*", "Node3D", true, false):
			var t := _rel(n as Node3D, root)
			if n.name == "in" or n.name == "out":
				d[String(n.name)] = t
			elif String(n.name).begins_with("post"):
				d["posts"].append(t.origin)
		root.free()
		_sockets[k] = d
	return _sockets[k]


static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != root and p is Node3D:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _ready() -> void:
	if view == null:
		view = ModelView.new()
		view.name = "View"
		add_child(view, false, Node.INTERNAL_MODE_FRONT)
		_shape = CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(CELL, CELL * sin(ModelView.PlayerScript.ELEVATION)) / ModelView.PlayerScript.METRES_PER_PX
		_shape.shape = r
		add_child(_shape, false, Node.INTERNAL_MODE_FRONT)
	rebuild()


## Re-render with the current kind / xform / level (called by the track after layout).
func rebuild() -> void:
	if view == null:
		return
	_shape.disabled = kind == "station"          # the platform is walkable: board the train here
	view.clear()
	var e: float = ModelView.PlayerScript.ELEVATION
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	var y := xform.origin.y
	var yaw := Basis(Vector3.UP, xform.basis.get_euler().y)
	var half := CELL * 0.75
	var top_px := ((y + CANOPY) * cos(e) + half * sin(e)) / mpp          # above the ground origin
	var bottom_px := half * sin(e) / mpp + 4.0                            # below it
	var h := int(ceil(top_px + bottom_px)) + 8
	view.canvas = Vector2i(int(ceil(CELL * 1.5 / mpp)) + 12, h)
	view.cam_target_y = ((top_px - bottom_px) * 0.5) * mpp / cos(e)
	view.add_model(load(DIR + kind + ".glb"), Transform3D(yaw, Vector3(0, y, 0)))
	var sup: PackedScene = load(DIR + "support.glb")
	for post: Vector3 in sockets(kind)["posts"]:
		for k in level:
			view.add_model(sup, Transform3D(yaw, yaw * post + Vector3(0, k * LEVEL, 0)))
