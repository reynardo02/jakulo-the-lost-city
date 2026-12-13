shader_type spatial;
// Triplanarer Fels: Albedo, Normal und Rauheit in Weltkoordinaten, dazu Vertexfarbe
// (R Moos, G Nässe, B Mineral, A Holzanteil). Kacheln überlagern sich ohne Naht.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_rough : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform float tile_size = 2.35;
uniform float wood_tile = 1.35;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 moss_color : source_color = vec3(0.22, 0.31, 0.13);
uniform vec3 mineral_color : source_color = vec3(0.58, 0.44, 0.26);
uniform float moss_strength = 0.8;
uniform float wet_strength = 1.0;
uniform float mineral_strength = 0.5;
uniform float normal_strength = 0.85;
uniform float macro_contrast = 0.2;
// Schnee (nur Level 6, Passwände): 0 = aus. Auf Absätzen und nach oben gerichteten Flächen
// liegt er dicht, an steilen Flächen in Flecken. Entlang z wird er vom Stollenausgang
// (snow_start_z) bis snow_full_z dichter.
uniform float snow_strength = 0.0;
uniform vec3 snow_color : source_color = vec3(0.93, 0.95, 1.0);
uniform float snow_patches = 0.55;
uniform float snow_start_z = 10.0;
uniform float snow_full_z = -6.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Normal-Map nur aus R und G lesen, Z daraus berechnen. Godot importiert die Textur im Editor
// als VRAM-komprimierte Normal-Map (RGTC/BC5, nur zwei Kanäle): B ist dann 0. Mit .rgb zeigte
// die Normale in den Fels, Licht kam kaum an und die Höhle blieb fast schwarz.
vec3 unpack_normal(vec4 texel) {
	vec2 xy = texel.rg * 2.0 - 1.0;
	return vec3(xy, sqrt(max(0.0, 1.0 - dot(xy, xy))));
}

vec3 weights(vec3 normal) {
	vec3 w = pow(abs(normal), vec3(3.5));
	return w / max(w.x + w.y + w.z, 0.0001);
}

void fragment() {
	vec3 w = weights(world_normal);
	float tile = tile_size;
	vec3 rock = texture(rock_albedo, world_pos.zy / tile).rgb * w.x
			+ texture(rock_albedo, world_pos.xz / tile).rgb * w.y
			+ texture(rock_albedo, world_pos.xy / tile).rgb * w.z;
	vec3 ground = texture(ground_albedo, world_pos.xz / (tile * 1.15)).rgb;
	float up = smoothstep(0.32, 0.8, world_normal.y);
	vec3 alb = mix(rock, ground, up);

	float timber = clamp(COLOR.a, 0.0, 1.0);
	vec3 wood = texture(wood_albedo, world_pos.zy / wood_tile).rgb * w.x
			+ texture(wood_albedo, world_pos.xz / wood_tile).rgb * w.y
			+ texture(wood_albedo, world_pos.xy / wood_tile).rgb * w.z;
	alb = mix(alb, wood, timber);

	float macro = vnoise(world_pos.xz * 0.08) * 0.65 + vnoise(world_pos.xz * 0.22 + 4.2) * 0.35;
	alb *= mix(1.0 - macro_contrast, 1.0 + macro_contrast * 0.6, macro);
	alb = mix(alb, moss_color * (0.5 + macro), clamp(COLOR.r, 0.0, 1.0) * moss_strength * (1.0 - snow_strength * 0.8));
	alb = mix(alb, mineral_color, clamp(COLOR.b, 0.0, 1.0) * mineral_strength * 0.5);
	float wet = clamp(COLOR.g, 0.0, 1.0) * wet_strength;
	alb *= mix(1.0, 0.58, wet);

	vec3 tx = unpack_normal(texture(rock_normal, world_pos.zy / tile));
	vec3 ty = unpack_normal(texture(rock_normal, world_pos.xz / tile));
	vec3 tz = unpack_normal(texture(rock_normal, world_pos.xy / tile));
	float sx = world_normal.x < 0.0 ? -1.0 : 1.0;
	float sy = world_normal.y < 0.0 ? -1.0 : 1.0;
	float sz = world_normal.z < 0.0 ? -1.0 : 1.0;
	vec3 nx = normalize(vec3(sx, 0.0, 0.0) * tx.z + vec3(0.0, 0.0, 1.0) * tx.x + vec3(0.0, 1.0, 0.0) * tx.y);
	vec3 ny = normalize(vec3(0.0, sy, 0.0) * ty.z + vec3(1.0, 0.0, 0.0) * ty.x + vec3(0.0, 0.0, 1.0) * ty.y);
	vec3 nz = normalize(vec3(0.0, 0.0, sz) * tz.z + vec3(1.0, 0.0, 0.0) * tz.x + vec3(0.0, 1.0, 0.0) * tz.y);
	vec3 mapped = normalize(nx * w.x + ny * w.y + nz * w.z);
	vec3 world_n = normalize(mix(world_normal, mapped, normal_strength));
	float snow = 0.0;
	if (snow_strength > 0.0) {
		float n1 = vnoise(world_pos.xz * 1.7 + world_pos.y * 0.61);
		float n2 = vnoise(vec2(world_pos.x + world_pos.z, world_pos.y) * vec2(1.3, 3.4)) * 0.65
				+ vnoise(vec2(world_pos.x - world_pos.z, world_pos.y) * vec2(4.1, 7.3)) * 0.35;
		// Absätze: Normal-Map mit einbeziehen, damit der Schnee in den Felsstufen liegen bleibt
		float ledge = smoothstep(0.08, 0.42, world_n.y + (n1 - 0.5) * 0.35);
		// Steile Flächen: Flecken und waagrechte Bänder (angewehter Schnee)
		float patch = smoothstep(0.5, 0.62, n2 * 0.75 + n1 * 0.25) * snow_patches;
		float along = clamp((snow_start_z - world_pos.z) / max(snow_start_z - snow_full_z, 0.01), 0.0, 1.0);
		snow = clamp(max(ledge, patch) * snow_strength * along, 0.0, 1.0);
		world_n = normalize(mix(world_n, world_normal, snow * 0.7));
	}
	NORMAL = (VIEW_MATRIX * vec4(world_n, 0.0)).xyz;

	float rough = mix(
			texture(rock_rough, world_pos.xz / tile).r,
			texture(ground_rough, world_pos.xz / tile).r,
			up);
	rough = mix(rough, texture(wood_rough, world_pos.xz / wood_tile).r, timber);
	rough = mix(rough, 0.055, wet);
	vec3 snow_alb = snow_color * (0.86 + 0.14 * macro);
	ALBEDO = mix(alb * tint, snow_alb, snow);
	rough = mix(rough, 0.82, snow);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = mix(mix(0.32, 0.72, wet), 0.45, snow);
	METALLIC = 0.0;
}
