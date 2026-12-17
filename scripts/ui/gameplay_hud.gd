extends CanvasLayer
## Clean in-game HUD (Hearts, Lives, Shards, Moon-Core, Level Name — no FPS display)
## plus Pause Menu (with embedded Settings), Level Complete, and Game Over overlays.

@onready var root_control: Control = $Root
@onready var hearts_label: Label = %HeartsLabel
@onready var lives_label: Label = %LivesLabel
@onready var level_label: Label = %LevelLabel
@onready var shards_label: Label = %ShardsLabel
@onready var moon_label: Label = %MoonLabel
@onready var toast_label: Label = %ToastLabel

@onready var pause_overlay: Control = %PauseOverlay
@onready var resume_btn: Button = %ResumeButton
@onready var pause_restart_btn: Button = %PauseRestartButton
@onready var pause_settings_btn: Button = %PauseSettingsButton
@onready var pause_menu_btn: Button = %PauseMenuButton
@onready var embedded_settings: Control = %EmbeddedSettings

@onready var clear_overlay: Control = %LevelCompleteOverlay
@onready var clear_summary_label: Label = %ClearSummaryLabel
@onready var next_level_btn: Button = %NextLevelButton
@onready var clear_replay_btn: Button = %ClearReplayButton
@onready var clear_levels_btn: Button = %ClearLevelsButton
@onready var clear_menu_btn: Button = %ClearMenuButton

@onready var game_over_overlay: Control = %GameOverOverlay
@onready var retry_btn: Button = %RetryButton
@onready var go_levels_btn: Button = %GameOverLevelsButton
@onready var go_menu_btn: Button = %GameOverMenuButton

var _toast_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.theme = UIThemeFactory.create_theme()

	pause_overlay.visible = false
	embedded_settings.visible = false
	embedded_settings.embedded_mode = true
	clear_overlay.visible = false
	game_over_overlay.visible = false
	toast_label.visible = false

	GameManager.stats_changed.connect(_refresh_hud)
	GameManager.checkpoint_activated.connect(_on_checkpoint_activated)
	GameManager.level_completed.connect(_on_level_completed)
	GameManager.game_over.connect(_on_game_over)

	resume_btn.pressed.connect(_resume_game)
	pause_restart_btn.pressed.connect(func() -> void: GameManager.restart_current_level())
	pause_settings_btn.pressed.connect(_open_embedded_settings)
	pause_menu_btn.pressed.connect(func() -> void: GameManager.go_to_main_menu())
	embedded_settings.closed.connect(_on_embedded_settings_closed)

	next_level_btn.pressed.connect(func() -> void: GameManager.go_to_next_level())
	clear_replay_btn.pressed.connect(func() -> void: GameManager.restart_current_level())
	clear_levels_btn.pressed.connect(func() -> void: GameManager.go_to_level_select())
	clear_menu_btn.pressed.connect(func() -> void: GameManager.go_to_main_menu())

	retry_btn.pressed.connect(func() -> void: GameManager.restart_current_level())
	go_levels_btn.pressed.connect(func() -> void: GameManager.go_to_level_select())
	go_menu_btn.pressed.connect(func() -> void: GameManager.go_to_main_menu())

	_refresh_hud()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not GameManager.is_level_running:
		return
	if clear_overlay.visible or game_over_overlay.visible:
		return
	if embedded_settings.visible:
		return
	if event.is_action_pressed(&"pause") or (get_tree().paused and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		if get_tree().paused:
			_resume_game()
		else:
			_pause_game()


func _pause_game() -> void:
	get_tree().paused = true
	pause_overlay.visible = true
	resume_btn.grab_focus()


func _resume_game() -> void:
	pause_overlay.visible = false
	embedded_settings.visible = false
	get_tree().paused = false


func _open_embedded_settings() -> void:
	pause_overlay.visible = false
	embedded_settings.visible = true
	embedded_settings.focus_default()


func _on_embedded_settings_closed() -> void:
	embedded_settings.visible = false
	pause_overlay.visible = true
	pause_settings_btn.grab_focus()


func _refresh_hud() -> void:
	var h: int = GameManager.hearts
	var max_h: int = GameManager.MAX_HEARTS
	var heart_icons: String = ""
	for i: int in range(max_h):
		heart_icons += "♥ " if i < h else "♡ "
	hearts_label.text = "HP: %s" % heart_icons.strip_edges()
	lives_label.text = "Lives: %d" % GameManager.lives

	var lvl: LevelData = GameManager.current_level
	if lvl != null:
		level_label.text = "Level %d: %s" % [lvl.level_number, lvl.display_name]
		shards_label.text = "Shards: %d / %d" % [GameManager.shards_collected, lvl.target_shards]
	else:
		level_label.text = "Glimmercoil"
		shards_label.text = "Shards: %d" % GameManager.shards_collected

	moon_label.text = "Moon-Core: FOUND" if GameManager.moon_core_collected else "Moon-Core: --"


func _on_checkpoint_activated(_cp_id: StringName) -> void:
	toast_label.text = "Beacon Shrine Lit — Checkpoint Saved (+1 HP)"
	toast_label.visible = true
	_toast_timer = 2.2


func _on_level_completed(lvl: LevelData, summary: Dictionary) -> void:
	get_tree().paused = true
	pause_overlay.visible = false
	var has_next: bool = bool(summary.get("has_next", false))
	next_level_btn.visible = has_next
	next_level_btn.disabled = not has_next
	var moon_str: String = "Collected" if bool(summary.get("moon_core", false)) else "Missed"
	var milestone_note: String = "" if has_next else "\n(Next level will be added in Milestone 4)"
	clear_summary_label.text = (
		"Level %d — %s Cleared!\nShards: %d / %d  |  Moon-Core: %s  |  Time: %.1f s%s"
	) % [
		lvl.level_number,
		lvl.display_name,
		int(summary.get("shards", 0)),
		int(summary.get("target_shards", 0)),
		moon_str,
		float(summary.get("time_sec", 0.0)),
		milestone_note,
	]
	clear_overlay.visible = true
	if has_next:
		next_level_btn.grab_focus()
	else:
		clear_levels_btn.grab_focus()


func _on_game_over(lvl: LevelData) -> void:
	get_tree().paused = true
	pause_overlay.visible = false
	game_over_overlay.visible = true
	retry_btn.grab_focus()
