class_name ChickenRig
extends EnemyRig
## A Cluck's sprite (hen or rooster): assets/enemies/chicken/<variant>.glb, built by
## blender/enemies/chicken.py, rendered by EnemyRig. Both variants share the rig and clips.
##
## Locomotion is in place: move the body at WALK_SPEED / RUN_SPEED. The kick clip is in place too; the body
## flies forward between kick_launch and kick_land (the clip lifts it off the ground).

const WALK_SPEED := 0.444           # m/s matching the baked strides (chicken.py WALK_SPEED)
const RUN_SPEED := 2.083            # (chicken.py RUN_SPEED)
const KICK_LAUNCH := 0.30           # s into `kick` (chicken.py contract)
const KICK_LAND := 0.75
const SHADOW_RADIUS := 6.0
const ANIM_EVENTS := {
	"walk": [[0.0, &"step"], [0.3, &"step"]],
	"run": [[0.0, &"step"], [0.18, &"step"]],
	"peck": [[0.35, &"peck"]],
	"crow": [[0.2, &"crow"]],
	"kick": [[KICK_LAUNCH, &"kick_launch"], [KICK_LAND, &"kick_land"]],
	"death": [[0.98, &"death_done"]],
}

## &"hen" or &"rooster" (rooster = red comb); set before the node enters the tree.
@export var variant: StringName = &"hen"


func _init() -> void:
	canvas_px = 64                  # fits the flying kick
	cam_target_y = 0.4
	looping = [&"idle", &"walk", &"run"]
	anim_events = ANIM_EVENTS


func _ready() -> void:
	scene = load("res://assets/enemies/chicken/%s.glb" % variant)
	super()


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a) * sin(PlayerScript.ELEVATION)) * SHADOW_RADIUS)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
