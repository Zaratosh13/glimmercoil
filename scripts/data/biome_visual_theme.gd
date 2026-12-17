class_name BiomeVisualTheme
extends Resource
## Reusable visual theme configuration decoupled from progression data (WorldData / LevelData).
## Allows sub-locations within the Forest biome (Levels 1-10) and future biomes
## to define distinct palettes, sky gradients, ambient lighting, water, and particles.

@export var biome_id: StringName = &"forest"
@export var location_id: StringName = &"sunlit_glade"
@export var display_name: String = "Sunlit Glade"

@export_group("Sky & Atmosphere")
@export var sky_top_color: Color = Color(0.56, 0.78, 0.74, 1.0)
@export var sky_mid_color: Color = Color(0.76, 0.89, 0.76, 1.0)
@export var sky_horizon_color: Color = Color(0.96, 0.92, 0.76, 1.0)
@export var sun_glow_color: Color = Color(1.0, 0.96, 0.78, 0.55)
@export var ambient_tint: Color = Color(0.98, 0.98, 0.94, 1.0)

@export_group("Parallax Depth Tints")
@export var far_silhouette_color: Color = Color(0.45, 0.62, 0.54, 1.0)
@export var mid_silhouette_color: Color = Color(0.28, 0.46, 0.39, 1.0)
@export var near_silhouette_color: Color = Color(0.18, 0.33, 0.27, 1.0)
@export var fg_silhouette_color: Color = Color(0.08, 0.16, 0.12, 0.92)

@export_group("Water & Particles")
@export var water_deep_color: Color = Color(0.16, 0.48, 0.56, 0.85)
@export var water_surface_color: Color = Color(0.38, 0.78, 0.84, 0.90)
@export var water_foam_color: Color = Color(0.86, 0.97, 0.98, 0.95)
@export var particle_primary_color: Color = Color(0.96, 0.88, 0.48, 0.75)
@export var particle_secondary_color: Color = Color(0.46, 0.76, 0.38, 0.82)
