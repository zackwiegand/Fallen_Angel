extends SceneTree
## Dash (Shift): distance, untouchable while dashing, cooldown, afterimages, clip.
##   godot --headless --path . --fixed-fps 60 -s tools/test_dash.gd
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
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"   # dungeon layout
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await physics_frame
	var world: Node2D = main.get_node("Game/GameViewport/World")
	if world.has_node("Enemies"):
		world.get_node("Enemies").free()
	var player = world.get_node("Player")
	player.global_position = Vector2(854, 716)              # open floor
	player.facing = Vector2(1, 0)
	for i in 5:
		await physics_frame
	var start: Vector2 = player.global_position
	var ghosts_before := world.get_children().filter(func(n: Node) -> bool: return n is Sprite2D).size()
	player.dash()
	check("dash starts (clip %s)" % player.rig.playback.get_current_node(), player.is_dashing())
	var hp_hit := false
	player.take_damage(5, &"claw", Vector2.LEFT)
	hp_hit = player._hurt_flash > 0.0
	check("untouchable while dashing", not hp_hit)
	player.dash()
	for i in int(player.DASH_S * 60) + 2:
		await physics_frame
	var moved := Ground.dist_m(start, player.global_position)
	check("dash covers ~%.1f m (%.2f m)" % [player.DASH_M, moved], absf(moved - player.DASH_M) < 0.5)
	check("a second press mid-dash doesn't chain", moved < player.DASH_M * 1.5)
	var ghosts := world.get_children().filter(func(n: Node) -> bool: return n is Sprite2D).size() - ghosts_before
	if DisplayServer.get_name() != "headless":             # (headless renders no image to copy)
		check("afterimages left behind (%d)" % ghosts, ghosts >= 3)
	var p2: Vector2 = player.global_position
	player.dash()
	await physics_frame
	check("cooldown: no instant re-dash", not player.is_dashing())
	for i in int(player.DASH_COOLDOWN_S * 60) + 2:
		await physics_frame
	player.dash()
	check("dash again after the cooldown", player.is_dashing())
	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
