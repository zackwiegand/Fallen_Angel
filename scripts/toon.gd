class_name Toon
## Toon palette: the sprite-poc Blender materials (dark, mid, lite bands; linear values).
## glTF can't carry the Blender node trees, so imported materials are swapped by name for
## shared toon ShaderMaterials. Gear items can recolour by mapping a material name to another entry.

const SHADER := preload("res://shaders/toon.gdshader")

const PALETTE := {
	# name: [dark, mid, lite, spec, bands]
	"Armor": [Vector3(0.006, 0.006, 0.009), Vector3(0.028, 0.03, 0.04), Vector3(0.13, 0.14, 0.19), true],
	"Steel": [Vector3(0.04, 0.04, 0.05), Vector3(0.18, 0.18, 0.2), Vector3(0.6, 0.6, 0.63), true],
	"Leather": [Vector3(0.01, 0.005, 0.003), Vector3(0.05, 0.025, 0.015), Vector3(0.13, 0.07, 0.04), false],
	"Bracer": [Vector3(0.02, 0.008, 0.003), Vector3(0.085, 0.036, 0.014), Vector3(0.22, 0.11, 0.045), false],
	"Sole": [Vector3(0.004, 0.004, 0.004), Vector3(0.014, 0.013, 0.012), Vector3(0.04, 0.038, 0.035), false],
	"Skin": [Vector3(0.13, 0.05, 0.03), Vector3(0.42, 0.2, 0.12), Vector3(0.75, 0.45, 0.3), false],
	"Beard": [Vector3(0.22, 0.22, 0.25), Vector3(0.55, 0.55, 0.56), Vector3(0.92, 0.92, 0.88), false, Vector2(0.22, 0.62)],
	"Cloth": [Vector3(0.02, 0.006, 0.006), Vector3(0.08, 0.025, 0.022), Vector3(0.2, 0.07, 0.06), false],
	"GuitarRed": [Vector3(0.12, 0.0, 0.006), Vector3(0.5, 0.01, 0.02), Vector3(0.82, 0.05, 0.04), true],
	"Ebony": [Vector3(0.004, 0.004, 0.005), Vector3(0.02, 0.02, 0.022), Vector3(0.08, 0.08, 0.09), false],
	"Chrome": [Vector3(0.08, 0.08, 0.09), Vector3(0.4, 0.4, 0.42), Vector3(0.92, 0.92, 0.95), true],
	"AxeBlack": [Vector3(0.003, 0.003, 0.004), Vector3(0.012, 0.013, 0.016), Vector3(0.055, 0.062, 0.08), true],
	# the crowned revenant, player character (blender/revenant/revenant.py)
	"RevPlate": [Vector3(0.012, 0.013, 0.018), Vector3(0.06, 0.065, 0.08), Vector3(0.3, 0.33, 0.4), true],
	"RevIron": [Vector3(0.03, 0.018, 0.01), Vector3(0.16, 0.09, 0.045), Vector3(0.55, 0.36, 0.17), true],
	"RevBone": [Vector3(0.12, 0.11, 0.075), Vector3(0.5, 0.47, 0.37), Vector3(0.88, 0.85, 0.72), false],
	"RevVoid": [Vector3(0.002, 0.003, 0.002), Vector3(0.006, 0.01, 0.007), Vector3(0.02, 0.03, 0.022), false],
	"RevCloak": [Vector3(0.004, 0.006, 0.006), Vector3(0.02, 0.028, 0.026), Vector3(0.07, 0.095, 0.085), false],
	"RevTabard": [Vector3(0.006, 0.012, 0.008), Vector3(0.03, 0.06, 0.035), Vector3(0.09, 0.17, 0.1), false],
	"RevLeather": [Vector3(0.01, 0.006, 0.004), Vector3(0.045, 0.026, 0.016), Vector3(0.12, 0.075, 0.045), false],
	"RevBlood": [Vector3(0.03, 0.002, 0.004), Vector3(0.13, 0.01, 0.02), Vector3(0.34, 0.04, 0.05), false],
	# recolour variants used by gear items
	"BonePlate": [Vector3(0.09, 0.07, 0.045), Vector3(0.36, 0.31, 0.22), Vector3(0.78, 0.72, 0.56), true],
	"Oxblood": [Vector3(0.03, 0.003, 0.003), Vector3(0.14, 0.015, 0.012), Vector3(0.34, 0.05, 0.04), false],
	# effect pedals (blender/pedals/build_pedals.py)
	"ChiefWhite": [Vector3(0.2, 0.21, 0.24), Vector3(0.58, 0.6, 0.64), Vector3(0.92, 0.92, 0.9), false],
	"ChiefBlue": [Vector3(0.004, 0.015, 0.09), Vector3(0.02, 0.09, 0.42), Vector3(0.1, 0.3, 0.85), false],
	"Rubber": [Vector3(0.004, 0.004, 0.005), Vector3(0.012, 0.012, 0.014), Vector3(0.035, 0.035, 0.04), false],
	"KnobBlack": [Vector3(0.004, 0.004, 0.005), Vector3(0.018, 0.018, 0.02), Vector3(0.12, 0.12, 0.13), true],
	"KnobSilver": [Vector3(0.12, 0.12, 0.14), Vector3(0.45, 0.45, 0.48), Vector3(0.85, 0.85, 0.88), true],
	"SkymanPurple": [Vector3(0.02, 0.004, 0.05), Vector3(0.09, 0.02, 0.22), Vector3(0.34, 0.12, 0.65), true],
	"SkymanLilac": [Vector3(0.15, 0.08, 0.3), Vector3(0.42, 0.3, 0.72), Vector3(0.78, 0.65, 0.98), false],
	# bypassed (unlit) pedal LEDs; PedalView swaps "Led<x>" -> "Led<x>Off"
	"LedRedOff": [Vector3(0.03, 0.004, 0.004), Vector3(0.1, 0.01, 0.01), Vector3(0.2, 0.03, 0.03), false],
	"LedVioletOff": [Vector3(0.025, 0.01, 0.04), Vector3(0.08, 0.035, 0.13), Vector3(0.18, 0.08, 0.26), false],
	# enemies: devil-gremlin (blender/enemies/gremlin.py)
	"GremlinSkin": [Vector3(0.035, 0.002, 0.003), Vector3(0.17, 0.012, 0.01), Vector3(0.45, 0.045, 0.028), false],
	"GremlinHorn": [Vector3(0.1, 0.075, 0.045), Vector3(0.42, 0.35, 0.22), Vector3(0.82, 0.74, 0.54), false],
	# enemies: Buck's Clucks, hen + rooster (blender/enemies/chicken.py); also uses Ebony
	"HenFeather": [Vector3(0.25, 0.22, 0.17), Vector3(0.62, 0.58, 0.48), Vector3(0.95, 0.92, 0.82), false],
	"RoosterFeather": [Vector3(0.06, 0.015, 0.004), Vector3(0.32, 0.09, 0.02), Vector3(0.75, 0.32, 0.07), false],
	"RoosterTail": [Vector3(0.003, 0.01, 0.008), Vector3(0.012, 0.05, 0.035), Vector3(0.05, 0.17, 0.11), true],
	"ChickenBeak": [Vector3(0.2, 0.07, 0.0), Vector3(0.7, 0.33, 0.02), Vector3(1.0, 0.66, 0.1), false],
	"ChickenComb": [Vector3(0.12, 0.0, 0.0), Vector3(0.55, 0.01, 0.01), Vector3(0.95, 0.08, 0.05), false],
	# Buck, the park's boss (blender/enemies/buck.py); also uses Ebony, Chrome
	"BuckSuit": [Vector3(0.006, 0.006, 0.012), Vector3(0.03, 0.03, 0.05), Vector3(0.1, 0.1, 0.16), false],
	"BuckMask": [Vector3(0.22, 0.22, 0.24), Vector3(0.62, 0.62, 0.64), Vector3(0.93, 0.93, 0.9), false],
	"BuckGlove": [Vector3(0.3, 0.3, 0.32), Vector3(0.75, 0.75, 0.76), Vector3(1.0, 1.0, 0.98), false],
	"BuckRed": [Vector3(0.2, 0.0, 0.005), Vector3(0.75, 0.025, 0.025), Vector3(1.0, 0.13, 0.09), false],
	"BuckWhite": [Vector3(0.3, 0.27, 0.24), Vector3(0.78, 0.74, 0.68), Vector3(1.0, 0.98, 0.92), false],
	"GoobsonWhite": [Vector3(0.32, 0.32, 0.35), Vector3(0.8, 0.8, 0.82), Vector3(1.0, 1.0, 1.0), true],
	# park rides: roller coaster (blender/park/coaster.py), sky buckets (blender/park/sky_bucket.py)
	"CoasterRed": [Vector3(0.16, 0.0, 0.005), Vector3(0.7, 0.02, 0.025), Vector3(1.0, 0.14, 0.1), true],
	"CoasterWhite": [Vector3(0.3, 0.28, 0.25), Vector3(0.78, 0.75, 0.7), Vector3(1.0, 0.98, 0.93), false],
	"CoasterYellow": [Vector3(0.25, 0.12, 0.0), Vector3(0.8, 0.5, 0.03), Vector3(1.0, 0.85, 0.2), false],
	"CoasterWood": [Vector3(0.06, 0.03, 0.012), Vector3(0.22, 0.12, 0.05), Vector3(0.45, 0.28, 0.13), false],
	# park booths + props (blender/park/park_common.py)
	"BoothWood": [Vector3(0.08, 0.035, 0.012), Vector3(0.3, 0.15, 0.06), Vector3(0.58, 0.34, 0.15), false],
	"BoothDark": [Vector3(0.012, 0.006, 0.004), Vector3(0.05, 0.025, 0.014), Vector3(0.14, 0.075, 0.04), false],
	"BoothWall": [Vector3(0.012, 0.003, 0.016), Vector3(0.055, 0.014, 0.07), Vector3(0.16, 0.05, 0.2), false],
	"AwningBlue": [Vector3(0.0, 0.02, 0.1), Vector3(0.02, 0.13, 0.5), Vector3(0.12, 0.38, 0.95), false],
	"AwningGreen": [Vector3(0.0, 0.05, 0.01), Vector3(0.02, 0.3, 0.06), Vector3(0.15, 0.7, 0.2), false],
	"AwningPurple": [Vector3(0.025, 0.0, 0.05), Vector3(0.16, 0.02, 0.32), Vector3(0.45, 0.12, 0.75), false],
	"AwningOrange": [Vector3(0.2, 0.04, 0.0), Vector3(0.75, 0.22, 0.01), Vector3(1.0, 0.55, 0.1), false],
	"Iron": [Vector3(0.006, 0.006, 0.01), Vector3(0.03, 0.03, 0.045), Vector3(0.12, 0.12, 0.16), true],
	"Gold": [Vector3(0.2, 0.09, 0.0), Vector3(0.6, 0.36, 0.03), Vector3(1.0, 0.8, 0.25), true],
	"PlushPink": [Vector3(0.25, 0.04, 0.1), Vector3(0.75, 0.25, 0.45), Vector3(1.0, 0.6, 0.78), false],
	"PlushTeal": [Vector3(0.0, 0.1, 0.1), Vector3(0.05, 0.45, 0.42), Vector3(0.35, 0.85, 0.78), false],
	"PlushLilac": [Vector3(0.1, 0.06, 0.2), Vector3(0.35, 0.25, 0.65), Vector3(0.7, 0.6, 0.95), false],
	"BowlWater": [Vector3(0.0, 0.05, 0.12), Vector3(0.05, 0.3, 0.6), Vector3(0.4, 0.75, 1.0), false],
	"BowlGreen": [Vector3(0.0, 0.08, 0.04), Vector3(0.06, 0.45, 0.25), Vector3(0.4, 0.9, 0.6), false],
	"Goldfish": [Vector3(0.3, 0.06, 0.0), Vector3(0.9, 0.3, 0.0), Vector3(1.0, 0.6, 0.15), false],
	"Basketball": [Vector3(0.18, 0.04, 0.0), Vector3(0.72, 0.24, 0.02), Vector3(1.0, 0.5, 0.15), false],
	"Shingle": [Vector3(0.01, 0.008, 0.014), Vector3(0.05, 0.04, 0.06), Vector3(0.15, 0.12, 0.17), false],
	"BarnRed": [Vector3(0.08, 0.0, 0.0), Vector3(0.38, 0.02, 0.02), Vector3(0.7, 0.08, 0.05), false],
	"Straw": [Vector3(0.25, 0.15, 0.01), Vector3(0.7, 0.5, 0.1), Vector3(1.0, 0.85, 0.35), false],
	"Popcorn": [Vector3(0.4, 0.33, 0.15), Vector3(0.85, 0.78, 0.45), Vector3(1.0, 0.97, 0.78), false],
	"Glass": [Vector3(0.12, 0.18, 0.22), Vector3(0.35, 0.48, 0.55), Vector3(0.75, 0.9, 0.95), true],
	"DoorStone": [Vector3(0.03, 0.028, 0.035), Vector3(0.13, 0.12, 0.15), Vector3(0.32, 0.3, 0.36), false],
	"DoorStoneDark": [Vector3(0.012, 0.01, 0.016), Vector3(0.05, 0.045, 0.06), Vector3(0.14, 0.13, 0.17), false],
	# dungeon props (blender/dungeon/dungeon_props.py)
	"Moss": [Vector3(0.008, 0.02, 0.004), Vector3(0.04, 0.11, 0.02), Vector3(0.12, 0.28, 0.06), false],
	"Bone": [Vector3(0.12, 0.1, 0.07), Vector3(0.45, 0.4, 0.3), Vector3(0.85, 0.8, 0.66), false],
	"Blood": [Vector3(0.03, 0.0, 0.002), Vector3(0.16, 0.005, 0.01), Vector3(0.4, 0.03, 0.03), true],
	"Puddle": [Vector3(0.006, 0.012, 0.02), Vector3(0.03, 0.06, 0.09), Vector3(0.25, 0.35, 0.45), true],
	"Web": [Vector3(0.18, 0.18, 0.2), Vector3(0.5, 0.5, 0.54), Vector3(0.85, 0.85, 0.88), false],
	"Rope": [Vector3(0.12, 0.07, 0.03), Vector3(0.38, 0.25, 0.1), Vector3(0.7, 0.52, 0.26), false],
	"Book1": [Vector3(0.05, 0.0, 0.0), Vector3(0.25, 0.03, 0.03), Vector3(0.5, 0.1, 0.08), false],
	"Book2": [Vector3(0.0, 0.02, 0.05), Vector3(0.03, 0.1, 0.25), Vector3(0.1, 0.25, 0.5), false],
	"Book3": [Vector3(0.02, 0.03, 0.0), Vector3(0.12, 0.16, 0.03), Vector3(0.3, 0.38, 0.1), false],
}
const EMISSIVE := {
	"Eye": Vector3(1.0, 0.05, 0.0),
	"LedRed": Vector3(1.0, 0.06, 0.03), "LedViolet": Vector3(1.0, 0.62, 1.0),
	"GremlinEye": Vector3(1.0, 0.82, 0.1), "GremlinMaw": Vector3(1.0, 0.32, 0.02), "GremlinFire": Vector3(1.0, 0.6, 0.12),
	"ChickenEye": Vector3(1.0, 0.06, 0.02), "BuckButton": Vector3(1.0, 0.05, 0.04),
	"LampGlow": Vector3(1.0, 0.78, 0.38), "BulbGlow": Vector3(1.0, 0.9, 0.55),
	"Flame": Vector3(1.0, 0.55, 0.12), "FlameCore": Vector3(1.0, 0.9, 0.5), "SpotLens": Vector3(1.0, 0.95, 0.8),
	"RuneGlow": Vector3(0.72, 0.42, 1.0),
	"SoulFire": Vector3(0.3, 1.0, 0.45),
}

static var _cache := {}


static func material(mat_name: String) -> Material:
	if _cache.has(mat_name):
		return _cache[mat_name]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	if EMISSIVE.has(mat_name):
		m.set_shader_parameter("emissive", true)
		m.set_shader_parameter("emit_color", EMISSIVE[mat_name])
	elif PALETTE.has(mat_name):
		var p: Array = PALETTE[mat_name]
		m.set_shader_parameter("dark", p[0])
		m.set_shader_parameter("mid", p[1])
		m.set_shader_parameter("lite", p[2])
		m.set_shader_parameter("spec", p[3])
		if p.size() > 4:
			m.set_shader_parameter("bands", p[4])
	else:
		push_warning("Toon: no palette entry for material '%s'" % mat_name)
	_cache[mat_name] = m
	return m


## Replace every imported surface material under root with its toon material.
## recolor maps imported material names to other palette entries, e.g. {"Armor": "BonePlate"}.
static func apply(root: Node, recolor := {}) -> void:
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mat_name := src.resource_name if src else ""
			mi.set_surface_override_material(i, material(recolor.get(mat_name, mat_name)))
