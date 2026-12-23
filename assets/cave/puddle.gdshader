shader_type spatial;
// Pfütze unter einer Tropfstelle: dunkles, spiegelndes Wasser mit weichem Rand. Wo die
// Tropfen fallen (drip_center, Weltkoordinaten xz), laufen Ringe nach außen.
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 water_color : source_color = vec3(0.07, 0.075, 0.07);
uniform vec2 drip_center = vec2(0.0, 0.0);
uniform float drip_rate = 0.8;
uniform float has_drip = 1.0;

varying vec3 world_pos;
varying float edge;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	edge = COLOR.r;
}

float ring(float d, float t) {
	float r = t * 0.75;
	return exp(-pow((d - r) * 22.0, 2.0)) * (1.0 - t);
}

void fragment() {
	vec2 rel = world_pos.xz - drip_center;
	float d = length(rel);
	float wave = 0.0;
	for (int i = 0; i < 3; i++) {
		float t = fract(TIME * drip_rate + float(i) / 3.0);
		wave += ring(d, t);
	}
	wave *= has_drip;
	vec2 dir = d > 0.001 ? rel / d : vec2(0.0);
	vec3 n = normalize(vec3(dir.x * wave * 0.5, 1.0, dir.y * wave * 0.5));
	ALBEDO = water_color;
	ROUGHNESS = 0.03;
	METALLIC = 0.1;
	SPECULAR = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALPHA = clamp(edge, 0.0, 1.0) * 0.88;
}
