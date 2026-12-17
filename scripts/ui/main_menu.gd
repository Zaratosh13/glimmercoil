extends Control
## Main Menu: Continue (auto-routes to next unbeaten level), New Game (with overwrite
## confirmation if progress exists), Load Levels, Settings, and Quit Game.

@onready var continue_btn: Button = %ContinueButton
@onready var new_game_btn: Button = %NewGameButton
@onready var load_levels_btn: Button = %LoadLevelsButton
@onready var settings_btn: Button = %SettingsButton
@onready var quit_btn: Button = %QuitButton

@onready var confirm_overlay: Control = %NewGameConfirmOverlay
@onready var confirm_label: Label = %ConfirmBodyLabel
@onready var confirm_yes_btn: Button = %ConfirmResetButton
@onready var confirm_cancel_btn: Button = %ConfirmCancelButton


func _ready() -> void:
	theme = UIThemeFactory.create_theme()
	confirm_overlay.visible = false

	continue_btn.pressed.connect(_on_continue_pressed)
	new_game_btn.pressed.connect(_on_new_game_pressed)
	load_levels_btn.pressed.connect(_on_load_levels_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)
	confirm_yes_btn.pressed.connect(_on_confirm_reset_pressed)
	confirm_cancel_btn.pressed.connect(_on_confirm_cancel_pressed)

	_refresh_continue_state()


func _refresh_continue_state() -> void:
	var has_save: bool = SaveManager.has_save_progress()
	continue_btn.visible = has_save
	continue_btn.disabled = not has_save

	if has_save:
		var target_id: StringName = SaveManager.get_continue_level_id(GameManager.campaign)
		var lvl: LevelData = GameManager.campaign.get_level_by_id(target_id)
		if lvl != null:
			continue_btn.text = "Continue — Level %d: %s" % [lvl.level_number, lvl.display_name]
		else:
			continue_btn.text = "Continue"
		continue_btn.grab_focus()
	else:
		new_game_btn.grab_focus()


func _on_continue_pressed() -> void:
	GameManager.continue_game()


func _on_new_game_pressed() -> void:
	if SaveManager.has_save_progress():
		var target_id: StringName = SaveManager.get_continue_level_id(GameManager.campaign)
		var lvl: LevelData = GameManager.campaign.get_level_by_id(target_id)
		var lvl_num: int = lvl.level_number if lvl != null else 1
		confirm_label.text = (
			"Starting a New Game will reset your saved progress (currently at Level %d).\n"
			+ "Tip: To replay Level 1 while keeping your unlocked levels, use Load Levels instead."
		) % lvl_num
		confirm_overlay.visible = true
		confirm_cancel_btn.grab_focus()
	else:
		GameManager.start_new_game()


func _on_confirm_reset_pressed() -> void:
	confirm_overlay.visible = false
	GameManager.start_new_game()


func _on_confirm_cancel_pressed() -> void:
	confirm_overlay.visible = false
	new_game_btn.grab_focus()


func _on_load_levels_pressed() -> void:
	GameManager.go_to_level_select()


func _on_settings_pressed() -> void:
	GameManager.go_to_settings(false)


func _on_quit_pressed() -> void:
	GameManager.quit_game()
