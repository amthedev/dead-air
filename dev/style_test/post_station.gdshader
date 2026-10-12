shader_type canvas_item;

// Station "lens": film grain, light chromatic aberration at the edges and vignette.
// Proposed look for the final post stack (ART_BIBLE section 6).

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float grain = 0.045;
uniform float aberration = 0.0018;
uniform float vignette = 0.38;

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
	col *= 1.0 - vignette * smoothstep(0.05, 0.55, d * 1.6);
	float g = hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 91.0) - 0.5;
	col += g * grain * (0.6 + 0.4 * (1.0 - dot(col, vec3(0.333))));
	COLOR = vec4(col, 1.0);
}
