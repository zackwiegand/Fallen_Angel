@tool
class_name EnemySpawn
extends SpawnMarker
## Level-kit marker where an enemy spawns (group "enemy_spawn"). Pick the enemy scene in the Inspector
## (drag it from scenes/enemies/); EnemySpawner instances it here at game start. The enemy's root gets
## `spawn_point` set to this position if it has one (home for pacing, returning and respawning).

@export var enemy: PackedScene:
	set(v):
		enemy = v
		label = v.resource_path.get_file().get_basename().to_upper() if v else "ENEMY?"
