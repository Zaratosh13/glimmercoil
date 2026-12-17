extends Node
## Atomic versioned JSON progress persistence + ConfigFile settings persistence.
## Writes to a temp file, rotates existing save to .bak, then renames into place.

const SAVE_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save_slot_0.json"
const DEFAULT_SETTINGS_PATH: String = "user://settings.cfg"

var save_path: String = DEFAULT_SAVE_PATH
var settings_path: String = DEFAULT_SETTINGS_PATH

var unlocked_level_ids: Array[String] = []
var completed_levels: Dictionary = {}
var last_played_level_id: StringName = &""
var total_deaths: int = 0

var settings: Dictionary = {
	"master_volume": 0.85,
	"music_volume": 0.70,
	"sfx_volume": 0.85,
	"display_mode": 0,      # 0 = Windowed, 1 = Borderless Fullscreen, 2 = Fullscreen
	"vsync": true,
	"screen_shake": true,
	"deadzone": 0.20,
}


func _ready() -> void:
	load_settings()


func set_paths_for_tests(custom_save_path: String, custom_settings_path: String) -> void:
	save_path = custom_save_path
	settings_path = custom_settings_path


func load_progress(campaign: CampaignConfig) -> void:
	var first_id: String = _first_level_id(campaign)
	var data: Dictionary = _read_json_with_backup(save_path)
	if data.is_empty():
		_init_fresh_state(first_id)
		return

	var ver: int = int(data.get("version", 1))
	if ver > SAVE_VERSION:
		push_warning("Save file version %d is newer than supported %d; starting clean in memory." % [ver, SAVE_VERSION])
		_init_fresh_state(first_id)
		return

	unlocked_level_ids.clear()
	var raw_unlocked: Variant = data.get("unlocked_level_ids", [])
	if raw_unlocked is Array:
		for item: Variant in raw_unlocked:
			var s: String = str(item)
			if not s.is_empty() and not unlocked_level_ids.has(s):
				unlocked_level_ids.append(s)

	if not first_id.is_empty() and not unlocked_level_ids.has(first_id):
		unlocked_level_ids.insert(0, first_id)

	var raw_completed: Variant = data.get("completed_levels", {})
	completed_levels = raw_completed.duplicate(true) if raw_completed is Dictionary else {}
	last_played_level_id = StringName(str(data.get("last_played_level_id", first_id)))
	total_deaths = int(data.get("total_deaths", 0))

	# Future-update auto-unlock: if the player already beat Level N and an update
	# appended Level N+1 to CampaignConfig, unlock Level N+1 automatically.
	if campaign != null:
		for lvl: LevelData in campaign.get_all_levels():
			if completed_levels.has(String(lvl.level_id)):
				var nxt: LevelData = campaign.get_next_level(lvl.level_id)
				if nxt != null and not unlocked_level_ids.has(String(nxt.level_id)):
					unlocked_level_ids.append(String(nxt.level_id))


func save_progress() -> Error:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"unlocked_level_ids": unlocked_level_ids,
		"completed_levels": completed_levels,
		"last_played_level_id": String(last_played_level_id),
		"total_deaths": total_deaths,
	}
	return _write_json_atomic(save_path, payload)


func reset_progress(campaign: CampaignConfig) -> Error:
	_init_fresh_state(_first_level_id(campaign))
	return save_progress()


func has_save_progress() -> bool:
	return not completed_levels.is_empty() or unlocked_level_ids.size() > 1


func is_level_unlocked(level_id: StringName) -> bool:
	return unlocked_level_ids.has(String(level_id))


func is_level_completed(level_id: StringName) -> bool:
	return completed_levels.has(String(level_id))


func get_level_record(level_id: StringName) -> Dictionary:
	var key: String = String(level_id)
	var rec: Variant = completed_levels.get(key, {})
	return rec if rec is Dictionary else {}


func get_continue_level_id(campaign: CampaignConfig) -> StringName:
	if campaign == null:
		return &""
	var all_levels: Array[LevelData] = campaign.get_all_levels()
	if all_levels.is_empty():
		return &""
	# Find the first unlocked level that has NOT yet been completed
	# (e.g. cleared 1-15 -> Continue starts Level 16).
	for lvl: LevelData in all_levels:
		if is_level_unlocked(lvl.level_id) and not is_level_completed(lvl.level_id):
			return lvl.level_id
	# If all currently available levels are completed, return last unlocked level
	for i: int in range(all_levels.size() - 1, -1, -1):
		if is_level_unlocked(all_levels[i].level_id):
			return all_levels[i].level_id
	return all_levels[0].level_id


func record_level_complete(
	level_id: StringName,
	shards: int,
	moon_core: bool,
	time_sec: float,
	next_level_id: StringName
) -> Error:
	var key: String = String(level_id)
	var prev: Dictionary = get_level_record(level_id)
	var best_shards: int = maxi(int(prev.get("best_shards", 0)), shards)
	var best_moon: bool = bool(prev.get("moon_core", false)) or moon_core
	var prev_time: float = float(prev.get("best_time_sec", 999999.0))
	var best_time: float = minf(prev_time, time_sec)

	completed_levels[key] = {
		"best_shards": best_shards,
		"moon_core": best_moon,
		"best_time_sec": snappedf(best_time, 0.01),
	}

	if not unlocked_level_ids.has(key):
		unlocked_level_ids.append(key)

	if next_level_id != &"":
		var next_key: String = String(next_level_id)
		if not unlocked_level_ids.has(next_key):
			unlocked_level_ids.append(next_key)
		last_played_level_id = next_level_id
	else:
		last_played_level_id = level_id

	return save_progress()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	settings["master_volume"] = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
	settings["music_volume"] = clampf(float(cfg.get_value("audio", "music_volume", 0.70)), 0.0, 1.0)
	settings["sfx_volume"] = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	settings["display_mode"] = clampi(int(cfg.get_value("display", "display_mode", 0)), 0, 2)
	settings["vsync"] = bool(cfg.get_value("display", "vsync", true))
	settings["screen_shake"] = bool(cfg.get_value("display", "screen_shake", true))
	settings["deadzone"] = clampf(float(cfg.get_value("controls", "deadzone", 0.20)), 0.05, 0.50)


func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.load(settings_path) # preserve [input] section written by InputManager
	cfg.set_value("audio", "master_volume", settings["master_volume"])
	cfg.set_value("audio", "music_volume", settings["music_volume"])
	cfg.set_value("audio", "sfx_volume", settings["sfx_volume"])
	cfg.set_value("display", "display_mode", settings["display_mode"])
	cfg.set_value("display", "vsync", settings["vsync"])
	cfg.set_value("display", "screen_shake", settings["screen_shake"])
	cfg.set_value("controls", "deadzone", settings["deadzone"])
	return cfg.save(settings_path)


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: int = int(settings.get("display_mode", 0))
	match mode:
		0:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

	var vsync_on: bool = bool(settings.get("vsync", true))
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = 0  # Uncapped (uses monitor refresh when VSync is on, max FPS when off)


func _init_fresh_state(first_id: String) -> void:
	unlocked_level_ids.clear()
	if not first_id.is_empty():
		unlocked_level_ids.append(first_id)
	completed_levels.clear()
	last_played_level_id = StringName(first_id)
	total_deaths = 0


func _first_level_id(campaign: CampaignConfig) -> String:
	if campaign == null:
		return "level_01"
	var all_levels: Array[LevelData] = campaign.get_all_levels()
	if all_levels.is_empty():
		return "level_01"
	return String(all_levels[0].level_id)


func _write_json_atomic(path: String, data: Dictionary) -> Error:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var parent_dir: String = abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent_dir):
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var tmp_abs: String = abs_path + ".tmp"
	var bak_abs: String = abs_path + ".bak"

	var f := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	if not f.store_string(JSON.stringify(data, "\t")):
		f.close()
		return ERR_FILE_CANT_WRITE
	f.close()

	if FileAccess.file_exists(abs_path):
		DirAccess.rename_absolute(abs_path, bak_abs)
	return DirAccess.rename_absolute(tmp_abs, abs_path)


func _read_json_with_backup(path: String) -> Dictionary:
	var abs_path: String = ProjectSettings.globalize_path(path)
	for candidate: String in [abs_path, abs_path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var raw: String = FileAccess.get_file_as_string(candidate)
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary and (parsed as Dictionary).has("version"):
				return parsed as Dictionary
	return {}
