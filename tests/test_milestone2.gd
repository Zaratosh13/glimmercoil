extends SceneTree
## Milestone 2 headless verification suite:
## Tests Player movement, crouch + ceiling lock, jump apex & CSV log, tap-hop,
## coyote window, jump buffer, double jump, spikes, crumbling platform,
## burst gunner high-shot crouch dodge, rolling ball, level door, and FollowCamera.

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	await process_frame
	for test_name: String in [
		"test_player_movement_and_jump_apex",
		"test_crouch_and_ceiling_lock",
		"test_tap_hop_and_buffer",
		"test_coyote_window",
		"test_double_jump",
		"test_gunner_crouch_dodge_and_rolling_ball",
		"test_spikes_crumbling_and_door",
		"test_prototype_arena_and_camera",
	]:
		var ok: Variant = await call(test_name)
		if ok != true:
			failed += 1
			push_error("FAIL %s: did not finish cleanly" % test_name)

	print("Results: %d passed, 0 failed" % passed if failed == 0 else "Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("ok   %s" % label)
	else:
		failed += 1
		push_error("FAIL %s" % label)


func _spawn_test_player(floor_y: float = 128.0) -> Dictionary:
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	floor_body.position = Vector2(0.0, floor_y)
	var col := CollisionShape2D.new()
	col.shape = WorldBoundaryShape2D.new()
	floor_body.add_child(col)
	root.add_child(floor_body)

	var packed := load("res://scenes/player/player.tscn") as PackedScene
	var player := packed.instantiate() as Player
	player.position = Vector2(0.0, floor_y - 32.0)
	root.add_child(player)

	for i: int in range(60):
		await physics_frame
		if player.is_on_floor():
			break

	return {"floor": floor_body, "player": player}


func _cleanup_test(ctx: Dictionary) -> void:
	for key: String in ctx.keys():
		var node: Node = ctx[key] as Node
		if is_instance_valid(node):
			node.queue_free()
	await process_frame


func test_player_movement_and_jump_apex() -> bool:
	var ctx: Dictionary = await _spawn_test_player()
	var player: Player = ctx["player"]
	assert_true(player != null and player.is_on_floor(), "player spawns and lands on floor")

	var start_x: float = player.position.x
	Input.action_press(&"move_right")
	for i: int in range(20):
		await physics_frame
	Input.action_release(&"move_right")
	assert_true(player.position.x > start_x + 40.0, "move_right advances player")

	for i: int in range(30):
		await physics_frame
	assert_true(absf(player.velocity.x) < 1.0, "player stops cleanly after releasing move_right")

	player.debug_record_jump = true
	var ground_y: float = player.position.y
	Input.action_press(&"jump")
	var apex: float = 0.0
	for i: int in range(60):
		await physics_frame
		apex = maxf(apex, ground_y - player.position.y)
		if i > 2 and player.is_on_floor():
			break
	Input.action_release(&"jump")

	assert_true(absf(apex - 112.0) < 2.0, "full jump reaches ~112 px apex (got %.2f)" % apex)

	await _cleanup_test(ctx)
	return true


func test_crouch_and_ceiling_lock() -> bool:
	var ctx: Dictionary = await _spawn_test_player(200.0)
	var player: Player = ctx["player"]

	# Low ceiling 24 px above floor at x = 80 (cannot stand under, crouch = 16 px can)
	var ceiling := StaticBody2D.new()
	ceiling.collision_layer = 1
	ceiling.position = Vector2(80.0, 166.0) # bottom at 176 (24 px clearance above 200)
	var ccol := CollisionShape2D.new()
	var crect := RectangleShape2D.new()
	crect.size = Vector2(64.0, 20.0)
	ccol.shape = crect
	ceiling.add_child(ccol)
	root.add_child(ceiling)
	ctx["ceiling"] = ceiling

	Input.action_press(&"move_down")
	await physics_frame
	await physics_frame
	assert_true(player.is_crouching, "holding move_down crouches player")
	var cap := player.collision_shape.shape as CapsuleShape2D
	assert_true(is_equal_approx(cap.height, Player.CROUCH_HEIGHT), "crouch shrinks capsule height to 16 px")

	# Move under ceiling while crouching, then release move_down -> must stay crouched
	Input.action_press(&"move_right")
	for i: int in range(45):
		await physics_frame
	Input.action_release(&"move_right")
	Input.action_release(&"move_down")
	await physics_frame
	await physics_frame
	assert_true(player.is_crouching, "player remains crouched under low ceiling")

	# Walk out from under ceiling -> automatically stands back up
	Input.action_press(&"move_right")
	for i: int in range(45):
		await physics_frame
	Input.action_release(&"move_right")
	await physics_frame
	await physics_frame
	assert_true(not player.is_crouching, "player stands up once clear of ceiling")

	await _cleanup_test(ctx)
	return true


func test_tap_hop_and_buffer() -> bool:
	var ctx: Dictionary = await _spawn_test_player()
	var player: Player = ctx["player"]
	var ground_y: float = player.position.y

	Input.action_press(&"jump")
	await physics_frame
	Input.action_release(&"jump")
	var tap_apex: float = 0.0
	for i: int in range(40):
		await physics_frame
		tap_apex = maxf(tap_apex, ground_y - player.position.y)
		if i > 1 and player.is_on_floor():
			break
	assert_true(tap_apex > 20.0 and tap_apex < 55.0, "tap hop stays short (got %.2f px)" % tap_apex)

	player.position.y = ground_y - 40.0
	player.velocity = Vector2(0.0, 260.0)
	await physics_frame
	Input.action_press(&"jump")
	var bounced: bool = false
	for i: int in range(20):
		await physics_frame
		if player.velocity.y < -200.0:
			bounced = true
			break
	Input.action_release(&"jump")
	assert_true(bounced, "jump buffer triggers jump upon landing")

	await _cleanup_test(ctx)
	return true


func test_coyote_window() -> bool:
	var ledge := StaticBody2D.new()
	ledge.collision_layer = 1
	ledge.position = Vector2(0.0, 128.0)
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(128.0, 32.0)
	col.shape = rect
	ledge.add_child(col)
	root.add_child(ledge)

	var packed := load("res://scenes/player/player.tscn") as PackedScene
	var player := packed.instantiate() as Player
	player.position = Vector2(48.0, 112.0)
	root.add_child(player)

	for i: int in range(30):
		await physics_frame
		if player.is_on_floor():
			break

	Input.action_press(&"move_right")
	var air_ticks: int = 0
	for i: int in range(40):
		await physics_frame
		if not player.is_on_floor():
			air_ticks += 1
			if air_ticks == 3:
				break
	Input.action_release(&"move_right")

	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	assert_true(player.velocity.y < -200.0, "coyote jump fires 3 ticks after leaving ledge")

	player.queue_free()
	ledge.queue_free()
	await process_frame
	return true


func test_double_jump() -> bool:
	var ctx: Dictionary = await _spawn_test_player()
	var player: Player = ctx["player"]
	player.allow_double_jump = true
	await physics_frame

	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	for i: int in range(12):
		await physics_frame

	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	assert_true(player.velocity.y < -400.0, "double jump fires once in mid-air when enabled")

	for i: int in range(5):
		await physics_frame
	var vy_before: float = player.velocity.y
	Input.action_press(&"jump")
	await physics_frame
	Input.action_release(&"jump")
	assert_true(player.velocity.y >= vy_before - 10.0, "third mid-air jump is blocked")

	await _cleanup_test(ctx)
	return true


func test_gunner_crouch_dodge_and_rolling_ball() -> bool:
	var ctx: Dictionary = await _spawn_test_player(200.0)
	var player: Player = ctx["player"]

	# Track player death signal
	var state := {"hits": 0}
	player.died.connect(func() -> void: state["hits"] += 1)

	# High projectile at y = 200 - 22 = 178 -> crouched Pip (16 px) must dodge it!
	var proj_scene := load("res://scenes/world/projectile.tscn") as PackedScene
	var high_proj := proj_scene.instantiate() as HazardProjectile
	high_proj.position = Vector2(60.0, 178.0)
	high_proj.direction = Vector2.LEFT
	high_proj.speed = 250.0
	root.add_child(high_proj)

	Input.action_press(&"move_down")
	for i: int in range(30):
		await physics_frame
	Input.action_release(&"move_down")
	assert_true(state["hits"] == 0, "crouching dodges high-aimed gunner shot")
	if is_instance_valid(high_proj):
		high_proj.queue_free()

	# High projectile at standing Pip -> must hit!
	await physics_frame
	await physics_frame
	var hit_proj := proj_scene.instantiate() as HazardProjectile
	hit_proj.position = Vector2(40.0, 178.0)
	hit_proj.direction = Vector2.LEFT
	hit_proj.speed = 250.0
	root.add_child(hit_proj)
	for i: int in range(20):
		await physics_frame
	assert_true(state["hits"] == 1, "standing Pip gets hit by high-aimed shot")
	if is_instance_valid(hit_proj):
		hit_proj.queue_free()

	# Rolling ball moves and hits player on overlap
	var ball_scene := load("res://scenes/world/rolling_ball.tscn") as PackedScene
	var ball := ball_scene.instantiate() as RollingBall
	ball.position = Vector2(50.0, 188.0)
	ball.direction = -1.0
	ball.roll_speed = 200.0
	root.add_child(ball)
	for i: int in range(25):
		await physics_frame
	assert_true(state["hits"] >= 2, "rolling ball moves and hits player on contact")
	ball.queue_free()

	await _cleanup_test(ctx)
	return true


func test_spikes_crumbling_and_door() -> bool:
	var packed := load("res://scenes/levels/prototype_arena.tscn") as PackedScene
	var arena := packed.instantiate() as Node2D
	root.add_child(arena)
	await process_frame

	var player := arena.get_node("Player") as Player
	var spawn := arena.get_node("SpawnPoint") as Marker2D
	var spikes := arena.get_node("Geometry/MidSpikes") as HazardSpikes
	assert_true(spikes != null, "MidSpikes hazard exists in arena")

	player.global_position = spikes.global_position + Vector2(16.0, -8.0)
	for i: int in range(6):
		await physics_frame
	assert_true(player.global_position.distance_to(spawn.global_position) < 40.0, "touching spikes respawns player at spawn")

	var crumble := arena.get_node("Geometry/CrumblingBridge") as CrumblingPlatform
	assert_true(crumble != null, "CrumblingBridge exists in arena")
	crumble.collapse_delay = 0.08
	player.velocity = Vector2.ZERO
	player.global_position = crumble.global_position + Vector2(0.0, -24.0)
	for i: int in range(25):
		await physics_frame
	var col := crumble.get_node("CollisionShape2D") as CollisionShape2D
	assert_true(col.disabled, "CrumblingPlatform disables collision after stepping on it")

	var door := arena.get_node("LevelDoor") as LevelDoor
	var banner := arena.get_node("HUD/ClearBanner") as Label
	assert_true(door != null and banner != null, "LevelDoor and ClearBanner exist in arena")
	player.velocity = Vector2.ZERO
	player.global_position = door.global_position + Vector2(0.0, -16.0)
	for i: int in range(6):
		await physics_frame
	assert_true(banner.visible, "entering LevelDoor triggers level clear banner")

	arena.queue_free()
	await process_frame
	return true


func test_prototype_arena_and_camera() -> bool:
	var packed := load("res://scenes/levels/prototype_arena.tscn") as PackedScene
	assert_true(packed != null, "prototype_arena.tscn loads cleanly")
	var arena := packed.instantiate() as Node2D
	root.add_child(arena)
	await process_frame

	var player := arena.get_node_or_null("Player") as Player
	var cam := arena.get_node_or_null("FollowCamera") as FollowCamera
	var gunner := arena.get_node_or_null("Geometry/BurstGunner") as BurstGunner
	assert_true(player != null and cam != null and gunner != null, "arena has Player, FollowCamera, and BurstGunner")

	var cam_start_x: float = cam.global_position.x
	Input.action_press(&"move_right")
	for i: int in range(45):
		await physics_frame
	Input.action_release(&"move_right")

	assert_true(cam.global_position.x > cam_start_x + 20.0, "FollowCamera tracks player right")
	assert_true(cam.limit_right == 2880 and cam.limit_bottom == 960, "FollowCamera bounds match arena")

	arena.queue_free()
	await process_frame
	return true
