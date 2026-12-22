shader_type spatial;
// Grünes Tal unter dem Pass (Level 6). Ohne den weißen Passnebel, dafür ein eigener
// leichter Dunst zum Horizont hin, damit die Fläche nicht hart am Himmel endet.
render_mode fog_disabled;

uniform vec3 grass_dark : source_color = vec3(0.11, 0.25, 0.08);
uniform vec3 grass_light : source_color = vec3(0.26, 0.41, 0.14);
uniform vec3 haze_color : source_color = vec3(0.70, 0.79, 0.86);
uniform float haze_start = 70.0;
uniform float haze_end = 320.0;
uniform float haze_max = 0.85;

varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float n = noise(p * 0.03) * 0.6 + noise(p * 0.12) * 0.3 + noise(p * 0.6) * 0.1;
	vec3 col = mix(grass_dark, grass_light, n);
	float haze = smoothstep(haze_start, haze_end, length(VERTEX)) * haze_max;
	ALBEDO = mix(col, haze_color, haze);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
