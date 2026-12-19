shader_type canvas_item;
// Assombrit la salle autour d'un point (la scène vit dans la lumière, pas dans des cadres).
uniform vec2 center = vec2(0.5, 0.45);
uniform vec2 extent = vec2(0.55, 0.7);
uniform float strength : hint_range(0.0, 1.0) = 0.9;
uniform vec3 tint = vec3(0.047, 0.012, 0.024);
void fragment() {
	vec2 d = (UV - center) / extent;
	float k = smoothstep(0.25, 1.1, length(d));
	COLOR = vec4(tint, clamp(0.35 + k * 0.65, 0.0, 1.0) * strength);
}
