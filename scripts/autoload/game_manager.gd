extends Node
## Central game flow & session state manager.
## Drives Main Menu -> Continue / New Game / Load Levels / Settings -> Gameplay -> Clear / Game Over / Victory
## with scene transition guards and authoritative locked-level validation.

signal stats_changed
signal checkpoint_activated(checkpoint_id: StringName)
signal level_started(level_data: LevelData)
signal level_launch_rejected(level_id: StringName, reason: String)
signal level_completed(level_data: LevelData, summary: Dictionary)
signal game_over(level_data: LevelData)
signal story_event_requested(event_id: StringName, context: Dictionary)
signal cutscene_state_changed(active: bool)

const CAMPAIGN_PATH: String = "res://resources/campaign_config.tres"
const MAIN_MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"
const LEVEL_SELECT_SCENE: String = "res://scenes/ui/level_select.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/settings_menu.tscn"
const VICTORY_SCENE: String = "res://scenes/ui/victory_screen.tscn"

const MAX_HEARTS: int = 3
const STARTING_LIVES: int = 3

var campaign: CampaignConfig
var current_level: LevelData

var hearts: int = MAX_HEARTS
var lives: int = STARTING_LIVES
var shards_collected: int = 0
var moon_core_collected: bool = false
var active_checkpoint_id: StringName = &""
var active_checkpoint_pos: Vector2 = Vector2.ZERO
var level_elapsed_sec: float = 0.0
var is_level_running: bool = false

var _settings_return_to_pause: bool = false
var _is_transitioning: bool = false
var is_cutscene_active: bool = false


func _ready() -> void:
	campaign = load(CAMPAIGN_PATH) as CampaignConfig
	SaveManager.load_progress(campaign)
	SaveManager.apply_display_settings()


func _process(delta: float) -> void:
	if is_level_running and not get_tree().paused:
		level_elapsed_sec += delta


func is_transitioning() -> bool:
	return _is_transitioning


func start_new_game() -> bool:
	if _is_transitioning or campaign == null:
		return false
	SaveManager.reset_progress(campaign)
	var first_levels: Array[LevelData] = campaign.get_all_levels()
	if first_levels.is_empty():
		return false
	return start_level(first_levels[0].level_id)


func continue_game() -> bool:
	if _is_transitioning or campaign == null:
		return false
	if not SaveManager.has_save_progress():
		return false
	if SaveManager.is_campaign_completed(campaign):
		return go_to_victory()
	var target_id: StringName = SaveManager.get_continue_level_id(campaign)
	if target_id == &"":
		return false
	return start_level(target_id)


func start_level(level_id: StringName) -> bool:
	if _is_transitioning:
		return false
	if level_id == &"" or campaign == null:
		level_launch_rejected.emit(level_id, "Invalid level ID.")
		return false

	var lvl: LevelData = campaign.get_level_by_id(level_id)
	if lvl == null:
		push_warning("Rejected unknown level ID: %s" % String(level_id))
		level_launch_rejected.emit(level_id, "Unknown level.")
		return false

	if not SaveManager.is_level_unlocked(lvl.level_id):
		var lock_msg: String = "Level %d (%s) is locked." % [lvl.level_number, lvl.display_name]
		push_warning("Rejected locked level launch: %s" % String(level_id))
		level_launch_rejected.emit(level_id, lock_msg)
		return false

	if lvl.scene_path.is_empty() or not ResourceLoader.exists(lvl.scene_path):
		var missing_msg: String = "Level %d (%s) has no playable scene yet." % [lvl.level_number, lvl.display_name]
		push_warning(missing_msg)
		level_launch_rejected.emit(level_id, missing_msg)
		return false

	if not _change_scene(lvl.scene_path):
		return false

	get_tree().paused = false
	current_level = lvl
	hearts = MAX_HEARTS
	lives = STARTING_LIVES
	shards_collected = 0
	moon_core_collected = false
	active_checkpoint_id = &""
	active_checkpoint_pos = Vector2.ZERO
	level_elapsed_sec = 0.0
	is_level_running = true

	SaveManager.last_played_level_id = lvl.level_id
	SaveManager.save_progress()
	stats_changed.emit()
	level_started.emit(lvl)
	if lvl.intro_event_id != &"":
		trigger_story_event(lvl.intro_event_id, {"level_id": lvl.level_id, "phase": "intro"})
	return true


func restart_current_level() -> bool:
	if current_level == null:
		return false
	return start_level(current_level.level_id)


func set_default_spawn(pos: Vector2) -> void:
	if active_checkpoint_id == &"":
		active_checkpoint_pos = pos


func activate_checkpoint(cp_id: StringName, spawn_pos: Vector2) -> void:
	if active_checkpoint_id == cp_id:
		return
	active_checkpoint_id = cp_id
	active_checkpoint_pos = spawn_pos
	heal_player(1)
	checkpoint_activated.emit(cp_id)


func add_shard(amount: int = 1) -> void:
	shards_collected += amount
	stats_changed.emit()


func collect_moon_core() -> void:
	moon_core_collected = true
	stats_changed.emit()


func heal_player(amount: int = 1) -> void:
	hearts = mini(hearts + amount, MAX_HEARTS)
	stats_changed.emit()


func apply_damage(amount: int = 1, lethal_pit: bool = false) -> StringName:
	if not is_level_running:
		return &"ignored"
	if lethal_pit:
		hearts = 0
	else:
		hearts = maxi(hearts - amount, 0)

	if hearts > 0:
		stats_changed.emit()
		return &"damaged"

	lives = maxi(lives - 1, 0)
	SaveManager.total_deaths += 1
	SaveManager.save_progress()
	if lives > 0:
		hearts = MAX_HEARTS
		stats_changed.emit()
		return &"respawn"

	is_level_running = false
	stats_changed.emit()
	game_over.emit(current_level)
	return &"game_over"


func complete_current_level() -> void:
	if current_level == null or not is_level_running:
		return
	is_level_running = false
	var next_lvl: LevelData = campaign.get_next_level(current_level.level_id)
	var next_id: StringName = next_lvl.level_id if next_lvl != null else &""
	SaveManager.record_level_complete(
		current_level.level_id,
		shards_collected,
		moon_core_collected,
		level_elapsed_sec,
		next_id
	)
	var summary: Dictionary = {
		"shards": shards_collected,
		"target_shards": current_level.target_shards,
		"moon_core": moon_core_collected,
		"time_sec": level_elapsed_sec,
		"has_next": next_lvl != null and not next_lvl.scene_path.is_empty(),
		"is_final": next_lvl == null,
	}
	level_completed.emit(current_level, summary)
	if current_level.completion_event_id != &"":
		trigger_story_event(current_level.completion_event_id, {"level_id": current_level.level_id, "phase": "complete"})


func trigger_story_event(event_id: StringName, context: Dictionary = {}) -> void:
	if event_id == &"":
		return
	story_event_requested.emit(event_id, context)


func set_cutscene_active(active: bool) -> void:
	if is_cutscene_active == active:
		return
	is_cutscene_active = active
	cutscene_state_changed.emit(active)


func go_to_next_level() -> bool:
	if _is_transitioning:
		return false
	if current_level == null:
		return go_to_main_menu()
	var next_lvl: LevelData = campaign.get_next_level(current_level.level_id)
	if next_lvl != null and not next_lvl.scene_path.is_empty():
		return start_level(next_lvl.level_id)
	return go_to_victory()


func go_to_main_menu() -> bool:
	if _is_transitioning:
		return false
	if not _change_scene(MAIN_MENU_SCENE):
		return false
	get_tree().paused = false
	is_level_running = false
	return true


func go_to_level_select() -> bool:
	if _is_transitioning:
		return false
	if not _change_scene(LEVEL_SELECT_SCENE):
		return false
	get_tree().paused = false
	is_level_running = false
	return true


func go_to_settings(from_pause: bool = false) -> bool:
	_settings_return_to_pause = from_pause
	if from_pause:
		return true
	if _is_transitioning:
		return false
	if not _change_scene(SETTINGS_SCENE):
		return false
	get_tree().paused = false
	is_level_running = false
	return true


func is_settings_from_pause() -> bool:
	return _settings_return_to_pause


func go_to_victory() -> bool:
	if _is_transitioning:
		return false
	if not _change_scene(VICTORY_SCENE):
		return false
	get_tree().paused = false
	is_level_running = false
	return true


func quit_game() -> void:
	SaveManager.save_progress()
	SaveManager.save_settings()
	get_tree().quit()


func _change_scene(path: String) -> bool:
	if _is_transitioning:
		return false
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("Cannot transition to missing scene: %s" % path)
		return false

	_is_transitioning = true
	var tree: SceneTree = get_tree()
	if not tree.scene_changed.is_connected(_on_scene_changed):
		tree.scene_changed.connect(_on_scene_changed, CONNECT_ONE_SHOT)

	var err: Error = tree.change_scene_to_file(path)
	if err != OK:
		if tree.scene_changed.is_connected(_on_scene_changed):
			tree.scene_changed.disconnect(_on_scene_changed)
		_is_transitioning = false
		push_error("change_scene_to_file failed (%s) for %s" % [error_string(err), path])
		return false

	# Failsafe: ensure guard clears on next frame if scene_changed didn't fire (e.g. headless tree edge case)
	call_deferred("_clear_transition_next_frame")
	return true


func _clear_transition_next_frame() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		_is_transitioning = false
		return
	await tree.process_frame
	if not is_inside_tree():
		return
	_is_transitioning = false


func _on_scene_changed() -> void:
	_is_transitioning = false
