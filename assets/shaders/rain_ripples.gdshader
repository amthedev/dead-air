shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Rings where the rain lands on a wet surface: each cell of the ground takes a drop now and then
// (its own rate and phase), a ring spreads from it and fades. Like the drops, the rings have no
// light of their own: they brighten whatever light the surface is in (a lamp's pool shows them,
// the dark street hides them).

uniform float cell = 0.32;       // metres between drop sites
uniform float rate = 1.4;        // drops per site per second
uniform float spread = 0.75;     // how far a ring travels (in cells) before it dies
uniform float gain = 1.2;
uniform float opacity = 0.55;
uniform sampler2D screen : hint_screen_texture, filter_linear;

varying vec3 world;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz / cell;
	vec2 id = floor(p);
	vec2 f = fract(p);
	float rings = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			float h = hash21(c);
			vec2 at = vec2(float(i), float(j)) + vec2(hash21(c + 3.1), hash21(c + 7.7));
			float age = fract(TIME * rate * mix(0.6, 1.25, h) + h * 10.0);
			float r = age * spread;
			float d = length(at - f);
			float ring = 1.0 - smoothstep(0.0, 0.05 + age * 0.05, abs(d - r));
			rings += ring * (1.0 - age) * (1.0 - age);
		}
	}
	float a = clamp(rings, 0.0, 1.0) * opacity;
	if (a < 0.004) {
		discard;
	}
	vec3 behind = textureLod(screen, SCREEN_UV, 0.0).rgb;
	ALBEDO = behind * (1.0 + gain);
	ALPHA = a;
}
