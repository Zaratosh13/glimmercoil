extends Node2D
## Playable Milestone 2 Prototype Arena.
## Tests Pip's movement, crouch, variable jump, coyote/buffer, ceiling corner correction,
## rolling balls, burst gunner (jump low / crouch high), move-and-stay platforms,
## crumbling ledges, spikes, pit death, level exit door, and FollowCamera.

const ARENA_BOUNDS: Rect2i = Rect2i(0, 0, 2880, 960)

@onready var player: Player = $Player
@onready var camera: FollowCamera = $FollowCamera
@onready var spawn_point: Marker2D = $SpawnPoint
@onready var status_label: Label = $HUD/Panel/StatusLabel
@onready var banner_label: Label = $HUD/ClearBanner
@onready var kill_zone: Area2D = $KillZone
@onready var level_door: LevelDoor = $LevelDoor

var _double_jump_toggle_cooldown: float = 0.0
var _deaths: int = 0
var _clears: int = 0
var _respawning: bool = false
var _level_cleared: bool = false


func _ready() -> void:
	camera.set_bounds(ARENA_BOUNDS)
	camera.snap_to_target()
	banner_label.visible = false
	kill_zone.body_entered.connect(_on_kill_zone_body_entered)
	player.died.connect(_on_player_died)
	level_door.entered.connect(_on_level_door_entered)
	for hazard: Node in get_tree().get_nodes_in_group("hazards"):
		if hazard is HazardSpikes:
			(hazard as HazardSpikes).player_hit.connect(_on_hazard_player_hit)
	_update_hud()


func _process(delta: float) -> void:
	if _double_jump_toggle_cooldown > 0.0:
		_double_jump_toggle_cooldown -= delta

	if Input.is_action_just_pressed(&"toggle_double_jump") and _double_jump_toggle_cooldown <= 0.0:
		player.allow_double_jump = not player.allow_double_jump
		_double_jump_toggle_cooldown = 0.15

	if Input.is_action_just_pressed(&"reset_position"):
		_respawn_player(false)

	_update_hud()


func _on_kill_zone_body_entered(body: Node2D) -> void:
	if body == player:
		player.kill()


func _on_hazard_player_hit(hit_player: Player) -> void:
	if hit_player == player:
		player.kill()


func _on_player_died() -> void:
	if _respawning or _level_cleared:
		return
	_respawning = true
	_respawn_player(true)
	_respawning = false


func _on_level_door_entered(_entering_player: Player) -> void:
	if _level_cleared:
		return
	_level_cleared = true
	_clears += 1
	banner_label.text = "LEVEL DOOR REACHED! (Clears: %d)  —  Press [R] to play again" % _clears
	banner_label.visible = true


func _respawn_player(count_death: bool) -> void:
	if count_death:
		_deaths += 1
	_level_cleared = false
	banner_label.visible = false
	level_door.reset_door()
	for child: Node in get_children():
		if child is HazardProjectile:
			child.queue_free()
	player.respawn_at(spawn_point.global_position)
	camera.snap_to_target()


func _update_hud() -> void:
	var dj_text: String = "ON" if player.allow_double_jump else "OFF"
	var stance_text: String = "CROUCH" if player.is_crouching else ("FLOOR" if player.is_on_floor() else "AIR")
	status_label.text = (
		"Glimmercoil Prototype  |  FPS: %d  |  Deaths: %d  |  Clears: %d  |  Stance: %s\n"
		+ "Move: A/D or Arrows  |  Jump: Space / Z / Pad A  |  Crouch: S / Down  |  Double Jump [T]: %s  |  Reset: [R]\n"
		+ "Pos: (%.0f, %.0f)  |  Vel: (%.0f, %.0f)  |  Gunner Sightline: Amber = Crouch, Red = Jump"
	) % [
		Engine.get_frames_per_second(),
		_deaths,
		_clears,
		stance_text,
		dj_text,
		player.global_position.x,
		player.global_position.y,
		player.velocity.x,
		player.velocity.y,
	]
