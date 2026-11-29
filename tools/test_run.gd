extends SceneTree
## Headless test: one gait. Any press runs at move_speed with the run clip, release idles, a quick stop keeps
## the stride phase, an action stops the run and holding through it resumes.
##   godot --headless --path . -s tools/test_run.gd
const Player := preload("res://scripts/player.gd")

var fails: Array[String] = []
var p: CharacterBody2D
var rig: RockerRig


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func(): print("FAIL watchdog: test hung"); quit(99))
	_run.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails.append(label)


## Real input events, so the taps go through _unhandled_input like the keyboard.
func _key(action: StringName, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _speed() -> float:
	return Player.screen_to_ground(p.velocity).length() * Player.METRES_PER_PX


## How far the left boot is ahead of the right (m, skeleton space; the model faces +Z).
func _foot_lead() -> float:
	var sk := rig.skeleton
	var l := sk.get_bone_global_pose(sk.find_bone("foot.L")).origin
	var r := sk.get_bone_global_pose(sk.find_bone("foot.R")).origin
	return l.z - r.z


func _stop() -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		_key(a, false)
	await _wait(0.45)


func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"   # dungeon layout
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(0.3)
	p = main.get_node("Game/GameViewport/World/Player")
	rig = p.rig

	# any press: run at move_speed (left, then down: away from the dungeon's portal by the start)
	_key(&"move_left", true)
	await _wait(0.3)
	_check("press runs at move_speed (%.2f m/s)" % _speed(), absf(_speed() - p.move_speed) < 0.05)
	_check("run clip", rig.playback.get_current_node() == &"run")
	_key(&"move_down", true)
	await _wait(0.1)
	_key(&"move_left", false)
	await _wait(0.2)
	_check("direction change keeps running (%.2f m/s)" % _speed(), rig.playback.get_current_node() == &"run" and absf(_speed() - p.move_speed) < 0.05)
	await _stop()
	_check("idle after release", rig.playback.get_current_node() == &"idle")

	# a quick stop (< GAIT_MEMORY) keeps the stride: the same foot is forward before and after
	_key(&"move_down", true)
	await _wait(0.3)
	for target: float in [0.45, 0.95]:
		while absf(rig.gait_phase() - target) > 0.04:
			await process_frame
		var before := _foot_lead()
		_key(&"move_down", false)
		await _wait(0.06)
		_key(&"move_down", true)
		for i in 4:
			await process_frame
		var after := _foot_lead()
		_check("quick stop keeps the stride at phase %.2f (lead %+.2f -> %+.2f m)" % [target, before, after],
				signf(before) == signf(after) and absf(after) > 0.1)
	await _stop()

	# an action from a run stops the character; holding the direction resumes the run afterwards
	_key(&"move_left", true)
	await _wait(0.3)
	rig.play_action(&"swing")
	await _wait(0.3)
	_check("swing from run stops movement (eased: slows to a stop)", rig.playback.get_current_node() == &"swing" and p.velocity.length() < 1.0)
	await _wait(1.6)
	_check("holding through the swing resumes running", rig.playback.get_current_node() == &"run" and absf(_speed() - p.move_speed) < 0.05)
	await _stop()

	print("FAILURES: ", fails.size())
	quit(fails.size())
