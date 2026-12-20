extends Control

const Trades = preload("res://core/character/trade_stories.gd")

## Spatial city exploration: isolated landmarks occupy the left side of the city.
## Only the scene scrolls on short windows; navigation remains reachable.
signal visit_requested(place: String)
signal site_chosen(event_id: String)
signal leave_requested()
signal walk_requested()
signal market_requested()
signal bag_requested()
signal party_requested()
signal settings_requested()
signal books_requested()
signal saves_requested()
signal livelihood_requested()

const Port = preload("res://game/zayton/port.gd")
var _chart: TextureRect
var _chart_btn: Button
var _chart_open := false
const PORTRAIT_H := 144.0
var db: ContentDb
var _city: Dictionary = {}
var _state: WorldState
var _cond: ConditionEvaluator
var _ctx: Dictionary = {}
var _status_values: Array = []
const Cast = preload("res://game/fx/cast.gd")
const Atmosphere = preload("res://game/fx/atmosphere.gd")
const AmbientLayer = preload("res://game/fx/ambient_layer.gd")
var _covers: Array[CanvasItem] = []
var _bg: TextureRect
var _air: Atmosphere
var _figures: Control
var _figure_scroll: ScrollContainer
var _title: Label
var _hint: Label
var _market_btn: Button
var _walk_btn: Button
var _settings_btn: Button
var _status: Label
var _guide: Label
var _columns: VBoxContainer
var _head: PanelContainer
var _foot: PanelContainer
var _foot_row: HFlowContainer
var _scrim: ColorRect
var _choice_pending := false
var _scene_slots := 0


func setup(p_db: ContentDb) -> void:
	db = p_db
	_build()


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_air = Atmosphere.new()
	_bg.add_child(_air)
	_scrim = ColorRect.new()
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = _scrim_color()
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scrim)
	var col := VBoxContainer.new()
	_columns = col
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24
	col.offset_right = -24
	col.offset_top = 18
	col.offset_bottom = -18
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	_head = PanelContainer.new()
	Panels.apply_card(_head, "atlas")
	col.add_child(_head)
	var head_row := VBoxContainer.new()
	head_row.add_theme_constant_override("separation", 4)
	_head.add_child(head_row)
	_title = Panels.label("", UiScale.title(), Palette.ink())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(_title)
	_status = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(_status)
	_guide = Panels.label("", UiScale.ui(), Palette.ink())
	_guide.name = "JourneyGuide"
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head_row.add_child(_guide)
	_figure_scroll = ScrollContainer.new()
	_figure_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_figure_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_figure_scroll.follow_focus = true
	col.add_child(_figure_scroll)
	_figures = Control.new()
	_figures.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_figures.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_figure_scroll.add_child(_figures)
	_foot = PanelContainer.new()
	Panels.apply_card(_foot, "notice")
	col.add_child(_foot)
	var foot_col := VBoxContainer.new()
	foot_col.add_theme_constant_override("separation", 8)
	_foot.add_child(foot_col)
	_hint = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_col.add_child(_hint)
	_foot_row = HFlowContainer.new()
	_foot_row.add_theme_constant_override("h_separation", 10)
	_foot_row.add_theme_constant_override("v_separation", 8)
	foot_col.add_child(_foot_row)
	_walk_btn = _nav_button("walk.enter", func(): walk_requested.emit(), true)
	_walk_btn.hide()
	_foot_row.add_child(_walk_btn)
	_chart_btn = Panels.styled_button("", _toggle_chart)
	_chart_btn.hide()
	_foot_row.add_child(_chart_btn)
	_foot_row.add_child(_nav_button("ui.stay.entry", func(): livelihood_requested.emit(), true))
	_market_btn = _nav_button("ui.market", func(): market_requested.emit())
	_foot_row.add_child(_market_btn)
	_foot_row.add_child(_nav_button("ui.bag", func(): bag_requested.emit()))
	_foot_row.add_child(_nav_button("ui.party", func(): party_requested.emit()))
	_settings_btn = _nav_button("ui.settings", func(): settings_requested.emit())
	_foot_row.add_child(_settings_btn)
	_foot_row.add_child(_nav_button("ui.books_desk", func(): books_requested.emit()))
	_foot_row.add_child(_nav_button("ui.save_heading", func(): saves_requested.emit()))
	_foot_row.add_child(_nav_button("ui.set_out", func(): leave_requested.emit(), true))
	resized.connect(_layout_cards)
	_figure_scroll.resized.connect(_layout_cards)


func _nav_button(key: String, callback: Callable, primary := false) -> Button:
	var b := Panels.primary_button(I18n.t(key), callback) if primary else Panels.styled_button(I18n.t(key), callback)
	b.set_meta("i18n_key", key)
	b.set_meta("primary", primary)
	return b


func _portrait_for(ev: Dictionary, culture: String, slot: int = -1) -> Texture2D:
	return MapArt.event_portrait(ev, culture, slot)


func show_city(city: Dictionary, state: WorldState, cond: ConditionEvaluator, ctx: Dictionary) -> void:
	var port: bool = city.get("id", "") == "zayton" and not city.get("sites", []).is_empty()
	if not port:
		_chart_open = false
	_chart = null
	_chart_btn.visible = port
	_city = city
	_state = state
	_cond = cond
	_ctx = ctx
	_choice_pending = false
	_title.text = I18n.t(city.get("name", ""))
	for c in _figures.get_children():
		_figures.remove_child(c)
		c.queue_free()
	var ids: Array = []
	for site_id in city.get("sites", []):
		if String(site_id).begins_with("ev-leaf-") or String(site_id).begins_with("ev-thread-") or String(site_id).begins_with("ev-voyage-"):
			var thread := db.get_record(String(site_id))
			if state.once_fired.get(site_id, false) or not cond.evaluate(thread.get("when", {}), state, ctx):
				continue
			if String(site_id).begins_with("ev-voyage-") and not String(site_id).ends_with("-1"):
				ids.push_front(site_id)
				continue
		if site_id not in ids:
			ids.append(site_id)
	if city.has("mentorEvent") and city["mentorEvent"] not in ids:
		ids.append(city["mentorEvent"])
	var trade := Trades.offer(state)
	if not trade.is_empty():
		ids.push_front(trade.id)
	_scene_slots = ids.size()
	var offered := 0
	for slot in ids.size():
		var sid = ids[slot]
		var ev := trade if sid == trade.get("id", "") else db.get_record(String(sid))
		if ev.is_empty():
			continue
		var done: bool = ev.get("once", false) and state.once_fired.get(ev["id"], false)
		if not cond.evaluate(ev.get("when", {}), state, ctx):
			continue
		var place: Control
		if port:
			place = Port.site(ev, done, _choose_port_site.bind(String(sid)))
		else:
			place = _make_figure(ev, String(city.get("culture", "")), done, slot)
		place.set_meta("scene_slot", slot)
		_figures.add_child(place)
		if not done:
			offered += 1
	_bg.texture = MapArt.city_explore_bg(city, 0)
	_air.bind(_bg.texture, SceneDensity.weather(city), str(city.get("band", "")))
	if _figures.get_child_count() == 0:
		_hint.text = I18n.t("ui.city.no_sites_market" if city.has("market") else "ui.city.no_sites")
	else:
		_hint.text = (I18n.t("ui.city.tap_hint") % offered) if offered > 0 else I18n.t("ui.seen_everything")
	if port:
		for key: String in Port.VISITS:
			var entry: Array = Port.VISITS[key]
			var action := Panels.styled_button(entry[0 if I18n.lang() == "zh" else 1], _choose_port_site.bind(key))
			action.alignment = HORIZONTAL_ALIGNMENT_LEFT
			action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			action.set_meta("point",Vector2(entry[2],entry[3]))
			action.set_meta("event_id",key)
			action.set_meta("art_path","res://assets/zayton/"+key+".png")
			_figures.add_child(action)
		_hint.text = "沿街走走，或打开港区图选地点。看演出不花银钱。" if I18n.lang() == "zh" else "Choose a stop or use the port map. Performances are free."
		_build_chart()
	_market_btn.visible = city.has("market")
	_walk_btn.visible = state.city == "kinsay"
	_layout_cards.call_deferred()


func _choose_port_site(id: String) -> void:
	if Port.VISITS.has(id):
		visit_requested.emit(id)
		return
	if _choice_pending:
		return
	_choice_pending = true
	site_chosen.emit(id)


func _build_chart() -> void:
	_chart = TextureRect.new()
	_chart.name = "ZaytonChart"
	_chart.texture = load("res://assets/zayton/chart.png")
	_chart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for site: Button in _figures.get_children():
		var number := str(site.get_index() + 1)
		site.text = number + "  " + site.text
		var pin := Panels.styled_button(number, _choose_port_site.bind(site.get_meta("event_id")))
		pin.tooltip_text = site.text
		pin.disabled = site.disabled
		pin.focus_mode = Control.FOCUS_NONE
		pin.set_meta("point", site.get_meta("point"))
		_chart.add_child(pin)
	_figures.add_child(_chart)
	_update_chart()


func _toggle_chart() -> void:
	_chart_open = not _chart_open
	_update_chart()
	_layout_cards()
	_figure_scroll.scroll_vertical = 0


func _update_chart() -> void:
	_chart.visible = _chart_open
	if I18n.lang() == "zh":
		_chart_btn.text = "看港景" if _chart_open else "港区图"
	else:
		_chart_btn.text = "Quayside" if _chart_open else "Port map"


func _layout_port(width: float) -> void:
	var stacked := width < 920 or Metrics.factor() > 1.25
	var list_width := minf(width, maxf(320, width * .32))
	var y := 0.0
	if _chart_open:
		var w := width if stacked else width - list_width - 18
		_chart.size = Vector2(w, w * 9.0 / 16.0)
		_chart.position = Vector2.ZERO if stacked else Vector2(list_width + 18, 0)
		if stacked:
			y = _chart.size.y + 12
			list_width = width
		for pin: Button in _chart.get_children():
			pin.size = pin.get_combined_minimum_size()
			pin.position = _chart.size * Vector2(pin.get_meta("point")) - pin.size * .5
	for site: Control in _figures.get_children():
		if site == _chart:
			continue
		site.size = Vector2(list_width, site.get_combined_minimum_size().y)
		site.position = Vector2(0, y)
		y += site.size.y + 7
	_figures.custom_minimum_size = Vector2(0, maxf(y, _chart.size.y if _chart_open else 0.0))


func set_walking(enabled: bool) -> void:
	# Prevent keyboard focus reaching city cards behind the field notes.
	_columns.visible = not enabled
	_bg.visible = not enabled
	_scrim.visible = not enabled


func focus_walk_button() -> void:
	_walk_btn.grab_focus()


func set_status(coins: int, cargo_used: int, cargo_max: int, day: int, date: String) -> void:
	_status_values = [Panels.money(coins), cargo_used, cargo_max, day, date]
	_status.text = I18n.t("ui.city.status") % _status_values


func set_journey_guide(text: String) -> void:
	_guide.text = text


# Covers are registered when the screen is built. Cards are recreated
# whenever a choice changes which sites are available.
func rest_behind(cover: CanvasItem) -> void:
	_covers.append(cover)
	_air.rest_behind(cover)


func _add_decoration(target: TextureRect, decoration: AmbientLayer) -> void:
	target.add_child(decoration)
	for cover in _covers:
		decoration.rest_behind(cover)


func _make_figure(ev: Dictionary, culture: String, done: bool, slot: int) -> Control:
	var btn := Button.new()
	btn.set_meta("event_id", String(ev.get("id", "")))
	btn.set_meta("once", bool(ev.get("once", false)))
	btn.set_meta("done", done)
	Panels.style_button(btn)
	btn.custom_minimum_size = Vector2(220, 190)
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		btn.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var content := VBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 6
	content.offset_right = -6
	content.offset_top = 0
	content.offset_bottom = 0
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	btn.add_child(content)
	var art := _place_art(ev, culture)
	btn.set_meta("art_path", art.resource_path if art != null else "")
	if art != null:
		var tr := TextureRect.new()
		tr.texture = art
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, PORTRAIT_H if Metrics.factor() <= 1.0 else 116.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.modulate = Color(0.82, 0.80, 0.76, 1) if done else Color.WHITE
		content.add_child(tr)
		if Cast.index_for(art) >= 0:
			var cutout := Cast.new()
			_add_decoration(tr, cutout)
			cutout.bind(tr)
		elif not done:
			var flag := preload("res://game/fx/pennant.gd").new()
			_add_decoration(tr, flag)
			flag.set_anchors_preset(PRESET_CENTER)
			flag.position = tr.size / 2 + Vector2(44, -14)
			flag.hide()
			var highlight := func():
				flag.visible = btn.has_focus() or btn.is_hovered()
			btn.mouse_entered.connect(highlight)
			btn.mouse_exited.connect(highlight)
			btn.focus_entered.connect(highlight)
			btn.focus_exited.connect(highlight)
		btn.mouse_entered.connect(func(): tr.modulate = Color(1.12, 1.1, 1.05) if not done else Color(0.82, 0.80, 0.76))
		btn.mouse_exited.connect(func(): tr.modulate = Color(0.82, 0.80, 0.76) if done else Color.WHITE)
	var caption := PanelContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption_style := Panels.card_style("notice")
	caption_style.content_margin_top = 4
	caption_style.content_margin_bottom = 4
	caption_style.content_margin_left = 8
	caption_style.content_margin_right = 8
	caption.add_theme_stylebox_override("panel", caption_style)
	content.add_child(caption)
	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_theme_constant_override("separation", 2)
	caption.add_child(labels)
	var title := Panels.label(("✓ " if done else "") + I18n.t(ev.get("title", "")), UiScale.ui(), Palette.ink())
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.add_child(title)
	var status_key := "ui.city.card_done" if done else ("ui.city.card_repeat" if not bool(ev.get("once", false)) else "ui.city.card_ready")
	if ev.has("trade_role"):
		status_key = String(db.get_record(ev.trade_role).get("name", status_key))
	var status := Panels.label(I18n.t(status_key), maxi(UiScale.ui() - 2, 12), Palette.ink_soft())
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	labels.add_child(status)
	btn.tooltip_text = I18n.t(ev.get("title", "")) + "\n" + I18n.t(status_key)
	btn.disabled = done
	if done:
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		btn.pressed.connect(func():
			if _choice_pending:
				return
			_choice_pending = true
			site_chosen.emit(String(ev.get("id", ""))))
	content.minimum_size_changed.connect(func():
		if is_instance_valid(btn):
			btn.custom_minimum_size.y = maxf(190, content.get_combined_minimum_size().y)
			_layout_cards.call_deferred())
	return btn


func _place_art(ev: Dictionary, culture: String) -> Texture2D:
	# Explicit bindings, never a randomly indexed full-city scene.
	var id := String(ev.get("id", ""))
	var places := {
		"ev-zayton-harbour": "res://assets/art/city-cutouts/zayton-harbor.png",
		"ev-zayton-fanfang": "res://assets/art/city-cutouts/zayton-quarter.png",
		"ev-zayton-mazu": "res://assets/art/city-cutouts/zayton-temple.png",
		"ev-zayton-jiaobei-ask": "res://assets/art/city-cutouts/zayton-temple.png",
		"ev-zayton-battuta-a": "res://assets/art/explore-market-zayton.webp",
		"ev-zayton-mentor": "res://assets/art/city-cutouts/zayton-reader.png",
		"ev-tauris-a": "res://assets/art/city-cutouts/west-gate.png",
		"ev-tauris-b": "res://assets/art/explore-market-tauris.webp",
		"ev-tauris-c": "res://assets/art/city-cutouts/west-garden.png",
		"ev-baldacum-a": "res://assets/art/city-cutouts/west-palace.png",
		"ev-baldacum-b": "res://assets/art/explore-market-baldacum.webp",
		"ev-baldacum-c": "res://assets/art/city-cutouts/west-gate.png",
		"ev-alexandria-welcome-gate": "res://assets/art/city-cutouts/west-gate.png",
		"ev-alexandria-battuta-a": "res://assets/art/city-cutouts/west-palace.png",
		"ev-alexandria-battuta-b": "res://assets/art/ic-place-mosque.webp",
	}
	if places.has(id):
		return load(places[id]) as Texture2D
	var portrait := _portrait_for(ev, culture)
	if portrait != null:
		return portrait
	# Authored POI assets carry place silhouettes, not the city's backdrop.
	var venue := "market"
	if id.contains("temple") or id.contains("shrine") or id.contains("mentor") or id.contains("mosque"):
		venue = "temple"
	elif id.contains("inn") or id.contains("caravan") or id.contains("gate"):
		venue = "inn"
	var art := MapArt.tex("explore-%s-%s" % [venue, MapArt.art_city_id(String(_city.get("id", "")))])
	return art if art != null else MapArt.city_icon(culture, "town")


func _layout_cards() -> void:
	if _figures == null or _figure_scroll.size.x < 1:
		return
	var width := maxf(240, _figure_scroll.size.x - 16)
	if is_instance_valid(_chart):
		_layout_port(width)
		return
	var count := _figures.get_child_count()
	# Keep the right-hand architecture visible; destinations occupy the left stage.
	var landmark_width := maxf(240, width * 0.68)
	var columns := 3 if landmark_width >= 744 else 2
	var slots := maxi(count, _scene_slots)
	var rows := maxi(1, ceili(float(slots) / columns))
	var card_width := minf(280, landmark_width / columns - 24)
	var height := 190.0
	for child in _figures.get_children():
		child.custom_minimum_size.x = card_width
		height = maxf(height, child.get_combined_minimum_size().y)
	var scene_h := maxf(_figure_scroll.size.y - 2, rows * (height + 12) + 12)
	_figures.custom_minimum_size = Vector2(0, scene_h)
	for i in count:
		var child: Control = _figures.get_child(i)
		var slot := int(child.get_meta("scene_slot", i))
		var row := slot / columns
		var row_count := mini(columns, slots - row * columns)
		var x := landmark_width * (float(slot % columns) + 0.5) / float(row_count)
		child.size = Vector2(card_width, height)
		child.position = Vector2(x - card_width * 0.5, 4 + row * (height + 12) + (6 if slot % 2 == 0 else 0))
	_figures.queue_redraw()


func restyle() -> void:
	_title.add_theme_font_size_override("font_size", UiScale.title())
	_title.add_theme_color_override("font_color", Palette.ink())
	for label in [_status, _hint, _guide]:
		label.add_theme_font_size_override("font_size", UiScale.ui())
		label.add_theme_color_override("font_color", Palette.ink_soft())
	for p in [_head, _foot]:
		Panels.apply_card(p, "atlas" if p == _head else "notice")
	for b in _foot_row.get_children():
		if b is Button and b != _chart_btn:
			b.text = I18n.t(b.get_meta("i18n_key", ""))
			Panels.style_button(b)
			if b.get_meta("primary", false):
				b.add_theme_stylebox_override("normal", Palette.button_style(Palette.State.HOVER))
	_scrim.color = _scrim_color()
	if not _status_values.is_empty():
		_status.text = I18n.t("ui.city.status") % _status_values
	if _state != null and _cond != null:
		show_city(_city, _state, _cond, _ctx)


func _scrim_color() -> Color:
	return Color(0, 0, 0, 0.62) if UiScale.high_contrast else Color(0.16, 0.12, 0.07, 0.16)
