extends Control
## Campaign completion screen shown after clearing the final available level.

@onready var summary_label: Label = %SummaryLabel
@onready var levels_btn: Button = %LevelsButton
@onready var menu_btn: Button = %MenuButton


func _ready() -> void:
	theme = UIThemeFactory.create_theme()
	levels_btn.pressed.connect(func() -> void: GameManager.go_to_level_select())
	menu_btn.pressed.connect(func() -> void: GameManager.go_to_main_menu())
	summary_label.text = "Levels Cleared: %d  |  Total Deaths: %d" % [
		SaveManager.completed_levels.size(),
		SaveManager.total_deaths,
	]
	menu_btn.grab_focus()
