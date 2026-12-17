class_name LevelData
extends Resource
## Data definition for a single campaign level.
## Stored as .tres files so adding Level 11+ requires zero manager code changes.

@export var level_id: StringName = &"level_01"
@export var level_number: int = 1
@export var chapter_number: int = 1
@export var display_name: String = "Sunlit Glade"
@export var biome_id: StringName = &"canopy"
@export_file("*.tscn") var scene_path: String = ""
@export var allow_double_jump: bool = false
@export var target_shards: int = 10
@export var difficulty_tier: int = 1
@export var subtitle: String = ""
