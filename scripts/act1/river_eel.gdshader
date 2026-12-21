shader_type spatial;
render_mode cull_disabled;

// Gleiche Mittellinie wie bei der Trefferprüfung, vom Maul zur Schwanzspitze.
uniform vec3 spine[21];
void vertex() {
	float t = clamp(-VERTEX.x / 3.5, 0.0, 1.0) * 20.0;
	int i = min(int(t), 19);
	vec3 forward = normalize(spine[i] - spine[i+1]);
	mat3 frame = mat3(forward, vec3(0,1,0), cross(forward, vec3(0,1,0)));
	VERTEX = mix(spine[i], spine[i+1], t-float(i)) + frame * vec3(0, VERTEX.yz);
	NORMAL = frame * NORMAL;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.32;
	SPECULAR = 0.64;
	RIM = 0.27;
}
