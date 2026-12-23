shader_type spatial;
// Glut in der Grube der Höhlenfabrik: dunkle Schlackeschollen, dazwischen glühende Risse, langsam treibend.
render_mode cull_back, unshaded;

uniform float flow = 0.05;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, f.x), mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1, 1)).x, f.x), f.y);
}

// Abstand zur nächsten Schollenkante
float cracks(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = 8.0;
	float b = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.4 * sin(TIME * 0.12 + 6.2831 * hash2(i + g));
			float d = length(g + o - f);
			if (d < a) {
				b = a;
				a = d;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return b - a;
}

void fragment() {
	vec2 p = world_pos.xz * 0.2 + vec2(TIME * flow, TIME * flow * 0.4);
	p += (vec2(noise(p * 2.0), noise(p * 2.0 + 9.0)) - 0.5) * 0.7;
	float edge = cracks(p);
	float fine = cracks(p * 2.7 + 3.0);
	float heat = 1.0 - smoothstep(0.0, 0.32, edge);
	heat = max(heat, (1.0 - smoothstep(0.0, 0.1, fine)) * 0.55);
	heat = max(heat, smoothstep(0.6, 0.85, noise(p * 0.8 - TIME * 0.03)) * 0.85);
	heat *= 0.85 + 0.15 * sin(TIME * 0.8 + noise(p) * 8.0);
	vec3 crust = vec3(0.045, 0.028, 0.022) * (0.6 + noise(world_pos.xz * 2.5));
	vec3 glow = mix(vec3(0.75, 0.07, 0.01), vec3(1.7, 0.72, 0.16), heat * heat);
	ALBEDO = mix(crust, glow, smoothstep(0.08, 0.6, heat));
}
