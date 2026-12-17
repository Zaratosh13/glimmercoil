class_name StoryTrigger
extends Area2D
## Optional future story/cutscene/boss-intro trigger zone.
## Remains completely dormant when event_id is empty so levels stay story-agnostic until Story Phase.

signal triggered(event_id: StringName)

@export var event_id: StringName = &""
@export var one_shot: bool = true

var _fired: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is Player) or event_id == &"":
		return
	if one_shot and _fired:
		return
	_fired = true
	var gm: Node = get_node_or_null("/root/GameManager")
	if gm != null:
		gm.call("trigger_story_event", event_id, {"source": name})
	triggered.emit(event_id)
