shader_type spatial;
// Wasser für Prolog, Strand und die Wasserblöcke in den Leveln.
// Große Wellen verschieben die Punkte des Meshes, feine Kräuselungen entstehen nur in der
// Beleuchtung (Normalen pro Pixel). Dadurch sieht das Wasser auch auf grob unterteilten
// Flächen glatt aus, und Sonne und Himmel spiegeln sich gebrochen auf der Oberfläche.
// `storm` (0 .. 1) macht das Wasser dunkler, rauer und legt Schaum auf die Kämme,
// `offset` verschiebt das Wellenmuster (so sieht es aus, als fahre das Schiff).
//
// Steigungen direkt aus Sinuswellen. Die Suche nach Spiegelungen bleibt auf den Nahbereich begrenzt.
//
// Realistisches Wasser: Der Shader liest Tiefe und Bild hinter der Wasserfläche. Dadurch
// - sieht man in flachem Wasser den Grund (gebrochen durch die Wellen), tiefes Wasser wird dunkel,
// - färbt das Wasser mit der Tiefe ein (erst `shallow_color`, dann `calm_color`),
// - bildet sich Schaum, wo das Wasser auf Ufer, Steine, Stämme oder Figuren trifft,
// - spiegelt flach angesehenes Wasser stärker (Fresnel), steil von oben sieht man hinein.
// `clarity` = Sichttiefe in Metern (klein = trüb, z. B. Sumpf). `depth_effects` = 0 schaltet alles
// davon ab und ergibt das alte, deckende Wasser.
render_mode cull_disabled, specular_schlick_ggx, depth_draw_always;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 calm_color : source_color = vec3(0.05, 0.25, 0.36);
uniform vec3 storm_color : source_color = vec3(0.03, 0.07, 0.09);
uniform vec3 foam_color : source_color = vec3(0.85, 0.9, 0.93);
uniform float wave_height = 0.3;
uniform float storm = 0.0;
uniform vec2 offset = vec2(0.0);
// Glätte der Oberfläche: klein = klare Spiegelungen und Sonnenglitzern
uniform float roughness : hint_range(0.0, 1.0) = 0.06;
// Für Wasser im Schatten (Level 1/2): Eigenleuchten gegen Schwarz
uniform float self_light : hint_range(0.0, 1.0) = 0.0;
// Feine Kräuselungen
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.5;
uniform float ripple_scale = 0.9;   // Wiederholungen pro Meter
uniform float ripple_speed = 0.6;
// Durchsicht und Tiefe
uniform float depth_effects : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shallow_color : source_color = vec3(0.32, 0.62, 0.58);
uniform float clarity = 1.6;            // Meter, bis das Wasser die Wasserfarbe annimmt
uniform float refraction : hint_range(0.0, 0.2) = 0.05;
uniform float shore_foam : hint_range(0.0, 1.0) = 0.7;
uniform vec4 mud_pool = vec4(0.0); // Mittelpunkt XZ und Radien in Metern, standardmäßig aus
uniform float shore_foam_width = 0.25;  // Meter Wassertiefe, bis zu der Uferschaum entsteht
// Zusätzliche gedachte Tiefe in Metern für Becken, deren sichtbarer Boden direkt unter der
// Wasserfläche liegt (Wasserblöcke in Level 1/2: Boden nur 12 cm tiefer). Färbt sie wie tiefes Wasser.
uniform float bed_depth = 0.0;
instance uniform vec4 bank_edges = vec4(0.0); // -X, +X, -Z, +Z

varying float v_height;
varying vec2 v_pos;

// Große Wellen: x = Höhe, yz = Steigung in x- und z-Richtung
vec3 waves(vec2 p, float t) {
	float a0 = p.x * 0.16 + t * 1.1 + sin(p.y * 0.05) * 2.0;
	vec2 k1 = vec2(-0.25, 0.21);
	vec2 k2 = vec2(0.41, 0.37);
	vec2 k3 = vec2(-0.7, 0.9);
	float a1 = dot(p, k1) + t * 1.6;
	float a2 = dot(p, k2) + t * 2.3;
	float a3 = dot(p, k3) + t * 3.1;
	float h = sin(a0) + sin(a1) * 0.55 + sin(a2) * 0.3 + sin(a3) * 0.15;
	vec2 g = vec2(0.16, cos(p.y * 0.05) * 0.1) * cos(a0)
		+ k1 * cos(a1) * 0.55 + k2 * cos(a2) * 0.3 + k3 * cos(a3) * 0.15;
	return vec3(h, g) * 0.5;
}

// Steigung der Kräuselungen: sechs kurze Wellen aus verschiedenen Richtungen
vec2 ripple_slope(vec2 p, float t) {
	vec2 s = vec2(0.0);
	vec2 k;
	k = vec2(1.3, 0.4);   s += k * cos(dot(p, k) + t * 1.9) * 0.30;
	k = vec2(-0.6, 1.1);  s += k * cos(dot(p, k) + t * 1.7) * 0.30;
	k = vec2(0.9, -1.5);  s += k * cos(dot(p, k) + t * 2.1) * 0.22;
	k = vec2(-2.1, -0.8); s += k * cos(dot(p, k) + t * 2.6) * 0.14;
	k = vec2(2.7, 1.6);   s += k * cos(dot(p, k) + t * 3.0) * 0.09;
	k = vec2(-1.3, 3.1);  s += k * cos(dot(p, k) + t * 3.2) * 0.08;
	return s;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Abstand zur Kamera des Geländes hinter der Wasserfläche an der Bildposition uv
vec3 scene_view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

// Kurze Strahlsuche im Tiefenbild. Bei Lücken und am Bildrand übernimmt der Himmel.
vec4 local_reflection(vec3 origin, vec3 ray, mat4 proj, mat4 inv_proj) {
	float weight = 1.0 - smoothstep(14.0, 32.0, -origin.z);
	if (weight > 0.0 && ray.z < -0.05) {
		float previous = 0.0;
		for (int i = 1; i <= 12; i++) {
			float travel = 0.12 * float(i * i);
			vec3 point = origin + ray * travel;
			vec4 clip = proj * vec4(point, 1.0);
			vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
			vec2 border = min(uv, 1.0 - uv);
			float edge = min(border.x, border.y);
			if (edge <= 0.0) { break; }
			float gap = scene_view_pos(uv, inv_proj).z - point.z;
			if (gap > 0.0) {
				float step_size = travel - previous;
				float hit = 1.0 - smoothstep(step_size * 0.7, step_size + 0.65, gap);
				// Zwei Halbierungen mindern horizontale Streifen an den Treffern.
				for (int j = 0; j < 2; j++) {
					float mid = (previous + travel) * 0.5;
					vec3 sample_pos = origin + ray * mid;
					vec4 projected = proj * vec4(sample_pos, 1.0);
					vec2 mid_uv = projected.xy / projected.w * 0.5 + 0.5;
					if (scene_view_pos(mid_uv, inv_proj).z > sample_pos.z) {
						travel = mid;
						uv = mid_uv;
					} else {
						previous = mid;
					}
				}
				return vec4(textureLod(screen_tex, uv, 1.5).rgb,
					0.72 * hit * weight * smoothstep(0.0, 0.08, edge));
			}
			previous = travel;
		}
	}
	return vec4(0.0);
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world.xz + offset;
	float h = waves(p, TIME).x;
	VERTEX.y += h * wave_height;
	v_height = h;
	v_pos = p;
}

void fragment() {
	vec2 p = v_pos;
	float t = TIME;

	vec2 slope = waves(p, t).yz * wave_height;
	// Wind verzerrt die Wellenzüge. Feine Wellen in der Ferne ausblenden gegen Flimmern.
	vec2 drift = vec2(t * 0.13, -t * 0.08);
	float wind = value_noise(p * 0.56 + drift);
	// Aufgewirbelter Schlamm wird bei Hochwasser verdünnt.
	float mud = 0.0;
	if (mud_pool.z > 0.0 && mud_pool.w > 0.0) {
		float d = length((p - mud_pool.xy) / mud_pool.zw);
		mud = (1.0 - smoothstep(0.62, 1.12, d + (wind - 0.5) * 0.24))
			* (1.0 - smoothstep(0.0, 1.5, NODE_POSITION_WORLD.y));
	}
	vec2 q = p * ripple_scale + vec2(wind, -wind) * 1.6;
	float detail = 1.0 - smoothstep(0.06, 0.35, length(fwidth(q)));
	vec2 ripples = ripple_slope(q, t * ripple_speed);
	ripples += ripple_slope(q.yx * 4.7, t * ripple_speed * 2.2).yx * (0.56 * detail);
	slope += ripples * ripple_strength * (1.0 + storm * 3.0) * mix(0.12, 0.22, wind);
	vec3 world_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	// Farbe: Täler tief und dunkel, Kämme heller (Licht scheint durch das dünnere Wasser)
	vec3 deep = mix(calm_color, storm_color, storm);
	float crest = clamp(v_height * 0.5 + 0.5, 0.0, 1.0);
	vec3 water = mix(deep * 0.7, deep * 1.5 + vec3(0.0, 0.04, 0.04), crest * crest);

	// Schaum auf den Kämmen; im Sturm brechen schon niedrigere Kämme
	float foam_line = mix(0.5, 0.15, storm);
	float foam = 0.0;
	if (v_height > foam_line - 0.45) {
		float n = value_noise(p * 1.7 + t * vec2(0.5, 0.3));
		foam = smoothstep(foam_line, foam_line + 0.4, v_height + (n - 0.5) * mix(0.4, 0.9, storm));
		foam *= 0.08 * smoothstep(0.08, 0.25, wave_height) + storm * 0.85;
	}

	if (depth_effects <= 0.0) {
		ALBEDO = mix(water, foam_color, foam);
		EMISSION = ALBEDO * self_light;
		ROUGHNESS = mix(roughness + storm * 0.1, 0.7, foam);
		SPECULAR = 0.5;
	} else {
		// Wie viel Wasser liegt hinter diesem Pixel? (entlang des Blickstrahls und senkrecht)
		vec3 bottom = scene_view_pos(SCREEN_UV, INV_PROJECTION_MATRIX);
		float thick = max(VERTEX.z - bottom.z, 0.0);
		vec3 bottom_world = (INV_VIEW_MATRIX * vec4(bottom, 1.0)).xyz;
		vec3 surf_world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Tiefe ab der ruhenden Wasserfläche, damit Wellentäler keinen Schaum auf den Grund malen
		float depth_y = max(surf_world.y - v_height * wave_height - bottom_world.y, 0.0);

		// Brechung: Bild dahinter verschoben durch die Wellen; nie Dinge vor dem Wasser einmischen
		vec2 shift = NORMAL.xy * refraction * clamp(thick, 0.0, 1.0) * depth_effects;
		vec2 ruv = clamp(SCREEN_UV + shift, vec2(0.001), vec2(0.999));
		vec3 rbottom = scene_view_pos(ruv, INV_PROJECTION_MATRIX);
		if (rbottom.z > VERTEX.z || (INV_VIEW_MATRIX * vec4(rbottom, 1.0)).y > surf_world.y) {
			ruv = SCREEN_UV;
		} else {
			thick = max(VERTEX.z - rbottom.z, 0.0);
		}
		vec3 behind = textureLod(screen_tex, ruv, 0.0).rgb;

		// Einfärbung mit der Tiefe: flach klar und hell, tief in der Wasserfarbe
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		if (bed_depth > 0.0) {
			// Abstand zu echten Ufern in Metern, ohne Linien zwischen benachbarten Blöcken.
			vec2 local = surf_world.xz - NODE_POSITION_WORLD.xz;
			vec4 distances = vec4(2.0 + local.x, 2.0 - local.x, 2.0 + local.y, 2.0 - local.y);
			distances += (1.0 - bank_edges) * 4.0;
			float bank = min(min(distances.x, distances.y), min(distances.z, distances.w));
			float margin = bank - 0.32 * value_noise(p * 1.7) - 0.16 * wind;
			float shallows = smoothstep(0.0, 1.25, margin);
			// Unter manchen Blöcken ist kein Boden. Dort darf kein Himmel durchscheinen.
			float bed = mix(0.4, 1.0, shallows) * smoothstep(0.0, 0.1, depth_y);
			thick += bed_depth * bed / max(ndv, 0.25);
		}
		RADIANCE = local_reflection(VERTEX, reflect(-VIEW, NORMAL), PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		float murk = 1.0 - exp(-thick / max(clarity, 0.01));
		float tint = 1.0 - exp(-thick / max(clarity * 0.35, 0.01));
		vec3 through = behind * mix(vec3(1.0), shallow_color * 1.15, tint) * exp(-thick * 0.12);

		// Fresnel: flach angesehen spiegelt das Wasser, steil sieht man hinein
		float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
		float see = (1.0 - murk) * (1.0 - fres) * depth_effects * (1.0 - storm * 0.8);

		// Uferschaum dort, wo das Wasser flach wird oder auf etwas trifft
		float shore = 1.0 - smoothstep(0.0, shore_foam_width, depth_y);
		if (shore > 0.0 && shore_foam > 0.0) {
			float n = value_noise(p * 2.3 + vec2(t * 0.35, -t * 0.2));
			// schmale Linie direkt am Rand + einzelne Schaumstreifen, die zum Ufer laufen
			float edge = smoothstep(0.55, 0.95, shore + (n - 0.5) * 0.5);
			float band = 0.5 + 0.5 * sin(depth_y / max(shore_foam_width, 0.01) * 7.0 - t * 1.6 + n * 4.0);
			float streak = smoothstep(0.8, 0.97, band) * smoothstep(0.4, 0.7, n) * shore;
			float sf = max(edge * smoothstep(0.18, 0.72, n), streak * 0.45);
			foam = max(foam, sf * shore_foam);
		}
		see *= (1.0 - foam) * (1.0 - 0.85 * mud);
		water = mix(water, mix(vec3(0.07, 0.024, 0.006), vec3(0.22, 0.091, 0.025), wind), mud);

		ALBEDO = mix(water * (1.0 - see), foam_color, foam);
		EMISSION = through * see + ALBEDO * self_light;
		ROUGHNESS = mix(roughness + storm * 0.1, 0.7, foam);
		SPECULAR = 0.5;
	}
}
