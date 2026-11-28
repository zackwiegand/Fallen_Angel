shader_type canvas_item;
// Large, faint light / dark patches over a floor layer, fixed to the world (docs/art/texture_principles.md rules 1
// and 6: break the tile grid's regularity; darker patches lean cool, lighter ones warm). The patch value is
// quantised to a few steps with a 4x4 ordered dither, so it reads as pixel art, not a smooth gradient.
// The layer's CanvasTexture normal map still applies (the shader doesn't touch NORMAL_MAP).

uniform sampler2D patches : filter_linear, repeat_enable;
uniform float scale_px = 320.0;      // world px per noise period
uniform float amount = 0.2;          // +- brightness at the strongest patch
uniform float steps = 4.0;

varying vec2 world_px;

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 px = floor(world_px);
	float n = texture(patches, px / scale_px).r * 2.0 - 1.0;          // -1..1
	float q = floor(n * steps + bayer4(px)) / steps;                     // stepped + dithered
	vec3 tint = q < 0.0 ? vec3(0.96, 0.98, 1.06) : vec3(1.04, 1.0, 0.94);
	COLOR.rgb *= (1.0 + q * amount) * mix(vec3(1.0), tint, abs(q));
}
