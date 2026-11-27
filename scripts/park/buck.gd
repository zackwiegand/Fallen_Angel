class_name Buck
extends Node2D
## Buck, the park's boss: for now he just stands on his stage (no fight yet). Sways eerily (idle), turns to
## watch the player when they come close and shreds his white guitar while they're near.
## The model is assets/enemies/buck/buck.glb (blender/enemies/buck.py), rendered by BuckRig.

const WATCH_M := 9.0              # turns to face the player within this range
const SHRED_M := 5.0              # ... and shreds within this one

## Lifts the sprite onto a raised floor (the stage deck) without moving the node, so y-sorting still
## uses the node position (put it just in front of the stage's base line).
@export var lift_px := 14.0

var rig: BuckRig
var _player: Node2D


func _ready() -> void:
	rig = BuckRig.new()
	rig.name = "Rig"
	rig.position = Vector2(0, -lift_px)
	add_child(rig)


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		return
	var d := Ground.dist_m(global_position, _player.global_position)
	if d <= WATCH_M:
		rig.facing = Ground.dir(global_position, _player.global_position)
	else:
		rig.facing = Vector2(0, -1)
	rig.play(&"shred" if d <= SHRED_M else &"idle")
