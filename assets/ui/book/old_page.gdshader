shader_type canvas_item;
// Eine herausgetrennte Seite aus dem alten Buch (book_spread.png): Papier in Bildpunkten statt
// gestreckt, ausgefranster Rand, gebräunte Kanten, Falz links und Schatten. Passt so zu jeder
// Größe, vom kurzen Hinweis bis zum großen Fenster. Gezeichnet von scripts/book_page.gd.

uniform vec2 rect_size = vec2(400.0, 200.0);
uniform float bleed = 18.0;         // Platz rundum für Schatten und Fransen
uniform float seed = 0.0;           // andere Seite, anderer Riss
uniform float gutter = 0.0;         // Breite des Falzes links (0 = keiner)
// Leerer Teil der rechten Buchseite in der Textur (x, y, Breite, Höhe)
const vec4 PAPER = vec4(0.545, 0.075, 0.32, 0.74);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float box(vec2 p, vec2 half_size) {
	vec2 q = abs(p) - half_size;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 px = UV * rect_size;
	vec2 center = rect_size * 0.5;
	vec2 half_size = center - vec2(bleed);
	vec2 at = px + vec2(seed * 91.0, seed * 37.0);

	float torn = (noise(at * 0.045) - 0.5) * 7.0 + (noise(at * 0.21) - 0.5) * 3.0 + (noise(at * 0.8) - 0.5) * 1.2;
	float edge = box(px - center, half_size - 2.0) + torn;
	float soft = max(fwidth(px.x), 0.35);
	float sheet = 1.0 - smoothstep(-soft, soft, edge);

	vec2 page = 1.0 - abs(mod((px + vec2(seed * 210.0, seed * 130.0)) / (PAPER.zw / TEXTURE_PIXEL_SIZE), 2.0) - 1.0);
	vec3 paper = textureLod(TEXTURE, PAPER.xy + page * PAPER.zw, 0.0).rgb;
	paper *= 0.93 + 0.12 * noise(at * 0.012);

	// Kanten gebräunt, ganz außen fast verkohlt, wie bei den Seiten im Buch
	float inside = -edge;
	paper = mix(paper * vec3(0.72, 0.56, 0.38), paper, smoothstep(0.0, 24.0 + 14.0 * noise(at * 0.03), inside));
	paper = mix(paper * vec3(0.55, 0.42, 0.3), paper, smoothstep(0.0, 2.6, inside));
	if (gutter > 0.0) {
		float fold = (px.x - bleed) / gutter;
		paper *= mix(0.6, 1.0, smoothstep(0.0, 1.0, fold));
	}

	float shade = 0.55 * (1.0 - smoothstep(-10.0, 12.0, box(px - center - vec2(2.0, 5.0), half_size - 4.0)));
	COLOR = tint * vec4(mix(vec3(0.03, 0.02, 0.01), paper, sheet), max(sheet, shade));
}
