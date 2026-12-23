shader_type spatial;
// Boden des Abstiegs ins Tal (Level 7): oben Schnee, dann Matsch und Geröll, unten Gras.
// Die Vertexfarbe sagt, wo der Pfad liegt (r = 1), steile Stellen sind immer Fels.
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow_line = 17.5;
uniform float grass_line = 11.0;
uniform vec3 grass_dark : source_color = vec3(0.10, 0.21, 0.06);
uniform vec3 grass_light : source_color = vec3(0.25, 0.38, 0.12);
uniform vec3 mud_color : source_color = vec3(0.25, 0.19, 0.13);
uniform vec3 dirt_color : source_color = vec3(0.43, 0.34, 0.23);
uniform vec3 snow_color : source_color = vec3(0.86, 0.90, 0.96);

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec3 triplanar(sampler2D tex, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(tex, p.zy * s).rgb * w.x + texture(tex, p.xz * s).rgb * w.y + texture(tex, p.xy * s).rgb * w.z;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 p = wpos.xz;
	float n = noise(p * 0.12) * 0.5 + noise(p * 0.55) * 0.3 + noise(p * 2.3) * 0.2;
	vec3 tex = triplanar(rock_tex, wpos, wnrm, 0.22);
	float detail = dot(tex, vec3(0.333));
	float up = wnrm.y;
	float path = smoothstep(0.35, 0.75, COLOR.r + (n - 0.5) * 0.5);
	vec3 rock = mix(tex, vec3(detail), 0.35) * vec3(1.05, 0.98, 0.88);
	vec3 grass = mix(grass_dark, grass_light, n) * (0.7 + detail * 0.7);
	vec3 mud = mud_color * (0.6 + detail * 1.0);
	vec3 dirt = dirt_color * (0.6 + detail * 0.9);
	float h = wpos.y + (n - 0.5) * 5.0;
	float green = 1.0 - smoothstep(grass_line, grass_line + 4.0, h);
	vec3 col = mix(mix(mud, rock, 0.45), grass, green);
	col = mix(col, mix(mud, dirt, green), path);
	col = mix(rock, col, smoothstep(0.62, 0.8, up));
	float snow = smoothstep(snow_line - 2.0, snow_line + 1.5, h + path * -1.5) * smoothstep(0.5, 0.72, up + (n - 0.5) * 0.2);
	col = mix(col, snow_color * (0.84 + 0.16 * n) * mix(1.0, 0.9, path), snow);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.7, snow);
	SPECULAR = 0.2;
	vec3 nm = triplanar(rock_nrm, wpos, wnrm, 0.22) * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(nm.x, 0.0, nm.y, 0.0)).xyz * mix(0.45, 0.12, max(snow, green * (1.0 - path))));
}
