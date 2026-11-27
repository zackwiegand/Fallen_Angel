class_name BuckRig
extends EnemyRig
## Buck's sprite: assets/enemies/buck/buck.glb (blender/enemies/buck.py; bucket top ~3.05 m, 1.3x the rocker)
## rendered by EnemyRig on a 128 px canvas like the rocker's.

const SHADOW_RADIUS := 12.0


func _init() -> void:
	scene = preload("res://assets/enemies/buck/buck.glb")
	canvas_px = 128
	cam_target_y = 1.5
	looping = [&"idle", &"shred"]
	holds = []


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a) * sin(PlayerScript.ELEVATION)) * SHADOW_RADIUS)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
