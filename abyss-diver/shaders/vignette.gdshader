// res://shaders/vignette.gdshader
// Pressure-dark edges; strength rises with depth.
shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.5;
uniform vec3 tint : source_color = vec3(0.0, 0.01, 0.03);

void fragment() {
	vec2 uv = UV - 0.5;
	uv.y *= 1.35;
	float v = smoothstep(0.32, 0.85, length(uv));
	COLOR = vec4(tint, v * strength);
}
