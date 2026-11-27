extends SceneTree
## Frames of the player riding the park coaster (needs a window):
##   godot --path . -s tools/ride_shots.gd -- <out_dir>
## Boards the player at the station, then saves the game view at a few moments of the ride.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").level_path = "res://scenes/park.tscn"   # the open park map
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var world := main.get_node("Game/GameViewport/World")
	var player = world.get_node("Player")
	var track: CoasterTrack = world.get_node("Props/Coaster")
	if world.has_node("Enemies"):
		world.get_node("Enemies").queue_free()
	var p: Vector3 = track.sample(track.train_s - CAR_INDEX * CoasterTrack.CAR_GAP)[0]
	player.global_position = track.to_global(ModelView.project_ground(Vector3(p.x, 0, p.z)))
	var t0 := Time.get_ticks_msec()
	var shots := [0.5, 5.5, 7.0, 8.5, 10.0, 12.0]
	for k in shots.size():
		while (Time.get_ticks_msec() - t0) / 1000.0 < shots[k]:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(out.path_join("ride_%d.png" % k))
	print("riding=%s, saved to %s" % [player.ride != null, out])
	quit()

const CAR_INDEX := 1
