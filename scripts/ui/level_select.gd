extends Control
## Load Levels screen (Candy Crush-style expandable Chapter / 5-level pack map).
## Displays ONLY unlocked & cleared levels; unreached future levels stay hidden.

@onready var chapters_box: VBoxContainer = %ChaptersContainer
@onready var info_label: Label = %InfoLabel
@onready var back_btn: Button = %BackButton


func _ready() -> void:
	theme = UIThemeFactory.create_theme()
	back_btn.pressed.connect(_on_back_pressed)
	if not GameManager.level_launch_rejected.is_connected(_on_level_launch_rejected):
		GameManager.level_launch_rejected.connect(_on_level_launch_rejected)
	_build_unlocked_chapters()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_level_launch_rejected(_level_id: StringName, reason: String) -> void:
	info_label.text = reason


func _build_unlocked_chapters() -> void:
	for child: Node in chapters_box.get_children():
		child.queue_free()

	var all_levels: Array[LevelData] = GameManager.campaign.get_all_levels()
	var unlocked_levels: Array[LevelData] = []
	for lvl: LevelData in all_levels:
		if SaveManager.is_level_unlocked(lvl.level_id):
			unlocked_levels.append(lvl)

	var cleared_count: int = SaveManager.completed_levels.size()
	info_label.text = "Cleared: %d  |  Unlocked: %d  (New levels unlock as you progress)" % [
		cleared_count,
		unlocked_levels.size(),
	]

	# Group unlocked levels into 5-level Chapters (expandable for +5 level updates)
	var by_chapter: Dictionary = {}
	for lvl: LevelData in unlocked_levels:
		var chap: int = lvl.chapter_number if lvl.chapter_number > 0 else ((lvl.level_number - 1) / 5) + 1
		if not by_chapter.has(chap):
			by_chapter[chap] = []
		(by_chapter[chap] as Array).append(lvl)

	var chapter_ids: Array = by_chapter.keys()
	chapter_ids.sort()

	var first_button: Button = null
	for chap_id: int in chapter_ids:
		var start_num: int = (chap_id - 1) * 5 + 1
		var end_num: int = chap_id * 5
		var header := Label.new()
		header.text = "Chapter %d  (Levels %d–%d)" % [chap_id, start_num, end_num]
		header.add_theme_font_size_override("font_size", 18)
		chapters_box.add_child(header)

		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		chapters_box.add_child(grid)

		for lvl: LevelData in by_chapter[chap_id]:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(138, 86)
			var is_done: bool = SaveManager.is_level_completed(lvl.level_id)
			var rec: Dictionary = SaveManager.get_level_record(lvl.level_id)
			var status_line: String = ""
			if is_done:
				var best_s: int = int(rec.get("best_shards", 0))
				status_line = "CLEARED\nShards: %d/%d" % [best_s, lvl.target_shards]
			else:
				status_line = "UNLOCKED\nPlay Now"
			btn.text = "Level %d\n%s\n%s" % [lvl.level_number, lvl.display_name, status_line]
			btn.pressed.connect(_on_level_pressed.bind(lvl))
			grid.add_child(btn)
			if first_button == null:
				first_button = btn

	if first_button != null:
		first_button.grab_focus()
	else:
		back_btn.grab_focus()


func _on_level_pressed(lvl: LevelData) -> void:
	if lvl.scene_path.is_empty():
		info_label.text = "Level %d (%s) is scheduled for Milestone 4." % [lvl.level_number, lvl.display_name]
		return
	GameManager.start_level(lvl.level_id)


func _on_back_pressed() -> void:
	GameManager.go_to_main_menu()
