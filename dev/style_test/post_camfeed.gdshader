shader_type canvas_item;

// City camera feed treatment (ART_BIBLE section 7): low resolution, desaturated monochrome,
// scanlines, rolling hum bar, noise, line jitter and barrel distortion with a black bezel.
// signal_quality 1.0 = clean, 0.0 = lost. Driven by the signal system in Phase 1.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform vec2 resolution = vec2(640.0, 480.0);
uniform float signal_quality : hint_range(0.0, 1.0) = 0.8;
uniform vec3 tint : source_color = vec3(0.86, 0.95, 0.9);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec2 barrel(vec2 uv) {
	vec2 c = uv * 2.0 - 1.0;
	c *= 1.0 + dot(c, c) * 0.06;
	return c * 0.5 + 0.5;
}

void fragment() {
	vec2 uv = barrel(SCREEN_UV);
	float bad = 1.0 - signal_quality;
	float line = floor(uv.y * resolution.y);
	float jitter = (hash(vec2(line, floor(TIME * 24.0))) - 0.5) * bad * 0.02;
	jitter *= step(0.93 - bad * 0.3, hash(vec2(floor(TIME * 8.0), line * 0.01)));
	vec2 suv = vec2(uv.x + jitter, uv.y);
	vec2 px = floor(suv * resolution) / resolution;
	vec3 src = texture(screen, px).rgb;
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	// Night-mode gain: the city cameras amplify whatever light there is.
	lum = pow(clamp(lum * 2.6, 0.0, 1.0), 0.75);
	float scan = 0.78 + 0.22 * sin(uv.y * resolution.y * 3.14159);
	float hum = 1.0 - 0.07 * smoothstep(0.0, 0.08, abs(fract(uv.y * 0.6 - TIME * 0.11) - 0.5) - 0.42) ;
	float noise = (hash(px * 731.0 + fract(TIME * 13.0)) - 0.5) * (0.06 + bad * 0.4);
	vec3 col = tint * (lum * scan * hum + noise);
	vec2 edge = step(vec2(0.0), uv) * step(uv, vec2(1.0));
	float mask = edge.x * edge.y;
	vec2 c = uv - 0.5;
	col *= 1.0 - smoothstep(0.18, 0.5, dot(c, c));
	COLOR = vec4(col * mask, 1.0);
}
