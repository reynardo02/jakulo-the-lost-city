shader_type spatial;
// Gang und Sprung des Jaguars (scripts/jaguar.gd) ohne Skelett: das Meshy-Modell
// (assets/animals/jaguar.glb) wird im Vertex-Shader verformt.
// Modell-Koordinaten: Kopf bei +z, Rücken +y, Füße bei y = -0.52, Schwanz ab z = -0.45.
// Vorderbeine z > 0.15, Hinterbeine z < 0.15, links/rechts nach Vorzeichen von x.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
// Gangzyklus in Umdrehungen (0..1 je Schritt), vom Skript hochgezählt.
uniform float gait_phase = 0.0;
// 0 = steht, 1 = volle Schrittweite.
uniform float gait_amount = 0.0;
// 0..1: duckt sich zum Sprung (Beine eingeknickt, Kopf tief).
uniform float crouch = 0.0;
// 0..1: im Sprung gestreckt (Vorderbeine nach vorn, Hinterbeine nach hinten).
uniform float stretch = 0.0;
// Schwanz schlägt (Wut vor dem Sprung = schneller).
uniform float tail_speed = 2.0;

const float HIP_Y = -0.08;
const float FOOT_Y = -0.52;

void vertex() {
	vec3 v = VERTEX;
	// Wie weit unten im Bein (0 am Rumpf, 1 am Fuß).
	float leg = clamp((HIP_Y - v.y) / (HIP_Y - FOOT_Y), 0.0, 1.0);
	bool front = v.z > 0.15;
	bool left = v.x > 0.0;
	// Kreuzgang: links hinten, links vorn, rechts hinten, rechts vorn.
	float offset = front ? (left ? 0.25 : 0.75) : (left ? 0.0 : 0.5);
	float a = TAU * (gait_phase + offset);
	float swing = sin(a);
	float lift = max(0.0, cos(a));
	VERTEX.z += swing * 0.16 * gait_amount * leg;
	VERTEX.y += lift * 0.07 * gait_amount * leg * leg;
	// Rumpf wippt im Gang leicht.
	VERTEX.y += sin(TAU * gait_phase * 2.0) * 0.015 * gait_amount * (1.0 - leg);

	// Sprung: Beine strecken sich weg vom Körper.
	float reach = front ? 1.0 : -1.0;
	VERTEX.z += stretch * 0.38 * reach * leg;
	VERTEX.y += stretch * 0.16 * leg;

	// Ducken: alles über den Füßen sinkt, Hinterteil etwas höher als der Kopf bleibt tief.
	float above = clamp((v.y - FOOT_Y) / 0.6, 0.0, 1.0);
	VERTEX.y -= crouch * 0.2 * above;
	VERTEX.y -= crouch * 0.08 * clamp((v.z - 0.45) / 0.4, 0.0, 1.0);
	VERTEX.z -= crouch * 0.05 * above;

	// Schwanz: schwingt seitlich, umso mehr, je weiter hinten.
	float tail = clamp((-v.z - 0.42) / 0.5, 0.0, 1.0);
	VERTEX.x += sin(TIME * tail_speed + v.z * 4.0) * 0.12 * tail * tail;
	VERTEX.y += stretch * 0.1 * tail;
}

void fragment() {
	ALBEDO = (tint * texture(albedo_tex, UV)).rgb;
	ROUGHNESS = 0.8;
}
