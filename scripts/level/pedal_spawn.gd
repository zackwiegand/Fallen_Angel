@tool
class_name PedalSpawn
extends SpawnMarker
## Level-kit marker where a pedal pickup appears (group "pedal_spawn"). Pick the pedal in the Inspector;
## new pedals need their id added to the list here (PedalRegistry ids).

@export_enum("chief_delay", "skyman_phaser") var pedal_id := "chief_delay":
	set(v):
		pedal_id = v
		label = v.to_upper()
		set_meta(&"pedal_id", StringName(v))      # what PedalPickup.spawn_all() reads


func _ready() -> void:
	pedal_id = pedal_id
