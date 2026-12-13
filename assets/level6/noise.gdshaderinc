// Wertrauschen ohne Texturen, für Schnee und Eis in Level 6.
float l6_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float l6_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(l6_hash(i), l6_hash(i + vec2(1.0, 0.0)), u.x),
		mix(l6_hash(i + vec2(0.0, 1.0)), l6_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float l6_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * l6_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		a *= 0.5;
	}
	return v;
}

// Beulen aus einer Höhe h über die Bildschirmableitungen (ohne Normal-Map).
vec3 l6_bump(vec3 normal, vec3 vertex, float h, float strength) {
	vec3 dpdx = dFdx(vertex);
	vec3 dpdy = dFdy(vertex);
	float dhdx = dFdx(h);
	float dhdy = dFdy(h);
	vec3 r1 = cross(dpdy, normal);
	vec3 r2 = cross(normal, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
	return normalize(abs(det) * normal - grad * strength);
}
