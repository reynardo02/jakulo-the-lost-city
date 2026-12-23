shader_type spatial;
// Treibsand in Level 4: nasser, zäher Lehm. Langsam wandernde Schlieren, flache Mulden, in
// denen Wasser glänzt, und gelegentlich eine Blase. Keine Texturen, nur Rauschen.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 mud_dark : source_color = vec3(0.21, 0.15, 0.09);
uniform vec3 mud_light : source_color = vec3(0.46, 0.35, 0.21);
uniform vec3 water_tint : source_color = vec3(0.12, 0.11, 0.08);
uniform float flow_speed = 0.035;
uniform float scale = 0.55;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float height_at(vec2 p) {
	float t = TIME * flow_speed;
	vec2 warp = vec2(fbm(p * 0.7 + vec2(t, -t)), fbm(p * 0.7 + vec2(-t * 0.8, t * 1.1)));
	return fbm(p * 1.3 + warp * 2.2);
}

void fragment() {
	vec2 p = world_pos.xz * scale;
	float h = height_at(p);
	float e = 0.03;
	float hx = height_at(p + vec2(e, 0.0));
	float hz = height_at(p + vec2(0.0, e));
	vec3 n = normalize(vec3((h - hx) * 3.5, 1.0, (h - hz) * 3.5));
	// Blasen: kleine Ringe, die kurz aufgehen
	vec2 cell = floor(world_pos.xz * 1.4);
	vec2 local = fract(world_pos.xz * 1.4) - 0.5;
	float seed = hash(cell);
	float phase = fract(TIME * (0.12 + seed * 0.1) + seed * 7.0);
	float bubble = (seed > 0.86) ? smoothstep(0.12, 0.0, abs(length(local) - phase * 0.35)) * (1.0 - phase) : 0.0;
	float wet = smoothstep(0.42, 0.3, h);
	vec3 col = mix(mud_dark, mud_light, smoothstep(0.25, 0.75, h));
	col = mix(col, water_tint, wet * 0.6);
	ALBEDO = col;
	ROUGHNESS = mix(0.75, 0.12, max(wet, bubble));
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, bubble * 0.6, 0.0, 0.0)).xyz);
}
