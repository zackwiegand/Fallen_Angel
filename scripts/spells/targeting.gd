class_name Targeting
## Auto-aim for spells: spells pick their own targets (the player never has to aim) unless a spell says
## otherwise. Distances on the ground plane, in metres.

const DEFAULT_RANGE_M := 12.0


## The nearest living, hittable enemy to `from` (screen px) within `max_m`, or null.
static func nearest(tree: SceneTree, from: Vector2, max_m := DEFAULT_RANGE_M, exclude: Array = []) -> Node2D:
	var best: Node2D = null
	var best_d := max_m
	for n in candidates(tree, from, max_m):
		if n in exclude:
			continue
		var d := Ground.dist_m(from, n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


## Every living, hittable, awake enemy within `max_m` of `from`.
static func candidates(tree: SceneTree, from: Vector2, max_m := DEFAULT_RANGE_M) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		var n := e as Node2D
		if is_valid(n) and Ground.dist_m(from, n.global_position) < max_m:
			out.append(n)
	return out


## Still a target: alive, in the tree, visible, not asleep in another room.
static func is_valid(n: Node2D) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
		return false
	if n.has_method(&"is_dead") and n.is_dead():
		return false
	return n.process_mode != Node.PROCESS_MODE_DISABLED and n.is_in_group(&"enemies")


## Where to aim at a target: its body (hit point), else its feet.
static func aim_point(target: Node2D) -> Vector2:
	return target.hit_point() if target.has_method(&"hit_point") else target.global_position
