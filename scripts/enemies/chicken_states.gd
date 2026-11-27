class_name ChickenStates
## A Cluck's brain (HFSM, same building blocks as GremlinStates).
##
##   calm          idle / peck <-> wander round the spawn, clucking
##   investigate   suspicious: walk to the noise / glimpse, look around
##   combat        alert_pause (crow "!") -> engage, which picks:
##                   kick      windup (aim follows) -> launch: flies along the locked line -> land -> recover
##                   back_off  after a kick
##                   circle    no token / cooldown: strut round the player at a distance
##   search        lost sight -> return home -> calm
##   hurt / dead   interrupts (forced by Chicken.take_damage)


static func build(c: Chicken) -> StateMachine:
	var m := StateMachine.new(c)
	var calm: AIState = m.add(&"calm", Composite.new())
	calm.sub = m.make_sub()
	calm.sub.add(&"idle", Idle.new())
	calm.sub.add(&"wander", Wander.new())
	(calm as Composite).initial = &"idle"
	(calm as Composite).guard = ChickenStates._calm_guard
	m.add(&"investigate", Investigate.new())
	var combat: AIState = m.add(&"combat", Combat.new())
	combat.sub = m.make_sub()
	combat.sub.add(&"alert_pause", AlertPause.new())
	combat.sub.add(&"engage", Engage.new())
	combat.sub.add(&"kick", Kick.new())
	combat.sub.add(&"back_off", BackOff.new())
	combat.sub.add(&"circle", Circle.new())
	m.add(&"search", Search.new())
	m.add(&"return", Return.new())
	m.add(&"hurt", Hurt.new())
	m.add(&"dead", Dead.new())
	return m


static func _calm_guard(c: Chicken) -> StringName:
	var p := c.perception
	if p.is_alert():
		return &"combat"
	if p.level() == Perception.Level.SUSPICIOUS and p.has_last_known:
		if p.can_see:
			c.face_toward(p.last_known)
		else:
			return &"investigate"
	return &""


class CState extends AIState:
	var c: Chicken:
		get: return agent as Chicken


class Composite extends CState:
	var initial: StringName
	var guard: Callable

	func enter() -> void:
		sub.start(initial)

	func update(_delta: float) -> StringName:
		return guard.call(c) if guard.is_valid() else &""


# ================================================================== calm
class Idle extends CState:
	var _dur := 0.0
	var _peck := false

	func enter() -> void:
		_peck = c.rng.randf() < Chicken.PECK_CHANCE
		if _peck:
			c.play(&"peck")
			_dur = c.rig.anim_length(&"peck") * c.rng.randi_range(1, 3)
		else:
			c.play(&"idle")
			_dur = c.rng.randf_range(Chicken.WANDER_PAUSE_S.x, Chicken.WANDER_PAUSE_S.y)

	func on_event(event: StringName) -> void:
		if event == &"peck" and _peck and elapsed() + 0.5 < _dur:
			c.play(&"peck")                         # peck, peck, peck

	func update(_delta: float) -> StringName:
		return &"wander" if elapsed() >= _dur else &""


class Wander extends CState:
	const TIMEOUT_S := 5.0
	var _goal := Vector2.ZERO

	func enter() -> void:
		var a := c.rng.randf() * TAU
		var r := c.rng.randf_range(0.5, Chicken.WANDER_RADIUS_M)
		_goal = c.spawn_point + Ground.to_screen(Vector2.from_angle(a) * r / Ground.METRES_PER_PX)

	func update(_delta: float) -> StringName:
		if c.go_to(_goal, Chicken.WALK_MPS) or elapsed() > TIMEOUT_S:
			return &"idle"
		c.play_move()
		return &""


class Investigate extends CState:
	const TIMEOUT_S := 6.0
	var _look_t := -1.0

	func enter() -> void:
		c.bark("?", Color("ffd040"))
		_look_t = -1.0

	func update(_delta: float) -> StringName:
		var p := c.perception
		if p.is_alert():
			return &"combat"
		if p.consume_heard():
			_look_t = -1.0
		if _look_t < 0.0:
			if c.go_to(p.last_known, Chicken.WALK_MPS * 1.4, 8.0):
				_look_t = elapsed()
			c.play_move()
		else:
			c.play_loop(&"idle")
			if fmod(elapsed() - _look_t, 0.7) < 0.02:
				c.facing = c.facing.rotated(c.rng.randf_range(-1.8, 1.8))
			if elapsed() - _look_t > Chicken.SEARCH_LOOK_S:
				p.forget()
				return &"return"
		if elapsed() > TIMEOUT_S:
			p.forget()
			return &"return"
		return &""


# ================================================================== combat
class Combat extends CState:
	func enter() -> void:
		var fresh := machine.previous_name not in [&"hurt", &"combat"]
		sub.start(&"alert_pause" if fresh else &"engage")

	func exit() -> void:
		c.release_tokens()

	func update(_delta: float) -> StringName:
		var p := c.perception
		if c.target == null:
			return &"return"
		if not p.can_see and p.time_since_seen > Chicken.LOSE_SIGHT_S:
			return &"search"
		return &""


## "!" + the crow clip (puffs up, flaps): wakes the flock and tells the player a kick is coming.
class AlertPause extends CState:
	func enter() -> void:
		c.bark("!", Color("ff5a4a"))
		c.play(&"crow")
		c.kick_ready_at = maxf(c.kick_ready_at, c.clock + c.rng.randf_range(0.2, 0.9))

	func on_event(event: StringName) -> void:
		if event == &"crow":
			c.cluck()
			SoundStimulus.emit(c, Chicken.CROW_NOISE_M)

	func update(_delta: float) -> StringName:
		c.face_toward(c.perception.last_known)
		return &"engage" if elapsed() >= maxf(Chicken.ALERT_PAUSE_S, c.rig.anim_length(&"crow")) else &""


class Engage extends CState:
	func update(_delta: float) -> StringName:
		var p := c.perception
		var t := c.target
		if not p.can_see:
			c.go_to(p.last_known, Chicken.RUN_MPS, 8.0)
			c.play_move(true)
			return &""
		var d := c.target_dist()
		c.face_toward(t.global_position)
		if d <= Chicken.KICK_MAX_M and d >= Chicken.KICK_MIN_M and c.clock >= c.kick_ready_at \
				and Perception.line_of_sight(c, t) and AttackTokens.request(t, &"melee", c):
			return &"kick"
		if d > Chicken.KICK_MAX_M:
			c.go_to(t.global_position, Chicken.RUN_MPS, 2.0)
			c.play_move(true)
			return &""
		return &"circle"


## The flying ninja kick. Windup: crouch, track the player. Launch: lock the line (where the player is
## now + a bit), fly along it until kick_land, hitting once on contact. Then recover, open to hits.
class Kick extends CState:
	var _phase := 0                  # 0 windup, 1 flight, 2 recover
	var _hit := false
	var _phase_t := 0.0

	func enter() -> void:
		_phase = 0
		_hit = false
		_phase_t = 0.0
		c.flight_mps = 0.0
		c.face_toward(c.target.global_position)
		c.play(&"kick")
		c.shout()

	func exit() -> void:
		c.flight_mps = 0.0
		AttackTokens.release(c.target, &"melee", c)

	func on_event(event: StringName) -> void:
		if event == &"kick_launch" and _phase == 0:
			_launch()
		elif event == &"kick_land" and _phase == 1:
			_land()

	func _launch() -> void:
		_phase = 1
		_phase_t = 0.0
		var to := Ground.to_ground(c.target.global_position - c.global_position) * Ground.METRES_PER_PX
		var dist := minf(to.length() + Chicken.KICK_OVERSHOOT_M, Chicken.KICK_REACH_M)
		c.flight_dir = to.normalized() if to.length() > 0.01 else c.facing
		c.facing = c.flight_dir
		c.flight_mps = dist / (ChickenRig.KICK_LAND - ChickenRig.KICK_LAUNCH)

	func _land() -> void:
		_phase = 2
		_phase_t = 0.0
		c.flight_mps = 0.0
		c.kick_ready_at = c.clock + c.rng.randf_range(Chicken.KICK_COOLDOWN_S.x, Chicken.KICK_COOLDOWN_S.y)

	func update(delta: float) -> StringName:
		_phase_t += delta
		match _phase:
			0:
				c.face_toward(c.target.global_position)
				if _phase_t > ChickenRig.KICK_LAUNCH + 0.1:      # missed event (clip blend): launch anyway
					_launch()
			1:
				c.velocity = Ground.velocity(c.flight_dir, c.flight_mps)
				if not _hit and c.kick_connects():
					_hit = true
				if _phase_t > ChickenRig.KICK_LAND - ChickenRig.KICK_LAUNCH + 0.1:
					_land()
			2:
				if _phase_t >= Chicken.RECOVER_S:
					return &"back_off"
		return &""


class BackOff extends CState:
	const DUR_S := 0.7

	func update(_delta: float) -> StringName:
		var t := c.target.global_position
		c.move(Ground.dir(t, c.global_position), Chicken.WALK_MPS * 2.0, false)
		c.face_toward(t)
		c.play_move()
		return &"engage" if elapsed() >= DUR_S else &""


## Waiting for the cooldown / a token: strut round the player at kick distance.
class Circle extends CState:
	const RETRY_S := 0.5
	var _side := 1.0

	func enter() -> void:
		_side = 1.0 if c.rng.randf() < 0.5 else -1.0

	func update(_delta: float) -> StringName:
		var t := c.target.global_position
		var d := c.target_dist()
		var radial := Ground.dir(c.global_position, t) * clampf((d - Chicken.CIRCLE_M) * 1.5, -1.0, 1.0)
		c.move(NavMover.orbit_dir(c.global_position, t, _side) + radial, Chicken.STRAFE_MPS, false)
		c.face_toward(t)
		c.play_move()
		return &"engage" if elapsed() >= RETRY_S else &""


# ================================================================== lost them
class Search extends CState:
	var _look_t := -1.0

	func enter() -> void:
		c.bark("?", Color("ffd040"))
		_look_t = -1.0

	func update(_delta: float) -> StringName:
		var p := c.perception
		if p.can_see:
			return &"combat"
		if _look_t < 0.0:
			if c.go_to(p.last_known, Chicken.WALK_MPS * 1.6, 8.0):
				_look_t = elapsed()
			c.play_move()
		else:
			c.play_loop(&"idle")
			if elapsed() - _look_t > Chicken.SEARCH_LOOK_S:
				p.forget()
				return &"return"
		if elapsed() > Chicken.SEARCH_TIMEOUT_S:
			p.forget()
			return &"return"
		return &""


class Return extends CState:
	func update(_delta: float) -> StringName:
		var p := c.perception
		if p.is_alert():
			return &"combat"
		if c.go_to(c.spawn_point, Chicken.WALK_MPS * 1.6, 6.0):
			return &"calm"
		c.play_move()
		return &""


# ================================================================== interrupts
class Hurt extends CState:
	func enter() -> void:
		c.release_tokens()
		c.flight_mps = 0.0
		c.play(&"hit")

	func update(_delta: float) -> StringName:
		return &"combat" if elapsed() >= Chicken.STAGGER_S else &""


class Dead extends CState:
	var _gone := false

	func enter() -> void:
		_gone = false
		c.die()
		c.play(&"death")

	func update(_delta: float) -> StringName:
		var t := elapsed()
		if not _gone and t >= c.rig.anim_length(&"death") + Chicken.CORPSE_S:
			_gone = true
			c.visible = false
		if t >= Chicken.RESPAWN_S and c.respawns:
			c.respawn()
		return &""
