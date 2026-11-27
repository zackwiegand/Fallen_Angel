extends SceneTree
## Headless tests for the Clucks (hens / roosters): calm pecking, noticing, the flying kick (hits a player
## who stands still, misses one who steps aside), turn-taking, death and respawn.
##   godot --headless --path . --fixed-fps 60 -s tools/test_chicken.gd
var fails: Array[String] = []
var main: Node
var world: Node2D
var player: CharacterBody2D

const HEN := preload("res://scenes/enemies/hen.tscn")
const ROOSTER := preload("res://scenes/enemies/rooster.tscn")
const OPEN := Vector2(500, 520)         # open floor strip below the dummies

func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails.append(label)

func _initialize() -> void:
	create_timer(240.0).timeout.connect(func(): print("FAIL watchdog: test hung"); quit(99))
	_run.call_deferred()

func frames(sec: float) -> void:
	for i in int(sec * 60.0):
		await physics_frame

func off(gx_m: float, gy_m: float) -> Vector2:
	return Ground.to_screen(Vector2(gx_m, gy_m) / Ground.METRES_PER_PX)

func spawn(scene: PackedScene, at: Vector2, face := Vector2(0, -1)) -> Chicken:
	var c: Chicken = scene.instantiate()
	c.spawn_point = at
	c.position = at
	world.add_child(c)
	c.facing = face
	return c

func clear() -> void:
	for n in world.get_children():
		if n is Chicken:
			n.free()
	AttackTokens.reset()
	player._knockback = Vector2.ZERO
	player._hurt_flash = 0.0

## Wait until the chicken's brain reaches `state_path` (e.g. "combat/kick"), up to `sec`.
func wait_state(c: Chicken, state_path: String, sec: float) -> bool:
	for i in int(sec * 60.0):
		if c.brain.path() == state_path:
			return true
		await physics_frame
	return false

func _run() -> void:
	load("res://scripts/main.gd").level_path = "res://scenes/dungeon.tscn"   # dungeon layout
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await frames(0.3)
	world = main.get_node("Game/GameViewport/World")
	player = world.get_node("Player")
	if world.has_node("Enemies"):
		world.get_node("Enemies").free()

	# --- both variants load, share clips
	clear()
	player.position = OPEN + off(9, 0)
	var hen := spawn(HEN, OPEN)
	var rooster := spawn(ROOSTER, OPEN + off(-2, 0))
	await frames(0.2)
	for c: Chicken in [hen, rooster]:
		var ap := c.rig.anim_player
		check("%s has every clip" % c.variant, [&"idle", &"walk", &"run", &"peck", &"crow", &"kick", &"hit", &"death"]
				.all(func(a: StringName) -> bool: return ap.has_animation(a)))
	check("kick clip covers launch + land", hen.rig.anim_length(&"kick") >= ChickenRig.KICK_LAND)

	# --- calm: far, quiet player -> stays calm near its spawn
	player.position = OPEN + off(12, -6)
	await frames(4.0)
	check("calm: hen stays calm (%s)" % hen.brain.path(), hen.brain.path().begins_with("calm"))
	check("calm: wanders near its spawn", Ground.dist_m(hen.global_position, hen.spawn_point) < Chicken.WANDER_RADIUS_M + 0.6)

	# --- player stands still in front: notice -> kick -> hit
	clear()
	var c := spawn(HEN, OPEN, Vector2(1, 0))
	player.position = OPEN + off(2.5, 0)
	var kicked := await wait_state(c, "combat/kick", 4.0)
	check("notices and starts a kick", kicked)
	await frames(1.2)
	check("standing still: the kick hits", c.kicks_landed == 1)
	check("after the kick: recovers / backs off (%s)" % c.brain.path(), c.brain.path() in ["combat/back_off", "combat/engage", "combat/circle", "combat/kick"])

	# --- dodge: step out of the line right after launch -> no hit
	clear()
	c = spawn(ROOSTER, OPEN, Vector2(1, 0))
	player.position = OPEN + off(2.5, 0)
	await wait_state(c, "combat/kick", 4.0)
	var launched := false
	for i in 60:
		await physics_frame
		if c.flight_mps > 0.0:
			launched = true
			break
	check("kick launches", launched)
	var start := c.global_position
	player.position += off(0, 1.6)          # sidestep
	await frames(0.6)
	check("sidestep: the kick misses", c.kicks_landed == 0)
	check("the kick carried it forward (%.2f m)" % Ground.dist_m(start, c.global_position),
			Ground.dist_m(start, c.global_position) > 1.5)

	# --- a flock takes turns (melee tokens: 2)
	clear()
	player.position = OPEN + off(0, 0)
	var flock: Array[Chicken] = []
	for i in 4:
		flock.append(spawn(HEN if i % 2 == 0 else ROOSTER, OPEN + off(2.4, 0).rotated(TAU * i / 4.0), Vector2(-1, 0)))
	var most := 0
	for i in int(5.0 * 60):
		await physics_frame
		player._hurt_flash = 0.0
		var n := flock.filter(func(f: Chicken) -> bool: return f.brain.path() == "combat/kick").size()
		most = maxi(most, n)
	check("flock: at most 2 kick at once (max %d)" % most, most >= 1 and most <= 2)

	# --- death + respawn
	clear()
	c = spawn(HEN, OPEN, Vector2(1, 0))
	player.position = OPEN + off(6, 0)
	await frames(0.2)
	c.take_damage(Chicken.MAX_HP, &"melee", Vector2(1, 0))
	await frames(0.1)
	check("dies at 0 hp", c.is_dead())
	await frames(Chicken.RESPAWN_S + 0.3)
	check("respawns at its spawn with full hp", not c.is_dead() and c.hp == Chicken.MAX_HP
			and c.global_position.distance_to(c.spawn_point) < 2.0)

	# --- sounds exist
	check("cluck + crow synthesized", Chicken._clucks.size() == 4 and Chicken._crow_stream != null
			and Chicken._crow_stream.data.size() > SfxSynth.RATE)

	print("ALL PASS" if fails.is_empty() else "FAILURES: %d" % fails.size())
	quit(fails.size())
