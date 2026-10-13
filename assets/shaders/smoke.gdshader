shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// A column of smoke on a sheet that turns about its up axis to face the camera: slow rising,
// billowing noise in a plume that widens as it climbs and thins out at the top; its underside lit
// by the fire below it (fire_glow), soft where it meets solid things (the depth behind it).

uniform vec3 color : source_color = vec3(0.07, 0.068, 0.072);
uniform vec3 fire_tint : source_color = vec3(1.0, 0.42, 0.12);
uniform float fire_glow = 0.0;   // 0 no fire under it .. 1 burning
uniform float opacity = 0.75;
uniform float speed = 0.22;
uniform float seed = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void vertex() {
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
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = TIME * speed;
	vec2 q = vec2(uv.x * 1.2, uv.y * 1.6 - t) + vec2(seed * 4.3, seed * 2.9);
	vec2 warp = vec2(fbm(q * 0.8 + vec2(0.0, -t)), fbm(q * 0.8 + vec2(3.7, 8.1)));
	float n = fbm(q + warp * 1.2);
	float width = mix(0.35, 1.0, sqrt(uv.y));
	float plume = 1.0 - smoothstep(width * 0.35, width, abs(uv.x + (warp.y - 0.5) * 0.5 * uv.y));
	float a = plume * smoothstep(0.0, 0.18, uv.y) * (1.0 - smoothstep(0.6, 1.0, uv.y)) * smoothstep(0.32, 0.72, n);
	// Soft where the plume meets the tram, the street, the buildings.
	float scene = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float gap = -at.z / at.w - (-VERTEX.z);
	a *= clamp(gap / 0.8, 0.0, 1.0);
	ALBEDO = mix(color, color + fire_tint * 0.35, fire_glow * (1.0 - smoothstep(0.0, 0.45, uv.y)) * n);
	ALPHA = a * opacity;
}
