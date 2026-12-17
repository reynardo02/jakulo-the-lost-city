shader_type spatial;
render_mode cull_disabled;
// Grashalme für scripts/grass_field.gd. Farbe kommt aus derselben Welt-Textur wie der Boden,
// dadurch gehen Halme und Boden ineinander über. Leichter Wind über die Welt-Position.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile_size = 3.0;              // wie grass_ground.gdshader
uniform vec3 tip_tint : source_color = vec3(1.25, 1.3, 0.95);
uniform vec3 root_tint : source_color = vec3(0.45, 0.55, 0.4);
uniform float wind_strength = 0.12;
uniform float wind_speed = 1.4;
uniform vec2 wind_dir = vec2(1.0, 0.35);
// Fleckige Farbvielfalt (grass_field.gd: color_variation) und Blüten an der Halmspitze.
uniform float color_variation = 0.0;
uniform vec3 flower_colors[4];
uniform vec3 dry_tint : source_color = vec3(1.18, 1.08, 0.62);
uniform vec3 lush_tint : source_color = vec3(0.72, 0.9, 0.66);
// 0 = Halm-Normale (Halme von hinten wirken fast schwarz), 1 = Normale nach oben wie der Boden.
uniform float up_normal_blend = 0.0;

varying vec3 world_root;
varying vec4 blade_data;

void vertex() {
	// UV.y: 0 = Spitze, 1 = Wurzel
	float bend = pow(1.0 - UV.y, 2.0);
	world_root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	blade_data = vec4(INSTANCE_CUSTOM.rg, COLOR.a, 0.0);
	float phase = dot(world_root.xz, vec2(0.21, 0.17)) + TIME * wind_speed;
	float gust = sin(phase) * 0.7 + sin(phase * 2.3 + 1.7) * 0.3;
	vec3 offset_world = vec3(wind_dir.x, 0.0, wind_dir.y) * gust * wind_strength * bend;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(offset_world, 0.0)).xyz;
}

void fragment() {
	vec3 ground = texture(albedo_tex, world_root.xz / tile_size).rgb;
	vec3 col = ground * mix(tip_tint, root_tint, UV.y);
	if (color_variation > 0.0) {
		// große Flecken (Weltposition) + etwas Streuung pro Halm
		float patch = sin(world_root.x * 0.23 + sin(world_root.z * 0.17) * 2.0) * 0.5
				+ sin(world_root.z * 0.31 + world_root.x * 0.07) * 0.5;
		float v = clamp(patch * 0.9 + (blade_data.r - 0.5) * 0.6, -1.0, 1.0);
		vec3 tint = v > 0.0 ? mix(vec3(1.0), dry_tint, v) : mix(vec3(1.0), lush_tint, -v);
		col *= mix(vec3(1.0), tint, color_variation);
	}
	if (blade_data.b > 0.5) {
		// Blüte (grass_field.gd, Wildblumen): Mitte etwas dunkler
		int idx = clamp(int(blade_data.g + 0.5), 0, 3);
		col = flower_colors[idx] * (0.85 + 0.15 * blade_data.r);
		EMISSION = col * 0.18;   // leuchten auch im Schatten der Hecken ein wenig
	}
	ALBEDO = col;
	if (up_normal_blend > 0.0) {
		vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, up_view, up_normal_blend));
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.25, 0.35, 0.1);
}
