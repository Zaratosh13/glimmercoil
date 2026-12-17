shader_type canvas_item;

uniform vec4 ray_color : source_color = vec4(1.0, 0.95, 0.72, 0.18);
uniform float shimmer_speed : hint_range(0.0, 3.0) = 0.55;
uniform float sway_amount : hint_range(0.0, 0.15) = 0.03;

void fragment() {
	float slant_x = clamp(UV.x - UV.y * 0.22 + sin(TIME * shimmer_speed + UV.x * 3.0) * sway_amount, 0.0, 1.0);
	float edge = sin(slant_x * 3.14159265);
	float fade_v = (1.0 - smoothstep(0.45, 1.0, UV.y)) * smoothstep(0.0, 0.15, UV.y);
	float pulse = 0.82 + 0.18 * sin(TIME * shimmer_speed * 1.3 + UV.x * 5.0);
	COLOR = vec4(ray_color.rgb, ray_color.a * max(edge, 0.0) * fade_v * pulse);
}
