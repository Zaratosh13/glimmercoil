class_name RollingBall
extends Area2D
## Rolling iron sphere hazard that rolls along a platform span and resets cleanly
## (or ping-pongs) so players time jumps over incoming balls.

signal player_hit(player: Player)

@export var roll_speed: float = 155.0
@export var travel_distance: float = 320.0
@export var direction: float = -1.0
@export var ping_pong: bool = false
@export var radius: float = 14.0

@onready var visual_root: Node2D = $VisualRoot

var _origin: Vector2 = Vector2.ZERO
var _traveled: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	_origin = position
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step: float = roll_speed * delta
	position.x += direction * step
	_traveled += step
	visual_root.rotation += direction * (step / maxf(radius, 1.0))

	if _traveled >= travel_distance:
		_traveled = 0.0
		if ping_pong:
			direction = -direction
		else:
			position = _origin


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var hit_player: Player = body as Player
		player_hit.emit(hit_player)
		hit_player.take_damage(1, global_position.x, false)
