extends Control
## Load Levels screen (Candy Crush-style expandable World & 5-level Chapter map).
## Scales to 50+ levels across multiple worlds; unreached future levels remain hidden.

@onready var chapter_nav_scroll: ScrollContainer = %ChapterNavScroll
@onready var chapter_nav_box: HBoxContainer = %ChapterNavContainer
@onready var scroll_container: ScrollContainer = %ScrollContainer
@onready var chapters_box: VBoxContainer = %ChaptersContainer
@onready var info_label: Label = %InfoLabel
@onready var back_btn: Button = %BackButton

var _chapter_headers: Dictionary = {}


func _ready() -> void:
	theme = UIThemeFactory.create_theme()
	back_btn.pressed.connect(_on_back_pressed)
	if not GameManager.level_launch_rejected.is_connected(_on_level_launch_rejected):
		GameManager.level_launch_rejected.connect(_on_level_launch_rejected)
	build_unlocked_chapters(GameManager.campaign)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func build_unlocked_chapters(campaign_ref: CampaignConfig) -> void:
	for child: Node in chapters_box.get_children():
		child.queue_free()
	for child: Node in chapter_nav_box.get_children():
		child.queue_free()
	_chapter_headers.clear()

	if campaign_ref == null:
		back_btn.grab_focus()
		return

	var cleared_count: int = SaveManager.completed_levels.size()
	var unlocked_total: int = 0

	# Collect unlocked levels grouped by World -> Chapter (5-level packs)
	var chapter_order: Array[Dictionary] = []
	for world: WorldData in campaign_ref.worlds:
		if world == null:
			continue
		var by_chapter: Dictionary = {}
		for lvl: LevelData in world.levels:
			if lvl == null or not SaveManager.is_level_unlocked(lvl.level_id):
				continue
			unlocked_total += 1
			var chap: int = lvl.chapter_number if lvl.chapter_number > 0 else ((lvl.level_number - 1) / 5) + 1
			if not by_chapter.has(chap):
				by_chapter[chap] = []
			(by_chapter[chap] as Array).append(lvl)

		var chap_ids: Array = by_chapter.keys()
		chap_ids.sort()
		for cid: int in chap_ids:
			chapter_order.append({
				"world": world,
				"chapter": cid,
				"levels": by_chapter[cid],
			})

	info_label.text = "Cleared: %d  |  Unlocked: %d  |  Score: %d" % [
		cleared_count,
		unlocked_total,
		SaveManager.campaign_score,
	]

	chapter_nav_scroll.visible = chapter_order.size() > 1
	var first_button: Button = null

	for entry: Dictionary in chapter_order:
		var world: WorldData = entry["world"]
		var chap_id: int = int(entry["chapter"])
		var lvls: Array = entry["levels"]
		var start_num: int = (chap_id - 1) * 5 + 1
		var end_num: int = chap_id * 5

		var header := Label.new()
		header.text = "World %d: %s — Chapter %d (Levels %d–%d)" % [
			world.world_number,
			world.display_name,
			chap_id,
			start_num,
			end_num,
		]
		header.add_theme_font_size_override("font_size", 18)
		chapters_box.add_child(header)
		_chapter_headers[chap_id] = header

		if chapter_nav_scroll.visible:
			var nav_btn := Button.new()
			nav_btn.text = "Ch %d (%d–%d)" % [chap_id, start_num, end_num]
			nav_btn.custom_minimum_size = Vector2(118, 32)
			nav_btn.pressed.connect(_scroll_to_chapter.bind(chap_id))
			chapter_nav_box.add_child(nav_btn)

		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		chapters_box.add_child(grid)

		for lvl: LevelData in lvls:
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(138, 92)
			var is_done: bool = SaveManager.is_level_completed(lvl.level_id)
			var rec: Dictionary = SaveManager.get_level_record(lvl.level_id)
			var status_line: String = ""
			if is_done:
				var best_s: int = int(rec.get("best_shards", 0))
				var moon_mark: String = "★" if bool(rec.get("moon_core", false)) else "--"
				status_line = "CLEARED\nShards: %d/%d  Moon: %s" % [best_s, lvl.target_shards, moon_mark]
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


func _scroll_to_chapter(chap_id: int) -> void:
	var header: Control = _chapter_headers.get(chap_id) as Control
	if header != null:
		scroll_container.scroll_vertical = int(header.position.y)


func _on_level_pressed(lvl: LevelData) -> void:
	if not SaveManager.is_level_unlocked(lvl.level_id):
		info_label.text = "Level %d is locked." % lvl.level_number
		return
	if lvl.scene_path.is_empty():
		info_label.text = "Level %d (%s) is scheduled for Step 2B / Level Development." % [lvl.level_number, lvl.display_name]
		return
	GameManager.start_level(lvl.level_id)


func _on_level_launch_rejected(_level_id: StringName, reason: String) -> void:
	info_label.text = reason


func _on_back_pressed() -> void:
	GameManager.go_to_main_menu()
