extends SceneTree
## Frames of the dash (needs a window):  godot --path . -s tools/dash_shots.gd -- <out_dir>
## Dashes right in the dungeon and saves the game view mid-dash and just after, cropped round the player at 3x.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var world: Node2D = main.get_node("Game/GameViewport/World")
	if world.has_node("Enemies"):
		world.get_node("Enemies").queue_free()
	var player = world.get_node("Player")
	player.global_position = Vector2(854, 716)
	player.facing = Vector2(1, 0)
	for i in 20:
		await process_frame
	player.dash()
	var t0 := Time.get_ticks_msec()
	var k := 0
	for at in [0.06, 0.13, 0.3]:
		while (Time.get_ticks_msec() - t0) / 1000.0 < at:
			await process_frame
		var img: Image = root.get_texture().get_image()
		img.save_png(out.path_join("dash_%d.png" % k))
		k += 1
	print("saved to ", out)
	quit()
