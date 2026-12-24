shader_type spatial;
render_mode cull_disabled;
// Kanäle und See im Wasserviertel von Jakulo (Level 8): türkis, sanft fließend, Schaum an den
// Wellenkämmen. `flow` ist die Fließrichtung in Weltmetern pro Sekunde (x, z).
uniform vec2 flow = vec2(0.0, 0.6);
uniform vec3 deep : source_color = vec3(0.02, 0.27, 0.30);
uniform vec3 shallow : source_color = vec3(0.12, 0.62, 0.58);
uniform float foam_amount : hint_range(0.0, 1.0) = 0.2;
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float waves(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15;
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wpos.xz - flow * TIME;
	vec2 q = wpos.xz * 0.8 + flow * TIME * 0.4;
	float a = waves(p * 0.7);
	float b = waves(q * 1.3 + 20.0);
	float crest = a * b * 2.0;
	float foam = smoothstep(0.66, 0.95, crest) * foam_amount;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(mix(deep, shallow, clamp(crest * 0.9 + fres * 0.5, 0.0, 1.0)), vec3(0.88, 0.97, 0.95), foam);
	ROUGHNESS = mix(0.06, 0.6, foam);
	SPECULAR = 0.6;
	ALPHA = mix(0.86, 0.97, clamp(foam + fres, 0.0, 1.0));
	float dx = waves((p + vec2(0.12, 0.0)) * 0.7) - a;
	float dz = waves((p + vec2(0.0, 0.12)) * 0.7) - a;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(dx, 0.0, dz, 0.0)).xyz * 1.6);
}
