extends SceneTree
## Headless test: mouse movement (a target point, as a right-click sets it) runs the player there and stops;
## keys override it; RMB / gamepad bindings exist.
##   godot --headless --path . --fixed-fps 60 -s tools/test_mouse_move.gd
var fails: Array[String] = []


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): print("FAIL watchdog: test hung"); quit(99))
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails.append(label)


func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await physics_frame
	var p: CharacterBody2D = main.get_node("Game/GameViewport/World/Player")
	var start := p.global_position
	var target := start + Vector2(-60, 30)                 # left and toward the camera (open floor)
	p._mouse_target = target
	for i in 90:
		await physics_frame
	_check("runs to the clicked point (%.1f px off)" % p.global_position.distance_to(target),
			p.global_position.distance_to(target) < 8.0)
	_check("stops there", p._mouse_target == Vector2.INF and p.rig.playback.get_current_node() == &"idle")
	var g: Vector2 = p.screen_to_ground(target - start).normalized()
	_check("faces the way he went (8-dir)", p.facing.dot(g) > 0.9)
	p._mouse_target = p.global_position + Vector2(-80, 0)
	Input.action_press("move_down")
	await physics_frame
	_check("keys override the mouse target", p._mouse_target == Vector2.INF)
	Input.action_release("move_down")
	_check("RMB moves, not strum", InputMap.action_get_events("move_mouse").any(func(e): return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT)
			and not InputMap.action_get_events("strum").any(func(e): return e is InputEventMouseButton))
	_check("left stick moves", InputMap.action_get_events("move_left").any(func(e): return e is InputEventJoypadMotion))
	print("FAILURES: ", fails.size())
	quit(fails.size())
