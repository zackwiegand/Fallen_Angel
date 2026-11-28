@tool
class_name Room
extends Node2D
## One room of a map (Gungeon-style). Everything that belongs to it is inside it, so copy-paste (Cmd+D) gives
## a complete second room:
##   Floor / Decals / Walls   its own TileMapLayers (painted like a map's; they tidy themselves)
##   Props                    its props / booths / decor
##   Spawns                   its enemy markers (enemies wake when you enter; no respawn: a cleared room stays clear)
##   Doors                    Door nodes in the wall gaps (sealed when no floor lies beyond them)
## The room's rectangle (origin = top-left, `size_cells` x 16 px) is what the camera frames: it always fits the
## screen (the zoom adapts; `boss` rooms zoom out further). Enemies inside lock the doors until they're dead.
## Corridors are rooms too (kind = corridor: never lock, camera frames them like a room).

const T := 16
const GROUP := &"rooms"

@export var size_cells := Vector2i(32, 20):
	set(v):
		size_cells = v
		queue_redraw()
## Boss rooms zoom further out (more room to see the boss's scale).
@export var boss := false:
	set(v):
		boss = v
		queue_redraw()
@export_enum("room", "corridor") var kind := "room":
	set(v):
		kind = v
		queue_redraw()
## Darkness inside this room (alpha 0 = use the map's LevelRoot.ambient).
@export var ambient := Color(0, 0, 0, 0)
## Close the doors while enemies inside are alive.
@export var lock_doors := true
## Editor: line tiles up after each paint stroke (see TileTidy).
@export var auto_tidy := true

var _tidy_queued := false


func _ready() -> void:
	add_to_group(GROUP)
	y_sort_enabled = true
	if Engine.is_editor_hint():
		for n in [^"Floor", ^"Walls"]:
			var layer := get_node_or_null(n) as TileMapLayer
			if layer and not layer.changed.is_connected(_on_tiles_changed):
				layer.changed.connect(_on_tiles_changed)


func _on_tiles_changed() -> void:
	if auto_tidy and not _tidy_queued:
		_tidy_queued = true
		_tidy.call_deferred()


func _tidy() -> void:
	TileTidy.tidy(get_node_or_null(^"Floor") as TileMapLayer, get_node_or_null(^"Walls") as TileMapLayer)
	_tidy_queued = false


## The room's rectangle in global (world) px.
func rect() -> Rect2:
	return Rect2(global_position, Vector2(size_cells * T))


func contains(p: Vector2) -> bool:
	return rect().has_point(p)


## The room inside its doorways: rect() minus the wall band on each side that has a door (up to the door's
## inner edge). You've only entered a room once you're past its doorway (camera switch, doors lock).
func interior() -> Rect2:
	var a := global_position
	var b := global_position + Vector2(size_cells * T)
	for d in doors():
		var p := d.global_position
		match d.side:
			"north": a.y = maxf(a.y, p.y + T / 2.0)
			"south": b.y = minf(b.y, p.y - T / 2.0)
			"west": a.x = maxf(a.x, p.x + T / 2.0)
			"east": b.x = minf(b.x, p.x - T / 2.0)
	return Rect2(a, b - a)


func doors() -> Array[Door]:
	var out: Array[Door] = []
	for d in find_children("*", "Door", true, false):
		out.append(d as Door)
	return out


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(1.0, 0.35, 0.3) if boss else (Color(0.5, 0.8, 1.0) if kind == "corridor" else Color(1.0, 0.85, 0.3))
	var r := Rect2(Vector2.ZERO, Vector2(size_cells * T))
	draw_rect(r, Color(c, 0.9), false, 2.0)
	var label := "%s%s  %dx%d" % ["BOSS " if boss else "", String(name), size_cells.x, size_cells.y]
	draw_string(ThemeDB.fallback_font, Vector2(4, -4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
