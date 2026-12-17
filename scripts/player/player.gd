class_name Player
extends CharacterBody2D
## Pip — 60 Hz 2D platformer character controller.
## Supports run, crouch (with low-ceiling lock), variable jump, coyote/buffer ticks,
## Level 5+ Aether Hop double jump, Lantern Stomp, Lantern Pulse, and i-frames.

signal jumped(is_air_jump: bool)
signal landed(impact_speed: float)
signal pulse_fired
signal damaged(amount: int)
signal respawn_requested
signal died

const TILE_SIZE: float = 32.0
const RUN_SPEED: float = 256.0
const CROUCH_SPEED_MULT: float = 0.45
const GROUND_ACCEL: float = 3200.0
const GROUND_DECEL: float = 4266.67
const AIR_ACCEL_MULT: float = 0.70

const STAND_HEIGHT: float = 30.0
const CROUCH_HEIGHT: float = 16.0

const JUMP_VELOCITY: float = -640.0
const AIR_JUMP_VELOCITY: float = -544.0
const STOMP_BOUNCE_VELOCITY: float = -520.0
const STOMP_HIGH_BOUNCE_VELOCITY: float = -640.0
const RISE_GRAVITY: float = 1828.5714
const FALL_GRAVITY: float = 3291.4286
const MAX_FALL_SPEED: float = 704.0
const JUMP_CUT_MULT: float = 0.50

const APEX_HANG_THRESHOLD: float = 180.0
const APEX_HANG_MULT: float = 0.50

const COYOTE_TICKS: int = 6
const BUFFER_TICKS: int = 7
const CORNER_CORRECTION_PX: int = 6

const PULSE_DURATION: float = 0.15
const PULSE_COOLDOWN: float = 0.45
const INVULN_DURATION: float = 1.00

@export var allow_double_jump: bool = false
@export var enable_apex_hang: bool = false

@onready var visual_root: Node2D = $VisualRoot
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var pulse_area: Area2D = $PulseArea
@onready var pulse_visual: Polygon2D = $PulseArea/PulseVisual

var is_crouching: bool = false

var _tick: int = 0
var _last_ground_tick: int = -1000000
var _last_press_tick: int = -1000000
var _air_jumps_left: int = 0
var _jump_cut_used: bool = false
var _was_on_floor: bool = false
var _facing: float = 1.0
var _visual_scale: Vector2 = Vector2.ONE

var _pulse_active_timer: float = 0.0
var _pulse_cooldown_timer: float = 0.0
var _invuln_timer: float = 0.0
var _dead_locked: bool = false

# Headless jump logger for jump_tuner.py
var debug_record_jump: bool = false
var _recording: bool = false
var _record_origin_y: float = 0.0
var _record_ticks: int = 0
var recorded_jump_samples: Array[Dictionary] = []


func _ready() -> void:
	floor_stop_on_slope = true
	floor_snap_length = 4.0
	platform_on_leave = CharacterBody2D.PLATFORM_ON_LEAVE_ADD_VELOCITY
	_apply_crouch_shape(false)
	if pulse_area != null:
		pulse_area.monitoring = false
		pulse_area.visible = false
		pulse_area.area_entered.connect(_on_pulse_area_entered)


func _physics_process(delta: float) -> void:
	if _dead_locked:
		return

	_tick += 1
	_update_combat_timers(delta)

	var on_floor_now: bool = is_on_floor()
	if on_floor_now and velocity.y >= 0.0:
		_last_ground_tick = _tick
		_air_jumps_left = 1 if allow_double_jump else 0
		_jump_cut_used = false

	# Crouch state
	var wants_crouch: bool = on_floor_now and Input.is_action_pressed(&"move_down")
	if wants_crouch and not is_crouching:
		_set_crouching(true)
	elif not wants_crouch and is_crouching:
		if not on_floor_now or _can_stand_up():
			_set_crouching(false)

	# Horizontal movement
	var move_dir: float = Input.get_axis(&"move_left", &"move_right")
	var target_speed: float = RUN_SPEED * (CROUCH_SPEED_MULT if is_crouching else 1.0)
	var accel: float = GROUND_ACCEL if move_dir != 0.0 else GROUND_DECEL
	if not on_floor_now:
		accel *= AIR_ACCEL_MULT
	velocity.x = move_toward(velocity.x, move_dir * target_speed, accel * delta)

	if move_dir != 0.0:
		_facing = signf(move_dir)

	# Lantern Pulse attack
	if Input.is_action_just_pressed(&"attack") and _pulse_cooldown_timer <= 0.0:
		_fire_lantern_pulse()

	# Jump buffering & execution
	if Input.is_action_just_pressed(&"jump"):
		_last_press_tick = _tick

	var jump_held: bool = Input.is_action_pressed(&"jump")
	var has_coyote: bool = (_tick - _last_ground_tick) <= COYOTE_TICKS
	var has_buffer: bool = (_tick - _last_press_tick) <= BUFFER_TICKS
	var can_jump_clear: bool = not is_crouching or _can_stand_up()

	if has_buffer and has_coyote and can_jump_clear:
		if is_crouching:
			_set_crouching(false)
		_execute_ground_jump(jump_held)
	elif Input.is_action_just_pressed(&"jump") and not on_floor_now and _air_jumps_left > 0 and allow_double_jump:
		_execute_air_jump()
	elif Input.is_action_just_released(&"jump") and velocity.y < 0.0 and not _jump_cut_used:
		velocity.y *= JUMP_CUT_MULT
		_jump_cut_used = true

	# Half-step vertical gravity integration
	var pre_gravity: float = _current_gravity(jump_held, on_floor_now)
	velocity.y = minf(velocity.y + 0.5 * pre_gravity * delta, MAX_FALL_SPEED)

	if velocity.y < 0.0:
		_try_ceiling_corner_correction(delta)

	var pre_fall_speed: float = velocity.y
	move_and_slide()

	if is_on_floor():
		if not _was_on_floor and pre_fall_speed > 80.0:
			_visual_scale = Vector2(1.22, 0.80)
			landed.emit(pre_fall_speed)
		if _recording:
			_record_ticks += 1
			recorded_jump_samples.append({
				"t": _record_ticks * delta,
				"y": global_position.y - _record_origin_y,
			})
			_recording = false
	else:
		if is_on_ceiling() and velocity.y <= 0.0:
			velocity.y = 0.0
		var post_gravity: float = _current_gravity(jump_held, false)
		velocity.y = minf(velocity.y + 0.5 * post_gravity * delta, MAX_FALL_SPEED)
		if _recording:
			_record_ticks += 1
			recorded_jump_samples.append({
				"t": _record_ticks * delta,
				"y": global_position.y - _record_origin_y,
			})

	_was_on_floor = is_on_floor()
	_update_visual_squash(delta)


func _update_combat_timers(delta: float) -> void:
	if _pulse_cooldown_timer > 0.0:
		_pulse_cooldown_timer = maxf(_pulse_cooldown_timer - delta, 0.0)
	if _pulse_active_timer > 0.0:
		_pulse_active_timer -= delta
		if _pulse_active_timer <= 0.0 and pulse_area != null:
			pulse_area.monitoring = false
			pulse_area.visible = false
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - delta, 0.0)
		visual_root.modulate.a = 0.45 if int(_invuln_timer * 18.0) % 2 == 0 else 1.0
	else:
		visual_root.modulate.a = 1.0


func _fire_lantern_pulse() -> void:
	_pulse_cooldown_timer = PULSE_COOLDOWN
	_pulse_active_timer = PULSE_DURATION
	if pulse_area != null:
		pulse_area.position = Vector2(_facing * 26.0, -10.0 if is_crouching else -16.0)
		pulse_area.scale.x = _facing
		pulse_area.visible = true
		pulse_area.monitoring = true
	pulse_fired.emit()


func _on_pulse_area_entered(area: Area2D) -> void:
	var owner_node: Node = area.get_parent()
	if owner_node != null and owner_node.has_method("on_lantern_pulse"):
		owner_node.call("on_lantern_pulse", _facing)


func bounce_from_stomp() -> void:
	var held: bool = Input.is_action_pressed(&"jump")
	velocity.y = STOMP_HIGH_BOUNCE_VELOCITY if held else STOMP_BOUNCE_VELOCITY
	_jump_cut_used = false
	_air_jumps_left = 1 if allow_double_jump else 0
	_visual_scale = Vector2(0.82, 1.22)


func take_damage(amount: int = 1, source_x: float = 0.0, lethal_pit: bool = false) -> void:
	if _dead_locked:
		return
	if not lethal_pit and _invuln_timer > 0.0:
		return

	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("is_level_running")):
		var outcome: StringName = gm.call("apply_damage", amount, lethal_pit)
		match outcome:
			&"damaged":
				_invuln_timer = INVULN_DURATION
				var kb_dir: float = signf(global_position.x - source_x)
				if kb_dir == 0.0:
					kb_dir = -_facing
				velocity = Vector2(kb_dir * 220.0, -260.0)
				damaged.emit(amount)
			&"respawn":
				_invuln_timer = INVULN_DURATION
				respawn_requested.emit()
				died.emit()
			&"game_over":
				_dead_locked = true
				velocity = Vector2.ZERO
				died.emit()
	else:
		# Standalone prototype/test fallback
		died.emit()


func kill() -> void:
	take_damage(1, global_position.x, true)


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func _set_crouching(active: bool) -> void:
	if is_crouching == active:
		return
	is_crouching = active
	_apply_crouch_shape(active)


func _apply_crouch_shape(crouched: bool) -> void:
	if collision_shape == null:
		return
	var cap: CapsuleShape2D = collision_shape.shape as CapsuleShape2D
	if cap == null:
		return
	if crouched:
		cap.height = CROUCH_HEIGHT
		collision_shape.position.y = -CROUCH_HEIGHT * 0.5
	else:
		cap.height = STAND_HEIGHT
		collision_shape.position.y = -STAND_HEIGHT * 0.5


func _can_stand_up() -> bool:
	if not is_crouching:
		return true
	var clearance: float = STAND_HEIGHT - CROUCH_HEIGHT
	return not test_move(global_transform, Vector2(0.0, -clearance))


func _execute_ground_jump(jump_held: bool) -> void:
	velocity.y = JUMP_VELOCITY
	_last_press_tick = -1000000
	_last_ground_tick = -1000000
	_jump_cut_used = false
	if not jump_held:
		velocity.y *= JUMP_CUT_MULT
		_jump_cut_used = true
	_visual_scale = Vector2(0.80, 1.24)
	if debug_record_jump:
		_recording = true
		_record_origin_y = global_position.y
		_record_ticks = 0
		recorded_jump_samples = [{"t": 0.0, "y": 0.0}]
	jumped.emit(false)


func _execute_air_jump() -> void:
	velocity.y = AIR_JUMP_VELOCITY
	_air_jumps_left -= 1
	_last_press_tick = -1000000
	_jump_cut_used = false
	_visual_scale = Vector2(0.82, 1.20)
	jumped.emit(true)


func _current_gravity(jump_held: bool, on_floor_now: bool) -> float:
	if on_floor_now and velocity.y >= 0.0:
		return RISE_GRAVITY
	var g: float = FALL_GRAVITY if velocity.y > 0.0 else RISE_GRAVITY
	if enable_apex_hang and jump_held and absf(velocity.y) < APEX_HANG_THRESHOLD:
		g *= APEX_HANG_MULT
	return g


func _try_ceiling_corner_correction(delta: float) -> void:
	var step: Vector2 = Vector2(0.0, velocity.y * delta)
	if not test_move(global_transform, step):
		return
	for offset: int in range(1, CORNER_CORRECTION_PX + 1):
		for side: float in [-1.0, 1.0]:
			var shifted: Transform2D = global_transform.translated(Vector2(side * float(offset), 0.0))
			if not test_move(shifted, step):
				global_position.x += side * float(offset)
				return


func _update_visual_squash(delta: float) -> void:
	var target: Vector2 = Vector2(1.18, 0.54) if is_crouching else Vector2.ONE
	var weight: float = 1.0 - exp(-18.0 * delta)
	_visual_scale = _visual_scale.lerp(target, weight)
	visual_root.scale = Vector2(_facing * _visual_scale.x, _visual_scale.y)


func get_facing() -> float:
	return _facing


func respawn_at(target_pos: Vector2) -> void:
	_dead_locked = false
	velocity = Vector2.ZERO
	global_position = target_pos
	_set_crouching(false)
	_last_ground_tick = -1000000
	_last_press_tick = -1000000
	_air_jumps_left = 1 if allow_double_jump else 0
	_jump_cut_used = false
	_visual_scale = Vector2(0.85, 1.15)
	_flash_respawn()


func _flash_respawn() -> void:
	if visual_root == null:
		return
	visual_root.modulate = Color(1.0, 0.45, 0.45, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "modulate", Color.WHITE, 0.22)
