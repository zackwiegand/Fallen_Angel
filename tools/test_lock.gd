extends SceneTree
## Lock-on (L / ;) + eased movement, in the sample dungeon's guardroom (3 gremlins):
## lock picks the nearest, you face it while strafing, a crowd never flips the target, ; cycles, a dead target
## hands over to the next, the last one dying drops the lock; movement eases in and glides to a stop.
##   godot --headless --path . --fixed-fps 60 -s tools/test_lock.gd
var fails: Array[String] = []
var main: Node
var world: LevelRoot
var player: CharacterBody2D

func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog timeout")
		quit(1))
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func speed() -> float:
	return player.ground_velocity.length()

func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/maps/dungeon_rooms.tscn"
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	world = main.get_node("Game/GameViewport/World")
	player = world.get_node("Player")
	check("lock keys bound (L, ;)", InputMap.has_action(&"lock_on") and InputMap.has_action(&"lock_switch"))

	# ---- movement feel: eases in, glides out
	Input.action_press(&"move_right")
	await frames(3)
	var early := speed()
	await frames(30)
	var top := speed()
	check("eases in (%.2f m/s after 3 frames, below walk %.1f)" % [early, player.walk_speed], early > 0.1 and early < player.walk_speed * 0.8)
	check("reaches walk speed (%.2f m/s)" % top, absf(top - player.walk_speed) < 0.05)
	Input.action_release(&"move_right")
	await frames(3)
	var gliding := speed()
	await frames(40)
	check("glides a little after letting go (%.2f m/s after 3 frames)" % gliding, gliding > 0.3)
	check("then stops (%.3f m/s)" % speed(), speed() < 0.02)

	# ---- lock-on in the guardroom
	var guard := world.get_node("Rooms/Guardroom") as Room
	player.global_position = guard.rect().get_center()
	await frames(10)
	var lock: LockOn = player.lock_on
	var foes := world.room_enemies(guard)
	lock.toggle()
	var nearest := Targeting.nearest(self, player.global_position)
	check("L locks the nearest enemy", lock.enabled and lock.target == nearest)
	await frames(30)

	# strafe: move sideways, keep facing the target (within the 8-way snap)
	var side := Vector2(1, 0) if player.screen_to_ground(lock.target.global_position - player.global_position).y > 0.0 else Vector2(-1, 0)
	Input.action_press(&"move_right" if side.x > 0 else &"move_left")
	await frames(20)
	var to_t: Vector2 = player.screen_to_ground(lock.target.global_position - player.global_position).normalized()
	check("strafing still faces the target (dot %.2f)" % player.facing.dot(to_t), player.facing.dot(to_t) > 0.99)
	check("... while moving sideways", absf(player.ground_velocity.normalized().x) > 0.9)
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")

	# crowd on top of the player: the target never flips by itself
	var changes := [0]
	lock.target_changed.connect(func(_t: Node2D) -> void: changes[0] += 1)
	for i in foes.size():
		(foes[i] as Node2D).global_position = player.global_position + Vector2(8, 0).rotated(TAU * i / foes.size())
	for k in 60:
		await physics_frame
		for i in foes.size():                     # they shuffle round the player: nearest keeps changing
			(foes[i] as Node2D).global_position = player.global_position + Vector2(8 + (k + i * 7) % 9, 0).rotated(TAU * i / foes.size() + k * 0.3)
	check("a crowd on top never flips the target (%d changes)" % changes[0], changes[0] == 0)

	# ; cycles through every enemy and back
	var seen := {lock.target: true}
	for i in foes.size() - 1:
		lock.switch()
		seen[lock.target] = true
	check("; cycles through all %d enemies (%d seen)" % [foes.size(), seen.size()], seen.size() == foes.size())
	lock.switch()
	check("... and wraps around", seen.has(lock.target))

	# the target dies -> the nearest living one takes over; last one dies -> lock drops
	var first: Node2D = lock.target
	first.take_damage(999, &"melee", Vector2.RIGHT)
	await frames(2)
	check("dead target hands over to another", lock.enabled and lock.target != first and Targeting.is_valid(lock.target))
	for e in foes:
		if not e.is_dead():
			e.take_damage(999, &"melee", Vector2.RIGHT)
	await frames(2)
	check("last enemy dead: lock released", not lock.enabled and lock.target == null)
	lock.toggle()
	check("L with no enemy around does nothing", not lock.enabled)
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
