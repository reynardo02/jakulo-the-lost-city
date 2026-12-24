shader_type spatial;
render_mode unshaded;
// Zähe Lava: dunkle Krustenschollen, dazwischen glühende Risse, die langsam wandern.
uniform vec2 flow = vec2(0.05, 0.12);
uniform float energy = 1.4;
varying vec3 w;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
// Abstand zum Rand der nächsten Scholle
float cracks(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = 8.0; float b = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = 0.5 + 0.38 * sin(TIME * 0.35 + 6.283 * h2(i + g));
		float d = length(g + o - f);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = w.xz - flow * TIME;
	vec2 bend = vec2(n(p * 1.1), n(p * 1.1 + 7.0)) * 0.7;
	float edge = cracks(p * 0.62 + bend);
	float hot = 1.0 - smoothstep(0.02, 0.34, edge);
	float pulse = 0.75 + 0.25 * sin(TIME * 1.4 + n(p * 0.4) * 9.0);
	float melt = smoothstep(0.62, 0.85, n(p * 0.45 + TIME * 0.05));
	hot = clamp(hot + melt * 0.55, 0.0, 1.0) * pulse;
	vec3 crust = vec3(0.055, 0.02, 0.015) * (0.6 + n(p * 5.0));
	vec3 glow = mix(vec3(0.75, 0.07, 0.0), vec3(1.0, 0.62, 0.12), hot * hot);
	ALBEDO = mix(crust + vec3(0.10, 0.012, 0.0), glow * energy, smoothstep(0.08, 0.6, hot));
}
