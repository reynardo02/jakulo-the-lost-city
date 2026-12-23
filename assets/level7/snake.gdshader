shader_type spatial;
// Tempelschlange: Kopf senken und heben (raise), Biss (strike, Meter im Modellraum), leichtes Pendeln.
// Unter NECK liegt der eingerollte Körper und bleibt liegen, darüber sind nur Hals und Kopf.
render_mode cull_disabled;

const float NECK = 0.26;
const float HEAD = 0.62;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform float raise = 0.0;
uniform float sway = 0.0;
uniform vec3 strike = vec3(0.0);
uniform bool only_neck = false;

varying float height;

void vertex() {
	height = VERTEX.y;
	float k = smoothstep(NECK, HEAD, VERTEX.y);
	VERTEX.y -= 0.34 * (1.0 - raise) * k;
	VERTEX.x += sway * k;
	VERTEX += strike * k;
}

void fragment() {
	if (only_neck && height < NECK) {
		discard;
	}
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
