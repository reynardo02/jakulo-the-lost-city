shader_type spatial;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 pos;
varying vec3 weights;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.22;
	weights = pow(abs(MODEL_NORMAL_MATRIX * NORMAL), vec3(4.0));
}

void fragment() {
	vec3 w = weights / max(dot(weights, vec3(1.0)), 0.0001);
	vec3 tex = texture(rock, pos.zy).rgb * w.x
		+ texture(rock, pos.xz).rgb * w.y
		+ texture(rock, pos.xy).rgb * w.z;
	float gray = dot(tex, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = vec3(0.77, 0.96, 1.22) * gray;
	ROUGHNESS = 0.94;
	// Feine Bruchkanten aus der Helligkeit des Felsens.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 slope = a * dFdx(gray) + b * dFdy(gray);
	NORMAL = normalize(NORMAL - 0.048 * sign(det) * slope / max(abs(det), 0.0000001));
}
