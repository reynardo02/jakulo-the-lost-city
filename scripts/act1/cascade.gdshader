shader_type spatial;
render_mode cull_disabled, depth_draw_never;
instance uniform float opacity = 1.0;
uniform sampler2D spray : repeat_enable, filter_linear_mipmap;

void vertex() {
    float fall = UV.y;
    VERTEX.z += sqrt(fall) * 0.58 + 0.04 * sin(UV.x*35.0+TIME*2.0);
    VERTEX.x *= 0.92 + 0.16 * fall;
}

void fragment() {
    float flow = TIME*0.68;
    float sheet = texture(spray, vec2(UV.x*1.65, UV.y*0.35-flow*0.4)).r;
    float drops = texture(spray, vec2(UV.x*4.5, UV.y-flow)).r;
    float foam = smoothstep(0.66,1.08,UV.y + drops*0.19);
    float sides = smoothstep(0.0,0.12,min(UV.x,1.0-UV.x) - (sheet-0.42)*0.16);
    float white = smoothstep(0.36,0.77,sheet*0.6+drops*0.4);
    ALBEDO = mix(vec3(0.03,0.26,0.29),vec3(0.63,0.95,0.94),max(white,foam));
    EMISSION = ALBEDO*0.22;
    ROUGHNESS = 0.24;
    ALPHA = opacity * sides * (0.58 + 0.35*max(white,foam));
}
