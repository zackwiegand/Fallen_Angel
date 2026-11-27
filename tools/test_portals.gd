extends SceneTree
## Headless checks for portal travel (scripts/level/portal.gd + Main.travel): walk into the park's portal ->
## the dungeon, walk into the dungeon's -> back to the park. Only one map is ever in the tree or in the
## resource cache, the same player (with its pedals) moves across, arrives at the other portal without
## bouncing straight back, and the new map gets its enemies, pickups and camera bounds.
##   godot --headless --path . --fixed-fps 60 -s tools/test_portals.gd

const PARK := "res://scenes/park.tscn"
const DUNGEON := "res://scenes/dungeon.tscn"
const MAP_RESOURCES := {PARK: "res://assets/env/park_tileset.tres", DUNGEON: "res://assets/env/dungeon_tileset.tres"}

var fails: Array[String] = []
var main: Node
var max_maps := 0


func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		print("FAIL watchdog timeout")
		quit(1))
	_run.call_deferred()


func _maps_in_tree() -> int:
	return root.find_children("*", "LevelRoot", true, false).size()


func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/park.tscn"   # the open park map
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var world: Node2D = main.get_node("Game/GameViewport/World")
	check("starts in the park", world.scene_file_path == PARK)
	check("dungeon not loaded at start", not ResourceLoader.has_cached(DUNGEON))
	var player: CharacterBody2D = world.get_node("Player")
	for i in 10:
		await physics_frame
	player.pedalboard.add_pedal(&"chief_delay", Vector2.INF)
	main.level_unloaded.connect(func(path: String) -> void:
		check("old map freed before loading the next (%s)" % path.get_file(),
				_maps_in_tree() == 0 and not ResourceLoader.has_cached(path)
				and not ResourceLoader.has_cached(MAP_RESOURCES[path])))

	await _walk_through(player, PARK, DUNGEON, &"to_dungeon", &"to_park")
	world = main.get_node("Game/GameViewport/World")
	check("trail moved along with its pedal", player.trail.get_parent() == world and player.trail.floater(&"chief_delay") != null)
	var pickups := world.find_children("*", "PedalPickup", true, false)
	check("collected pedal not offered again (%d pickups)" % pickups.size(), not pickups.is_empty()
			and pickups.all(func(p: PedalPickup) -> bool: return p.pedal_id != &"chief_delay"))
	for i in 30:
		await physics_frame
	check("gremlins spawned in the dungeon", get_nodes_in_group(&"enemies").size() >= 4)
	var walls: TileMapLayer = world.get_node("Walls")
	check("camera fits the dungeon", player.get_node("Camera2D").limit_right == walls.get_used_rect().end.x * walls.tile_set.tile_size.x)

	await _walk_through(player, DUNGEON, PARK, &"to_park", &"to_dungeon")
	check("never two maps in the tree (max %d)" % max_maps, max_maps <= 1)
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check("no orphaned nodes left by travel (%d)" % orphans, orphans == 0)
	print("ALL PASS" if fails.is_empty() else "FAILURES: %s" % ", ".join(fails))
	quit(0 if fails.is_empty() else 1)


## Walks the player into `from`'s portal `portal_id` and checks the arrival at `to`'s `arrive_id`.
func _walk_through(player: CharacterBody2D, from: String, to: String, portal_id: StringName, arrive_id: StringName) -> void:
	var world: Node2D = main.get_node("Game/GameViewport/World")
	var portal: Portal = _portal(world, portal_id)
	check("%s has portal %s" % [from.get_file(), portal_id], portal != null)
	if portal == null:
		return
	check("%s portal is on the floor" % from.get_file(), _on_floor(world, portal.position) and _on_floor(world, portal.arrive_point()))
	# walk towards the portal base
	var t := 0.0
	while not main.travelling and t < 6.0:
		var d: Vector2 = portal.position - player.position
		for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
			Input.action_release(a)
		if absf(d.x) > 2.0:
			Input.action_press(&"move_right" if d.x > 0 else &"move_left")
		if absf(d.y) > 1.0:
			Input.action_press(&"move_down" if d.y > 0 else &"move_up")
		await physics_frame
		t += 1.0 / 60.0
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	check("walking into the %s portal starts travel" % from.get_file(), main.travelling)
	while main.travelling:
		max_maps = maxi(max_maps, _maps_in_tree())
		await process_frame
	world = main.get_node("Game/GameViewport/World")
	check("arrived in %s" % to.get_file(), world.scene_file_path == to)
	check("one World in the game viewport", main.get_node("Game/GameViewport").get_children().filter(
			func(n: Node) -> bool: return n is LevelRoot).size() == 1)
	check("%s unloaded" % from.get_file(), not ResourceLoader.has_cached(from))
	check("same player, now in the new map", player.get_parent() == world and world.get_node("Player") == player
			and main.player == player and is_instance_valid(player))
	check("collected pedal kept", player.pedalboard.has_pedal(&"chief_delay"))
	var there := _portal(world, arrive_id)
	check("arrived at the %s portal" % arrive_id, there != null and player.position.distance_to(there.arrive_point()) < 1.0)
	for i in 60:
		await physics_frame
	check("no bounce back", not main.travelling and main.get_node("Game/GameViewport/World").scene_file_path == to)


func _portal(world: Node, id: StringName) -> Portal:
	for p: Portal in world.find_children("*", "Portal", true, false):
		if p.portal_id == id:
			return p
	return null


func _on_floor(world: Node2D, at: Vector2) -> bool:
	var floor_layer: TileMapLayer = world.get_node("Floor")
	var walls: TileMapLayer = world.get_node("Walls")
	var cell := floor_layer.local_to_map(at)
	var wall := walls.get_cell_tile_data(walls.local_to_map(at))
	return floor_layer.get_cell_source_id(cell) != -1 and (wall == null or wall.get_collision_polygons_count(0) == 0)
