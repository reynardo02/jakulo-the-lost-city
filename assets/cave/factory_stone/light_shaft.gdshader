shader_type spatial;
// Lichtstrahl aus einem Loch im Gewölbe: Kegel, der zum Rand und nach unten weich ausläuft.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.7, 0.85, 1.0);
uniform float strength = 0.1;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float dust = 0.85 + 0.15 * sin(UV.x * 40.0 + TIME * 0.2) * sin(UV.x * 17.0 - TIME * 0.13);
	ALBEDO = color * strength * pow(facing, 2.0) * (1.0 - smoothstep(0.1, 1.0, UV.y)) * dust;
}
