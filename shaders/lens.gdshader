shader_type canvas_item;
// Exposition : la toile vue normalement, et un disque qui suit le pointeur où l'outil
// révèle ce qu'il voit. Un défaut n'apparaît QUE dans le disque de son outil.
//  mode 1 : loupe (grossit x1,8, trait doublé, craquelures régulières)
//  mode 2 : lampe UV (vernis ancien vert pâle ; retouche = tache noire ; toile neuve = blanc bleuté)
//  mode 3 : radiographie (négatif ; autre tableau dessous ; pigment moderne en blanc dur)
// def[i] = (x, y, genre, trouvé) ; genre : 1 signature, 2 craquelures, 3 toile_neuve,
// 4 retouche, 5 dessin_dessous, 6 pigment.

uniform int mode = 2;
uniform vec2 lens = vec2(0.5, 0.5);
uniform float radius = 0.12;       // en fraction de la largeur
uniform float aspect = 0.8;        // largeur / hauteur de la toile
uniform bool lens_on = true;
uniform float dim = 0.18;          // la salle est sombre hors du disque
uniform int count = 0;
uniform vec4 def[4];

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	float a = hash(i), b = hash(i + vec2(1, 0)), c = hash(i + vec2(0, 1)), d = hash(i + vec2(1, 1));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
// Distance corrigée de l'aspect (en fractions de la largeur).
float dist(vec2 a, vec2 b) { vec2 d = a - b; d.y /= aspect; return length(d); }

int tool_of(float kind) {
	if (kind < 2.5) return 1;
	if (kind < 4.5) return 2;
	return 3;
}

vec3 tool_view(vec3 c, int m) {
	if (m == 2) {
		float l = lum(c);
		return mix(vec3(0.13, 0.05, 0.26), vec3(0.58, 0.66, 0.47), l);
	} else if (m == 3) {
		float l = 1.0 - lum(c);
		l = clamp((l - 0.5) * 1.7 + 0.5, 0.0, 1.0);
		return vec3(l * 0.9, l * 0.95, l);
	}
	return c * 1.08;
}

vec3 draw_defect(vec3 c, vec2 uv, vec4 d, float t) {
	float k = d.z;
	float r = dist(uv, d.xy);
	if (k < 1.5) {
		// Signature repeinte : un paraphe sombre doublé, décalé.
		vec2 p = (uv - d.xy) * vec2(1.0, 1.0 / aspect) * 28.0;
		float s1 = abs(p.y - 0.8 * sin(p.x * 2.2)) ;
		float s2 = abs(p.y - 0.35 - 0.8 * sin(p.x * 2.2 + 0.4));
		float m = step(abs(p.x), 2.6);
		float line = m * (1.0 - smoothstep(0.08, 0.22, min(s1, s2)));
		c = mix(c, vec3(0.08, 0.04, 0.03), line);
	} else if (k < 2.5) {
		// Craquelures trop régulières : un quadrillage parfait.
		vec2 g = fract((uv - d.xy) * vec2(1.0, 1.0 / aspect) * 70.0);
		float grid = max(step(0.88, g.x), step(0.88, g.y)) * (1.0 - smoothstep(0.05, 0.075, r));
		c = mix(c, vec3(0.05, 0.03, 0.02), grid * 0.85);
	} else if (k < 3.5) {
		// Toile neuve : une plage blanc bleuté, trop vive.
		float blob = 1.0 - smoothstep(0.045, 0.07, r + 0.012 * noise(uv * 60.0));
		c = mix(c, vec3(0.86, 0.9, 1.0), blob * 0.9);
	} else if (k < 4.5) {
		// Retouche : une tache noire au bord lumineux.
		float rr = r + 0.015 * (noise(uv * 40.0) - 0.5);
		float blob = 1.0 - smoothstep(0.045, 0.055, rr);
		float rim = (1.0 - smoothstep(0.0, 0.012, abs(rr - 0.055)));
		c = mix(c, vec3(0.02, 0.0, 0.05), blob);
		c = mix(c, vec3(0.7, 1.0, 0.88), rim * 0.8);
	} else if (k < 5.5) {
		// Dessin dessous : un visage fantôme (ovale + yeux).
		vec2 p = (uv - d.xy) * vec2(1.0, 1.0 / aspect);
		float face = abs(length(p * vec2(1.0, 0.75)) - 0.06);
		float eyes = min(length(p - vec2(-0.022, -0.012)), length(p - vec2(0.022, -0.012)));
		float g = (1.0 - smoothstep(0.0, 0.006, face)) + (1.0 - smoothstep(0.006, 0.01, eyes));
		c = mix(c, vec3(1.0), clamp(g, 0.0, 1.0) * 0.85);
	} else {
		// Pigment moderne : des points blancs durs.
		float speck = step(0.82, hash(floor(uv * 160.0))) * (1.0 - smoothstep(0.03, 0.06, r));
		c = mix(c, vec3(1.0), speck);
	}
	return c;
}

void fragment() {
	vec2 uv = UV;
	vec3 base = texture(TEXTURE, uv).rgb;
	float r = dist(uv, lens);
	vec3 c = base * (1.0 - dim);
	float inside = lens_on ? 1.0 - smoothstep(radius - 0.004, radius, r) : 0.0;
	if (inside > 0.0) {
		vec2 suv = uv;
		if (mode == 1) suv = lens + (uv - lens) / 1.8;
		vec3 v = tool_view(texture(TEXTURE, suv).rgb, mode);
		for (int i = 0; i < 4; i++) {
			if (i >= count) break;
			if (tool_of(def[i].z) == mode) v = draw_defect(v, suv, def[i], TIME);
		}
		c = mix(c, v, inside);
		float ring = 1.0 - smoothstep(0.0, 0.005, abs(r - radius));
		vec3 rc = mode == 2 ? vec3(0.78, 0.7, 1.0) : (mode == 3 ? vec3(0.85, 0.95, 1.0) : vec3(1.0, 0.9, 0.6));
		c = mix(c, rc, ring * 0.9);
	}
	// Défauts trouvés : restent visibles, cerclés de rouge.
	for (int i = 0; i < 4; i++) {
		if (i >= count) break;
		if (def[i].w > 0.5) {
			float dr = dist(uv, def[i].xy);
			float ring = 1.0 - smoothstep(0.0, 0.006, abs(dr - 0.075));
			c = mix(c, vec3(0.88, 0.25, 0.17), ring);
		}
	}
	COLOR = vec4(c, 1.0);
}
