class_name BuckRig
extends EnemyRig
## Buck's sprite: assets/enemies/buck/buck.glb (blender/enemies/buck.py; a giant: bucket top ~8.2 m, 3.4x the
## rocker, built big in 3D) rendered by EnemyRig on a 256 px canvas at the same pixel scale (no mixels).

const SHADOW_RADIUS := 30.0


func _init() -> void:
	scene = preload("res://assets/enemies/buck/buck.glb")
	canvas_px = 256
	cam_target_y = 3.5
	looping = [&"idle", &"shred"]
	holds = []


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a) * sin(PlayerScript.ELEVATION)) * SHADOW_RADIUS)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
