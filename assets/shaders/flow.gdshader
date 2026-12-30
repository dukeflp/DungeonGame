shader_type canvas_item;
// Lässt Wasser oder Lava leicht schimmern.

uniform float strength = 0.1;
uniform float speed = 1.6;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world / 2.0) * 2.0;
	float wave = sin(p.x * 0.11 + TIME * speed) + sin(p.y * 0.16 - TIME * speed * 0.8 + p.x * 0.05);
	COLOR.rgb *= 1.0 + strength * floor(wave * 2.0) / 2.0;
}
