class_name RockerRig
extends Node3D
## The 3D rocker that gets rendered into a sprite. Lives inside the character's SubViewport.
##
## Layering: rocker_base.glb holds the skeleton, the body mesh and every animation. Gear is
## additive: skinned gear files (armor, boots) carry the same skeleton, and their meshes are
## re-parented onto the base Skeleton3D, so the base animations drive them. Guitars hang on a
## BoneAttachment3D on the "guitar" bone (the baked prop placement the hands are IK'd to).

signal action_finished(action: StringName)
## Timed moments in the motion (footfalls, strum hit, swing whoosh) for sound / effects.
signal anim_event(event: StringName)

const BASE_SCENE := preload("res://assets/rocker/rocker_base.glb")
const LOOPING := ["idle", "walk", "run"]
const ACTIONS := [&"strum", &"swing", &"cast"]
## walk and run share leg phases (left heel strike at 0, right at 0.5), so a switch between them
## starts the new clip at the old one's phase and the feet stay in step through the cross-fade.
const GAIT_SYNC := [&"walk", &"run"]
const GAIT_XFADE := 0.18
const GAIT_MEMORY := 0.35      # a stop shorter than this (e.g. a quick reversal) keeps the stride phase
## Seconds into each baked clip (times from sprite-poc anims.py):
##   walk: heel strikes at phase 0 and 0.5 of the 1.333 s cycle
##   strum: the picking hand slams the strings at phase 0.6 (1.0 s clip)
## Revenant actions are re-timed in blender/revenant/revenant.py WARPS (fast in, slow out):
##   strum: the slam lands at 0.2 s (0.7 s clip)
##   swing: contact 0.2-0.28 s (0.867 s clip); the whoosh peaks SfxSynth.SWING_PEAK (0.22 s) after its start
##   cast: the thrust releases at 0.22 s (0.633 s clip)
##   run: heel strikes at phase 0 and 0.5 of the 0.6 s cycle (revenant.py anim_run)
## "recover" = the hit is done: from here the follow-through can be cancelled by moving or another action.
const ANIM_EVENTS := {
	"walk": [[0.01, &"step"], [0.667, &"step"]],
	"run": [[0.01, &"step"], [0.30, &"step"]],
	"strum": [[0.2, &"strum"], [0.34, &"recover"]],
	"swing": [[0.0, &"swing"], [0.24, &"swing_hit"], [0.36, &"recover"]],
	"cast": [[0.22, &"cast_release"], [0.34, &"recover"]],
}
const GUITAR_TIP := Vector3(1.15, 0, 0)     # headstock end, guitar space (same for every guitar)

## > 0 steps the animation at this rate for a sprite-like look; 0 = smooth.
@export var anim_fps := 0.0

var _recovering := false          # in an action's cancellable follow-through
var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var hands: GuitarHands           # procedural fret/pick layer over idle & walk
var playback: AnimationNodeStateMachinePlayback
var equipped := {}          # slot -> item dictionary

var _model: Node3D
var _slot_nodes := {}       # slot -> Array[Node]
var _guitar_mount: Node3D
var _step_accum := 0.0
var _last_state: StringName
var _pending_action: StringName   # requested but not yet entered (travel is applied next tick)
var _gait_memory := [0.0, 1.0, -INF]   # last walk/run [phase, clip length, time (s)]


func _ready() -> void:
	_model = BASE_SCENE.instantiate()
	add_child(_model)
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	anim_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	Toon.apply(_model)
	_slot_nodes["body"] = _model.find_children("*", "MeshInstance3D", true, false)

	var mount := BoneAttachment3D.new()
	mount.name = "GuitarBone"
	mount.bone_name = "guitar"
	skeleton.add_child(mount)
	# The guitar bone's frame comes through glTF in Blender (Z-up) axes while the guitar files are
	# converted to Y-up, so undo that conversion here: +90 deg about X maps glTF axes back to Blender's.
	_guitar_mount = Node3D.new()
	_guitar_mount.name = "GuitarMount"
	_guitar_mount.rotation_degrees.x = 90.0
	mount.add_child(_guitar_mount)
	_add_event_tracks()
	_build_anim_tree()
	hands = GuitarHands.new()
	hands.name = "GuitarHands"
	skeleton.add_child(hands)


# ---------------------------------------------------------------- gear
func equip(slot: String, item: Dictionary) -> void:
	for n: Node in _slot_nodes.get(slot, []):
		n.queue_free()
	_slot_nodes[slot] = []
	equipped[slot] = item
	if item.is_empty():
		return
	var scene: Node = load(item.scene).instantiate()
	var recolor: Dictionary = item.get("recolor", {})
	if slot == "guitar":
		_guitar_mount.add_child(scene)
		Toon.apply(scene, recolor)
		_slot_nodes[slot] = [scene]
		return
	# skinned gear: move its meshes onto our skeleton; the Skin binds resolve by bone name
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var xform := mi.transform
		var skin := mi.skin
		mi.get_parent().remove_child(mi)
		mi.owner = null
		skeleton.add_child(mi)
		mi.transform = xform
		mi.skin = skin
		mi.skeleton = mi.get_path_to(skeleton)
		Toon.apply(mi, recolor)
		_slot_nodes[slot].append(mi)
	scene.free()


# ---------------------------------------------------------------- facing
## Snap to the nearest of 8 directions. yaw is the Godot Y rotation; the model faces +Z at 0.
func face(yaw: float) -> void:
	rotation.y = snappedf(yaw, PI / 4.0)


## Ground speed each gait clip's stride is sized for (sprite-poc walk; export_gltf.py RUN_SPEED for run). retime() plays a clip at another speed: same stride, quicker or slower steps, feet planted.
const CLIP_MPS := {&"walk": 1.4, &"run": 8.15}     # run: measured by revenant.py after_bake (RUN_CLIP_MPS)


## Retime a (shared) gait clip so its stride matches `speed` m/s: key times (and events) scale.
func retime(clip: StringName, speed: float) -> void:
	var anim := anim_player.get_animation(clip)
	var base_len: float = anim.get_meta(&"base_length", anim.length)
	var k: float = CLIP_MPS[clip] / speed                    # new length / clip length
	var current: float = anim.length / base_len
	if is_equal_approx(current, k):
		return
	var f := k / current
	anim.set_meta(&"base_length", base_len)
	for t in anim.get_track_count():
		var order := range(anim.track_get_key_count(t))
		if f > 1.0:
			order.reverse()                                  # stretching: move the last keys first
		for i: int in order:
			anim.track_set_key_time(t, i, anim.track_get_key_time(t, i) * f)
	anim.length = base_len * k
	var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeStateMachine).get_node(clip)
	node.timeline_length = anim.length


# ---------------------------------------------------------------- animation
## Method tracks calling _on_anim_event at ANIM_EVENTS times. The imported Animation resources are
## shared between instances, so only add them once.
func _add_event_tracks() -> void:
	var rig_path := _model.get_path_to(self)     # tracks resolve from the mixer root (the model)
	for anim_name: String in ANIM_EVENTS:
		var anim := anim_player.get_animation(anim_name)
		if anim.find_track(rig_path, Animation.TYPE_METHOD) != -1:
			continue
		var t := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(t, rig_path)
		for ev: Array in ANIM_EVENTS[anim_name]:
			anim.track_insert_key(t, ev[0], {"method": &"_on_anim_event", "args": [ev[1]]})


func _on_anim_event(event: StringName) -> void:
	if event == &"recover":
		_recovering = true
		return
	anim_event.emit(event)


func _build_anim_tree() -> void:
	for n in LOOPING:
		anim_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var sm := AnimationNodeStateMachine.new()
	for n in ["idle", "walk", "run", "strum", "swing", "cast", "dash"]:
		var a := AnimationNodeAnimation.new()
		a.animation = n
		if StringName(n) in GAIT_SYNC:
			# custom timeline so _enter_gait() can start the clip at the other gait's phase
			a.use_custom_timeline = true
			a.timeline_length = anim_player.get_animation(n).length
			a.loop_mode = Animation.LOOP_LINEAR
		sm.add_node(n, a)
	# idle rest pose == strum frame 0, so idle <-> strum cuts; the swing gets real blends
	_link(sm, "Start", "idle", 0.0).advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO   # start idling without a travel()
	_link(sm, "idle", "walk", 0.15)
	_link(sm, "walk", "idle", 0.2)
	_link(sm, "idle", "run", 0.15)
	_link(sm, "run", "idle", 0.25)
	_link(sm, "walk", "run", GAIT_XFADE)
	_link(sm, "run", "walk", GAIT_XFADE)
	_link(sm, "idle", "strum", 0.05)
	_link(sm, "walk", "strum", 0.15)
	_link(sm, "run", "strum", 0.15)
	_link(sm, "idle", "swing", 0.1)
	_link(sm, "walk", "swing", 0.1)
	_link(sm, "run", "swing", 0.1)
	_link(sm, "run", "cast", 0.1)
	_link(sm, "strum", "idle", 0.0, true)
	_link(sm, "swing", "idle", 0.2, true)
	_link(sm, "idle", "cast", 0.1)
	_link(sm, "walk", "cast", 0.1)
	_link(sm, "cast", "idle", 0.15, true)
	# cancellable follow-through: after "recover" an action blends straight into the run or the next action
	for a in ACTIONS:
		_link(sm, a, "run", 0.12)
		for b in ACTIONS:
			if b != a:
				_link(sm, a, b, 0.06)
	for from in ["idle", "walk", "run", "strum", "swing", "cast"]:   # the dash cuts in from anything
		_link(sm, from, "dash", 0.05)
	_link(sm, "dash", "idle", 0.1, true)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	anim_tree.tree_root = sm
	_model.add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.active = true
	if anim_fps > 0.0:
		anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	playback = anim_tree.get("parameters/playback")


func _link(sm: AnimationNodeStateMachine, from: String, to: String, xfade: float, at_end := false) -> AnimationNodeStateMachineTransition:
	var t := AnimationNodeStateMachineTransition.new()
	t.xfade_time = xfade
	if at_end:
		t.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
		t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(from, to, t)
	return t


## Headstock position in the rig's 3D world (for spawning spells from the guitar).
func guitar_tip_world() -> Vector3:
	return _guitar_mount.global_transform * GUITAR_TIP


func is_busy() -> bool:
	if is_dashing() or _pending_action != &"":
		return true
	return playback.get_current_node() in ACTIONS and not _recovering


## In an action's follow-through (after its "recover" event): movement or another action may cut it short.
func is_recovering() -> bool:
	return _recovering and playback.get_current_node() in ACTIONS


## The dash clip (a low lunge, in place: the player moves the body). Cuts in from any state.
func play_dash() -> void:
	_pending_action = &"dash"
	playback.start(&"dash")


func is_dashing() -> bool:
	return playback.get_current_node() == &"dash" or _pending_action == &"dash"


## Locomotion: idle or walk (ignored while an action plays).
func set_moving(moving: bool) -> void:
	set_gait(&"walk" if moving else &"idle")


## Locomotion state: &"idle", &"walk" or &"run" (ignored while an action plays). Actions stop the
## character (the player zeroes movement while busy) and return to idle; the next set_gait resumes.
func set_gait(gait: StringName) -> void:
	if is_busy():
		return
	var current := playback.get_current_node()
	var now := Time.get_ticks_msec() / 1000.0
	if current in GAIT_SYNC:
		_gait_memory = [gait_phase(), playback.get_current_length(), now]
	if gait == current and playback.is_playing():
		return
	if gait in GAIT_SYNC and now - _gait_memory[2] < GAIT_MEMORY:
		# carry on the stride from where the feet were (the other gait, or a brief stop)
		var phase: float = _gait_memory[0] + (now - _gait_memory[2]) / _gait_memory[1]
		var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeStateMachine).get_node(gait)
		node.start_offset = fposmod(phase, 1.0) * node.timeline_length
	playback.travel(gait)


## Current locomotion phase 0..1 (left heel strike = 0, right = 0.5) of walk or run; -1 otherwise.
func gait_phase() -> float:
	var current := playback.get_current_node()
	if not current in GAIT_SYNC:
		return -1.0
	# the play position doesn't include the node's start_offset, but the pose does
	var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeStateMachine).get_node(current)
	var length := playback.get_current_length()
	return fposmod(playback.get_current_play_position() + node.start_offset, length) / length


## One-shot actions: strum, swing or cast.
func play_action(action: StringName) -> void:
	if is_busy():
		return
	var again := playback.get_current_node() == action
	_pending_action = action
	_recovering = false
	if again:
		playback.start(action)       # chain the same action (swing -> swing)
	else:
		playback.travel(action)


## Fret + pick note i (0..7) on the guitar, over whatever locomotion is playing.
func play_note(i: int) -> void:
	hands.note(i)


func _process(delta: float) -> void:
	var free_hands := not is_busy() and playback.get_current_node() != &"run"   # running: guitar on the shoulder
	if hands.active != free_hands:
		hands.active = free_hands
		hands.reset()
	if anim_fps > 0.0:
		_step_accum += delta
		var step := 1.0 / anim_fps
		while _step_accum >= step:
			_step_accum -= step
			anim_tree.advance(step)
	var state := playback.get_current_node()
	if state == _pending_action:
		_pending_action = &""
	if state != _last_state:
		_recovering = false
		if _last_state in ACTIONS:
			action_finished.emit(_last_state)
		_last_state = state
