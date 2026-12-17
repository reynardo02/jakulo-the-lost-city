shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Fläche im magischen Portal (scenes/ruins/magic_portal.tscn).
// activation = 0: verschlossen, tiefschwarz (man sieht nichts und kommt nicht durch).
// activation = 1: offen, blau schimmernde, langsam wabernde Fläche.
// scripts/magic_portal.gd blendet beim Öffnen weich von 0 auf 1 über.

uniform float activation : hint_range(0.0, 1.0) = 0.0;
uniform vec3 glow_color : source_color = vec3(0.25, 0.55, 1.0);  // Blau des offenen Portals
uniform vec3 deep_color : source_color = vec3(0.02, 0.06, 0.22); // dunkles Blau in der Mitte
uniform float edge_width = 0.07;      // Breite des Randschimmers (Anteil der Fläche)
uniform float swirl_speed = 0.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += value_noise(p) * a;
		p *= 2.1;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 c = UV - 0.5;
	// Strudel: Koordinaten je nach Abstand zur Mitte langsam verdreht
	float r = length(c * vec2(1.0, 0.65));
	float ang = TIME * swirl_speed + r * 6.0;
	mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
	float n = fbm(rot * c * 4.0 + vec2(0.0, TIME * 0.08));
	float n2 = fbm(rot * c * 7.0 - vec2(TIME * 0.06, 0.0));

	// Abstand zum Rand der Öffnung (0 am Rand, 0.5 in der Mitte)
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float rim = 1.0 - smoothstep(0.0, edge_width, edge);
	float flicker = 0.8 + 0.2 * sin(TIME * 2.3 + n * 8.0);

	// Offenes Portal: dunkelblauer Grund, helle wabernde Schlieren, schimmernder Rand
	vec3 open_col = deep_color * (0.6 + 0.8 * n);
	float streaks = smoothstep(0.45, 0.8, n * 0.7 + n2 * 0.5);
	open_col += glow_color * streaks * 0.55 * flicker;
	open_col += glow_color * pow(1.0 - clamp(r * 2.0, 0.0, 1.0), 2.0) * 0.25 * (0.7 + 0.3 * n2);
	open_col += mix(glow_color, vec3(0.8, 0.9, 1.0), 0.35) * rim * rim * 0.9 * flicker;

	// Verschlossen: reines Schwarz
	ALBEDO = open_col * activation;
}
