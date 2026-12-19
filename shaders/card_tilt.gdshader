shader_type canvas_item;
// Reflet qui glisse sur la toile quand la souris la survole (inspiré du shader de carte de Balatro).
uniform vec2 mouse = vec2(0.5, 0.5);
uniform float shine : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float band = 1.0 - smoothstep(0.0, 0.18, abs((UV.x + UV.y) * 0.5 - (mouse.x * 0.8 + 0.1)));
	c.rgb += band * shine * 0.35;
	COLOR = c;
}
