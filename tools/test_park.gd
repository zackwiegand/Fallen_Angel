extends SceneTree
## Headless checks for Buck'n Cluck Land (scenes/park.tscn, the main map): navigation reaches every spawn and
## the stage, the hedges and fences block, the Clucks spawn, path terrain is consistent.
##   godot --headless --path . --fixed-fps 60 -s tools/test_park.gd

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
	load("res://scripts/main.gd").level_path = "res://scenes/park.tscn"   # the open park map
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var world: Node2D = main.get_node("Game/GameViewport/World")
	check("main loads the park", world.scene_file_path == "res://scenes/park.tscn")
	var player: Node2D = world.get_node("Player")
	var walls: TileMapLayer = world.get_node("Walls")
	var floor_layer: TileMapLayer = world.get_node("Floor")
	for i in 20:
		await physics_frame

	var chickens := get_nodes_in_group(&"chickens")
	var roosters := chickens.filter(func(c: Chicken) -> bool: return c.variant == &"rooster")
	check("Clucks spawned (%d, %d roosters)" % [chickens.size(), roosters.size()], chickens.size() >= 8 and roosters.size() >= 2)
	check("no gremlins in the park", get_nodes_in_group(&"enemies").all(func(e: Node) -> bool: return e is Chicken))

	# path terrain: every path tile's corners agree with its neighbours (no seams)
	var bad := 0
	for c: Vector2i in floor_layer.get_used_cells():
		var a := floor_layer.get_cell_atlas_coords(c)
		if a.y < 1 or a.y > 2:
			continue
		var idx := (a.y - 1) * 8 + a.x
		var right := floor_layer.get_cell_atlas_coords(c + Vector2i(1, 0))
		if right.y >= 1 and right.y <= 2:
			var ridx := (right.y - 1) * 8 + right.x
			if ((idx >> 1) & 1) != (ridx & 1) or ((idx >> 3) & 1) != ((ridx >> 2) & 1):
				bad += 1
	check("path terrain edges match (%d mismatches)" % bad, bad == 0)

	# navigation from the start to every marker + the stage front
	var map := world.get_world_2d().navigation_map
	NavigationServer2D.map_force_update(map)
	var targets: Array[Node2D] = []
	for m: Node in world.get_node("Spawns").get_children():
		targets.append(m as Node2D)
	var stage := world.get_node("Props/Stage") as Node2D
	var front := Marker2D.new()
	front.name = "StageFront"
	front.position = stage.position + Vector2(0, 70)
	world.add_child(front)
	targets.append(front)
	for m in targets:
		var path := NavigationServer2D.map_get_path(map, player.global_position, m.global_position, true)
		var ok := path.size() >= 2 and path[path.size() - 1].distance_to(m.global_position) < 6.0
		check("nav path to %s (%d points)" % [m.name, path.size()], ok)

	# the hedge border and the yard fence block movement
	var space := world.get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(player.global_position, player.global_position + Vector2(0, 2000))
	var hit := space.intersect_ray(q)
	check("front hedge / gate blocks the way out", not hit.is_empty() and hit.collider == walls)
	var yard_fence := Vector2((10 + 35) * 16 + 8, (8 + 22) * 16 + 8)   # map grew by (35, 22) cells
	q = PhysicsRayQueryParameters2D.create(yard_fence + Vector2(0, -40), yard_fence + Vector2(0, 40))
	hit = space.intersect_ray(q)
	check("yard fence collides", not hit.is_empty() and hit.collider == walls)

	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
