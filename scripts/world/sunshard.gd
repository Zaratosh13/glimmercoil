class_name Sunshard
extends Area2D
## Standard collectible shard that increments the level shard counter.

signal collected(value: int)

@export var value: int = 1

@onready var visual: Polygon2D = $Visual

var _collected: bool = false
var _base_y: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	_base_y = visual.position.y
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta * 3.0
	visual.position.y = _base_y + sin(_t) * 3.0


func _on_body_entered(body: Node2D) -> void:
	if _collected or not (body is Player):
		return
	_collected = true
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("is_level_running")):
		gm.call("add_shard", value)
	collected.emit(value)
	queue_free()
