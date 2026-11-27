extends SceneTree
## Portal visuals (needs a window): each map's portal next to the player start, a 4x crop at sprite size,
## plus a mid-fade frame of the travel.
##   godot --path . -s tools/portal_shots.gd -- <dir>

const CROP := Vector2i(120, 90)     # game px around the portal


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("watchdog timeout")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var dir := a[0] if a.size() > 0 else "user://portal_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	load("res://scripts/main.gd").level_path = "res://scenes/park.tscn"   # the open park map
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var vp: SubViewport = main.get_node("Game/GameViewport")
	for map: String in ["park", "dungeon"]:
		for i in 30:
			await process_frame
		var world: Node2D = vp.get_node("World")
		var portal: Portal = world.find_children("*", "Portal", true, false)[0]
		var player: Node2D = world.get_node("Player")
		player.position = portal.position + Vector2(-34, 6)
		for i in 20:
			await process_frame
		var img := vp.get_texture().get_image()
		var screen := world.get_global_transform_with_canvas() * portal.global_position
		var r := Rect2i(Vector2i(screen) - Vector2i(CROP.x / 2, CROP.y * 2 / 3), CROP).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var crop := img.get_region(r)
		crop.resize(r.size.x * 4, r.size.y * 4, Image.INTERPOLATE_NEAREST)
		crop.save_png(dir.path_join("portal_%s.png" % map))
		print("saved portal_%s.png" % map)
		if map == "park":
			main.travel(portal.target_level, portal.target_portal)
			for i in 10:
				await process_frame
			root.get_texture().get_image().save_png(dir.path_join("travel_fade.png"))
			while main.travelling:
				await process_frame
	quit()
