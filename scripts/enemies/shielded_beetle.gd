class_name ShieldedBeetle
extends CharacterBody2D
## Armored patrol beetle: top spikes hurt Pip on Stomp while upright.
## Hitting it with Lantern Pulse flips it onto its back for 2.2 s, exposing it
## to Lantern Stomp or another Lantern Pulse.

signal defeated

@export var patrol_speed: float = 64.0
@export var start_direction: float = -1.0
@export var hp: int = 2
@export var stun_duration: float = 2.2
@export var use_patrol_bounds: bool = false
@export var patrol_min_x: float = 0.0
@export var patrol_max_x: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var floor_ray: RayCast2D = $FloorRay
@onready var hurt_zone: Area2D = $HurtZone
@onready var attack_hitbox: Area2D = $AttackHitbox

var _dir: float = -1.0
var _flipped: bool = false
var _stun_timer: float = 0.0
var _dead: bool = false


func _ready() -> void:
	_dir = signf(start_direction) if start_direction != 0.0 else -1.0
	_sync_facing()
	hurt_zone.body_entered.connect(_on_hurt_zone_entered)
	attack_hitbox.body_entered.connect(_on_attack_hitbox_entered)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	if not is_on_floor():
		velocity.y = minf(velocity.y + 1800.0 * delta, 650.0)
	else:
		velocity.y = 0.0

	if _flipped:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_stun_timer -= delta
		if _stun_timer <= 0.0:
			_flipped = false
			_sync_facing()
	else:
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
		return

	move_and_slide()


func _sync_facing() -> void:
	if visual_root != null:
		visual_root.scale = Vector2(_dir, -1.0 if _flipped else 1.0)
		visual_root.position.y = -20.0 if _flipped else 0.0
	if floor_ray != null:
		floor_ray.position.x = _dir * 16.0
		floor_ray.force_raycast_update()


func _on_hurt_zone_entered(body: Node2D) -> void:
	if _dead or not (body is Player):
		return
	var p: Player = body as Player
	if p.velocity.y > 0.0 and p.global_position.y <= global_position.y - 6.0:
		if _flipped:
			p.bounce_from_stomp()
			_take_hit(1)
		else:
			# Armored top spikes hurt Pip!
			p.take_damage(1, global_position.x, false)


func _on_attack_hitbox_entered(body: Node2D) -> void:
	if _dead or _flipped or not (body is Player):
		return
	(body as Player).take_damage(1, global_position.x, false)


func on_lantern_pulse(dir_hit: float) -> void:
	if _dead:
		return
	if not _flipped:
		_flipped = true
		_stun_timer = stun_duration
		velocity.x = dir_hit * 120.0
		_sync_facing()
		_take_hit(1)
	else:
		_take_hit(1)


func _take_hit(dmg: int) -> void:
	hp -= dmg
	if hp <= 0:
		_dead = true
		defeated.emit()
		queue_free()
