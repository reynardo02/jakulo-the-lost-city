shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// In Metern messen, damit der Rand auch bei unterschiedlichen Sichtweiten gleich breit bleibt.
uniform float radius;
uniform vec2 edge_normal;
uniform float alert : hint_range(0.0, 1.0) = 0.0;
varying vec2 local_pos;
varying float reach_left;

void vertex() {
	local_pos = VERTEX.xz;
	// UV.x = Anteil bis zum Ende des Strahls, UV.y = Länge des Strahls (endet an Hindernissen)
	reach_left = (1.0 - UV.x) * UV.y;
}

void fragment() {
	float distance_to_guard = length(local_pos);
	float side = dot(vec2(abs(local_pos.x), local_pos.y), edge_normal);
	float edge = min(min(radius - distance_to_guard, reach_left), side);
	float aa = max(fwidth(edge), 0.008);
	float line = 1.0 - smoothstep(0.035, 0.075 + aa, edge);
	float glow = 1.0 - smoothstep(0.0, 0.42, edge);
	float fill = mix(0.009, 0.075, alert) * (1.0 - 0.55 * distance_to_guard / radius);
	ALBEDO = mix(vec3(1.0, 0.57, 0.11), vec3(1.0, 0.055, 0.014), alert);
	ALPHA = (fill + 0.03 * glow + (0.11 + 0.24 * alert) * line) * smoothstep(0.2, 0.9, distance_to_guard);
}
