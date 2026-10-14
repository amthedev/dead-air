shader_type canvas_item;

// Station "lens": light chromatic aberration at the edges, vignette and, with TAA, a light
// contrast-adaptive sharpen. Film grain is off by default (Allan: "conserte qualquer ruído"; the
// noise audit measured it as the only thing flickering on a still picture).

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.0;
uniform float aberration = 0.0018;
uniform float vignette = 0.38;
// Contrast-adaptive sharpening after TAA (which softens fine texture): each pixel is pushed away
// from its four neighbours, less where the local contrast is already high, so edges do not ring.
uniform float sharpen = 0.0;
// The darkest tones are lifted to a deep grey, never pure black (Allan, 14/10: facing an unlit wall
// the screen went to 0 and looked broken). Only near-black moves; constant, so nothing flickers.
uniform float black_floor = 0.022;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float d = dot(c, c);
	vec2 off = c * aberration * d * 4.0;
	vec3 col;
	col.r = texture(screen, uv + off).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - off).b;
	if (sharpen > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 n = texture(screen, uv + vec2(0.0, -px.y)).rgb;
		vec3 s = texture(screen, uv + vec2(0.0, px.y)).rgb;
		vec3 e = texture(screen, uv + vec2(px.x, 0.0)).rgb;
		vec3 w = texture(screen, uv + vec2(-px.x, 0.0)).rgb;
		vec3 lo = min(col, min(min(n, s), min(e, w)));
		vec3 hi = max(col, max(max(n, s), max(e, w)));
		vec3 amp = clamp(min(lo, 2.0 - hi) / max(hi, vec3(1e-4)), 0.0, 1.0);
		vec3 wgt = -sqrt(amp) * 0.2 * sharpen;
		col = clamp((col + (n + s + e + w) * wgt) / (1.0 + 4.0 * wgt), 0.0, 1.0);
	}
	col *= 1.0 - vignette * smoothstep(0.05, 0.55, d * 1.6);
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col += black_floor * (1.0 - smoothstep(0.0, 0.09, lum));
	float g = hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 91.0) - 0.5;
	col += g * grain * (0.6 + 0.4 * (1.0 - dot(col, vec3(0.333))));
	COLOR = vec4(col, 1.0);
}
