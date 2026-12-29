extends Control

const Trades = preload("res://core/character/trade_stories.gd")

## A bound index alongside the city. Only the port chart has geographic pins.
signal visit_requested(place: String)
signal guide_requested()
signal site_chosen(event_id: String)
signal leave_requested()
signal walk_requested()
signal market_requested()
signal bag_requested()
signal notebook_requested()
signal inquiry_requested()
signal party_requested()
signal settings_requested()
signal livelihood_requested()
signal game_requested()
signal craft_requested()
var craft_button: Button
signal street_requested()
signal street_read(id: String)
const Local = preload("res://core/city/neighbours.gd")
var street_button: Button
var _keepsake: TextureButton
const CityGames = preload("res://core/minigames/city_games.gd")
var _game_btn: Button

const Port = preload("res://game/zayton/port.gd")
var _chart: TextureRect
var _chart_btn: Button
var _chart_open := false
var _index: PanelContainer
var _index_title: Label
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
var guide_button: Button
var news_button: Button
var inquiry_button: Button
var preferred := ""
var _columns: VBoxContainer
var _head: PanelContainer
var _foot: PanelContainer
var _foot_row: HFlowContainer
var _scrim: ColorRect
var _choice_pending := false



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
	Panels.soften(_bg)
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
	_keepsake = TextureButton.new()
	_keepsake.ignore_texture_size = true
	_keepsake.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_keepsake.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_keepsake.pressed.connect(func(): street_requested.emit())
	_keepsake.hide()
	add_child(_keepsake)
	_head = PanelContainer.new()
	Panels.apply_card(_head, "atlas")
	col.add_child(_head)
	var head_row := VBoxContainer.new()
	head_row.add_theme_constant_override("separation", 4)
	_head.add_child(head_row)
	_title = Panels.label("", UiScale.title(), Palette.accent())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var skyline := HBoxContainer.new()
	skyline.add_theme_constant_override("separation", Metrics.md())
	head_row.add_child(skyline)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skyline.add_child(Panels.Art.emblem(76))
	skyline.add_child(_title)
	_status = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_stretch_ratio = 1.8
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skyline.add_child(_status)
	_guide = Panels.label("", UiScale.ui(), Palette.ink())
	_guide.name = "JourneyGuide"
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var guide_row := HBoxContainer.new()
	head_row.add_child(guide_row)
	_guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_row.add_child(_guide)
	guide_button = Panels.primary_button(I18n.t("ui.track.action"), func(): guide_requested.emit())
	guide_row.add_child(guide_button)
	news_button = Panels.styled_button(I18n.t("ui.track.news"), func(): bag_requested.emit())
	guide_row.add_child(news_button)
	inquiry_button = Panels.translated_button("ui.field.desk", func(): inquiry_requested.emit())
	guide_row.add_child(inquiry_button)
	inquiry_button.hide()
	_index = PanelContainer.new()
	_index.set_meta("local_index", true)
	_index.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_index.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_index)
	var local := VBoxContainer.new()
	local.add_theme_constant_override("separation", Metrics.sm())
	_index.add_child(local)
	var row := HBoxContainer.new()
	local.add_child(row)
	_index_title = Panels.translated_label("ui.folio.places", UiScale.body() + 3, Palette.accent())
	_index_title.add_theme_font_override("font", Panels.title_font())
	row.add_child(_index_title)
	row.add_child(Panels.spring())
	_hint = Panels.label("", UiScale.ui() - 2, Palette.ink_soft())
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.size_flags_stretch_ratio = 10
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_hint)
	street_button = Panels.styled_button("", func(): street_requested.emit())
	row.add_child(street_button)
	local.add_child(Panels.rule())
	_figure_scroll = ScrollContainer.new()
	_figure_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_figure_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_figure_scroll.follow_focus = true
	local.add_child(_figure_scroll)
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
	_foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_foot_row = HFlowContainer.new()
	_foot_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_foot_row.add_theme_constant_override("h_separation", 12)
	_foot_row.add_theme_constant_override("v_separation", 8)
	foot_col.add_child(_foot_row)
	_walk_btn = _nav_button("walk.enter", func(): walk_requested.emit())
	_walk_btn.hide()
	_foot_row.add_child(_walk_btn)
	_chart_btn = Panels.styled_button("", _toggle_chart)
	_chart_btn.hide()
	_foot_row.add_child(_chart_btn)
	_foot_row.add_child(_nav_button("ui.stay.entry", func(): livelihood_requested.emit()))
	_game_btn = _nav_button("games.dice", func(): game_requested.emit())
	# Local activities belong with the places a traveller can visit.
	local.add_child(_game_btn)
	local.move_child(_game_btn, 1)
	craft_button = Panels.styled_button("",func(): craft_requested.emit())
	craft_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	craft_button.name = "LocalCommission"
	local.add_child(craft_button)
	local.move_child(craft_button,1)
	_market_btn = _nav_button("ui.market", func(): market_requested.emit())
	_foot_row.add_child(_market_btn)
	_foot_row.add_child(_nav_button("ui.notebook.title", func(): notebook_requested.emit()))
	_foot_row.add_child(_nav_button("ui.bag", func(): bag_requested.emit()))
	_foot_row.add_child(_nav_button("ui.party", func(): party_requested.emit()))
	_settings_btn = _nav_button("ui.folio.menu", func(): settings_requested.emit())
	skyline.add_child(_settings_btn)
	_foot_row.add_child(_nav_button("ui.set_out", func(): leave_requested.emit(), true))
	resized.connect(_fit_index)
	_figure_scroll.resized.connect(_layout_cards)


func _nav_button(key: String, callback: Callable, primary := false) -> Button:
	var b := Panels.primary_button(I18n.t(key), callback) if primary else Panels.styled_button(I18n.t(key), callback)
	b.set_meta("i18n_key", key)
	b.set_meta("primary", primary)
	return b if primary else Panels.index_row(b)


func _portrait_for(ev: Dictionary, culture: String, slot: int = -1) -> Texture2D:
	return MapArt.event_portrait(ev, culture, slot)


func show_city(city: Dictionary, state: WorldState, cond: ConditionEvaluator, ctx: Dictionary) -> void:
	var port: bool = city.get("id", "") == "zayton" and not city.get("sites", []).is_empty()
	if not port:
		_chart_open = false
	_chart = null
	_chart_btn.visible = port
	var game_key := "jobs.south" if state.city == "zayton" else CityGames.entry(state.city)
	_game_btn.visible = game_key != "" and CityLife.blocked_reason(state).is_empty()
	if _game_btn.visible:
		_game_btn.set_meta("i18n_key",game_key)
		_game_btn.text = I18n.t(game_key)
	_city = city
	_state = state
	refresh_craft()
	refresh_street()
	_cond = cond
	_ctx = ctx
	_choice_pending = false
	_title.text = I18n.t(city.get("name", ""))
	_tint_headings()
	for c in _figures.get_children():
		_figures.remove_child(c)
		c.queue_free()
	var ids: Array = []
	for site_id in city.get("sites", []):
		if String(site_id).begins_with("ev-leaf-") or String(site_id).begins_with("ev-thread-") or String(site_id).begins_with("ev-voyage-"):
			var thread := db.get_record(String(site_id))
			if EventMachine.played(state, site_id) or not cond.evaluate(thread.get("when", {}), state, ctx):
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
	var letter := preload("res://core/narrative/letters.gd").offer(state)
	if not letter.is_empty():
		ids.push_front(letter.id)
	if preferred in ids:
		ids.erase(preferred)
		ids.push_front(preferred)
	var offered := 0
	for slot in ids.size():
		var sid = ids[slot]
		var ev := trade if sid == trade.get("id", "") else db.get_record(String(sid))
		if sid == letter.get("id"):
			ev = letter
		if ev.is_empty():
			continue
		var done: bool = ev.get("once", false) and EventMachine.played(state, ev["id"])
		if not cond.evaluate(ev.get("when", {}), state, ctx):
			continue
		var place: Control
		if port:
			place = Port.site(ev, done, _choose_port_site.bind(String(sid)))
		else:
			place = _make_figure(ev, String(city.get("culture", "")), done, _figures.get_child_count())
		if port and not done and str(sid).begins_with("ev-voyage-") and sid != preferred and not str(sid).ends_with("-1"):
			place.text = I18n.t("ui.track.other") + " · " + place.text
			place.accessibility_name = place.text
		place.set_meta("scene_slot", slot)
		place.set_meta("street_title", I18n.t(ev.get("title","")))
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
		_hint.text = "演出免费" if I18n.lang() == "zh" else "Free performances"
		_build_chart()
	_market_btn.visible = city.has("market")
	_walk_btn.visible = state.city in ["kinsay", "melibar"]
	_walk_btn.text = ("漫步古里港" if I18n.lang() == "zh" else "Walk Calicut") if state.city == "melibar" else I18n.t("walk.enter")
	_fit_index()
	_layout_cards.call_deferred()


func refresh_craft() -> void:
	var job := Travel.Craft.role(_state)
	var origin := Travel.Craft.waiting(_state)
	craft_button.visible = job in Travel.Craft.ROLES and CityLife.blocked_reason(_state).is_empty() \
		and (not origin.is_empty() or not Travel.Craft.finished(_state))
	if not craft_button.visible: return
	if origin.is_empty():
		craft_button.text = I18n.t("craft.job."+job)
	else:
		craft_button.text = I18n.t("craft.meet") % I18n.t(Travel.Craft.helper_key(db,origin))
	craft_button.accessibility_name = craft_button.text


func refresh_street() -> void:
	street_button.visible = _state.city in Local.PLACES and CityLife.blocked_reason(_state).is_empty()
	_keepsake.texture_normal = null
	_keepsake.hide()
	if not street_button.visible:
		return
	if Local.homecoming(_state):
		_keepsake.texture_normal = preload("res://game/ui/keepsakes.gd").picture(_state.city)
		_keepsake.tooltip_text = I18n.t("local."+Local.role(_state.city)+".object")
		_keepsake.accessibility_name = _keepsake.tooltip_text
		_keepsake.show()
	var home := Local.active(_state)
	var label := "local.enter"
	if not home.is_empty():
		var actions := Local.options(_state)
		if "answer" in actions:
			label = "local.inquire"
		elif "kept" in actions or "late" in actions or "lie" in actions:
			label = "local.report"
	elif Local.homecoming(_state) or Local.status(_state,_state.city) in ["kept","late","miss","lie","mend"]:
		label = "local.friend"
	var follow := preload("res://core/city/story_visit.gd").here(_state)
	if not follow.is_empty() and label in ["local.enter","local.friend"]:
		label = "visit.home" if _state.city in Local.ORIGINS else "visit."+follow+".title"
	elif label in ["local.enter","local.friend"] and not preload("res://core/city/story_links.gd").available(_state).is_empty():
		label = "link.enter"
	street_button.text = I18n.t(label)


func street_site() -> Button:
	for child in _figures.get_children():
		if child is Button and not child.disabled and not child.get_meta("done",false) and child.has_meta("event_id"):
			return child
	return null


func _fit_index() -> void:
	var width := maxf(240, size.x - 48)
	var rail := minf(width, maxf(350, width * (0.42 if UiScale.step == UiScale.Size.LARGE else 0.36)))
	_index.custom_minimum_size.x = width if _chart_open else rail
	var side := minf(170, minf(width-rail-26,size.y*.23))
	_keepsake.size = Vector2.ONE * maxf(1,side)
	_keepsake.position = Vector2(size.x-side-38,(size.y-side)*.55)
	_foot.custom_minimum_size.x = minf(width, 825 if I18n.lang() == "en" else 680)
	Panels.apply_card(_index, "atlas" if _chart_open else "book")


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
		Panels.index_row(site)
		site.text = "%02d    " % (site.get_index() + 1) + site.text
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
	_fit_index()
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
	var list_width := minf(width, maxf(320, width * .32)) if _chart_open else width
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
	_keepsake.visible = not enabled and _keepsake.texture_normal != null
	_bg.visible = not enabled
	_scrim.visible = not enabled


func focus_event(event_id: String) -> void:
	if not is_visible_in_tree() or event_id.is_empty():
		return
	for entry in _figures.get_children():
		if entry is Button and not entry.disabled and entry.get_meta("event_id", "") == event_id:
			entry.grab_focus()
			_figure_scroll.ensure_control_visible(entry)
			return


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
	Panels.index_row(btn)
	var content := HBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8
	content.offset_right = -10
	content.offset_top = 8
	content.offset_bottom = -8
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 12)
	btn.add_child(content)
	var art := _portrait_for(ev, culture)
	if ev.id in ["ev-thread-caiju","ev-thread-caiju-return","ev-thread-caiju-view"]:
		var scene := preload("res://game/ui/field_art.gd").detail(67 if ev.id.ends_with("-view") else 64)
		var crop := AtlasTexture.new()
		crop.atlas = scene.texture
		crop.region = scene.region
		art = crop
	elif ev.id.ends_with("-view"):
		art = MapArt.tex("ic-misc-map")
	elif ev.id == "ev-" + _state.city + "-a" and ev.choices[0].has("purchase"):
		art = MapArt.goods_icon(ev.choices[0].purchase.id)
	var mark := TextureRect.new()
	mark.custom_minimum_size = Vector2(44, 44)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	content.add_child(mark)
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if Cast.index_for(art) >= 0:
		mark.texture = art
		var cutout := Cast.new()
		_add_decoration(mark, cutout)
		cutout.bind(mark)
	else:
		mark.texture = art if art else MapArt.event_scene(ev,_city)
		if not mark.texture:
			mark.texture = Panels.Art.BIRD
		if not done:
			var flag := preload("res://game/fx/pennant.gd").new()
			_add_decoration(mark, flag)
			flag.position = Vector2(16,39)
			flag.hide()
			var highlight := func():
				flag.visible = btn.has_focus() or btn.is_hovered()
			btn.mouse_entered.connect(highlight)
			btn.mouse_exited.connect(highlight)
			btn.focus_entered.connect(highlight)
			btn.focus_exited.connect(highlight)
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.add_theme_constant_override("separation", 3)
	content.add_child(labels)
	var title := Panels.label(("✓ " if done else "") + I18n.t(ev.get("title", "")), UiScale.body() + 1, Palette.ink_faint() if done else Palette.ink())
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", Panels.title_font())
	labels.add_child(title)
	var status_key := "ui.city.card_done" if done else ("ui.city.card_repeat" if not bool(ev.get("once", false)) else "ui.city.card_ready")
	if ev.has("trade_role"):
		status_key = String(db.get_record(ev.trade_role).get("name", status_key))
	var status := Panels.label(I18n.t(status_key), maxi(UiScale.ui() - 2, 12), Palette.ink_soft())
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not done and not ev.has("trade_role") and bool(ev.get("once", false)):
		status.text = ""
		status.hide()
	if not done and str(ev.id).begins_with("ev-voyage-") and ev.id != preferred and not str(ev.id).ends_with("-1"):
		status.text = I18n.t("ui.track.other")
		status.show()
	labels.add_child(status)
	btn.accessibility_name = title.text + " " + status.text
	btn.tooltip_text = I18n.t(ev.get("title", "")) + "\n" + I18n.t(status_key)
	btn.disabled = done
	if not done and EventMachine.inline_street(ev, _state.city):
		# A short anecdote has no second decision. Keep the card, focus and
		# current pursuit in place. Reopening it never pays a second reward.
		btn.toggle_mode = true
		btn.toggled.connect(func(expanded: bool):
			status.text = I18n.t(ev.body if expanded else status_key)
			btn.accessibility_name = title.text + " " + status.text
			if expanded:
				street_read.emit(ev.id)
				_figure_scroll.ensure_control_visible.call_deferred(btn))
	elif done:
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		btn.pressed.connect(func():
			if _choice_pending:
				return
			_choice_pending = true
			site_chosen.emit(String(ev.get("id", ""))))
	var fit := func():
		if is_instance_valid(btn):
			btn.custom_minimum_size.y = content.get_combined_minimum_size().y + 16
			_layout_cards.call_deferred()
	content.resized.connect(fit)
	content.minimum_size_changed.connect(fit)
	return btn


func _layout_cards() -> void:
	if _figures == null or _figure_scroll.size.x < 1:
		return
	var width := maxf(1, _figure_scroll.size.x - 12)
	if is_instance_valid(_chart):
		_layout_port(width)
		return
	var y := 0.0
	for child: Control in _figures.get_children():
		child.position = Vector2(0, y)
		child.size = Vector2(width, child.get_combined_minimum_size().y)
		y += child.size.y + 4
	_figures.custom_minimum_size.y = y


func _tint_headings() -> void:
	var color := Panels.Art.pigment(str(_city.get("culture", "")))
	for label in [_title, _index_title]:
		label.add_theme_color_override("font_color", color)


func restyle() -> void:
	_title.add_theme_font_size_override("font_size", UiScale.title())
	_index_title.text = I18n.t("ui.folio.places")
	_index_title.add_theme_font_size_override("font_size", UiScale.body() + 3)
	_tint_headings()
	for label in [_status, _hint, _guide]:
		label.add_theme_font_size_override("font_size", UiScale.ui())
		label.add_theme_color_override("font_color", Palette.ink_soft())
	for p in [_head, _foot]:
		Panels.apply_card(p, "atlas" if p == _head else "notice")
	for b in _foot_row.get_children() + [_settings_btn, _game_btn]:
		if b is Button and b != _chart_btn:
			b.text = I18n.t(b.get_meta("i18n_key", ""))
			Panels.style_button(b)

	_scrim.color = _scrim_color()
	if not _status_values.is_empty():
		_status.text = I18n.t("ui.city.status") % _status_values
	if _state != null and _cond != null:
		show_city(_city, _state, _cond, _ctx)


func _scrim_color() -> Color:
	return Color(0, 0, 0, 0.62) if UiScale.high_contrast else Color(0.10, 0.08, 0.14, 0.06)
