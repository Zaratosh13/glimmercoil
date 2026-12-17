class_name HazardSpikes
extends Area2D
## Reusable 2D spike strip hazard. Draws sharp high-contrast spikes across
## `spike_count * SPIKE_WIDTH` pixels and signals player contact immediately.

signal player_hit(player: Player)

const SPIKE_WIDTH: float = 16.0
const SPIKE_HEIGHT: float = 16.0

@export var spike_count: int = 4:
	set(value):
		spike_count = maxi(value, 1)
		if is_node_ready():
			_rebuild_spikes()
@export var spike_color: Color = Color(0.86, 0.25, 0.24, 1.0)
@export var base_color: Color = Color(0.24, 0.16, 0.18, 1.0)

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual_root: Node2D = $VisualRoot


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)
	_rebuild_spikes()


func _rebuild_spikes() -> void:
	var total_width: float = float(spike_count) * SPIKE_WIDTH
	if collision_shape != null:
		var rect := RectangleShape2D.new()
		rect.size = Vector2(maxf(total_width - 4.0, 4.0), SPIKE_HEIGHT - 3.0)
		collision_shape.shape = rect
		collision_shape.position = Vector2(total_width * 0.5, -SPIKE_HEIGHT * 0.5 + 1.5)

	if visual_root == null:
		return
	for child: Node in visual_root.get_children():
		child.queue_free()

	var base_strip := Polygon2D.new()
	base_strip.color = base_color
	base_strip.polygon = PackedVector2Array([
		Vector2(0.0, -3.0),
		Vector2(total_width, -3.0),
		Vector2(total_width, 0.0),
		Vector2(0.0, 0.0),
	])
	visual_root.add_child(base_strip)

	for i: int in range(spike_count):
		var x0: float = float(i) * SPIKE_WIDTH
		var tooth := Polygon2D.new()
		tooth.color = spike_color
		tooth.polygon = PackedVector2Array([
			Vector2(x0 + 1.0, -2.0),
			Vector2(x0 + SPIKE_WIDTH * 0.5, -SPIKE_HEIGHT),
			Vector2(x0 + SPIKE_WIDTH - 1.0, -2.0),
		])
		visual_root.add_child(tooth)


func _physics_process(_delta: float) -> void:
	for body: Node2D in get_overlapping_bodies():
		if body is Player:
			var p: Player = body as Player
			if not p.is_invulnerable():
				_damage_player(p)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		_damage_player(body as Player)


func _damage_player(p: Player) -> void:
	var center_x: float = global_position.x + float(spike_count) * SPIKE_WIDTH * 0.5
	player_hit.emit(p)
	p.take_damage(1, center_x, false)
