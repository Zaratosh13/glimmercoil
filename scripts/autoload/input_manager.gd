extends Node
## Manages configurable keyboard (physical keycodes) and gamepad bindings,
## analog deadzone, conflict checks, and settings persistence.

signal controls_changed

const REBINDABLE_ACTIONS: Array[StringName] = [
	&"move_left",
	&"move_right",
	&"move_down",
	&"jump",
	&"attack",
	&"pause",
]

const ACTION_LABELS: Dictionary = {
	&"move_left": "Move Left",
	&"move_right": "Move Right",
	&"move_down": "Crouch / Down",
	&"jump": "Jump",
	&"attack": "Lantern Pulse",
	&"pause": "Pause Menu",
}


func _ready() -> void:
	load_bindings()
	apply_deadzone(float(SaveManager.settings.get("deadzone", 0.20)))


func is_bindable_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		return k.pressed and not k.echo and k.keycode != KEY_ESCAPE
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > 0.55
	return false


func rebind_action(action: StringName, captured: InputEvent) -> bool:
	if action not in REBINDABLE_ACTIONS:
		return false
	var binding: InputEvent = _normalize_binding(captured)
	# Reject conflicts with another rebindable gameplay action
	for other: StringName in REBINDABLE_ACTIONS:
		if other != action and _action_has_exact_event(other, binding):
			return false

	# Replace only the matching device class (keep gamepad when rebinding key & vice versa)
	for old: InputEvent in InputMap.action_get_events(action):
		if _same_device_family(old, binding):
			InputMap.action_erase_event(action, old)
	InputMap.action_add_event(action, binding)
	save_bindings()
	controls_changed.emit()
	return true


func reset_to_defaults() -> void:
	InputMap.load_from_project_settings()
	SaveManager.settings["deadzone"] = 0.20
	apply_deadzone(0.20)
	var cfg := ConfigFile.new()
	cfg.load(SaveManager.settings_path)
	if cfg.has_section("input"):
		cfg.erase_section("input")
	cfg.save(SaveManager.settings_path)
	SaveManager.save_settings()
	controls_changed.emit()


func apply_deadzone(deadzone: float) -> void:
	var dz: float = clampf(deadzone, 0.05, 0.50)
	SaveManager.settings["deadzone"] = dz
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		if InputMap.has_action(action):
			InputMap.action_set_deadzone(action, dz)


func get_binding_summary(action: StringName) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			var code: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
			parts.append(OS.get_keycode_string(code))
		elif ev is InputEventJoypadButton:
			parts.append("Pad Btn %d" % (ev as InputEventJoypadButton).button_index)
		elif ev is InputEventJoypadMotion:
			var m: InputEventJoypadMotion = ev as InputEventJoypadMotion
			parts.append("Pad Axis %d (%s)" % [m.axis, "+" if m.axis_value > 0.0 else "-"])
	return ", ".join(parts) if not parts.is_empty() else "Unbound"


func save_bindings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SaveManager.settings_path)
	for action: StringName in REBINDABLE_ACTIONS:
		var encoded: Array[Dictionary] = []
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var k: InputEventKey = ev as InputEventKey
				encoded.append({
					"type": "key",
					"physical": int(k.physical_keycode),
					"keycode": int(k.keycode),
				})
			elif ev is InputEventJoypadButton:
				encoded.append({
					"type": "joy_btn",
					"button": int((ev as InputEventJoypadButton).button_index),
				})
			elif ev is InputEventJoypadMotion:
				var m: InputEventJoypadMotion = ev as InputEventJoypadMotion
				encoded.append({
					"type": "joy_axis",
					"axis": int(m.axis),
					"value": signf(m.axis_value),
				})
		cfg.set_value("input", String(action), encoded)
	cfg.save(SaveManager.settings_path)


func load_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SaveManager.settings_path) != OK:
		return
	if not cfg.has_section("input"):
		return
	for action: StringName in REBINDABLE_ACTIONS:
		var key: String = String(action)
		if not cfg.has_section_key("input", key):
			continue
		var raw_list: Variant = cfg.get_value("input", key, [])
		if not (raw_list is Array) or (raw_list as Array).is_empty():
			continue
		InputMap.action_erase_events(action)
		for item: Variant in raw_list:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item as Dictionary
			match str(d.get("type", "")):
				"key":
					var k := InputEventKey.new()
					k.physical_keycode = int(d.get("physical", 0)) as Key
					k.keycode = int(d.get("keycode", 0)) as Key
					InputMap.action_add_event(action, k)
				"joy_btn":
					var jb := InputEventJoypadButton.new()
					jb.button_index = int(d.get("button", 0)) as JoyButton
					jb.device = -1
					InputMap.action_add_event(action, jb)
				"joy_axis":
					var jm := InputEventJoypadMotion.new()
					jm.axis = int(d.get("axis", 0)) as JoyAxis
					jm.axis_value = float(d.get("value", 1.0))
					jm.device = -1
					InputMap.action_add_event(action, jm)


func _normalize_binding(e: InputEvent) -> InputEvent:
	if e is InputEventKey:
		var src: InputEventKey = e as InputEventKey
		var k := InputEventKey.new()
		k.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
		return k
	var dup: InputEvent = e.duplicate() as InputEvent
	if dup is InputEventJoypadButton:
		(dup as InputEventJoypadButton).device = -1
	elif dup is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = dup as InputEventJoypadMotion
		jm.device = -1
		jm.axis_value = signf(jm.axis_value)
	return dup


func _same_device_family(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return true
	var a_joy: bool = a is InputEventJoypadButton or a is InputEventJoypadMotion
	var b_joy: bool = b is InputEventJoypadButton or b is InputEventJoypadMotion
	return a_joy and b_joy


func _action_has_exact_event(action: StringName, binding: InputEvent) -> bool:
	for existing: InputEvent in InputMap.action_get_events(action):
		if existing is InputEventKey and binding is InputEventKey:
			var ek: InputEventKey = existing as InputEventKey
			var bk: InputEventKey = binding as InputEventKey
			var e_code: Key = ek.physical_keycode if ek.physical_keycode != KEY_NONE else ek.keycode
			var b_code: Key = bk.physical_keycode if bk.physical_keycode != KEY_NONE else bk.keycode
			if e_code != KEY_NONE and e_code == b_code:
				return true
		elif existing.is_match(binding, true):
			return true
	return false
