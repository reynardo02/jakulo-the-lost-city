shader_type spatial;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float path(vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(pos - a - d * clamp(dot(pos - a, d) / dot(d, d), 0.0, 1.0));
}

void fragment() {
	vec3 turf = texture(grass, pos * 0.23).rgb;
	float grain = texture(grass, pos * 0.09).g;
	float dist = min(path(vec2(0,16), vec2(0,-10)), length(pos) - 3.0);
	dist = min(dist, path(vec2(0,0), vec2(-10,-4)));
	dist = min(dist, path(vec2(-10,-4), vec2(-10,-10)));
	dist = min(dist, path(vec2(0,0), vec2(11,2)));
	dist = min(dist, path(vec2(-12,10), vec2(0,5)));
	dist = min(dist, path(vec2(4,6), vec2(12,11)));
	dist = min(dist, length(pos - vec2(6,7)) - 1.15);
	float dirt = 1.0 - smoothstep(0.65, 1.55, dist + grain * 1.6);
	ALBEDO = mix(turf, vec3(0.46,0.26,0.105) * (0.65 + grain + turf.g), dirt);
	ROUGHNESS = 0.95;
}
