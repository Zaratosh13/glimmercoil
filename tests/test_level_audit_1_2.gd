extends SceneTree
## Step 2A Verification Suite: Geometric reachability, gameplay mechanics,
## enemies, hazards, checkpoints, and end-to-end completion for Levels 1 & 2.

var passed: int = 0
var failed: int = 0
var save_mgr: Node
var game_mgr: Node

const TEST_SAVE_PATH := "user://test_audit_1_2_save.json"
const TEST_SETTINGS_PATH := "user://test_audit_1_2_settings.cfg"


func _initialize() -> void:
	await process_frame
	save_mgr = root.get_node("SaveManager")
	game_mgr = root.get_node("GameManager")
	save_mgr.call("set_paths_for_tests", TEST_SAVE_PATH, TEST_SETTINGS_PATH)

	await _run_test("Level 1 end-to-end geometry, BonusLedge, patrol, checkpoint & completion", test_level_1_audit)
	await _run_test("Level 2 end-to-end geometry, tunnel, crumbling, moving floor & enemies", test_level_2_audit)

	_cleanup_test_files()
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	_clear_inputs()
	var ok: bool = await fn.call()
	_clear_inputs()
	if not ok:
		failed += 1
		push_error("FAILED test block: " + test_name)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("ok   " + label)
	else:
		failed += 1
		printerr("FAIL " + label)


func _clear_inputs() -> void:
	for act: StringName in [&"move_left", &"move_right", &"jump", &"move_down", &"attack"]:
		Input.action_release(act)


func _cleanup_test_files() -> void:
	for p: String in [TEST_SAVE_PATH, TEST_SAVE_PATH + ".bak", TEST_SETTINGS_PATH]:
		var abs_p: String = ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func _boot_level(level_id: StringName, scene_path: String) -> Node2D:
	var campaign: CampaignConfig = game_mgr.get("campaign") as CampaignConfig
	save_mgr.call("reset_progress", campaign)
	if level_id == &"level_02":
		save_mgr.call("record_level_complete", &"level_01", 10, true, 12.0, &"level_02")
	game_mgr.set("current_level", campaign.get_level_by_id(level_id))
	game_mgr.set("hearts", 3)
	game_mgr.set("lives", 3)
	game_mgr.set("shards_collected", 0)
	game_mgr.set("moon_core_collected", false)
	game_mgr.set("active_checkpoint_id", &"")
	game_mgr.set("active_checkpoint_pos", Vector2.ZERO)
	game_mgr.set("level_elapsed_sec", 0.0)
	game_mgr.set("is_level_running", true)

	var packed := load(scene_path) as PackedScene
	var lvl := packed.instantiate() as Node2D
	root.add_child(lvl)
	await process_frame
	await physics_frame
	return lvl


func test_level_1_audit() -> bool:
	var lvl: Node2D = await _boot_level(&"level_01", "res://scenes/levels/level_01.tscn")
	var p := lvl.get_node("Player") as Player
	var shards_node := lvl.get_node("Collectibles")
	var shard_count: int = 0
	for c: Node in shards_node.get_children():
		if c is Sunshard:
			shard_count += 1
	assert_true(shard_count == 10, "L1 has all 10 Sunshards")
	assert_true(lvl.get_node_or_null("Collectibles/MoonCore") != null, "L1 has 1 MoonCore")
	assert_true(not p.allow_double_jump, "L1 keeps double jump disabled")

	# 1. Spawn lands cleanly on Ground1
	for i: int in range(10):
		await physics_frame
	assert_true(p.is_on_floor() and absf(p.global_position.y - 608.0) < 1.0, "L1 Pip lands cleanly at y=608 on Ground1")

	# 2. Step1 reachability (64 px height)
	p.global_position = Vector2(360.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var on_step1 := false
	for i: int in range(45):
		await physics_frame
		if p.is_on_floor() and p.global_position.y < 560.0 and p.global_position.x >= 384.0:
			on_step1 = true
			break
	_clear_inputs()
	assert_true(on_step1, "L1 Step1 (y=544) is cleanly reachable by single jump")

	# 3. Gap 1 (704 -> 800, 96 px)
	p.global_position = Vector2(692.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var crossed_gap1 := false
	for i: int in range(55):
		await physics_frame
		if p.is_on_floor() and p.global_position.x >= 800.0:
			crossed_gap1 = true
			break
	_clear_inputs()
	assert_true(crossed_gap1, "L1 Gap 1 (96 px) crossed cleanly by single jump")

	# 4. BonusLedge: MoonCore cannot be stolen from Ground2 without landing on BonusLedge
	p.global_position = Vector2(1280.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"jump")
	var landed_bonus := false
	for i: int in range(50):
		await physics_frame
		if p.is_on_floor() and p.global_position.y < 540.0:
			landed_bonus = true
			break
	Input.action_release(&"jump")
	assert_true(landed_bonus, "L1 BonusLedge is cleanly reachable on single jump (y=508)")
	assert_true(not bool(game_mgr.get("moon_core_collected")), "L1 MoonCore still requires jumping from BonusLedge")

	# Wait briefly on BonusLedge to ensure Shard06 + MoonCore can be grabbed cleanly
	await physics_frame
	Input.action_press(&"jump")
	for i: int in range(45):
		await physics_frame
	Input.action_release(&"jump")
	assert_true(int(game_mgr.get("shards_collected")) >= 1, "L1 Shard06 collected on BonusLedge")
	assert_true(bool(game_mgr.get("moon_core_collected")), "L1 MoonCore collected from BonusLedge")

	# 5. BeaconShrine checkpoint & KillZone respawn
	var beacon := lvl.get_node("BeaconShrine") as BeaconShrine
	p.global_position = beacon.global_position
	p.velocity = Vector2.ZERO
	for i: int in range(6):
		await physics_frame
	assert_true(game_mgr.get("active_checkpoint_id") == beacon.checkpoint_id, "L1 BeaconShrine activates checkpoint")

	# Drop into Gap 2 pit (KillZone)
	p.global_position = Vector2(1624.0, 740.0)
	p.velocity = Vector2(0.0, 200.0)
	for i: int in range(25):
		await physics_frame
	assert_true(p.global_position.distance_to(beacon.spawn_marker.global_position) < 20.0, "L1 KillZone respawns Pip at BeaconShrine")

	# 6. Gap 2 (1568 -> 1680, 112 px)
	p.global_position = Vector2(1556.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var crossed_gap2 := false
	for i: int in range(55):
		await physics_frame
		if p.is_on_floor() and p.global_position.x >= 1680.0:
			crossed_gap2 = true
			break
	_clear_inputs()
	assert_true(crossed_gap2, "L1 Gap 2 (112 px) crossed cleanly by single jump")

	# 7. Spikes1 knockback pushes away from center (left half -> left)
	p.global_position = Vector2(1866.0, 598.0)
	p.velocity = Vector2.ZERO
	var h_before: int = int(game_mgr.get("hearts"))
	for i: int in range(4):
		await physics_frame
	assert_true(int(game_mgr.get("hearts")) < h_before and p.velocity.x < 0.0, "L1 Spikes1 left edge knocks Pip away left cleanly")
	p._invuln_timer = 0.0

	# 8. BrambleCrawler stays bounded inside [1952, 2460] (clear of Spikes1 and LevelDoor) & starts right
	var crawler := lvl.get_node("Enemies/BrambleCrawler") as BrambleCrawler
	var c_min_x := crawler.global_position.x
	var c_max_x := crawler.global_position.x
	for i: int in range(360): # 6s full patrol cycle
		await physics_frame
		c_min_x = minf(c_min_x, crawler.global_position.x)
		c_max_x = maxf(c_max_x, crawler.global_position.x)
	assert_true(c_min_x >= 1950.0 and c_max_x <= 2462.0, "L1 BrambleCrawler patrol stays clear of Spikes1 and LevelDoor")

	# Defeat crawler with Lantern Pulse
	var crawler_state := {"dead": false}
	crawler.defeated.connect(func() -> void: crawler_state["dead"] = true)
	p.global_position = Vector2(crawler.global_position.x - 26.0, 608.0)
	p._facing = 1.0
	p.velocity = Vector2.ZERO
	Input.action_press(&"attack")
	for i: int in range(8):
		await physics_frame
	Input.action_release(&"attack")
	await process_frame
	assert_true(crawler_state["dead"], "L1 BrambleCrawler defeated cleanly by Lantern Pulse")

	# 9. LevelDoor completion unlocks level_02
	var door := lvl.get_node("LevelDoor") as LevelDoor
	p.global_position = door.global_position + Vector2(0.0, -16.0)
	for i: int in range(4):
		await physics_frame
	get_tree_pause_reset()
	assert_true(bool(save_mgr.call("is_level_completed", &"level_01")) and bool(save_mgr.call("is_level_unlocked", &"level_02")), "L1 LevelDoor completes level and unlocks level_02")

	lvl.queue_free()
	await process_frame
	return true


func test_level_2_audit() -> bool:
	var lvl: Node2D = await _boot_level(&"level_02", "res://scenes/levels/level_02.tscn")
	var p := lvl.get_node("Player") as Player
	var shards_node := lvl.get_node("Collectibles")
	var shard_count: int = 0
	for c: Node in shards_node.get_children():
		if c is Sunshard:
			shard_count += 1
	assert_true(shard_count == 12, "L2 has all 12 Sunshards")
	assert_true(lvl.get_node_or_null("Collectibles/MoonCore") != null, "L2 has 1 MoonCore")
	assert_true(not p.allow_double_jump, "L2 keeps double jump disabled")

	# 1. RollingBall ping-pongs cleanly on [398, 706] without teleporting onto edge 768
	var ball := lvl.get_node("Hazards/RollingBall") as RollingBall
	var b_min_x := ball.global_position.x
	var b_max_x := ball.global_position.x
	for i: int in range(180):
		await physics_frame
		b_min_x = minf(b_min_x, ball.global_position.x)
		b_max_x = maxf(b_max_x, ball.global_position.x)
	assert_true(ball.ping_pong and b_min_x >= 398.0 and b_max_x <= 706.0, "L2 RollingBall ping-pongs predictably inside [400, 704]")

	# 1b. SporeHopper leaps toward Pip normally, never jumps off Ground1 cliff, and is defeatable
	var hopper := lvl.get_node("Enemies/SporeHopper") as SporeHopper
	p.global_position = Vector2(490.0, 608.0)
	p.velocity = Vector2.ZERO
	p._invuln_timer = 10.0 # avoid interrupting during bait test
	var hopper_start_x := hopper.global_position.x
	var hopper_hopped_left := false
	for i: int in range(120):
		await physics_frame
		if hopper.global_position.x < hopper_start_x - 30.0 and hopper.velocity.y < 0.0:
			hopper_hopped_left = true
			break
	assert_true(hopper_hopped_left, "L2 SporeHopper leaps normally toward Pip on Ground1")

	# Bait SporeHopper rightward past Ground1 cliff edge (x = 768) for several hop cycles
	p.global_position = Vector2(760.0, 608.0)
	var hopper_min_y := hopper.global_position.y
	var hopper_max_y := hopper.global_position.y
	var hopper_max_x := hopper.global_position.x
	for i: int in range(260):
		await physics_frame
		hopper_min_y = minf(hopper_min_y, hopper.global_position.y)
		hopper_max_y = maxf(hopper_max_y, hopper.global_position.y)
		hopper_max_x = maxf(hopper_max_x, hopper.global_position.x)
	assert_true(hopper_min_y < 590.0, "L2 SporeHopper keeps performing jump attacks when player is near cliff")
	assert_true(hopper_max_x <= 736.5 and hopper_max_y <= 612.0, "L2 SporeHopper stays safely on Ground1 and never jumps off cliff")

	var hopper_state := {"dead": false}
	hopper.defeated.connect(func() -> void: hopper_state["dead"] = true)
	hopper.on_lantern_pulse(1.0)
	await process_frame
	assert_true(hopper_state["dead"], "L2 SporeHopper defeated cleanly by Lantern Pulse")
	p._invuln_timer = 0.0

	# 2. Crumbling1 bridge reachability & guaranteed collapse activation after landing
	p.global_position = Vector2(756.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var on_crumble := false
	for i: int in range(50):
		await physics_frame
		if p.is_on_floor() and p.global_position.x >= 848.0 and p.global_position.x <= 944.0:
			on_crumble = true
			break
	_clear_inputs()
	assert_true(on_crumble, "L2 Ground1 -> Crumbling1 reachable via single jump")

	var crumble := lvl.get_node("Geometry/Crumbling1") as CrumblingPlatform
	for i: int in range(4):
		await physics_frame
	assert_true(crumble._state == CrumblingPlatform.State.SHAKING, "L2 Crumbling1 starts shaking reliably when landed upon")

	# Jump cleanly from Crumbling1 -> Ground2 (944 -> 1024, 80 px)
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var reached_g2 := false
	for i: int in range(50):
		await physics_frame
		if p.is_on_floor() and p.global_position.x >= 1024.0:
			reached_g2 = true
			break
	_clear_inputs()
	assert_true(reached_g2, "L2 Crumbling1 -> Ground2 crossed cleanly before collapse")

	# 3. BeaconShrine checkpoint on Ground2
	var beacon := lvl.get_node("BeaconShrine") as BeaconShrine
	p.global_position = beacon.global_position
	p.velocity = Vector2.ZERO
	for i: int in range(5):
		await physics_frame
	assert_true(game_mgr.get("active_checkpoint_id") == beacon.checkpoint_id, "L2 BeaconShrine activates checkpoint")

	# 4. CrouchTunnel blocks standing walk, permits crouch walk, locks crouch inside, stands outside
	p.global_position = Vector2(1150.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	for i: int in range(45):
		await physics_frame
	_clear_inputs()
	assert_true(p.global_position.x < 1184.0, "L2 CrouchTunnel blocks standing Pip")

	Input.action_press(&"move_down")
	Input.action_press(&"move_right")
	for i: int in range(30):
		await physics_frame
	Input.action_release(&"move_down") # release down while inside tunnel -> must stay crouched!
	var stayed_crouched_inside := p.is_crouching and p.global_position.x > 1184.0 and p.global_position.x < 1296.0
	for i: int in range(60):
		await physics_frame
	_clear_inputs()
	assert_true(stayed_crouched_inside and not p.is_crouching and p.global_position.x >= 1300.0, "L2 CrouchTunnel keeps Pip crouched inside and auto-stands upon exit")

	# 5. CrouchTunnel + MoonCore collectible on roof reachable via single jump
	p.global_position = Vector2(1150.0, 608.0)
	p.velocity = Vector2.ZERO
	await physics_frame
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var on_tunnel_roof := false
	for i: int in range(45):
		await physics_frame
		if p.is_on_floor() and p.global_position.y < 570.0 and p.global_position.x >= 1184.0:
			on_tunnel_roof = true
			break
	_clear_inputs()
	assert_true(on_tunnel_roof, "L2 Top of CrouchTunnel reachable via single jump")

	Input.action_press(&"jump")
	for i: int in range(40):
		await physics_frame
	Input.action_release(&"jump")
	assert_true(bool(game_mgr.get("moon_core_collected")), "L2 MoonCore collected above CrouchTunnel")

	# 6. BurstGunner HIGH_CROUCH clears crouched Pip AND CrouchTunnel without clipping tunnel bottom
	var proj_scene := load("res://scenes/world/projectile.tscn") as PackedScene
	p.global_position = Vector2(1240.0, 608.0) # directly under CrouchTunnel
	p.velocity = Vector2.ZERO
	p._invuln_timer = 0.0
	Input.action_press(&"move_down")
	for i: int in range(6):
		await physics_frame
	var h_before_hi: int = int(game_mgr.get("hearts"))
	var hi := proj_scene.instantiate() as HazardProjectile
	hi.position = Vector2(1340.0, 608.0 - 22.0) # 586
	hi.direction = Vector2.LEFT
	hi.speed = 250.0
	hi.max_distance = 300.0
	lvl.add_child(hi)
	var hi_passed_tunnel := false
	for i: int in range(60):
		await physics_frame
		if is_instance_valid(hi) and hi.global_position.x < 1180.0:
			hi_passed_tunnel = true
			break
	Input.action_release(&"move_down")
	assert_true(hi_passed_tunnel and int(game_mgr.get("hearts")) == h_before_hi, "L2 Gunner HIGH_CROUCH clears CrouchTunnel ceiling and crouched Pip cleanly")
	if is_instance_valid(hi):
		hi.queue_free()

	# BurstGunner defeat via 2 Lantern Pulses
	var gunner := lvl.get_node("Enemies/BurstGunner") as BurstGunner
	var gunner_state := {"dead": false}
	gunner.defeated.connect(func() -> void: gunner_state["dead"] = true)
	gunner.on_lantern_pulse(1.0)
	gunner.on_lantern_pulse(1.0)
	await process_frame
	assert_true(gunner_state["dead"], "L2 BurstGunner defeated in 2 Lantern Pulses")

	# 7. MovingFloor pauses & carries Pip cleanly to x=2080, then Pip single-jumps to Ground3 (>= 2240)
	var mf := lvl.get_node("Geometry/MovingFloor") as MovingPlatform
	for i: int in range(500):
		await physics_frame
		if absf(mf.global_position.x - 1840.0) < 2.0:
			break
	p.global_position = Vector2(mf.global_position.x, mf.global_position.y - 12.0)
	p.velocity = Vector2.ZERO
	for i: int in range(260):
		await physics_frame
		if mf.global_position.x >= 2078.0:
			break
	assert_true(p.is_on_floor() and p.global_position.x >= 2070.0, "L2 MovingFloor carries Pip cleanly across abyss to x~2080")
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	var landed_g3 := false
	for i: int in range(55):
		await physics_frame
		if p.is_on_floor() and p.global_position.x >= 2240.0:
			landed_g3 = true
			break
	_clear_inputs()
	assert_true(landed_g3, "L2 Pip single-jumps cleanly from MovingFloor onto Ground3")

	# 8. ShieldedBeetle stays bounded inside [2375, 2725] (never reaches landing edge 2240 or Door 2980)
	var beetle := lvl.get_node("Enemies/ShieldedBeetle") as ShieldedBeetle
	var sb_min_x := beetle.global_position.x
	var sb_max_x := beetle.global_position.x
	for i: int in range(420): # 7s patrol
		await physics_frame
		sb_min_x = minf(sb_min_x, beetle.global_position.x)
		sb_max_x = maxf(sb_max_x, beetle.global_position.x)
	assert_true(sb_min_x >= 2375.0 and sb_max_x <= 2725.0, "L2 ShieldedBeetle patrol stays clear of landing edge and LevelDoor")

	# Flip + defeat ShieldedBeetle via Lantern Pulse
	var beetle_state := {"dead": false}
	beetle.defeated.connect(func() -> void: beetle_state["dead"] = true)
	p.global_position = Vector2(beetle.global_position.x - 28.0, 608.0)
	p._facing = 1.0
	p.velocity = Vector2.ZERO
	Input.action_press(&"attack")
	for i: int in range(4):
		await physics_frame
	Input.action_release(&"attack")
	assert_true(beetle._flipped and not beetle_state["dead"], "L2 first Lantern Pulse flips ShieldedBeetle")
	for i: int in range(30):
		await physics_frame
	p.global_position = Vector2(beetle.global_position.x - 28.0, 608.0)
	Input.action_press(&"attack")
	for i: int in range(4):
		await physics_frame
	Input.action_release(&"attack")
	await process_frame
	assert_true(beetle_state["dead"], "L2 second Lantern Pulse defeats ShieldedBeetle")

	# 9. LevelDoor completion unlocks level_03
	var door := lvl.get_node("LevelDoor") as LevelDoor
	p.global_position = door.global_position + Vector2(0.0, -16.0)
	for i: int in range(4):
		await physics_frame
	get_tree_pause_reset()
	assert_true(bool(save_mgr.call("is_level_completed", &"level_02")) and bool(save_mgr.call("is_level_unlocked", &"level_03")), "L2 LevelDoor completes level and unlocks level_03")

	lvl.queue_free()
	await process_frame
	return true


func get_tree_pause_reset() -> void:
	paused = false
