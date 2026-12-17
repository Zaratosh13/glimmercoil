class_name MoonCore
extends Area2D
## Rare optional bonus relic (1 per level) placed on higher-skill side paths.

signal collected

var _collected: bool = false
var _t: float = 0.0

@onready var visual: Polygon2D = $Visual


func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta * 2.4
	visual.rotation += delta * 1.2
	visual.scale = Vector2.ONE * (1.0 + sin(_t) * 0.08)


func _on_body_entered(body: Node2D) -> void:
	if _collected or not (body is Player):
		return
	_collected = true
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("is_level_running")):
		gm.call("collect_moon_core")
	collected.emit()
	queue_free()
