@tool
class_name CoasterTrack
extends Node2D
## A roller coaster built from CoasterPiece children, in ride order. The first piece starts at this node
## (its cell centre), heading `start_heading`; every next piece is snapped onto the previous one's exit
## socket (rotated to match its heading, raised to its height), so assembling = adding pieces in order:
##   drag scenes/park/coaster/coaster_piece.tscn onto the track (or Cmd+D a piece), pick its kind.
## Move the whole coaster by moving this node. When the last exit meets the first entry the circuit is
## closed and the train loops; otherwise it runs to the end and starts over at the first piece.
## In the game a chicken train rides it (speed from height: slow over the top, fast at the bottom). It brakes
## into the first station piece and waits DWELL_S: walk into a car to get in, ride, and press a direction while
## it waits at the station to step off onto the platform.

const CAR_GAP := 1.15                    # coaster.py CAR_GAP (m between car origins)
const SAMPLES_PER_PIECE := 16
const CLOSED_GAP_M := 0.05
const GRAVITY := 9.8
const SORT_PAD := 18.0                   # cars sort just after the piece cell they're on
const DWELL_S := 4.0                     # the train waits this long at the station
const BRAKE_MPS2 := 2.2                  # braking into the station
const BOARD_M := 0.75                    # walk this close to a waiting car to get in
const EXIT_SIDE_M := 1.3                 # stepping off: onto the platform beside the car
const RIDER_SINK_M := 0.0                # feet on the car floor (rail top); the car sides hide the shins

## Direction the first piece is entered, travelling: 0 toward the camera (down the screen), 1 left,
## 2 away (up the screen), 3 right.
@export_range(0, 3) var start_heading := 0:
	set(v):
		start_heading = v
		_queue_layout()
@export_range(0, 8) var cars := 3
@export var top_speed_mps := 1.6         # speed over the highest point
@export var running := true

## Ride path in track space (metres): points and cumulative distances; `closed` if the circuit meets itself.
var path_points := PackedVector3Array()
var path_dist := PackedFloat32Array()
var closed := false
var length := 0.0
var train_s := 0.0                       # distance of the front car along the path
var train: Array[ModelView] = []

## Where the front car stops (path distance, inside the first station piece); -1 = no station.
var station_s := -1.0
var dwell := 0.0                         # > 0 while waiting at the station
var rider: Node2D                        # the player, while riding
var rider_car := 0
var _exit_requested := false

var _layout_queued := false
var _top_y := 0.0


func _ready() -> void:
	y_sort_enabled = true
	child_order_changed.connect(_queue_layout)
	_layout()
	if not Engine.is_editor_hint():
		_build_train()
		if station_s >= 0.0:                          # start at the station, doors open
			train_s = station_s
			dwell = DWELL_S


func _queue_layout() -> void:
	if _layout_queued or not is_inside_tree():
		return
	_layout_queued = true
	_layout.call_deferred()


func pieces() -> Array[CoasterPiece]:
	var out: Array[CoasterPiece] = []
	for c in get_children():
		if c is CoasterPiece:
			out.append(c)
	return out


## Snap every piece to the previous exit, place it on screen and build the ride path.
func _layout() -> void:
	_layout_queued = false
	var heading: Vector3 = [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)][start_heading]
	var ps := pieces()
	path_points.clear()
	path_dist.clear()
	station_s = -1.0
	var pos := Vector3.ZERO
	var first := true
	for p in ps:
		if not p.changed.is_connected(_queue_layout):
			p.changed.connect(_queue_layout)
		var s := CoasterPiece.sockets(p.kind)
		var sin_: Transform3D = s["in"]
		var sout: Transform3D = s["out"]
		var basis := Basis(Vector3.UP, atan2(heading.x, heading.z) - atan2(sin_.basis.z.x, sin_.basis.z.z))
		if first:
			pos = basis * sin_.origin                  # first piece: its cell centre on the ground at this node
			first = false
		var origin := pos - basis * sin_.origin
		p.xform = Transform3D(basis, origin)
		p.level = maxi(roundi(origin.y / CoasterPiece.LEVEL), 0)
		p.position = ModelView.project_ground(origin)
		p.rebuild()
		var a := p.xform * sin_.origin
		var b := p.xform * sout.origin
		var ta := (basis * sin_.basis.z).normalized()
		var tb := (basis * sout.basis.z).normalized()
		_add_segment(a, ta, b, tb)
		if p.kind == "station" and station_s < 0.0:
			station_s = path_dist[path_dist.size() - 1] - 0.25
		pos = b
		heading = tb
	length = path_dist[path_dist.size() - 1] if path_dist.size() > 0 else 0.0
	closed = path_points.size() > 1 and path_points[0].distance_to(path_points[path_points.size() - 1]) < CLOSED_GAP_M
	_top_y = 0.0
	for q in path_points:
		_top_y = maxf(_top_y, q.y)


## Cubic Hermite between two sockets: a straight line for straights, ~a quarter circle for the curves.
func _add_segment(a: Vector3, ta: Vector3, b: Vector3, tb: Vector3) -> void:
	var chord := a.distance_to(b)
	var k := chord * (1.17 if ta.dot(tb) < 0.5 else 1.0)
	var start := 0 if path_points.is_empty() else 1
	for i in range(start, SAMPLES_PER_PIECE + 1):
		var t := float(i) / SAMPLES_PER_PIECE
		var t2 := t * t
		var t3 := t2 * t
		var q := (2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * k * ta + (-2 * t3 + 3 * t2) * b + (t3 - t2) * k * tb
		var d := 0.0 if path_points.is_empty() else path_dist[path_dist.size() - 1] + path_points[path_points.size() - 1].distance_to(q)
		path_points.append(q)
		path_dist.append(d)


## Point and travel direction at distance s along the path (wraps on a closed circuit).
func sample(s: float) -> Array:
	if path_points.size() < 2:
		return [Vector3.ZERO, Vector3(0, 0, 1)]
	s = fposmod(s, length) if closed else clampf(s, 0.0, length)
	var lo := 0
	var hi := path_dist.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if path_dist[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := maxf(path_dist[hi] - path_dist[lo], 1e-6)
	var u := (s - path_dist[lo]) / seg
	var dir := (path_points[hi] - path_points[lo]).normalized()
	return [path_points[lo].lerp(path_points[hi], u), dir]


func _build_train() -> void:
	for i in cars:
		var car := ModelView.new()
		car.name = "Car%d" % i
		car.canvas = Vector2i(64, 64)
		car.cam_target_y = 0.3
		car.live = true
		add_child(car)
		car.add_model(load(CoasterPiece.DIR + ("car_chicken.glb" if i == 0 else "car.glb")))
		train.append(car)
	_place_train()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not running or length <= 0.0:
		return
	if dwell > 0.0:                                   # waiting at the station: get on / get off
		dwell -= delta
		_station_boarding()
		if dwell <= 0.0:
			train_s += 0.02                           # pull out: the stop is behind us now
		_place_train()
		return
	var h: float = (sample(train_s)[0] as Vector3).y
	var v := sqrt(top_speed_mps * top_speed_mps + 2.0 * GRAVITY * maxf(_top_y - h, 0.0))
	if station_s >= 0.0 and closed:
		var ahead := fposmod(station_s - train_s, length)
		v = minf(v, sqrt(2.0 * BRAKE_MPS2 * ahead) + 0.25)
		if ahead <= v * delta:
			train_s += ahead
			dwell = DWELL_S
			_place_train()
			return
	train_s += v * delta
	if not closed and train_s - (cars - 1) * CAR_GAP > length:
		train_s = 0.0
	_place_train()


## The player asks to get off (any direction key): granted while the train waits at the station.
func request_exit(who: Node2D) -> void:
	if who == rider:
		_exit_requested = true


func _station_boarding() -> void:
	if rider != null:
		if _exit_requested:
			var smp := sample(train_s - rider_car * CAR_GAP)
			var p: Vector3 = smp[0]
			var dir: Vector3 = smp[1]
			var side := Vector3(-dir.z, 0, dir.x).normalized() * EXIT_SIDE_M
			var spot := Vector3(p.x, 0, p.z) + side
			rider.leave_ride(to_global(ModelView.project_ground(spot)))
			rider = null
		_exit_requested = false
		return
	_exit_requested = false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or player.get(&"ride") != null or not player.has_method(&"board"):
		return
	for i in train.size():
		var p: Vector3 = sample(train_s - i * CAR_GAP)[0]
		var at := to_global(ModelView.project_ground(Vector3(p.x, 0, p.z)))
		if Ground.dist_m(at, player.global_position) <= BOARD_M:
			rider = player
			rider_car = i
			player.board(self)
			return


func _place_train() -> void:
	var e: float = ModelView.PlayerScript.ELEVATION
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	for i in train.size():
		var smp := sample(train_s - i * CAR_GAP)
		var p: Vector3 = smp[0]
		var dir: Vector3 = smp[1]
		var car := train[i]
		car.position = ModelView.project_ground(p) + Vector2(0, SORT_PAD)
		car.sprite.position = Vector2(0, -SORT_PAD - p.y * cos(e) / mpp)
		var m: Node3D = car.stage.get_child(0)
		m.basis = Basis.looking_at(-dir, Vector3.UP) if absf(dir.y) < 0.99 else m.basis
		car.visible = closed or (train_s - i * CAR_GAP >= 0.0 and train_s - i * CAR_GAP <= length)
		if rider != null and i == rider_car:             # just before the car in the sort: its sides hide the legs
			rider.global_position = to_global(ModelView.project_ground(Vector3(p.x, 0, p.z))) + Vector2(0, SORT_PAD - 1)
			rider.set_ride_lift(SORT_PAD - 1 + (p.y - RIDER_SINK_M) * cos(e) / mpp)
			rider.facing = Vector2(dir.x, -dir.z).normalized()
			rider.rig.face(atan2(dir.x, dir.z))
