extends SceneTree
## Step 2A campaign & expansion verification suite:
## Tests 5-World / 50-Level scalability, unlocked-only LevelSelect rendering,
## replay best-record preservation, and dormant/active future story hooks.

var passed: int = 0
var failed: int = 0
var save_mgr: Node
var game_mgr: Node


func _initialize() -> void:
	await process_frame
	save_mgr = root.get_node("SaveManager")
	game_mgr = root.get_node("GameManager")
	save_mgr.call("set_paths_for_tests", "user://test_s2a_save.json", "user://test_s2a_settings.cfg")

	for test_name: String in [
		"test_50_level_5_world_expansion",
		"test_replay_preserves_best_records_and_unlocks",
		"test_story_and_cutscene_hooks",
	]:
		var ok: Variant = await call(test_name)
		if ok != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % test_name)

	_cleanup_test_files()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("ok   %s" % label)
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _cleanup_test_files() -> void:
	for rel: String in [
		"user://test_s2a_save.json",
		"user://test_s2a_save.json.bak",
		"user://test_s2a_save.json.tmp",
		"user://test_s2a_settings.cfg",
	]:
		var abs_p: String = ProjectSettings.globalize_path(rel)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func _build_50_level_campaign() -> CampaignConfig:
	var cfg := CampaignConfig.new()
	for w_idx: int in range(1, 6):
		var world := WorldData.new()
		world.world_id = StringName("world_%02d" % w_idx)
		world.world_number = w_idx
		world.display_name = "World %d" % w_idx
		for local_idx: int in range(1, 11):
			var num: int = (w_idx - 1) * 10 + local_idx
			var lvl := LevelData.new()
			lvl.level_id = StringName("level_%02d" % num)
			lvl.level_number = num
			lvl.chapter_number = ((num - 1) / 5) + 1
			lvl.display_name = "Stage %d" % num
			lvl.target_shards = 10 + num
			world.levels.append(lvl)
		cfg.worlds.append(world)
	return cfg


func test_50_level_5_world_expansion() -> bool:
	_cleanup_test_files()
	var big_cfg: CampaignConfig = _build_50_level_campaign()
	save_mgr.call("reset_progress", big_cfg)
	assert_true(big_cfg.get_all_levels().size() == 50, "5-world CampaignConfig holds 50 levels cleanly")

	# Clear levels 1..34 -> level 35 becomes the frontier Continue target
	for i: int in range(1, 35):
		var lid := StringName("level_%02d" % i)
		var nid := StringName("level_%02d" % (i + 1))
		save_mgr.call("record_level_complete", lid, 10, i % 2 == 0, 30.0, nid)

	assert_true(save_mgr.call("get_continue_level_id", big_cfg) == &"level_35", "Continue targets Level 35 across 50-level campaign")
	assert_true(not bool(save_mgr.call("is_level_unlocked", &"level_36")), "Level 36 remains locked")

	var ls_scene := load("res://scenes/ui/level_select.tscn") as PackedScene
	var ls := ls_scene.instantiate() as Control
	root.add_child(ls)
	await process_frame
	ls.call("build_unlocked_chapters", big_cfg)
	await process_frame

	var chapters_box := ls.get_node("%ChaptersContainer") as VBoxContainer
	var nav_box := ls.get_node("%ChapterNavContainer") as HBoxContainer
	var level_btns: Array[Node] = chapters_box.find_children("*", "Button", true, false)
	assert_true(level_btns.size() == 35, "Load Levels renders exactly 35 unlocked level buttons (got %d)" % level_btns.size())
	assert_true(nav_box.get_child_count() == 7, "Chapter jump bar shows 7 chapters for Levels 1-35")

	var found_locked: bool = false
	for b: Node in level_btns:
		if "Level 36" in (b as Button).text:
			found_locked = true
	assert_true(not found_locked, "Locked levels 36-50 remain hidden in Load Levels")

	ls.queue_free()
	await process_frame
	return true


func test_replay_preserves_best_records_and_unlocks() -> bool:
	_cleanup_test_files()
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("reset_progress", campaign)

	save_mgr.call("record_level_complete", &"level_01", 10, true, 20.0, &"level_02")
	save_mgr.call("record_level_complete", &"level_02", 12, false, 35.0, &"level_03")
	var score_before: int = int(save_mgr.get("campaign_score"))

	# Replay level_01 with worse shards, missed Moon-Core, slower time
	save_mgr.call("record_level_complete", &"level_01", 2, false, 99.0, &"level_02")
	var rec: Dictionary = save_mgr.call("get_level_record", &"level_01")
	assert_true(int(rec.get("best_shards", 0)) == 10, "Replay preserves best shard count")
	assert_true(bool(rec.get("moon_core", false)), "Replay preserves collected Moon-Core")
	assert_true(is_equal_approx(float(rec.get("best_time_sec", 0.0)), 20.0), "Replay preserves fastest clear time")
	assert_true(int(save_mgr.get("campaign_score")) == score_before, "Replay preserves campaign_score")
	assert_true(bool(save_mgr.call("is_level_completed", &"level_02")) and bool(save_mgr.call("is_level_unlocked", &"level_03")), "Replay preserves higher completions and unlocks")
	return true


func test_story_and_cutscene_hooks() -> bool:
	var events := {"fired": [], "cutscene_states": []}
	var ev_cb := func(id: StringName, _ctx: Dictionary) -> void: events["fired"].append(id)
	var cs_cb := func(active: bool) -> void: events["cutscene_states"].append(active)
	game_mgr.connect("story_event_requested", ev_cb)
	game_mgr.connect("cutscene_state_changed", cs_cb)

	# Empty event ID must remain completely silent
	game_mgr.call("trigger_story_event", &"")
	assert_true((events["fired"] as Array).is_empty(), "Empty story event ID stays dormant")

	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as CharacterBody2D
	var trigger_scene := load("res://scenes/world/story_trigger.tscn") as PackedScene
	var trigger := trigger_scene.instantiate() as Area2D
	trigger.set("event_id", &"boss_intro_hook")
	trigger.set("one_shot", true)
	root.add_child(trigger)
	root.add_child(player)
	await process_frame

	player.global_position = trigger.global_position
	for _i: int in range(4):
		await physics_frame
	assert_true((events["fired"] as Array).size() == 1 and events["fired"][0] == &"boss_intro_hook", "StoryTrigger emits story_event_requested once when entered")

	# Re-entering one_shot trigger must not fire again
	player.global_position = Vector2(500.0, 500.0)
	await physics_frame
	player.global_position = trigger.global_position
	for _i: int in range(4):
		await physics_frame
	assert_true((events["fired"] as Array).size() == 1, "one_shot StoryTrigger fires only once")

	game_mgr.call("set_cutscene_active", true)
	game_mgr.call("set_cutscene_active", false)
	assert_true((events["cutscene_states"] as Array) == [true, false], "Cutscene state hooks emit cleanly")

	game_mgr.disconnect("story_event_requested", ev_cb)
	game_mgr.disconnect("cutscene_state_changed", cs_cb)
	player.queue_free()
	trigger.queue_free()
	await process_frame
	return true
