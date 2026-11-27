@tool
class_name ModelView
extends Node2D
## A static (or slowly changing) 3D model rendered into its own transparent SubViewport with the game camera
## (fixed ortho, 38 deg down, METRES_PER_PX) and drawn 1:1 with the outline shader, like the characters.
## The 3D origin (ground point under the model) sits at this node's origin, so y-sorting works.
## Static views render once and re-render on refresh(); `live` views render every frame (moving parts).
## Works in the editor too (@tool): coaster pieces and sky towers show up while you place them.

const OUTLINE := preload("res://shaders/sprite_outline.gdshader")
const PlayerScript := preload("res://scripts/player.gd")

var canvas := Vector2i(128, 128):
	set(v):
		canvas = v
		if _viewport:
			_layout()
## Height above the ground (m) the camera looks at = the canvas centre.
var cam_target_y := 1.0:
	set(v):
		cam_target_y = v
		if _viewport:
			_layout()
## Render every frame (moving models) instead of once per refresh().
var live := false:
	set(v):
		live = v
		if _viewport:
			_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE

## Parent for the models (3D, metres; ground at y = 0 under this node).
var stage: Node3D
var sprite: Sprite2D

var _viewport: SubViewport
var _camera: Camera3D


func _init() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "View"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 200.0
	_viewport.add_child(_camera)
	stage = Node3D.new()
	stage.name = "Stage"
	_viewport.add_child(stage)
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = _viewport.get_texture()
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE
	sprite.material = mat


func _ready() -> void:
	if _viewport.get_parent() == null:
		add_child(_viewport, false, Node.INTERNAL_MODE_FRONT)
		add_child(sprite, false, Node.INTERNAL_MODE_FRONT)
	_layout()


## Instance a model (PackedScene) under the stage with a transform; toon materials applied.
func add_model(scene: PackedScene, xform := Transform3D.IDENTITY) -> Node3D:
	var m: Node3D = scene.instantiate()
	m.transform = xform
	stage.add_child(m)
	Toon.apply(m)
	refresh()
	return m


func clear() -> void:
	for c in stage.get_children():
		stage.remove_child(c)
		c.queue_free()
	refresh()


## Render again (static views).
func refresh() -> void:
	if not live:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _layout() -> void:
	_viewport.size = canvas
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE
	_camera.size = canvas.y * PlayerScript.METRES_PER_PX
	var e: float = PlayerScript.ELEVATION
	var target := Vector3(0, cam_target_y, 0)
	_camera.look_at_from_position(target + Vector3(0, sin(e), cos(e)) * 60.0, target)
	sprite.offset = Vector2(0, -round(cam_target_y * cos(e) / PlayerScript.METRES_PER_PX))


## Screen offset (game px) of a 3D point relative to this node's ground origin.
static func project(p: Vector3) -> Vector2:
	var e: float = PlayerScript.ELEVATION
	return Vector2(p.x, p.z * sin(e) - p.y * cos(e)) / PlayerScript.METRES_PER_PX


## Ground offset only (no height): where a 3D point's shadow / sort line is.
static func project_ground(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z * sin(PlayerScript.ELEVATION)) / PlayerScript.METRES_PER_PX
