class_name Targeting
## Auto-aim for spells: spells pick their own targets (the player never has to aim) unless a spell says
## otherwise. Distances on the ground plane, in metres.

const DEFAULT_RANGE_M := 12.0


## The nearest living, hittable enemy to `from` (screen px) within `max_m`, or null.
static func nearest(tree: SceneTree, from: Vector2, max_m := DEFAULT_RANGE_M, exclude: Array = []) -> Node2D:
	var best: Node2D = null
	var best_d := max_m
	for e: Node in tree.get_nodes_in_group(&"enemies"):
		var n := e as Node2D
		if n == null or n in exclude or not n.is_inside_tree() or not n.is_visible_in_tree():
			continue
		if n.has_method(&"is_dead") and n.is_dead():
			continue
		if n.process_mode == Node.PROCESS_MODE_DISABLED:       # asleep in another room
			continue
		var d := Ground.dist_m(from, n.global_position)
		if d < best_d:
			best_d = d
			best = n
	return best


## Where to aim at a target: its body (hit point), else its feet.
static func aim_point(target: Node2D) -> Vector2:
	return target.hit_point() if target.has_method(&"hit_point") else target.global_position
