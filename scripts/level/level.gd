@tool
class_name LevelRoot
extends Node2D
## A hand-edited map. Everything in it is an ordinary node you can paint, drag, copy and paste
## (see docs/level_editing.md):
##   Floor       TileMapLayer   paint the walkable floor; its cells ARE the walkable area
##   Decals      TileMapLayer   moss, blood, bones... (no collision)
##   Walls       TileMapLayer   walls and pillars (y-sorted); tiles with collision block movement
##   Navigation  NavigationRegion2D, rebuilt from the layers + props (never edit it by hand)
##   Props       dropped scenes from scenes/props/ (dummies, ...); a NavigationObstacle2D in a prop
##               (affect_navigation_mesh on) cuts its footprint out of the navigation
##   Spawns      markers from scenes/level_kit/ (gremlin_spawn, pedal_spawn, ...)
##   Player      the player start
## Navigation is rebaked every time the level loads, so it always matches the map; in the editor press
## "Bake navigation" in the Inspector to preview it (the blue mesh).

const NAV_AGENT_RADIUS := 6.0        # px: paths keep enemies this far off walls and props

@export_tool_button("Bake navigation", "NavigationRegion2D") var bake_button := bake_navigation


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	bake_navigation()
	_fit_camera()


## Rebuilds the Navigation region: floor cells minus colliding wall cells minus prop obstacles.
func bake_navigation() -> void:
	var floor_layer := get_node_or_null(^"Floor") as TileMapLayer
	var walls := get_node_or_null(^"Walls") as TileMapLayer
	var region := get_node_or_null(^"Navigation") as NavigationRegion2D
	if floor_layer == null or region == null:
		push_warning("Level needs Floor and Navigation nodes to bake navigation")
		return
	var geo := NavigationMeshSourceGeometryData2D.new()
	for outline in _cell_runs(floor_layer, func(_c: Vector2i) -> bool: return true):
		geo.add_traversable_outline(outline)
	if walls:
		for outline in _cell_runs(walls, func(c: Vector2i) -> bool:
				var td := walls.get_cell_tile_data(c)
				return td != null and td.get_collision_polygons_count(0) > 0):
			geo.add_obstruction_outline(outline)
	for obstacle: NavigationObstacle2D in find_children("*", "NavigationObstacle2D", true, false):
		if not obstacle.affect_navigation_mesh or obstacle.vertices.size() < 3:
			continue
		var outline := PackedVector2Array()
		for v in obstacle.vertices:
			outline.append(region.to_local(obstacle.to_global(v)))
		geo.add_obstruction_outline(outline)
	var poly := NavigationPolygon.new()
	poly.agent_radius = NAV_AGENT_RADIUS
	NavigationServer2D.bake_from_source_geometry_data(poly, geo)
	region.navigation_polygon = poly


## Outlines (in the Navigation region's space) of horizontal runs of `layer` cells that pass `keep`.
func _cell_runs(layer: TileMapLayer, keep: Callable) -> Array[PackedVector2Array]:
	var region := get_node(^"Navigation") as Node2D
	var size := Vector2(layer.tile_set.tile_size)
	var rows := {}
	for c: Vector2i in layer.get_used_cells():
		if keep.call(c):
			rows.get_or_add(c.y, []).append(c.x)
	var out: Array[PackedVector2Array] = []
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var start: int = xs[0]
		for i in xs.size():
			var last: bool = i == xs.size() - 1
			if last or xs[i + 1] != xs[i] + 1:
				var a := layer.map_to_local(Vector2i(start, y)) - size / 2.0
				var b := layer.map_to_local(Vector2i(xs[i], y)) + size / 2.0
				var pts := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
				for k in pts.size():
					pts[k] = region.to_local(layer.to_global(pts[k]))
				out.append(pts)
				if not last:
					start = xs[i + 1]
	return out


## Keeps the player's camera inside the map (the Walls layer's bounds).
func _fit_camera() -> void:
	var walls := get_node_or_null(^"Walls") as TileMapLayer
	var cam := get_node_or_null(^"Player/Camera2D") as Camera2D
	if walls == null or cam == null:
		return
	var r := walls.get_used_rect()
	var size := walls.tile_set.tile_size
	cam.limit_left = r.position.x * size.x
	cam.limit_top = r.position.y * size.y
	cam.limit_right = r.end.x * size.x
	cam.limit_bottom = r.end.y * size.y
