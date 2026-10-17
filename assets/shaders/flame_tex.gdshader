// A tongue of flame from a photographic atlas (assets/textures/fx/fire_tongues.png, four flames on
// black, made with Meshy text-to-image): added to what is behind it, so the black is nothing and
// the flame is light. It lives by a slow crossfade between two of the four and a rising ripple of
// noise through the picture (R7 review: drawn by noise alone, it read as orange paper).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float speed = 1.0;
uniform float brightness = 1.0;
uniform bool billboard = false;   // true: turns about its up axis to face the camera (the street fires)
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

vec3 frame(int i, vec2 uv) {
	return texture(atlas, vec2((float(i) + clamp(uv.x, 0.0, 1.0)) / 4.0, clamp(uv.y, 0.0, 1.0))).rgb;
}

void vertex() {
	if (billboard) {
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
	float t = TIME * speed + seed * 13.0;
	vec2 uv = UV;
	float up = 1.0 - uv.y;   // 0 at the root, 1 at the tip
	// the picture ripples upward, more towards the tip (the root stays on its burning edge)
	float rx = noise(vec2(uv.x * 4.0 + seed, uv.y * 5.0 + t * 2.2)) - 0.5;
	float ry = noise(vec2(uv.x * 3.0 - seed, uv.y * 4.0 + t * 1.7)) - 0.5;
	uv += vec2(rx * 0.09, ry * 0.05) * (0.15 + up);
	// two of the four flames, crossfading slowly: its shape keeps changing
	float k = t * 0.35;
	int a = int(mod(floor(k) + seed * 3.0, 4.0));
	int b = int(mod(float(a) + 1.0, 4.0));
	vec3 col = mix(frame(a, uv), frame(b, uv), smoothstep(0.0, 1.0, fract(k)));
	float flicker = 0.85 + 0.15 * noise(vec2(t * 3.0, seed));
	col *= smoothstep(0.0, 0.06, up);   // (its cut-off root fades into the burning edge)
	ALBEDO = col * brightness * flicker * strength;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALBEDO *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);
}
