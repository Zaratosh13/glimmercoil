class_name BurstGunner
extends Node2D
## Ranged clockwork marksman that watches within detection_range, telegraphs its
## aim line (high = crouch under, low = jump over), then fires a burst of bolts.

signal defeated

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/world/projectile.tscn")

enum AimMode { HIGH_CROUCH, LOW_JUMP, ALTERNATING }

@export var aim_mode: AimMode = AimMode.HIGH_CROUCH
@export var facing_dir: float = -1.0
@export var detection_range: float = 460.0
@export var burst_count: int = 3
@export var shot_interval: float = 0.42
@export var telegraph_duration: float = 0.55
@export var reload_cooldown: float = 1.65
@export var bullet_speed: float = 250.0
@export var hp: int = 2

@onready var visual_root: Node2D = $VisualRoot
@onready var barrel: Node2D = $VisualRoot/Barrel
@onready var muzzle: Marker2D = $VisualRoot/Barrel/Muzzle
@onready var sightline: Line2D = $Sightline
@onready var hurt_zone: Area2D = $HurtZone

enum State { IDLE, TELEGRAPH, FIRING, RELOAD }

var _state: State = State.IDLE
var _timer: float = 0.0
var _shots_left: int = 0
var _burst_index: int = 0
var _current_high: bool = true


func _ready() -> void:
	visual_root.scale.x = -1.0 if facing_dir < 0.0 else 1.0
	_update_aim_height()
	sightline.visible = false
	if hurt_zone != null:
		hurt_zone.body_entered.connect(_on_hurt_zone_entered)


func _physics_process(delta: float) -> void:
	var player: Player = _find_player_in_range()
	match _state:
		State.IDLE:
			sightline.visible = false
			if player != null:
				_update_aim_height()
				_state = State.TELEGRAPH
				_timer = telegraph_duration
				_update_sightline(true)
		State.TELEGRAPH:
			_timer -= delta
			_update_sightline(true)
			if _timer <= 0.0:
				sightline.visible = false
				_state = State.FIRING
				_shots_left = burst_count
				_timer = 0.0
		State.FIRING:
			_timer -= delta
			if _timer <= 0.0 and _shots_left > 0:
				_fire_one_shot()
				_shots_left -= 1
				_timer = shot_interval
			if _shots_left <= 0:
				_burst_index += 1
				_state = State.RELOAD
				_timer = reload_cooldown
		State.RELOAD:
			sightline.visible = false
			_timer -= delta
			if _timer <= 0.0:
				_state = State.IDLE


func _find_player_in_range() -> Player:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for node: Node in players:
		if node is Player:
			var p: Player = node as Player
			var dx: float = p.global_position.x - global_position.x
			var dy: float = absf(p.global_position.y - global_position.y)
			if signf(dx) == signf(facing_dir) and absf(dx) <= detection_range and dy <= 160.0:
				return p
	return null


func _update_aim_height() -> void:
	match aim_mode:
		AimMode.HIGH_CROUCH:
			_current_high = true
		AimMode.LOW_JUMP:
			_current_high = false
		AimMode.ALTERNATING:
			_current_high = (_burst_index % 2) == 0
	# High shot at -22 px (hits standing 30 px Pip, passes over crouched 16 px Pip)
	# Low shot at -8 px (must jump over)
	barrel.position.y = -22.0 if _current_high else -8.0


func _update_sightline(visible_flag: bool) -> void:
	sightline.visible = visible_flag
	if not visible_flag:
		return
	var y_off: float = barrel.position.y
	sightline.points = PackedVector2Array([
		Vector2(facing_dir * 16.0, y_off),
		Vector2(facing_dir * minf(detection_range, 360.0), y_off),
	])
	# Cyan/amber telegraph distinguishes high (crouch) vs low (jump) shots
	sightline.default_color = Color(0.98, 0.72, 0.25, 0.65) if _current_high else Color(0.96, 0.30, 0.28, 0.65)


func _fire_one_shot() -> void:
	var proj := PROJECTILE_SCENE.instantiate() as HazardProjectile
	proj.speed = bullet_speed
	proj.direction = Vector2(facing_dir, 0.0)
	proj.max_distance = detection_range + 80.0
	var parent_node: Node = get_parent() if get_parent() != null else self
	parent_node.add_child(proj)
	proj.global_position = muzzle.global_position


func _on_hurt_zone_entered(body: Node2D) -> void:
	if body is Player:
		var p: Player = body as Player
		if p.velocity.y > 0.0 and p.global_position.y <= global_position.y - 6.0:
			p.bounce_from_stomp()
			_take_hit(1)


func on_lantern_pulse(_dir_hit: float) -> void:
	_take_hit(1)


func _take_hit(dmg: int) -> void:
	hp -= dmg
	if hp <= 0:
		defeated.emit()
		queue_free()
	else:
		visual_root.modulate = Color(1.0, 0.5, 0.5, 1.0)
		var tw: Tween = create_tween()
		tw.tween_property(visual_root, "modulate", Color.WHITE, 0.16)
