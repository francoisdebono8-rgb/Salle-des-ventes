shader_type canvas_item;
// Vue d'inspection d'une toile. Un faux ne se voit JAMAIS en vue normale :
// seulement avec l'outil qui révèle son défaut.
//  mode 0 : normal · 1 : loupe (zoom sur la signature, en bas à droite)
//  mode 2 : lampe UV · 3 : radiographie

uniform int mode = 0;
uniform bool d_signature = false;
uniform bool d_craquelures = false;
uniform bool d_toile_neuve = false;
uniform bool d_retouche = false;
uniform bool d_dessin_dessous = false;
uniform bool d_pigment = false;
uniform vec2 spot = vec2(0.4, 0.45);   // où se trouve la retouche / le pigment (dépend du lot)
uniform sampler2D ghost : filter_linear; // tableau caché dessous (faux)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 uv = UV;
	if (mode == 1) {
		// Loupe : on regarde le coin de la signature, grossi 3 fois.
		uv = vec2(0.62, 0.70) + UV * 0.33;
	}
	vec4 base = texture(TEXTURE, uv);
	vec3 c = base.rgb;

	if (mode == 1) {
		if (d_signature) {
			// Signature hésitante : le trait est doublé, légèrement décalé.
			vec3 off = texture(TEXTURE, uv + vec2(0.006, 0.004)).rgb;
			float region = smoothstep(0.55, 0.62, UV.x) * smoothstep(0.62, 0.7, UV.y);
			c = mix(c, min(c, off), 0.8 * region + 0.25);
		}
		if (d_craquelures) {
			// Craquelures trop régulières : un quadrillage parfait.
			vec2 g = fract(UV * 14.0);
			float line = step(0.94, g.x) + step(0.94, g.y);
			c *= 1.0 - 0.45 * clamp(line, 0.0, 1.0);
		} else {
			// Craquelures naturelles : irrégulières.
			float n = hash(floor(UV * vec2(37.0, 29.0)));
			c *= 1.0 - 0.12 * step(0.93, n);
		}
	} else if (mode == 2) {
		// Lampe UV : le vernis ancien fluoresce vert-jaune pâle ; une retouche récente
		// reste noire ; une toile neuve renvoie un blanc bleuté très vif.
		float l = lum(c);
		vec3 uvc = mix(vec3(0.16, 0.05, 0.28), vec3(0.55, 0.62, 0.45), l);
		if (d_toile_neuve) uvc = mix(uvc, vec3(0.85, 0.88, 1.0), 0.55);
		if (d_retouche) {
			float d = distance(UV, spot);
			float blob = 1.0 - smoothstep(0.06, 0.11, d + 0.02 * sin(UV.x * 40.0));
			uvc = mix(uvc, vec3(0.02, 0.0, 0.05), blob);
		}
		c = uvc;
	} else if (mode == 3) {
		// Radiographie : négatif contrasté ; un faux peint sur une vieille toile
		// laisse voir un autre tableau dessous ; un pigment moderne apparaît en blanc dur.
		float l = 1.0 - lum(c);
		l = clamp((l - 0.5) * 1.6 + 0.5, 0.0, 1.0);
		if (d_dessin_dessous) {
			float g = 1.0 - lum(texture(ghost, UV).rgb);
			l = mix(l, g, 0.45);
		}
		if (d_pigment) {
			float d = distance(UV, spot.yx);
			float speck = step(0.8, hash(floor(UV * 90.0))) * (1.0 - smoothstep(0.05, 0.14, d));
			l = max(l, speck);
		}
		c = vec3(l * 0.92, l * 0.96, l);
	}
	COLOR = vec4(c, base.a);
}
