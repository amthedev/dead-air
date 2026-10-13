shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// A sheet of flame that turns about its own up axis to face the camera (like a fixed-Y billboard).
// Domain-warped noise rising through a body that is wide and hot at the base and tears into tongues
// above; the heat maps onto a black-body ramp (dark red, orange, yellow, a white core). Additive:
// where it is cold it is simply not there. Several sheets with different seeds make one fire.

uniform float intensity = 1.0;
uniform float speed = 1.3;      // how fast the flame rises (noise units per second)
uniform float seed = 0.0;
uniform float sway = 0.6;       // how far the tongues lean and wander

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
	vec2 uv = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);   // x -1..1 across, y 0 at the base .. 1 at the top
	float t = TIME * speed;
	vec2 q = vec2(uv.x * 2.2, uv.y * 3.0 - t * 1.6) + vec2(seed * 3.1, seed * 7.7);
	vec2 warp = vec2(fbm(q * 0.7 + vec2(0.0, -t * 0.4)), fbm(q * 0.7 + vec2(5.2, 1.3) - vec2(0.0, t * 0.3)));
	float n = fbm(q + (warp - 0.5) * 2.2);
	// A body that narrows as it climbs, leaning and wandering with the warp; the noise carves it
	// into tongues, more and more towards the top.
	float x = uv.x + (warp.x - 0.5) * sway * (0.3 + uv.y);
	float width = mix(0.62, 0.22, uv.y);   // inside the sheet even when it leans: no straight cut at its edge
	float body = 1.0 - smoothstep(width * 0.2, width, abs(x));
	float heat = clamp(body * pow(1.0 - uv.y, 0.7) * 1.9 - n * 1.1 - uv.y * 0.15, 0.0, 1.0);
	heat *= smoothstep(0.0, 0.22, uv.y + (n - 0.5) * 0.15);   // it rises out of what burns: no hard foot
	vec3 c = mix(vec3(0.0), vec3(0.45, 0.04, 0.0), smoothstep(0.03, 0.2, heat));
	c = mix(c, vec3(1.0, 0.3, 0.02), smoothstep(0.2, 0.45, heat));
	c = mix(c, vec3(1.0, 0.66, 0.2), smoothstep(0.45, 0.7, heat));
	c = mix(c, vec3(1.0, 0.9, 0.7), smoothstep(0.85, 1.0, heat));
	ALBEDO = c * intensity * 1.7;
}
