class_name CrumblingPlatform
extends StaticBody2D
## Reusable crumbling ledge: shakes with a clear visual telegraph when Pip
## lands on top, drops out after `collapse_delay`, then respawns cleanly.

@export var size: Vector2 = Vector2(96.0, 20.0)
@export var collapse_delay: float = 0.60
@export var respawn_delay: float = 2.20
@export var platform_color: Color = Color(0.62, 0.50, 0.36, 1.0)
@export var warning_color: Color = Color(0.92, 0.55, 0.25, 1.0)

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Polygon2D = $Visual
@onready var trigger_area: Area2D = $StepTrigger
@onready var trigger_shape: CollisionShape2D = $StepTrigger/CollisionShape2D

enum State { READY, SHAKING, COLLAPSED }
var _state: State = State.READY
var _timer: float = 0.0
var _visual_origin: Vector2 = Vector2.ZERO


func _ready() -> void:
	collision_layer = 1
	_apply_dimensions()
	_visual_origin = visual.position
	trigger_area.body_entered.connect(_on_step_trigger_entered)


func _apply_dimensions() -> void:
	var hw: float = size.x * 0.5
	var hh: float = size.y * 0.5
	if collision_shape.shape is RectangleShape2D:
		(collision_shape.shape as RectangleShape2D).size = size
	visual.color = platform_color
	visual.polygon = PackedVector2Array([
		Vector2(-hw, -hh),
		Vector2(hw, -hh),
		Vector2(hw, hh),
		Vector2(-hw, hh),
	])
	if trigger_shape.shape is RectangleShape2D:
		(trigger_shape.shape as RectangleShape2D).size = Vector2(size.x - 4.0, 8.0)
		trigger_shape.position = Vector2(0.0, -hh - 4.0)


func _on_step_trigger_entered(body: Node2D) -> void:
	_try_start_collapse(body)


func _try_start_collapse(body: Node2D) -> void:
	if _state != State.READY:
		return
	if body is Player and (body as Player).velocity.y >= -10.0:
		_state = State.SHAKING
		_timer = collapse_delay
		visual.color = warning_color


func _process(delta: float) -> void:
	match _state:
		State.READY:
			for body: Node2D in trigger_area.get_overlapping_bodies():
				_try_start_collapse(body)
				if _state != State.READY:
					break
		State.SHAKING:
			_timer -= delta
			visual.position = _visual_origin + Vector2(randf_range(-2.5, 2.5), randf_range(-1.0, 1.0))
			if _timer <= 0.0:
				_collapse()
		State.COLLAPSED:
			_timer -= delta
			if _timer <= 0.0:
				_restore()


func _collapse() -> void:
	_state = State.COLLAPSED
	_timer = respawn_delay
	collision_shape.set_deferred(&"disabled", true)
	visual.position = _visual_origin
	visual.visible = false


func _restore() -> void:
	_state = State.READY
	collision_shape.set_deferred(&"disabled", false)
	visual.color = platform_color
	visual.position = _visual_origin
	visual.visible = true
