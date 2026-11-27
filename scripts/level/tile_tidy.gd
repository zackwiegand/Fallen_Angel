class_name TileTidy
## Keeps hand-painted tiles tidy, so painting is easy: paint any tile of a kind and it lines up.
##   dungeon  floor: any cobble tile re-aligns to its seamless 4x4 block (base / worn / shadow / damaged);
##            walls: paint only a wall's BASE row (bottom, the one with collision) and the face + cap above it
##            build themselves; erase the base and they go too. Caps / faces re-align to the 4-tile pattern.
##   park     plaza boards re-checker; hedges and the fence re-align; paint a hedge base and its face appears.
## Pillars, decals, path terrain and grass are left alone. Idempotent: running it twice changes nothing.

static var _src := 0                         # atlas source the current rules apply to


## The kit of a TileSet source ("dungeon" / "park" / ""), from its atlas texture (decal sheets don't count).
static func source_kit(ts: TileSet, source_id: int) -> String:
	var src := ts.get_source(source_id) as TileSetAtlasSource
	if src == null or src.texture == null:
		return ""
	var tex := src.texture
	if tex is CanvasTexture:                                # lit atlases: diffuse + normal map
		tex = (tex as CanvasTexture).diffuse_texture
	var p := tex.resource_path if tex else ""
	return "park" if p.ends_with("park_tiles.png") else ("dungeon" if p.ends_with("dungeon_tiles.png") else "")


## Tidies the floor and walls of a map, for every tile atlas in its TileSet (a map may use both kits);
## returns the number of cells changed.
static func tidy(floor_layer: TileMapLayer, walls: TileMapLayer) -> int:
	var any := floor_layer if floor_layer else walls
	if any == null or any.tile_set == null:
		return 0
	var ts := any.tile_set
	var n := 0
	for i in ts.get_source_count():
		var id := ts.get_source_id(i)
		_src = id
		match source_kit(ts, id):
			"dungeon":
				n += _dungeon_floor(floor_layer) + _dungeon_walls(walls)
			"park":
				n += _park_floor(floor_layer) + _park_walls(walls)
	return n


static func _put(layer: TileMapLayer, c: Vector2i, atlas: Vector2i) -> int:
	if layer.get_cell_source_id(c) == _src and layer.get_cell_atlas_coords(c) == atlas:
		return 0
	layer.set_cell(c, _src, atlas)
	return 1


static func _m4(v: int) -> int:
	return posmod(v, 4)


# ------------------------------------------------------------------ dungeon
const D_FACE_TOP := 8                        # face rows 8..10, base row 11 (collision)
const D_BASE := 11
const D_CAP := 12                            # caps: 12 back, 13 left side, 14 right side, 15 no collision
const D_WALL_ROWS := 4


static func _dungeon_floor(layer: TileMapLayer) -> int:
	if layer == null:
		return 0
	var n := 0
	for c: Vector2i in layer.get_used_cells():
		if layer.get_cell_source_id(c) != _src:
			continue
		var a := layer.get_cell_atlas_coords(c)
		if a.x < 8 and a.y < 8:                          # one of the four 4x4 cobble blocks
			n += _put(layer, c, Vector2i(a.x / 4 * 4 + _m4(c.x), a.y / 4 * 4 + _m4(c.y)))
	return n


static func _is_wall(layer: TileMapLayer, c: Vector2i) -> bool:
	return layer.get_cell_source_id(c) == _src and layer.get_cell_atlas_coords(c).x < 4 \
			and layer.get_cell_atlas_coords(c).y >= D_FACE_TOP


static func _dungeon_walls(layer: TileMapLayer) -> int:
	if layer == null:
		return 0
	var n := 0
	var cells := layer.get_used_cells()
	# 1. a base with an empty (or face) cell above it is a full wall: build the face + cap above it
	for c: Vector2i in cells:
		if not _is_wall(layer, c) or layer.get_cell_atlas_coords(c).y != D_BASE:
			continue
		var above := c + Vector2i(0, -1)
		if _is_wall(layer, above) and layer.get_cell_atlas_coords(above).y >= D_CAP:
			continue                                     # a low wall: cap right on the base
		if layer.get_cell_source_id(above) != -1 and not _is_wall(layer, above):
			continue                                     # something else is painted there (pillar...)
		for r in range(1, D_WALL_ROWS):
			n += _put(layer, c + Vector2i(0, -r), Vector2i(_m4(c.x), D_BASE - r))
		var cap := c + Vector2i(0, -D_WALL_ROWS)
		if not (_is_wall(layer, cap) and layer.get_cell_atlas_coords(cap).y >= D_CAP):
			n += _put(layer, cap, Vector2i(_m4(c.x), D_CAP))
	# 2. faces without their base below go away (erasing a base erases the wall above it)
	for c: Vector2i in layer.get_used_cells():
		if not _is_wall(layer, c):
			continue
		var row := layer.get_cell_atlas_coords(c).y
		if row >= D_FACE_TOP and row < D_BASE:
			var base := c + Vector2i(0, D_BASE - row)
			if not (_is_wall(layer, base) and layer.get_cell_atlas_coords(base).y == D_BASE):
				layer.erase_cell(c)
				n += 1
	# 3. back caps whose wall is gone go too (low-wall caps sit right on a base and stay)
	var orphans: Array[Vector2i] = []
	for c: Vector2i in layer.get_used_cells():               # find them all first, then erase
		if _is_wall(layer, c) and layer.get_cell_atlas_coords(c).y == D_CAP and not _is_wall(layer, c + Vector2i(0, 1)) \
				and _was_back_wall_cap(layer, c):
			orphans.append(c)
	for c in orphans:
		layer.erase_cell(c)
	n += orphans.size()
	# 4. re-align the 4-tile patterns
	for c: Vector2i in layer.get_used_cells():
		if not _is_wall(layer, c):
			continue
		var row := layer.get_cell_atlas_coords(c).y
		var col := _m4(c.y) if row == 13 or row == 14 else _m4(c.x)
		n += _put(layer, c, Vector2i(col, row))
	return n


## A back-wall cap is one whose neighbours on the row are back-wall caps over faces: if every face under it
## is gone, it was left behind by an erase. Side caps (13/14) and lone caps the user painted on purpose stay
## unless their neighbours show it belonged to a wall.
static func _was_back_wall_cap(layer: TileMapLayer, c: Vector2i) -> bool:
	for dx in [-1, 1]:
		var n := c + Vector2i(dx, 0)
		if not (_is_wall(layer, n) and layer.get_cell_atlas_coords(n).y == D_CAP):
			continue
		var under := n + Vector2i(0, 1)
		if _is_wall(layer, under) and layer.get_cell_atlas_coords(under).y == D_FACE_TOP:
			return true                                  # the neighbour still stands over a wall face
		if not _is_wall(layer, under):
			return true                                  # the neighbour is an orphan too: same erased stretch
	return false


# ------------------------------------------------------------------ park
const P_PLAZA_ROW := 4
const P_HEDGE_TOP := 5
const P_HEDGE_FACE := 6
const P_HEDGE_BASE := 7
const P_FENCE_ROW := 6


static func _park_floor(layer: TileMapLayer) -> int:
	if layer == null:
		return 0
	var n := 0
	for c: Vector2i in layer.get_used_cells():
		if layer.get_cell_source_id(c) != _src:
			continue
		var a := layer.get_cell_atlas_coords(c)
		if a.y == P_PLAZA_ROW and a.x < 4:                  # checker boards: red / cream by (x + y), keep worn
			n += _put(layer, c, Vector2i(posmod(c.x + c.y, 2) + (2 if a.x >= 2 else 0), P_PLAZA_ROW))
	return n


static func _park_walls(layer: TileMapLayer) -> int:
	if layer == null:
		return 0
	var n := 0
	for c: Vector2i in layer.get_used_cells():               # a hedge base grows its face above it
		if layer.get_cell_source_id(c) == _src and layer.get_cell_atlas_coords(c).y == P_HEDGE_BASE \
				and layer.get_cell_atlas_coords(c).x < 4 and layer.get_cell_source_id(c + Vector2i(0, -1)) == -1:
			n += _put(layer, c + Vector2i(0, -1), Vector2i(_m4(c.x), P_HEDGE_FACE))
	for c: Vector2i in layer.get_used_cells():
		if layer.get_cell_source_id(c) != _src:
			continue
		var a := layer.get_cell_atlas_coords(c)
		if a.y == P_HEDGE_FACE and a.x < 4:
			var below := c + Vector2i(0, 1)
			var has_base := layer.get_cell_source_id(below) == _src and layer.get_cell_atlas_coords(below).y == P_HEDGE_BASE \
					and layer.get_cell_atlas_coords(below).x < 4
			if not has_base:                                 # face without its base: erased with it
				layer.erase_cell(c)
				n += 1
				continue
			n += _put(layer, c, Vector2i(_m4(c.x), a.y))
		elif (a.y == P_HEDGE_TOP or a.y == P_HEDGE_BASE) and a.x < 4:
			n += _put(layer, c, Vector2i(_m4(c.x), a.y))
		elif a.y == P_FENCE_ROW and a.x >= 4:
			n += _put(layer, c, Vector2i(4 + _m4(c.x), a.y))
	return n
