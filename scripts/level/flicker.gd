extends PointLight2D
## Torch / brazier flicker: energy and size wobble with a little noise, stepped at ~12 fps (pixel-art pace).

@export_range(0.0, 1.0) var amount := 0.3

var _base_energy := -1.0
var _base_scale := 1.0
var _t := 0.0
var _seed := 0.0


func _ready() -> void:
	_base_energy = energy
	_base_scale = texture_scale
	_seed = randf() * 100.0


func _process(delta: float) -> void:
	_t += delta
	if fmod(_t, 1.0 / 12.0) > delta:                  # update at ~12 fps
		return
	var n := sin(_t * 9.1 + _seed) * 0.5 + sin(_t * 23.7 + _seed * 2.0) * 0.3 + randf_range(-0.2, 0.2)
	energy = _base_energy * (1.0 + n * amount * 0.5)
	texture_scale = _base_scale * (1.0 + n * amount * 0.08)
