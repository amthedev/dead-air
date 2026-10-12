shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

// Night-vision overlay for people on the CCTV sets: under the cameras' infrared illuminators,
// retroreflective tape and skin glow. Brightens the light parts of the base texture only.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float strength = 0.9;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	ALBEDO = vec3(pow(l, 1.6) * strength) + vec3(0.05);
}
