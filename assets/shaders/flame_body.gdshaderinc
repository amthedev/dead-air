// The flame's shape, shared by its body (flame.gdshader, alpha-blended) and its glowing core
// (flame_core.gdshader, additive): noise warping a tongue up from a burning edge.
uniform float seed = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform bool billboard = true;   // false: a fixed quad (crossed pairs on the panel, R4)
uniform float speed = 0.9;   // (slow, broad shapes: a temporal upscaler smears fast fine noise into a blur)
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	if (billboard) {   // Y-billboard, keeping the node's scale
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


// f: how much flame there is at uv (0 none); heat 0..1 how hot; ember: the glowing bed at the root.
float flame_field(vec2 UVin, out float heat, out float ember) {
	vec2 uv = vec2(UVin.x, 1.0 - UVin.y);   // 0 at the root, 1 at the tip
	float t = TIME * speed + seed * 17.0;
	// The body sways and the noise warps it: the higher, the more it wanders and tears (R6 review:
	// round-bottomed drops like paper cut-outs, no embers at the root, no ragged tips).
	float sway = (fbm(vec2(uv.y * 2.0 - t * 0.8, seed * 3.0)) - 0.5) * 0.3 * uv.y;
	float warp = fbm(vec2(uv.x * 3.0 + seed, uv.y * 2.4 - t * 1.2));
	float x = uv.x - 0.5 - sway + (warp - 0.5) * 0.3 * uv.y;
	float width = 0.47 * pow(max(1.0 - uv.y, 0.0), 0.35);   // (broad on the burning edge, no rounded bottom)
	float edge = 1.0 - smoothstep(0.15, 1.0, abs(x) / max(width, 0.001));
	float n = fbm(vec2(x * 5.0 + seed, uv.y * 3.5 - t * 1.6));
	float tear = fbm(vec2(x * 9.0 - seed, uv.y * 6.0 - t * 2.2));
	float f = edge * (0.5 + 0.8 * n) - pow(uv.y, 1.3) * (0.5 + 0.9 * tear);
	f *= smoothstep(0.0, 0.07, uv.y + (n - 0.5) * 0.08);   // (a ragged root, not a ruled line)
	ember = smoothstep(0.14, 0.0, uv.y) * edge;   // (the glowing bed it rises from)
	heat = clamp(f * 1.4 * (0.55 + 0.7 * n), 0.0, 1.0) * (1.1 - 0.55 * uv.y) + ember * 0.3;   // (it varies inside: one flat body read as a paper cut-out)
	return f;
}
