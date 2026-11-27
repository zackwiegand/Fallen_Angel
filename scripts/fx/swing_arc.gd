class_name SwingArc
extends Node2D
## The guitar swing's hitbox made visible: a crescent that sweeps across exactly the area the swing hits
## (player.SWING_REACH metres, within the SWING_ARC_DOT cone) on the ground plane, drawn at waist height,
## with a bright leading edge and sparks flying off it. Hard pixel tones, no smooth gradients.

const SWEEP_S := 0.06             # the edge crosses the arc this fast
const HOLD_S := 0.08              # the whole hitbox stays lit a moment
const FADE_S := 0.18              # then the band fades
const INNER_M := 0.3              # the band starts this far from the body
const LIFT_M := 0.85              # drawn at about the guitar's height
const STEPS := 14
const TONES := [Color(0.35, 0.55, 0.95, 0.7), Color(0.75, 0.92, 1.0, 0.85), Color(1, 1, 1, 0.95)]

var facing := Vector2(0, -1)      # ground direction (x right, y away from the camera)
var reach := 2.0
var half_angle := 1.27
var _t := 0.0
var _sparks: Array = []           # [pos, vel, life]


static func spawn(parent: Node, at: Node2D, facing_dir: Vector2, reach_m: float, cone_dot: float) -> SwingArc:
	var a := SwingArc.new()
	a.facing = facing_dir.normalized()
	a.reach = reach_m
	a.half_angle = acos(clampf(cone_dot, -1.0, 1.0))
	a.global_position = at.global_position
	a.z_index = 1
	parent.add_child(a)
	return a


func _process(delta: float) -> void:
	_t += delta
	var lead := _angle_at(_t)
	if _t < SWEEP_S:                                     # sparks off the leading edge's tip
		for i in 2:
			var p := _point(lead, reach * randf_range(0.7, 1.0))
			var out := (p - _point(lead, reach * 0.5)).normalized()
			_sparks.append([p, (out * randf_range(40, 110)).rotated(randf_range(-0.6, 0.6)), randf_range(0.12, 0.25)])
	for s in _sparks:
		s[0] += s[1] * delta
		s[1] *= 0.86
		s[2] -= delta
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] > 0.0)
	if _t > SWEEP_S + HOLD_S + FADE_S and _sparks.is_empty():
		queue_free()
	queue_redraw()


## The sweep goes from one side of the cone to the other (right to left, like the swing).
func _angle_at(t: float) -> float:
	var u := clampf(t / SWEEP_S, 0.0, 1.0)
	u = 1.0 - pow(1.0 - u, 2.0)                          # fast start, settles at the end
	return lerpf(half_angle, -half_angle, u)


## Screen offset (px, relative to the player's feet) of the ground point at angle `a` from facing, `r` metres out.
func _point(a: float, r: float) -> Vector2:
	var g := facing.rotated(-a) * r
	var e: float = ModelView.PlayerScript.ELEVATION
	var mpp: float = ModelView.PlayerScript.METRES_PER_PX
	return (Vector2(g.x, -g.y * sin(e)) / mpp + Vector2(0, -LIFT_M * cos(e) / mpp)).round()


func _draw() -> void:
	var fade := 1.0 - clampf((_t - SWEEP_S - HOLD_S) / FADE_S, 0.0, 1.0)
	if fade > 0.0:
		var lead := _angle_at(_t)
		var span := half_angle - lead                    # swept so far
		for i in STEPS:
			var a0 := half_angle - span * float(i) / STEPS
			var a1 := half_angle - span * float(i + 1) / STEPS
			var k := float(i + 1) / STEPS                # 1 = at the leading edge
			var tone: Color = TONES[mini(int(k * TONES.size()), TONES.size() - 1)]
			var outer := reach
			var pts := PackedVector2Array([_point(a0, INNER_M), _point(a0, outer), _point(a1, outer), _point(a1, INNER_M)])
			draw_colored_polygon(pts, Color(tone, tone.a * fade))
		var rim := PackedVector2Array()                   # the reach: a crisp white rim along the arc
		for i in STEPS + 1:
			rim.append(_point(half_angle - span * float(i) / STEPS, reach))
		if rim.size() > 1:
			draw_polyline(rim, Color(1, 1, 1, fade), 1.0)
		if _t < SWEEP_S + 0.05:                          # the bright edge itself
			draw_line(_point(lead, INNER_M), _point(lead, reach * 1.05), Color(1, 1, 1, fade), 2.0)
	for s in _sparks:
		var c := Color(1, 1, 0.85) if s[2] > 0.1 else Color(0.7, 0.9, 1.0)
		draw_rect(Rect2((s[0] as Vector2).round(), Vector2(2, 2) if s[2] > 0.12 else Vector2.ONE), c)
