extends SceneTree

## A proof sheet using the same imported textures and fonts as the market.
## FATEQUEST_AUDIT_OUTPUT=... node tools/test/run_isolated_godot.mjs --gui tests/audit_wares.gd
const WIDTH := 1612
const COLUMNS := 7
const STEP := 198


func _init() -> void:
	call_deferred("_run")


func _caption(paper: Control, label: String, center: Vector2, points: int, ink: Color) -> void:
	var text := Panels.label(label, points, ink)
	text.add_theme_font_override("font", Panels.title_font())
	paper.add_child(text)
	text.position = (center - text.get_combined_minimum_size() / 2).round()


func _run() -> void:
	var output := OS.get_environment("FATEQUEST_AUDIT_OUTPUT")
	if output.is_empty():
		output = "res://build/market/paint"
	I18n.load_lang("zh")
	var goods: Array = JSON.parse_string(FileAccess.get_file_as_string("res://content/tables/goods.json")).records
	var source := Image.new()
	if source.load_png_from_buffer(FileAccess.get_file_as_bytes(MapArt.WARES_SHEET)) != OK:
		printerr("Cannot read the source goods atlas")
		quit(1)
		return
	var seen := {}
	for good in goods:
		var art := MapArt.goods_icon(good.id) as AtlasTexture
		if art == null or art.atlas.resource_path != MapArt.WARES_SHEET:
			printerr("Missing miniature ", good.id)
			quit(1)
			return
		var tile := source.get_region(Rect2i(art.region))
		var bounds := tile.get_used_rect()
		var fingerprint := hash(tile.get_data())
		if not Rect2i(Vector2i.ZERO, tile.get_size()).grow(-1).encloses(bounds) \
				or not bounds.has_area() or seen.has(fingerprint):
			printerr("Empty, clipped or duplicate miniature ", good.id)
			quit(1)
			return
		seen[fingerprint] = true
	print("Checked ", seen.size(), " distinct goods illustrations")
	if DisplayServer.get_name() == "headless":
		quit()
		return
	var sheet := SubViewport.new()
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sheet.size = Vector2i(WIDTH, 166 + ceili(float(goods.size()) / COLUMNS) * STEP)
	root.add_child(sheet)
	var paper := Panel.new()
	paper.size = sheet.size
	sheet.add_child(paper)
	Panels.apply_card(paper, "ledger")
	_caption(paper, "远行之书   ·   货殖图谱", Vector2(WIDTH / 2, 65), 47, Palette.INK)
	var line := ColorRect.new()
	line.color = Palette.GOLD
	line.position = Vector2(56, 111)
	line.size = Vector2(WIDTH - 112, 2)
	paper.add_child(line)
	for i in goods.size():
		var item: Dictionary = goods[i]
		var art := TextureRect.new()
		art.texture = MapArt.goods_icon(item.id)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var row := floori(float(i) / COLUMNS)
		var cols := mini(COLUMNS, goods.size() - row * COLUMNS)
		var center := Vector2(WIDTH / 2 + (i % COLUMNS - (cols - 1) * .5) * 220, 205 + row * STEP)
		art.position = center - Vector2(78, 78)
		art.size = Vector2(156, 156)
		paper.add_child(art)
		_caption(paper, I18n.t(item.name), center + Vector2(0, 92), 23, Palette.INK)
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(output)
	var result := sheet.get_texture().get_image().save_png(output.path_join("catalogue.png"))
	print("WARES ", goods.size(), "  ", error_string(result))
	quit(result)
