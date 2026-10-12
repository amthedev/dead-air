shader_type spatial;
// A live picture printed on paper (the chart recorder's roll, the cork board while in use): lit
// like paper, and filtered by hand when it is seen small (a viewport texture has no mipmaps, so
// thin grid lines would sparkle from across the room).

uniform sampler2D tex : source_color, filter_linear;
uniform vec2 tex_size = vec2(1024.0, 1024.0);
uniform float glow = 0.0;   // a lamp inside the machine lighting the paper (the chart recorder)

void fragment() {
	vec2 fw = fwidth(UV);
	float foot = max(fw.x * tex_size.x, fw.y * tex_size.y);
	vec3 c;
	if (foot <= 1.0) {
		c = texture(tex, UV).rgb;
	} else {
		int n = int(clamp(ceil(foot), 2.0, 6.0));
		vec2 stp = fw / float(n);
		c = vec3(0.0);
		for (int i = 0; i < n; i++) {
			for (int j = 0; j < n; j++) {
				c += texture(tex, UV + (vec2(float(i), float(j)) - float(n - 1) * 0.5) * stp).rgb;
			}
		}
		c /= float(n * n);
	}
	ALBEDO = c;
	EMISSION = c * glow * vec3(1.0, 0.93, 0.8);
	ROUGHNESS = 0.86;
	SPECULAR = 0.3;
}
