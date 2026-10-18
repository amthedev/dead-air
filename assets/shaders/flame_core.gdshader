// The glowing core of a tongue of flame: the same shape as its body (flame_body.gdshaderinc), added
// on top only where it is hot, brighter than anything round it (R7 review: the body alone was no
// brighter than the dials beside it).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/shaders/flame_body.gdshaderinc"

void fragment() {
	float heat;
	float ember;
	float f = flame_field(UV, heat, ember);
	float hot = pow(clamp(heat, 0.0, 1.0), 2.0) + ember * 0.5;
	ALBEDO = mix(vec3(1.0, 0.35, 0.05), vec3(1.0, 0.62, 0.22), clamp(heat, 0.0, 1.0)) * hot * 0.9 * strength;
	ALPHA = smoothstep(0.0, 0.2, f);
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALPHA *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);
}
