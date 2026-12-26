extends Control

signal changed
signal sound(cue: String)

const Work = preload("res://core/narrative/scene_work.gd")
const Sketch = preload("res://game/ui/scene_sketch.gd")
# Coordinates on the original illustration, independent of the viewport crop.
const POINTS := {
	"east5":[Vector2(.28,.56), Vector2(.73,.64)],
	"coast1":[Vector2(.70,.70), Vector2(.94,.59)],
	"coast9":[Vector2(.87,.32), Vector2(.56,.79)],
	"coast8":[Vector2(.22,.21), Vector2(.68,.84)],
}

var db: ContentDb
var state: WorldState
var executor: EffectExecutor
var work := {}
var frame: Control
var backdrop: TextureRect
var art: TextureRect
var sketch: Sketch
var panel: PanelContainer
var title: Label
var instruction: Label
var speech: Label
var controls: VBoxContainer
var back: Button
var scroll: ScrollContainer
var pins: Array[Button] = []
var serial := 0


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop = TextureRect.new()
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.color = Color("201c18ba")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	frame = Control.new()
	frame.clip_contents = true
	add_child(frame)
	art = TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame.add_child(art)
	sketch = Sketch.new()
	sketch.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sketch.gui_input.connect(_on_sketch_input)
	sketch.reading_ready.connect(_show_readings)
	frame.add_child(sketch)
	panel = PanelContainer.new()
	Panels.apply_card(panel, "book")
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = SIZE_EXPAND_FILL
	page.size_flags_vertical = SIZE_EXPAND_FILL
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", Metrics.md())
	scroll.add_child(page)
	title = _line(page, Palette.accent())
	title.add_theme_font_override("font", Panels.title_font())
	page.add_child(Panels.rule())
	instruction = _line(page, Palette.ink_soft())
	speech = _line(page, Palette.ink())
	controls = VBoxContainer.new()
	controls.add_theme_constant_override("separation", Metrics.md())
	page.add_child(controls)
	back = Panels.styled_button("", close)
	col.add_child(back)
	resized.connect(_fit)


func _line(page: Control, color: Color) -> Label:
	var label := Panels.label("", UiScale.body(), color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(label)
	return label


func _fit() -> void:
	if not is_visible_in_tree() or size.x <= 0 or art.texture == null:
		return
	var upright := size.x < 740 and size.y > size.x * .78
	var box := Vector2(size.x * .61, size.y)
	if upright:
		box = Vector2(size.x, minf(size.x * .57, size.y * .46))
		panel.position = Vector2(0, box.y)
	else:
		panel.position = Vector2(box.x,0)
	panel.size = size - panel.position
	var original := Vector2(720,405) if sketch.visible else art.texture.get_size()
	frame.size = original * minf(box.x / original.x, box.y / original.y)
	frame.position = (box - frame.size) * .5
	for pin in pins:
		var center: Vector2 = pin.get_meta("point") * frame.size
		pin.size = pin.get_combined_minimum_size()
		pin.position = (center - pin.size * .5).clamp(Vector2.ZERO, (frame.size - pin.size).max(Vector2.ZERO))


func open(data: ContentDb, world: WorldState, exec: EffectExecutor, page: Dictionary) -> void:
	db = data
	state = world
	executor = exec
	work = page
	art.texture = MapArt.city_scene(db.get_record(state.city))
	backdrop.texture = art.texture
	sketch.line = work.line
	sketch.flipped = false
	sketch.moved = false
	sketch.done = false
	sketch.mark = -1
	title.add_theme_font_size_override("font_size", UiScale.title() - 2)
	for label in [instruction,speech]:
		label.add_theme_font_size_override("font_size", UiScale.body())
	back.text = I18n.t("work.back")
	show()
	_painting()


func close() -> void:
	serial += 1
	hide()
	state = null
	if art != null:
		art.texture = null
		backdrop.texture = null


func _clear() -> void:
	serial += 1
	for node in pins:
		node.hide()
		node.queue_free()
	pins.clear()
	for node in controls.get_children():
		controls.remove_child(node)
		node.queue_free()
	scroll.scroll_vertical = 0
	speech.text = ""


func _button(text: String, key: String, action: Callable, point := Vector2.ZERO) -> Button:
	var primary := point != Vector2.ZERO or key in ["try", "pick0"]
	var b := Panels.primary_button(text, Callable()) if primary else Panels.styled_button(text, Callable())
	var token := serial
	b.set_meta("work_action", key)
	b.custom_minimum_size = Vector2(40,40)
	b.pressed.connect(func():
		if token == serial and b.is_visible_in_tree() and not b.disabled:
			action.call())
	if point != Vector2.ZERO:
		if not UiScale.high_contrast:
			for mode in ["normal","hover","pressed","focus"]:
				var chip := StyleBoxFlat.new()
				chip.bg_color = Color("f9eacaf5") if mode == "normal" else Color("ffdf9f")
				chip.set_corner_radius_all(19)
				chip.set_border_width_all(2)
				chip.border_color = Color("633720") if mode == "normal" else Color("b13818")
				chip.shadow_size = 3
				chip.shadow_color = Color("361b0d88")
				chip.content_margin_left = 8
				chip.content_margin_right = 8
				if mode == "focus":
					chip.draw_center = false
					chip.expand_margin_left = 2
					chip.expand_margin_right = 2
					chip.expand_margin_top = 2
					chip.expand_margin_bottom = 2
				b.add_theme_stylebox_override(mode,chip)
			for mode in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
				b.add_theme_color_override(mode,Color("562813"))
		frame.add_child(b)
		pins.append(b)
		b.set_meta("point",point)
	else:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(b)
	return b


func _t(key: String) -> String:
	return I18n.t(work.prefix + key)


func _painting() -> void:
	if work.get("local", false):
		_bench()
		return
	_clear()
	art.show()
	sketch.hide()
	title.text = _t("title")
	instruction.text = _t("intro")
	for i in 2:
		var label := _t("place" + str(i))
		var pin := _button(str(i+1), "pin" + str(i), _inspect.bind(i), POINTS[work.line][i])
		pin.tooltip_text = label
		pin.accessibility_name = label
		_button(label, "look" + str(i), _inspect.bind(i))
	_button(_t("try"), "try", _bench)
	_status()
	_fit()
	pins[0].grab_focus()


func _status() -> void:
	for i in 2:
		var checked := Work.seen(state, work, i)
		pins[i].text = "✓" if checked else str(i+1)
		controls.get_child(i).text = ("✓  " if checked else "%d  " % (i+1)) + _t("place" + str(i))
	controls.get_child(2).disabled = not Work.ready(state, work)


func _inspect(index: int) -> void:
	if Work.act(db, state, executor, work.id, "inspect", index):
		changed.emit()
	if Work.seen(state, work, index):
		_status()
		_say(_t("found" + str(index)))
		_fit()


func _say(copy: String) -> void:
	speech.text = copy
	Motion.crossfade_in(speech)
	scroll.scroll_vertical = 0
	sound.emit("page")


func _bench() -> void:
	if not Work.ready(state, work):
		return
	_clear()
	art.hide()
	sketch.mark = -1
	sketch.flipped = false
	sketch.moved = false
	sketch.show()
	title.text = _t("try")
	instruction.text = (_t("local") + "\n" if work.get("local",false) else "") + _t("task")
	if work.line == "coast1":
		_button(_t("flip"), "flip", _adjust.bind(true))
		_button(_t("move"), "move", _adjust.bind(false))
		_button(_t("press"), "pick0", _test.bind(0))
	else:
		if work.line == "coast8":
			_button(_t("move"), "move", _adjust.bind(false))
		for i in (3 if work.line == "coast8" else 5):
			if work.line == "coast9" and i == 0:
				continue
			var tag := "＋" if work.line == "coast9" else str(i + 1)
			var pin := _button(tag, "pick" + str(i), _test.bind(i), sketch.point(i))
			if work.line == "coast9":
				pin.accessibility_name = str(i)
	_button(I18n.t("work.again"), "again", _painting)
	sketch.begin()
	_fit()
	if sketch.measuring:
		_wait_for_reading()
	elif pins.is_empty() or work.line == "coast8":
		controls.get_child(0).grab_focus()
	else:
		pins[0].grab_focus()


# The hit areas on the board and the keyboard shortcuts open together.
func _wait_for_reading() -> void:
	for pin in pins:
		pin.disabled = true
		pin.hide()
	controls.get_child(-1).grab_focus()


func _show_readings() -> void:
	if not sketch.is_visible_in_tree() or pins.is_empty():
		return
	for pin in pins:
		pin.disabled = false
		pin.show()
	if controls.get_child(-1).has_focus():
		pins[0].grab_focus()


func _on_sketch_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over := not sketch.done and sketch.target_at(event.position) >= 0
		sketch.mouse_default_cursor_shape = CURSOR_POINTING_HAND if over else CURSOR_ARROW
		return
	if not sketch.visible or sketch.done or not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var hit := sketch.target_at(event.position)
	if hit < 0:
		return
	sketch.accept_event()
	if work.line == "coast1":
		_adjust(hit == 0)
	else:
		_test(hit)


func _adjust(face: bool) -> void:
	if sketch.measuring or (work.line == "coast8" and sketch.moved):
		return
	if face:
		sketch.flipped = not sketch.flipped
	else:
		sketch.moved = not sketch.moved if work.line == "coast1" else true
	if work.line == "coast8":
		_say(_t("tide"))
		controls.get_child(0).disabled = true
	else:
		_say(_t(("flat" if sketch.flipped else "round") if face else ("aside" if sketch.moved else "under")))
	sketch.mark = -1
	sketch.adjust(face)
	if work.line == "coast8":
		for i in pins.size():
			pins[i].set_meta("point",sketch.point(i))
		_fit()
		if sketch.measuring:
			_wait_for_reading()
		else:
			pins[0].grab_focus()


func _test(index: int) -> void:
	if sketch.measuring or sketch.done:
		return
	sketch.mark = index
	sketch.respond()
	if not Work.act(db, state, executor, work.id, "test", index, sketch.flipped, sketch.moved):
		var key := "retry"
		if work.line == "coast8" and not sketch.moved:
			key = "wait"
		if work.line == "coast1" and not sketch.moved:
			key = "knot"
		_say(_t(key))
		return
	sketch.done = true
	sketch.mouse_default_cursor_shape = CURSOR_ARROW
	_clear()
	title.text = I18n.t("ui.field." + work.note + ".title")
	instruction.text = I18n.t("ui.field." + work.note + ".body")
	_say(I18n.t("ui.notebook.saved") % title.text)
	back.grab_focus()
	changed.emit()
