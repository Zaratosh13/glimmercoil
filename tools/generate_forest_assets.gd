extends SceneTree
## Generates crisp, deterministic original Forest Biome tilemap atlases and light textures:
## - res://assets/tilesets/forest_terrain_atlas.png (384x256, 12x8 grid of 32x32 tiles)
## - res://assets/sprites/lantern_glow.png (128x128 radial falloff light texture)
## - res://resources/tilesets/forest_tileset.tres (shared Forest Biome TileSet)

const TILE := 32
const COLS := 12
const ROWS := 8

func _initialize() -> void:
	_ensure_dir("assets/tilesets")
	_ensure_dir("assets/sprites")
	_ensure_dir("resources/tilesets")

	var atlas_img := Image.create(COLS * TILE, ROWS * TILE, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0, 0, 0, 0))

	# ROW 0-2, COLS 0-3: SUNLIT GLADE WOODLAND TURF & LOAM
	for row_i: int in range(3):
		for col_i: int in range(4):
			_draw_woodland_tile(
				atlas_img, col_i, row_i,
				row_i == 0, row_i == 2, col_i == 0, col_i == 3,
				(col_i == 2) or (row_i == 1 and col_i == 1)
			)

	# ROW 0, COLS 4-6: TIMBER & BRANCH LEDGES
	for c: int in range(4, 7):
		_draw_timber_tile(atlas_img, c, 0, c == 4, c == 6)

	# ROW 0, COLS 7-9: WOODLAND NON-COLLIDING TRIM (meadow turf, wildflowers, fern crown)
	_draw_grass_tuft_tile(atlas_img, 7, 0, false)
	_draw_grass_tuft_tile(atlas_img, 8, 0, true)
	_draw_fern_trim_tile(atlas_img, 9, 0)

	# ROW 4-6, COLS 0-3: MOSSY AQUEDUCT ASHLAR STONE MASONRY
	for r_off: int in range(3):
		for col_i: int in range(4):
			_draw_aqueduct_stone_tile(
				atlas_img, col_i, 4 + r_off,
				r_off == 0, r_off == 2, col_i == 0, col_i == 3,
				(col_i == 2) or (r_off == 1 and col_i == 1)
			)

	# ROW 4, COLS 4-6: AQUEDUCT STONE LINTEL / BRIDGE
	for c: int in range(4, 7):
		_draw_stone_lintel_tile(atlas_img, c, 4, c == 4, c == 6)

	# ROW 4, COLS 7-9: AQUEDUCT NON-COLLIDING TRIM (moss edge, ruined stone rubble, hanging moss)
	_draw_aqueduct_top_moss_trim(atlas_img, 7, 4, false)
	_draw_aqueduct_top_moss_trim(atlas_img, 8, 4, true)
	_draw_hanging_moss_trim(atlas_img, 9, 4)

	var atlas_abs := ProjectSettings.globalize_path("res://assets/tilesets/forest_terrain_atlas.png")
	var err_png := atlas_img.save_png(atlas_abs)
	if err_png != OK:
		printerr("Failed saving forest_terrain_atlas.png: ", err_png)
		quit(1)
		return

	# Radial light texture for lightweight PointLight2D
	var light_img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for py: int in range(128):
		for px: int in range(128):
			var dx := (float(px) - 63.5) / 63.5
			var dy := (float(py) - 63.5) / 63.5
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			light_img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
	light_img.save_png(ProjectSettings.globalize_path("res://assets/sprites/lantern_glow.png"))

	# Build TileSet resource linking external imported PNG when available
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE, TILE)
	var source := TileSetAtlasSource.new()
	if ResourceLoader.exists("res://assets/tilesets/forest_terrain_atlas.png"):
		source.texture = load("res://assets/tilesets/forest_terrain_atlas.png") as Texture2D
	else:
		source.texture = ImageTexture.create_from_image(atlas_img)
	source.texture_region_size = Vector2i(TILE, TILE)
	tile_set.add_source(source, 0)

	var tile_coords: Array[Vector2i] = []
	for r: int in [0, 1, 2, 4, 5, 6]:
		for c: int in range(4):
			tile_coords.append(Vector2i(c, r))
	for r: int in [0, 4]:
		for c: int in range(4, 10):
			tile_coords.append(Vector2i(c, r))
	for tc: Vector2i in tile_coords:
		source.create_tile(tc)

	var ts_abs := ProjectSettings.globalize_path("res://resources/tilesets/forest_tileset.tres")
	var err_ts := ResourceSaver.save(tile_set, ts_abs)
	if err_ts != OK:
		printerr("Failed saving forest_tileset.tres: ", err_ts)
		quit(1)
		return

	print("Generated Forest assets cleanly: tiles=", tile_coords.size())
	quit(0)


func _ensure_dir(rel: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + rel))


func _hash(x: int, y: int) -> float:
	var n := sin(float(x) * 127.1 + float(y) * 311.7) * 43758.5453123
	return n - floorf(n)


func _set_px(img: Image, cx: int, cy: int, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= TILE or y < 0 or y >= TILE:
		return
	img.set_pixel(cx * TILE + x, cy * TILE + y, col)


func _draw_woodland_tile(img: Image, cx: int, cy: int, is_top: bool, is_bot: bool, is_left: bool, is_right: bool, variant: bool) -> void:
	var dirt_hi := Color(0.36, 0.24, 0.17, 1.0)
	var dirt_base := Color(0.30, 0.19, 0.14, 1.0)
	var dirt_deep := Color(0.19, 0.12, 0.09, 1.0)
	var root_hi := Color(0.51, 0.36, 0.22, 1.0)
	var root_lo := Color(0.35, 0.23, 0.14, 1.0)
	var pebble_col := Color(0.45, 0.38, 0.31, 1.0)
	var grass_crest := Color(0.56, 0.84, 0.41, 1.0)
	var grass_mid := Color(0.28, 0.62, 0.31, 1.0)
	var grass_shadow := Color(0.16, 0.40, 0.22, 1.0)

	for y: int in range(TILE):
		for x: int in range(TILE):
			if is_top and is_left and x + y < 4:
				continue
			if is_top and is_right and (TILE - 1 - x) + y < 4:
				continue

			# Smooth layered loam bands (organic horizontal waves)
			var band := sin(float(y) * 0.32 + sin(float(x) * 0.18) * 1.6)
			var clod := sin(float(x + cx * 7) * 0.42) * cos(float(y + cy * 5) * 0.42)
			var col := dirt_base
			if clod > 0.35 or band > 0.45:
				col = dirt_hi
			elif band < -0.45:
				col = dirt_deep.lightened(0.08)

			if is_bot:
				col = col.lerp(dirt_deep, clampf(float(y) / 28.0, 0.30, 0.92))

			# Clustered soil pebbles (2x2 pockets rather than 1px static)
			var cell_px := x / 3
			var cell_py := y / 3
			if _hash(cell_px + cx * 11, cell_py + cy * 11) > 0.90 and not is_top:
				var lx := x % 3
				var ly := y % 3
				if lx < 2 and ly < 2:
					col = pebble_col if (lx == 0 and ly == 0) else dirt_deep

			# Occasional organic root knot on soil variant B (centered softly, never tiling into a stripe)
			var rx := float(x - 16) / 11.0
			var ry := float(y - 16) / 4.5
			var root_knot := (rx * rx + ry * ry) < 1.0 and absf(float(y) - (16.0 + sin(float(x) * 0.35) * 3.0)) < 1.8
			if variant and not is_top and not is_bot and root_knot:
				col = root_hi if y <= 16 else root_lo

			# Left/Right exposed cliff border + moss/root bevels
			if is_left and x < 4:
				col = dirt_deep if x == 0 else col.darkened(0.16)
				if (y % 11 == 5 or y % 11 == 6) and x <= 2:
					col = root_hi
			if is_right and x >= TILE - 4:
				col = dirt_deep if x == TILE - 1 else col.darkened(0.18)

			# Rich draped turf grass cap
			if is_top:
				var overhang := 9 + int(sin(float(x + cx * 11) * 0.48) * 3.0 + sin(float(x) * 1.15) * 1.5)
				if (is_left and x < 7) or (is_right and x >= TILE - 7):
					overhang += 6
				if y <= overhang:
					if y <= 2:
						col = grass_crest
					elif y <= overhang - 2:
						col = grass_mid if (x + y) % 5 != 0 else grass_crest.darkened(0.10)
					else:
						col = grass_shadow
				elif y == overhang + 1:
					col = dirt_deep

			_set_px(img, cx, cy, x, y, col)


func _draw_timber_tile(img: Image, cx: int, cy: int, is_left: bool, is_right: bool) -> void:
	var wood_hi := Color(0.66, 0.47, 0.27, 1.0)
	var wood_mid := Color(0.49, 0.32, 0.18, 1.0)
	var wood_dark := Color(0.28, 0.17, 0.10, 1.0)
	var moss_hi := Color(0.42, 0.74, 0.34, 1.0)
	var moss_lo := Color(0.24, 0.52, 0.26, 1.0)
	for y: int in range(TILE):
		for x: int in range(TILE):
			if (is_left and x < 2 and (y < 3 or y > 21)) or (is_right and x >= TILE - 2 and (y < 3 or y > 21)):
				continue
			if y > 24:
				continue
			var grain := sin(float(y) * 0.65 + sin(float(x) * 0.18) * 1.8)
			var col := wood_mid.lerp(wood_hi, 0.38 if grain > 0.25 else 0.0)
			var moss_edge := 3 + int(sin(float(x + cx * 7) * 0.55) * 1.5)
			if y <= moss_edge and (cx != 5 or (x % 9) < 6):
				col = moss_hi if y <= 1 else moss_lo
			elif y <= 2:
				col = wood_hi.lightened(0.12)
			elif y >= 21 or (is_left and x <= 2) or (is_right and x >= TILE - 3):
				col = wood_dark
			_set_px(img, cx, cy, x, y, col)


func _draw_grass_tuft_tile(img: Image, cx: int, cy: int, with_flowers: bool) -> void:
	var g_hi := Color(0.58, 0.86, 0.42, 1.0)
	var g_mid := Color(0.32, 0.66, 0.33, 1.0)
	var g_lo := Color(0.19, 0.44, 0.24, 1.0)
	for i: int in range(7):
		var bx := 2 + i * 4 + (1 if i % 2 == 0 else 0)
		var h := 7 + int(_hash(i + cx * 5, cy) * 7.0)
		for dy: int in range(h):
			var y := TILE - 1 - dy
			var lean := 1 if (dy > h / 2 and i % 2 == 0) else (-1 if (dy > h / 2 and i % 3 == 0) else 0)
			var col := g_hi if dy > h - 3 else (g_mid if dy > 2 else g_lo)
			_set_px(img, cx, cy, bx + lean, y, col)
			if dy < h - 3:
				_set_px(img, cx, cy, bx + lean + 1, y, g_lo)
	if with_flowers:
		for fx: int in [7, 21]:
			var fy := TILE - 10 - (fx % 3)
			_set_px(img, cx, cy, fx, fy, Color(1.0, 0.84, 0.24, 1.0))
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				_set_px(img, cx, cy, fx + off.x, fy + off.y, Color(1.0, 0.96, 0.82, 1.0))


func _draw_fern_trim_tile(img: Image, cx: int, cy: int) -> void:
	var leaf := Color(0.31, 0.67, 0.35, 1.0)
	var hi := Color(0.56, 0.84, 0.44, 1.0)
	var stem := Color(0.19, 0.45, 0.23, 1.0)
	for dy: int in range(15):
		var y := TILE - 1 - dy
		var span := maxi((15 - dy) / 2, 1)
		_set_px(img, cx, cy, 16, y, stem)
		if dy % 2 == 0:
			for dx: int in range(1, span + 1):
				var col := hi if dy > 9 else leaf
				_set_px(img, cx, cy, 16 - dx, y, col)
				_set_px(img, cx, cy, 16 + dx, y, col)


func _draw_aqueduct_stone_tile(img: Image, cx: int, cy: int, is_top: bool, is_bot: bool, is_left: bool, is_right: bool, variant: bool) -> void:
	var stone_hi := Color(0.47, 0.54, 0.55, 1.0)
	var stone_mid := Color(0.34, 0.41, 0.43, 1.0)
	var stone_lo := Color(0.22, 0.28, 0.31, 1.0)
	var mortar := Color(0.13, 0.17, 0.20, 1.0)
	var moss_hi := Color(0.46, 0.74, 0.39, 1.0)
	var moss_mid := Color(0.25, 0.53, 0.32, 1.0)
	var moss_lo := Color(0.15, 0.34, 0.24, 1.0)

	for y: int in range(TILE):
		for x: int in range(TILE):
			if is_top and is_left and x + y < 4:
				continue
			if is_top and is_right and (TILE - 1 - x) + y < 4:
				continue

			var course_y := y % 16
			var row_idx := (cy * 2) + (y / 16)
			var brick_x := (x + (16 if row_idx % 2 == 1 else 0)) % 32
			var col := stone_mid

			# Chisel bevels & mortar seams
			if course_y == 0 or brick_x == 0:
				col = mortar
			elif course_y == 1 or brick_x == 1:
				col = stone_hi
			elif course_y >= 14 or brick_x >= 30:
				col = stone_lo
			else:
				var tex := sin(float(x + cx * 5) * 0.45) * cos(float(y + cy * 3) * 0.45)
				if tex > 0.45:
					col = stone_hi.darkened(0.08)
				elif tex < -0.45:
					col = stone_lo.lightened(0.08)

			# Stepped organic weathering crack inside single brick (not a 45° laser line)
			if variant and not is_top and row_idx % 2 == 0 and y >= 2 and y <= 14:
				var crack_x := 11 + int(sin(float(y) * 0.8) * 2.0)
				if abs(x - crack_x) == 0:
					col = mortar
			# Damp crevice moss pockets on interior variant courses
			if variant and not is_top and y >= 15 and y <= 19 and x >= 18 and x <= 26:
				col = moss_mid if y < 18 else moss_lo

			if is_bot:
				col = col.darkened(clampf(float(y) / 36.0, 0.14, 0.50))

			# Exposed masonry edge bevels & draped side moss
			if is_left and x < 3:
				col = mortar if x == 0 else stone_hi.darkened(0.10)
			if is_right and x >= TILE - 3:
				col = mortar if x == TILE - 1 else stone_lo

			# Thick overhanging moss cap across top stone edge
			if is_top:
				var moss_h := 7 + int(sin(float(x + cx * 9) * 0.55) * 3.0 + cos(float(x) * 1.1) * 1.5)
				if (is_left and x < 7) or (is_right and x >= TILE - 7):
					moss_h += 6
				if y <= moss_h:
					if y <= 2:
						col = moss_hi
					elif y < moss_h:
						col = moss_mid
					else:
						col = moss_lo
				elif y == moss_h + 1:
					col = mortar

			_set_px(img, cx, cy, x, y, col)


func _draw_stone_lintel_tile(img: Image, cx: int, cy: int, is_left: bool, is_right: bool) -> void:
	var stone_hi := Color(0.51, 0.57, 0.58, 1.0)
	var stone_mid := Color(0.35, 0.42, 0.44, 1.0)
	var mortar := Color(0.15, 0.20, 0.23, 1.0)
	var moss_hi := Color(0.44, 0.72, 0.38, 1.0)
	var moss_lo := Color(0.22, 0.48, 0.29, 1.0)
	for y: int in range(TILE):
		for x: int in range(TILE):
			if y > 24:
				continue
			var col := stone_mid
			var moss_d := 4 + int(sin(float(x + cx * 5) * 0.6) * 1.5)
			if y <= moss_d and (cx != 5 or (x % 10) < 7):
				col = moss_hi if y <= 1 else moss_lo
			elif y <= 4:
				col = stone_hi
			elif y >= 22 or (is_left and x <= 1) or (is_right and x >= TILE - 2) or (x == 16 and y > 4):
				col = mortar
			elif y == 5 or y == 6:
				col = stone_hi
			_set_px(img, cx, cy, x, y, col)


func _draw_aqueduct_top_moss_trim(img: Image, cx: int, cy: int, with_pebbles: bool) -> void:
	var m_hi := Color(0.48, 0.75, 0.41, 1.0)
	var m_mid := Color(0.26, 0.56, 0.33, 1.0)
	for i: int in range(6):
		var bx := 3 + i * 5
		var h := 4 + int(_hash(i + cx * 7, cy) * 5.0)
		for dy: int in range(h):
			_set_px(img, cx, cy, bx, TILE - 1 - dy, m_hi if dy > h - 2 else m_mid)
			_set_px(img, cx, cy, bx + 1, TILE - 1 - dy, m_mid)
	if with_pebbles:
		for px: int in range(6, 13):
			for py: int in range(TILE - 5, TILE):
				_set_px(img, cx, cy, px, py, Color(0.45, 0.52, 0.53, 1.0) if py < TILE - 2 else Color(0.24, 0.29, 0.32, 1.0))


func _draw_hanging_moss_trim(img: Image, cx: int, cy: int) -> void:
	var m_hi := Color(0.36, 0.66, 0.38, 0.94)
	var m_lo := Color(0.18, 0.41, 0.27, 0.94)
	for x: int in [4, 11, 18, 25]:
		var len_px := 9 + int(_hash(x, cy) * 11.0)
		for dy: int in range(len_px):
			_set_px(img, cx, cy, x, dy, m_hi if dy < 4 else m_lo)
			if dy < len_px - 3:
				_set_px(img, cx, cy, x + 1, dy, m_lo)
