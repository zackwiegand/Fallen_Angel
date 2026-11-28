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
##   Rooms       optional Room nodes (Gungeon-style): each owns its own Floor / Decals / Walls / Props / Spawns /
##               Doors; the camera frames the room you're in, its enemies wake when you enter, doors lock till
##               they're dead. A map may be all rooms (its own Floor can then stay empty).
## Navigation is rebaked every time the level loads, so it always matches the map; in the editor press
## "Bake navigation" in the Inspector to preview it (the blue mesh).

const NAV_AGENT_RADIUS := 6.0        # px: paths keep enemies this far off walls and props

@export_tool_button("Bake navigation", "NavigationRegion2D") var bake_button := bake_navigation
## How dark the map is outside its lights (white = no darkening). Rooms can override it (Room.ambient).
@export var ambient := Color(1, 1, 1)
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
	_vary_floors()
	if ambient != Color(1, 1, 1):
		LightKit.ambient(self, ambient)
	_rooms.assign(find_children("*", "Room", true, false))
	for r in _rooms:
		for d in r.doors():
			d.check_sealed(self)


## Faint world-fixed light / dark patches on every Floor layer (shaders/floor_variation.gdshader), so the
## repeating tiles don't read as a grid. Runtime only: the editor shows the plain tiles.
func _vary_floors() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 2
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR_VARIATION
	mat.set_shader_parameter(&"patches", tex)
	for layer in find_children("Floor", "TileMapLayer", true, false):
		if (layer as TileMapLayer).material == null:
			(layer as TileMapLayer).material = mat

const FLOOR_VARIATION := preload("res://shaders/floor_variation.gdshader")


# ------------------------------------------------------------------ rooms (runtime)
## The player walked into another room (main.gd frames it: camera limits + zoom).
signal room_entered(room: Room)

const LOCK_INSET_PX := 24.0          # doors lock once the player is this far past the doorways (body + guitar clear)

var current_room: Room
var _rooms: Array[Room] = []
var _rooms_ready := false


func rooms() -> Array[Room]:
	return _rooms


func room_at(p: Vector2) -> Room:
	if current_room and current_room.contains(p):
		return current_room
	for r in _rooms:
		if r.contains(p):
			return r
	return null


## The room whose interior (past its doorways) holds `p`; null while in a doorway, so the current room
## stays framed until the player has crossed the threshold.
func room_inside(p: Vector2) -> Room:
	for r in _rooms:
		if r.interior().has_point(p):
			return r
	return null


## Enemies whose spawn point lies in `room` (alive or not).
func room_enemies(room: Room) -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group(&"enemies") + get_tree().get_nodes_in_group(&"dead_enemies"):
		if e.get(&"spawn_point") != null and room.contains(e.spawn_point) and not out.has(e):
			out.append(e)
	return out


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _rooms.is_empty():
		return
	if not _rooms_ready:                 # enemies spawn deferred: set them up on the first frame they exist
		_rooms_ready = _setup_room_enemies()
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if player == null:
		return
	var r := room_at(player.global_position) if current_room == null else room_inside(player.global_position)
	if r and r != current_room:
		_enter(r)
	if current_room == null:
		return
	var alive := 0
	for e in room_enemies(current_room):
		if e.has_method(&"is_dead") and not e.is_dead():
			alive += 1
	var inside := current_room.interior().grow(-LOCK_INSET_PX).has_point(player.global_position)
	var lock := current_room.kind == "room" and current_room.lock_doors and alive > 0
	for d in current_room.doors():
		if lock and inside and not d.closed:
			d.set_closed(true)
		elif not lock and d.closed:
			d.set_closed(false)


func _setup_room_enemies() -> bool:
	var spawner := get_node_or_null(^"Enemies")
	if spawner == null or spawner.get_child_count() == 0 and not get_tree().get_nodes_in_group(&"enemy_spawn").is_empty():
		return false
	for e in get_tree().get_nodes_in_group(&"enemies"):
		if e.get(&"spawn_point") == null:
			continue
		for r in _rooms:
			if r.contains(e.spawn_point):
				e.respawns = false           # a cleared room stays cleared
				e.process_mode = Node.PROCESS_MODE_INHERIT if r == current_room else Node.PROCESS_MODE_DISABLED
	return true


func _enter(r: Room) -> void:
	current_room = r
	var want := r.ambient if r.ambient.a > 0.0 else ambient
	var cm := get_node_or_null(^"Ambient") as CanvasModulate
	if cm == null and want != Color(1, 1, 1):
		cm = LightKit.ambient(self, Color(1, 1, 1))
	if cm:
		create_tween().tween_property(cm, ^"color", Color(want, 1.0), 0.3)
	for room in _rooms:                      # enemies sleep outside the room you're in
		for e in room_enemies(room):
			e.process_mode = Node.PROCESS_MODE_INHERIT if room == r else Node.PROCESS_MODE_DISABLED
	room_entered.emit(r)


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
	var region := get_node_or_null(^"Navigation") as NavigationRegion2D
	if region == null:
		push_warning("Level needs a Navigation node to bake navigation")
		return
	var geo := NavigationMeshSourceGeometryData2D.new()
	for floor_layer: TileMapLayer in _layers(&"Floor"):        # the map's own + every room's
		for outline in _cell_runs(floor_layer, func(_c: Vector2i) -> bool: return true):
			geo.add_traversable_outline(outline)
	for walls: TileMapLayer in _layers(&"Walls"):
		for outline in _cell_runs(walls, func(c: Vector2i) -> bool:
				var td := walls.get_cell_tile_data(c)
				return td != null and td.get_collision_polygons_count(0) > 0):
			geo.add_obstruction_outline(outline)
	var prop_groups: Array[Node] = []
	prop_groups.assign(find_children("Props", "", true, false))
	for props in prop_groups:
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


## Every TileMapLayer called `layer_name` in the map (its own and the rooms').
func _layers(layer_name: StringName) -> Array[TileMapLayer]:
	var out: Array[TileMapLayer] = []
	for n in find_children(String(layer_name), "TileMapLayer", true, false):
		out.append(n as TileMapLayer)
	return out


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
