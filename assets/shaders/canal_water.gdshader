shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// The canal under the North Bridge at night: near-black water, almost a mirror, its surface moved by
// a slow swell and a finer chop (the screen-space reflections of the set do the rest: the bridge's
// lamps lie on it as long broken streaks). When it rains, rings spread where the drops land.
// `flow` stops it dead (0) in a frozen frame: a stuck relay's still must not ripple.

uniform vec3 deep : source_color = vec3(0.01, 0.014, 0.016);
uniform float flow = 1.0;
uniform float rain = 0.0;
uniform float swell = 0.35;      // strength of the swell and chop in the normal
uniform float ring_cell = 0.6;   // metres between drop sites
uniform float ring_rate = 1.8;

varying vec3 world;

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

float surface(vec2 p, float t) {
	return vnoise(p * 0.35 + vec2(t * 0.05, t * 0.02)) * 0.6
		+ vnoise(p * 1.1 - vec2(t * 0.08, -t * 0.03)) * 0.3
		+ vnoise(p * 3.2 + vec2(-t * 0.15, t * 0.1)) * 0.1;
}

// Rain rings: the height of the water at p from every drop landing nearby (a damped ring wave).
float rings(vec2 p, float t) {
	vec2 q = p / ring_cell;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float h = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			float s = hash21(c);
			vec2 at = vec2(float(i), float(j)) + vec2(hash21(c + 3.1), hash21(c + 7.7));
			float age = fract(t * ring_rate * mix(0.6, 1.3, s) + s * 10.0);
			float d = length(at - f) - age * 0.9;
			h += sin(d * 40.0) * exp(-d * d * 120.0) * (1.0 - age) * (1.0 - age);
		}
	}
	return h;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * flow;
	vec2 p = world.xz;
	float e = 0.04;
	float h = surface(p, t);
	vec2 g = vec2(surface(p + vec2(e, 0.0), t) - h, surface(p + vec2(0.0, e), t) - h) / e * swell;
	if (rain > 0.0) {
		float e2 = 0.01;
		float r = rings(p, t);
		g += vec2(rings(p + vec2(e2, 0.0), t) - r, rings(p + vec2(0.0, e2), t) - r) / e2 * 0.006 * rain;
	}
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = deep;
	ROUGHNESS = 0.04;
	SPECULAR = 0.95;   // more than clean water: oily, and it has to read through the night fog
}
