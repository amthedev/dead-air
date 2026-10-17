// A tongue of flame on an upright quad, turned to face the camera round its own vertical axis
// (PanelFireView). Noise rising through a teardrop: dull red at the edges and the tip, orange in the
// body, yellow-white only at the root; alpha-blended, so a crowd of them never burns to white.
// Soft where it meets the panel or the wall behind it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform bool billboard = true;   // false: a fixed quad (crossed pairs on the panel, R4)
uniform float speed = 0.9;   // (slow, broad shapes: a temporal upscaler smears fast fine noise into a blur)
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	if (billboard) {   // Y-billboard, keeping the node's scale
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);   // 0 at the root, 1 at the tip
	float t = TIME * speed + seed * 17.0;
	// The body sways and the noise warps it: the higher, the more it wanders and tears (R6 review:
	// round-bottomed drops like paper cut-outs, no embers at the root, no ragged tips).
	float sway = (fbm(vec2(uv.y * 2.0 - t * 0.8, seed * 3.0)) - 0.5) * 0.3 * uv.y;
	float warp = fbm(vec2(uv.x * 3.0 + seed, uv.y * 2.4 - t * 1.2));
	float x = uv.x - 0.5 - sway + (warp - 0.5) * 0.3 * uv.y;
	float width = 0.47 * pow(max(1.0 - uv.y, 0.0), 0.35);   // (broad on the burning edge, no rounded bottom)
	float edge = 1.0 - smoothstep(0.15, 1.0, abs(x) / max(width, 0.001));
	float n = fbm(vec2(x * 5.0 + seed, uv.y * 3.5 - t * 1.6));
	float tear = fbm(vec2(x * 9.0 - seed, uv.y * 6.0 - t * 2.2));
	float f = edge * (0.5 + 0.8 * n) - pow(uv.y, 1.3) * (0.5 + 0.9 * tear);
	f *= smoothstep(0.0, 0.07, uv.y + (n - 0.5) * 0.08);   // (a ragged root, not a ruled line)
	float ember = smoothstep(0.14, 0.0, uv.y) * edge;   // (the glowing bed it rises from)
	float heat = clamp(f * 1.4 * (0.55 + 0.7 * n), 0.0, 1.0) * (1.1 - 0.55 * uv.y) + ember * 0.3;   // (it varies inside: one flat body read as a paper cut-out)
	vec3 c = mix(vec3(0.35, 0.02, 0.0), vec3(0.95, 0.17, 0.0), smoothstep(0.02, 0.35, heat));   // (deeper than real: the station grades saturation down)
	c = mix(c, vec3(0.95, 0.36, 0.03), smoothstep(0.35, 0.7, heat));
	c = mix(c, vec3(0.9, 0.55, 0.12), smoothstep(0.75, 1.0, heat) * (1.0 - uv.y));
	ALBEDO = c * (0.5 + 0.4 * clamp(heat, 0.0, 1.0));   // (kept near 1: the station's AgX tonemapper bleaches a bright orange to cream)
	ALPHA = clamp(smoothstep(0.0, 0.3, f) * (0.7 + 0.3 * heat) + ember * 0.5, 0.0, 1.0) * strength;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALPHA *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);   // (4 cm: at 12 it faded the flames standing 7 cm off the panel into a blur)
}
