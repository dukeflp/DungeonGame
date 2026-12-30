shader_type canvas_item;
// Roter Rand am Bildschirm: kurz bei einem Treffer, pulsierend bei wenig Leben.
// Die Stufen und das Raster halten ihn im Pixel-Stil.

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.85, 0.08, 0.12, 1.0);

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float edge = pow(clamp(length(p * vec2(1.0, 0.92)) / 1.2, 0.0, 1.0), 4.5);
	float a = edge * strength;
	vec2 cell = floor(FRAGCOORD.xy);
	a += (mod(cell.x + cell.y, 2.0) - 0.5) * 0.06 * step(0.02, a);
	COLOR = vec4(tint.rgb, clamp(floor(a * 8.0) / 8.0, 0.0, 0.75));
}
