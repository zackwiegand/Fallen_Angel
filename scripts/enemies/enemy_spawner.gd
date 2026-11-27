class_name EnemySpawner
extends Node2D
## Spawns enemies at the level's `enemy_spawn` markers (EnemySpawn: each names its enemy scene). Each enemy
## gets `spawn_point` = its marker (if it has that property) and handles pacing / respawning itself.
## Without markers it falls back to a few gremlins on the floor away from the player.
## Add it as a child of the y-sorted World; it y-sorts its children with the rest of the room.

const MARKER_GROUP := &"enemy_spawn"
const FALLBACK_SCENE := preload("res://scenes/enemies/gremlin.tscn")
## Fallback spots as fractions of the floor's used rect, used when the level has no markers.
const FALLBACK := [Vector2(0.15, 0.25), Vector2(0.85, 0.3), Vector2(0.8, 0.85)]

var enemies: Array[Node2D] = []


func _ready() -> void:
	y_sort_enabled = true
	_spawn_all.call_deferred()      # markers / floor may be added after us


func _spawn_all() -> void:
	var markers := get_tree().get_nodes_in_group(MARKER_GROUP)
	for m: Node in markers:
		var scene: PackedScene = m.get(&"enemy")
		if m is Node2D and scene:
			spawn(scene, (m as Node2D).global_position)
		else:
			push_warning("%s has no enemy scene set" % m.get_path())
	if markers.is_empty():
		for p in fallback_points():
			spawn(FALLBACK_SCENE, p)


func fallback_points() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var floor_layer := get_parent().get_node_or_null(^"Floor") as TileMapLayer
	if floor_layer:
		var r := floor_layer.get_used_rect()
		var ts := Vector2(floor_layer.tile_set.tile_size)
		for f: Vector2 in FALLBACK:
			var cell := Vector2(r.position) + Vector2(r.size) * f
			pts.append(floor_layer.to_global(cell * ts + ts * 0.5))
	return pts


func spawn(scene: PackedScene, at: Vector2) -> Node2D:
	var e: Node2D = scene.instantiate()
	if &"spawn_point" in e:
		e.set(&"spawn_point", at)
	e.position = at - global_position
	add_child(e)
	enemies.append(e)
	return e
