class_name Chicken
extends CharacterBody2D
## A Cluck (Buck's chickens): hens and roosters behave the same, the rooster just wears the red comb.
## Calm: waddles round its spawn, pecks, clucks. Once it spots the player it crows, closes in and throws a
## flying ninja kick along a line locked at launch, shouting "baa caaawk": step out of the line to dodge.
## After landing it is open for a moment, then backs off and goes again on a cooldown. Attack tokens make
## a flock take turns. The body owns movement, health and actions; decisions live in chicken_states.gd.

signal died(chicken: Chicken)

# --- health
const MAX_HP := 14
const RESPAWN_S := 8.0
const CORPSE_S := 1.0
const KNOCKBACK_MPS := 2.6
const STAGGER_S := 0.3

# --- movement (player walks 1.4 m/s)
const WALK_MPS := ChickenRig.WALK_SPEED
const RUN_MPS := ChickenRig.RUN_SPEED
const STRAFE_MPS := 0.9
const WANDER_RADIUS_M := 2.0
const WANDER_PAUSE_S := Vector2(0.8, 2.4)
const PECK_CHANCE := 0.5          # a calm pause is a peck this often
const CLUCK_EVERY_S := Vector2(2.0, 5.0)

# --- the flying kick
const KICK_MIN_M := 1.2           # closer than this: back up a step first
const KICK_MAX_M := 3.4           # start the windup within this distance
const KICK_OVERSHOOT_M := 0.5     # flies this far past where the player stood at launch
const KICK_REACH_M := 4.0         # longest flight
const KICK_HIT_M := 0.55          # hits the player within this distance during the flight
const KICK_DAMAGE := 5
const KICK_COOLDOWN_S := Vector2(2.2, 3.4)
const RECOVER_S := 0.45           # after landing: open to hits
const CIRCLE_M := 2.6
const ALERT_PAUSE_S := 0.35

# --- awareness
const LOSE_SIGHT_S := 4.0
const SEARCH_LOOK_S := 2.0
const SEARCH_TIMEOUT_S := 7.0
const CROW_NOISE_M := 7.0         # a crow alerts the flock around it

const DAMAGE_COLORS := {&"fire": Color("ff9a2a"), &"lightning": Color("9fe0ff"), &"melee": Color("ffffff")}

## &"hen" or &"rooster" (only the look differs).
@export var variant: StringName = &"hen"

@onready var rig: ChickenRig = $Rig
@onready var nav: NavMover = $Nav
@onready var perception: Perception = $Perception

var spawn_point := Vector2.ZERO
## Comes back RESPAWN_S after dying (open maps). Rooms turn it off: a cleared room stays cleared.
var respawns := true
var hp := MAX_HP
var target: Node2D
var brain: StateMachine
var facing := Vector2(0, -1)      # ground direction (toward the camera)
var clock := 0.0
var kick_ready_at := 0.0
var rng := RandomNumberGenerator.new()
## The flight: ground direction and speed (m/s) while airborne, set by the kick state.
var flight_dir := Vector2.ZERO
var flight_mps := 0.0
var kicks_landed := 0             # stats / tests

var _anim: StringName = &""
var _knockback := Vector2.ZERO
var _flash := 0.0
var _burn := 0.0
var _puff := 0.0
var _next_cluck := 0.0
var _voice: AudioStreamPlayer2D

static var _clucks: Array[AudioStreamWAV] = []
static var _crow_stream: AudioStreamWAV


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("chickens")
	motion_mode = MOTION_MODE_FLOATING
	if spawn_point == Vector2.ZERO:
		spawn_point = global_position
	rng.seed = hash(spawn_point) + hash(variant)
	rig.variant = variant
	perception.body = self
	perception.sight_range_m = 8.0
	rig.anim_event.connect(_on_anim_event)
	if _clucks.is_empty():
		for i in 4:
			_clucks.append(SfxSynth.cluck(100 + i))
		_crow_stream = SfxSynth.crow()
	_voice = AudioStreamPlayer2D.new()
	_voice.name = "Voice"
	_voice.max_distance = 420.0
	_voice.volume_db = -8.0
	add_child(_voice)
	_next_cluck = rng.randf_range(CLUCK_EVERY_S.x, CLUCK_EVERY_S.y)
	brain = ChickenStates.build(self)
	brain.start(&"calm")


func _physics_process(delta: float) -> void:
	clock += delta
	if target == null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
		perception.target = target
	perception.facing = facing
	if not is_dead():
		perception.tick(delta)
	velocity = Vector2.ZERO
	brain.update(delta)
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	rig.facing = facing
	if not is_dead() and clock >= _next_cluck:
		_next_cluck = clock + rng.randf_range(CLUCK_EVERY_S.x, CLUCK_EVERY_S.y)
		cluck()


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 6.0, 0.0)
	_burn = maxf(_burn - delta, 0.0)
	_puff = maxf(_puff - delta * 1.5, 0.0)
	var c := Color.WHITE
	if _burn > 0.0:
		c = c * Color(1.6, 1.0, 0.6).lerp(Color.WHITE, 1.0 - minf(_burn, 1.0))
	rig.modulate = c
	rig.set_flash(_flash)
	queue_redraw()


# ---------------------------------------------------------------- body API for the brain
func move(g_dir: Vector2, speed_mps: float, face_move := true) -> void:
	var d := g_dir + nav.separation() * 0.6
	if d.length() < 0.01:
		return
	velocity = Ground.velocity(d.normalized(), speed_mps)
	if face_move:
		facing = d.normalized()


func go_to(goal: Vector2, speed_mps: float, arrive_px := 4.0) -> bool:
	var d := nav.direction_to_goal(goal, arrive_px)
	if d == Vector2.ZERO:
		return true
	move(d, speed_mps)
	return false


func face_toward(p: Vector2) -> void:
	var d := Ground.dir(global_position, p)
	if d != Vector2.ZERO:
		facing = d


func target_dist() -> float:
	return Ground.dist_m(global_position, target.global_position) if target else INF


func play(anim: StringName) -> void:
	_anim = anim
	rig.play(anim)


func play_loop(anim: StringName) -> void:
	if _anim != anim:
		play(anim)


func play_move(fast := false) -> void:
	play_loop((&"run" if fast else &"walk") if velocity.length() > 1.0 else &"idle")


func bark(text: String, color: Color) -> void:
	FloatText.spawn(get_parent(), global_position + Vector2(0, -24), text, color, 8.0)


func cluck() -> void:
	_voice.stream = _clucks[rng.randi() % _clucks.size()]
	_voice.pitch_scale = rng.randf_range(0.92, 1.1) * (0.85 if variant == &"rooster" else 1.0)
	_voice.play()


## The kick shout "baa caaawk" (also wakes up the flock nearby).
func shout() -> void:
	_voice.stream = _crow_stream
	_voice.pitch_scale = rng.randf_range(0.95, 1.05) * (0.88 if variant == &"rooster" else 1.0)
	_voice.play()
	SoundStimulus.emit(self, CROW_NOISE_M)


## During the flight: the kick connects once if the player is close.
func kick_connects() -> bool:
	if target == null or not target.has_method(&"take_damage") or target_dist() > KICK_HIT_M:
		return false
	target.take_damage(KICK_DAMAGE, &"kick", Ground.to_screen(flight_dir).normalized())
	kicks_landed += 1
	return true


func release_tokens() -> void:
	AttackTokens.release_all(self)


func is_dead() -> bool:
	return brain != null and brain.current_name == &"dead"


# ---------------------------------------------------------------- damage
func hit_point() -> Vector2:
	return global_position + Vector2(0, -10)


func take_damage(amount: int, kind: StringName, from_dir: Vector2) -> void:
	if is_dead():
		return
	hp -= amount
	_flash = 1.0
	if Damage.base_kind(kind) == &"fire":
		_burn = 1.4
	FloatText.spawn(get_parent(), global_position + Vector2(rng.randf_range(-4, 4), -24), str(amount),
			DAMAGE_COLORS.get(Damage.base_kind(kind), Color.WHITE))
	_knockback = from_dir.normalized() * KNOCKBACK_MPS / Ground.METRES_PER_PX
	perception.notify_attacked(target.global_position if target else global_position - from_dir.normalized() * 60.0)
	cluck()
	brain.force(&"dead" if hp <= 0 else &"hurt")


func die() -> void:
	release_tokens()
	remove_from_group("enemies")
	$Feet.set_deferred("disabled", true)
	died.emit(self)


func respawn() -> void:
	global_position = spawn_point
	hp = MAX_HP
	facing = Vector2(0, -1)
	visible = true
	_puff = 1.0
	add_to_group("enemies")
	$Feet.set_deferred("disabled", false)
	perception.reset()
	brain.force(&"calm")


func _on_anim_event(event: StringName) -> void:
	brain.dispatch(event)


func _draw() -> void:
	if _puff > 0.0:                          # respawn: a puff of feathers
		for i in 6:
			var a := TAU * i / 6.0
			var r := (1.0 - _puff) * 10.0 + 2.0
			draw_circle(Vector2(cos(a) * r, -6 + sin(a) * r * 0.5), 2.5 * _puff, Color(1, 0.97, 0.9, _puff))
