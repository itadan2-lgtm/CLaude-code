// res://shaders/water.gdshader
// Background water: colour sinks from teal to ink-black with depth, slow murk,
// surface caustics and slanted light shafts that fade out by ~200 m.
// Quantised to 3 px so it sits with the pixel art. Lit by the diver's lamp.
shader_type canvas_item;

uniform float depth : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shallow : source_color = vec3(0.067, 0.325, 0.431); // #11536E sunlit
uniform vec3 mid : source_color = vec3(0.031, 0.125, 0.227);     // #08203A twilight
uniform vec3 deep : source_color = vec3(0.016, 0.039, 0.086);    // #040A16 midnight
uniform float pixel = 3.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 w = floor(world / pixel) * pixel;
	vec3 col = depth < 0.5 ? mix(shallow, mid, depth * 2.0) : mix(mid, deep, depth * 2.0 - 1.0);
	float murk = noise(w * 0.004 + vec2(TIME * 0.02, 0.0)) * 0.6
		+ noise(w * 0.012 - vec2(0.0, TIME * 0.04)) * 0.4;
	col *= 0.8 + 0.4 * murk;
	float surface = smoothstep(0.32, 0.0, depth); // shafts and caustics gone by ~150 m
	// light shafts slanting down from the right
	float shaft = noise(vec2(w.x * 0.006 + w.y * 0.0025, TIME * 0.05));
	shaft = smoothstep(0.62, 0.95, shaft);
	col += vec3(0.18, 0.35, 0.4) * shaft * 0.5 * surface;
	// caustic web
	float c = noise(w * 0.05 + vec2(TIME * 0.35, TIME * 0.2));
	c = pow(1.0 - abs(c * 2.0 - 1.0), 14.0);
	col += vec3(0.3, 0.55, 0.6) * c * 0.12 * surface;
	COLOR = vec4(col, 1.0);
}
