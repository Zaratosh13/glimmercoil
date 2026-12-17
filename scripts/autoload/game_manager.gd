extends Node
## Central game flow & session state manager.
## Drives Main Menu -> Continue / New Game / Load Levels / Settings -> Gameplay -> Clear / Game Over / Victory.

signal stats_changed
signal checkpoint_activated(checkpoint_id: StringName)
signal level_started(level_data: LevelData)
signal level_completed(level_data: LevelData, summary: Dictionary)
signal game_over(level_data: LevelData)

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


func _ready() -> void:
	campaign = load(CAMPAIGN_PATH) as CampaignConfig
	SaveManager.load_progress(campaign)
	SaveManager.apply_display_settings()


func _process(delta: float) -> void:
	if is_level_running and not get_tree().paused:
		level_elapsed_sec += delta


func start_new_game() -> void:
	SaveManager.reset_progress(campaign)
	var first_levels: Array[LevelData] = campaign.get_all_levels()
	if not first_levels.is_empty():
		start_level(first_levels[0].level_id)


func continue_game() -> void:
	var target_id: StringName = SaveManager.get_continue_level_id(campaign)
	if target_id != &"":
		start_level(target_id)


func start_level(level_id: StringName) -> void:
	var lvl: LevelData = campaign.get_level_by_id(level_id)
	if lvl == null or lvl.scene_path.is_empty():
		push_error("Cannot start unknown or empty level: %s" % String(level_id))
		return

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
	get_tree().change_scene_to_file(lvl.scene_path)


func restart_current_level() -> void:
	if current_level != null:
		start_level(current_level.level_id)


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

	# Lost all hearts -> consume 1 life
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


func go_to_next_level() -> void:
	if current_level == null:
		go_to_main_menu()
		return
	var next_lvl: LevelData = campaign.get_next_level(current_level.level_id)
	if next_lvl != null and not next_lvl.scene_path.is_empty():
		start_level(next_lvl.level_id)
	else:
		go_to_victory()


func go_to_main_menu() -> void:
	get_tree().paused = false
	is_level_running = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func go_to_level_select() -> void:
	get_tree().paused = false
	is_level_running = false
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


func go_to_settings(from_pause: bool = false) -> void:
	_settings_return_to_pause = from_pause
	if not from_pause:
		get_tree().paused = false
		is_level_running = false
		get_tree().change_scene_to_file(SETTINGS_SCENE)


func is_settings_from_pause() -> bool:
	return _settings_return_to_pause


func go_to_victory() -> void:
	get_tree().paused = false
	is_level_running = false
	get_tree().change_scene_to_file(VICTORY_SCENE)


func quit_game() -> void:
	SaveManager.save_progress()
	SaveManager.save_settings()
	get_tree().quit()
