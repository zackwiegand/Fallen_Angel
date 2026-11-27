extends SceneTree
## TileTidy (paint-and-it-lines-up): dungeon wall build / erase from the base row, cobble alignment, park
## hedges + plaza checker, idempotence.
##   godot --headless --path . -s tools/test_tidy.gd
var fails: Array[String] = []

func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	var d: Node = load("res://scenes/dungeon.tscn").instantiate()
	var fl: TileMapLayer = d.get_node("Floor")
	var w: TileMapLayer = d.get_node("Walls")
	TileTidy.tidy(fl, w)
	check("dungeon: tidy is idempotent", TileTidy.tidy(fl, w) == 0)
	var b := Vector2i(30, 50)                              # open floor in the new space
	w.set_cell(b, 0, Vector2i(2, 11))                     # paint one wall base tile (wrong pattern column)
	w.set_cell(b + Vector2i(1, 0), 0, Vector2i(0, 11))
	TileTidy.tidy(fl, w)
	check("dungeon: base re-aligned to x%4", w.get_cell_atlas_coords(b) == Vector2i(posmod(b.x, 4), 11))
	check("dungeon: face built above the base", w.get_cell_atlas_coords(b + Vector2i(0, -1)).y == 10
			and w.get_cell_atlas_coords(b + Vector2i(0, -3)).y == 8)
	check("dungeon: cap on top", w.get_cell_atlas_coords(b + Vector2i(0, -4)).y == 12)
	w.erase_cell(b)
	w.erase_cell(b + Vector2i(1, 0))
	TileTidy.tidy(fl, w)
	check("dungeon: erasing the base removes face + cap", w.get_cell_source_id(b + Vector2i(0, -2)) == -1
			and w.get_cell_source_id(b + Vector2i(0, -4)) == -1 and w.get_cell_source_id(b + Vector2i(1, -4)) == -1)
	var c := Vector2i(41, 33)
	fl.set_cell(c, 0, Vector2i(5, 2))                     # a "worn" cobble from the wrong spot of its block
	TileTidy.tidy(fl, w)
	check("dungeon: cobble keeps its block, aligns", fl.get_cell_atlas_coords(c) == Vector2i(4 + posmod(c.x, 4), posmod(c.y, 4)))
	var low := w.get_used_rect().end - Vector2i(10, 1)    # the low front wall: cap right on its base
	check("dungeon: low front wall untouched", w.get_cell_atlas_coords(low).y == 11 and w.get_cell_atlas_coords(low + Vector2i(0, -1)).y == 12)
	d.free()

	var p: Node = load("res://scenes/park.tscn").instantiate()
	fl = p.get_node("Floor")
	w = p.get_node("Walls")
	TileTidy.tidy(fl, w)
	check("park: tidy is idempotent", TileTidy.tidy(fl, w) == 0)
	var h := Vector2i(20, 60)
	w.set_cell(h, 0, Vector2i(3, 7))                      # a hedge base
	TileTidy.tidy(fl, w)
	check("park: hedge face grows above its base", w.get_cell_atlas_coords(h + Vector2i(0, -1)) == Vector2i(posmod(h.x, 4), 6))
	w.erase_cell(h)
	TileTidy.tidy(fl, w)
	check("park: face goes with its base", w.get_cell_source_id(h + Vector2i(0, -1)) == -1)
	var q := Vector2i(30, 70)
	fl.set_cell(q, 0, Vector2i(0, 4))
	fl.set_cell(q + Vector2i(1, 0), 0, Vector2i(0, 4))
	TileTidy.tidy(fl, w)
	check("park: plaza boards checker", fl.get_cell_atlas_coords(q).x != fl.get_cell_atlas_coords(q + Vector2i(1, 0)).x)
	# shared atlases: a dungeon stone wall painted in the park (source 2) builds itself too
	check("park: has the dungeon atlas", TileTidy.source_kit(w.tile_set, 2) == "dungeon")
	var sw := Vector2i(40, 80)
	w.set_cell(sw, 2, Vector2i(1, 11))
	TileTidy.tidy(fl, w)
	check("park: dungeon wall from the shared atlas builds its face + cap", w.get_cell_source_id(sw + Vector2i(0, -2)) == 2
			and w.get_cell_atlas_coords(sw + Vector2i(0, -4)).y == 12)
	p.free()
	var dg: Node = load("res://scenes/dungeon.tscn").instantiate()
	check("dungeon: has the park atlas + its terrains", TileTidy.source_kit((dg.get_node("Floor") as TileMapLayer).tile_set, 2) == "park"
			and (dg.get_node("Floor") as TileMapLayer).tile_set.get_terrain_sets_count() == 1)
	dg.free()
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
