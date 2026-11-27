extends SceneTree
## The swing's hitbox arc (needs a window):  godot --path . -s tools/swing_shots.gd -- <out_dir>
## Swings next to the dummies and saves frames just after contact.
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
	var dummy: Node2D = get_nodes_in_group(&"enemies")[2]
	player.global_position = dummy.global_position + Vector2(-40, 12)
	player.facing = Vector2(1, 0)
	player.rig.face(atan2(1.0, 0.0))
	for i in 20:
		await process_frame
	var hit_at := [-1]
	player.rig.anim_event.connect(func(e: StringName) -> void:
		if e == &"swing_hit":
			hit_at[0] = Time.get_ticks_msec())
	player.rig.play_action(&"swing")
	while hit_at[0] < 0:
		await process_frame
	var k := 0
	for dt in [0.03, 0.08, 0.16]:
		while Time.get_ticks_msec() - hit_at[0] < dt * 1000.0:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join("swing_%d.png" % k))
		k += 1
	print("saved to ", out)
	quit()
