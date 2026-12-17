class_name BeaconShrine
extends Area2D
## Checkpoint shrine: ignites when Pip passes through, heals 1 Heart,
## and registers active respawn coordinates with GameManager.

signal activated(checkpoint_id: StringName)

@export var checkpoint_id: StringName = &"cp_1"

@onready var flame: Polygon2D = $Flame
@onready var spawn_marker: Marker2D = $SpawnMarker

var _lit: bool = false


func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	_update_visual()
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if _lit or not (body is Player):
		return
	_lit = true
	_update_visual()
	var pos: Vector2 = spawn_marker.global_position if spawn_marker != null else global_position
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null and bool(gm.get("is_level_running")):
		gm.call("activate_checkpoint", checkpoint_id, pos)
	activated.emit(checkpoint_id)


func _update_visual() -> void:
	if flame != null:
		flame.color = Color(0.35, 0.95, 0.82, 1.0) if _lit else Color(0.30, 0.34, 0.38, 0.5)
		flame.scale = Vector2(1.25, 1.35) if _lit else Vector2(0.8, 0.8)
