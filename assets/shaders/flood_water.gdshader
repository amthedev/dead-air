shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Standing water where a tunnel floods (the service tunnel's east end, line K's sunken stretch):
// murky, near-black and almost a mirror like the canal's (canal_water.gdshader), its surface moved
// by a slow swell and a finer chop, and rings where drops fall from the roof. At its shores it is
// shallow: it thins out over `shore` metres to nothing, the wet floor showing through, so it meets
// the floor with no edge (Allan, 17/10: a flat blue layer floating over the floor, the floor seen
// under it). It is opaque (screen-space reflections only lie on opaque surfaces: lit only by the
// robot's lamp, still water is a black mirror of the walls it lights) and lies just over the floor;
// at its shores it turns from that mirror into a wet film of silt.

uniform vec3 deep : source_color = vec3(0.016, 0.02, 0.018);
uniform vec3 silt : source_color = vec3(0.07, 0.065, 0.05);   // the shallows: the floor's silt tinting it
uniform float swell = 0.28;
uniform float drip = 1.0;           // drops from the roof (0: none)
uniform float ring_cell = 1.1;      // metres between drip sites
uniform float ring_rate = 0.55;
uniform float flow = 1.0;
// Its shores, in the plane's own UV (0..1 each way): which ends are shores (x: its −u end, y: its
// +u end, z: its −v end, w: its +v end; 1 = a shore there) and the plane's size in metres.
uniform vec4 shores = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec2 size = vec2(6.0, 3.0);
uniform float shore = 1.2;          // metres over which it goes from nothing to opaque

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
	return vnoise(p * 0.6 + vec2(t * 0.04, t * 0.015)) * 0.6
		+ vnoise(p * 1.9 - vec2(t * 0.07, -t * 0.03)) * 0.3
		+ vnoise(p * 5.0 + vec2(-t * 0.12, t * 0.08)) * 0.1;
}

// A drop landing now and then at each drip site: one damped ring spreading.
float rings(vec2 p, float t) {
	vec2 q = p / ring_cell;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float h = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			float s = hash21(c);
			if (s < 0.45) continue;   // (not every site drips)
			vec2 at = vec2(float(i), float(j)) + vec2(hash21(c + 3.1), hash21(c + 7.7));
			float age = fract(t * ring_rate * mix(0.5, 1.4, s) + s * 10.0);
			float d = length(at - f) - age * 0.8;
			h += sin(d * 34.0) * exp(-d * d * 90.0) * (1.0 - age) * (1.0 - age);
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
	float e = 0.03;
	float h = surface(p, t);
	vec2 g = vec2(surface(p + vec2(e, 0.0), t) - h, surface(p + vec2(0.0, e), t) - h) / e * swell;
	if (drip > 0.0) {
		float e2 = 0.01;
		float r = rings(p, t);
		g += vec2(rings(p + vec2(e2, 0.0), t) - r, rings(p + vec2(0.0, e2), t) - r) / e2 * 0.005 * drip;
	}
	// How far in from the nearest shore, metres.
	float in_m = 1e4;
	if (shores.x > 0.5) in_m = min(in_m, UV.x * size.x);
	if (shores.y > 0.5) in_m = min(in_m, (1.0 - UV.x) * size.x);
	if (shores.z > 0.5) in_m = min(in_m, UV.y * size.y);
	if (shores.w > 0.5) in_m = min(in_m, (1.0 - UV.y) * size.y);
	// The shore is not a ruled line: the water reaches further here and less there, over the floor's
	// low spots (a fixed noise, it does not move).
	in_m += (vnoise(p * 1.3) - 0.5) * 0.9 + (vnoise(p * 4.0) - 0.5) * 0.25;
	if (in_m < 0.0) {
		discard;
	}
	float depth = smoothstep(0.0, shore, in_m);
	// Wind-free and shallow at the shore: the surface calms there.
	vec3 n = normalize(vec3(-g.x * mix(0.35, 1.0, depth), 1.0, -g.y * mix(0.35, 1.0, depth)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(silt, deep, depth);
	ROUGHNESS = mix(0.35, 0.03, depth);   // a wet film at the shore, a mirror in from it
	SPECULAR = mix(0.5, 0.9, depth);
}
