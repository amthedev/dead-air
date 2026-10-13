shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Falling rain on a sheet that rides in front of a fixed CCTV camera (CitySet.add_rain: one sheet
// per depth, each scaled to fill the view). Drops fall in columns, each with its own speed and
// length (the shutter's motion blur), slanted by the wind. A drop has no light of its own: it
// catches the light of whatever is behind it (the screen), so streaks shine across lamps and lit
// walls and vanish against the dark, as rain does at night.

uniform vec2 size_m = vec2(10.0, 6.0);   // the sheet (metres)
uniform float column_m = 0.06;           // between columns of drops
uniform float drop_len = 0.32;           // a streak's length (metres)
uniform float drop_width = 0.006;        // and width (wider on far sheets: about a pixel)
uniform float speed = 9.0;               // metres per second
uniform float density = 0.22;            // share of cells that hold a drop
uniform float wind = 0.12;               // metres sideways per metre down
uniform float gain = 0.85;               // light a drop picks up from behind it
uniform vec3 tint = vec3(0.55, 0.6, 0.65);
uniform float tint_energy = 0.035;       // a little of the night sky's glow
uniform float opacity = 0.7;
uniform float seed = 0.0;
uniform vec2 area_min = vec2(-1000.0);   // where it rains (world x, z) and below what height:
uniform vec2 area_max = vec2(1000.0);    // no rain drawn under a canopy or past the set's edge
uniform float top = 1000.0;
uniform sampler2D screen : hint_screen_texture, filter_linear;   // no mipmaps: they cost a copy per frame

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 p = UV * size_m;          // metres, y downwards
	p.x += p.y * wind;
	float col = floor(p.x / column_m);
	float h = hash11(col + seed * 17.0);
	float v = speed * mix(0.85, 1.15, h);
	float cell_len = drop_len * 3.5;
	float y = p.y - TIME * v + h * 37.0;
	float cell = floor(y / cell_len);
	float hc = hash21(vec2(col, cell) + seed);
	float present = step(hc, density);
	float local = fract(y / cell_len) * cell_len;            // metres from the cell's top
	float len = drop_len * mix(0.6, 1.2, fract(hc * 7.31));
	float along = smoothstep(0.0, len * 0.25, local) * (1.0 - smoothstep(len * 0.6, len, local));
	float cx = (fract(hc * 13.7) - 0.5) * max(column_m - drop_width * 4.0, 0.0);
	float dx = abs(p.x - (col + 0.5) * column_m - cx);
	float across = 1.0 - smoothstep(drop_width * 0.35, drop_width, dx);
	vec2 inside = smoothstep(area_min, area_min + 1.0, world.xz) * (1.0 - smoothstep(area_max - 1.0, area_max, world.xz));
	float in_area = inside.x * inside.y * (1.0 - smoothstep(top - 1.0, top, world.y));
	float a = present * along * across * opacity * mix(0.45, 1.0, fract(hc * 3.7)) * in_area;
	if (a < 0.004) {
		discard;   // most of the sheet: no drop here, nothing to read behind it
	}
	vec3 behind = textureLod(screen, SCREEN_UV, 0.0).rgb;
	ALBEDO = behind * (1.0 + gain) + tint * tint_energy;
	ALPHA = a;
}
