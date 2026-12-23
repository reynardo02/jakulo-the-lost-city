shader_type spatial;
// Stein und Eisen der Höhlenfabrik: triplanar in Weltkoordinaten, dadurch laufen Mauerwerk und
// Platten nahtlos über alle Bauteile. Bewegte Teile (local_space) nehmen ihre eigenen Koordinaten,
// sonst würde das Muster über sie hinweggleiten.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tile_size = 8.0;
uniform float normal_strength = 1.0;
uniform float metallic = 0.0;
uniform float rough_scale = 1.0;
// Große helle und dunkle Flecken, damit sich die Kachel nicht sichtbar wiederholt.
uniform float macro_contrast = 0.35;
uniform bool local_space = false;

varying vec3 pos;
varying vec3 nrm;

void vertex() {
	pos = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Z aus R und G berechnen: Pauls Editor importiert Normal-Maps mit nur zwei Kanälen.
vec2 bump(vec2 uv) {
	return (texture(normal_tex, uv).rg * 2.0 - 1.0) * normal_strength;
}

void fragment() {
	vec3 n = normalize(nrm);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 ux = vec2(pos.z, -pos.y) / tile_size;
	vec2 uy = pos.xz / tile_size;
	vec2 uz = vec2(pos.x, -pos.y) / tile_size;
	vec3 col = vec3(0.0);
	float rough = 0.0;
	vec3 bend = vec3(0.0);
	if (w.x > 0.02) {
		col += texture(albedo_tex, ux).rgb * w.x;
		rough += texture(rough_tex, ux).r * w.x;
		vec2 b = bump(ux);
		bend += vec3(0.0, b.y, b.x) * w.x;
	}
	if (w.y > 0.02) {
		col += texture(albedo_tex, uy).rgb * w.y;
		rough += texture(rough_tex, uy).r * w.y;
		vec2 b = bump(uy);
		bend += vec3(b.x, 0.0, -b.y) * w.y;
	}
	if (w.z > 0.02) {
		col += texture(albedo_tex, uz).rgb * w.z;
		rough += texture(rough_tex, uz).r * w.z;
		vec2 b = bump(uz);
		bend += vec3(b.x, b.y, 0.0) * w.z;
	}
	float macro = vnoise(pos * 0.11) * 0.6 + vnoise(pos * 0.43 + 7.0) * 0.4;
	col *= 1.0 + (macro - 0.5) * 2.0 * macro_contrast;
	ALBEDO = col * tint;
	ROUGHNESS = clamp(rough * rough_scale, 0.15, 1.0);
	METALLIC = metallic;
	vec3 bent = normalize(n + bend);
	mat4 to_view = local_space ? VIEW_MATRIX * MODEL_MATRIX : VIEW_MATRIX;
	NORMAL = normalize((to_view * vec4(bent, 0.0)).xyz);
}
