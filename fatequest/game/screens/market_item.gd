extends PanelContainer

## The two presentations share prices, trade controls and the same piece of art.
## The illustration is a disclosure button, never a purchase target.
signal inspection_changed(open: bool)

var _gallery: bool
var _notes: VBoxContainer
var _body: VBoxContainer
var _picture: Button
var actions: Container


func _init(gid: String, title: String, gallery: bool, expanded: bool) -> void:
	_gallery = gallery
	set_meta("good_id", gid)
	size_flags_horizontal = SIZE_EXPAND_FILL
	var paper := Palette.panel_style()
	paper.set_border_width_all(0)
	paper.border_width_bottom = 1
	paper.draw_center = UiScale.high_contrast
	if gallery:
		size_flags_vertical = SIZE_SHRINK_BEGIN
		paper.set_content_margin_all(Metrics.sm())
		paper.draw_center = true
		paper.bg_color = Palette.HC_PANEL if UiScale.high_contrast else Color("fff8e8", .52)
		paper.set_corner_radius_all(2)
		paper.set_border_width_all(1)
	add_theme_stylebox_override("panel", paper)

	var art := TextureRect.new()
	art.name = "Illustration"
	art.texture = MapArt.goods_icon(gid)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	if gallery:
		add_child(_body)
		_body.add_theme_constant_override("separation", 3)
		_picture = Button.new()
		_picture.name = "Inspect"
		_picture.toggle_mode = true
		_picture.button_pressed = expanded
		_picture.set_meta("good_id", gid)
		_picture.set_meta("trade_action", "inspect")
		fit_illustration(false)
		_picture.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		_picture.tooltip_text = I18n.t("ui.market.inspect") % title
		_picture.accessibility_name = _picture.tooltip_text
		_picture.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		_picture.add_theme_stylebox_override("focus", Palette.button_style(Palette.State.FOCUS_RING))
		var wash := StyleBoxFlat.new()
		wash.bg_color = Color(Palette.GOLD,.13)
		for key in ["hover", "pressed", "hover_pressed"]:
			_picture.add_theme_stylebox_override(key, wash)
		_body.add_child(_picture)
		_picture.add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_picture.draw.connect(_draw_corners)
		_picture.toggled.connect(_toggle_details)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		add_child(row)
		art.custom_minimum_size = Vector2.ONE * Metrics.icon_lg() * 2.2
		art.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(art)
		row.add_child(_body)
		actions = row
	var name_label := _line(title, UiScale.body() - 1 if gallery else UiScale.body() + 1, Palette.ink())
	name_label.add_theme_font_override("font", Panels.title_font())
	_body.add_child(name_label)
	_notes = VBoxContainer.new()
	if gallery:
		_notes.visible = expanded
		actions = HFlowContainer.new()
		actions.alignment = FlowContainer.ALIGNMENT_CENTER
		actions.add_theme_constant_override("h_separation", Metrics.sm())
		actions.add_theme_constant_override("v_separation", Metrics.xs())
	else:
		_body.add_child(_notes)


func fit_illustration(compact: bool) -> void:
	if _gallery:
		_picture.custom_minimum_size.y = 84 if compact else Metrics.scaled(108)


func _draw_corners() -> void:
	var color := Palette.ink() if UiScale.high_contrast else Palette.EDGE
	for sign_x in [-1, 1]:
		var corner := Vector2(4 if sign_x == 1 else _picture.size.x - 4, 4)
		_picture.draw_polyline(PackedVector2Array([corner + Vector2(0,13), corner,
			corner + Vector2(13*sign_x,0)]),color,1,true)
		_picture.draw_circle(corner + Vector2(5*sign_x,5),1.8,Palette.GOLD)
	var at := _picture.size - Vector2(12,10)
	var delta := Vector2(0,3 if _picture.button_pressed else -3)
	_picture.draw_polyline(PackedVector2Array([at + Vector2(-5,0), at-delta, at + Vector2(5,0)]),color,1.6,true)


func _toggle_details(open: bool) -> void:
	_notes.visible = open
	_picture.queue_redraw()
	inspection_changed.emit(open)


func _line(content: String, points: int, color: Color) -> Label:
	var line := Panels.label(content, maxi(12,points), color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	if _gallery:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return line


func note(content: String, small := false) -> void:
	if not content.is_empty():
		_notes.add_child(_line(content, UiScale.ui() - (2 if small else 1), Palette.ink_soft()))


func warning(content: String) -> void:
	_body.add_child(_line(content, UiScale.ui()-2, Palette.loss()))


func summary(content: String) -> void:
	if _gallery:
		_body.add_child(_line(content, UiScale.ui()-2, Palette.accent()))
		_body.add_child(actions)
		if _notes.get_child_count() == 0:
			note(I18n.t("ui.market.trade_hint"), true)
		_body.add_child(_notes)


func add_action(button: Button, kind: String, execute: Callable) -> void:
	button.set_meta("trade_action", kind)
	# Refresh removes the old row before freeing it at frame end. Such a
	# button cannot authorize a new order, especially a discard confirmation.
	button.pressed.connect(func():
		if not button.disabled and button.is_visible_in_tree():
			execute.call())
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.set_meta("good_id", get_meta("good_id"))
	if _gallery:
		button.add_theme_font_size_override("font_size",maxi(12,UiScale.ui()-2))
	actions.add_child(button)
