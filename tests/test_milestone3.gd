extends SceneTree
## Milestone 3 headless verification suite:
## Tests CampaignConfig/WorldData/LevelData, SaveManager atomic JSON + .bak + Continue
## + future +5-level auto-unlock, InputManager rebinding/conflict checks,
## BeaconShrine checkpoints, Collectibles, Health/Lives/Game Over, and Enemies.

var passed: int = 0
var failed: int = 0
var save_mgr: Node
var game_mgr: Node
var input_mgr: Node


func _initialize() -> void:
	await process_frame
	save_mgr = root.get_node("SaveManager")
	game_mgr = root.get_node("GameManager")
	input_mgr = root.get_node("InputManager")

	for test_name: String in [
		"test_campaign_and_save_progression",
		"test_backup_recovery_and_update_unlock",
		"test_input_rebinding_and_conflicts",
		"test_enemies_and_shielded_beetle",
		"test_level_01_gameplay_systems",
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
		"user://test_m3_save.json",
		"user://test_m3_save.json.bak",
		"user://test_m3_save.json.tmp",
		"user://test_m3_settings.cfg",
	]:
		var abs_p: String = ProjectSettings.globalize_path(rel)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func test_campaign_and_save_progression() -> bool:
	save_mgr.call("set_paths_for_tests", "user://test_m3_save.json", "user://test_m3_settings.cfg")
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("reset_progress", campaign)

	var all_lvls: Array[LevelData] = campaign.get_all_levels()
	assert_true(all_lvls.size() == 10, "CampaignConfig loads 10 initial levels")
	assert_true(bool(save_mgr.call("is_level_unlocked", &"level_01")), "level_01 starts unlocked")
	assert_true(not bool(save_mgr.call("is_level_unlocked", &"level_02")), "level_02 starts locked")
	assert_true(save_mgr.call("get_continue_level_id", campaign) == &"level_01", "Continue starts at level_01 on fresh save")

	# Clear level_01 -> level_02 unlocks, Continue advances to level_02
	save_mgr.call("record_level_complete", &"level_01", 8, true, 32.5, &"level_02")
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")), "level_01 marked completed")
	assert_true(bool(save_mgr.call("is_level_unlocked", &"level_02")), "level_02 unlocked upon clearing level_01")
	assert_true(not bool(save_mgr.call("is_level_unlocked", &"level_03")), "level_03 remains hidden/locked")
	assert_true(save_mgr.call("get_continue_level_id", campaign) == &"level_02", "Continue targets next unbeaten level_02")

	# Reload from disk into memory
	(save_mgr.get("unlocked_level_ids") as Array).clear()
	(save_mgr.get("completed_levels") as Dictionary).clear()
	save_mgr.call("load_progress", campaign)
	assert_true(
		bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")),
		"save reloads cleanly from JSON"
	)

	return true


func test_backup_recovery_and_update_unlock() -> bool:
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("record_level_complete", &"level_02", 12, false, 45.0, &"level_03")
	var save_abs: String = ProjectSettings.globalize_path("user://test_m3_save.json")
	var f := FileAccess.open(save_abs, FileAccess.WRITE)
	f.store_string("{corrupted")
	f.close()

	save_mgr.call("load_progress", campaign)
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")), "corrupted primary save falls back to .bak")

	# Simulate +5 level pack update: player beat level_10, update adds level_11
	save_mgr.call("reset_progress", campaign)
	save_mgr.call("record_level_complete", &"level_10", 0, false, 90.0, &"")
	var expanded := campaign.duplicate(true) as CampaignConfig
	var w2 := WorldData.new()
	w2.world_id = &"world_02"
	var lvl11 := LevelData.new()
	lvl11.level_id = &"level_11"
	lvl11.level_number = 11
	lvl11.chapter_number = 3
	w2.levels.append(lvl11)
	expanded.worlds.append(w2)

	save_mgr.call("load_progress", expanded)
	assert_true(bool(save_mgr.call("is_level_unlocked", &"level_11")), "future +5 update auto-unlocks level_11 when level_10 was cleared")
	return true


func test_input_rebinding_and_conflicts() -> bool:
	input_mgr.call("reset_to_defaults")
	var conflict_key := InputEventKey.new()
	conflict_key.physical_keycode = KEY_J
	conflict_key.pressed = true
	var conflict_ok: bool = bool(input_mgr.call("rebind_action", &"jump", conflict_key))
	assert_true(not conflict_ok, "InputManager rejects conflicting binding with attack")

	var new_key := InputEventKey.new()
	new_key.physical_keycode = KEY_K
	new_key.pressed = true
	var rebind_ok: bool = bool(input_mgr.call("rebind_action", &"jump", new_key))
	assert_true(rebind_ok, "InputManager accepts non-conflicting physical key rebind")
	assert_true("K" in String(input_mgr.call("get_binding_summary", &"jump")), "updated jump binding appears in summary")

	input_mgr.call("reset_to_defaults")
	assert_true("Space" in String(input_mgr.call("get_binding_summary", &"jump")), "reset_to_defaults restores Space for jump")
	return true


func test_enemies_and_shielded_beetle() -> bool:
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	floor_body.position = Vector2(0.0, 200.0)
	var col := CollisionShape2D.new()
	col.shape = WorldBoundaryShape2D.new()
	floor_body.add_child(col)
	root.add_child(floor_body)

	var crawler_scene := load("res://scenes/enemies/bramble_crawler.tscn") as PackedScene
	var crawler := crawler_scene.instantiate() as BrambleCrawler
	crawler.position = Vector2(100.0, 200.0)
	root.add_child(crawler)
	await process_frame

	var state := {"crawler_dead": false, "beetle_dead": false}
	crawler.defeated.connect(func() -> void: state["crawler_dead"] = true)
	crawler.on_lantern_pulse(1.0)
	await process_frame
	assert_true(state["crawler_dead"], "BrambleCrawler is defeated by Lantern Pulse")

	var beetle_scene := load("res://scenes/enemies/shielded_beetle.tscn") as PackedScene
	var beetle := beetle_scene.instantiate() as ShieldedBeetle
	beetle.position = Vector2(160.0, 200.0)
	root.add_child(beetle)
	await process_frame
	beetle.defeated.connect(func() -> void: state["beetle_dead"] = true)

	beetle.on_lantern_pulse(1.0)
	await process_frame
	assert_true(not state["beetle_dead"], "first Lantern Pulse flips ShieldedBeetle without killing it")
	beetle.on_lantern_pulse(1.0)
	await process_frame
	assert_true(state["beetle_dead"], "second Lantern Pulse defeats flipped ShieldedBeetle")

	floor_body.queue_free()
	await process_frame
	return true


func test_level_01_gameplay_systems() -> bool:
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("reset_progress", campaign)
	game_mgr.set("current_level", campaign.get_level_by_id(&"level_01"))
	game_mgr.set("hearts", 3)
	game_mgr.set("lives", 3)
	game_mgr.set("shards_collected", 0)
	game_mgr.set("moon_core_collected", false)
	game_mgr.set("active_checkpoint_id", &"")
	game_mgr.set("active_checkpoint_pos", Vector2.ZERO)
	game_mgr.set("is_level_running", true)

	var packed := load("res://scenes/levels/level_01.tscn") as PackedScene
	var level := packed.instantiate() as Node2D
	root.add_child(level)
	await process_frame
	await process_frame

	var player := level.get_node("Player") as Player
	var shard := level.get_node("Collectibles/Shard01") as Sunshard
	var moon := level.get_node("Collectibles/MoonCore") as MoonCore
	var beacon := level.get_node("BeaconShrine") as BeaconShrine
	var door := level.get_node("LevelDoor") as LevelDoor

	player.global_position = shard.global_position + Vector2(0.0, 14.0)
	for _i: int in range(4):
		await physics_frame
	assert_true(int(game_mgr.get("shards_collected")) >= 1, "collecting Sunshard increments GameManager shards")

	player.global_position = moon.global_position + Vector2(0.0, 14.0)
	for _i: int in range(4):
		await physics_frame
	assert_true(bool(game_mgr.get("moon_core_collected")), "collecting MoonCore marks moon_core_collected")

	player.global_position = beacon.global_position
	for _i: int in range(4):
		await physics_frame
	assert_true(game_mgr.get("active_checkpoint_id") == beacon.checkpoint_id, "BeaconShrine activates checkpoint")

	for i: int in range(3):
		var out: StringName = game_mgr.call("apply_damage", 1, false)
		if i < 2:
			assert_true(out == &"damaged", "hit %d reduces hearts without losing life" % (i + 1))
		else:
			assert_true(out == &"respawn" and int(game_mgr.get("lives")) == 2, "3rd hit consumes 1 life and triggers respawn")

	player.global_position = door.global_position + Vector2(0.0, -16.0)
	await physics_frame
	await physics_frame
	paused = false
	assert_true(
		bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")),
		"LevelDoor saves completion and unlocks level_02"
	)

	level.queue_free()
	await process_frame
	return true
