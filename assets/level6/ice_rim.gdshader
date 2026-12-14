shader_type spatial;
// Eiswicht: kalter Randschein über dem Modell (material_overlay). `strength` steigt beim Ausholen,
// damit man den Angriff auch vor hellem Schnee kommen sieht.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 rim_color : source_color = vec4(0.35, 0.75, 1.0, 1.0);
uniform float strength = 0.35;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = rim_color.rgb * rim * strength;
}
