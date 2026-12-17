class_name UIThemeFactory
extends RefCounted
## Builds a cohesive dark-slate, teal, and amber Theme for Glimmercoil menus & HUD.


static func create_theme() -> Theme:
	var theme := Theme.new()

	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.08, 0.13, 0.17, 0.94)
	panel_sb.border_color = Color(0.24, 0.56, 0.52, 0.85)
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(8)
	panel_sb.set_content_margin_all(18)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.13, 0.22, 0.27, 1.0)
	btn_normal.border_color = Color(0.28, 0.54, 0.50, 0.9)
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(6)
	btn_normal.set_content_margin_all(10)

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.18, 0.34, 0.38, 1.0)
	btn_hover.border_color = Color(0.95, 0.68, 0.24, 1.0)

	var btn_focus := btn_normal.duplicate() as StyleBoxFlat
	btn_focus.bg_color = Color(0.19, 0.32, 0.36, 1.0)
	btn_focus.border_color = Color(1.0, 0.78, 0.28, 1.0)
	btn_focus.set_border_width_all(3)

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.90, 0.60, 0.18, 1.0)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.10, 0.14, 0.17, 0.6)
	btn_disabled.border_color = Color(0.22, 0.28, 0.32, 0.5)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)

	theme.set_color("font_color", "Button", Color(0.94, 0.96, 0.94, 1.0))
	theme.set_color("font_focus_color", "Button", Color(1.0, 0.90, 0.55, 1.0))
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.94, 0.70, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.60, 0.62, 0.8))
	theme.set_color("font_color", "Label", Color(0.92, 0.95, 0.93, 1.0))

	return theme
