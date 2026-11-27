extends SceneTree
## Headless checks for the park rides: the sample coaster snaps into a closed circuit, raised pieces get a
## level, the train moves (faster downhill), pieces block; the sky line loops its buckets.
##   godot --headless --path . --fixed-fps 60 -s tools/test_rides.gd
var fails: Array[String] = []

func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog timeout")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	var track: CoasterTrack = load("res://scenes/park/coaster/coaster.tscn").instantiate()
	root.add_child(track)
	for i in 3:
		await physics_frame
	var ps := track.pieces()
	check("%d pieces" % ps.size(), ps.size() >= 12)
	var gap := track.path_points[0].distance_to(track.path_points[track.path_points.size() - 1])
	check("circuit closes (gap %.4f m, length %.1f m)" % [gap, track.length], track.closed)
	check("raised pieces get level 1", ps.filter(func(p: CoasterPiece) -> bool: return p.level == 1).size() >= 3)
	check("first piece sits at the track origin", ps[0].position.length() < 0.5)
	check("train built (%d cars)" % track.train.size(), track.train.size() == track.cars)
	for i in int((CoasterTrack.DWELL_S + 0.5) * 60):    # starts waiting at the station
		await physics_frame
	var s0 := track.train_s
	var speeds := []
	for i in 300:
		var before := track.train_s
		await physics_frame
		speeds.append((track.train_s - before) * 60.0)
	check("train moves (%.1f m in 5 s)" % (track.train_s - s0), track.train_s - s0 > 5.0)
	check("speed varies with height (%.2f..%.2f m/s)" % [speeds.min(), speeds.max()], speeds.max() > speeds.min() * 1.5)
	track.queue_free()

	await _ride_test()

	var line: SkyLine = load("res://scenes/park/sky/sky_line.tscn").instantiate()
	root.add_child(line)
	for i in 3:
		await physics_frame
	check("sky line: %d towers, cable loop %.1f m" % [line.towers().size(), line.length], line.towers().size() >= 2 and line.length > 20.0)
	var first: Vector3 = line.loop[0]
	check("sky line: loop closes", first.distance_to(line.loop[line.loop.size() - 1]) < 0.01)
	check("sky line: cable up high (%.1f m)" % first.y, first.y > 5.0)
	check("sky line: buckets built", line.bucket_views.size() == line.buckets)
	var b0 := line.bucket_views[0].position
	await create_timer(1.0).timeout
	check("sky line: buckets move", line.bucket_views[0].position.distance_to(b0) > 5.0)
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())


## Stand-in for the player (no input map here): the ride API the coaster uses.
class FakeRig:
	var angle := 0.0
	func face(a: float) -> void:
		angle = a


class FakePlayer extends Node2D:
	var ride: Node = null
	var facing := Vector2(0, -1)
	var lift := 0.0
	var rig := FakeRig.new()
	func board(r: Node) -> void:
		ride = r
	func leave_ride(at: Vector2) -> void:
		ride = null
		global_position = at
		lift = 0.0
	func set_ride_lift(px: float) -> void:
		lift = px


func _ride_test() -> void:
	var track: CoasterTrack = load("res://scenes/park/coaster/coaster.tscn").instantiate()
	root.add_child(track)
	var fake := FakePlayer.new()
	fake.add_to_group("player")
	fake.global_position = Vector2(400, 400)
	root.add_child(fake)
	for i in 3:
		await physics_frame
	check("ride: starts waiting at the station", track.dwell > 0.0 and track.station_s >= 0.0)
	var front: Vector3 = track.sample(track.train_s)[0]
	fake.global_position = track.to_global(ModelView.project_ground(Vector3(front.x, 0, front.z)))
	await physics_frame
	await physics_frame
	check("ride: walking into a car boards it", fake.ride == track and track.rider == fake)
	for i in int((CoasterTrack.DWELL_S + 1.0) * 60):
		await physics_frame
	var moved := fake.global_position
	await physics_frame
	check("ride: the rider moves with the train", fake.global_position.distance_to(moved) > 0.5)
	var max_lift := 0.0
	var waited := false
	for i in 60 * 40:
		await physics_frame
		max_lift = maxf(max_lift, fake.lift)
		if track.dwell > 0.0:
			waited = true
			break
	check("ride: lifted on the raised stretch (%.0f px)" % max_lift, max_lift > 30.0)
	check("ride: comes back and waits at the station", waited)
	track.request_exit(fake)
	await physics_frame
	await physics_frame
	check("ride: steps off at the station", fake.ride == null and track.rider == null)
	track.request_exit(fake)
	for i in 60 * 6:
		await physics_frame
	check("ride: doesn't re-board right away (stood beside the car)", fake.ride == null)
	track.queue_free()
	fake.queue_free()
