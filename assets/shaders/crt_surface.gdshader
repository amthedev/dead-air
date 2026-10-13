shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_opaque;

// In-world CRT face showing a SubViewport (ART_BIBLE §7/§8). Interfaces are drawn phosphor-on-black
// in the viewport; camera feeds set `feed = true` for the monochrome CCTV treatment.

uniform sampler2D screen_tex : source_color, filter_linear;
uniform bool powered = true;
uniform bool feed = false;
uniform vec3 phosphor : source_color = vec3(0.45, 1.0, 0.62);
uniform vec3 feed_tint : source_color = vec3(0.86, 0.95, 0.9);
// The robot's infrared lamp: a much stronger gain, phosphor green, heavier grain.
uniform bool night = false;
uniform vec3 night_tint : source_color = vec3(0.42, 1.0, 0.48);
uniform float brightness = 1.7;
uniform float signal_quality : hint_range(0.0, 1.0) = 1.0;
uniform float scanlines = 240.0;
uniform float curvature = 0.08;
uniform float reduce_effects = 0.0;
// Rounded CRT glass: fraction of the shorter side used as corner radius (0 = square screen).
uniform float corner_radius = 0.0;

float rounded_mask(vec2 uv, vec2 aspect) {
	if (corner_radius <= 0.0) {
		return 1.0;
	}
	vec2 p = (uv - 0.5) * aspect;
	vec2 half_size = aspect * 0.5 - vec2(corner_radius);
	vec2 q = abs(p) - half_size;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner_radius;
	return 1.0 - smoothstep(-0.004, 0.004, d);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 barrel(vec2 uv) {
	vec2 c = uv * 2.0 - 1.0;
	c *= 1.0 + dot(c, c) * curvature;
	return c * 0.5 + 0.5;
}

void fragment() {
	ALPHA = rounded_mask(UV, vec2(1.25, 1.0));
	if (!powered) {
		ALBEDO = vec3(0.012, 0.016, 0.014);
	} else {
		vec2 uv = barrel(UV);
		float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
		float bad = 1.0 - signal_quality;
		float fx = 1.0 - reduce_effects;
		float line = floor(uv.y * 480.0);
		float jitter = (hash(vec2(line, floor(TIME * 24.0))) - 0.5) * bad * 0.03 * fx;
		jitter *= step(0.9 - bad * 0.4, hash(vec2(floor(TIME * 8.0), line * 0.013)));
		vec3 src = texture(screen_tex, vec2(uv.x + jitter, uv.y)).rgb;
		vec3 col;
		float n = hash(uv * 640.0 + fract(TIME * 13.0));
		if (feed) {
			// Night-vision gain: the city cameras amplify whatever light there is.
			float luma = dot(src, vec3(0.299, 0.587, 0.114));
			float lum = pow(clamp(luma * (night ? 5.0 : 2.2), 0.0, 1.0), night ? 0.65 : 0.8);
			col = (night ? night_tint : feed_tint) * lum + (n - 0.5) * ((night ? 0.17 : 0.05) + bad * 0.28) * fx;
			float lost = smoothstep(0.08, 0.0, signal_quality);
			col = mix(col, vec3(n * 0.8), lost);
		} else {
			col = src + phosphor * 0.035 + (n - 0.5) * 0.04 * fx;
		}
		float scan = mix(1.0, 0.74 + 0.26 * sin(uv.y * scanlines * 3.14159), fx);
		float hum = 1.0 - 0.06 * fx * smoothstep(0.0, 0.08, abs(fract(uv.y * 0.6 - TIME * 0.11) - 0.5) - 0.42);
		vec2 c = uv - 0.5;
		float vignette = clamp(1.0 - dot(c, c) * 1.6, 0.0, 1.0);
		ALBEDO = col * scan * hum * vignette * brightness * inside;
	}
}
