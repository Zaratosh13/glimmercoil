class_name SporeHopper
extends CharacterBody2D
## Leaping enemy: idles briefly, telegraphs with an amber squash glow, then hops
## toward Pip when within detection range. Vulnerable to Stomp and Lantern Pulse.

signal defeated

@export var detection_range: float = 240.0
@export var hop_speed_x: float = 155.0
@export var hop_velocity_y: float = -410.0
@export var hp: int = 1
@export var use_patrol_bounds: bool = false
@export var patrol_min_x: float = 0.0
@export var patrol_max_x: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var cap: Polygon2D = $VisualRoot/Cap
@onready var stomp_zone: Area2D = $StompZone
@onready var attack_hitbox: Area2D = $AttackHitbox

enum State { IDLE, TELEGRAPH, AIRBORNE }

var _state: State = State.IDLE
var _timer: float = 0.9
var _dead: bool = false
var _cap_base_color: Color


func _ready() -> void:
	_cap_base_color = cap.color
	stomp_zone.body_entered.connect(_on_stomp_zone_entered)
	attack_hitbox.body_entered.connect(_on_attack_hitbox_entered)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if not is_on_floor():
		velocity.y = minf(velocity.y + 1500.0 * delta, 620.0)
	else:
		velocity.y = 0.0
		if _state == State.AIRBORNE:
			_state = State.IDLE
			_timer = 1.0
			velocity.x = 0.0
			visual_root.scale = Vector2.ONE

	match _state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
			cap.color = _cap_base_color
			_timer -= delta
			if _timer <= 0.0 and _find_player() != null:
				_state = State.TELEGRAPH
				_timer = 0.35
		State.TELEGRAPH:
			cap.color = Color(0.98, 0.72, 0.24, 1.0)
			visual_root.scale = Vector2(1.22, 0.74)
			_timer -= delta
			if _timer <= 0.0:
				_launch_hop()
		State.AIRBORNE:
			cap.color = _cap_base_color
			visual_root.scale = Vector2(0.86, 1.18)

	move_and_slide()
	if use_patrol_bounds:
		if global_position.x < patrol_min_x:
			global_position.x = patrol_min_x
			velocity.x = maxf(velocity.x, 0.0)
		elif global_position.x > patrol_max_x:
			global_position.x = patrol_max_x
			velocity.x = minf(velocity.x, 0.0)


func _launch_hop() -> void:
	var p: Player = _find_player()
	var dir: float = signf(p.global_position.x - global_position.x) if p != null else -1.0
	if dir == 0.0:
		dir = 1.0
	var vx: float = dir * hop_speed_x
	if use_patrol_bounds:
		var hop_air_time: float = maxf(2.0 * absf(hop_velocity_y) / 1500.0, 0.1)
		var target_x: float = clampf(global_position.x + vx * hop_air_time, patrol_min_x, patrol_max_x)
		vx = (target_x - global_position.x) / hop_air_time
	velocity = Vector2(vx, hop_velocity_y)
	_state = State.AIRBORNE


func _find_player() -> Player:
	for node: Node in get_tree().get_nodes_in_group("player"):
		if node is Player:
			var p: Player = node as Player
			if global_position.distance_to(p.global_position) <= detection_range:
				return p
	return null


func _on_stomp_zone_entered(body: Node2D) -> void:
	if _dead or not (body is Player):
		return
	var p: Player = body as Player
	if p.velocity.y > 0.0 and p.global_position.y <= global_position.y - 6.0:
		p.bounce_from_stomp()
		_take_hit(1)


func _on_attack_hitbox_entered(body: Node2D) -> void:
	if _dead or not (body is Player):
		return
	var p: Player = body as Player
	if p.velocity.y > 0.0 and p.global_position.y <= global_position.y - 10.0:
		return
	p.take_damage(1, global_position.x, false)


func on_lantern_pulse(_dir_hit: float) -> void:
	_take_hit(1)


func _take_hit(dmg: int) -> void:
	if _dead:
		return
	hp -= dmg
	if hp <= 0:
		_dead = true
		defeated.emit()
		queue_free()
