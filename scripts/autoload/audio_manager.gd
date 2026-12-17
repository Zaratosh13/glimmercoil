extends Node
## Manages Master, Music, and SFX buses cleanly with safe fallbacks before
## final audio assets are added in Milestone 5.

var _music_player: AudioStreamPlayer


func _ready() -> void:
	_ensure_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	add_child(_music_player)
	apply_volumes()


func _ensure_buses() -> void:
	for bus_name: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func apply_volumes() -> void:
	_set_bus_linear(&"Master", float(SaveManager.settings.get("master_volume", 0.85)))
	_set_bus_linear(&"Music", float(SaveManager.settings.get("music_volume", 0.70)))
	_set_bus_linear(&"SFX", float(SaveManager.settings.get("sfx_volume", 0.85)))


func _set_bus_linear(bus_name: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.001)))


func play_music(stream: AudioStream) -> void:
	if stream == null:
		_music_player.stop()
		return
	if _music_player.stream == stream and _music_player.playing:
		return
	_music_player.stream = stream
	_music_player.play()
