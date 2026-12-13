shader_type spatial;
// Flügelschlag für den Schneegeier (scripts/snowball_bird.gd): Ecken außerhalb des Rumpfs
// werden umso stärker gehoben/gesenkt, je weiter außen sie liegen. Modell-Koordinaten:
// Flügel entlang x, Rumpf in der Mitte.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform bool use_tex = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float flap = 0.0;        // -1 .. 1
uniform float half_span = 1.0;   // halbe Spannweite (Modelleinheiten)
uniform float body_half = 0.1;   // halbe Rumpfbreite: bleibt starr
uniform float lift = 0.3;        // Hub der Flügelspitzen (Modelleinheiten)

void vertex() {
	float s = clamp((abs(VERTEX.x) - body_half) / max(half_span - body_half, 0.001), 0.0, 1.0);
	float bend = s * s;
	VERTEX.y += flap * lift * bend;
	// Beim Hochschlagen rücken die Spitzen etwas nach innen (Flügel bleibt gleich lang).
	VERTEX.x -= sign(VERTEX.x) * abs(flap) * lift * 0.35 * bend * s;
}

void fragment() {
	vec4 c = tint;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.85;
}
