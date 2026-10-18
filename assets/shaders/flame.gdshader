// A tongue of flame (PanelFireView): its body, alpha-blended, deep red at the torn edges to orange;
// the light of its hot core comes in a second, additive pass (flame_core.gdshader). Seen from the
// front an alpha-blended flame alone read as orange paper (R7 review).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/shaders/flame_body.gdshaderinc"

void fragment() {
	float heat;
	float ember;
	float f = flame_field(UV, heat, ember);
	float y = 1.0 - UV.y;
	vec3 c = mix(vec3(0.22, 0.01, 0.0), vec3(0.75, 0.12, 0.0), smoothstep(0.02, 0.3, heat));
	c = mix(c, vec3(0.9, 0.3, 0.02), smoothstep(0.3, 0.7, heat));
	ALBEDO = c * (0.55 + 0.35 * clamp(heat, 0.0, 1.0));
	ALPHA = clamp(smoothstep(0.0, 0.3, f) * (0.65 + 0.3 * heat) + ember * 0.5, 0.0, 1.0) * strength;
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	behind.xyz /= behind.w;
	ALPHA *= clamp(1.0 - smoothstep(behind.z + 0.025, behind.z, VERTEX.z), 0.0, 1.0);
}
