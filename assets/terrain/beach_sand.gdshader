shader_type spatial;

varying vec3 world_pos;

#include "res://assets/terrain/ground_noise.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float variation = noise_at(p * 0.42) * 0.7 + noise_at(p * 1.9) * 0.3;
	// Unregelmäßiger Spülsaum und auslaufende Sandrippel parallel zur Küste.
	float wet = 1.0 - smoothstep(-0.74, -0.44, world_pos.y + 0.17 * (variation - 0.5));
	float phase = p.y * 19.0 + 5.0 * noise_at(p * vec2(0.65, 1.1)) + variation * 9.0;
	float ripple = sin(phase) * smoothstep(0.24, 0.75, variation) * (1.0 - smoothstep(0.45, 2.8, fwidth(phase)));
	float grain = (hash(floor(p * 85.0)) - 0.5) * (1.0 - smoothstep(0.01, 0.045, length(fwidth(p))));
	vec3 sand = mix(vec3(0.39, 0.255, 0.13), vec3(0.68, 0.52, 0.32), variation);
	ALBEDO = sand * mix(1.0, 0.48, wet) + ripple * 0.038 + grain * 0.075;
	ROUGHNESS = mix(0.94, 0.38, wet);
	SPECULAR = mix(0.18, 0.44, wet);
}
