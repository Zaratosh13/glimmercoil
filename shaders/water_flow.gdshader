shader_type canvas_item;

uniform vec4 deep_color : source_color = vec4(0.14, 0.45, 0.54, 0.84);
uniform vec4 stream_color : source_color = vec4(0.38, 0.78, 0.84, 0.90);
uniform vec4 foam_color : source_color = vec4(0.88, 0.98, 1.0, 0.95);
uniform float flow_speed : hint_range(-4.0, 4.0) = 1.35;
uniform float vertical_flow : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 flow_uv = vertical_flow > 0.5
		? vec2(UV.x, UV.y - TIME * flow_speed)
		: vec2(UV.x - TIME * flow_speed, UV.y);

	float ribbon1 = 0.5 + 0.5 * sin(flow_uv.x * 22.0 + sin(flow_uv.y * 12.0) * 1.4);
	float ribbon2 = 0.5 + 0.5 * sin(flow_uv.x * 11.0 - flow_uv.y * 18.0);
	float streaks = smoothstep(0.62, 0.95, ribbon1 * 0.65 + ribbon2 * 0.35);

	vec4 col = mix(deep_color, stream_color, streaks * 0.85 + 0.15);
	float edge_foam = vertical_flow > 0.5
		? smoothstep(0.82, 1.0, UV.y) + smoothstep(0.12, 0.0, UV.y) * 0.7
		: smoothstep(0.28, 0.0, UV.y);
	float sparkle = smoothstep(0.82, 0.98, ribbon2) * 0.45;
	col = mix(col, foam_color, clamp(edge_foam + sparkle, 0.0, 1.0) * 0.65);
	COLOR = col;
}
