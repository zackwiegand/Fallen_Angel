class_name LockOn
extends Node
## Hard lock-on (L toggles, ; switches): while locked the player always faces the target, so moving strafes
## around it (boss fights), swings and fireballs go at it. The target only changes on a switch press or when it
## dies / leaves (then the nearest enemy takes over, or the lock drops if none is left), so a crowd on top of the
## player never makes it flicker between enemies (no automatic re-picking = full hysteresis).
## Lives on the player; draws a LockMarker in the player's world.

signal target_changed(target: Node2D)

## Locking picks the nearest enemy within this range (m on the ground).
const RANGE_M := 12.0

var enabled := false
var target: Node2D = null
var player: Node2D
var _marker: LockMarker


## L: lock onto the nearest enemy, or let go.
func toggle() -> void:
	if enabled:
		release()
		return
	var t := Targeting.nearest(get_tree(), player.global_position, RANGE_M)
	if t == null:
		return
	enabled = true
	_set_target(t)


func release() -> void:
	enabled = false
	_set_target(null)


## ;: the next enemy clockwise (on screen) around the player from the current target.
func switch() -> void:
	if not enabled:
		toggle()
		return
	var from := player.global_position
	var base := (target.global_position - from).angle() if is_instance_valid(target) else 0.0
	var best: Node2D = null
	var best_turn := INF
	for e in Targeting.candidates(get_tree(), from, RANGE_M):
		if e == target:
			continue
		var turn := fposmod((e.global_position - from).angle() - base, TAU)
		if turn < best_turn:
			best_turn = turn
			best = e
	if best:
		_set_target(best)


## Ground direction (x = right, y = away, like player.facing) to the target, or ZERO when not locked.
func facing_dir() -> Vector2:
	if not enabled or not is_instance_valid(target):
		return Vector2.ZERO
	var g: Vector2 = player.screen_to_ground(target.global_position - player.global_position)
	return g.normalized() if g.length() > 0.5 else Vector2.ZERO


## Per physics frame: a dead / gone / sleeping target hands over to the nearest one (or drops the lock).
func update() -> void:
	if not enabled:
		return
	if not Targeting.is_valid(target):
		var next := Targeting.nearest(get_tree(), player.global_position, RANGE_M)
		if next:
			_set_target(next)
		else:
			release()
	if _marker == null or not is_instance_valid(_marker):
		_marker = LockMarker.new()
	if _marker.get_parent() != player.get_parent():
		if _marker.get_parent():
			_marker.get_parent().remove_child(_marker)
		player.get_parent().add_child(_marker)
	_marker.target = target


func _set_target(t: Node2D) -> void:
	if t == target:
		return
	target = t
	if _marker and is_instance_valid(_marker):
		_marker.target = t
		_marker.pop()
	target_changed.emit(t)


func _exit_tree() -> void:
	if _marker and is_instance_valid(_marker):
		_marker.queue_free()
