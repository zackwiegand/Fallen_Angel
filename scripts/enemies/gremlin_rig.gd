class_name GremlinRig
extends EnemyRig
## The devil-gremlin's sprite: assets/enemies/gremlin/gremlin.glb (built by blender/enemies/gremlin.py)
## rendered by EnemyRig.
##
## Locomotion clips are in place; move the body at WALK_SPEED / GALLOP_SPEED so the claws stay planted.
## One-shot clips (throw, slash, hit) return to the last looping clip; death holds its last frame.

const WALK_SPEED := 0.429           # m/s that match the baked strides (gremlin.py WALK_SPEED)
const GALLOP_SPEED := 2.167         # (gremlin.py GALLOP_SPEED)
const SHADOW_RADIUS := 8.0
## Seconds into each clip (gremlin.py: limb contact phases, THROW_RELEASE 0.55 of 1.0 s,
## SLASH_HIT 0.45 of 0.6 s).
const ANIM_EVENTS := {
	"walk": [[0.0, &"step"], [0.2, &"step"], [0.4, &"step"], [0.6, &"step"]],
	"gallop": [[0.0, &"step"], [0.2, &"step"]],
	"throw": [[0.55, &"throw_release"]],
	"slash": [[0.27, &"slash_hit"]],
	"death": [[0.98, &"death_done"]],
}

var _held_bone := -1


func _init() -> void:
	scene = preload("res://assets/enemies/gremlin/gremlin.glb")
	canvas_px = 64                  # room for the rear-up throw and the death roll
	cam_target_y = 0.4
	looping = [&"idle", &"walk", &"gallop"]
	anim_events = ANIM_EVENTS


func _rig_ready() -> void:
	_held_bone = skeleton.find_bone("held")


## The throwing claw (where a fireball leaves), relative to this node, in screen px.
func hand_point() -> Vector2:
	return bone_point(_held_bone)


## The throwing claw as [ground offset from the feet (px), height above the ground (px)].
func hand_ground() -> Array:
	return bone_ground(_held_bone)


func _draw() -> void:
	# contact shadow, foreshortened like the ground
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a) * sin(PlayerScript.ELEVATION)) * SHADOW_RADIUS)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
