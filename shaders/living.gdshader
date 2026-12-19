shader_type canvas_item;
// Un tableau qui vit : chaque zone (tête, palette, épaules, flamme) se déforme doucement
// autour de son centre. On déforme l'image au lieu de déplacer des morceaux, donc aucun
// trou n'apparaît derrière. Les mouvements sont calculés par living_decor.gd.
const int N = 32;
uniform int count = 0;
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform vec4 zone[N];    // centre x, centre y, rayon x, rayon y (pixels)
uniform vec4 move[N];    // décalage x, décalage y (pixels), rotation (radians), lumière (+/-)
uniform vec2 pivot[N];   // centre de rotation (pixels)

void fragment() {
	vec2 p = UV * screen;
	vec2 q = p;
	float light = 0.0;
	for (int i = 0; i < N; i++) {
		if (i >= count) break;
		vec2 d = (p - zone[i].xy) / zone[i].zw;
		float w = 1.0 - smoothstep(0.55, 1.0, length(d));
		if (w <= 0.0) continue;
		vec4 m = move[i];
		float a = -m.z * w;
		vec2 r = q - pivot[i];
		q = pivot[i] + vec2(r.x * cos(a) - r.y * sin(a), r.x * sin(a) + r.y * cos(a));
		q -= m.xy * w;
		light += m.w * w;
	}
	vec4 c = texture(TEXTURE, q / screen);
	c.rgb *= 1.0 + light;
	COLOR = c;
}
