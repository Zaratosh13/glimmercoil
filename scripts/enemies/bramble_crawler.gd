class_name BrambleCrawler
extends CharacterBody2D
## Ground patrol enemy: walks back and forth across platforms, turning at walls
## and ledge edges. Vulnerable to Lantern Stomp and Lantern Pulse.

signal defeated

@export var patrol_speed: float = 78.0
@export var start_direction: float = 1.0
@export var hp: int = 1
@export var use_patrol_bounds: bool = false
@export var patrol_min_x: float = 0.0
@export var patrol_max_x: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var floor_ray: RayCast2D = $FloorRay
@onready var stomp_zone: Area2D = $StompZone
@onready var attack_hitbox: Area2D = $AttackHitbox

var _dir: float = 1.0
var _dead: bool = false


func _ready() -> void:
	_dir = signf(start_direction) if start_direction != 0.0 else 1.0
	_sync_facing()
	stomp_zone.body_entered.connect(_on_stomp_zone_entered)
	attack_hitbox.body_entered.connect(_on_attack_hitbox_entered)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if not is_on_floor():
		velocity.y = minf(velocity.y + 1800.0 * delta, 650.0)
	else:
		velocity.y = 0.0

	velocity.x = _dir * patrol_speed
	move_and_slide()

	if floor_ray != null:
		floor_ray.force_raycast_update()

	var hit_bound: bool = false
	if use_patrol_bounds:
		if (_dir < 0.0 and global_position.x <= patrol_min_x) or (_dir > 0.0 and global_position.x >= patrol_max_x):
			global_position.x = clampf(global_position.x, patrol_min_x, patrol_max_x)
			hit_bound = true

	if hit_bound or is_on_wall() or (is_on_floor() and not floor_ray.is_colliding()):
		_dir = -_dir
		_sync_facing()


func _sync_facing() -> void:
	if visual_root != null:
		visual_root.scale.x = _dir
	if floor_ray != null:
		floor_ray.position.x = _dir * 14.0
		floor_ray.force_raycast_update()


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
