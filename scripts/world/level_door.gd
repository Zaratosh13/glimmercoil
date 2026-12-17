class_name LevelDoor
extends Area2D
## End-of-level Seal Door. Entering it completes the level and triggers
## transition to the next level in CampaignConfig.

signal entered(player: Player)

@export var next_level_label: String = "Next Level"

var _triggered: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)


func reset_door() -> void:
	_triggered = false


func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	if body is Player:
		_triggered = true
		entered.emit(body as Player)
