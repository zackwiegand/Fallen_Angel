extends SceneTree
## Headless test: the level's navigation follows hand edits (LevelRoot.bake_navigation).
## Moved props take their hole with them, erased floor stops being walkable, painted pillar tiles block.
##   godot --headless --path . -s tools/test_level.gd
const WATCHDOG_S := 30.0

var fails: Array[String] = []


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails.append(label)


func _initialize() -> void:
	create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		print("FAIL watchdog: test hung")
		quit(1))
	_run.call_deferred()


## Whether `p` (level space) lies on the baked navigation mesh.
func _walkable(level: LevelRoot, p: Vector2) -> bool:
	var poly: NavigationPolygon = level.get_node("Navigation").navigation_polygon
	var verts := poly.get_vertices()
	for i in poly.get_polygon_count():
		var pts := PackedVector2Array()
		for k in poly.get_polygon(i):
			pts.append(verts[k])
		if Geometry2D.is_point_in_polygon(p, pts):
			return true
	return false


func _run() -> void:
	var level: LevelRoot = load("res://scenes/dungeon.tscn").instantiate()
	root.add_child(level)
	await process_frame
	var dummy: Node2D = level.get_node("Props/Dummy1")
	var old := dummy.position
	var open_spot := Vector2(400, 520)
	check("loads with navigation baked", level.get_node("Navigation").navigation_polygon.get_polygon_count() > 0)
	check("dummy footprint is cut out", not _walkable(level, old))
	check("open floor is walkable", _walkable(level, open_spot))

	dummy.position = open_spot
	level.bake_navigation()
	check("moved dummy: new spot cut out", not _walkable(level, open_spot))
	check("moved dummy: old spot walkable again", _walkable(level, old))

	var floor_layer: TileMapLayer = level.get_node("Floor")
	var hole := floor_layer.local_to_map(Vector2(600, 520))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			floor_layer.erase_cell(hole + Vector2i(dx, dy))
	level.bake_navigation()
	check("erased floor is not walkable", not _walkable(level, Vector2(600, 520)))

	var walls: TileMapLayer = level.get_node("Walls")
	var cell := walls.local_to_map(Vector2(300, 520))
	walls.set_cell(cell, 0, Vector2i(4, 11))             # a pillar base tile (has collision)
	level.bake_navigation()
	check("painted pillar base blocks navigation", not _walkable(level, walls.map_to_local(cell)))

	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(0 if fails.is_empty() else 1)
