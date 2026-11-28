extends SceneTree
## Renders the tile atlases from 3D (blender/tiles/build_tiles.py -> assets/tiles_src/*.glb) with the game camera
## (ortho, 38 deg down, METRES_PER_PX) and toon materials, into the SAME atlas layouts the TileSets use:
##   assets/env/dungeon_tiles.png + dungeon_tiles_n.png      (layout: tools/build_dungeon.gd header)
##   assets/env/park_tiles.png    + park_tiles_n.png         (layout: tools/build_park.gd header)
## Needs a window (3D rendering):  godot --path . -s tools/bake_tiles.gd [-- tiles | decals]
## Also the decal atlases (assets/env/{dungeon,park}_decals.png + _n.png, layouts in the build_dungeon / build_park
## headers) and the dungeon pillar + park curb cells.
## Seams: every block is rendered as 3x3 copies one period apart and the middle is kept, so pieces that straddle
## a block edge (and their height spilling into the next row on screen) are completed by the neighbour copy.
## Normal maps (for 2D lights, CanvasTexture.normal_texture): RGB = (right, UP on screen, toward the viewer) * 0.5
## + 0.5, Godot's 2D convention (checked: a light above brightens up-facing normals with no flip). Ground-aligned:
## flat ground = (0, 0, 1); a wall face (toward the camera) = (0, -1, 0), i.e. lit by lights in the room below it.
## Restore the old procedural art with tools/build_dungeon.gd / build_park.gd `art`.

const SRC := "res://assets/tiles_src/"
const DUNGEON := "res://assets/env/dungeon_tiles.png"
const PARK := "res://assets/env/park_tiles.png"
const T := 16
const OUTLINE := Color("0d080d")
const FLAT_N := Color(0.5, 0.5, 1.0, 1.0)

## Toon colours per material (linear, like Toon.PALETTE): [dark, mid, lite, bands (thresholds)]. Ground bands are
## set so flat ground is the mid tone, bumps toward the light lite, away dark; values stay below the characters'.
const GROUND := Vector2(0.55, 0.82)
const FACE := Vector2(0.45, 0.8)
const TILE_PALETTE := {
	"Cobble": [Vector3(0.011, 0.010, 0.014), Vector3(0.032, 0.030, 0.040), Vector3(0.072, 0.067, 0.082), GROUND],
	"CobbleWorn": [Vector3(0.010, 0.008, 0.009), Vector3(0.026, 0.022, 0.026), Vector3(0.055, 0.048, 0.055), GROUND],
	"Mortar": [Vector3(0.003, 0.003, 0.004), Vector3(0.006, 0.005, 0.007), Vector3(0.011, 0.010, 0.013), GROUND],
	"Hole": [Vector3(0.002, 0.002, 0.002), Vector3(0.004, 0.003, 0.004), Vector3(0.007, 0.006, 0.007), GROUND],
	"Moss": [Vector3(0.006, 0.013, 0.004), Vector3(0.016, 0.034, 0.010), Vector3(0.038, 0.070, 0.022), GROUND],
	"Grass": [Vector3(0.008, 0.016, 0.005), Vector3(0.019, 0.036, 0.010), Vector3(0.036, 0.064, 0.018), GROUND],
	"GrassTuft": [Vector3(0.011, 0.022, 0.006), Vector3(0.028, 0.052, 0.014), Vector3(0.058, 0.105, 0.030), Vector2(0.5, 0.8)],
	"GrassDark": [Vector3(0.004, 0.009, 0.003), Vector3(0.009, 0.018, 0.005), Vector3(0.016, 0.030, 0.008), GROUND],
	"Clover": [Vector3(0.02, 0.045, 0.012), Vector3(0.05, 0.10, 0.03), Vector3(0.09, 0.17, 0.05), GROUND],
	"Dirt": [Vector3(0.018, 0.011, 0.007), Vector3(0.042, 0.027, 0.016), Vector3(0.080, 0.053, 0.030), GROUND],
	"DirtDark": [Vector3(0.010, 0.006, 0.004), Vector3(0.020, 0.013, 0.008), Vector3(0.034, 0.022, 0.013), GROUND],
	"Pebble": [Vector3(0.028, 0.024, 0.020), Vector3(0.075, 0.065, 0.054), Vector3(0.15, 0.13, 0.108), Vector2(0.45, 0.8)],
	"Grit": [Vector3(0.05, 0.04, 0.03), Vector3(0.11, 0.09, 0.07), Vector3(0.2, 0.17, 0.13), Vector2(0.4, 0.8)],
	"PebbleDark": [Vector3(0.014, 0.012, 0.010), Vector3(0.036, 0.031, 0.026), Vector3(0.075, 0.065, 0.054), Vector2(0.45, 0.8)],
	"BoardRed": [Vector3(0.028, 0.004, 0.005), Vector3(0.085, 0.012, 0.014), Vector3(0.15, 0.03, 0.028), GROUND],
	"BoardCream": [Vector3(0.045, 0.036, 0.024), Vector3(0.11, 0.092, 0.06), Vector3(0.19, 0.16, 0.105), GROUND],
	"BoardGap": [Vector3(0.004, 0.003, 0.004), Vector3(0.008, 0.006, 0.008), Vector3(0.012, 0.01, 0.012), GROUND],
	"BoardScuff": [Vector3(0.018, 0.012, 0.010), Vector3(0.03, 0.022, 0.018), Vector3(0.05, 0.04, 0.032), GROUND],
	"WallStone": [Vector3(0.012, 0.011, 0.016), Vector3(0.038, 0.034, 0.048), Vector3(0.085, 0.079, 0.104), FACE],
	"WallStoneDark": [Vector3(0.008, 0.007, 0.010), Vector3(0.025, 0.022, 0.031), Vector3(0.056, 0.051, 0.066), FACE],
	"WallMortar": [Vector3(0.003, 0.003, 0.004), Vector3(0.006, 0.005, 0.007), Vector3(0.010, 0.009, 0.012), FACE],
	"WallCap": [Vector3(0.026, 0.024, 0.031), Vector3(0.07, 0.065, 0.08), Vector3(0.14, 0.13, 0.155), FACE],
	"HedgeCore": [Vector3(0.002, 0.005, 0.002), Vector3(0.004, 0.009, 0.003), Vector3(0.007, 0.015, 0.005), FACE],
	"Hedge": [Vector3(0.004, 0.010, 0.003), Vector3(0.012, 0.028, 0.008), Vector3(0.030, 0.064, 0.018), FACE],
	"HedgeTop": [Vector3(0.006, 0.014, 0.004), Vector3(0.017, 0.038, 0.011), Vector3(0.040, 0.082, 0.024), FACE],
	"HedgeLite": [Vector3(0.012, 0.026, 0.006), Vector3(0.034, 0.068, 0.016), Vector3(0.075, 0.13, 0.034), FACE],
	"Iron": [Vector3(0.006, 0.006, 0.008), Vector3(0.020, 0.020, 0.026), Vector3(0.060, 0.060, 0.075), FACE],
	"Gold": [Vector3(0.2, 0.09, 0.0), Vector3(0.6, 0.36, 0.03), Vector3(1.0, 0.8, 0.25), FACE],
	# pillars + curbs
	"PillarBreak": [Vector3(0.03, 0.028, 0.036), Vector3(0.085, 0.08, 0.1), Vector3(0.17, 0.16, 0.19), FACE],
	"Curb": [Vector3(0.014, 0.013, 0.017), Vector3(0.045, 0.042, 0.052), Vector3(0.11, 0.105, 0.125), GROUND],
	# decals: dungeon
	"MossLite": [Vector3(0.012, 0.026, 0.007), Vector3(0.03, 0.06, 0.016), Vector3(0.06, 0.11, 0.03), GROUND],
	"Blood": [Vector3(0.03, 0.002, 0.003), Vector3(0.075, 0.006, 0.007), Vector3(0.13, 0.014, 0.012), GROUND],
	"BloodWet": [Vector3(0.12, 0.02, 0.02), Vector3(0.28, 0.06, 0.05), Vector3(0.5, 0.2, 0.16), GROUND],
	"Crack": [Vector3(0.001, 0.001, 0.002), Vector3(0.003, 0.003, 0.004), Vector3(0.006, 0.005, 0.007), GROUND],
	"WaterDeep": [Vector3(0.004, 0.006, 0.01), Vector3(0.008, 0.012, 0.02), Vector3(0.016, 0.024, 0.036), GROUND],
	"Water": [Vector3(0.01, 0.016, 0.028), Vector3(0.022, 0.034, 0.055), Vector3(0.045, 0.065, 0.1), GROUND],
	"WaterSheen": [Vector3(0.08, 0.1, 0.14), Vector3(0.16, 0.2, 0.26), Vector3(0.3, 0.36, 0.45), GROUND],
	"Bone": [Vector3(0.09, 0.08, 0.055), Vector3(0.3, 0.27, 0.19), Vector3(0.62, 0.57, 0.42), Vector2(0.45, 0.8)],
	"BoneDark": [Vector3(0.03, 0.026, 0.018), Vector3(0.09, 0.08, 0.055), Vector3(0.19, 0.17, 0.12), Vector2(0.45, 0.8)],
	"Socket": [Vector3(0.002, 0.002, 0.002), Vector3(0.004, 0.003, 0.003), Vector3(0.008, 0.006, 0.006), GROUND],
	"RubbleStone": [Vector3(0.015, 0.014, 0.018), Vector3(0.048, 0.044, 0.056), Vector3(0.11, 0.1, 0.125), Vector2(0.45, 0.8)],
	"RubbleDark": [Vector3(0.008, 0.007, 0.01), Vector3(0.025, 0.022, 0.03), Vector3(0.06, 0.055, 0.07), Vector2(0.45, 0.8)],
	# decals: park
	"Stem": [Vector3(0.006, 0.02, 0.004), Vector3(0.018, 0.05, 0.01), Vector3(0.04, 0.1, 0.02), GROUND],
	"PetalRed": [Vector3(0.12, 0.005, 0.004), Vector3(0.4, 0.02, 0.015), Vector3(0.75, 0.08, 0.05), GROUND],
	"PetalRedLite": [Vector3(0.4, 0.06, 0.03), Vector3(0.8, 0.2, 0.1), Vector3(1.0, 0.45, 0.3), GROUND],
	"PetalYellow": [Vector3(0.2, 0.1, 0.0), Vector3(0.55, 0.35, 0.02), Vector3(0.9, 0.7, 0.12), GROUND],
	"PetalYellowLite": [Vector3(0.5, 0.35, 0.05), Vector3(0.9, 0.7, 0.2), Vector3(1.0, 0.92, 0.5), GROUND],
	"PetalWhite": [Vector3(0.18, 0.18, 0.17), Vector3(0.45, 0.44, 0.41), Vector3(0.8, 0.79, 0.74), GROUND],
	"PetalWhiteLite": [Vector3(0.4, 0.4, 0.38), Vector3(0.8, 0.8, 0.76), Vector3(1.0, 1.0, 0.96), GROUND],
	"Popcorn": [Vector3(0.2, 0.17, 0.08), Vector3(0.6, 0.53, 0.3), Vector3(0.92, 0.86, 0.62), Vector2(0.45, 0.8)],
	"PopcornDark": [Vector3(0.12, 0.07, 0.01), Vector3(0.38, 0.24, 0.04), Vector3(0.65, 0.45, 0.12), Vector2(0.45, 0.8)],
	"BoxRed": [Vector3(0.1, 0.005, 0.005), Vector3(0.35, 0.02, 0.02), Vector3(0.65, 0.07, 0.05), Vector2(0.45, 0.8)],
	"BoxWhite": [Vector3(0.2, 0.2, 0.19), Vector3(0.55, 0.55, 0.52), Vector3(0.85, 0.85, 0.8), Vector2(0.45, 0.8)],
	"ConfettiRed": [Vector3(0.3, 0.02, 0.02), Vector3(0.6, 0.05, 0.04), Vector3(0.9, 0.15, 0.1), GROUND],
	"ConfettiYellow": [Vector3(0.4, 0.28, 0.02), Vector3(0.8, 0.6, 0.08), Vector3(1.0, 0.85, 0.25), GROUND],
	"ConfettiBlue": [Vector3(0.02, 0.1, 0.3), Vector3(0.05, 0.25, 0.6), Vector3(0.15, 0.45, 0.9), GROUND],
	"ConfettiPink": [Vector3(0.3, 0.05, 0.2), Vector3(0.65, 0.15, 0.45), Vector3(0.95, 0.4, 0.75), GROUND],
	"FeatherWhite": [Vector3(0.2, 0.19, 0.17), Vector3(0.5, 0.48, 0.43), Vector3(0.85, 0.83, 0.76), GROUND],
	"FeatherRusset": [Vector3(0.08, 0.02, 0.004), Vector3(0.25, 0.07, 0.012), Vector3(0.5, 0.17, 0.04), GROUND],
	"FeatherQuill": [Vector3(0.3, 0.28, 0.22), Vector3(0.6, 0.57, 0.48), Vector3(0.9, 0.88, 0.8), GROUND],
	"Ticket": [Vector3(0.25, 0.15, 0.01), Vector3(0.6, 0.42, 0.04), Vector3(0.9, 0.72, 0.15), GROUND],
	"TicketRed": [Vector3(0.15, 0.01, 0.01), Vector3(0.4, 0.03, 0.03), Vector3(0.7, 0.1, 0.07), GROUND],
	"Track": [Vector3(0.006, 0.004, 0.002), Vector3(0.012, 0.008, 0.005), Vector3(0.02, 0.014, 0.009), GROUND],
	"PathCrack": [Vector3(0.006, 0.004, 0.003), Vector3(0.01, 0.007, 0.005), Vector3(0.016, 0.011, 0.008), GROUND],
	"Wrapper": [Vector3(0.3, 0.22, 0.01), Vector3(0.7, 0.55, 0.05), Vector3(1.0, 0.85, 0.25), Vector2(0.45, 0.8)],
	"WrapperDark": [Vector3(0.12, 0.08, 0.005), Vector3(0.35, 0.24, 0.02), Vector3(0.6, 0.45, 0.08), Vector2(0.45, 0.8)],
	"BalloonRed": [Vector3(0.12, 0.006, 0.005), Vector3(0.45, 0.03, 0.025), Vector3(0.85, 0.12, 0.08), Vector2(0.45, 0.8)],
	"BalloonYellow": [Vector3(0.25, 0.15, 0.0), Vector3(0.65, 0.45, 0.03), Vector3(0.95, 0.8, 0.2), Vector2(0.45, 0.8)],
	"BalloonBlue": [Vector3(0.01, 0.06, 0.2), Vector3(0.04, 0.2, 0.55), Vector3(0.15, 0.45, 0.9), Vector2(0.45, 0.8)],
	"BalloonPink": [Vector3(0.2, 0.03, 0.12), Vector3(0.55, 0.12, 0.38), Vector3(0.9, 0.4, 0.7), Vector2(0.45, 0.8)],
	"BalloonShine": [Vector3(0.6, 0.6, 0.6), Vector3(0.9, 0.9, 0.9), Vector3(1.0, 1.0, 1.0), GROUND],
	"String": [Vector3(0.2, 0.2, 0.19), Vector3(0.45, 0.45, 0.42), Vector3(0.7, 0.7, 0.66), GROUND],
}

## Decal atlas cells (col, row) -> [glb, footprint cells, outline?]: must match blender/tiles/build_tiles.py
## DECALS_*. Raised objects get a 1 px dark outline (like the characters); flat stains / cracks / water don't.
const DECALS_DUNGEON := {
	Vector2i(0, 0): ["decal_moss_tuft_0", Vector2i(1, 1), false], Vector2i(1, 0): ["decal_moss_tuft_1", Vector2i(1, 1), false],
	Vector2i(2, 0): ["decal_moss_tuft_2", Vector2i(1, 1), false], Vector2i(3, 0): ["decal_moss_tuft_3", Vector2i(1, 1), false],
	Vector2i(4, 0): ["decal_moss_patch", Vector2i(2, 2), false],
	Vector2i(6, 0): ["decal_wall_moss_0", Vector2i(1, 1), false], Vector2i(7, 0): ["decal_wall_moss_1", Vector2i(1, 1), false],
	Vector2i(0, 1): ["decal_blood_splat_0", Vector2i(1, 1), false], Vector2i(1, 1): ["decal_blood_splat_1", Vector2i(1, 1), false],
	Vector2i(2, 1): ["decal_blood_splat_2", Vector2i(1, 1), false], Vector2i(3, 1): ["decal_blood_smear", Vector2i(1, 1), false],
	Vector2i(6, 1): ["decal_blood_pool", Vector2i(2, 1), false],
	Vector2i(0, 2): ["decal_crack_0", Vector2i(1, 1), false], Vector2i(1, 2): ["decal_crack_1", Vector2i(1, 1), false],
	Vector2i(2, 2): ["decal_crack_2", Vector2i(1, 1), false], Vector2i(3, 2): ["decal_crack_3", Vector2i(1, 1), false],
	Vector2i(4, 2): ["decal_puddle_dungeon", Vector2i(2, 1), false],
	Vector2i(7, 2): ["decal_skull", Vector2i(1, 1), true],
	Vector2i(0, 3): ["decal_loose_bones_0", Vector2i(1, 1), true], Vector2i(1, 3): ["decal_loose_bones_1", Vector2i(1, 1), true],
	Vector2i(2, 3): ["decal_chain", Vector2i(2, 1), true],
	Vector2i(4, 3): ["decal_rubble_0", Vector2i(1, 1), true], Vector2i(5, 3): ["decal_rubble_1", Vector2i(1, 1), true],
	Vector2i(6, 3): ["decal_rubble_2", Vector2i(1, 1), true], Vector2i(7, 3): ["decal_rubble_3", Vector2i(1, 1), true],
	Vector2i(0, 4): ["decal_bone_pile", Vector2i(3, 2), true],
	Vector2i(3, 4): ["decal_bone_pile", Vector2i(3, 2), true, "mirror"],
}
const DECALS_PARK := {
	Vector2i(0, 0): ["decal_flowers_0", Vector2i(1, 1), true], Vector2i(1, 0): ["decal_flowers_1", Vector2i(1, 1), true],
	Vector2i(2, 0): ["decal_flowers_2", Vector2i(1, 1), true], Vector2i(3, 0): ["decal_flowers_3", Vector2i(1, 1), true],
	Vector2i(4, 0): ["decal_popcorn_0", Vector2i(1, 1), true], Vector2i(5, 0): ["decal_popcorn_1", Vector2i(1, 1), true],
	Vector2i(6, 0): ["decal_confetti_0", Vector2i(1, 1), false], Vector2i(7, 0): ["decal_confetti_1", Vector2i(1, 1), false],
	Vector2i(0, 1): ["decal_feathers_white_0", Vector2i(1, 1), true], Vector2i(1, 1): ["decal_feathers_white_1", Vector2i(1, 1), true],
	Vector2i(2, 1): ["decal_feathers_russet_0", Vector2i(1, 1), true], Vector2i(3, 1): ["decal_feathers_russet_1", Vector2i(1, 1), true],
	Vector2i(4, 1): ["decal_tickets_0", Vector2i(1, 1), true], Vector2i(5, 1): ["decal_tickets_1", Vector2i(1, 1), true],
	Vector2i(6, 1): ["decal_tracks_0", Vector2i(1, 1), false], Vector2i(7, 1): ["decal_tracks_1", Vector2i(1, 1), false],
	Vector2i(0, 2): ["decal_pathcrack_0", Vector2i(1, 1), false], Vector2i(1, 2): ["decal_pathcrack_1", Vector2i(1, 1), false],
	Vector2i(2, 2): ["decal_puddle_park", Vector2i(2, 1), false],
	Vector2i(4, 2): ["decal_litter_cup", Vector2i(1, 1), true], Vector2i(5, 2): ["decal_litter_wrapper", Vector2i(1, 1), true],
	Vector2i(6, 2): ["decal_drumsticks", Vector2i(1, 1), true],
	Vector2i(0, 3): ["decal_park_tufts_0", Vector2i(1, 1), false], Vector2i(1, 3): ["decal_park_tufts_1", Vector2i(1, 1), false],
	Vector2i(2, 3): ["decal_park_tufts_2", Vector2i(1, 1), false], Vector2i(3, 3): ["decal_park_tufts_3", Vector2i(1, 1), false],
	Vector2i(4, 3): ["decal_balloon_0", Vector2i(1, 1), true], Vector2i(5, 3): ["decal_balloon_1", Vector2i(1, 1), true],
	Vector2i(6, 3): ["decal_balloon_2", Vector2i(1, 1), true], Vector2i(7, 3): ["decal_balloon_3", Vector2i(1, 1), true],
}
## Contact-shadow cells keep their (semi-transparent) pixels: a shadow has no 3D form to render.
const KEEP_DUNGEON := [Vector2i(6, 2)]
const KEEP_PARK := [Vector2i(7, 2)]

const NORMAL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
vec3 to_linear(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 s = vec3(n.x, -n.z, n.y);           // ground-aligned: up -> out of the screen, away -> screen-up
	ALBEDO = to_linear(s * 0.5 + 0.5);       // the 8-bit target stores sRGB: pre-linearise so we read s back
}
"""

var mpp: float = (load("res://scripts/player.gd") as Script).get_script_constant_map()["METRES_PER_PX"]
var elev: float = (load("res://scripts/player.gd") as Script).get_script_constant_map()["ELEVATION"]
var tile_w := 16.0 * mpp
var tile_d := 16.0 * mpp / sin(elev)
var tile_h := 16.0 * mpp / cos(elev)
var _mats := {}
var _normal_mat: ShaderMaterial


func _initialize() -> void:
	_run.call_deferred()


func _material(m: String) -> Material:
	if _mats.has(m):
		return _mats[m]
	var sm := ShaderMaterial.new()
	sm.shader = Toon.SHADER
	var p: Array = TILE_PALETTE.get(m, [Vector3(1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 1), GROUND])
	if not TILE_PALETTE.has(m):
		push_warning("bake_tiles: no colour for material '%s'" % m)
	var r := _art_ramp(m, p[0], p[1], p[2])
	sm.set_shader_parameter("dark", r[0])
	sm.set_shader_parameter("mid", r[1])
	sm.set_shader_parameter("lite", r[2])
	sm.set_shader_parameter("bands", p[3])
	_mats[m] = sm
	return sm


# ------------------------------------------------------------------ art rules (docs/art/texture_principles.md)
## Base surfaces: the calm 80% (background in the legibility hierarchy: lower contrast than characters).
const BASE_SURFACES := ["Cobble", "CobbleWorn", "Grass", "GrassDark", "Dirt", "DirtDark", "Curb", "BoardRed",
		"BoardCream", "WallStone", "WallStoneDark", "WallCap", "Hedge", "HedgeTop", "PillarBreak"]
const SHADOW_HUE := 0.70             # blue-violet: shadows cool toward it
const LIGHT_HUE := 0.14              # warm yellow: highlights warm toward it
const HUE_STEP := 15.0 / 360.0       # <= 20 deg per ramp step (Pixelblog 1)
const BASE_CONTRAST := 0.6          # base surfaces keep this much of their dark / lite contrast (1 = unchanged)


## Hue-shifted, saturation-peaked ramp from a straight one: dark -> cooler, lite -> warmer, mid most saturated;
## base surfaces get less contrast. Colours are linear (like Toon.PALETTE); the maths runs in sRGB.
func _art_ramp(m: String, dark: Vector3, mid: Vector3, lite: Vector3) -> Array:
	var d := Color(dark.x, dark.y, dark.z).linear_to_srgb()
	var md := Color(mid.x, mid.y, mid.z).linear_to_srgb()
	var l := Color(lite.x, lite.y, lite.z).linear_to_srgb()
	var grey := md.s < 0.08                           # near-neutral stone / iron: shift less, add a little hue
	d = _toward_hue(d, SHADOW_HUE, HUE_STEP * (0.6 if grey else 1.0), 0.04 if grey else 0.0)
	l = _toward_hue(l, LIGHT_HUE, HUE_STEP * (0.5 if grey else 1.0), 0.03 if grey else 0.0)
	md = Color.from_hsv(md.h, clampf(md.s * 1.15, 0.0, 0.95), md.v)          # punchier midtones (Dead Cells)
	l = Color.from_hsv(l.h, l.s * 0.9, l.v)                                   # never bright AND very saturated
	if m in BASE_SURFACES:
		d = d.lerp(md, 1.0 - BASE_CONTRAST)
		l = l.lerp(md, 1.0 - BASE_CONTRAST)
	var out := []
	for c: Color in [d, md, l]:
		var lin := c.srgb_to_linear()
		out.append(Vector3(lin.r, lin.g, lin.b))
	return out


## Rotate a colour's hue toward `target` by up to `step` (shortest way round); `add_sat` lifts grey a little.
static func _toward_hue(c: Color, target: float, step: float, add_sat := 0.0) -> Color:
	var dh := wrapf(target - c.h, -0.5, 0.5)
	var h := fposmod(c.h + clampf(dh, -step, step), 1.0)
	return Color.from_hsv(h, clampf(c.s + add_sat, 0.0, 1.0), c.v, c.a)


## Highlights on top edges (rule 8): a stone pixel whose neighbour above is a much darker joint (mortar, a chip's
## notch) catches the light from above: lift it, a little warmer. Skips the outline colour.
func _top_edges(atlas: Image, r: Rect2i, amount := 0.16) -> void:
	var src := atlas.get_region(r)
	for y in range(1, r.size.y):
		for x in r.size.x:
			var c := src.get_pixel(x, y)
			var up := src.get_pixel(x, y - 1)
			if c.a < 0.5 or c.is_equal_approx(OUTLINE) or up.a < 0.5:
				continue
			if up.get_luminance() < c.get_luminance() * 0.62:
				var lit := _toward_hue(c.lightened(amount), LIGHT_HUE, HUE_STEP * 0.5)
				atlas.set_pixelv(r.position + Vector2i(x, y), Color(lit, c.a))


## The cap's front lip catches the light (one lit row just above its shaded edge); the back edge sinks a little.
func _cap_lips(atlas: Image, r: Rect2i) -> void:
	for ty in r.size.y / T:
		for x in r.size.x:
			for k: Array in [[T - 2, 0.2], [0, -0.18]]:
				var p := r.position + Vector2i(x, ty * T + k[0])
				var c := atlas.get_pixelv(p)
				if c.a < 0.5 or c.is_equal_approx(OUTLINE):
					continue
				var amt: float = k[1]
				var out := _toward_hue(c.lightened(amt), LIGHT_HUE, HUE_STEP * 0.5) if amt > 0.0 else c.darkened(-amt)
				atlas.set_pixelv(p, Color(out, c.a))


## Detail pockets where things meet (80/20): a contact band of shade along wall / hedge bases and small moss
## clusters at dungeon wall feet. `cells` = atlas cells (col, row) of base tiles; works on the finished atlas.
func _edge_pass(atlas: Image, cells: Array[Vector2i], moss: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var moss_cols := [Color("1c3418"), Color("2c4c22"), Color("3f6a2c")]
	for cell in cells:
		var o := cell * T
		for x in T:
			for k in 3:                                  # bottom rows: progressively darker toward the floor
				var p := o + Vector2i(x, T - 1 - k)
				var c := atlas.get_pixelv(p)
				if c.a > 0.5:
					atlas.set_pixelv(p, Color(c.darkened(0.32 - k * 0.09), c.a).lerp(Color(0.12, 0.1, 0.2, c.a), 0.08))
		if moss:                                         # 1-2 clusters of 3-5 px per tile, hugging the base
			for n in rng.randi_range(1, 2):
				var cx := rng.randi_range(1, T - 3)
				for i in rng.randi_range(3, 5):
					var p := o + Vector2i(clampi(cx + rng.randi_range(-1, 2), 0, T - 1), T - 1 - rng.randi_range(0, 2))
					atlas.set_pixelv(p, moss_cols[rng.randi() % moss_cols.size()])


func _skin(node: Node, normal_pass: bool) -> void:
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, _normal_mat if normal_pass else _material(src.resource_name if src else ""))


## Render `pieces` ([glb name, Vector3 offset, copies_x, copies_z, rot_y]) into a canvas, camera aimed at `target`.
func render(pieces: Array, canvas: Vector2i, target: Vector3, normal_pass: bool) -> Image:
	var vp := SubViewport.new()
	vp.size = canvas
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = canvas.y * mpp
	cam.far = 200.0
	vp.add_child(cam)
	cam.look_at_from_position(target + Vector3(0, sin(elev), cos(elev)) * 60.0, target)
	for p: Array in pieces:
		var scene: PackedScene = load(SRC + p[0] + ".glb")
		var period := Vector3(p[5], 0, p[6]) if p.size() > 6 else Vector3(4 * tile_w, 0, 4 * tile_d)
		for ix in range(-p[2], p[2] + 1):
			for iz in range(-p[3], p[3] + 1):
				var n: Node3D = scene.instantiate()
				n.rotation.y = p[4] if p.size() > 4 else 0.0
				n.position = (p[1] as Vector3) + Vector3(ix * period.x, 0, iz * period.z)
				vp.add_child(n)
				_skin(n, normal_pass)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	vp.queue_free()
	for y in img.get_height():                                   # hard alpha (pixel look)
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			c.a = 1.0 if c.a > 0.5 else 0.0
			img.set_pixel(x, y, c)
	return img


## Both passes of one render.
func render2(pieces: Array, canvas: Vector2i, target: Vector3) -> Array:
	var a: Image = await render(pieces, canvas, target, false)
	var n: Image = await render(pieces, canvas, target, true)
	for y in n.get_height():                                     # the normal map keeps the albedo's alpha
		for x in n.get_width():
			var c := n.get_pixel(x, y)
			c.a = a.get_pixel(x, y).a
			n.set_pixel(x, y, c if c.a > 0.0 else Color(0.5, 0.5, 1.0, 0.0))
	return [a, n]


# ------------------------------------------------------------------ targets (screen centre of a canvas)
## Ground block x in [0, W], z in [-D, 0]: its centre.
func floor_target(cells: Vector2i) -> Vector3:
	return Vector3(cells.x * tile_w / 2.0, 0, -cells.y * tile_d / 2.0)


## Point on the x-centre line whose screen height is `up_px` above the ground line z = 0.
func up_target(width_cells: int, up_px: float) -> Vector3:
	return Vector3(width_cells * tile_w / 2.0, up_px * mpp / cos(elev), 0)


func _blit(dst: Image, src: Image, src_rect: Rect2i, at: Vector2i) -> void:
	dst.blit_rect(src, src_rect, at)


func _darken_rows(img: Image, rect: Rect2i, ks: Array) -> void:
	for y in rect.size.y:
		var k: float = ks[y] if y < ks.size() else 1.0
		if k == 1.0:
			continue
		for x in rect.size.x:
			var p := rect.position + Vector2i(x, y)
			var c := img.get_pixelv(p)
			img.set_pixelv(p, Color(c.r * k, c.g * k, c.b * k, c.a))


func _load_or(path: String, size: Vector2i) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
	if img == null:
		img = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _flat_normals(size: Vector2i) -> Image:
	var n := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	n.fill(FLAT_N)
	return n


# ------------------------------------------------------------------ dungeon
func _bake_dungeon() -> void:
	var atlas := _load_or(DUNGEON, Vector2i(128, 256))
	var nrm := _flat_normals(atlas.get_size())
	var block := Vector2i(4, 4)
	var cells := {"base": Vector2i(0, 0), "worn": Vector2i(64, 0), "damaged": Vector2i(64, 64)}
	var base: Array
	for v: String in cells:
		var r: Array = await render2([["cobble_" + v, Vector3.ZERO, 1, 1]], Vector2i(64, 64), floor_target(block))
		_blit(atlas, r[0], Rect2i(0, 0, 64, 64), cells[v])
		_blit(nrm, r[1], Rect2i(0, 0, 64, 64), cells[v])
		if v == "base":
			base = r
	# the floor row under a wall: base cobbles with the wall's contact shadow at the top of each tile row
	_blit(atlas, base[0], Rect2i(0, 0, 64, 64), Vector2i(0, 64))
	_blit(nrm, base[1], Rect2i(0, 0, 64, 64), Vector2i(0, 64))
	for row in 4:
		_darken_rows(atlas, Rect2i(0, 64 + row * T, 64, T), [0.45, 0.55, 0.68, 0.8, 0.9])
	# wall: 64 x 80 = cap (top 16) over the face (4 rows); copies along x
	var wall: Array = await render2([["dungeon_wall", Vector3.ZERO, 1, 0]], Vector2i(64, 80), up_target(4, 40))
	_blit(atlas, wall[0], Rect2i(0, 16, 64, 64), Vector2i(0, 128))       # face rows 8-11
	_blit(nrm, wall[1], Rect2i(0, 16, 64, 64), Vector2i(0, 128))
	_darken_rows(atlas, Rect2i(0, 128 + 3 * T + 13, 64, 3), [0.75, 0.6, 0.45])   # grime where it meets the floor
	for row in 4:                                                        # caps 12 (back), 13 (left wall), 14 (right), 15
		_blit(atlas, wall[0], Rect2i(0, 0, 64, 16), Vector2i(0, 192 + row * T))
		_blit(nrm, wall[1], Rect2i(0, 0, 64, 16), Vector2i(0, 192 + row * T))
		for tx in 4:
			for y in T:
				if row == 1:
					atlas.set_pixel(tx * T + T - 1, 192 + row * T + y, OUTLINE)
				elif row == 2:
					atlas.set_pixel(tx * T, 192 + row * T + y, OUTLINE)
	# pillar: 32 x 80 = top (row 12) over a 4-row face (rows 8-11), cols 4-5; broken: 32 x 48, rows 9-11, cols 6-7
	var pil: Array = await render2([["pillar", Vector3.ZERO, 0, 0]], Vector2i(32, 80), up_target(2, 40))
	_clear(atlas, nrm, Rect2i(64, 128, 32, 80))
	_blit(atlas, pil[0], Rect2i(0, 16, 32, 64), Vector2i(64, 128))
	_blit(nrm, pil[1], Rect2i(0, 16, 32, 64), Vector2i(64, 128))
	_blit(atlas, pil[0], Rect2i(0, 0, 32, 16), Vector2i(64, 192))
	_blit(nrm, pil[1], Rect2i(0, 0, 32, 16), Vector2i(64, 192))
	var brk: Array = await render2([["pillar_broken", Vector3.ZERO, 0, 0]], Vector2i(32, 48), up_target(2, 24))
	_clear(atlas, nrm, Rect2i(96, 144, 32, 48))
	_blit(atlas, brk[0], Rect2i(0, 0, 32, 48), Vector2i(96, 144))
	_blit(nrm, brk[1], Rect2i(0, 0, 32, 48), Vector2i(96, 144))
	_top_edges(atlas, Rect2i(0, 128, 64, 64))                            # wall face
	_top_edges(atlas, Rect2i(64, 128, 64, 64), 0.12)                     # pillars
	_cap_lips(atlas, Rect2i(0, 192, 64, 64))
	var dungeon_bases: Array[Vector2i] = [Vector2i(0, 11), Vector2i(1, 11), Vector2i(2, 11), Vector2i(3, 11)]
	_edge_pass(atlas, dungeon_bases, true)
	atlas.save_png(ProjectSettings.globalize_path(DUNGEON))
	nrm.save_png(ProjectSettings.globalize_path(DUNGEON.replace(".png", "_n.png")))
	print("baked ", DUNGEON)


# ------------------------------------------------------------------ park
func _h(x: int, y: int, s: int) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n % 10007) / 10007.0


func _bake_park() -> void:
	var atlas := _load_or(PARK, Vector2i(128, 256))
	var nrm := _flat_normals(atlas.get_size())
	var one := Vector2i(1, 1)
	var tile_period := [tile_w, tile_d]
	var grass: Array = []
	for v in 8:
		var r: Array = await render2([["grass_base", Vector3.ZERO, 1, 1, 0.0, tile_w, -tile_d],
				["grass_tufts_%d" % v, Vector3.ZERO, 0, 0]], Vector2i(T, T), floor_target(one))
		grass.append(r)
		_blit(atlas, r[0], Rect2i(0, 0, T, T), Vector2i(v * T, 0))
		_blit(nrm, r[1], Rect2i(0, 0, T, T), Vector2i(v * T, 0))
	var dirt: Array = []
	for v in 4:
		var r: Array = await render2([["dirt_base", Vector3.ZERO, 1, 1, 0.0, tile_w, -tile_d],
				["dirt_pebbles_%d" % v, Vector3.ZERO, 0, 0]], Vector2i(T, T), floor_target(one))
		dirt.append(r)
		_blit(atlas, r[0], Rect2i(0, 0, T, T), Vector2i(v * T, 3 * T))
		_blit(nrm, r[1], Rect2i(0, 0, T, T), Vector2i(v * T, 3 * T))
	for v in 4:                                                          # trampled grass: dirt showing through
		for y in T:
			for x in T:
				var src: Array = dirt[v] if _h(x, y, 60 + v) < 0.35 else grass[v]
				atlas.set_pixel((4 + v) * T + x, 3 * T + y, (src[0] as Image).get_pixel(x, y))
				nrm.set_pixel((4 + v) * T + x, 3 * T + y, (src[1] as Image).get_pixel(x, y))
	for index in 16:                                    # path terrain (corner blend); plain gravel only (no ruts:
		_path_tile(atlas, nrm, index, grass[index % 5], dirt[0 if index == 15 else (index % 2) * 2])   # they'd repeat)
	# plaza boards: red, cream, red worn, cream worn
	var boards := ["board_red", "board_cream", "board_red_worn", "board_cream_worn"]
	for i in 4:
		var r: Array = await render2([[boards[i], Vector3.ZERO, 0, 0]], Vector2i(T, T), floor_target(one))
		_blit(atlas, r[0], Rect2i(0, 0, T, T), Vector2i(i * T, 4 * T))
		_blit(nrm, r[1], Rect2i(0, 0, T, T), Vector2i(i * T, 4 * T))
	# hedge: 64 x 48 = top (row 5) over a 2-row face (rows 6, 7)
	var hedge: Array = await render2([["park_hedge", Vector3.ZERO, 1, 0]], Vector2i(64, 48), up_target(4, 24))
	for k in 3:
		_blit(atlas, hedge[0], Rect2i(0, k * T, 64, T), Vector2i(0, (5 + k) * T))
		_blit(nrm, hedge[1], Rect2i(0, k * T, 64, T), Vector2i(0, (5 + k) * T))
	_darken_rows(atlas, Rect2i(0, 7 * T + 13, 64, 3), [0.7, 0.5, 0.35])
	# fence across the view: 64 x 16, base on the bottom edge of the cell (transparent between bars)
	var fence: Array = await render2([["park_fence", Vector3.ZERO, 1, 0]], Vector2i(64, T), up_target(4, 8))
	_clear(atlas, nrm, Rect2i(64, 6 * T, 64, T))
	_blit(atlas, fence[0], Rect2i(0, 0, 64, T), Vector2i(64, 6 * T))
	_blit(nrm, fence[1], Rect2i(0, 0, 64, T), Vector2i(64, 6 * T))
	# fence running away from the camera: down the middle of the cell, copies along the depth
	var side: Array = await render2([["park_fence_side", Vector3(tile_w / 2.0, 0, 0), 0, 1, 0.0, tile_w, -tile_d]],
			Vector2i(T, T), floor_target(one))
	for col in [4, 5]:
		_clear(atlas, nrm, Rect2i(col * T, 7 * T, T, T))
		_blit(atlas, side[0], Rect2i(0, 0, T, T), Vector2i(col * T, 7 * T))
		_blit(nrm, side[1], Rect2i(0, 0, T, T), Vector2i(col * T, 7 * T))
	# plaza curbs (row 4, cols 4-7: top, bottom, left, right), transparent around the stone
	var sides := ["top", "bottom", "left", "right"]
	for i in 4:
		var r: Array = await render2([["curb_" + sides[i], Vector3.ZERO, 0, 0]], Vector2i(T, T), floor_target(one))
		_clear(atlas, nrm, Rect2i((4 + i) * T, 4 * T, T, T))
		_blit(atlas, r[0], Rect2i(0, 0, T, T), Vector2i((4 + i) * T, 4 * T))
		_blit(nrm, r[1], Rect2i(0, 0, T, T), Vector2i((4 + i) * T, 4 * T))
	var hedge_bases: Array[Vector2i] = [Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7), Vector2i(3, 7)]
	_edge_pass(atlas, hedge_bases, false)
	atlas.save_png(ProjectSettings.globalize_path(PARK))
	nrm.save_png(ProjectSettings.globalize_path(PARK.replace(".png", "_n.png")))
	print("baked ", PARK)


# ------------------------------------------------------------------ decals
## One decal atlas: every cell rendered from its 3D model (footprint-sized canvas, ground-aligned), raised
## objects outlined, the contact-shadow cells kept, + its normal map.
func _bake_decals(path: String, size: Vector2i, cells: Dictionary, keep: Array) -> void:
	var old := _load_or(path, size)
	var atlas := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	nrm.fill(Color(0.5, 0.5, 1.0, 0.0))
	for cell: Vector2i in keep:
		_blit(atlas, old, Rect2i(cell * T, Vector2i(T, T)), cell * T)
		nrm.fill_rect(Rect2i(cell * T, Vector2i(T, T)), FLAT_N)
	for cell: Vector2i in cells:
		var d: Array = cells[cell]
		var foot: Vector2i = d[1]
		var r: Array = await render2([[d[0], Vector3.ZERO, 0, 0]], foot * T, floor_target(foot))
		var a: Image = r[0]
		var n: Image = r[1]
		if d.size() > 3 and d[3] == "mirror":
			a.flip_x()
			n.flip_x()
			for y in n.get_height():                          # a mirrored normal points the other way in x
				for x in n.get_width():
					var c := n.get_pixel(x, y)
					if c.a > 0.0:
						n.set_pixel(x, y, Color(1.0 - c.r, c.g, c.b, c.a))
		if d[2]:
			_outline(a, n)
		_blit(atlas, a, Rect2i(Vector2i.ZERO, foot * T), cell * T)
		_blit(nrm, n, Rect2i(Vector2i.ZERO, foot * T), cell * T)
	atlas.save_png(ProjectSettings.globalize_path(path))
	nrm.save_png(ProjectSettings.globalize_path(path.replace(".png", "_n.png")))
	print("baked ", path)


## 1 px dark outline around the opaque pixels (inside the image bounds).
func _outline(a: Image, n: Image) -> void:
	var src := a.duplicate() as Image
	for y in a.get_height():
		for x in a.get_width():
			if src.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < a.get_width() and q.y < a.get_height() and src.get_pixelv(q).a > 0.5:
					a.set_pixel(x, y, OUTLINE)
					n.set_pixel(x, y, FLAT_N)
					break


func _clear(a: Image, n: Image, r: Rect2i) -> void:
	a.fill_rect(r, Color(0, 0, 0, 0))
	n.fill_rect(r, Color(0.5, 0.5, 1.0, 0.0))


## Same corner-field blend as build_park.gd _path_tile (corners TL TR BL BR = bits 0..3, 1 = dirt), compositing
## the rendered grass and dirt; grass overhangs the dirt with a lit lip and a shadow under it.
func _path_tile(atlas: Image, nrm: Image, index: int, grass: Array, dirt: Array) -> void:
	var c := [index & 1, (index >> 1) & 1, (index >> 2) & 1, (index >> 3) & 1]
	var o := Vector2i((index % 8) * T, (1 + index / 8) * T)
	var field := []
	for y in T + 2:
		var row := []
		for x in T + 2:
			var u := clampf((x - 0.5) / T, 0.0, 1.0)
			var w := clampf((y - 0.5) / T, 0.0, 1.0)
			var f := lerpf(lerpf(c[0], c[1], u), lerpf(c[2], c[3], u), w)
			f += (_h(x / 3, y / 3, 90 + index) - 0.5) * 0.35 * sin(PI * u) * sin(PI * w)
			row.append(f)
		field.append(row)
	for y in T:
		for x in T:
			var f: float = field[y + 1][x + 1]
			var col: Color
			var nn: Color
			if f >= 0.5:
				col = (dirt[0] as Image).get_pixel(x, y)
				nn = (dirt[1] as Image).get_pixel(x, y)
				if field[y][x + 1] < 0.5:                          # grass just above: its shadow on the dirt
					col = col.darkened(0.45)
			else:
				col = (grass[0] as Image).get_pixel(x, y)
				nn = (grass[1] as Image).get_pixel(x, y)
				if field[y + 2][x + 1] >= 0.5:                     # dirt just below: the grass lip, lit, facing down
					col = col.lightened(0.18)
					nn = Color(0.5, 0.18, 0.9)
			atlas.set_pixel(o.x + x, o.y + y, col)
			nrm.set_pixel(o.x + x, o.y + y, nn)
	if index == 0:
		_blit(atlas, grass[0], Rect2i(0, 0, T, T), o)
		_blit(nrm, grass[1], Rect2i(0, 0, T, T), o)


func _run() -> void:
	_normal_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = NORMAL_SHADER
	_normal_mat.shader = sh
	# sanity: a flat ground plane must come out as the flat normal (0.5, 0.5, 1.0)
	var probe: Image = await render([["grass_base", Vector3.ZERO, 0, 0]], Vector2i(T, T), floor_target(Vector2i.ONE), true)
	var mean := Vector3.ZERO
	for y in T:
		for x in T:
			var c := probe.get_pixel(x, y)
			mean += Vector3(c.r, c.g, c.b)
	print("normal probe (expect ~0.5, 0.5, 1.0): ", mean / (T * T))
	var only := OS.get_cmdline_user_args()                   # e.g. -- decals   (default: everything)
	if only.is_empty() or "tiles" in only:
		await _bake_dungeon()
		await _bake_park()
	if only.is_empty() or "decals" in only:
		await _bake_decals("res://assets/env/dungeon_decals.png", Vector2i(128, 128), DECALS_DUNGEON, KEEP_DUNGEON)
		await _bake_decals("res://assets/env/park_decals.png", Vector2i(128, 64), DECALS_PARK, KEEP_PARK)
	quit()
