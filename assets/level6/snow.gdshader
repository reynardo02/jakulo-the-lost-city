shader_type spatial;
// Schnee auf Boden, Rampen und Kanten von Level 6. Am Stollenausgang (großes z) nasser Fels,
// dann Reif, weiter oben geschlossene Schneedecke. Alles prozedural, keine Texturen.

#include "res://assets/level6/noise.gdshaderinc"

uniform vec3 snow_color : source_color = vec3(0.84, 0.87, 0.92);
uniform vec3 shade_color : source_color = vec3(0.58, 0.67, 0.82);
uniform vec3 rock_color : source_color = vec3(0.2, 0.18, 0.16);
// Übergang Fels -> Schnee entlang -z (Weltmeter)
uniform float frost_start_z = 7.0;
uniform float frost_end_z = -12.0;
// Kanten etwas dunkler, damit der Weg lesbar bleibt
uniform float darken : hint_range(0.0, 0.5) = 0.0;
uniform float bump_strength = 0.6;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(world_normal.y) > 0.5 ? world_pos.xz : (abs(world_normal.x) > abs(world_normal.z) ? world_pos.zy : world_pos.xy);
	float big = l6_fbm(p * 0.35);
	float fine = l6_noise(p * 7.0);
	float cover = smoothstep(frost_start_z, frost_end_z, world_pos.z);
	cover = clamp(cover * 1.5 - 0.25 + (big - 0.5) * 0.8, 0.0, 1.0);
	float up = clamp(world_normal.y, 0.0, 1.0);
	float snow = cover * mix(0.6, 1.0, up);
	// Reif: helle Sprenkel auf dem Fels, bevor die Decke geschlossen ist
	float frost = smoothstep(0.6, 0.95, l6_noise(p * 16.0)) * smoothstep(0.05, 0.5, cover);
	vec3 rock = rock_color * (0.75 + 0.5 * big);
	rock = mix(rock, vec3(0.78, 0.83, 0.9), frost * 0.5);
	vec3 white = mix(shade_color, snow_color, smoothstep(0.2, 0.8, big) * 0.75 + 0.25 * fine);
	float k = smoothstep(0.4, 0.7, snow);
	ALBEDO = mix(rock, white, k) * (1.0 - darken);
	ROUGHNESS = mix(0.32, 0.88, k);
	SPECULAR = mix(0.6, 0.35, k);
	// Glitzern im Schnee, nur ganz fein
	float glint = step(0.992, l6_hash(floor(world_pos.xz * 30.0))) * k;
	EMISSION = vec3(glint * 0.25);
	float h = big * 0.6 + fine * 0.08 * k;
	NORMAL = l6_bump(NORMAL, VERTEX, h, bump_strength);
}
