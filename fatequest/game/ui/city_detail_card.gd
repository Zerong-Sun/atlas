class_name CityDetailCard
extends PanelContainer

## The map card describes a known place and offers a safe way back into the
## city where the traveller has actually arrived. Main validates every entry.
signal closed()
signal track_requested(city_id: String)
signal review_requested(route: Dictionary, mode: String)
signal enter_requested(city_id: String)

const Routes = preload("res://core/world/known_routes.gd")
const Advice = preload("res://game/ui/road_advice.gd")

var _track: Button
var db: ContentDb
var travel: Travel
var _city: Dictionary = {}
var _state: WorldState
var _title: Label
var _stamp := TextureRect.new()
var _scene := TextureRect.new()
var _intel: Label
var _body: RichTextLabel
var _plans: VBoxContainer
var _routes: VBoxContainer
var _routes_heading: Label
var _scroll: ScrollContainer
var _entry_hint: Label
var _enter_btn: Button
var _close_btn: Button


func _ready() -> void:
	clip_contents = true
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", Metrics.sm())
	add_child(root)
	_title = Panels.label("", UiScale.title(), Palette.ink())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", Metrics.md())
	_stamp.custom_minimum_size = Vector2(82,68)
	_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	heading.add_child(_stamp)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_title)
	root.add_child(heading)
	_intel = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_intel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_intel)
	root.add_child(Panels.rule())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	root.add_child(_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", Metrics.sm())
	_scroll.add_child(content)
	_scene.custom_minimum_size = Vector2(0,132)
	_scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Panels.soften(_scene)
	content.add_child(_scene)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_body)
	_plans = VBoxContainer.new()
	_plans.add_theme_constant_override("separation", Metrics.xs())
	_track = Panels.styled_button("", func(): track_requested.emit(_city.id))
	_track.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_track)
	content.add_child(_plans)
	_routes_heading = Panels.heading(I18n.t("ui.known_routes"))
	content.add_child(_routes_heading)
	_routes = VBoxContainer.new()
	_routes.add_theme_constant_override("separation", Metrics.xs())
	content.add_child(_routes)
	_entry_hint = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_entry_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_entry_hint)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", Metrics.md())
	actions.add_theme_constant_override("v_separation", Metrics.sm())
	root.add_child(actions)
	_enter_btn = Panels.primary_button(I18n.t("ui.city.enter"), func():
		if not _enter_btn.disabled:
			enter_requested.emit(String(_city.get("id", ""))))
	actions.add_child(_enter_btn)
	_close_btn = Panels.styled_button(I18n.t("ui.close_map_card"), func(): closed.emit())
	actions.add_child(_close_btn)
	get_viewport().size_changed.connect(_fit_scroll)
	restyle()


func setup(p_db: ContentDb, p_travel: Travel) -> void:
	db = p_db
	travel = p_travel


func show_city(city: Dictionary, state: WorldState) -> void:
	if db == null or travel == null:
		return
	_city = city
	_state = state
	var cid := String(city.get("id", ""))
	var here := cid == state.city
	var level := 3 if here else int(state.revealed.get(cid, 0))
	_title.text = I18n.t(city.get("name", cid))
	_intel.text = I18n.t("ui.city.intel") % [
		level, I18n.t("tier.%s" % city.get("tier", "station")),
		I18n.t("ui.culture.%s" % city.get("culture", "latin"))]
	_stamp.texture = preload("res://game/map/illuminated_atlas.gd").town(cid)
	_scene.texture = MapArt.city_scene(city) if level >= 2 else null
	_scene.visible = _scene.texture != null
	_body.text = _local_notes(city,level)
	if cid == "caiju" and Travel.Wayside.has(state,"ruts"):
		_body.text += "\n"+I18n.t("ui.field.trail.ruts.body")
	_track.visible = not here and level > 0 and CityLife.blocked_reason(state).is_empty()
	_track.text = I18n.t("ui.track.track") % _title.text
	_compare_roads(cid,state)
	for child in _routes.get_children():
		_routes.remove_child(child)
		child.queue_free()
	var known_routes: Array = []
	for route in travel.routes_from(cid):
		if travel.is_route_known(route, state):
			known_routes.append(route)
	known_routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_dest := travel.other_end(a, cid)
		var b_dest := travel.other_end(b, cid)
		var a_unvisited := a_dest not in state.visited and a_dest != state.start_city
		var b_unvisited := b_dest not in state.visited and b_dest != state.start_city
		if a_unvisited != b_unvisited:
			return a_unvisited
		return I18n.t(db.get_record(a_dest).get("name", a_dest)).naturalcasecmp_to(
			I18n.t(db.get_record(b_dest).get("name", b_dest))) < 0
	)
	for route in known_routes:
		var other := travel.other_end(route, cid)
		var other_city := db.get_record(other)
		var mode_names: Array[String] = []
		for mode in route.get("modes", []):
			mode_names.append(Advice.transport_name(route, mode))
		var other_name := I18n.t(other_city.get("name", other))
		var line := I18n.t("ui.city.route_line") % [
			other_name, "／".join(PackedStringArray(mode_names))]
		_add_route_label(line, Palette.ink(), other not in state.visited and other != state.start_city)
	if _routes.get_child_count() == 0:
		_add_route_label(I18n.t("ui.city.road_unknown"), Palette.ink_soft())
	var travelling := not state.active_journey.is_empty()
	var pending := not state.active_event.is_empty() or not state.pending_events.is_empty()
	_enter_btn.text = I18n.t("ui.continue_pending") if here and pending and not travelling else I18n.t("ui.city.enter")
	_enter_btn.disabled = not here or travelling or bool(state.life.get("deceased", false)) or CityLife.retired(state)
	_enter_btn.focus_mode = Control.FOCUS_NONE if _enter_btn.disabled else Control.FOCUS_ALL
	var hint_key := "ui.city.enter_here"
	if not here:
		hint_key = "ui.city.enter_remote"
	elif travelling:
		hint_key = "ui.city.enter_travelling"
	elif bool(state.life.get("deceased", false)) or CityLife.retired(state):
		hint_key = "ui.city.enter_ended"
	elif pending:
		hint_key = "ui.city.enter_pending"
	_entry_hint.text = I18n.t(hint_key)
	_enter_btn.tooltip_text = _entry_hint.text
	_scroll.scroll_vertical = 0
	_fit_scroll()


## Avoid a long list of almost identical fares. Preserve the least changes,
## fastest, cheapest and (for a direct passage) one transfer alternative.
static func _comparisons(offers: Array) -> Array:
	if offers.is_empty():
		return []
	var fastest: Dictionary = offers[0]
	var cheapest: Dictionary = offers[0]
	var alternative := {}
	for option in offers:
		if option.days < fastest.days or (option.days == fastest.days and option.cost < fastest.cost):
			fastest = option
		if option.cost < cheapest.cost or (option.cost == cheapest.cost and option.days < cheapest.days):
			cheapest = option
		if alternative.is_empty() and offers[0].hops == 1 and option.hops == 2:
			alternative = option
	var result := []
	for option in [offers[0], fastest, cheapest, alternative]:
		if not option.is_empty() and option not in result:
			result.append(option)
	return result


func _plan_label(text: String) -> void:
	var line := Panels.label(text, UiScale.ui(), Palette.ink_soft())
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plans.add_child(line)
	_plans.show()


## Quote known direct passages and connections. Only an ordinary first-leg
## confirmation can follow. Encounters and changes of season remain in play.
func _compare_roads(dest: String, state: WorldState) -> void:
	for child in _plans.get_children():
		_plans.remove_child(child)
		child.queue_free()
	_plans.hide()
	if dest == state.city or int(state.revealed.get(dest, 0)) < 1 or not CityLife.blocked_reason(state).is_empty():
		return
	var edges := Routes.graph(travel, state)
	var offers := Routes.offers(travel, state, dest, edges, true)
	# A closed direct passage can still be preferable to an open detour.
	if offers.is_empty() or offers[0].hops > 1:
		var hint := Routes.toward(travel, state, dest)
		match hint.kind:
			"ask":
				_plan_label(I18n.t("ui.track.ask") % _title.text)
			"blocked":
				_plan_label(Advice.blocked(hint, state))
			"prepare", "depart":
				var parts := PackedStringArray([I18n.t("ui.track.next") % I18n.t(db.get_record(hint.destination).name)])
				for reason in hint.reasons:
					parts.append(Advice.explain(reason, state, hint.opens))
				if offers.is_empty() or hint.kind == "prepare":
					_plan_label(" · ".join(parts))
	if offers.is_empty():
		return
	_plan_label(I18n.t("ui.map.compare") % I18n.t(db.get_record(state.city).name))
	for offer in _comparisons(offers):
		var stops := PackedStringArray()
		var modes := PackedStringArray()
		var wait := 0
		for leg in offer.legs:
			wait += leg.wait
			modes.append(I18n.t("ferry.prepaid") if Travel.prepaid(leg.route, leg.mode, state) else Advice.transport_name(leg.route, leg.mode))
			if leg.quote.destination != dest:
				stops.append(I18n.t(db.get_record(leg.quote.destination).name))
		var way := I18n.t("ui.map.direct") if stops.is_empty() else I18n.t("ui.map.change") % " → ".join(stops)
		var line := I18n.t("ui.map.quote") % [way," → ".join(modes),offer.days,Panels.money(offer.cost)]
		if wait > 0:
			line += " · " + I18n.t("ui.map.wait_days") % wait
		var first: Dictionary = offer.legs[0]
		var btn := Panels.styled_button(line,review_requested.emit.bind(first.route,first.mode))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.set_meta("first_stop",offer.stop)
		_plans.add_child(btn)
	_plans.show()


## The entry event sometimes opens in the middle of a conversation. Those
## cities have a short local story instead. Never reveal future event choices.
func _local_notes(city: Dictionary, level: int) -> String:
	if level < 2:
		return I18n.t("ui.map.rumour")
	var cid: String = city.id
	var key := "ui.map." + cid
	if not I18n.has(key):
		key = "city.%s.market.desc" % cid
	var lines := PackedStringArray()
	if I18n.has(key):
		lines.append("[b]%s[/b]" % I18n.t("ui.map.custom"))
		lines.append(I18n.t(key))
	elif level == 2:
		lines.append(I18n.t("ui.city.heard") % I18n.t(city.name))
	if level >= 3:
		var faiths := PackedStringArray()
		for id in city.get("faiths",[]):
			faiths.append(I18n.t("faith."+id))
		if not faiths.is_empty():
			lines.append("[b]%s[/b]   %s" % [I18n.t("ui.map.faith"),I18n.list(faiths)])
		var goods := PackedStringArray()
		for id in city.get("market",{}).get("goods",[]):
			if I18n.has("good.%s.name" % id):
				goods.append(I18n.t("good.%s.name" % id))
			if goods.size() == 4:
				break
		if not goods.is_empty():
			lines.append("[b]%s[/b]   %s" % [I18n.t("ui.map.goods"),I18n.list(goods)])
	return "\n".join(lines)


func _add_route_label(text: String, color: Color, is_new := false) -> void:
	var label := Panels.label(text, UiScale.ui(), color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Metrics.sm())
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if is_new: row.add_child(Panels.badge(I18n.t("ui.route.new_badge")))
	_routes.add_child(row)


## Keep the action row fixed while the authored intro and routes scroll.
func _fit_scroll() -> void:
	if _scroll == null or not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	custom_minimum_size = Vector2(minf(760, maxf(280, vp.x - 32)), minf(620, maxf(260, vp.y - 32)))
	size = custom_minimum_size
	_title.add_theme_font_size_override("font_size", mini(UiScale.title(), UiScale.ui() + 6) if vp.x < 760 else UiScale.title())


func restyle() -> void:
	if _scroll == null:
		return
	Panels.apply_card(self, "atlas")
	_title.add_theme_color_override("font_color", Palette.ink())
	for label in [_intel, _entry_hint, _routes_heading]:
		label.add_theme_font_size_override("font_size", UiScale.ui())
		label.add_theme_color_override("font_color", Palette.ink_soft())
	_body.add_theme_font_size_override("normal_font_size", UiScale.body())
	_body.add_theme_color_override("default_color", Palette.ink())
	_routes_heading.text = I18n.t("ui.known_routes")
	_close_btn.text = I18n.t("ui.close_map_card")
	Panels.style_button(_enter_btn)
	Panels.style_button(_close_btn)
	if _state != null:
		show_city(_city, _state)
	_fit_scroll()
