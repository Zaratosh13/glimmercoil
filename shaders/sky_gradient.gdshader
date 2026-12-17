shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.56, 0.78, 0.74, 1.0);
uniform vec4 mid_color : source_color = vec4(0.76, 0.89, 0.76, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.96, 0.92, 0.76, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.96, 0.78, 0.45);
uniform vec2 glow_center = vec2(0.72, 0.24);
uniform float glow_radius : hint_range(0.08, 0.8) = 0.32;

void fragment() {
	float y = clamp(UV.y, 0.0, 1.0);
	vec4 base = y < 0.52
		? mix(top_color, mid_color, y / 0.52)
		: mix(mid_color, horizon_color, (y - 0.52) / 0.48);

	vec2 d = (UV - glow_center) * vec2(1.4, 1.0);
	float dist = length(d);
	float halo = smoothstep(glow_radius, 0.0, dist);
	base.rgb = mix(base.rgb, glow_color.rgb, halo * glow_color.a);
	COLOR = base;
}
