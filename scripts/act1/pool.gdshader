shader_type spatial;
varying vec2 world;
uniform float rear_fraction = 0.0;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 p = UV - 0.5;
	p.y = (UV.y - rear_fraction) / (1.0 - rear_fraction) - 0.5;
	float r = length(p*vec2(1.,0.87));
	float ripple = sin(r*120.-TIME*5.+sin(world.y*9.+TIME)*0.72);
	float shore = rear_fraction > 0.0 && p.y < 0.0 ? abs(p.x) : r;
	float edge = shore + .011*sin(world.x*8.) + .009*cos(world.y*7.);
	if(edge > .44) discard;
	vec3 deep = vec3(.009,.11,.125);
	vec3 shallow = vec3(.067,.32,.26);
	float foam = smoothstep(.73,1.,ripple)*exp(-9.*r);
	ALBEDO = mix(deep,shallow,smoothstep(.15,.43,edge)) + vec3(.49,.8,.82)*foam;
	NORMAL_MAP = vec3(.5+.035*sin(world.x*11.+TIME), .5+.032*ripple*exp(-2.*r)+.016*sin(world.y*7.+sin(world.x*6.)-TIME), 1.);
	ROUGHNESS = .26;
}
