class_name ForestBackdrop
extends ParallaxBackground
## Reusable 4-layer parallax backdrop controller driven by BiomeVisualTheme.
## Works across Sunlit Glade, Mossy Aqueduct, and future Forest sub-locations (Levels 3-10).

@export var theme: BiomeVisualTheme


func _ready() -> void:
	layer = -10
	if theme != null:
		apply_theme(theme)


func apply_theme(t: BiomeVisualTheme) -> void:
	theme = t
	var sky_rect: ColorRect = get_node_or_null("SkyLayer/SkyRect") as ColorRect
	if sky_rect != null and sky_rect.material is ShaderMaterial:
		var mat := sky_rect.material as ShaderMaterial
		mat.set_shader_parameter("top_color", t.sky_top_color)
		mat.set_shader_parameter("mid_color", t.sky_mid_color)
		mat.set_shader_parameter("horizon_color", t.sky_horizon_color)
		mat.set_shader_parameter("glow_color", t.sun_glow_color)

	_tint_group("far_silhouette", t.far_silhouette_color)
	_tint_group("mid_silhouette", t.mid_silhouette_color)
	_tint_group("near_silhouette", t.near_silhouette_color)


func _tint_group(group_name: String, col: Color) -> void:
	for node: Node in get_children():
		if node is ParallaxLayer:
			for child: Node in node.get_children():
				if child.is_in_group(group_name) and child is CanvasItem:
					(child as CanvasItem).modulate = col
