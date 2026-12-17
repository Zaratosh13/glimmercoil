class_name MovingPlatform
extends AnimatableBody2D
## Reusable move-and-stay platform using AnimatableBody2D so CharacterBody2D
## inherits rider velocity. Flashes a subtle warning cue 0.35 s before moving.

@export var offset: Vector2 = Vector2(160.0, 0.0)
@export var travel_time: float = 2.2
@export var pause_time: float = 1.2
@export var color: Color = Color(0.55, 0.41, 0.26, 1.0)
@export var warning_color: Color = Color(0.88, 0.72, 0.34, 1.0)
@export var size: Vector2 = Vector2(128.0, 24.0)

var _start_pos: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _visual: Polygon2D


func _ready() -> void:
	sync_to_physics = true
	_start_pos = global_position
	_visual = get_node_or_null("Visual") as Polygon2D
	_build_shape_and_visual()


func _physics_process(delta: float) -> void:
	if travel_time <= 0.0 or offset.is_zero_approx():
		return
	var half_cycle: float = travel_time + pause_time
	var full_cycle: float = half_cycle * 2.0
	_elapsed = fmod(_elapsed + delta, full_cycle)

	var t: float = 0.0
	var warning: bool = false
	if _elapsed < travel_time:
		t = _smoothstep(_elapsed / travel_time)
	elif _elapsed < half_cycle:
		t = 1.0
		warning = (half_cycle - _elapsed) <= 0.35
	elif _elapsed < half_cycle + travel_time:
		t = 1.0 - _smoothstep((_elapsed - half_cycle) / travel_time)
	else:
		t = 0.0
		warning = (full_cycle - _elapsed) <= 0.35

	global_position = _start_pos + offset * t
	if _visual != null:
		_visual.color = warning_color if warning else color


func _smoothstep(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _build_shape_and_visual() -> void:
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null and col.shape is RectangleShape2D:
		(col.shape as RectangleShape2D).size = size
	if _visual != null:
		var hw: float = size.x * 0.5
		var hh: float = size.y * 0.5
		_visual.color = color
		_visual.polygon = PackedVector2Array([
			Vector2(-hw, -hh),
			Vector2(hw, -hh),
			Vector2(hw, hh),
			Vector2(-hw, hh),
		])
