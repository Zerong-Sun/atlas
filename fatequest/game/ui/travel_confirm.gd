class_name TravelConfirm
extends PanelContainer

## Current passage information -> explicit confirmation -> transit animation. Selecting
## a mode is planning; pressing confirm is the state-changing departure.

const Road = preload("res://game/ui/road_advice.gd")
signal confirmed(route: Dictionary, mode: String)
signal cancelled()

var db: ContentDb
var travel: Travel
var _title: Label
var _intro: RichTextLabel
var inset := preload("res://game/map/passage_inset.gd").new()
var _facts: Label
var _confirm: Button
var _route: Dictionary = {}
var _mode := ""
var _scroll: ScrollContainer


func _ready() -> void:
	custom_minimum_size = Vector2(640, 430)
	clip_contents = true
	add_theme_stylebox_override("panel", Palette.panel_style())
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", Metrics.sm())
	add_child(root)
	_title = Panels.heading("")
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_title)
	_facts = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_facts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_facts)
	root.add_child(Panels.rule())
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_intro = RichTextLabel.new()
	_intro.bbcode_enabled = true
	_intro.fit_content = true
	_intro.scroll_active = false
	_intro.selection_enabled = true
	_intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro.add_theme_font_size_override("normal_font_size", UiScale.body())
	_intro.add_theme_color_override("default_color", Palette.ink())
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", Metrics.sm())
	_scroll.add_child(content)
	content.add_child(inset)
	content.add_child(_intro)
	root.add_child(Panels.reading_hint(_scroll))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Metrics.sm())
	root.add_child(row)
	row.add_child(Panels.translated_button("ui.think_again", func(): cancelled.emit()))
	_confirm = Panels.primary_button(I18n.t("ui.depart_confirm"), _emit_confirmed)
	_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_confirm)
	get_viewport().size_changed.connect(_fit_scroll)
	Panels.decorate(self, "atlas")


func setup(p_db: ContentDb, p_travel: Travel) -> void:
	db = p_db
	travel = p_travel


func open(route: Dictionary, mode: String, origin: String, state: WorldState,
		care_cost := 0) -> void:
	Panels.restyle_tree(self)
	_intro.add_theme_font_size_override("normal_font_size", UiScale.body())
	_intro.add_theme_constant_override("line_separation", Metrics.xs())
	_route = route
	_mode = mode
	_confirm.disabled = false
	var dest := travel.other_end(route, origin)
	var city := db.get_record(dest)
	var transport := Road.transport_name(route, mode)
	_title.text = I18n.t("ui.travel.title") % I18n.t(city.get("name", dest))
	var quote := travel.availability(route, state, WorldClock.new(state.jdn).month(), mode)
	_facts.text = I18n.t("ui.travel.facts") % [
		transport,
		quote.days,
		Panels.money(quote.cost),
	]
	_facts.text += "\n" + Road.confirmation(state, quote, care_cost)
	_scroll.scroll_vertical = 0
	# A ticket is not a window into the next scene.
	_intro.text = I18n.t("ui.travel.returning" if dest in state.visited else "ui.travel.first") % I18n.t(city.name)
	var movement := Road.scenery(route, db.get_record(mode))
	var details := I18n.t("ui.road_advice.estimate") % [
		Road.date(state.jdn + int(quote.days)), Road.danger(quote.risk)]
	details += "\n" + I18n.t("ui.road_advice.people_" + movement)
	var covered := travel.ticket_used(route,mode,state)
	if covered > 0:
		details += "\n" + I18n.t("craft.discount") % Panels.money(covered)
	if Travel.FirstFour.seats_reserved(state):
		details += "\n" + I18n.t("ferry.prepaid" if Travel.prepaid(route, mode, state) else "ferry.pass_on")
	if route.id == "rt-kilwa-sofala" and origin == "kilwa" and not state.once_fired.has("ev-kilwa-shoal"):
		details += "\n"+I18n.t("trail.sand.body")
	if Travel.Wayside.remaining(state) >= 0:
		details += "\n"+Road.appointment(state,quote.days)
	var reflection := Travel.Wayside.Help.reflection(state)
	if not reflection.is_empty():
		details += "\n"+I18n.t("ui.field.trail."+reflection+".body")
	var hazard := Travel.Wayside.Help.weather(route,state.jdn)
	if not hazard.is_empty():
		details += "\n"+I18n.t("trail."+hazard)
	for service in Travel.Wayside.Help.SERVICES:
		if Travel.Company.ready(state,route,service):
			details += "\n"+I18n.t("ui.field.trail."+service+".body")
	if Travel.Wayside.wrapped(state):
		details += "\n"+I18n.t("trail.packed.body")
	if Travel.Wayside.ferry_discount(state,route,mode) > 0:
		details += "\n"+I18n.t("trail.rebate")
	var contract := Market.Freight.active(state)
	if not contract.is_empty():
		details += "\n" + preload("res://game/ui/freight_board.gd").passage(db, state, contract, quote)
	var wages := Roster.new(db).wages_due(state, quote.days)
	if wages > 0:
		details += "\n" + I18n.t("ui.road_advice.wage") % Panels.money(wages)
	_intro.text = details + "\n\n" + _intro.text
	_confirm.text = I18n.t("ui.travel.confirm") % transport
	_fit_scroll()


## The prose window has a floor but the panel has a ceiling: at a large type
## step the fixed head + button row can already fill the panel, and a long
## entry chapter would push the confirm buttons out of reach. Measure what the
## fixed parts actually need and compress the scroll to fit, keeping at least
## two readable lines.
func _fit_scroll() -> void:
	if _scroll == null:
		return
	add_theme_stylebox_override("panel", Panels.card_style("atlas"))
	Panels.fit_panel(self, Vector2(760, 520))
	var vp := get_viewport_rect().size
	var cap := minf(vp.y - float(Metrics.xl()) * 3.0, 520.0)
	var scroll_min := float(_scroll.custom_minimum_size.y)
	var fixed := get_minimum_size().y - scroll_min
	var floor_h := float(UiScale.body()) * 2.0
	var want := clampf(scroll_min, floor_h, maxf(floor_h, cap - fixed))
	if absf(want - scroll_min) > 0.5:
		_scroll.custom_minimum_size = Vector2(0, want)


func _emit_confirmed() -> void:
	if not _confirm.disabled and not _route.is_empty() and not _mode.is_empty():
		# Disable before emitting: the receiver mutates world state
		# synchronously, and a double click must never buy the same leg twice.
		_confirm.disabled = true
		confirmed.emit(_route, _mode)
