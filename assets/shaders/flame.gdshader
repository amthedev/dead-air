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
	// The tongue sways and licks: its middle line wanders more the higher it goes.
	float sway = (fbm(vec2(uv.y * 2.5 - t * 0.9, seed * 3.0)) - 0.5) * 0.35 * uv.y;
	float x = uv.x - 0.5 - sway;
	float width = 0.42 * pow(max(1.0 - uv.y, 0.0), 0.5) * (0.55 + 0.45 * smoothstep(0.0, 0.3, uv.y));   // (a rounded root)
	float edge = 1.0 - smoothstep(0.25, 1.0, abs(x) / max(width, 0.001));
	float n = fbm(vec2(x * 3.0 + seed, uv.y * 2.2 - t));
	float licks = fbm(vec2(x * 4.5 - seed, uv.y * 3.2 - t * 1.4));
	// Fuel at the root, thinning as it rises; the noise tears the upper part into licks.
	float f = edge * (0.35 + 0.9 * n) * pow(max(1.0 - uv.y, 0.0), 0.6) - uv.y * licks * 0.55 - 0.22;
	f *= smoothstep(0.0, 0.18, uv.y);
	float heat = clamp(f * 1.8, 0.0, 1.0);
	vec3 c = mix(vec3(0.45, 0.03, 0.0), vec3(1.0, 0.22, 0.0), smoothstep(0.05, 0.45, heat));   // (deeper than real: the station grades saturation down)
	c = mix(c, vec3(1.0, 0.5, 0.08), smoothstep(0.6, 1.0, heat));
	ALBEDO = c * (0.4 + 0.5 * heat);   // (kept under 1: the station's AgX tonemapper bleaches a bright orange to cream)
	ALPHA = smoothstep(0.0, 0.3, f) * mix(0.85, 1.0, heat) * strength;   // (its hot core opaque)
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALPHA *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);   // (4 cm: at 12 it faded the flames standing 7 cm off the panel into a blur)
}
