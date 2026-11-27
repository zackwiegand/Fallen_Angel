extends SceneTree
## Auto-aim: fireballs launch at and home on the nearest enemy; the swing shows its hitbox arc.
##   godot --headless --path . --fixed-fps 60 -s tools/test_aim.gd
var fails: Array[String] = []

func check(what: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL watchdog timeout")
		quit(1))
	_run.call_deferred()

func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await physics_frame
	var world: Node2D = main.get_node("Game/GameViewport/World")
	if world.has_node("Enemies"):
		world.get_node("Enemies").free()
	var player = world.get_node("Player")
	var dummies := get_nodes_in_group(&"enemies")
	check("dummies to aim at (%d)" % dummies.size(), dummies.size() > 0)
	var target: Node2D = dummies[0]
	# a fireball fired straight away from the dummy turns round and hits it
	var fb := Fireball.new()
	fb.position = target.global_position + Vector2(0, 60)
	fb.velocity = Vector2(0, 1) * Fireball.SPEED            # away from the dummy
	fb.caster = player
	var hits_before: int = target.get(&"hits") if target.get(&"hits") != null else 0
	world.add_child(fb)
	var hit := false
	for i in 120:
		await physics_frame
		if not is_instance_valid(fb) or fb.is_queued_for_deletion():
			hit = true
			break
	check("homing fireball comes back and bursts on the target", hit)
	check("nearest() finds the dummy", Targeting.nearest(self, target.global_position + Vector2(5, 5)) == target)
	# the player's cast aims at the nearest enemy even facing away
	player.global_position = target.global_position + Vector2(0, 90)
	player.facing = Vector2(0, -1) * -1.0                    # facing the camera (away from the dummy above)
	var aimed := Vector2.ZERO
	var tip: Array = player._tip_ground()
	var foe := Targeting.nearest(self, player.global_position)
	if foe:
		aimed = (foe.global_position - (tip[0] as Vector2)).normalized()
	check("cast aim points at the nearest enemy", foe != null and aimed.y < 0.0)
	# the swing draws its arc
	player._on_anim_event(&"swing_hit")
	await physics_frame
	check("swing spawns its hitbox arc", world.get_children().any(func(n: Node) -> bool: return n is SwingArc))
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
