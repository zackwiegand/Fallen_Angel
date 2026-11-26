@tool
class_name SpawnMarker
extends Marker2D
## Level-kit spawn point (scenes/level_kit/*.tscn). Gameplay code finds these by group
## (e.g. "gremlin_spawn"); in the editor each draws a labelled ring so it's easy to see and drag.
## Invisible in the game.

@export var label := "SPAWN":
	set(v):
		label = v
		queue_redraw()
@export var color := Color(1, 0.3, 0.3):
	set(v):
		color = v
		queue_redraw()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 20, color, 1.0)
	draw_line(Vector2(-3, 0), Vector2(3, 0), color, 1.0)
	draw_line(Vector2(0, -3), Vector2(0, 3), color, 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(-20, -10), label, HORIZONTAL_ALIGNMENT_CENTER, 40, 8, color)
