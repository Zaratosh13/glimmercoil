class_name WorldData
extends Resource
## Ordered collection of LevelData resources representing a world / act.

@export var world_id: StringName = &"world_01"
@export var world_number: int = 1
@export var display_name: String = "Virelia"
@export var theme_color: Color = Color(0.20, 0.44, 0.34, 1.0)
@export var levels: Array[LevelData] = []
