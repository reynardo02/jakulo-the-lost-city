shader_type spatial;
// Berghang zwischen Pass und Tal (Level 6): oben Schnee, darunter Fels, unten Gras,
// dazu ein Serpentinenpfad hinunter zur Stadt. Höhen in Weltkoordinaten.
// Ohne Passnebel (der färbt das Tal weiß), dafür derselbe leichte Dunst wie valley.gdshader.
render_mode fog_disabled;

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float floor_y = -45.0;
uniform float grass_top = 22.0;      // bis hier (über dem Talboden) Gras
uniform float snow_line = 68.0;      // ab hier Schnee (Kante der Aussicht liegt bei 69,5)
uniform vec3 grass_dark : source_color = vec3(0.11, 0.25, 0.08);
uniform vec3 grass_light : source_color = vec3(0.26, 0.41, 0.14);
uniform vec3 alpine : source_color = vec3(0.36, 0.40, 0.22);   // magere Bergwiese
uniform vec3 rock_dark : source_color = vec3(0.30, 0.28, 0.26);
uniform vec3 rock_light : source_color = vec3(0.56, 0.53, 0.49);
uniform vec3 snow_color : source_color = vec3(0.92, 0.94, 0.98);
uniform vec3 dirt_color : source_color = vec3(0.45, 0.36, 0.25);
uniform vec2 path_points[7];
uniform float path_width = 2.6;
uniform vec3 haze_color : source_color = vec3(0.66, 0.73, 0.78);
uniform float haze_start = 140.0;
uniform float haze_end = 800.0;
uniform float haze_max = 0.7;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float s = 0.05;
	return texture(rock_tex, p.zy * s).rgb * w.x + texture(rock_tex, p.xz * s).rgb * w.y + texture(rock_tex, p.xy * s).rgb * w.z;
}

void fragment() {
	vec2 p = world_pos.xz;
	float h = world_pos.y - floor_y;
	float up = world_nrm.y;
	float n = noise(p * 0.05) * 0.6 + noise(p * 0.2) * 0.3 + noise(p * 0.9) * 0.1;

	vec3 grass = mix(grass_dark, grass_light, n);
	// Fels: Schichtung entlang der Höhe plus Texturdetail (entsättigt)
	vec3 tex = triplanar(world_pos, world_nrm);
	float detail = dot(tex, vec3(0.333));
	float strata = noise(vec2(world_pos.y * 0.35, p.x * 0.02 + p.y * 0.02));
	vec3 rock = mix(rock_dark, rock_light, clamp(strata * 0.6 + detail * 0.8 - 0.1, 0.0, 1.0));
	// Gras unten, nach oben magere Wiese, dann Fels; steile Stellen sind immer Fels
	float g = 1.0 - smoothstep(grass_top - 6.0, grass_top + 10.0, h + (n - 0.5) * 14.0);
	vec3 col = mix(alpine, grass, g);
	float meadow = 1.0 - smoothstep(grass_top + 8.0, grass_top + 26.0, h + (n - 0.5) * 16.0);
	meadow *= smoothstep(0.55, 0.8, up);
	col = mix(rock, col, meadow);
	// Schnee oben auf flacheren Stellen, Flecken zur Schneegrenze hin
	float snow = smoothstep(snow_line - 8.0, snow_line + 8.0, h + (n - 0.5) * 24.0) * smoothstep(0.45, 0.75, up + (n - 0.5) * 0.2);
	col = mix(col, snow_color * (0.86 + 0.14 * n), snow);
	// Serpentinenpfad
	float d = 1e6;
	for (int i = 0; i < 6; i++) {
		d = min(d, seg_dist(p, path_points[i], path_points[i + 1]));
	}
	float on_path = 1.0 - smoothstep(path_width * 0.5, path_width * 0.5 + 0.8, d + (noise(p * 1.3) - 0.5) * 0.8);
	vec3 dirt = mix(dirt_color, snow_color * 0.85, snow * 0.6);
	col = mix(col, dirt, on_path);

	float haze = smoothstep(haze_start, haze_end, length(VERTEX)) * haze_max;
	ALBEDO = mix(col, haze_color, haze);
	ROUGHNESS = mix(0.95, 0.6, snow);
	SPECULAR = mix(0.15, 0.35, snow);
}
