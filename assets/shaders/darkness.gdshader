shader_type canvas_item;
// Dunkle Höhle mit Lichtkreisen. Jedes Licht ist (x, y, Reichweite) in Weltpixeln.
// Die Helligkeit fällt in Stufen ab, mit einem Punktmuster dazwischen (Retro-Look).

uniform vec4 dark : source_color = vec4(0.03, 0.03, 0.09, 0.8);
uniform vec3 lights[32];
uniform int light_count = 0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	float shade = 1.0;  // überlappende Lichter hellen sich gegenseitig auf
	for (int i = 0; i < light_count; i++) {
		float d = distance(p, lights[i].xy) / lights[i].z;
		shade *= smoothstep(0.45, 1.0, d);
	}
	float light = 1.0 - shade;
	float steps = 6.0;
	float pattern = mod(floor(p.x) + floor(p.y), 2.0) * 0.5;
	light = clamp(floor(light * steps + pattern) / steps, 0.0, 1.0);
	COLOR = vec4(dark.rgb, dark.a * (1.0 - light));
}
