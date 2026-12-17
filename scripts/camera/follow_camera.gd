class_name FollowCamera
extends Camera2D
## Smooth 2D platformer follow camera with deadzone, eased look-ahead,
## level bounds clamping, and additive shake offset hook.

@export var target_path: NodePath
@export var follow_rate: float = 8.0
@export var look_ahead_x: float = 72.0
@export var look_ahead_rate: float = 5.0
@export var deadzone_half_extents: Vector2 = Vector2(40.0, 28.0)

var shake_offset: Vector2 = Vector2.ZERO

var _target: Node2D
var _focus: Vector2 = Vector2.ZERO
var _current_look_ahead: float = 0.0


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	make_current()
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target != null:
		_focus = _target.global_position
		global_position = _focus
		reset_smoothing()


func set_bounds(rect: Rect2i) -> void:
	limit_left = rect.position.x
	limit_top = rect.position.y
	limit_right = rect.position.x + rect.size.x
	limit_bottom = rect.position.y + rect.size.y


func snap_to_target() -> void:
	if _target == null:
		return
	_focus = _target.global_position
	_current_look_ahead = 0.0
	global_position = _focus
	reset_smoothing()


func _physics_process(delta: float) -> void:
	if _target == null:
		return

	var to_target: Vector2 = _target.global_position - _focus
	if absf(to_target.x) > deadzone_half_extents.x:
		_focus.x += (absf(to_target.x) - deadzone_half_extents.x) * signf(to_target.x)
	if absf(to_target.y) > deadzone_half_extents.y:
		_focus.y += (absf(to_target.y) - deadzone_half_extents.y) * signf(to_target.y)

	var desired_ahead: float = 0.0
	if _target.has_method("get_facing"):
		desired_ahead = float(_target.call("get_facing")) * look_ahead_x

	var ahead_t: float = 1.0 - exp(-look_ahead_rate * delta)
	_current_look_ahead = lerpf(_current_look_ahead, desired_ahead, ahead_t)

	var goal: Vector2 = _focus + Vector2(_current_look_ahead, -24.0)
	var follow_t: float = 1.0 - exp(-follow_rate * delta)
	global_position = global_position.lerp(goal, follow_t) + shake_offset
