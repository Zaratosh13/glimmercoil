extends Control
## Main Menu: 5-button layout (Continue, New Game, Load Levels, Settings, Quit Game)
## with safe Continue states, New Game confirmation dialog, and Esc/controller Back support.

@onready var continue_btn: Button = %ContinueButton
@onready var new_game_btn: Button = %NewGameButton
@onready var load_levels_btn: Button = %LoadLevelsButton
@onready var settings_btn: Button = %SettingsButton
@onready var quit_btn: Button = %QuitButton
@onready var menu_status_label: Label = %MenuStatusLabel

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

	if not GameManager.level_launch_rejected.is_connected(_on_level_launch_rejected):
		GameManager.level_launch_rejected.connect(_on_level_launch_rejected)

	_refresh_continue_state()


func _unhandled_input(event: InputEvent) -> void:
	if confirm_overlay.visible and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		_on_confirm_cancel_pressed()


func _refresh_continue_state() -> void:
	continue_btn.visible = true
	var has_save: bool = SaveManager.has_save_progress()

	if not has_save:
		continue_btn.disabled = true
		continue_btn.text = "Continue"
		menu_status_label.text = "No saved progress — start a New Game."
		new_game_btn.grab_focus()
		return

	continue_btn.disabled = false
	if SaveManager.is_campaign_completed(GameManager.campaign):
		continue_btn.text = "Continue — Campaign Completed"
		menu_status_label.text = "Campaign complete! View Victory or use Load Levels to replay."
		continue_btn.grab_focus()
		return

	var target_id: StringName = SaveManager.get_continue_level_id(GameManager.campaign)
	var lvl: LevelData = GameManager.campaign.get_level_by_id(target_id)
	if lvl != null:
		continue_btn.text = "Continue — Level %d: %s" % [lvl.level_number, lvl.display_name]
	else:
		continue_btn.text = "Continue"
	menu_status_label.text = ""
	continue_btn.grab_focus()


func _on_continue_pressed() -> void:
	GameManager.continue_game()


func _on_new_game_pressed() -> void:
	if SaveManager.has_save_progress():
		confirm_label.text = (
			"START A NEW GAME?\n\n"
			+ "You already have existing campaign progress.\n"
			+ "Starting a new game will erase your current campaign progress and begin a fresh adventure.\n\n"
			+ "Are you sure you want to continue?"
		)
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


func _on_level_launch_rejected(_level_id: StringName, reason: String) -> void:
	menu_status_label.text = reason
