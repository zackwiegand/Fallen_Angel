class_name LockMarker
extends Node2D
## Lock-on marker: four pixel corner brackets on the ground around the target's feet (foreshortened like the
## floor), y-sorted just behind the target so its body covers the back brackets. Snaps in on a new target.

const COLOR := Color(1.0, 0.32, 0.25)
const HALF := Vector2(13, 6)          # px: bracket box half size (ground ellipse of a small enemy)
const ARM := 4.0

var target: Node2D:
	set(v):
		target = v
		visible = is_instance_valid(v)
var _pop := 0.0
var _t := 0.0


func pop() -> void:
	_pop = 1.0


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		visible = false
		return
	visible = true
	_t += delta
	_pop = maxf(_pop - delta * 5.0, 0.0)
	global_position = target.global_position.round() - Vector2(0, 0.5)   # sorts just behind the target
	queue_redraw()


func _draw() -> void:
	var grow: float = round(_pop * 6.0) + (1.0 if fmod(_t, 0.8) < 0.4 else 0.0)
	var h := HALF + Vector2(grow, grow * 0.5)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var c := Vector2(sx * h.x, sy * h.y + 0.5)
			draw_line(c, c - Vector2(sx * ARM, 0), Color(0, 0, 0, 0.6), 3.0)
			draw_line(c, c - Vector2(0, sy * ARM * 0.6), Color(0, 0, 0, 0.6), 3.0)
			draw_line(c, c - Vector2(sx * ARM, 0), COLOR, 1.0)
			draw_line(c, c - Vector2(0, sy * ARM * 0.6), COLOR, 1.0)
