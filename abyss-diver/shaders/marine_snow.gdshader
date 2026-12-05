// res://shaders/marine_snow.gdshader
// Three parallax layers of drifting particles that rise past the diver as it sinks.
// Unshaded and additive: it glimmers even outside the lamp.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 tint : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float density = 0.45;
uniform float rise_speed = 18.0;

varying vec2 world;
varying vec2 origin;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	origin = MODEL_MATRIX[3].xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float layer(vec2 p, float cell, float size, float speed, float seed) {
	p.y += TIME * speed;
	p.x += sin(TIME * 0.4 + seed + p.y * 0.01) * 5.0;
	vec2 id = floor(p / cell);
	if (hash(id + seed) > density) return 0.0;
	vec2 pos = vec2(hash(id + seed + 7.3), hash(id + seed + 3.1)) * (cell - size);
	vec2 f = floor(p - id * cell - pos);
	return (f.x >= 0.0 && f.y >= 0.0 && f.x < size && f.y < size) ? 1.0 : 0.0;
}

void fragment() {
	vec2 local = world - origin;
	float a = 0.0;
	a += layer(local + origin * 0.35, 46.0, 2.0, rise_speed * 0.4, 1.0) * 0.25;
	a += layer(local + origin * 0.65, 70.0, 2.0, rise_speed * 0.7, 9.0) * 0.4;
	a += layer(local + origin * 1.0, 110.0, 3.0, rise_speed, 17.0) * 0.6;
	COLOR = vec4(tint.rgb * a, 1.0);
}
