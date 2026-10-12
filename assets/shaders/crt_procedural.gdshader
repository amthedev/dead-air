shader_type spatial;
render_mode unshaded, cull_disabled;

// In-world CRT face for the style test: phosphor glow, scanlines, curvature vignette, noise and a
// procedural "content" (0 = oscilloscope trace, 1 = text rows). Phase 1 replaces the content with
// a SubViewport texture; the surface treatment stays.

uniform vec3 phosphor : source_color = vec3(0.45, 1.0, 0.62);
uniform float brightness = 2.2;
uniform int content = 0;
uniform float scanlines = 240.0;
uniform float noise_amount = 0.12;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 c = uv * 2.0 - 1.0;
	float vignette = clamp(1.0 - dot(c * vec2(0.85, 1.0), c * vec2(0.85, 1.0)) * 0.55, 0.0, 1.0);
	float t = TIME + seed;
	float signal = 0.0;
	if (content == 0) {
		float wave = 0.5 + 0.18 * sin(uv.x * 23.0 + t * 3.0) * sin(uv.x * 5.0 - t * 1.3)
			+ 0.04 * sin(uv.x * 140.0 + t * 20.0);
		signal = smoothstep(0.035, 0.0, abs(uv.y - wave)) * 1.2;
		float grid = step(0.985, fract(uv.x * 8.0)) + step(0.985, fract(uv.y * 6.0));
		signal += grid * 0.12;
	} else if (content >= 3) {
		signal = 0.0;   // blank glass: text is drawn over it (the title screen's typed lines)
	} else {
		float row = floor(uv.y * 14.0);
		float in_row = fract(uv.y * 14.0);
		float glyph = floor(uv.x * 34.0);
		float len = 8.0 + floor(hash(vec2(row, floor(t * 0.5) * 0.0 + seed)) * 24.0);
		float on = step(hash(vec2(glyph, row + seed)), 0.72) * step(glyph, len) * step(0.25, in_row) * step(in_row, 0.8);
		on *= step(0.08, uv.x) * step(uv.y, 0.92) * step(0.08, uv.y);
		float cursor = step(row, 11.0) * step(11.0, row) * step(glyph, len + 1.0) * step(len + 1.0, glyph) * step(0.5, fract(t * 1.5));
		signal = (on + cursor) * 0.9;
	}
	float scan = 0.72 + 0.28 * sin(uv.y * scanlines * 3.14159);
	float n = hash(uv * 512.0 + fract(t * 7.0)) * noise_amount;
	float flicker = 0.96 + 0.04 * sin(t * 60.0);
	vec3 col = phosphor * (0.09 + signal) * scan * flicker + n * phosphor;
	ALBEDO = col * vignette * brightness;
}
