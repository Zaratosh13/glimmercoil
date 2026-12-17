class_name CampaignConfig
extends Resource
## Root campaign manifest containing ordered worlds and levels.
## Expandable indefinitely (1-10 at launch, +5 level packs per update).

@export var worlds: Array[WorldData] = []


func get_all_levels() -> Array[LevelData]:
	var result: Array[LevelData] = []
	for world: WorldData in worlds:
		if world == null:
			continue
		for lvl: LevelData in world.levels:
			if lvl != null:
				result.append(lvl)
	return result


func get_level_by_id(level_id: StringName) -> LevelData:
	for lvl: LevelData in get_all_levels():
		if lvl.level_id == level_id:
			return lvl
	return null


func get_level_index(level_id: StringName) -> int:
	var all_levels: Array[LevelData] = get_all_levels()
	for i: int in range(all_levels.size()):
		if all_levels[i].level_id == level_id:
			return i
	return -1


func get_next_level(level_id: StringName) -> LevelData:
	var all_levels: Array[LevelData] = get_all_levels()
	var idx: int = get_level_index(level_id)
	if idx >= 0 and idx + 1 < all_levels.size():
		return all_levels[idx + 1]
	return null
