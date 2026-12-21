extends "res://tests/smoke_folio.gd"

## Render with the same layout engine and imported fonts as the actual game.
const INK := Color("302521")
const RED := Color("8b3932")
const BLUE := Color("364967")
const RULE := Color("b99c71")


func _line(canvas: Control, copy: String, face: Font, pt: int, x: float, y: float, color: Color) -> void:
	canvas.draw_string(face, Vector2(x, y), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, pt, color)


func _plate(canvas: Control) -> void:
	var q := Panels.QUILL
	var j := Panels.JOURNAL
	var gold := Color("b69a6a")
	canvas.draw_style_box(Panels.card_style(), Rect2(0, 0, 1440, 940))
	canvas.draw_rect(Rect2(21, 21, 1398, 898), gold, false, 1.0)
	canvas.draw_rect(Rect2(27, 27, 1386, 886), Color(gold, 0.55), false, 1.0)
	for at in [Vector2(24, 24), Vector2(1416, 24), Vector2(24, 916), Vector2(1416, 916)]:
		Panels.Art.flower(canvas, at, "islamic", 1.45)
	_line(canvas, "远行之书   /   字样册", j, 26, 85, 91, RED)
	_line(canvas, "THE BOOK OF FAR ROADS     ·     I", j, 21, 1033, 91, RED)
	canvas.draw_line(Vector2(85, 119), Vector2(1355, 119), RULE)
	_line(canvas, "远行之书", q, 146, 80, 283, BLUE)
	_line(canvas, "The Book of", q, 86, 766, 226, BLUE)
	_line(canvas, "Far Roads", q, 86, 762, 316, BLUE)
	Panels.Art.place(canvas, Panels.Art.FLIGHT, Rect2(1194, 163, 153, 127))
	for y in [370, 588, 806]:
		canvas.draw_line(Vector2(85, y), Vector2(1355, y), RULE)
		Panels.Art.flower(canvas, Vector2(720, y), "islamic", 1.2)
	_line(canvas, "卷首   /   题字", j, 24, 85, 426, RED)
	_line(canvas, "QUILL    /    DISPLAY", j, 22, 766, 426, RED)
	_line(canvas, "风雪夜渡，明日抵杭州", q, 54, 82, 506, INK)
	_line(canvas, "大不里士　·　行旅见闻　·　同行者", q, 32, 85, 553, INK)
	_line(canvas, "Letters from the East", q, 60, 765, 508, INK)
	_line(canvas, "Venice    ·    The first crossing    ·    Kāshgar", q, 33, 767, 556, INK)
	_line(canvas, "行记   /   正文", j, 24, 85, 645, RED)
	_line(canvas, "JOURNAL    /    READING", j, 22, 766, 645, RED)
	_line(canvas, "夜里落过一场雨。清早，驮马踩过石桥，", j, 29, 85, 704, INK)
	_line(canvas, "铃铛响了两声，客店里才有人来开门。", j, 29, 85, 752, INK)
	_line(canvas, "It rained in the night. At dawn a packhorse", j, 32, 766, 704, INK)
	_line(canvas, "crossed the bridge. Its bell rang twice.", j, 32, 766, 752, INK)
	_line(canvas, "行囊  2 / 4     ·     纹银  79.3 两     ·     第 14 日", j, 24, 85, 871, BLUE)
	_line(canvas, "0123456789     ·     Málaga     ·     Tabrīz     ·     Quanzhou", j, 24, 766, 871, BLUE)


func _run() -> void:
	if not OS.get_user_data_dir().ends_with("FateQuest-UI-Audit"):
		quit(1)
		return
	phase = "type"
	var used := {}
	for lang in ["zh", "en"]:
		var strings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/i18n/" + lang + ".json"))
		for copy: String in strings.values():
			for c in copy:
				if c.unicode_at(0) > 31:
					used[c] = true
	for font in [Panels.QUILL, Panels.JOURNAL]:
		var chars: String = font.get_supported_chars()
		for c in used:
			check(chars.contains(c), font.get_font_name() + " missing " + c)
	var width := Panels.JOURNAL.get_string_size("000", HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	for n in 10:
		check(Panels.JOURNAL.get_string_size(str(n).repeat(3), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x == width, "tabular figures")
	root.content_scale_size = Vector2i(1440, 940)
	root.size = root.content_scale_size
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_plate.bind(canvas))
	await page("specimen", canvas)
	canvas.queue_free()
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	var config := ConfigFile.new()
	config.set_value("ui", "lang", "en")
	config.set_value("ui", "reduce_motion", true)
	config.save(UiScale.CFG)
	main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await settle()
	var title: Control = main._desk.get_node("OpeningLeaf/BootTitle")
	check(I18n.lang() == "en", "English enabled")
	check(title.get_child(0).get_theme_font("font") == Panels.QUILL, "English display font")
	check(title.get_child(0).get_line_count() == 1, "English book title fits")
	await page("english-cover", main.get_node("BootCenter/BootScroll"))
	main._begin(main.db.get_record("merchant"))
	await settle()
	clear_modals()
	main.state.active_event = ""
	main.state.pending_events.clear()
	main.state.city = "venice"
	main._refresh_hud()
	main._open_city()
	await page("english-venice", main._city_view)
	main._show_event(main.db.get_record("ev-venice-entry"))
	await page("english-story", main._dialog)
	check(main._dialog._body.get_theme_font("normal_font") == Panels.JOURNAL, "story body font")
	print("TYPE: ", used.size(), " distinct characters, ", failures, " failures")
	quit(1 if failures else 0)
