class_name HazardProjectile
extends Area2D
## Readable enemy projectile calibrated to Pip's jump/crouch counterplay.

signal player_hit(player: Player)

@export var speed: float = 250.0
@export var max_distance: float = 560.0

var direction: Vector2 = Vector2.LEFT
var _traveled: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3  # world (1) + player (2)
	monitoring = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	var step: float = speed * delta
	position += direction.normalized() * step
	_traveled += step
	if _traveled >= max_distance:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		var hit_player: Player = body as Player
		player_hit.emit(hit_player)
		hit_player.take_damage(1, global_position.x, false)
		queue_free()
	else:
		# Collided with wall / world geometry
		queue_free()
