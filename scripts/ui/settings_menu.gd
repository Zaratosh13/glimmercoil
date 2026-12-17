extends Control
## Settings menu: Audio (Master/Music/SFX), Display (Mode, VSync, Screen Shake),
## and Controls (Keyboard + Gamepad rebinding, Deadzone, Reset Defaults).
## Works both standalone from MainMenu and embedded inside PauseMenu.

signal closed

@onready var master_slider: HSlider = %MasterSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var sfx_slider: HSlider = %SFXSlider
@onready var master_val: Label = %MasterValue
@onready var music_val: Label = %MusicValue
@onready var sfx_val: Label = %SFXValue

@onready var display_mode_btn: OptionButton = %DisplayModeOption
@onready var vsync_check: CheckButton = %VSyncCheck
@onready var shake_check: CheckButton = %ShakeCheck
@onready var deadzone_slider: HSlider = %DeadzoneSlider
@onready var deadzone_val: Label = %DeadzoneValue

@onready var bindings_box: VBoxContainer = %BindingsList
@onready var status_label: Label = %SettingsStatus
@onready var reset_btn: Button = %ResetControlsButton
@onready var back_btn: Button = %BackButton

var embedded_mode: bool = false
var _waiting_action: StringName = &""
var _binding_buttons: Dictionary = {}


func _ready() -> void:
	theme = UIThemeFactory.create_theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_display_options()
	_sync_from_save()
	_build_binding_rows()

	master_slider.value_changed.connect(_on_master_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	display_mode_btn.item_selected.connect(_on_display_mode_selected)
	vsync_check.toggled.connect(_on_vsync_toggled)
	shake_check.toggled.connect(_on_shake_toggled)
	deadzone_slider.value_changed.connect(_on_deadzone_changed)
	reset_btn.pressed.connect(_on_reset_defaults_pressed)
	back_btn.pressed.connect(_on_back_pressed)

	focus_default()


func focus_default() -> void:
	if master_slider != null:
		master_slider.grab_focus()


func _populate_display_options() -> void:
	display_mode_btn.clear()
	display_mode_btn.add_item("Windowed", 0)
	display_mode_btn.add_item("Borderless Fullscreen", 1)
	display_mode_btn.add_item("Fullscreen", 2)


func _sync_from_save() -> void:
	var m: float = float(SaveManager.settings.get("master_volume", 0.85))
	var mu: float = float(SaveManager.settings.get("music_volume", 0.70))
	var s: float = float(SaveManager.settings.get("sfx_volume", 0.85))
	var dz: float = float(SaveManager.settings.get("deadzone", 0.20))

	master_slider.set_value_no_signal(m * 100.0)
	music_slider.set_value_no_signal(mu * 100.0)
	sfx_slider.set_value_no_signal(s * 100.0)
	deadzone_slider.set_value_no_signal(dz * 100.0)

	master_val.text = "%d%%" % roundi(m * 100.0)
	music_val.text = "%d%%" % roundi(mu * 100.0)
	sfx_val.text = "%d%%" % roundi(s * 100.0)
	deadzone_val.text = "%d%%" % roundi(dz * 100.0)

	display_mode_btn.selected = clampi(int(SaveManager.settings.get("display_mode", 0)), 0, 2)
	vsync_check.set_pressed_no_signal(bool(SaveManager.settings.get("vsync", true)))
	shake_check.set_pressed_no_signal(bool(SaveManager.settings.get("screen_shake", true)))


func _build_binding_rows() -> void:
	for child: Node in bindings_box.get_children():
		child.queue_free()
	_binding_buttons.clear()

	for action: StringName in InputManager.REBINDABLE_ACTIONS:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var lbl := Label.new()
		lbl.text = String(InputManager.ACTION_LABELS.get(action, String(action)))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(260, 34)
		btn.text = InputManager.get_binding_summary(action)
		btn.pressed.connect(_on_rebind_pressed.bind(action))
		row.add_child(btn)

		bindings_box.add_child(row)
		_binding_buttons[action] = btn


func _refresh_binding_labels() -> void:
	for action: StringName in _binding_buttons.keys():
		var btn: Button = _binding_buttons[action] as Button
		if btn != null:
			btn.text = InputManager.get_binding_summary(action)


func _on_rebind_pressed(action: StringName) -> void:
	_waiting_action = action
	var label_name: String = String(InputManager.ACTION_LABELS.get(action, String(action)))
	status_label.text = "Press a key or controller button for '%s' (Esc to cancel)..." % label_name
	var btn: Button = _binding_buttons.get(action) as Button
	if btn != null:
		btn.text = "[ Waiting for input... ]"


func _input(event: InputEvent) -> void:
	if _waiting_action == &"" or not is_visible_in_tree():
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_waiting_action = &""
		status_label.text = "Rebind cancelled."
		_refresh_binding_labels()
		return
	if InputManager.is_bindable_event(event):
		get_viewport().set_input_as_handled()
		var ok: bool = InputManager.rebind_action(_waiting_action, event)
		if ok:
			status_label.text = "Updated binding for %s." % String(InputManager.ACTION_LABELS.get(_waiting_action, String(_waiting_action)))
		else:
			status_label.text = "Conflict: that key or button is already assigned to another action."
		_waiting_action = &""
		_refresh_binding_labels()


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_action != &"" or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _on_master_changed(val: float) -> void:
	SaveManager.settings["master_volume"] = val / 100.0
	master_val.text = "%d%%" % roundi(val)
	AudioManager.apply_volumes()
	SaveManager.save_settings()


func _on_music_changed(val: float) -> void:
	SaveManager.settings["music_volume"] = val / 100.0
	music_val.text = "%d%%" % roundi(val)
	AudioManager.apply_volumes()
	SaveManager.save_settings()


func _on_sfx_changed(val: float) -> void:
	SaveManager.settings["sfx_volume"] = val / 100.0
	sfx_val.text = "%d%%" % roundi(val)
	AudioManager.apply_volumes()
	SaveManager.save_settings()


func _on_display_mode_selected(index: int) -> void:
	SaveManager.settings["display_mode"] = index
	SaveManager.apply_display_settings()
	SaveManager.save_settings()


func _on_vsync_toggled(enabled: bool) -> void:
	SaveManager.settings["vsync"] = enabled
	SaveManager.apply_display_settings()
	SaveManager.save_settings()


func _on_shake_toggled(enabled: bool) -> void:
	SaveManager.settings["screen_shake"] = enabled
	SaveManager.save_settings()


func _on_deadzone_changed(val: float) -> void:
	InputManager.apply_deadzone(val / 100.0)
	deadzone_val.text = "%d%%" % roundi(val)
	SaveManager.save_settings()


func _on_reset_defaults_pressed() -> void:
	_waiting_action = &""
	SaveManager.reset_settings_to_defaults()
	AudioManager.apply_volumes()
	InputManager.reset_to_defaults()
	_sync_from_save()
	_refresh_binding_labels()
	status_label.text = "User settings reset to defaults (campaign progress preserved)."


func _on_back_pressed() -> void:
	_waiting_action = &""
	SaveManager.save_settings()
	if embedded_mode:
		visible = false
		closed.emit()
	else:
		GameManager.go_to_main_menu()
