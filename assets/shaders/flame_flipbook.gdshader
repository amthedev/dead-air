// A fire that moves: a filmed flame played frame by frame (assets/textures/fx/fire_flipbook.png,
// 6x6 frames cropped from CGHEVEN's "Large Campfire Loop - No Smoke" flipbook, CC0; credit in
// docs/CREDITS.md). Each copy starts at its own frame and plays at its own pace, blending each frame
// into the next; added to what is behind it (its alpha weighs the colour), so it is light, not paint.
// Allan, 17/10: the photo flames were too static, "pegar o fogo já pronto".
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float fps = 24.0;
uniform float brightness = 1.2;
uniform bool billboard = false;   // true: turns about its up axis to face the camera
uniform bool flip = false;        // mirrored, so neighbours do not look alike
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

const float COLS = 6.0;
const float ROWS = 6.0;

void vertex() {
	if (billboard) {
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
	}
}

vec4 frame(float i, vec2 uv) {
	float f = mod(i, COLS * ROWS);
	vec2 cell = vec2(mod(f, COLS), floor(f / COLS));
	return texture(atlas, (cell + clamp(uv, vec2(0.002), vec2(0.998))) / vec2(COLS, ROWS));
}

void fragment() {
	vec2 uv = UV;
	if (flip) {
		uv.x = 1.0 - uv.x;
	}
	float t = TIME * fps * (0.85 + 0.3 * fract(seed * 0.618)) + seed * 7.3;
	float i = floor(t);
	vec4 a = frame(i, uv);
	vec4 b = frame(i + 1.0, uv);
	vec4 c = mix(a, b, fract(t));
	ALBEDO = c.rgb * c.a * brightness * strength;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALBEDO *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);
}
