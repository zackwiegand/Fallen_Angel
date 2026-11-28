class_name EnemyRig
extends Node2D
## A creature's sprite: a live render of its GLB (built by a blender/enemies/*.py script) in its own small
## transparent SubViewport, drawn 1:1 with the outline shader. Same camera as the rocker (fixed ortho,
## 38 deg down, METRES_PER_PX), so every creature shares one pixel scale. Feet (3D origin) sit at this
## node's origin, for y-sorting.
##
## Subclasses set the config vars in _init() (scene, canvas, looping clips, event times). Locomotion clips are
## in place; the body moves at the clip's matching speed. One-shot clips return to the last looping clip;
## `holds` clips (death) hold their last frame.

## Timed moments of the clips (method tracks from `anim_events`).
signal anim_event(event: StringName)
## A one-shot clip reached its end.
signal action_finished(anim: StringName)

const OUTLINE := preload("res://shaders/sprite_outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")      # shared camera scale / tilt
const BLEND := 0.12                 # cross-fade between clips (s)

# --- config (set by the subclass in _init)
var scene: PackedScene
var canvas_px := 64
var cam_target_y := 0.4             # rig camera looks at this height above the feet (m)
var looping: Array[StringName] = [&"idle"]
var holds: Array[StringName] = [&"death"]
## {clip: [[seconds, event], ...]} mirrored from the Blender script's event phases.
var anim_events := {}
var flash_color := Color(1.0, 0.95, 0.85)

## Ground direction like player.facing (x = screen-right, y = away from the camera); the model
## snaps to the nearest of 8 directions.
var facing := Vector2(0, -1):
	set(v):
		if v != Vector2.ZERO:
			facing = v.normalized()
			if _model:
				_model.rotation.y = snappedf(atan2(facing.x, -facing.y), PI / 4.0)

var sprite: Sprite2D                 # e.g. for hit flashes (modulate / material)
var anim_player: AnimationPlayer
var skeleton: Skeleton3D
var current: StringName = &"idle"

var _viewport: SubViewport
var _model: Node3D
var _loop: StringName = &"idle"


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "RigViewport"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.size = Vector2i(canvas_px, canvas_px)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = canvas_px * PlayerScript.METRES_PER_PX
	cam.far = 60.0
	var target := Vector3(0, cam_target_y, 0)
	var e := PlayerScript.ELEVATION
	_viewport.add_child(cam)
	cam.position = target + Vector3(0, sin(e), cos(e)) * 20.0
	cam.look_at(target)

	_model = scene.instantiate()
	_viewport.add_child(_model)
	Toon.apply(_model)
	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	anim_player = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in looping:
		anim_player.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_add_event_tracks()
	anim_player.animation_finished.connect(_on_animation_finished)
	facing = facing

	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = _viewport.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE
	mat.set_shader_parameter(&"flash_color", flash_color)
	sprite.material = mat
	sprite.offset = Vector2(0, -round(cam_target_y * cos(e) / PlayerScript.METRES_PER_PX))
	add_child(sprite)
	LightKit.self_light(sprite, canvas_px * 0.6, 0.5)
	_rig_ready()
	anim_player.play(current)


## Hook for subclasses: skeleton / anim_player exist, before the first clip plays.
func _rig_ready() -> void:
	pass


## Play a clip: `looping` clips loop; one-shots return to the last loop; `holds` clips hold.
## Asking for the clip that is already looping keeps it running.
func play(anim: StringName) -> void:
	if anim in looping:
		_loop = anim
		if current == anim and anim_player.is_playing():
			return
	current = anim
	anim_player.play(anim, BLEND)


## Hit flash, 0..1 (sprite_outline `flash` uniform).
func set_flash(amount: float) -> void:
	sprite.material.set_shader_parameter(&"flash", amount)


func anim_length(anim: StringName) -> float:
	return anim_player.get_animation(anim).length


## A bone as [ground offset from the feet (px), height above the ground (px)], the convention
## ground-plane projectiles (Fireball) use.
func bone_ground(bone: int) -> Array:
	var t := (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin
	var e := PlayerScript.ELEVATION
	return [Vector2(t.x, t.z * sin(e)) / PlayerScript.METRES_PER_PX, t.y * cos(e) / PlayerScript.METRES_PER_PX]


## A bone relative to this node, in screen px.
func bone_point(bone: int) -> Vector2:
	var g := bone_ground(bone)
	return g[0] - Vector2(0, g[1])


## Method tracks calling _on_anim_event at anim_events times. The imported Animation resources are
## shared between instances (same relative path in each), so they are only added once.
func _add_event_tracks() -> void:
	var path := _model.get_path_to(self)
	for anim_name: String in anim_events:
		var anim := anim_player.get_animation(anim_name)
		if anim.find_track(path, Animation.TYPE_METHOD) != -1:
			continue
		var t := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(t, path)
		for ev: Array in anim_events[anim_name]:
			anim.track_insert_key(t, ev[0], {"method": &"_on_anim_event", "args": [ev[1]]})


func _on_anim_event(event: StringName) -> void:
	anim_event.emit(event)


func _on_animation_finished(anim: StringName) -> void:
	if anim in looping:
		return
	action_finished.emit(anim)
	if not anim in holds and current == anim:
		current = _loop
		anim_player.play(_loop, BLEND)
