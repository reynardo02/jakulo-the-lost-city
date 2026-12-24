shader_type spatial;
// Blankes Eis an den Kletterwänden und der Eisbrücke von Level 6: blau, glatt, mit Rissen.
// Leuchtet leicht, damit die Kletterstellen auch auf "Niedrig" vom Schnee abstechen.

#include "res://assets/level6/noise.gdshaderinc"

uniform vec3 deep_color : source_color = vec3(0.12, 0.42, 0.68);
uniform vec3 surface_color : source_color = vec3(0.62, 0.86, 0.97);
uniform float glow : hint_range(0.0, 1.0) = 0.18;
uniform float bump_strength = 0.35;
uniform vec3 snow_color = vec3(0.9, 0.94, 0.98);   // Schnee auf waagrechten Flächen

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = abs(world_normal.y) > 0.5 ? world_pos.xz : (abs(world_normal.x) > abs(world_normal.z) ? world_pos.zy : world_pos.xy);
	float n = l6_fbm(p * 0.9);
	// Senkrechte Schlieren wie gefrorenes Schmelzwasser
	float streak = l6_noise(vec2(p.x * 3.0, p.y * 0.4));
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(l6_noise(p * 2.2 + 3.1) - 0.5));
	crack *= smoothstep(0.35, 0.6, l6_noise(p * 0.7));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color, surface_color, clamp(0.25 + 0.45 * n + 0.25 * streak + 0.4 * fres, 0.0, 1.0));
	col = mix(col, vec3(0.92, 0.97, 1.0), crack * 0.75);
	// Oberseiten tragen etwas Schnee
	col = mix(col, snow_color, smoothstep(0.7, 0.95, world_normal.y) * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.06 + 0.25 * n + crack * 0.3;
	SPECULAR = 0.75;
	EMISSION = deep_color * glow * (0.6 + 0.4 * streak);
	NORMAL = l6_bump(NORMAL, VERTEX, n * 0.5 + streak * 0.2 - crack * 0.15, bump_strength);
}
