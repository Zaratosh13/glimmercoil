class_name LevelController
extends Node2D
## Shared level controller for campaign levels (Level 1..N).
## Wires SpawnPoint, BeaconShrine checkpoints, KillZone, LevelDoor,
## FollowCamera bounds, and GameplayHUD.

@export var level_bounds: Rect2i = Rect2i(0, 0, 3200, 960)

@onready var player: Player = $Player
@onready var camera: FollowCamera = $FollowCamera
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var kill_zone: Area2D = $KillZone
@onready var level_door: LevelDoor = $LevelDoor

var _shake_trauma: float = 0.0
var _gm: Node
var _save: Node


func _ready() -> void:
	_gm = get_node_or_null("/root/GameManager")
	_save = get_node_or_null("/root/SaveManager")
	if _gm != null and _gm.get("current_level") != null:
		var lvl: LevelData = _gm.get("current_level") as LevelData
		player.allow_double_jump = lvl.allow_double_jump
	if _gm != null:
		_gm.call("set_default_spawn", spawn_point.global_position)

	camera.set_bounds(level_bounds)
	camera.snap_to_target()

	player.respawn_requested.connect(_on_player_respawn_requested)
	player.damaged.connect(_on_player_damaged)
	kill_zone.body_entered.connect(_on_kill_zone_body_entered)
	level_door.entered.connect(_on_level_door_entered)


func _process(delta: float) -> void:
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(_shake_trauma - 2.4 * delta, 0.0)
		var mag: float = _shake_trauma * _shake_trauma * 8.0
		camera.shake_offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
	else:
		camera.shake_offset = Vector2.ZERO


func _on_player_damaged(_amount: int) -> void:
	var shake_on: bool = true
	if _save != null:
		var s: Dictionary = _save.get("settings") as Dictionary
		shake_on = bool(s.get("screen_shake", true))
	if shake_on:
		_shake_trauma = minf(_shake_trauma + 0.65, 1.0)


func _on_player_respawn_requested() -> void:
	var target: Vector2 = Vector2.ZERO
	if _gm != null:
		target = _gm.get("active_checkpoint_pos")
	if target == Vector2.ZERO:
		target = spawn_point.global_position
	player.respawn_at(target)
	camera.snap_to_target()


func _on_kill_zone_body_entered(body: Node2D) -> void:
	if body == player:
		player.take_damage(1, player.global_position.x, true)


func _on_level_door_entered(_entering_player: Player) -> void:
	if _gm != null:
		_gm.call("complete_current_level")
