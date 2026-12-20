shader_type spatial;
// Nebel am Levelrand. Ein Vollbild-Quad läuft für jedes Pixel den Blickstrahl ab und
// sammelt Nebel überall dort, wo die Maske "draußen" sagt (schwarz) und der Punkt
// unter der Nebelobergrenze liegt. Ergebnis: eine weiche Nebelbank rund um das Level,
// die Bodenplatte, ihre Kante und die Leere dahinter verschluckt. Im Level selbst
// (Maske weiß) bleibt alles klar, der Himmel über der Nebelbank auch.
// Maske bauen: tools/build_edge_fog_mask.gd. Knoten: scenes/props/edge_fog.tscn.
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// weiß = Level-Inhalt, schwarz = draußen; ohne Maske kein Nebel
uniform sampler2D mask : hint_default_white, filter_linear, repeat_disable;
// Weltbereich der Maske: x, z, Breite, Tiefe (Meter)
uniform vec4 mask_rect = vec4(-100.0, -100.0, 200.0, 200.0);

uniform vec4 fog_color : source_color = vec4(0.78, 0.8, 0.7, 1.0);
// Boden der Nebelbank (Welt-y) und ihre Höhe: voll dicht bis zur halben Höhe, oben weich
uniform float fog_floor = -2.0;
uniform float fog_height = 14.0;
// wie schnell der Nebel dicht wird (pro Meter draußen)
uniform float density = 0.1;
// so weit wird der Blickstrahl abgelaufen (m); dahinter zählt alles als draußen
uniform float max_distance = 320.0;
// Nebel erst ab dieser Entfernung zur Kamera (m)
uniform float near_clear = 6.0;
uniform float max_alpha = 1.0;
// Zusätzlich: alles, was weiter weg als far_start liegt und knapp unter/über dem
// Horizont, wird bis far_end ganz eingenebelt (versteckt Kanten von Bodenplatten,
// die noch innerhalb der Maske liegen). far_end <= far_start schaltet das ab.
uniform float far_start = 45.0;
uniform float far_end = 150.0;
// leichte Schwaden (0 = aus)
uniform float wisps = 0.3;

const int STEPS = 24;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float outside(vec3 p) {
	vec2 uv = (p.xz - mask_rect.xy) / mask_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return 1.0;
	}
	return 1.0 - texture(mask, uv).r;
}

void vertex() {
	// Quad 2x2 deckt den ganzen Bildschirm ab, egal wo die Kamera ist
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	vec3 ndc_dir = vec3(SCREEN_UV * 2.0 - 1.0, 0.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec3 ndc_dir = vec3(SCREEN_UV * 2.0 - 1.0, 0.5);
#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float dist = abs(view.w) < 1e-6 ? 1e6 : length(view.xyz / view.w);
	vec4 vd = INV_PROJECTION_MATRIX * vec4(ndc_dir, 1.0);
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(normalize(vd.xyz / vd.w), 0.0)).xyz);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;

	float end = min(dist, max_distance);
	float optical = 0.0;
	float prev = near_clear;
	// Zufallsversatz pro Pixel gegen Streifen
	float jitter = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	// Schritte werden nach hinten größer (nah genau, fern grob)
	for (int i = 1; i <= STEPS; i++) {
		float t = float(i) / float(STEPS);
		float d = mix(near_clear, max_distance, t * t);
		if (prev >= end) {
			break;
		}
		float seg_end = min(d, end);
		float mid = mix(prev, seg_end, jitter);
		vec3 p = cam + dir * mid;
		float h = 1.0 - smoothstep(fog_floor + fog_height * 0.45, fog_floor + fog_height, p.y);
		optical += outside(p) * h * (seg_end - prev);
		prev = seg_end;
	}
	// Strahl, der bis zum Ende läuft (Himmel/Leere), unter der Nebeloberkante: ganz zu
	if (dist > max_distance) {
		vec3 p = cam + dir * max_distance;
		float h = 1.0 - smoothstep(fog_floor + fog_height * 0.45, fog_floor + fog_height, p.y);
		optical += h * 1000.0;
	}
	float a = 1.0 - exp(-optical * density);
	if (far_end > far_start) {
		float far_a = smoothstep(far_start, far_end, dist) * (1.0 - smoothstep(-0.03, 0.12, dir.y));
		a = max(a, far_a);
	}
	float n = noise(vec3(dir.xz * 4.0 / (abs(dir.y) + 0.3), TIME * 0.03)) * 0.6
			+ noise(vec3(dir.xz * 11.0, TIME * 0.05 + 3.0)) * 0.4;
	a *= 1.0 - wisps * (1.0 - n) * (1.0 - a * a);
	ALBEDO = fog_color.rgb * (1.0 + wisps * 0.1 * (n - 0.5));
	ALPHA = clamp(a * max_alpha, 0.0, 1.0);
}
