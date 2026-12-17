extends SceneTree
## Headless UI layout & focus verification across desktop aspect ratios.

const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 720),
	Vector2i(1280, 960),
]

const MENUS: Array[String] = [
	"res://scenes/ui/main_menu.tscn",
	"res://scenes/ui/level_select.tscn",
	"res://scenes/ui/settings_menu.tscn",
	"res://scenes/ui/victory_screen.tscn",
]


func _initialize() -> void:
	await process_frame
	var failed: int = 0
	var checked: int = 0

	for menu_path: String in MENUS:
		for sz: Vector2i in SIZES:
			var vp := SubViewport.new()
			vp.size = sz
			root.add_child(vp)

			var packed := load(menu_path) as PackedScene
			var ui := packed.instantiate() as Control
			vp.add_child(ui)
			await process_frame
			await process_frame

			var screen := Rect2(Vector2.ZERO, Vector2(sz))
			for node: Node in ui.find_children("*", "Control", true, false):
				var c: Control = node as Control
				if not c.is_visible_in_tree():
					continue
				# Skip children inside ScrollContainer (intended to scroll)
				if _inside_scroll(c):
					continue
				checked += 1
				if not screen.encloses(c.get_global_rect()):
					failed += 1
					push_error("OFFSCREEN %s @ %s: %s -> %s" % [menu_path, sz, ui.get_path_to(c), c.get_global_rect()])

			if vp.gui_get_focus_owner() == null:
				failed += 1
				push_error("NO FOCUS %s @ %s (gamepad navigation broken)" % [menu_path, sz])

			vp.free()
			await process_frame

	print("UI layout checked %d controls across %d menus: %d failed" % [checked, MENUS.size(), failed])
	quit(1 if failed > 0 else 0)


func _inside_scroll(c: Control) -> bool:
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
