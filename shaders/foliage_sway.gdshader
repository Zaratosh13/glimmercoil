shader_type canvas_item;

uniform float sway_strength : hint_range(0.0, 16.0) = 4.0;
uniform float sway_speed : hint_range(0.2, 6.0) = 1.8;
uniform float phase_offset : hint_range(0.0, 6.28) = 0.0;
uniform float anchor_y : hint_range(-128.0, 128.0) = 0.0;
uniform float height_span : hint_range(8.0, 256.0) = 48.0;
uniform bool invert_anchor = false;

void vertex() {
	float raw_w = invert_anchor
		? clamp((VERTEX.y - anchor_y) / height_span, 0.0, 1.0)
		: clamp((anchor_y - VERTEX.y) / height_span, 0.0, 1.0);
	float weight = raw_w * raw_w;
	float wave = sin(TIME * sway_speed + phase_offset + VERTEX.x * 0.04) * sway_strength;
	VERTEX.x += wave * weight;
}
