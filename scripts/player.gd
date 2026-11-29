extends CharacterBody2D
## 2D character whose sprite is a live render of the 3D rig (RigViewport -> Sprite).
## Front 3/4 view: the camera never rotates; it looks straight "north" (-Z) tilted 38 deg down.
## Screen x = ground x, screen y = ground depth foreshortened by sin(38). The rig turns to 8 facings.

const METRES_PER_PX := 3.0 / 68.0      # rocker ~68 px tall (was 80: rooms need a wider view)
const ELEVATION := deg_to_rad(38.0)    # rig camera tilt; also the iso foreshortening of the ground
const CAM_TARGET_Y := 1.15             # rig camera looks at this height above the feet
const CANVAS_PX := 128                 # big enough for the full-reach swing
const SWING_REACH := 2.0               # metres in front that the swing connects
const SWING_ARC_DOT := 0.3             # ... within this cone (cos of the half angle, ~72 deg)
const SWING_DAMAGE := 8
## How far (ground metres) enemies hear the player's sounds (SoundStimulus -> Perception).
const NOISE_M := {&"note": 9.0, &"strum": 12.0, &"swing": 5.0, &"cast_release": 10.0, &"step": 2.0, &"lightning": 12.0}
const HURT_KNOCKBACK_MPS := 2.5
const HURT_FLASH_S := 0.25
const NOTE_COLORS := [Color("ff5a4a"), Color("ff9a2a"), Color("ffd84a"), Color("8ae05a"),
		Color("4ad8c8"), Color("5aa0ff"), Color("a87aff"), Color("ff7ad8")]

## Ground speeds (m/s). Moving uses the run clip (its stride is sized for 4.5, export_gltf RUN_SPEED); the
## double-tap sprint is a copy of it retimed to sprint_speed (same stride, quicker steps). The hunched walk clip
## is no longer used for moving (too slow for the combat pace).
@export var move_speed := 6.5
@export var sprint_speed := 9.0
## Stride length vs the clip's (1 = feet exactly planted). Longer strides mean fewer, bigger steps per metre:
## at these speeds a planted stride churns the legs ("running in quicksand"); a little foot slide is invisible.
@export var stride_scale := 1.3
## Movement feel (ease-out, "Game Feel" ADSR): velocity eases toward the input's target speed, fast at first then
## settling (exponential, per second); stopping is a touch softer than starting, so the rocker glides a few px
## into a stop instead of halting dead. Facing still turns instantly (crisp, readable). Ground m/s.
@export var accel_rate := 30.0         # 1/s: ~63% of top speed in 1/rate s, ~95% in 3/rate (0.1 s)
@export var decel_rate := 20.0         # 1/s: slide ~ speed / rate m when letting go (~0.2 m)
@export var brake_rate := 28.0         # 1/s: a swing / strum / cast plants the feet (short slide into it)
@export var turn_rate := 40.0          # 1/s: reversing (input against the motion) bites harder: quick turnarounds
const SPEED_EPS := 0.02                # m/s: snap to the target speed / to rest within this
const IDLE_BELOW := 0.35               # m/s: slower than this with no input = idle clip
## Dash (Shift, Hades-style): a burst DASH_M long over DASH_S, untouchable while it lasts, afterimages.
const DASH_M := 3.5
const DASH_S := 0.2
const DASH_COOLDOWN_S := 0.35
const AFTERIMAGE_EVERY_S := 0.04
## Run: double-tap a direction (two presses of the same arrow within RUN_TAP_WINDOW). Running
## continues while any direction is held; letting go for less than RUN_GRACE (e.g. a quick
## left -> right reversal) keeps the run.
const RUN_TAP_WINDOW := 0.25
const RUN_GRACE := 0.15
const MOVE_ACTIONS := [&"move_up", &"move_down", &"move_left", &"move_right"]

## Every live note (for the looper): note index 0..7 and the instrument it was played with.
signal note_played(index: int, instrument: int, octave: int)

@onready var rig: RockerRig = $RigViewport/Rig
@onready var rig_camera: Camera3D = $RigViewport/Camera
@onready var sprite: Sprite2D = $Sprite

var sfx: Sfx
var spellbook: Spellbook
var pedalboard: Pedalboard             # collected effect pedals (scripts/pedals/)
var trail: PedalTrail                  # the floating pedals, a sibling in the world (moves maps with us)
var aura_back: ChargeAura
var aura_front: ChargeAura
var instrument := 0                    # Sfx.INSTRUMENTS index for the note keys
var octave := 0                        # [ / ] shift the note keys' pitch, -2..+2 (sound only)
const OCTAVE_RANGE := 2
var facing := Vector2(0, -1)           # ground direction (x = screen-right, y = away); starts facing camera
var ground_velocity := Vector2.ZERO    # m/s on the ground (x = right, y = away), eased toward the input
var lock_on: LockOn                    # L / ; (scripts/lock_on.gd)
var _gear_index := {}
var _knockback := Vector2.ZERO         # screen px/s from enemy hits, decays
var _hurt_flash := 0.0


func _ready() -> void:
	$RigViewport.size = Vector2i(CANVAS_PX, CANVAS_PX)
	# fixed ortho camera in front of the character (+Z side), 38 deg down, same scale as sprite-poc
	rig_camera.size = CANVAS_PX * METRES_PER_PX
	var target := Vector3(0, CAM_TARGET_Y, 0)
	var e := ELEVATION
	rig_camera.position = target + Vector3(0, sin(e), cos(e)) * 20.0
	rig_camera.look_at(target)
	sprite.texture = $RigViewport.get_texture()
	LightKit.self_light(sprite, 64.0, 0.6)          # readable in the dark (lights only character sprites)
	# place the rig's feet (3D origin) on this node's position, for y-sorting and the shadow
	sprite.offset = Vector2(0, -round(CAM_TARGET_Y * cos(e) / METRES_PER_PX))
	pedalboard = Pedalboard.new()
	pedalboard.name = "Pedalboard"
	add_child(pedalboard)
	sfx = Sfx.new()
	sfx.name = "Sfx"
	sfx.instrument_bus = Pedalboard.BUS   # only the guitar (notes, strum) goes through the pedals; sfx stay dry
	add_child(sfx)
	trail = PedalTrail.new()            # the pedals float after the player, y-sorted in the world
	trail.player = self
	get_parent().add_child.call_deferred(trail)
	spellbook = Spellbook.new()
	spellbook.name = "Spellbook"
	add_child(spellbook)
	spellbook.cast.connect(_on_spell)
	spellbook.charge_changed.connect(_on_charge_changed)
	# charge aura wraps the sprite: one layer behind it, one in front (child order)
	aura_back = ChargeAura.new()
	aura_back.front = false
	aura_front = ChargeAura.new()
	for a: ChargeAura in [aura_back, aura_front]:
		a.spellbook = spellbook
		add_child(a)
	move_child(aura_back, sprite.get_index())
	move_child(aura_front, sprite.get_index() + 1)
	rig.anim_event.connect(sfx.play)
	rig.anim_event.connect(_on_anim_event)
	# enemies: the player is hittable and loud (Perception hears these)
	add_to_group("player")
	note_played.connect(func(_i: int, _inst: int, _oct: int) -> void: SoundStimulus.emit(self, NOISE_M[&"note"]))
	rig.anim_event.connect(_make_noise)
	spellbook.cast.connect(func(spell: StringName, _power: int) -> void: _make_noise(spell))
	for slot in GearCatalog.SLOTS:
		_gear_index[slot] = 0
		rig.equip(slot, GearCatalog.ITEMS[slot][0])
	rig.retime(&"run", move_speed / stride_scale)
	rig.retime(&"sprint", sprint_speed / stride_scale)
	lock_on = LockOn.new()
	lock_on.name = "LockOn"
	lock_on.player = self
	add_child(lock_on)


## True while running (double-tap); see RUN_TAP_WINDOW / RUN_GRACE.
var running := false
## Caps Lock run toggle: sprint whenever moving while it's on (independent of the double-tap run).
var run_lock := false
var _last_tap := {}                    # move action -> time (s) of its last press
var _released_for := 0.0               # seconds with no direction held while running


## A ride we're on (a coaster car): it places this node on the ground under the seat each frame and lifts
## the sprite (set_ride_lift). Any direction asks the ride to let us off (it decides when: at the station).
var ride: Node = null


func board(r: Node) -> void:
	ride = r
	running = false
	velocity = Vector2.ZERO
	ground_velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	$Feet.set_deferred("disabled", true)


func leave_ride(at: Vector2) -> void:
	ride = null
	global_position = at
	set_ride_lift(0.0)
	$Feet.set_deferred("disabled", false)


## Stand at `at` (parent space) as if just arrived (portal travel): still, facing the camera.
func arrive(at: Vector2) -> void:
	position = at
	velocity = Vector2.ZERO
	ground_velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	running = false
	if lock_on:
		lock_on.release()
	facing = Vector2(0, -1)
	rig.face(0.0)
	rig.set_gait(&"idle")
	if trail:
		trail.snap()


## Raise the sprite (and the aura around it) by px above this node, e.g. onto a coaster car.
func set_ride_lift(px: float) -> void:
	for n: Node2D in [sprite, aura_back, aura_front]:
		n.position.y = -round(px)
	queue_redraw()


var _dash_left := 0.0                   # seconds of dash remaining
var _dash_dir := Vector2.ZERO          # ground direction (like facing)
var _dash_cool := 0.0
var _afterimage_t := 0.0


func is_dashing() -> bool:
	return _dash_left > 0.0


## Dash toward the held direction (or where we face). Not while riding or mid swing / strum / cast.
func dash() -> void:
	if ride != null or _dash_cool > 0.0 or is_dashing() or (rig.is_busy() and not rig.is_dashing()):
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var g := Vector2(input.x, -input.y).normalized() if input != Vector2.ZERO else facing
	facing = g
	rig.face(atan2(g.x, -g.y))
	_dash_dir = g
	_dash_left = DASH_S
	_dash_cool = DASH_S + DASH_COOLDOWN_S
	ground_velocity = g * (sprint_speed if sprinting() else move_speed)    # come out of the dash moving, not stopped
	_afterimage_t = 0.0
	_knockback = Vector2.ZERO
	rig.play_dash()
	_dust()


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_dash_cool = maxf(_dash_cool - delta, 0.0)
	if is_dashing():
		_dash_left -= delta
		# ground speed DASH_M / DASH_S, foreshortened on screen like any ground motion
		velocity = ground_to_screen(_dash_dir) * (DASH_M / DASH_S) / METRES_PER_PX
		_afterimage_t -= delta
		if _afterimage_t <= 0.0:
			_afterimage_t = AFTERIMAGE_EVERY_S
			_afterimage()
		move_and_slide()
		return
	if ride != null:
		rig.set_gait(&"idle")
		if input != Vector2.ZERO and ride.has_method(&"request_exit"):
			ride.request_exit(self)
		return
	_update_run(input != Vector2.ZERO, delta)   # raw input: holding through an action resumes the run
	lock_on.update()
	if rig.is_busy():
		input = Vector2.ZERO
	var want := Vector2(input.x, -input.y).normalized() * (sprint_speed if sprinting() else move_speed)
	var rate := brake_rate if rig.is_busy() else decel_rate
	if input != Vector2.ZERO:
		rate = turn_rate if want.dot(ground_velocity) < 0.0 else accel_rate
	ground_velocity = want + (ground_velocity - want) * exp(-rate * delta)
	if ground_velocity.distance_to(want) < SPEED_EPS:
		ground_velocity = want
	var locked := lock_on.facing_dir()
	if locked != Vector2.ZERO and not rig.is_busy():
		facing = locked                                   # strafe: always face the target
	elif input != Vector2.ZERO:
		facing = Vector2(input.x, -input.y).normalized()
	# 3D ground direction: right = +X, away from camera = -Z (the model faces +Z at yaw 0)
	rig.face(atan2(facing.x, -facing.y))
	velocity = ground_to_screen(ground_velocity) / METRES_PER_PX
	var moving := input != Vector2.ZERO or ground_velocity.length() > IDLE_BELOW
	rig.set_gait(&"idle" if not moving else (&"sprint" if sprinting() else &"run"))
	velocity += _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()
	if get_slide_collision_count() > 0:                  # walls eat the velocity (no gliding into them)
		ground_velocity = screen_to_ground(get_real_velocity() - _knockback) * METRES_PER_PX


## Sprinting: double-tap run or the Caps Lock run toggle.
func sprinting() -> bool:
	return running or run_lock


## Caps Lock toggles run_lock. macOS sends one event per press (pressed = lock light on, released = off),
## so follow the light there; elsewhere every press is a down + up pair, so flip on the press.
func _on_run_toggle(event: InputEvent) -> void:
	if OS.get_name() == "macOS":
		run_lock = event.is_pressed()
	elif event.is_pressed() and not event.is_echo():
		run_lock = not run_lock


func _update_run(held: bool, delta: float) -> void:
	if not running:
		return
	_released_for = 0.0 if held else _released_for + delta
	if _released_for > RUN_GRACE:
		running = false


## A direction press: the second press of the same arrow within RUN_TAP_WINDOW starts a run.
func _on_move_pressed(action: StringName) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_tap.get(action, -INF) <= RUN_TAP_WINDOW:
		running = true
		_released_for = 0.0
	_last_tap[action] = now


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in MOVE_ACTIONS:
		if event.is_action_pressed(action):     # echo-free: key repeat doesn't count as a tap
			_on_move_pressed(action)
	if event.is_action("run_toggle"):
		_on_run_toggle(event)
	if event.is_action_pressed("dash"):
		dash()
		return
	if event.is_action_pressed("lock_on"):
		lock_on.toggle()
	elif event.is_action_pressed("lock_switch"):
		lock_on.switch()
	if event.is_action_pressed("swing"):
		rig.play_action(&"swing")
	elif event.is_action_pressed("strum"):
		rig.play_action(&"strum")
	for i in Spellbook.NOTE_NAMES.size():
		if event.is_action_pressed("note_%d" % i):
			play_note(i)
	if event.is_action_pressed("octave_down"):
		octave = maxi(octave - 1, -OCTAVE_RANGE)
	elif event.is_action_pressed("octave_up"):
		octave = mini(octave + 1, OCTAVE_RANGE)
	if event.is_action_pressed("cycle_instrument"):
		instrument = (instrument + 1) % Sfx.INSTRUMENTS.size()
	for slot in GearCatalog.SLOTS:
		if event.is_action_pressed("cycle_" + slot):
			cycle_gear(slot)


# ---------------------------------------------------------------- notes & spells
func play_note(i: int) -> void:
	if rig.is_busy():
		return
	sfx.play_note(i, instrument, octave)
	rig.play_note(i)
	note_played.emit(i, instrument, octave)
	FloatText.spawn(get_parent(), guitar_tip() + Vector2(randf_range(-3, 3), -4), "n", NOTE_COLORS[i], 14.0)
	spellbook.play_note(i)


var _charges := 0


func _on_charge_changed(spell: StringName, charges: int) -> void:
	aura_front.on_charge_changed(spell, charges)
	sfx.set_charge(charges, _charges)
	_charges = charges


func _on_spell(spell: StringName, power: int) -> void:
	match spell:
		&"fire":
			rig.play_action(&"cast")          # the fireball leaves on the thrust (cast_release)
		&"lightning":
			aura_front.discharge(0.15 + power / ChargeAura.FULL)
			var cast := SpellCast.lightning(power, guitar_tip(), ground_to_screen(facing), self, sfx)
			pedalboard.apply(cast).launch(get_parent())


func _on_anim_event(event: StringName) -> void:
	match event:
		&"cast_release":
			var tip := _tip_ground()
			var aim := ground_to_screen(facing)                 # auto-aim: at the nearest enemy if any
			var foe := lock_on.target if Targeting.is_valid(lock_on.target) else Targeting.nearest(get_tree(), global_position)
			if foe:
				aim = (foe.global_position - (tip[0] as Vector2))
			var cast := SpellCast.fire(tip[0], tip[1], aim.normalized(), self, sfx)
			pedalboard.apply(cast).launch(get_parent())
		&"swing_hit":
			SwingArc.spawn(get_parent(), self, facing, SWING_REACH, SWING_ARC_DOT)
			var hit := false
			for e: Node2D in get_tree().get_nodes_in_group("enemies"):
				var d := screen_to_ground(e.global_position - global_position) * METRES_PER_PX
				if d.length() < SWING_REACH and d.normalized().dot(facing) > SWING_ARC_DOT:
					e.take_damage(SWING_DAMAGE, &"melee", ground_to_screen(facing).normalized())
					hit = true
			if hit:
				sfx.play(&"hit")


# ---------------------------------------------------------------- enemies: getting hit, noise
## Enemy hits: red flash, a shove and a damage number. No health/death yet (user decision); notes,
## spells and the current animation keep going.
func take_damage(amount: int, kind: StringName, from_dir: Vector2) -> void:
	if is_dashing():                      # untouchable mid-dash
		return
	_hurt_flash = HURT_FLASH_S
	_knockback = from_dir.normalized() * HURT_KNOCKBACK_MPS / METRES_PER_PX
	FloatText.spawn(get_parent(), global_position + Vector2(randf_range(-5, 5), -72), str(amount),
			Color("ff8a1c") if kind == &"fire" else Color("ff3a2a"))
	sfx.play(&"hit")


## A fading copy of the current frame left behind while dashing.
func _afterimage() -> void:
	var img: Image = sprite.texture.get_image()
	if img == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = ImageTexture.create_from_image(img)
	ghost.offset = sprite.offset
	ghost.global_position = global_position + sprite.position
	ghost.modulate = Color(0.55, 0.85, 1.0, 0.55)
	ghost.z_index = -1 if _dash_dir.y > 0.0 else 0       # dashing away: the trail is in front in the sort, push it back
	get_parent().add_child(ghost)
	var tw := ghost.create_tween()
	tw.tween_property(ghost, ^"modulate:a", 0.0, 0.22)
	tw.tween_callback(ghost.queue_free)


## A puff of dust where the dash launches.
func _dust() -> void:
	var puff := Node2D.new()
	puff.global_position = global_position
	get_parent().add_child(puff)
	var t := {"v": 0.0}
	puff.draw.connect(func() -> void:
		var k: float = t["v"]
		for i in 6:
			var a := TAU * i / 6.0 + 0.4
			var r := 4.0 + k * 10.0
			puff.draw_circle(Vector2(cos(a) * r, sin(a) * r * 0.5).round(), round(3.0 * (1.0 - k)) + 1.0,
					Color(0.75, 0.7, 0.62, 0.6 * (1.0 - k))))
	var tw := puff.create_tween()
	tw.tween_method(func(v: float) -> void:
		t["v"] = v
		puff.queue_redraw(), 0.0, 1.0, 0.3)
	tw.tween_callback(puff.queue_free)


func hit_point() -> Vector2:
	return global_position + Vector2(0, -40)


func _process(delta: float) -> void:
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(_hurt_flash - delta, 0.0)
		(sprite.material as ShaderMaterial).set_shader_parameter("flash", 0.8 * _hurt_flash / HURT_FLASH_S)


func _make_noise(event: StringName) -> void:
	if NOISE_M.has(event):
		SoundStimulus.emit(self, NOISE_M[event])


# ---------------------------------------------------------------- projection helpers
static func ground_to_screen(g: Vector2) -> Vector2:
	return Vector2(g.x, -g.y * sin(ELEVATION))


static func screen_to_ground(s: Vector2) -> Vector2:
	return Vector2(s.x, -s.y / sin(ELEVATION))


## Headstock as [ground position (world px), height above the ground (px)].
func _tip_ground() -> Array:
	var t := rig.guitar_tip_world()     # rig space: x right, y up, +z toward the camera
	var ground := global_position + Vector2(t.x, t.z * sin(ELEVATION)) / METRES_PER_PX
	return [ground, t.y * cos(ELEVATION) / METRES_PER_PX]


## Headstock on screen (world px).
func guitar_tip() -> Vector2:
	var tg := _tip_ground()
	return tg[0] - Vector2(0, tg[1])


# ---------------------------------------------------------------- gear
func cycle_gear(slot: String) -> void:
	var items: Array = GearCatalog.ITEMS[slot]
	_gear_index[slot] = (_gear_index[slot] + 1) % items.size()
	rig.equip(slot, items[_gear_index[slot]])


func gear_summary() -> String:
	var parts := []
	for slot in GearCatalog.SLOTS:
		var item: Dictionary = rig.equipped.get(slot, {})
		parts.append("%s: %s" % [slot, item.get("name", "none")])
	return "  |  ".join(parts)


func _draw() -> void:
	if ride != null:                   # the car casts the shadow
		return
	# soft contact shadow, an ellipse foreshortened like the ground
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 13.0, sin(a) * 13.0 * sin(ELEVATION)))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
