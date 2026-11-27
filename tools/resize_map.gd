extends SceneTree
## Makes a map bigger without touching what's in it: shifts every tile and node by an offset (so the old layout
## sits inside the new space), removes the old outer border, paints new floor everywhere inside the new border
## and builds that border (park: hedges + an entrance gate; dungeon: back wall + side caps + low front wall).
##   godot --headless --path . -s tools/resize_map.gd -- <park|dungeon> <width> <height> <dx> <dy>
## Cells are 16 px. Run once per resize; the map file is overwritten (it's in git).

const T := 16
const MAPS := {"park": "res://scenes/park.tscn", "dungeon": "res://scenes/dungeon.tscn"}

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 5 or not MAPS.has(a[0]):
		print("usage: -- <park|dungeon> <width> <height> <dx> <dy>")
		quit(1)
		return
	rng.seed = 27
	var kind: String = a[0]
	var size := Vector2i(int(a[1]), int(a[2]))
	var off := Vector2i(int(a[3]), int(a[4]))
	var root: Node2D = (load(MAPS[kind]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var floor_layer: TileMapLayer = root.get_node("Floor")
	var walls: TileMapLayer = root.get_node("Walls")
	var old := walls.get_used_rect()
	for layer: TileMapLayer in [floor_layer, root.get_node("Decals") as TileMapLayer, walls]:
		_shift_layer(layer, off)
	for n: Node in root.get_children():
		if n is TileMapLayer or n is NavigationRegion2D:
			continue
		if n.name in ["Props", "Spawns"]:
			for c: Node in n.get_children():
				if c is Node2D:
					(c as Node2D).position += Vector2(off * T)
		elif n is Node2D:
			(n as Node2D).position += Vector2(off * T)
	var old_rect := Rect2i(old.position + off, old.size)
	if kind == "park":
		_park(root, floor_layer, walls, old_rect, size)
	else:
		_dungeon(root, floor_layer, walls, old_rect, size)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, MAPS[kind])
	print("%s: %s -> %s, offset %s, save %s" % [kind, old.size, size, off, error_string(err)])
	root.free()
	quit()


func _shift_layer(layer: TileMapLayer, off: Vector2i) -> void:
	var cells := []
	for c: Vector2i in layer.get_used_cells():
		cells.append([c, layer.get_cell_source_id(c), layer.get_cell_atlas_coords(c), layer.get_cell_alternative_tile(c)])
	layer.clear()
	for e: Array in cells:
		layer.set_cell(e[0] + off, e[1], e[2], e[3])


func _on_border(c: Vector2i, r: Rect2i, top_rows: int, bottom_rows: int) -> bool:
	return c.x == r.position.x or c.x == r.end.x - 1 or c.y < r.position.y + top_rows or c.y >= r.end.y - bottom_rows


# ------------------------------------------------------------------ park: hedges, grass
func _park(root: Node2D, floor_layer: TileMapLayer, walls: TileMapLayer, old: Rect2i, size: Vector2i) -> void:
	for c: Vector2i in walls.get_used_cells():               # old border hedges (and the old entrance gate)
		if _on_border(c, old, 3, 2):
			walls.erase_cell(c)
	for y in range(3, size.y - 1):                           # grass wherever there's no floor yet
		for x in range(1, size.x - 1):
			var c := Vector2i(x, y)
			if floor_layer.get_cell_source_id(c) == -1:
				var r := rng.randf()
				var v := 0 if r < 0.5 else (1 + rng.randi() % 4 if r < 0.92 else 5 + rng.randi() % 3)
				floor_layer.set_cell(c, 0, Vector2i(v, 0))
	var gate_x := old.position.x + old.size.x / 2            # entrance gate under the old one (the plaza)
	for x in size.x:
		walls.set_cell(Vector2i(x, 0), 0, Vector2i(x % 4, 5))
		walls.set_cell(Vector2i(x, 1), 0, Vector2i(x % 4, 6))
		walls.set_cell(Vector2i(x, 2), 0, Vector2i(x % 4, 7))
		if absi(x - gate_x) > 3:
			walls.set_cell(Vector2i(x, size.y - 2), 0, Vector2i(x % 4, 6))
			walls.set_cell(Vector2i(x, size.y - 1), 0, Vector2i(x % 4, 7))
		else:
			walls.set_cell(Vector2i(x, size.y - 1), 0, Vector2i(4 + x % 4, 6))
	for y in size.y:
		walls.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 5))
		walls.set_cell(Vector2i(size.x - 1, y), 0, Vector2i((y + 1) % 4, 5))


# ------------------------------------------------------------------ dungeon: cobbles, stone walls
const WALL_ROWS := 4
const FLOOR_WEIGHTS := [0.62, 0.24, 0.14]

func _dungeon(root: Node2D, floor_layer: TileMapLayer, walls: TileMapLayer, old: Rect2i, size: Vector2i) -> void:
	for c: Vector2i in walls.get_used_cells():               # old outer walls: back wall + caps, front wall, sides
		if _on_border(c, old, 1 + WALL_ROWS, 2):
			walls.erase_cell(c)
	var top := 1 + WALL_ROWS
	for y in range(top, size.y - 1):
		for x in range(1, size.x - 1):
			var c := Vector2i(x, y)
			if y == top:                                     # under the new back wall: its contact shadow
				floor_layer.set_cell(c, 0, Vector2i(x % 4, 4 + y % 4))
			elif floor_layer.get_cell_source_id(c) == -1 or (c.y == old.position.y + WALL_ROWS + 1 and old.has_point(c)):
				var r := rng.randf()
				var v := 0 if r < FLOOR_WEIGHTS[0] else (1 if r < FLOOR_WEIGHTS[0] + FLOOR_WEIGHTS[1] else 2)
				var atlas: Vector2i = [Vector2i(x % 4, y % 4), Vector2i(4 + x % 4, y % 4), Vector2i(4 + x % 4, 4 + y % 4)][v]
				floor_layer.set_cell(c, 0, atlas)
	for x in range(1, size.x - 1):
		walls.set_cell(Vector2i(x, 0), 0, Vector2i(x % 4, 12))                    # back wall cap
		for r in WALL_ROWS:
			walls.set_cell(Vector2i(x, 1 + r), 0, Vector2i(x % 4, 8 + r))        # back wall face
		walls.set_cell(Vector2i(x, size.y - 2), 0, Vector2i(x % 4, 12))           # low front wall
		walls.set_cell(Vector2i(x, size.y - 1), 0, Vector2i(x % 4, 11))
	for y in size.y:
		walls.set_cell(Vector2i(0, y), 0, Vector2i(y % 4, 13))
		walls.set_cell(Vector2i(size.x - 1, y), 0, Vector2i(y % 4, 14))
