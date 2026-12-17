extends SceneTree
## Step 1 QA verification suite covering all 15 Task 8 cases:
## Continue states (no save / partial / Level 10 complete), New Game (direct / confirm / cancel /
## settings preserved), transition guard, locked-level rejection, unlocked replay,
## Esc handling on MainMenu dialog & Pause->Settings, standalone Settings focus,
## Settings Reset Defaults preserving campaign progress, and v1->v2 / .bak save recovery.

var passed: int = 0
var failed: int = 0
var save_mgr: Node
var game_mgr: Node
var input_mgr: Node
var audio_mgr: Node


func _initialize() -> void:
	await process_frame
	save_mgr = root.get_node("SaveManager")
	game_mgr = root.get_node("GameManager")
	input_mgr = root.get_node("InputManager")
	audio_mgr = root.get_node("AudioManager")

	save_mgr.call("set_paths_for_tests", "user://test_s1_save.json", "user://test_s1_settings.cfg")

	for test_name: String in [
		"test_1_2_3_continue_states",
		"test_4_5_6_7_new_game_and_settings_preservation",
		"test_8_rapid_transition_guard",
		"test_9_10_locked_and_unlocked_validation",
		"test_11_escape_closes_new_game_confirm",
		"test_12_escape_returns_from_embedded_settings_to_pause",
		"test_13_standalone_settings_initial_focus",
		"test_14_settings_reset_preserves_campaign",
		"test_15_v1_migration_and_bak_recovery",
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
		"user://test_s1_save.json",
		"user://test_s1_save.json.bak",
		"user://test_s1_save.json.tmp",
		"user://test_s1_settings.cfg",
	]:
		var abs_p: String = ProjectSettings.globalize_path(rel)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func _reset_clean_save() -> void:
	_cleanup_test_files()
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("load_progress", campaign)
	save_mgr.call("reset_settings_to_defaults")
	input_mgr.call("reset_to_defaults")


func test_1_2_3_continue_states() -> bool:
	_reset_clean_save()
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig

	# Case 1: Continue with no save -> visible, disabled, message shown, continue_game() returns false
	var menu_scene := load("res://scenes/ui/main_menu.tscn") as PackedScene
	var menu := menu_scene.instantiate() as Control
	root.add_child(menu)
	await process_frame

	var cont_btn := menu.get_node("%ContinueButton") as Button
	var new_btn := menu.get_node("%NewGameButton") as Button
	var status_lbl := menu.get_node("%MenuStatusLabel") as Label
	assert_true(cont_btn.visible and cont_btn.disabled, "1. Continue stays visible and disabled when no save exists")
	assert_true("No saved progress" in status_lbl.text, "1. Status directs player to New Game when no save exists")
	assert_true(menu.get_viewport().gui_get_focus_owner() == new_btn, "1. Focus starts on New Game when Continue is disabled")
	assert_true(not bool(game_mgr.call("continue_game")), "1. continue_game() safely rejects when no save exists")
	menu.queue_free()
	await process_frame

	# Case 2: Continue with partial progress (Level 1 complete -> Continue targets Level 2)
	save_mgr.call("record_level_complete", &"level_01", 8, false, 30.0, &"level_02")
	var menu2 := menu_scene.instantiate() as Control
	root.add_child(menu2)
	await process_frame
	var cont_btn2 := menu2.get_node("%ContinueButton") as Button
	assert_true(not cont_btn2.disabled and "Level 2" in cont_btn2.text, "2. Continue enables and targets Level 2 after Level 1 completion")
	assert_true(save_mgr.call("get_continue_level_id", campaign) == &"level_02", "2. get_continue_level_id() returns level_02")
	menu2.queue_free()
	await process_frame

	# Case 3: Continue after Level 10 (all 10 levels completed) -> Campaign Completed state -> routes to Victory, not Level 10
	for i: int in range(1, 11):
		var lid := StringName("level_%02d" % i)
		var nid := StringName("level_%02d" % (i + 1)) if i < 10 else &""
		save_mgr.call("record_level_complete", lid, 10, true, 40.0, nid)

	assert_true(bool(save_mgr.call("is_campaign_completed", campaign)), "3. SaveManager recognizes all 10 levels completed")
	var menu3 := menu_scene.instantiate() as Control
	root.add_child(menu3)
	await process_frame
	var cont_btn3 := menu3.get_node("%ContinueButton") as Button
	var status_lbl3 := menu3.get_node("%MenuStatusLabel") as Label
	assert_true(not cont_btn3.disabled and "Campaign Completed" in cont_btn3.text, "3. Continue displays Campaign Completed state")
	assert_true("Campaign complete" in status_lbl3.text, "3. Status informs player of Victory / Load Levels replay")
	menu3.queue_free()
	await process_frame

	# Clicking Continue when campaign is complete transitions to victory_screen, not level_10
	var ok_cont: bool = bool(game_mgr.call("continue_game"))
	assert_true(ok_cont, "3. continue_game() succeeds at campaign completion")
	await process_frame
	await process_frame
	assert_true(current_scene != null and current_scene.scene_file_path == "res://scenes/ui/victory_screen.tscn", "3. Continue routes to Victory screen instead of replaying Level 10")
	return true


func test_4_5_6_7_new_game_and_settings_preservation() -> bool:
	_reset_clean_save()
	var menu_scene := load("res://scenes/ui/main_menu.tscn") as PackedScene

	# Case 4: New Game with no existing save starts Level 1 directly (no confirmation overlay)
	var menu := menu_scene.instantiate() as Control
	root.add_child(menu)
	await process_frame
	var confirm_overlay := menu.get_node("%NewGameConfirmOverlay") as Control
	var new_btn := menu.get_node("%NewGameButton") as Button
	new_btn.pressed.emit()
	assert_true(not confirm_overlay.visible, "4. New Game skips confirmation when no save exists")
	await process_frame
	await process_frame
	assert_true(current_scene != null and current_scene.scene_file_path == "res://scenes/levels/level_01.tscn", "4. New Game launches Level 1 directly")
	if is_instance_valid(menu):
		menu.queue_free()
	await process_frame

	# Prepare progress + custom settings for Cases 5, 6, 7
	save_mgr.call("record_level_complete", &"level_01", 9, true, 25.0, &"level_02")
	var settings_dict: Dictionary = save_mgr.get("settings")
	settings_dict["master_volume"] = 0.42
	settings_dict["music_volume"] = 0.33
	settings_dict["sfx_volume"] = 0.55
	settings_dict["vsync"] = false
	settings_dict["screen_shake"] = false
	save_mgr.call("save_settings")
	var custom_key := InputEventKey.new()
	custom_key.physical_keycode = KEY_K
	custom_key.pressed = true
	input_mgr.call("rebind_action", &"jump", custom_key)

	# Case 5 & 6: New Game with existing save -> shows confirm; Cancel preserves progress
	var menu2 := menu_scene.instantiate() as Control
	root.add_child(menu2)
	await process_frame
	var confirm2 := menu2.get_node("%NewGameConfirmOverlay") as Control
	var cancel_btn := menu2.get_node("%ConfirmCancelButton") as Button
	var confirm_yes := menu2.get_node("%ConfirmResetButton") as Button
	(menu2.get_node("%NewGameButton") as Button).pressed.emit()
	assert_true(confirm2.visible, "5. New Game opens confirmation dialog when save exists")
	assert_true(menu2.get_viewport().gui_get_focus_owner() == cancel_btn, "5. Confirmation defaults focus to Cancel safely")

	cancel_btn.pressed.emit()
	assert_true(not confirm2.visible, "6. Cancel closes confirmation dialog")
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")), "6. Cancel preserves campaign progress")

	# Case 7: Confirm New Game resets campaign data ONLY, preserving settings & keybinds
	(menu2.get_node("%NewGameButton") as Button).pressed.emit()
	confirm_yes.pressed.emit()
	await process_frame
	await process_frame
	assert_true(not bool(save_mgr.call("is_level_completed", &"level_01")) and not bool(save_mgr.call("is_level_unlocked", &"level_02")), "7. Confirm New Game resets completed and unlocked levels")
	assert_true(int(save_mgr.get("campaign_score")) == 0 and int(save_mgr.get("total_deaths")) == 0 and not bool(save_mgr.get("boss_defeated")), "7. Confirm New Game resets score, deaths, and boss status")
	save_mgr.call("load_settings")
	var reloaded_settings: Dictionary = save_mgr.get("settings")
	assert_true(
		is_equal_approx(float(reloaded_settings["master_volume"]), 0.42)
		and bool(reloaded_settings["vsync"]) == false
		and bool(reloaded_settings["screen_shake"]) == false,
		"7. Confirm New Game preserves audio & display settings"
	)
	assert_true("K" in String(input_mgr.call("get_binding_summary", &"jump")), "7. Confirm New Game preserves custom key bindings")
	if is_instance_valid(menu2):
		menu2.queue_free()
	await process_frame
	return true


func test_8_rapid_transition_guard() -> bool:
	_reset_clean_save()
	var first_ok: bool = bool(game_mgr.call("go_to_level_select"))
	var second_ok: bool = bool(game_mgr.call("go_to_settings", false))
	var third_ok: bool = bool(game_mgr.call("start_level", &"level_01"))
	assert_true(first_ok, "8. First scene transition request is accepted")
	assert_true(bool(game_mgr.call("is_transitioning")), "8. Transition guard activates immediately")
	assert_true(not second_ok and not third_ok, "8. Rapid subsequent transition calls are blocked")

	await process_frame
	await process_frame
	assert_true(not bool(game_mgr.call("is_transitioning")), "8. Transition guard clears cleanly after scene change")
	assert_true(current_scene != null and current_scene.scene_file_path == "res://scenes/ui/level_select.tscn", "8. Only first transition target loaded")
	return true


func test_9_10_locked_and_unlocked_validation() -> bool:
	_reset_clean_save()
	var state := {"rejected_reason": ""}
	var cb := func(_id: StringName, reason: String) -> void: state["rejected_reason"] = reason
	game_mgr.connect("level_launch_rejected", cb)

	# Case 9: Direct launch of locked level_02 or unknown level must be rejected
	var locked_ok: bool = bool(game_mgr.call("start_level", &"level_02"))
	assert_true(not locked_ok and "locked" in String(state["rejected_reason"]).to_lower(), "9. Direct launch of locked level_02 is rejected")
	assert_true(not bool(game_mgr.call("is_transitioning")), "9. Failed locked launch does not leave transition guard stuck")

	var bad_ok: bool = bool(game_mgr.call("start_level", &"nonexistent_99"))
	assert_true(not bad_ok, "9. Unknown level ID is rejected safely")

	# Case 10: Unlocked level_01 replay works even after clearing it and unlocking level_02
	save_mgr.call("record_level_complete", &"level_01", 10, true, 20.0, &"level_02")
	var replay_ok: bool = bool(game_mgr.call("start_level", &"level_01"))
	assert_true(replay_ok, "10. Replaying already-completed level_01 succeeds")
	await process_frame
	await process_frame
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")), "10. Replaying level_01 preserves level_02 unlock and completion")
	game_mgr.disconnect("level_launch_rejected", cb)
	return true


func test_11_escape_closes_new_game_confirm() -> bool:
	_reset_clean_save()
	save_mgr.call("record_level_complete", &"level_01", 5, false, 30.0, &"level_02")

	var menu_scene := load("res://scenes/ui/main_menu.tscn") as PackedScene
	var menu := menu_scene.instantiate() as Control
	root.add_child(menu)
	await process_frame

	var confirm := menu.get_node("%NewGameConfirmOverlay") as Control
	var new_btn := menu.get_node("%NewGameButton") as Button
	new_btn.pressed.emit()
	assert_true(confirm.visible, "11. Confirmation overlay opens")

	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	menu._unhandled_input(esc)
	assert_true(not confirm.visible, "11. ui_cancel/Escape closes New Game confirmation")
	assert_true(menu.get_viewport().gui_get_focus_owner() == new_btn, "11. Closing confirmation restores focus to New Game button")
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")), "11. Dismissing dialog preserves campaign save")

	menu.queue_free()
	await process_frame
	return true


func test_12_escape_returns_from_embedded_settings_to_pause() -> bool:
	_reset_clean_save()
	game_mgr.call("start_level", &"level_01")
	await process_frame
	await process_frame

	var hud := current_scene.get_node("GameplayHUD") as CanvasLayer
	var pause_overlay := hud.get_node("%PauseOverlay") as Control
	var pause_settings_btn := hud.get_node("%PauseSettingsButton") as Button
	var embedded := hud.get_node("%EmbeddedSettings") as Control

	hud.call("_pause_game")
	assert_true(paused and pause_overlay.visible, "12. Pause menu opens and pauses tree")

	pause_settings_btn.pressed.emit()
	assert_true(embedded.visible and not pause_overlay.visible, "12. Embedded Settings opens from Pause menu")

	var esc := InputEventAction.new()
	esc.action = &"pause"
	esc.pressed = true
	embedded._unhandled_input(esc)
	assert_true(not embedded.visible and pause_overlay.visible, "12. Esc from embedded Settings returns to Pause overlay")
	assert_true(paused, "12. Game remains paused upon returning from Settings to Pause")
	assert_true(current_scene.scene_file_path == "res://scenes/levels/level_01.tscn", "12. Did not accidentally return to Main Menu")
	assert_true(hud.get_viewport().gui_get_focus_owner() == pause_settings_btn, "12. Pause menu focus restores to Settings button")

	paused = false
	return true


func test_13_standalone_settings_initial_focus() -> bool:
	_reset_clean_save()
	var settings_scene := load("res://scenes/ui/settings_menu.tscn") as PackedScene
	var settings_ui := settings_scene.instantiate() as Control
	root.add_child(settings_ui)
	await process_frame

	var master_slider := settings_ui.get_node("%MasterSlider") as HSlider
	assert_true(settings_ui.get_viewport().gui_get_focus_owner() == master_slider, "13. Standalone Settings focuses MasterSlider initially")

	settings_ui.queue_free()
	await process_frame
	return true


func test_14_settings_reset_preserves_campaign() -> bool:
	_reset_clean_save()
	save_mgr.call("record_level_complete", &"level_01", 9, true, 22.0, &"level_02")

	var settings_scene := load("res://scenes/ui/settings_menu.tscn") as PackedScene
	var settings_ui := settings_scene.instantiate() as Control
	root.add_child(settings_ui)
	await process_frame

	var settings_dict: Dictionary = save_mgr.get("settings")
	settings_dict["master_volume"] = 0.25
	settings_dict["vsync"] = false
	var new_key := InputEventKey.new()
	new_key.physical_keycode = KEY_K
	new_key.pressed = true
	input_mgr.call("rebind_action", &"jump", new_key)

	(settings_ui.get_node("%ResetControlsButton") as Button).pressed.emit()
	var after: Dictionary = save_mgr.get("settings")
	assert_true(
		is_equal_approx(float(after["master_volume"]), 0.85) and bool(after["vsync"]) == true,
		"14. Reset Defaults restores audio and display defaults"
	)
	assert_true("Space" in String(input_mgr.call("get_binding_summary", &"jump")), "14. Reset Defaults restores default key bindings")
	assert_true(
		bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")),
		"14. Reset Defaults preserves campaign save progression"
	)

	settings_ui.queue_free()
	await process_frame
	return true


func test_15_v1_migration_and_bak_recovery() -> bool:
	_reset_clean_save()
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig

	# Write a legacy v1 JSON save directly to test migration compatibility
	var save_abs: String = ProjectSettings.globalize_path("user://test_s1_save.json")
	var v1_payload: Dictionary = {
		"version": 1,
		"unlocked_level_ids": ["level_01", "level_02"],
		"completed_levels": {
			"level_01": {"best_shards": 10, "moon_core": true, "best_time_sec": 31.2}
		},
		"last_played_level_id": "level_02",
		"total_deaths": 4,
	}
	var f := FileAccess.open(save_abs, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1_payload))
	f.close()

	save_mgr.call("load_progress", campaign)
	assert_true(
		bool(save_mgr.call("is_level_completed", &"level_01"))
		and bool(save_mgr.call("is_level_unlocked", &"level_02"))
		and int(save_mgr.get("campaign_score")) == 450,
		"15. Legacy v1 save migrates cleanly with computed campaign_score"
	)

	# Save again to create .bak, then corrupt primary to verify .bak recovery
	save_mgr.call("record_level_complete", &"level_02", 12, false, 45.0, &"level_03")
	var corrupt := FileAccess.open(save_abs, FileAccess.WRITE)
	corrupt.store_string("{corrupt_json")
	corrupt.close()

	save_mgr.call("load_progress", campaign)
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")), "15. Corrupted primary save recovers cleanly from .bak")
	return true
