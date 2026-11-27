@tool
class_name SkyLine
extends Node2D
## The sky ride: SkyTower children in order (drag them anywhere; add more with Cmd+D). The cable runs out
## along every tower's `cable` wheel, crosses at the last tower, comes back along the `cable_return` wheels
## and crosses again at the first, a closed loop. Chicken buckets ride it, hanging from the cable; cables and
## buckets draw above the ground (z_index), they are up in the air.

const BUCKET := preload("res://assets/park/sky_bucket/bucket.glb")
const BUCKET_HANG := 2.3                 # sky_bucket.py BUCKET_HANG: grip above the bucket's bottom (m)
const SAG := 0.25                        # cable sag at mid-span (m)
const AIR_Z := 10

@export_range(0, 24) var buckets := 8
@export var speed_mps := 1.0
@export var running := true
@export var cable_color := Color("15121a")

var loop := PackedVector3Array()          # cable loop in this node's ground space (m)
var loop_dist := PackedFloat32Array()
var length := 0.0
var ride_s := 0.0
var bucket_views: Array[ModelView] = []

var _cables: Node2D
var _last_key := ""


func _ready() -> void:
	_cables = Node2D.new()
	_cables.name = "Cables"
	_cables.z_index = AIR_Z
	_cables.draw.connect(_draw_cables)
	add_child(_cables, false, Node.INTERNAL_MODE_BACK)
	_rebuild()
	if not Engine.is_editor_hint():
		for i in buckets:
			var v := ModelView.new()
			v.name = "Bucket%d" % i
			v.canvas = Vector2i(96, 96)
			v.cam_target_y = 1.2
			v.z_index = AIR_Z + 1
			add_child(v, false, Node.INTERNAL_MODE_BACK)
			v.add_model(BUCKET)
			bucket_views.append(v)
		_place_buckets()


func towers() -> Array[SkyTower]:
	var out: Array[SkyTower] = []
	for c in get_children():
		if c is SkyTower:
			out.append(c)
	return out


func _process(delta: float) -> void:
	var key := ""
	for t in towers():
		key += "%s;" % t.position
	if key != _last_key:
		_rebuild()
	if Engine.is_editor_hint() or not running or length <= 0.0:
		return
	ride_s = fposmod(ride_s + speed_mps * delta, length)
	_place_buckets()


## Tower yaws + the cable loop (with sag between towers).
func _rebuild() -> void:
	var ts := towers()
	_last_key = ""
	for t in ts:
		_last_key += "%s;" % t.position
	loop.clear()
	loop_dist.clear()
	length = 0.0
	if ts.size() < 2:
		_cables.queue_redraw()
		return
	for i in ts.size():
		var a := ts[maxi(i - 1, 0)].ground_m()
		var b := ts[mini(i + 1, ts.size() - 1)].ground_m()
		var d := b - a
		ts[i].yaw = atan2(d.x, d.z) + PI * 0.5      # crossbar (tower X) across the line
	var outs: Array[Vector3] = []
	var rets: Array[Vector3] = []
	for t in ts:
		var base := t.ground_m()
		var basis := Basis(Vector3.UP, t.yaw)
		outs.append(base + basis * SkyTower.cable_local("cable"))
		rets.append(base + basis * SkyTower.cable_local("cable_return"))
	rets.reverse()
	var pts := outs + rets
	pts.append(outs[0])
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var steps := maxi(int(a.distance_to(b) / 0.5), 1)
		var span := a.distance_to(b) > 3.0               # sag only on real spans, not the crossovers
		for k in steps:
			var u := float(k) / steps
			var p := a.lerp(b, u)
			if span:
				p.y -= SAG * 4.0 * u * (1.0 - u)
			_append(p)
	_append(pts[pts.size() - 1])
	_cables.queue_redraw()


func _append(p: Vector3) -> void:
	if loop.size() > 0:
		length += loop[loop.size() - 1].distance_to(p)
	loop.append(p)
	loop_dist.append(length)


func sample(s: float) -> Array:
	if loop.size() < 2:
		return [Vector3.ZERO, Vector3(1, 0, 0)]
	s = fposmod(s, length)
	var lo := 0
	var hi := loop_dist.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if loop_dist[mid] <= s:
			lo = mid
		else:
			hi = mid
	var u := (s - loop_dist[lo]) / maxf(loop_dist[hi] - loop_dist[lo], 1e-6)
	return [loop[lo].lerp(loop[hi], u), (loop[hi] - loop[lo]).normalized()]


func _place_buckets() -> void:
	for i in bucket_views.size():
		var smp := sample(ride_s + length * i / bucket_views.size())
		var grip: Vector3 = smp[0]
		var dir: Vector3 = smp[1]
		var v := bucket_views[i]
		v.position = _to_screen(grip - Vector3(0, BUCKET_HANG, 0))
		var m: Node3D = v.stage.get_child(0)
		var yaw := snappedf(atan2(dir.x, dir.z) + PI * 0.5, PI / 4.0)    # face sideways to the cable
		if absf(dir.y) < 0.9 and not is_equal_approx(m.rotation.y, yaw):
			m.rotation.y = yaw
			v.refresh()


func _to_screen(p: Vector3) -> Vector2:
	return ModelView.project(p)


func _draw_cables() -> void:
	if loop.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in loop:
		pts.append(_to_screen(p).round())
	_cables.draw_polyline(pts, cable_color, 1.0)
