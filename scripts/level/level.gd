@tool
class_name LevelRoot
extends Node2D
## A hand-edited map. Everything in it is an ordinary node you can paint, drag, copy and paste
## (see docs/level_editing.md):
##   Floor       TileMapLayer   paint the walkable floor; its cells ARE the walkable area
##   Decals      TileMapLayer   moss, blood, bones... (no collision)
##   Walls       TileMapLayer   walls and pillars (y-sorted); tiles with collision block movement
##   Navigation  NavigationRegion2D, rebuilt from the layers + props (never edit it by hand)
##   Props       dropped scenes from scenes/props/ (dummies, ...); a prop that is a StaticBody2D has its
##               collision shapes cut out of the navigation (no extra nodes needed)
##   Spawns      markers from scenes/level_kit/ (gremlin_spawn / enemy_spawn, pedal_spawn, ...)
##   Player      the player start
## Navigation is rebaked every time the level loads, so it always matches the map; in the editor press
## "Bake navigation" in the Inspector to preview it (the blue mesh).

const NAV_AGENT_RADIUS := 6.0        # px: paths keep enemies this far off walls and props

@export_tool_button("Bake navigation", "NavigationRegion2D") var bake_button := bake_navigation
## Editor: after every paint stroke, line tiles up and build walls from their base row (see TileTidy).
@export var auto_tidy := true
@export_tool_button("Tidy tiles", "TileMapLayer") var tidy_button := tidy_tiles

var _tidy_queued := false


func _ready() -> void:
	if Engine.is_editor_hint():
		for n in [^"Floor", ^"Walls"]:
			var layer := get_node_or_null(n) as TileMapLayer
			if layer and not layer.changed.is_connected(_on_tiles_changed):
				layer.changed.connect(_on_tiles_changed)
		return
	bake_navigation()
	_fit_camera()


func _on_tiles_changed() -> void:
	if auto_tidy and not _tidy_queued:
		_tidy_queued = true
		tidy_tiles.call_deferred()


## Lines painted tiles up (cobble blocks, wall / hedge patterns, plaza checker) and builds walls from their base.
func tidy_tiles() -> void:
	var n := TileTidy.tidy(get_node_or_null(^"Floor") as TileMapLayer, get_node_or_null(^"Walls") as TileMapLayer)
	_tidy_queued = false                                 # after: our own edits fired `changed` again
	if n > 0 and not Engine.is_editor_hint():
		print("tidied %d tiles" % n)


## Rebuilds the Navigation region: floor cells minus colliding wall cells minus static props' shapes.
## (Props don't use NavigationObstacle2D: one inside an instanced prop crashed the 4.7.2 editor.)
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
	var props := get_node_or_null(^"Props")
	if props:
		for body: StaticBody2D in props.find_children("*", "StaticBody2D", true, false):
			for shape: CollisionShape2D in body.find_children("*", "CollisionShape2D", false, false):
				if shape.disabled:
					continue
				var outline := _shape_outline(shape)
				if outline.size() >= 3:
					for k in outline.size():
						outline[k] = region.to_local(shape.to_global(outline[k]))
					geo.add_obstruction_outline(outline)
	var poly := NavigationPolygon.new()
	poly.agent_radius = NAV_AGENT_RADIUS
	NavigationServer2D.bake_from_source_geometry_data(poly, geo)
	region.navigation_polygon = poly


## A collision shape's outline in its own local space (circles / capsules as 12-gons).
static func _shape_outline(node: CollisionShape2D) -> PackedVector2Array:
	var out := PackedVector2Array()
	var shape := node.shape
	if shape is CircleShape2D:
		for i in 12:
			out.append(Vector2.from_angle(TAU * i / 12.0) * shape.radius)
	elif shape is RectangleShape2D:
		var h: Vector2 = shape.size / 2.0
		out = PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)])
	elif shape is CapsuleShape2D:
		var r: float = shape.radius
		var half: float = maxf(shape.height / 2.0 - r, 0.0)
		for i in 12:
			var a := TAU * i / 12.0
			out.append(Vector2.from_angle(a) * r + Vector2(0, half if sin(a) > 0.0 else -half))
	elif shape is ConvexPolygonShape2D:
		out = shape.points
	return out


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
