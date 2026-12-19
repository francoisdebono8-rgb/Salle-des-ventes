shader_type canvas_item;
// Post-traitement « film 1958 » : grain animé, vignette, teinte chaude légère.
// Appliqué sur un ColorRect plein écran au-dessus de tout (main.gd).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float grain : hint_range(0.0, 0.3) = 0.07;
uniform float vignette : hint_range(0.0, 1.5) = 0.75;
uniform vec3 tint = vec3(1.04, 1.0, 0.93);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	c *= tint;
	float n = hash(floor(SCREEN_UV * vec2(960.0, 540.0)) + floor(TIME * 24.0)) - 0.5;
	c += n * grain;
	vec2 d = SCREEN_UV - 0.5;
	float v = 1.0 - dot(d, d) * vignette * 1.6;
	c *= clamp(v, 0.0, 1.0);
	COLOR = vec4(c, 1.0);
}
