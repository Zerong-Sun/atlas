extends Control

const FolioMotion = preload("res://game/fx/folio_motion.gd")
const FieldDesk = preload("res://game/ui/field_desk.gd")
const Soundings = preload("res://core/world/soundings.gd")
const NotebookView = preload("res://game/ui/journey_notebook.gd")
const FirstFour = preload("res://core/character/first_four.gd")
const TravellerStoryView = preload("res://game/ui/traveller_story.gd")
const Companions = preload("res://game/ui/companions.gd")
const Letters = preload("res://core/narrative/letters.gd")
const Trades = preload("res://core/character/trade_stories.gd")

const CityLifeCore = preload("res://core/city/city_life.gd")
const CharacterGeneratorCore = preload("res://core/character/character_generator.gd")
const MortalityCore = preload("res://core/life/mortality.gd")
const LegacyBookCore = preload("res://core/life/legacy_book.gd")
const DivinationCatalogCore = preload("res://core/divination/catalog.gd")
const VoyageLog = preload("res://core/world/voyage_log.gd")
const JourneyGuideCore = preload("res://core/world/journey_guide.gd")

## P1 shell: desk -> map -> travel + events. Deliberately plain; art lands in
## P2 (docs/ART_REQUIREMENTS.md). What matters here is that the kernel loop is
## reachable by a human: arrive, read an event, choose, hire a road, depart.

const MARGIN := 48.0
const START_JDN_Y := 1292
const START_COINS := 500000     # fen — the kernel keeps money in integers
const TREATMENT_COST := 1200
const TREATMENT_DAYS := 5

## A quiet epigraph for the opening leaf. Three of the five selections are
## from Yuan Zhen's "Ballad of the Merchant", so the poem that best states the
## game's mercantile restlessness remains the voice players hear most often.
## The text itself lives in i18n; these prefixes only define complete couplets.
const OPENING_VERSES := [
	"ui.boot.verse.yuanzhen_1",
	"ui.boot.verse.yuanzhen_2",
	"ui.boot.verse.yuanzhen_3",
	"ui.boot.verse.zhangji",
	"ui.boot.verse.libai",
]

## Resolved at runtime rather than referenced as a global identifier.
##
## `godot --script tests/foo.gd` does NOT register autoload globals, so a hard
## `AudioDirector.x()` makes main.gd fail to COMPILE under headless test — which
## is how a 6-hour CI hang happened: the scene failed to load, the test script
## carried on against a bare Control, and the SceneTree never reached quit().
##
## A scene should not be untestable because one optional subsystem is absent.
var _audio: Node = null
var _game_context: Node = null

func _audio_ready() -> bool:
	return _audio != null and is_instance_valid(_audio)

func _resolve_audio() -> void:
	if _audio_ready():
		return
	var tree := get_tree()
	if tree and tree.root:
		_audio = tree.root.get_node_or_null("AudioDirector")


func _resolve_game_context() -> void:
	if _game_context != null and is_instance_valid(_game_context):
		return
	var tree := get_tree()
	if tree and tree.root:
		_game_context = tree.root.get_node_or_null("GameContext")

var db := ContentDb.new()
var divination_catalog = DivinationCatalogCore.new()
var projection: MapProjection

var state: WorldState
var clock: WorldClock
var rng: Rng
var executor: EffectExecutor
var conditions: ConditionEvaluator
var events: EventMachine
var travel: Travel

var _map: Node2D
var _map_input: Control
var _desk: Control
var _hud: Hud
var _log: RichTextLabel
var _panel: VBoxContainer
var _city_life_layer: Control
var _craft := preload("res://game/ui/craft_desk.gd").new()
var _city_life_view: PanelContainer
var _city_view: Control
var _use_3d := OS.get_environment("FQ_3D") == "1"
var _melibar: Control
var _walk: Control
var _walk_restore: Dictionary = {}
var _dialog: PanelContainer
var _dialog_layer: Control
const SceneWork = preload("res://core/narrative/scene_work.gd")
var _scene_work: Control
var _port_shot: TextureRect
const Atmosphere = preload("res://game/fx/atmosphere.gd")
var _story_air: Atmosphere
var _travel_air: Atmosphere
var _south_market: Control
var _city_table: Control
var _parlor: Control
var _street: Control
var _current_event: Dictionary = {}
var _last_modal: Control
var _modal_focus_history: Dictionary = {}
var _controls: HFlowContainer
## The right spine: the bag and party buttons, kept apart from the top bar so
## the map art and the top-right city labels stay visible.
var _right_spine: VBoxContainer
## The bottom docks, kept so a font change can re-measure their height instead
## of leaving them at the 150 px that only ever suited the NORMAL step.
var _journal_toggle: Button
var _journal_open := false
var _log_wrap: PanelContainer
var _panel_wrap: PanelContainer
## Kept separately from the panel content so a newly opened action surface can
## always start at its first action.  In particular, a traveller returning to
## the road list must never inherit the scroll position of city errands and
## mistake the panel for a dead end.
var _panel_scroll: ScrollContainer

## Drag-to-resize for the bottom docks (OPTIMIZATION_PLAN §5): a grab rail on
## each panel's top edge. Per-key heights in px persist to user://ui.cfg under
## [dock]; a missing entry means "use Metrics.dock_height()".
const DOCK_HANDLE_H := 10.0
const DOCK_MAX_FRAC := 0.80
enum RoadPanelOrigin { MAP, CITY, ARRIVAL, RESUME }
var _dock_h: Dictionary = {}
var _dock_handles: Dictionary = {}
var _dragging_dock := ""
var _market: Market
var _market_view: PanelContainer
var _market_layer: Control
var _bag: Dictionary = {}
var _settings: Dictionary = {}
var _codex_layer: Control
var _codex_view: PanelContainer
var _book_layer: Control
var _book_view: PanelContainer
var _archetype_id: String = ""
var _roster: Roster
var _party: Dictionary = {}
var _hire_ui: HireContract
var _ending: Ending
var _ending_ui: Dictionary = {}
var _transit_layer: Control
var _transit_tex: TextureRect
var _transit_label: Label
var _transit_day: Label
var _transit_progress: ProgressBar
var _transit_chart: Control
var _transit_hint: Label
var _transit_tween: Tween
var _transit_days := 0
var _transit_hold := false
var _transit_skip := false
var _last_transit_day := -1
var _transit_on_done: Callable = Callable()
var _transit_generation := 0
var _draw_rng: Rng
var _drawn_archetype: Dictionary = {}
var _draw_candidates: Array = []
var _opening_slate: Array = []
var _more_available := false
var _selected_slot := ""
var _active_slot := ""
var _draw_count := 0
var _character_confirmed := false
var _draw_card: VBoxContainer
var _desk_intro_nodes: Array[Control] = []
var _city_detail_layer: Control
var _city_detail_card: PanelContainer
var _travel_confirm_layer: Control
var _travel_confirm: PanelContainer
var _save_layer: Control
var _save_manager: PanelContainer
var _lesson_layer: Control
var _lesson_ui: PanelContainer
var _lesson_event: Dictionary = {}
var _lesson_choice_index := -1
var _lesson_method := ""
var _lesson_annex := false
var _annex_layer: Control
var _annex_view: PanelContainer
var _run_rng_seed := ""
var _reading_checkpoint: Dictionary = {}
var _pending_award := ""
var _pending_chapter := false
var _pending_roster := false
var _pending_pages_in_sequence := 0
var _result_then_chain := false  ## a result page is up; dismissing it fires the queued chain


func _ready() -> void:
	_resolve_audio()
	_resolve_game_context()
	# A new installation has no ui.cfg. The language identifier defaults to
	# "zh" even while its dictionaries are empty, so checking lang() alone
	# skipped loading every string on the player's first launch.
	I18n.load_lang("zh")
	UiScale.load_prefs()
	theme = Panels.ui_theme()
	_load_dock_heights()
	var n := db.load_all()
	divination_catalog.configure(db.get_table("divination_catalog"))
	DivinationData.bind(db)
	DivinationBootstrap.register_all()

	projection = MapProjection.from_config()

	print("[boot] records: %d | cities: %d | routes: %d | methods: %s"
		% [n, db.cities().size(), db.get_table("routes").size(), str(DivinationRegistry.ids())])
	print("[boot] missing i18n keys: %d" % I18n.missing_keys().size())

	# Control.size is still (0,0) during _ready(); absolute positions based on it
	# shove the desk off-screen. Defer until after the full-rect layout pass.
	call_deferred("_finish_boot")


func _finish_boot() -> void:
	_apply_projection()
	_build_desk()
	# The desk is the only phase before a traveller has a culture or city. Use a
	# neutral one-shot theme here, then hand off to the culture/scene mix once a
	# run actually starts.
	if _audio_ready() and _audio.has_method("play_intro"):
		_audio.play_intro()


func _apply_projection() -> void:
	# Inset the drawable area. Zayton and Kinsay sit at ~120E, within a degree
	# of the bbox edge, so a flush-to-edge projection clips the corridor's
	# terminus and its labels straight off the screen.
	var w := maxf(size.x, 640.0)
	var h := maxf(size.y, 480.0)
	# Reserve exactly as much as the bottom docks actually occupy. This was
	# hard-coded to 150, the same guess the docks themselves used to make, so
	# raising the type size buried the southern cities under the journal.
	# A player who drags the docks taller gets the same map courtesy.
	var camera_geo := Vector2.ZERO
	if _map != null:
		camera_geo = projection.to_geo(_map.to_map(_map_centre()))
	projection.set_viewport(w - MARGIN * 2.0, h - _dock_floor() - MARGIN)
	projection.origin = Vector2(MARGIN, MARGIN)
	_sync_map_input_surface()
	if _map != null and is_instance_valid(_map) and _map.has_method("on_projection_changed"):
		_map.on_projection_changed()
		_map.center_at(camera_geo)


func _sync_map_input_surface() -> void:
	if _map_input == null or not is_instance_valid(_map_input) or projection == null:
		return
	# Keep the surface at canvas origin so GUI event positions use the same
	# coordinates as Node2D map input. The handler rejects the outer margin.
	_map_input.position = Vector2.ZERO
	_map_input.size = projection.origin + Vector2(projection.width, projection.height)


func _build_desk() -> void:
	# A fixed seed makes the opening draw reproducible for playtests: run with
	# `-- --seed=polo-2026-08-07` and every player is offered the same set.
	# Without --seed the draw stays non-deterministic as before.
	var draw_seed := _fixed_draw_seed()
	if _draw_rng == null:
		_draw_rng = Rng.new(draw_seed if draw_seed != "" \
			else "opening-draw:%d" % Time.get_ticks_usec())
	# Parchment plate so a blank dark window cannot be mistaken for a hang.
	var bg := TextureRect.new()
	bg.name = "BootBg"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parchment := MapArt.desk_parchment()
	if parchment != null:
		bg.texture = parchment
		Panels.soften(bg)
	else:
		# ColorRect fallback if desk art is missing.
		var solid := ColorRect.new()
		solid.name = "BootBg"
		solid.color = Color("2a241c")
		solid.set_anchors_preset(Control.PRESET_FULL_RECT)
		solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(solid)
		bg = null
	if bg != null:
		add_child(bg)

	var center := CenterContainer.new()
	center.name = "BootCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var scroll := ScrollContainer.new()
	scroll.name = "BootScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	center.add_child(scroll)

	_desk = VBoxContainer.new()
	_desk.name = "BootDesk"
	_desk.alignment = BoxContainer.ALIGNMENT_CENTER
	_desk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desk.add_theme_constant_override("separation", Metrics.sm())
	scroll.add_child(_desk)
	var desk_paper := Panels.card_style("book")
	desk_paper.content_margin_left = 24
	desk_paper.content_margin_right = 24
	desk_paper.content_margin_top = 20
	desk_paper.content_margin_bottom = 20
	scroll.add_theme_stylebox_override("panel", desk_paper)

	# The first leaf leads straight to three complete traveller candidates.
	var frame := Panels.ReadingOrnament.new()
	frame.name = "DeskFrame"
	frame.kind = "cover"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(frame)
	scroll.resized.connect(func(): frame.custom_minimum_size = scroll.size)
	_desk.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var opening_leaf := VBoxContainer.new()
	opening_leaf.name = "OpeningLeaf"
	opening_leaf.add_theme_constant_override("separation", Metrics.md() + 3)
	_desk.add_child(opening_leaf)

	# Two typographic sizes. The first line follows the chosen language.
	var title := VBoxContainer.new()
	title.name = "BootTitle"
	title.draw.connect(func():
		if UiScale.high_contrast or title.size.x < 430:
			return
		if I18n.lang() == "en":
			var y := title.size.y - 38.0
			Panels.Art.place(title, Panels.Art.BOUGH, Rect2(74, y, 66, 36))
			Panels.Art.place(title, Panels.Art.FLIGHT, Rect2(title.size.x - 142, y, 66, 38))
			return
		Panels.Art.place(title, Panels.Art.BIRD, Rect2(title.size.x - 95, 0, 80, title.size.y))
		title.draw_set_transform(Vector2(109, 0), 0, Vector2(-1, 1))
		Panels.Art.place(title, Panels.Art.FLIGHT, Rect2(6, 5, 93, title.size.y - 8))
		title.draw_set_transform(Vector2.ZERO))
	title.add_theme_constant_override("separation", 0)
	var chinese := I18n.lang() == "zh"
	var display_size := mini(UiScale.title() + (30 if chinese else 12), 64 if chinese else 46)
	for title_line in [
		{"text": I18n.t("ui.boot.title_a"), "size": display_size},
		{"text": I18n.t("ui.boot.title_b"), "size": UiScale.body() + (7 if chinese else 12)},
	]:
		var title_label := Panels.label(String(title_line.text),
			int(title_line.size), Palette.accent() if title.get_child_count() == 0 else Palette.ink_soft())
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_label.add_theme_font_override("font", Panels.title_font())
		title.add_child(title_label)
	opening_leaf.add_child(title)

	var introduction := Panels.translated_label("ui.folio.tagline",
		UiScale.ui(), Palette.ink_soft())
	introduction.name = "GameIntroduction"
	introduction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	introduction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	introduction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opening_leaf.add_child(introduction)

	opening_leaf.add_child(_opening_epigraph())
	var compass := Control.new()
	compass.custom_minimum_size.y = 38
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(func(): _draw_compass(compass))
	compass.resized.connect(compass.queue_redraw)
	opening_leaf.add_child(compass)

	var all_slots := SaveGame.list_slots()
	var existing_slots := all_slots.filter(
		func(head): return String(head.get("status", "ok")) == "ok")
	if not existing_slots.is_empty():
		var slot := String(existing_slots[0].get("slot", "auto"))
		var head: Dictionary = existing_slots[0]
		var person := str(head.get("person_name", ""))
		var label := I18n.t(person) if not person.is_empty() and I18n.has(person) else SaveManager.slot_name(slot)
		var resume_key := "ui.desk.finished" if head.get("retired", false) else "ui.save.resume"
		var cont := Panels.primary_button(I18n.t(resume_key) % [
			label, _city_name(String(head.get("city", "")))], Callable())
		cont.name = "ContinueJourney"
		cont.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cont.pressed.connect(func():
			if not _begin_loaded(slot):
				_show_desk_load_error(slot))
		opening_leaf.add_child(cont)
	elif OS.get_user_data_dir().get_file() == "FateQuest P2":
		var prior := OS.get_user_data_dir().get_base_dir().path_join("FateQuest P1/saves/auto.fqsave")
		if FileAccess.file_exists(prior) and all_slots.is_empty() \
				and not FileAccess.file_exists(SaveGame.backup_path("auto")):
			var resume_old := Panels.styled_button(I18n.t("ui.boot.import_p1"), func():
				if not SaveGame.import_previous_auto(prior) or not _begin_loaded("auto"):
					_show_desk_load_error("P1"))
			opening_leaf.add_child(resume_old)

	if not all_slots.is_empty():
		var resume := Panels.styled_button(I18n.t("ui.save.choose"), _open_save_manager)
		resume.name = "ChooseSave"
		opening_leaf.add_child(resume)

	_more_available = FirstFour.unlocked()
	var begin_new := Panels.styled_button(I18n.t("ui.boot.begin_new"), _draw_character)
	begin_new.name = "BeginNewJourneyButton"
	begin_new.set_meta("primary_action", existing_slots.is_empty())
	Panels.style_button(begin_new)
	opening_leaf.add_child(begin_new)
	var choose := Panels.styled_button(I18n.t("ui.folio.start"), _toggle_departures)
	choose.name = "ChooseOrigin"
	opening_leaf.add_child(choose)
	choose.visible = _more_available
	if _more_available:
		# Make room for the two unlocked actions inside the book's border.
		opening_leaf.add_theme_constant_override("separation", Metrics.xs())
		var others := MenuButton.new()
		others.name = "OtherTravellers"
		others.text = I18n.t("first.more")
		others.flat = false
		Panels.style_button(others)
		var people := FirstFour.other_names(db)
		for person in people:
			var line := FirstFour.line_for_person(person.id)
			others.get_popup().add_item(I18n.t(person.name) + "  →  " + _city_name(FirstFour.PEOPLE[line].to))
		others.get_popup().index_pressed.connect(func(i: int): _other_traveller(people[i]))
		opening_leaf.add_child(others)
	for action in [begin_new, choose]:
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		action.custom_minimum_size.x = minf(Metrics.scaled(270), maxf(180, get_viewport_rect().size.x - 142))
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var departures := MenuButton.new()
	departures.name = "RegionalDepartures"
	departures.text = I18n.t("port.select")
	departures.flat = false
	Panels.style_button(departures)
	departures.add_theme_font_size_override("font_size", UiScale.body())
	var menu := departures.get_popup()
	for role: Dictionary in db.get_table("archetypes"):
		if not _more_available or not role.has("regionalStart"):
			continue
		var start := String(role.regionalStart.start)
		menu.add_item(_city_name(start) + "  ·  " + I18n.t(role.name))
		menu.set_item_metadata(menu.item_count - 1, role.id)
	menu.index_pressed.connect(func(index: int):
		_begin_region(String(menu.get_item_metadata(index))))
	opening_leaf.add_child(departures)

	var walk_start := Panels.styled_button(I18n.t("walk.start"), _begin_kinsay.bind(true))
	walk_start.name = "BeginKinsayButton"
	opening_leaf.add_child(walk_start)

	var port_start := Panels.styled_button("刺桐港 · 一船胡椒，谁拿大头？" if I18n.lang() == "zh"
		else "Zayton · A cargo of pepper", _begin_zayton.bind(true))
	port_start.name = "BeginZaytonButton"
	opening_leaf.add_child(port_start)

	for action in [departures, walk_start, port_start]:
		action.hide()
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var links := HBoxContainer.new()
	links.name = "DeskLinks"
	links.alignment = BoxContainer.ALIGNMENT_CENTER
	links.add_theme_constant_override("separation", Metrics.xl())
	links.add_child(Panels.index_row(Panels.translated_button("ui.books_desk", func(): _open_book())))
	links.add_child(Panels.index_row(Panels.translated_button("ui.settings", _open_desk_settings)))
	var games := Panels.index_row(Panels.translated_button("parlor.title", _open_parlor))
	games.name = "FreePlay"
	links.add_child(games)
	opening_leaf.add_child(links)
	_desk_intro_nodes.assign([opening_leaf])
	_draw_card = VBoxContainer.new()
	_draw_card.name = "CharacterDrawCard"
	_draw_card.add_theme_constant_override("separation", Metrics.xs())
	_desk.add_child(_draw_card)
	if not get_viewport().size_changed.is_connected(_sync_boot_layout):
		get_viewport().size_changed.connect(_sync_boot_layout)
	_sync_boot_layout()


func _draw_compass(strip: Control) -> void:
	var mid := strip.size * 0.5
	var copper := Palette.ink() if UiScale.high_contrast else Palette.GOLD
	for side in [-1, 1]:
		strip.draw_line(mid + Vector2(side * 25, 0), mid + Vector2(side * strip.size.x * 0.43, 0), copper, 1, true)
	strip.draw_arc(mid, 13, 0, TAU, 48, copper, 1, true)
	for i in 8:
		var ray := Vector2.UP.rotated(i * PI / 4)
		var tip := mid + ray * (19 if i % 2 == 0 else 11)
		strip.draw_colored_polygon(PackedVector2Array([mid, mid + ray.orthogonal() * 4, tip]), Palette.accent())
		strip.draw_colored_polygon(PackedVector2Array([mid, mid - ray.orthogonal() * 4, tip]), copper)
	strip.draw_circle(mid, 3, Palette.ink() if UiScale.high_contrast else Palette.VERMILION)


func _open_parlor() -> void:
	if state != null or is_instance_valid(_parlor): return
	_parlor = preload("res://game/minigames/parlor.gd").new()
	_parlor.db = db
	_parlor.catalogue = divination_catalog
	add_child(_parlor)


func _toggle_departures() -> void:
	if not _more_available or state != null:
		return
	var leaf := _desk.get_node("OpeningLeaf")
	var choosing: bool = not leaf.get_node("BeginKinsayButton").visible
	for action in leaf.get_children():
		if action.name in [&"BootTitle", &"OpeningVerse"]:
			continue
		action.visible = choosing == (action.name in [&"BeginKinsayButton", &"BeginZaytonButton", &"RegionalDepartures"])
	var choose := leaf.get_node("ChooseOrigin") as Button
	choose.show()
	choose.text = I18n.t("ui.boot.back_to_desk" if choosing else "ui.folio.start")
	leaf.move_child(choose, -1 if choosing else leaf.get_node("BeginNewJourneyButton").get_index() + 1)
	if choosing:
		leaf.get_node("BeginKinsayButton").grab_focus()
	else:
		choose.grab_focus()


func _open_desk_settings() -> void:
	if _settings.is_empty():
		_build_settings()
		Panels.make_dismissable(_settings.layer, _settings.panel, func(): _settings.layer.hide())
		_settings.layer.visibility_changed.connect(func():
			if state == null and is_inside_tree() and not _settings.layer.visible and is_instance_valid(_desk):
				for key in ["BootCenter", "BootBg"]:
					var old := get_node(key)
					remove_child(old)
					old.queue_free()
				_desk = null
				_build_desk()
				_settings.layer.move_to_front()
				_desk.get_node("OpeningLeaf/DeskLinks").get_child(1).grab_focus())
	FolioMotion.present(_settings.layer)


## The desk has a finite reading viewport; oversized type can scroll, and
## candidate cards reflow instead of pushing the accept action off-screen.
func _sync_boot_layout() -> void:
	var scroll := get_node_or_null("BootCenter/BootScroll") as ScrollContainer
	if scroll == null or _desk == null or not is_instance_valid(_desk):
		return
	var viewport := get_viewport_rect().size
	var drawing := _draw_card.get_child_count() > 0
	var frame := get_node("BootCenter/DeskFrame") as Panels.ReadingOrnament
	frame.visible = not drawing
	var w := minf(1120.0 if drawing else 524.0 * Metrics.factor(), maxf(280.0, viewport.x - 48.0))
	var h := minf(500.0 * Metrics.factor() if drawing else 564.0 * Metrics.factor(), maxf(200.0, viewport.y - 48.0))
	frame.gutter = 0 if drawing or UiScale.high_contrast or viewport.x < w + 450 else floorf(minf(h * 0.90, viewport.x - w - 72))
	frame.queue_redraw()
	var paper := scroll.get_theme_stylebox("panel")
	paper.content_margin_left = frame.gutter + 28
	paper.content_margin_right = 28
	scroll.custom_minimum_size = Vector2(w + frame.gutter, h)
	var cards := _draw_card.get_node_or_null("CharacterCandidates") as GridContainer
	if cards != null:
		var columns := clampi(int((w - 56.0) / 254.0), 1, cards.get_child_count())
		cards.columns = 2 if columns == 3 and cards.get_child_count() == 4 else columns


func _opening_epigraph() -> Control:
	var box := VBoxContainer.new()
	box.name = "OpeningVerse"
	box.add_theme_constant_override("separation", 2)
	var verse_rng := _draw_rng.fork("opening-verse")
	var prefix: String = OPENING_VERSES[verse_rng.next_int(OPENING_VERSES.size())]

	var lines := Panels.label("%s\n%s" % [
		I18n.t("%s.line_1" % prefix), I18n.t("%s.line_2" % prefix)],
		UiScale.body(), Palette.ink())
	lines.name = "OpeningVerseLines"
	lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_theme_constant_override("line_spacing", 5)
	box.add_child(lines)

	var source := Panels.label("—— %s" % I18n.t("%s.source" % prefix),
		UiScale.ui(), Palette.ink_faint())
	source.name = "OpeningVerseSource"
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(source)
	return box


func _draw_character() -> void:
	if state != null or _desk == null:
		return
	# One slate per visit to the desk, including back and settings.
	if _opening_slate.is_empty():
		_opening_slate = FirstFour.slate(db, _draw_rng.fork("slate:0"))
	if _opening_slate.size() == 4:
		_show_candidates(_opening_slate)


func _other_traveller(person: Dictionary) -> void:
	if not _more_available or state != null or person not in FirstFour.other_names(db):
		return
	var line := FirstFour.line_for_person(person.id)
	_show_candidates([FirstFour.candidate(db, _draw_rng.fork(person.id), line)])


func _show_candidates(candidates: Array) -> void:
	if not _more_available and candidates != _opening_slate:
		return
	if state != null or _desk == null or candidates.is_empty():
		return
	_draw_candidates = candidates.duplicate(true)
	_draw_count += 1
	_drawn_archetype = _draw_candidates[0] if candidates.size() == 1 else {}
	_selected_slot = ""
	for intro in _desk_intro_nodes:
		if is_instance_valid(intro):
			intro.visible = false
	for child in _draw_card.get_children():
		_draw_card.remove_child(child)
		child.queue_free()
	var title_panel := PanelContainer.new()
	title_panel.name = "CharacterDrawHeading"
	title_panel.add_theme_stylebox_override("panel", Palette.panel_style())
	var heading_box := VBoxContainer.new()
	heading_box.add_theme_constant_override("separation", Metrics.xs())
	title_panel.add_child(heading_box)
	var title := Panels.heading(I18n.t("ui.boot.choose_traveller" if candidates.size() > 1 else "ui.save.choose"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading_box.add_child(title)
	var rule := Panels.label(I18n.t("ui.boot.bound"), UiScale.ui(), Palette.ink_soft())
	if candidates.size() > 1 and not _more_available:
		rule.text += "\n" + I18n.t("first.lock")
	rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading_box.add_child(rule)
	_draw_card.add_child(title_panel)
	var cards := GridContainer.new()
	cards.name = "CharacterCandidates"
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("h_separation", Metrics.sm())
	cards.add_theme_constant_override("v_separation", Metrics.sm())
	var group := ButtonGroup.new()
	for candidate in _draw_candidates:
		cards.add_child(_character_candidate_card(candidate, group))
	_draw_card.add_child(cards)
	if Motion.allows(Motion.Kind.MOVE):
		for index in cards.get_child_count():
			var card := cards.get_child(index) as Control
			card.modulate.a = 0.0
			card.pivot_offset_ratio = Vector2(0.5, 0.0)
			var deal := card.create_tween().set_parallel()
			var delay := Motion.dur(0.055 * index)
			deal.tween_property(card, "modulate:a", 1.0, Motion.dur(0.20)).set_delay(delay)
			deal.tween_method(func(t: float):
				card.rotation = lerpf(0.014 * (index - 1), 0, t)
				card.scale = Vector2.ONE * lerpf(0.95, 1, t),
				0.0, 1.0, Motion.dur(0.30)).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var actions := HFlowContainer.new()
	actions.name = "CharacterDrawActions"
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", Metrics.sm())
	actions.add_child(Panels.translated_button("ui.boot.back_to_desk", _return_to_opening))
	var slots := OptionButton.new()
	slots.name = "JourneySlot"
	slots.accessibility_name = I18n.t("ui.save.choose")
	Panels.style_button(slots)
	slots.add_theme_font_size_override("font_size", UiScale.body())
	slots.add_item(I18n.t("ui.save.choose"))
	slots.set_item_disabled(0, true)
	for slot in SaveGame.journey_slots():
		var occupied: bool = SaveGame.inspect_slot(slot).status != "empty"
		slots.add_item(SaveManager.slot_name(slot) + (" · " + I18n.t("ui.save.used") if occupied else ""))
		slots.set_item_metadata(slots.item_count - 1, slot)
		slots.set_item_disabled(slots.item_count - 1, occupied)
	slots.select(0)
	slots.item_selected.connect(_select_journey_slot.bind(slots))
	actions.add_child(slots)
	var depart := Panels.primary_button(I18n.t("ui.boot.depart"), _confirm_character_draw)
	depart.name = "Depart"
	depart.disabled = true
	actions.add_child(depart)
	_draw_card.add_child(actions)
	_sync_boot_layout()
	var scroll := get_node_or_null("BootCenter/BootScroll") as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 0
	call_deferred("_focus_first_character_choice")


func _focus_first_character_choice() -> void:
	if _desk == null or _draw_card == null or _draw_candidates.is_empty():
		return
	var cards := _draw_card.get_node_or_null("CharacterCandidates") as GridContainer
	if cards == null or cards.get_child_count() == 0:
		return
	var accept := cards.get_child(0).find_child("AcceptCharacterButton", true, false) as Button
	if accept != null and accept.visible:
		accept.grab_focus()
	else:
		_draw_card.get_node("CharacterDrawActions/JourneySlot").grab_focus()


func _return_to_opening() -> void:
	if _desk == null or state != null:
		return
	_draw_candidates.clear()
	_drawn_archetype = {}
	_selected_slot = ""
	for child in _draw_card.get_children():
		_draw_card.remove_child(child)
		child.queue_free()
	var opening_leaf := _desk.get_node_or_null("OpeningLeaf") as Control
	if opening_leaf != null:
		opening_leaf.visible = true
		var begin := opening_leaf.get_node_or_null("BeginNewJourneyButton") as Button
		if begin != null and begin.is_visible_in_tree():
			begin.grab_focus()
		else:
			opening_leaf.get_node("ChooseOrigin").grab_focus()
	_sync_boot_layout()


func _character_candidate_card(candidate: Dictionary, group: ButtonGroup) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.set_meta("folio_region", str(candidate.get("culture", "")))
	panel.set_meta("candidate_id", String(candidate.get("candidate_id", "")))
	Panels.apply_card(panel, "story")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Metrics.xs())
	panel.add_child(box)
	var character_name := Panels.heading(I18n.t(String(candidate.get("person_name", ""))))
	character_name.name = "CharacterName"
	character_name.add_theme_font_size_override("font_size", UiScale.body() + 5)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", Metrics.sm())
	name_row.add_child(Panels.Art.emblem(45))
	character_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(character_name)
	box.add_child(name_row)
	var role := Panels.label(I18n.t(String(candidate.get("name", ""))),
		UiScale.body(), Palette.ink())
	role.name = "CharacterRole"
	box.add_child(role)
	box.add_child(Panels.rule())
	# Keep the first scene, abilities and resources for the journey itself.
	var line := FirstFour.line_of(candidate)
	var background := "first." + line + ".origin" if not line.is_empty() else "ui.origin." + str(candidate.id)
	var description := Panels.label(I18n.t(background), UiScale.ui(), Palette.ink_soft())
	description.name = "CharacterDescription"
	box.add_child(description)
	var goal_label := Panels.label(I18n.t("ui.boot.destination") % _city_name(
		String(candidate.goal.target)), UiScale.body(), Palette.ink())
	goal_label.name = "CharacterGoal"
	box.add_child(goal_label)
	for child in box.get_children():
		if child is Label:
			child.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var accept := Panels.styled_button(I18n.t("ui.boot.select") % character_name.text,
		_choose_character.bind(candidate, _draw_count))
	accept.name = "AcceptCharacterButton"
	accept.button_group = group
	accept.toggle_mode = true
	accept.visible = _draw_candidates.size() > 1
	accept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(accept)
	return panel


func _choose_character(candidate: Dictionary, draw_number: int) -> void:
	if _character_confirmed or state != null or draw_number != _draw_count \
		or not _draw_candidates.has(candidate):
		return
	_drawn_archetype = candidate
	_update_departure()


func _select_journey_slot(index: int, slots: OptionButton) -> void:
	if state != null or not slots.is_inside_tree() or index <= 0 or index >= slots.item_count \
			or slots.is_item_disabled(index):
		return
	_selected_slot = str(slots.get_item_metadata(index))
	_update_departure()


func _update_departure() -> void:
	var depart := _draw_card.get_node("CharacterDrawActions/Depart") as Button
	depart.disabled = _drawn_archetype.is_empty() or _selected_slot.is_empty()
	if not depart.disabled:
		depart.text = I18n.t("ui.boot.depart_as") % I18n.t(_drawn_archetype.person_name)


func _confirm_character_draw() -> void:
	if _character_confirmed or state != null or _drawn_archetype.is_empty() \
			or _drawn_archetype not in _draw_candidates or not SaveGame.numbered(_selected_slot):
		return
	if not _more_available and _drawn_archetype not in _opening_slate:
		return
	if SaveGame.inspect_slot(_selected_slot, true).status != "empty":
		_start_failed()
		return
	_character_confirmed = true
	_active_slot = _selected_slot
	_begin(_drawn_archetype)


func _start_failed() -> void:
	_character_confirmed = false
	_active_slot = ""
	_show_candidates(_draw_candidates)
	var warning := Panels.label(I18n.t("ui.save.start_failed"), UiScale.ui(), Palette.loss())
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_draw_card.add_child(warning)


func _begin_region(role_id: String) -> void:
	var role := db.get_record(role_id)
	if not _more_available or not role.has("regionalStart") or state != null:
		return
	var candidates := CharacterGeneratorCore.generate_slate(
		[CharacterGeneratorCore.regional_role(role)], [db.get_record("era-1325")],
		db.get_table("character_names"), _draw_rng.fork("regional:" + role_id), 1)
	if not candidates.is_empty():
		_show_candidates(candidates)


func _begin_zayton(from_desk := false) -> void:
	if from_desk and not _more_available:
		return
	# Start this vignette on arrival. Keep the standard merchant origin intact.
	var candidates := CharacterGeneratorCore.generate_slate([db.get_record("merchant")],
		[db.get_record("era-1292")], db.get_table("character_names"), _draw_rng.fork("zayton"), 1)
	if not candidates.is_empty():
		var merchant: Dictionary = candidates[0].duplicate(true)
		merchant["start"] = "zayton"
		if from_desk:
			_show_candidates([merchant])
		else:
			_begin(merchant)


func _begin_kinsay(from_desk := false) -> void:
	if from_desk and not _more_available:
		return
	var candidates := CharacterGeneratorCore.generate_slate([db.get_record("cartographer")],
		[db.get_record("era-1292")], db.get_table("character_names"), _draw_rng.fork("kinsay"), 1)
	if not candidates.is_empty():
		if from_desk:
			_show_candidates(candidates)
		else:
			_begin(candidates[0])


func _close_desk() -> void:
	if _audio_ready() and _audio.has_method("stop_intro"):
		_audio.stop_intro(0.8)
	for node_name in ["BootCenter", "BootBg"]:
		var node := get_node_or_null(node_name)
		if node:
			node.hide()
			node.queue_free()
	_desk = null
	_draw_candidates = []
	_opening_slate = []
	_drawn_archetype = {}


func _begin(archetype: Dictionary) -> void:
	if state != null:
		return
	_pending_award = ""
	_pending_chapter = false
	_pending_roster = false
	var start_date: Dictionary = archetype.get("start_date", {
		"year": START_JDN_Y, "month": 4, "day": 11})
	clock = WorldClock.new(GameDate.from_gregorian(int(start_date.get("year", START_JDN_Y)),
		int(start_date.get("month", 4)), int(start_date.get("day", 11))).jdn)
	_run_rng_seed = "run:%s:%d" % [archetype.get("candidate_id", archetype.get("id", "x")),
		clock.date.jdn]
	rng = Rng.new(_run_rng_seed)
	executor = EffectExecutor.new()
	conditions = ConditionEvaluator.new(db)
	events = EventMachine.new(db, conditions, executor)
	travel = Travel.new(db, executor, conditions)
	_market = Market.new(db)
	_roster = Roster.new(db)
	_ending = Ending.new(db)

	_walk_restore = {}
	state = WorldState.new()
	_archetype_id = String(archetype.get("id", ""))
	state.seed = rng_seed(archetype)
	state.city = archetype.get("start", "tauris")
	state.jdn = clock.date.jdn
	state.coins = int(archetype.get("startKit", {}).get("coins", START_COINS))
	state.faith = archetype.get("faith", "latin")
	var birth: Dictionary = archetype.get("birth", {})
	var birth_year := int(birth.get("year", int(start_date.get("year", START_JDN_Y))
		- (18 + rng.fork("birth-age").next_int(43))))
	var birth_month := int(birth.get("month", 1 + rng.fork("birth-month").next_int(12)))
	var birth_day := int(birth.get("day", 1 + rng.fork("birth-day").next_int(28)))
	state.birthdate_jdn = GameDate.from_gregorian(
		birth_year, birth_month, birth_day).jdn
	state.character = {
		"archetype_id": _archetype_id,
		"first_line": FirstFour.line_of(archetype),
		"person_name": String(archetype.get("person_name", "")),
		"background": String(archetype.get("culture", "latin")),
		"faith": String(archetype.get("faith", "latin")),
		"start_city": String(state.city),
		"goal": archetype.get("goal", {}).duplicate(true),
		"era_id": String(archetype.get("era_id", "era-1292")),
		"age_at_start": int(birth.get("age", int(start_date.get("year", START_JDN_Y)) - birth_year)),
		"birth_year": birth_year,
		"birth_month": birth_month,
		"birth_day": birth_day,
	}
	for l in archetype.get("startKit", {}).get("languages", []):
		if String(l) not in state.languages:
			state.languages.append(String(l))
	for it in archetype.get("startKit", {}).get("items", []):
		if String(it) not in state.items:
			state.items.append(String(it))
	if archetype.has("fate"):
		state.fate = (archetype.get("fate", {}) as Dictionary).duplicate(true)
	else:
		for key in archetype.get("bonus", {}):
			state.fate[String(key)] = clampi(int(state.fate.get(String(key), 15))
				+ int(archetype["bonus"][key]), 0, 31)
		for key in archetype.get("malus", {}):
			state.fate[String(key)] = clampi(int(state.fate.get(String(key), 15))
				+ int(archetype["malus"][key]), 0, 31)

	var opening_effects: Array = [{
		"op": "reveal_city", "value": String(state.city), "level": 3,
		"reason": "character-start-city",
	}]
	var past: Dictionary = archetype.get("opening_past", {})
	if not past.is_empty():
		# Funds and fate already came from the original candidate snapshot.
		state.character["opening_past"] = past.duplicate(true)
		if int(past.cargo) != 0:
			opening_effects.append({"op": "cargo_slots", "value": int(past.cargo),
				"reason": "character-starting-panniers"})
	for known_city in archetype.get("knownCities", []):
		opening_effects.append({
			"op": "reveal_city", "value": String(known_city), "level": 1,
			"reason": "character-background-knowledge",
		})
	for known_route in archetype.get("knownRoutes", []):
		opening_effects.append({
			"op": "reveal_route", "value": String(known_route), "level": 1,
			"reason": "character-background-road-knowledge",
		})
	executor.execute(state, opening_effects, {
		"rng": rng, "event_id": "character-opening-knowledge"})
	# Every origin needs one real road out. Revealing a neighbouring city alone
	# does not reveal its route, and some backgrounds start with no known route.
	var has_exit := false
	for route in travel.routes_from(state.city):
		if travel.is_route_known(route, state):
			has_exit = true
			break
	if not has_exit:
		var first_road := _opening_road_toward(String(archetype.get("goal", {}).get("target", "")))
		if not first_road.is_empty():
			executor.execute(state, [{"op": "reveal_route", "value": first_road,
				"level": 1, "reason": "character-knows-way-out"}], {
				"rng": rng, "event_id": "character-opening-way-out"})
	# A successor receives only the predecessor's written record, a copied map
	# and the one heirloom chosen on the death screen. The new background still
	# supplies their own money, skills, faith and living relationships.
	var pending_legacy: Dictionary = _game_context.get("pending_legacy") \
		if _game_context != null else {}
	if not pending_legacy.is_empty():
		var package: Dictionary = pending_legacy
		var volume: Dictionary = package.get("volume", {})
		var old_lineage: Dictionary = package.get("lineage", {})
		state.legacy = old_lineage.duplicate(true)
		state.legacy["generation"] = int(old_lineage.get("generation", 1)) + 1
		if String(state.legacy.get("lineage_id", "")).is_empty():
			state.legacy["lineage_id"] = String(volume.get("predecessor", {}).get(
				"candidate_id", state.seed))
		var inheritance := LegacyBookCore.inheritance_effects(volume,
			String(_game_context.get("pending_heirloom")))
		if not inheritance.is_empty():
			executor.execute(state, inheritance, {"rng": rng, "event_id": "lineage-inheritance"})
	# Commit the first playable page before retiring the desk. A failed
	# write must leave both the slate and any inheritance available.
	var opening := _stage_arrival()
	if not _active_slot.is_empty() and not _write_snapshot(_active_slot, true):
		state = null
		_reading_checkpoint = {}
		_start_failed()
		return
	if not pending_legacy.is_empty():
		_game_context.set("pending_legacy", {})
		_game_context.set("pending_heirloom", "")
	_close_desk()
	_build_map()
	_build_audio_controls()
	if _audio_ready(): _audio.set_jdn(state.jdn)
	# The first arrival opens the city or a story. The atlas gets its sound
	# when the player actually unfolds it from town.
	if _map != null:
		Motion.parchment_expand(_map, FolioMotion.QUICK_OPEN)
	_present_arrival(opening, _active_slot.is_empty())


func _opening_road_toward(target: String) -> String:
	var best_id := ""
	var best_distance := 1000000
	var best_cost := 1000000
	for route in travel.routes_from(state.city):
		var destination := travel.other_end(route, state.city)
		var distance := _road_hops_to(destination, target)
		var cost := int(route.get("cost", 0))
		var id := String(route.get("id", ""))
		if distance < best_distance or (distance == best_distance and cost < best_cost) \
				or (distance == best_distance and cost == best_cost and id < best_id):
			best_id = id
			best_distance = distance
			best_cost = cost
	return best_id


func _road_hops_to(start: String, target: String) -> int:
	if start.is_empty() or target.is_empty():
		return 1000000
	var frontier: Array[String] = [start]
	var seen: Dictionary = {}
	seen[start] = true
	var hops := 0
	while not frontier.is_empty():
		var next: Array[String] = []
		for city_id in frontier:
			if city_id == target:
				return hops
			for route in travel.routes_from(city_id):
				var destination := travel.other_end(route, city_id)
				if not destination.is_empty() and not seen.has(destination):
					seen[destination] = true
					next.append(destination)
		frontier = next
		hops += 1
	return 1000000


## Resume: build the same machinery a new run does, then restore the world into
## it rather than starting one.
func _begin_loaded(slot: String) -> bool:
	# Preflight before replacing the desk. A valid-looking sidecar can outlive a
	# same-size damaged snapshot; failure must leave New Game reachable.
	var preflight := SaveGame.read(slot)
	if state != null or preflight.is_empty() or SaveGame.deserialize(preflight).is_empty():
		return false
	_active_slot = slot
	_close_desk()
	clock = WorldClock.new(GameDate.from_gregorian(START_JDN_Y, 4, 11).jdn)
	executor = EffectExecutor.new()
	conditions = ConditionEvaluator.new(db)
	events = EventMachine.new(db, conditions, executor)
	travel = Travel.new(db, executor, conditions)
	_market = Market.new(db)
	_roster = Roster.new(db)
	_ending = Ending.new(db)
	_walk_restore = {}
	state = WorldState.new()
	rng = Rng.new("resume")
	_build_map()
	# Restore the exact document that passed preflight. Reading the file again
	# here created a small race where a changed snapshot could replace the desk
	# after validation and then fail against an already-built world.
	if not _restore_document(preflight):
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("log.load_failed"))
		return false
	return true


func _show_desk_load_error(slot: String) -> void:
	var old := _desk.get_node_or_null("LoadError")
	var text := I18n.t("ui.save.read_failed") % SaveManager.slot_name(slot)
	if old is Label:
		(old as Label).text = text
		return
	var message := Panels.label(text, UiScale.ui(), Palette.loss())
	message.name = "LoadError"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desk.add_child(message)


func rng_seed(a: Dictionary) -> String:
	return "fatequest:%s" % a.get("candidate_id", a.get("id", "run"))


## Read `--seed=<value>` from the engine command line (after `--`), so a
## playtest recorder can pin the opening draw. Empty when absent.
func _fixed_draw_seed() -> String:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--seed="):
			return String(a).trim_prefix("--seed=")
	return ""


## Mountain spines for the side-elevation relief (GDD §5.3). Read from
## content/world/ rather than worldmap/data/ because the latter is .gdignore'd
## and therefore absent from an exported build.
func _load_ranges() -> Array:
	var f := FileAccess.open("res://content/world/mountains.json", FileAccess.READ)
	if f == null:
		return []
	var doc = JSON.parse_string(f.get_as_text())
	if typeof(doc) != TYPE_DICTIONARY:
		return []
	return ContentDb._normalize(doc).get("ranges", [])


func _load_world_vectors() -> Dictionary:
	var f := FileAccess.open("res://content/world/vector_map.json", FileAccess.READ)
	if f == null:
		return {}
	var doc = JSON.parse_string(f.get_as_text())
	return doc if typeof(doc) == TYPE_DICTIONARY else {}


## Layout is entirely anchor- and container-driven. The previous版 positioned
## every widget at a hard pixel offset computed from a 1280x720 assumption, so
## text ran off the edge the moment the window differed or the font grew — that
## was the cause of the overflow, and no amount of nudging numbers fixes it.
func _build_map() -> void:
	_apply_projection()
	_map = preload("res://game/map/world_map.gd").new()
	add_child(_map)
	_map.setup(projection, db.cities(), db.get_table("routes"), _load_ranges(),
		_load_world_vectors())
	_map.city_clicked.connect(_on_city_clicked)
	# Pointer events go through MapInputSurface. Route keys through this
	# screen too, so a hidden chart cannot act on a dialog's input.
	_map.set_process_unhandled_input(false)

	# A dedicated GUI hit surface ensures map gestures are delivered before the
	# full-screen Control hierarchy can consume them. It is added below the HUD,
	# docks and dialogs, so real UI controls still win every overlapping hit.
	_map_input = Control.new()
	_map_input.name = "MapInputSurface"
	_map_input.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_input.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map_input.gui_input.connect(_on_map_gui_input)
	add_child(_map_input)
	_sync_map_input_surface()

	# --- HUD: the four numbers every decision is made against ---------------
	_hud = preload("res://game/ui/hud.gd").new()
	_hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hud.offset_left = 12
	_hud.offset_right = -12
	_hud.offset_top = 10
	add_child(_hud)
	_hud.build()
	_hud.resized.connect(_resize_controls)

	# --- journal: bottom-left, scrolls, never overlaps the panel ------------
	# Height is measured from the current body size rather than fixed at 150 px.
	# 150 px is six lines at the SMALL step and barely two at HUGE, so turning
	# the type up used to shrink the journal to a slot — the readers who most
	# needed the words larger got the fewest of them on screen.
	_log_wrap = PanelContainer.new()
	Panels.apply_card(_log_wrap, "book")
	_log_wrap.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_log_wrap.anchor_right = 0.46
	_log_wrap.offset_left = 12
	_log_wrap.offset_right = -6
	_log_wrap.offset_bottom = -12
	add_child(_log_wrap)
	_build_dock_handle("log", 0.0, 0.46, 12.0, -6.0)

	var log_scroll := ScrollContainer.new()
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var journal := VBoxContainer.new()
	_log_wrap.add_child(journal)
	_journal_toggle = Panels.index_row(Panels.styled_button("", _toggle_journal))
	_journal_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_journal_toggle.clip_text = true
	journal.add_child(_journal_toggle)
	log_scroll.name = "JournalPages"
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal.add_child(log_scroll)

	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.fit_content = true
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.add_child(_log)

	# --- action panel: bottom-right, scrolls -------------------------------
	_panel_wrap = PanelContainer.new()
	Panels.apply_card(_panel_wrap, "atlas")
	_panel_wrap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel_wrap.anchor_left = 0.48
	_panel_wrap.offset_left = 6
	_panel_wrap.offset_right = -12
	_panel_wrap.offset_bottom = -12
	add_child(_panel_wrap)
	_build_dock_handle("panel", 0.48, 1.0, 6.0, -12.0)

	_panel_scroll = ScrollContainer.new()
	_panel_scroll.follow_focus = true
	_panel_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel_wrap.add_child(_panel_scroll)

	_panel = VBoxContainer.new()
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_theme_constant_override("separation", Metrics.xs())
	_panel_scroll.add_child(_panel)

	_resize_docks()

	# --- city interior ------------------------------------------------------
	_city_view = preload("res://game/screens/city_view.gd").new()
	_city_view.visible = false
	_city_view.setup(db)
	add_child(_city_view)
	_city_view.guide_requested.connect(_follow_guide)
	_city_view.site_chosen.connect(_on_site_chosen)
	_city_view.street_read.connect(_read_street)
	_street = preload("res://game/ui/street.gd").new()
	add_child(_street)
	_city_view.rest_behind(_street)
	_city_view.street_requested.connect(func():
		if _top_modal() != null or not _city_view.is_visible_in_tree():
			return
		var site: Button = _city_view.street_site()
		_street.explore(db,state,executor,site.get_meta("street_title",site.text) if site else ""))
	_street.visit.connect(func():
		var site: Button = _city_view.street_site()
		if site != null:
			site.pressed.emit())
	_street.shop.connect(_open_market)
	_street.changed.connect(func():
		_refresh_hud()
		_city_view.refresh_street()
		_sync_city_status()
		_autosave())
	_city_table = preload("res://game/minigames/city_table.gd").new()
	add_child(_city_table)
	_city_view.rest_behind(_city_table)
	_city_view.game_requested.connect(func(): _city_table.open(state,executor,travel))
	_city_table.changed.connect(func():
		_refresh_hud()
		_sync_city_status()
		_autosave())
	_south_market = preload("res://game/zayton/market.gd").new()
	add_child(_south_market)
	_south_market.paid.connect(func():
		_refresh_hud()
		_sync_city_status()
		_autosave())
	_city_view.visit_requested.connect(func(place: String):
		_south_market.visit(place, state, executor))
	_city_view.walk_requested.connect(_open_walk)
	_city_view.leave_requested.connect(_close_city)
	_city_view.market_requested.connect(_open_market)
	_city_view.bag_requested.connect(_open_bag)
	_city_view.notebook_requested.connect(_open_notebook)
	_city_view.inquiry_requested.connect(_open_field)
	_city_view.party_requested.connect(_open_party)
	_city_view.settings_requested.connect(func(): FolioMotion.present(_settings.layer))
	_city_view.livelihood_requested.connect(_open_city_life)

	# --- event dialogue -----------------------------------------------------
	# A full-rect CenterContainer keeps the dialog centred at any window size and
	# any font size, and its scrim stops clicks reaching the map underneath.
	_dialog_layer = Control.new()
	_dialog_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog_layer.visible = false
	add_child(_dialog_layer)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	_dialog_layer.add_child(scrim)
	_port_shot = TextureRect.new()
	Panels.soften(_port_shot)
	_port_shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_port_shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_port_shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_port_shot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_port_shot.hide()
	_dialog_layer.add_child(_port_shot)
	_story_air = Atmosphere.new()
	_port_shot.add_child(_story_air)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog_layer.add_child(centre)

	_dialog = preload("res://game/ui/event_dialog.gd").new()
	centre.add_child(_dialog)
	_dialog.setup_illustration(_dialog_layer)
	_scene_work = preload("res://game/ui/scene_work.gd").new()
	_dialog_layer.add_child(_scene_work)
	_scene_work.changed.connect(_work_changed)
	_scene_work.sound.connect(func(cue: String):
		if _audio_ready():
			_audio.sfx(cue))
	_dialog.work_requested.connect(_work_requested)
	_dialog.comparison.examined.connect(_examine_detail)
	_dialog.choice_taken.connect(_on_dialog_choice)
	_dialog.reading_changed.connect(func(active: bool):
		executor.execute(state, [{"op":"flag" if active else "unflag", "value":"reading.join", "reason":"reading-preference"}])
		_autosave())
	_dialog.dismissed.connect(func(): FolioMotion.dismiss(_dialog_layer, _on_event_dismissed))
	_dialog_layer.hidden.connect(func() -> void:
		_scene_work.close()
		if _audio_ready():
			_audio.close_voyage())

	# --- market -------------------------------------------------------------
	_market_layer = Control.new()
	_market_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_market_layer.visible = false
	add_child(_market_layer)

	var mscrim := ColorRect.new()
	mscrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	mscrim.color = Palette.scrim_color()
	_market_layer.add_child(mscrim)

	var mcentre := CenterContainer.new()
	mcentre.set_anchors_preset(Control.PRESET_FULL_RECT)
	mcentre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_market_layer.add_child(mcentre)

	_market_view = preload("res://game/screens/market_view.gd").new()
	_market_view.setup(db, _market)
	mcentre.add_child(_market_view)
	_market_view.closed.connect(func(): FolioMotion.dismiss(_market_layer, _leave_market))
	_market_view.traded.connect(_on_traded)
	_market_view.intel_changed.connect(func():
		_refresh_hud()
		_sync_city_status()
		_autosave())

	# --- codex ---------------------------------------------------------------
	_codex_layer = Control.new()
	_codex_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_codex_layer.visible = false
	add_child(_codex_layer)
	var cscrim := ColorRect.new()
	cscrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	cscrim.color = Palette.scrim_color()
	# PASS so a click on the dim reaches the layer, which closes the codex.
	cscrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_codex_layer.add_child(cscrim)
	var ccentre := CenterContainer.new()
	ccentre.set_anchors_preset(Control.PRESET_FULL_RECT)
	ccentre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_codex_layer.add_child(ccentre)
	_codex_view = preload("res://game/screens/codex_view.gd").new()
	_codex_view.setup(db)
	ccentre.add_child(_codex_view)
	_codex_view.closed.connect(func(): FolioMotion.dismiss(_codex_layer))

	# Book reader may already exist from a desk click before `_begin`.
	_ensure_book_reader()

	_build_party()
	_hire_ui = preload("res://game/ui/hire_contract.gd").new()
	_hire_ui.build(self)
	_hire_ui.confirmed.connect(_on_hire_confirmed)
	_build_ending()
	_build_bag()
	_build_settings()
	_build_controls()
	_build_transit()
	# The travel countdown and campaign continue beneath a story page.
	# Only the decorative layers behind an opaque plate need to sleep.
	for fx in [_city_view, _map._flag]:
		fx.rest_behind(_port_shot)
		fx.rest_behind(_transit_tex)
	_travel_air.rest_behind(_port_shot)
	_build_city_detail()
	_build_travel_confirm()
	_build_save_manager()
	_build_divination_lesson()
	_build_divination_annex()
	_build_city_life()
	_craft.build(self)
	_city_view.craft_requested.connect(_craft.open_job)
	_city_life_view.book_requested.connect(_craft.open_book)
	_wire_dismissal()
	_restyle_all()


func _on_map_gui_input(event: InputEvent) -> void:
	if _top_modal() != null or (_city_view != null and _city_view.visible):
		return
	if _map == null or not is_instance_valid(_map):
		return
	var position := Vector2(-1, -1)
	if event is InputEventMouse:
		position = (event as InputEventMouse).position
	elif event is InputEventGesture:
		position = (event as InputEventGesture).position
	elif event is InputEventScreenTouch:
		position = (event as InputEventScreenTouch).position
	elif event is InputEventScreenDrag:
		position = (event as InputEventScreenDrag).position
	var map_rect := Rect2(projection.origin, Vector2(projection.width, projection.height))
	if position.x >= 0.0 and not map_rect.has_point(position) and not _map._dragging:
		return
	_map.handle_map_input(event)
	if event is InputEventMouseButton or event is InputEventMouseMotion \
			or event is InputEventGesture or event is InputEventScreenTouch \
			or event is InputEventScreenDrag:
		accept_event()


## Every overlay can now be left with Escape or a click on the surrounding
## dim. Before this the only way out of a panel was to find its own 合上
## button — and the event dialog's scrim swallowed clicks without offering
## anything in return, so a mis-click felt like the game had frozen.
##
## The ending confirmation is deliberately excluded from click-outside: it is
## the one irreversible decision on the screen and should not be dismissed by
## a stray click, though Escape still backs out of it.
func _wire_dismissal() -> void:
	FolioMotion.bind(_bag.layer, "bag")
	FolioMotion.bind(_party.layer, "party")
	FolioMotion.bind(_market_layer, "market")
	FolioMotion.bind(_codex_layer, "codex")
	FolioMotion.bind(_annex_layer, "annex")
	FolioMotion.bind(_save_layer, "seal")
	FolioMotion.bind(_city_detail_layer, "pin")
	FolioMotion.bind(_travel_confirm_layer, "route")
	FolioMotion.bind(_city_life_layer, "journal")
	for host in _modal_entries().layers:
		FolioMotion.bind(host)
	for ui in [_bag, _party, _settings]:
		if ui is Dictionary and ui.has("layer"):
			var layer: Control = ui["layer"]
			Panels.make_dismissable(layer, ui["panel"],
				func() -> void: layer.visible = false)
	if _codex_layer != null:
		Panels.make_dismissable(_codex_layer, _codex_view,
			func() -> void: _codex_layer.visible = false)
	if _annex_layer != null:
		Panels.make_dismissable(_annex_layer, _annex_view,
			func() -> void: _annex_layer.visible = false)
	if _city_detail_layer != null:
		Panels.make_dismissable(_city_detail_layer, _city_detail_card,
			func() -> void: _city_detail_layer.visible = false)
	if _travel_confirm_layer != null:
		Panels.make_dismissable(_travel_confirm_layer, _travel_confirm,
			func() -> void: _travel_confirm_layer.visible = false)
	if _save_layer != null:
		Panels.make_dismissable(_save_layer, _save_manager,
			func() -> void: _save_layer.visible = false)
	if _lesson_layer != null:
		Panels.make_dismissable(_lesson_layer, _lesson_ui, _cancel_lesson)


## The same modal ordering drives Escape, keyboard focus and background controls.
func _modal_entries() -> Dictionary:
	var layers: Array = []
	var closers: Array = []
	if is_instance_valid(_parlor):
		layers.append(_parlor)
		closers.append(_parlor.close)
	for ui in [_settings, _ending_ui, _party, _bag]:
		if ui is Dictionary and ui.has("layer") and is_instance_valid(ui["layer"]):
			var l: Control = ui["layer"]
			layers.append(l)
			if ui == _ending_ui:
				closers.append(func() -> void:
					if state == null or not bool(state.life.get("deceased", false)):
						l.visible = false)
			else:
				closers.append(func() -> void: l.visible = false)
	if _codex_layer != null and is_instance_valid(_codex_layer):
		layers.append(_codex_layer)
		closers.append(func() -> void: _codex_layer.visible = false)
	if _annex_layer != null and is_instance_valid(_annex_layer):
		layers.append(_annex_layer)
		closers.append(func() -> void: _annex_layer.visible = false)
	if _book_layer != null and is_instance_valid(_book_layer):
		layers.append(_book_layer)
		closers.append(func() -> void: _book_layer.visible = false)
	if _market_layer != null and is_instance_valid(_market_layer):
		layers.append(_market_layer)
		closers.append(_leave_market)
	for pair in [
		[_craft.layer, _craft.close],
		[_city_life_layer, _close_city_life],
		[_lesson_layer, _cancel_lesson],
		[_save_layer, func() -> void: _save_layer.visible = false],
		[_travel_confirm_layer, func() -> void: _travel_confirm_layer.visible = false],
		[_city_detail_layer, func() -> void: _city_detail_layer.visible = false],
	]:
		if pair[0] != null and is_instance_valid(pair[0]):
			layers.append(pair[0])
			closers.append(pair[1])
	if _dialog_layer != null and is_instance_valid(_dialog_layer):
		layers.append(_dialog_layer)
		closers.append(func() -> void: _dialog.request_dismiss())
	if is_instance_valid(_scene_work):
		layers.append(_scene_work)
		closers.append(_scene_work.close)
	if _hire_ui != null and is_instance_valid(_hire_ui) and _hire_ui._layer != null:
		layers.append(_hire_ui._layer)
		closers.append(_hire_ui._on_cancel)
	if is_instance_valid(_street):
		layers.append(_street)
		closers.append(_street.close)
	if is_instance_valid(_city_table):
		layers.append(_city_table)
		closers.append(_city_table.close)
	if is_instance_valid(_south_market):
		layers.append(_south_market)
		closers.append(_south_market.close)
	return {"layers": layers, "closers": closers}


func _top_modal() -> Control:
	var entries := _modal_entries()
	var index := Panels.topmost_index(entries.layers)
	return entries.layers[index] if index >= 0 else null


func _modal_focusables(node: Node, out: Array[Control]) -> void:
	if node.is_queued_for_deletion():
		return
	if node is Control:
		if not node.is_visible_in_tree():
			return
		if node.focus_mode == Control.FOCUS_ALL and not (node is BaseButton and node.disabled):
			out.append(node)
	for child in node.get_children():
		_modal_focusables(child, out)


func _process(_delta: float) -> void:
	var modal := _top_modal()
	var in_city := _city_view != null and _city_view.visible
	var navigating := modal == null and not in_city and not (_transit_layer != null and _transit_layer.visible)
	if _map != null:
		_map.visible = not in_city
	if _controls != null:
		_controls.visible = navigating
	if _right_spine != null:
		_right_spine.visible = navigating
		for action in _right_spine.get_children():
			if action.get_meta("i18n_key", "") == "ui.city.enter":
				action.visible = _panel.get_meta("roads_origin", -1) != RoadPanelOrigin.CITY
	var mute := get_node_or_null("MuteBtn")
	if mute != null:
		mute.visible = navigating
	var focus := get_viewport().gui_get_focus_owner()
	if modal != _last_modal:
		if modal != null and not _modal_focus_history.has(modal.get_instance_id()):
			_modal_focus_history[modal.get_instance_id()] = weakref(focus) if focus != null else null
		if is_instance_valid(_last_modal) and not _last_modal.is_visible_in_tree():
			var id := _last_modal.get_instance_id()
			var ref = _modal_focus_history.get(id)
			var previous = ref.get_ref() if ref != null else null
			_modal_focus_history.erase(id)
			if is_instance_valid(previous) and previous.is_visible_in_tree() \
					and (modal == null or modal.is_ancestor_of(previous)):
				previous.grab_focus()
				focus = previous
		_last_modal = modal
	if modal != null and (focus == null or not focus.is_visible_in_tree() \
			or not modal.is_ancestor_of(focus) or (focus is BaseButton and focus.disabled)):
		var targets: Array[Control] = []
		_modal_focusables(modal, targets)
		if not targets.is_empty():
			var first: Control = targets[0]
			for target in targets:
				if target is BaseButton:
					first = target
					break
			if modal == _dialog_layer:
				first = _dialog._scroll
			first.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_ESCAPE:
		if is_instance_valid(_map) and _map.is_visible_in_tree() and _top_modal() == null \
				and not _city_view.visible and not _transit_layer.visible:
			_map.handle_map_input(event)
		return
	var entries := _modal_entries()
	var index := Panels.topmost_index(entries.layers)
	if index == -1 and state == null and is_instance_valid(_draw_card) and _draw_card.get_child_count() > 0:
		_return_to_opening()
		get_viewport().set_input_as_handled()
		return
	if index == -1 and state == null and is_instance_valid(_desk) and _desk.get_node("OpeningLeaf/BeginKinsayButton").is_visible_in_tree():
		_toggle_departures()
		get_viewport().set_input_as_handled()
		return
	if index >= 0:
		Motion.cancel(entries.layers[index])
		if entries.layers[index] == _dialog_layer:
			_dialog.request_dismiss()
		else:
			FolioMotion.dismiss(entries.layers[index], entries.closers[index])
		get_viewport().set_input_as_handled()


## Brief transit plate shown while the caravan / ship moves between cities.
## The day counter ticks down over a few seconds of road-music while the route
## is drawn on the map; clicking the plate skips the rest of the passage.
func _build_transit() -> void:
	_transit_layer = Control.new()
	_transit_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transit_layer.visible = false
	_transit_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_transit_layer.gui_input.connect(_on_transit_input)
	add_child(_transit_layer)
	# Put the moving chart above the departure list and below every city
	# and story overlay. The docks must never cover the countdown at 960px.
	move_child(_transit_layer, _city_view.get_index())

	_transit_tex = TextureRect.new()
	Panels.soften(_transit_tex)
	_transit_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transit_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_transit_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_transit_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transit_layer.add_child(_transit_tex)
	_travel_air = Atmosphere.new()
	_transit_tex.add_child(_travel_air)

	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.06, 0.05, 0.03, 0.35)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transit_layer.add_child(scrim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transit_layer.add_child(centre)

	var plate := PanelContainer.new()
	Panels.apply_card(plate, "atlas")
	centre.add_child(plate)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Metrics.sm())
	plate.add_child(col)

	_transit_label = Label.new()
	_transit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_transit_label.add_theme_font_override("font",Panels.title_font())
	_transit_label.add_theme_font_size_override("font_size", UiScale.title())
	_transit_label.add_theme_color_override("font_color", Palette.ink())
	_transit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_transit_label)
	_transit_chart = preload("res://game/map/passage_inset.gd").new()
	_transit_chart.custom_minimum_size = Vector2(408,148)
	col.add_child(_transit_chart)

	_transit_day = Label.new()
	_transit_day.add_theme_font_size_override("font_size", int(UiScale.title() * 1.8))
	_transit_day.add_theme_color_override("font_color", Palette.accent())
	_transit_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_transit_day)

	_transit_progress = ProgressBar.new()
	_transit_progress.custom_minimum_size = Vector2(320, Metrics.tap_target() * 0.6)
	_transit_progress.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Palette.RED
	var background := StyleBoxFlat.new()
	background.bg_color = Palette.PANEL_SUNK
	_transit_progress.add_theme_stylebox_override("fill",fill)
	_transit_progress.add_theme_stylebox_override("background",background)
	col.add_child(_transit_progress)

	_transit_hint = Panels.label("", UiScale.ui(), Palette.ink_faint())
	_transit_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_transit_hint)


func _build_city_detail() -> void:
	_city_detail_layer = Control.new()
	_city_detail_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_city_detail_layer.visible = false
	add_child(_city_detail_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_city_detail_layer.add_child(scrim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_city_detail_layer.add_child(centre)
	_city_detail_card = preload("res://game/ui/city_detail_card.gd").new()
	centre.add_child(_city_detail_card)
	_city_detail_card.setup(db, travel)
	_city_detail_card.track_requested.connect(func(id: String): _track("city", id))
	_city_detail_card.closed.connect(func(): FolioMotion.dismiss(_city_detail_layer))
	_city_detail_card.enter_requested.connect(_enter_city_from_card)
	_city_detail_card.review_requested.connect(_review_first_leg)


func _review_first_leg(route: Dictionary, mode: String) -> void:
	if not _city_detail_layer.visible or not state.active_event.is_empty() or not state.pending_events.is_empty():
		return
	if not travel.availability(route,state,clock.month(),mode).ok:
		return
	_city_detail_layer.hide()
	_map.preview(travel.other_end(route,state.city),mode)
	_on_depart(route,mode)


func _build_travel_confirm() -> void:
	_travel_confirm_layer = Control.new()
	_travel_confirm_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_travel_confirm_layer.visible = false
	add_child(_travel_confirm_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_travel_confirm_layer.add_child(scrim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_travel_confirm_layer.add_child(centre)
	_travel_confirm = preload("res://game/ui/travel_confirm.gd").new()
	centre.add_child(_travel_confirm)
	_travel_confirm.setup(db, travel)
	_travel_confirm.cancelled.connect(func(): FolioMotion.dismiss(_travel_confirm_layer))
	_travel_confirm.confirmed.connect(_perform_depart)


func _build_save_manager() -> void:
	if is_instance_valid(_save_layer):
		_save_layer.move_to_front()
		return
	_save_layer = Control.new()
	_save_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_layer.visible = false
	add_child(_save_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_save_layer.add_child(scrim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_layer.add_child(centre)
	_save_manager = preload("res://game/ui/save_manager.gd").new()
	centre.add_child(_save_manager)
	_save_manager.setup(db)
	_save_manager.closed.connect(func(): FolioMotion.dismiss(_save_layer))
	_save_manager.save_requested.connect(_on_manual_save)
	_save_manager.load_requested.connect(_on_manual_load)
	_save_manager.backup_requested.connect(_on_backup_load)


func _build_divination_lesson() -> void:
	_lesson_layer = Control.new()
	_lesson_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lesson_layer.visible = false
	add_child(_lesson_layer)
	_city_view.rest_behind(_lesson_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_lesson_layer.add_child(scrim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lesson_layer.add_child(centre)
	_lesson_ui = preload("res://game/ui/divination_lesson.gd").new()
	centre.add_child(_lesson_ui)
	_lesson_ui.passed.connect(_on_lesson_passed)
	_lesson_ui.failed.connect(_on_lesson_failed)
	_lesson_ui.skipped.connect(_on_lesson_skipped)


func _build_divination_annex() -> void:
	_annex_layer = Control.new()
	_annex_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_annex_layer.visible = false
	add_child(_annex_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_annex_layer.add_child(scrim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_annex_layer.add_child(centre)
	_annex_view = preload("res://game/screens/divination_annex.gd").new()
	centre.add_child(_annex_view)
	_annex_view.setup(db, divination_catalog)
	_annex_view.closed.connect(func(): FolioMotion.dismiss(_annex_layer))
	_annex_view.practice_requested.connect(_practice_annex_method)


func _show_transit(route: Dictionary, mode: String, dest: String, days: int,
		hold: bool = false, on_done: Callable = Callable()) -> void:
	if _transit_layer == null:
		return
	# Invalidate any entry-art timer or previous countdown before reusing the
	# same full-screen layer. Old callbacks must never hide a new passage.
	_hide_transit()
	var here := db.get_record(state.city)
	var t_rec := db.get_record(mode)
	var kinds: Array = t_rec.get("kinds", ["land"])
	var mode_kind := String(kinds[0]) if not kinds.is_empty() else "land"
	var art := MapArt.transit_scene({
		"kind": RoadAdvice.scenery(route, t_rec) if route.has("kind") else mode_kind,
		"mode_kind": mode_kind,
		"mode": mode,
		"band": String(here.get("band", "")),
		"culture": String(here.get("culture", "")),
	})
	_transit_tex.texture = art
	_travel_air.bind(art, SceneDensity.weather(route), str(here.get("band", "")))
	_transit_label.text = I18n.t("ui.transit_label_fmt") % [
		_city_name(dest), days, RoadAdvice.transport_name(route, mode)]
	_transit_chart.plot(_map, String(state.active_journey.get("origin", "")), dest, mode, 0)
	_transit_day.visible = true
	_transit_progress.visible = true
	_transit_hint.visible = true
	_transit_layer.visible = true
	# A road event may open instantly over the plate; the countdown still runs
	# behind the dialog so the passage is not read as a teleport. Skipping is
	# allowed either way — a tap on the plate jumps to the end of the trip.
	_transit_days = maxi(days, 1)
	_transit_hold = hold
	_transit_skip = false
	_transit_on_done = on_done
	_transit_progress.max_value = float(_transit_days)
	_start_transit_countdown()


## Drives the day counter across the journey. Total length is capped so a
## ninety-day trek to the far west does not hold the screen for a minute:
## ANIMATION_PLAN — animation serves the reading, it does not own the clock.
func _start_transit_countdown() -> void:
	if _transit_tween != null and _transit_tween.is_valid():
		_transit_tween.kill()
	_transit_hint.text = I18n.t("ui.transit_skip")
	_transit_progress.value = 0.0
	var total := clampf(float(_transit_days) * 0.09, 1.8, 3.6)
	var seconds := Motion.dur(total, Motion.Kind.MOVE)
	if not Motion.allows(Motion.Kind.MOVE) or seconds <= 0.02:
		_transit_chart.advance(1.0)
		_transit_day.text = _day_string(0)
		_transit_progress.value = _transit_progress.max_value
		# Finish after fares, crew, cargo and the departure save. With motion
		# disabled there is no tween for a click to skip during a final pause.
		_transit_skip = true
		_finish_transit_countdown.call_deferred(_transit_generation)
		return
	var generation := _transit_generation
	_transit_tween = create_tween()
	_transit_tween.tween_method(_set_transit_day, 0.0, 1.0, seconds)
	_transit_tween.finished.connect(func() -> void:
		if generation == _transit_generation:
			_finish_transit_countdown(generation))


## Day counter down to zero; the audio ticks each time the number drops.
func _set_transit_day(t: float) -> void:
	_transit_chart.advance(t)
	var remaining := ceili(float(_transit_days) * (1.0 - t))
	remaining = maxi(remaining, 0)
	_transit_day.text = _day_string(remaining)
	_transit_progress.value = float(_transit_days - remaining)
	if remaining != _last_transit_day and _audio_ready():
		_audio.sfx("tick")
	_last_transit_day = remaining


func _day_string(remaining: int) -> String:
	if remaining <= 0:
		return I18n.t("ui.transit_arrived")
	return I18n.t("ui.transit_day_fmt") % remaining


func _finish_transit_countdown(generation: int = -1) -> void:
	if generation >= 0 and generation != _transit_generation:
		return
	_last_transit_day = -1
	if _transit_hold:
		# The plate stays up for the whole passage; arrival clears it.
		return
	var done := _transit_on_done
	_transit_on_done = Callable()
	if _transit_skip:
		_hide_transit()
		if done.is_valid():
			done.call()
		return
	var finish_generation := _transit_generation
	get_tree().create_timer(0.35).timeout.connect(func():
		if finish_generation != _transit_generation:
			return
		_hide_transit()
		if done.is_valid():
			done.call())


func _on_transit_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_skip_transit_countdown()


func _skip_transit_countdown() -> void:
	if _transit_tween != null and _transit_tween.is_valid():
		_transit_tween.kill()
		_transit_skip = true
		_set_transit_day(1.0)
		_finish_transit_countdown(_transit_generation)


func _hide_transit() -> void:
	# One cancellation point for countdowns, entry art and their callbacks.
	# Incrementing the generation makes already queued timer signals harmless.
	_transit_generation += 1
	if _transit_tween != null and _transit_tween.is_valid():
		_transit_tween.kill()
	_transit_tween = null
	_last_transit_day = -1
	_transit_hold = false
	_transit_skip = false
	_transit_on_done = Callable()
	if _transit_layer != null and is_instance_valid(_transit_layer):
		_transit_layer.visible = false


## Reader controls. Text size and contrast are not preferences to bury in a
## menu on a game made of prose — they decide whether it can be read at all.
func _build_controls() -> void:
	# Camera navigation stays visible on the map; inventory uses the right edge.
	var bar := HFlowContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -12
	bar.offset_top = 58
	bar.alignment = FlowContainer.ALIGNMENT_END
	bar.add_theme_constant_override("h_separation", Metrics.sm())
	bar.add_theme_constant_override("v_separation", Metrics.xs())
	add_child(bar)

	bar.add_child(_ctl_key("ui.map.nearby", func(): _map.reset_local_view()))
	bar.add_child(_ctl_key("ui.zoom_out", func(): _map.set_zoom(_map._zoom_target / 1.35, _map_centre())))
	bar.add_child(_ctl_key("ui.zoom_in", func(): _map.set_zoom(_map._zoom_target * 1.35, _map_centre())))
	bar.add_child(_ctl_key("ui.folio.menu", func(): FolioMotion.present(_settings.layer)))
	_controls = bar
	bar.resized.connect(_update_map_exclusions)

	var spine := VBoxContainer.new()
	spine.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	spine.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	spine.offset_right = -12
	spine.alignment = BoxContainer.ALIGNMENT_CENTER
	spine.add_theme_constant_override("separation", Metrics.xs())
	add_child(spine)
	spine.add_child(_ctl_key("ui.bag", _open_bag))
	spine.add_child(_ctl_key("ui.party", _open_party))
	spine.add_child(_ctl_key("ui.city.enter", func(): _enter_city_from_card(state.city)))
	_right_spine = spine
	spine.resized.connect(_update_map_exclusions)
	_resize_controls()


## Width the control bar needs at the current type size, so the flow container
## has something to wrap inside. Measured from the buttons themselves rather
## than guessed, and never wider than half the window.
func _resize_controls() -> void:
	if _controls == null or not is_instance_valid(_controls):
		return
	if _hud != null:
		_controls.offset_top = maxf(58, _hud.get_global_rect().end.y + 8)
	if _map != null:
		_map.chrome_top = _controls.offset_top
		_map.queue_redraw()
	var w := 0.0
	for k in _controls.get_children():
		if k is Control:
			w += (k as Control).get_combined_minimum_size().x + float(Metrics.sm())
	var avail := size.x * 0.75
	_controls.custom_minimum_size.x = minf(w, avail)
	_controls.offset_left = -minf(w, avail) - 12.0
	if _right_spine != null:
		var spine_size := _right_spine.get_combined_minimum_size()
		_right_spine.anchor_top = 0
		_right_spine.anchor_bottom = 0
		_right_spine.offset_left = -spine_size.x - 12
		_right_spine.offset_top = maxf(_controls.offset_top + _controls.get_combined_minimum_size().y + 10, (get_viewport_rect().size.y - _dock_floor() - spine_size.y) * 0.5)
		_right_spine.offset_bottom = _right_spine.offset_top + spine_size.y
	_update_map_exclusions()


func _update_map_exclusions() -> void:
	if _map == null:
		return
	_map.label_exclusions.clear()
	for control in [_hud, _controls, _right_spine]:
		if control != null:
			_map.label_exclusions.append(control.get_global_rect().grow(6))
	_map.queue_redraw()


## Bottom docks use the reading height for the current body type.
func _toggle_journal() -> void:
	_journal_open = not _journal_open
	if _journal_open:
		FolioMotion.turn(_log_wrap, "journal")
	_resize_docks()
	_apply_projection()


func _journal_title() -> void:
	var latest := _log.get_parsed_text().strip_edges().split("\n")[-1]
	_journal_toggle.text = ("−  " if _journal_open else "+  ") + I18n.t("ui.folio.journal")
	if not _journal_open and latest:
		_journal_toggle.text += "    " + latest


func _resize_docks() -> void:
	if _log_wrap != null and is_instance_valid(_log_wrap):
		_journal_title()
		_log.get_parent().visible = _journal_open
		_log_wrap.offset_top = -_dock_height("log") if _journal_open else -(_journal_toggle.get_combined_minimum_size().y + 48)
	if _panel_wrap != null and is_instance_valid(_panel_wrap):
		_panel_wrap.offset_top = -_dock_height("panel")
	_sync_dock_handles()
	_resize_controls()


## Saved height in px for a dock key, falling back to the metrics default and
## clamped to the window so a stored value from a smaller screen still fits.
func _dock_height(key: String) -> float:
	var min_h := _min_dock_height()
	var max_h := maxf(size.y * DOCK_MAX_FRAC, min_h + 1.0)
	var h := float(_dock_h.get(key, -1.0))
	if h < 0.0:
		h = Metrics.dock_height()
	return clampf(h, min_h, max_h)


## Shortest dock that stays readable: eight lines of body type plus padding.
func _min_dock_height() -> float:
	return maxf(56.0, float(UiScale.body()) * 8.0 + float(Metrics.md()) * 2.0 + 20.0)


## The tallest panel decides how much of the window the map must give up.
func _dock_floor() -> float:
	return maxf(_dock_height("log") if _journal_open else 0, _dock_height("panel"))


## A grab rail along the top edge of a bottom dock. A sibling of the panel so
## the Container cannot re-lay it out; _sync_dock_handles keeps it pinned to
## the panel's current top edge.
func _build_dock_handle(key: String, anchor_left: float, anchor_right: float,
		offset_left: float, offset_right: float) -> void:
	var handle := Control.new()
	handle.name = "DockHandle_%s" % key
	handle.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	handle.anchor_top = 1.0
	handle.anchor_bottom = 1.0
	handle.anchor_left = anchor_left
	handle.anchor_right = anchor_right
	handle.offset_left = offset_left
	handle.offset_right = offset_right
	handle.mouse_filter = Control.MOUSE_FILTER_STOP
	handle.mouse_default_cursor_shape = Control.CURSOR_VSIZE
	handle.gui_input.connect(_on_dock_handle_input.bind(key))
	add_child(handle)
	var rail := ColorRect.new()
	rail.color = Color(Palette.ink_soft(), 0.55)
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.set_anchors_preset(Control.PRESET_FULL_RECT)
	rail.offset_top = (DOCK_HANDLE_H - 3.0) * 0.5
	rail.offset_bottom = -(DOCK_HANDLE_H - 3.0) * 0.5
	handle.add_child(rail)
	_dock_handles[key] = handle
	_sync_dock_handles()


## Keeps each handle hugging its panel's top edge after any resize.
func _sync_dock_handles() -> void:
	for key in ["log", "panel"]:
		if not _dock_handles.has(key) or not is_instance_valid(_dock_handles[key]):
			continue
		var wrap: Control = _log_wrap if key == "log" else _panel_wrap
		if wrap == null or not is_instance_valid(wrap):
			continue
		var handle: Control = _dock_handles[key]
		handle.offset_top = wrap.offset_top - DOCK_HANDLE_H
		handle.offset_bottom = wrap.offset_top


## Pressing the rail starts a drag; motion and release are followed in _input
## so they are seen even when the pointer runs over the panel's own buttons.
func _on_dock_handle_input(event: InputEvent, key: String) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	_dragging_dock = key
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_melibar) and _melibar.is_visible_in_tree():
		if event is InputEventKey:
			_melibar.key(event)
			get_viewport().set_input_as_handled()
		return
	var modal := _top_modal()
	if modal != null:
		var fx := modal.get_node_or_null("FolioMotion") as FolioMotion
		if fx and fx.closing:
			get_viewport().set_input_as_handled()
			return
	if modal != null and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_unhandled_key_input(event)
			return
		if modal == _dialog_layer and not event.is_command_or_control_pressed() and not event.alt_pressed:
			if _dialog.shortcut(event.keycode):
				get_viewport().set_input_as_handled()
				return
		if event.keycode == KEY_TAB:
			var targets: Array[Control] = []
			_modal_focusables(modal, targets)
			if not targets.is_empty():
				var at := targets.find(get_viewport().gui_get_focus_owner())
				var next := posmod(at + (-1 if event.shift_pressed else 1), targets.size())
				targets[next].grab_focus()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and modal == null and _transit_layer != null \
			and _transit_layer.visible and not _dialog_layer.visible:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_skip_transit_countdown()
			get_viewport().set_input_as_handled()
			return
	if _dragging_dock == "":
		return
	if event is InputEventMouseMotion:
		_drag_dock_to(_dragging_dock, (event as InputEventMouseMotion).position.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_dock = ""
			_save_dock_heights()
			get_viewport().set_input_as_handled()


## Live resize: the pointer fixes the top edge, so taller windows or a dragged
## panel leave more map visible through _apply_projection.
func _drag_dock_to(key: String, global_y: float) -> void:
	var min_h := _min_dock_height()
	var max_h := maxf(size.y * DOCK_MAX_FRAC, min_h + 1.0)
	# The wrap's bottom edge sits 12 px above the window floor (offset_bottom).
	var h := clampf(size.y - 12.0 - global_y, min_h, max_h)
	if key == "log":
		_journal_open = true
	_dock_h[key] = h
	_resize_docks()
	_apply_projection()
	if _map:
		_map.queue_redraw()


## Dock heights survive a restart via the same ui.cfg UiScale owns. Both sides
## re-read the file before writing so each only touches its own sections.
func _load_dock_heights() -> void:
	var f := ConfigFile.new()
	if f.load(UiScale.CFG) != OK:
		return
	for key in ["log", "panel"]:
		var v := float(f.get_value("dock", key, -1.0))
		if v >= 0.0:
			_dock_h[key] = v


func _save_dock_heights() -> void:
	var f := ConfigFile.new()
	f.load(UiScale.CFG)
	for key in ["log", "panel"]:
		f.set_value("dock", key, float(_dock_h.get(key, -1.0)))
	f.save(UiScale.CFG)


func _map_centre() -> Vector2:
	return projection.origin + Vector2(projection.width, projection.height) * 0.5


## A control-bar button that remembers its i18n key, so the language toggle can
## re-label it without rebuilding the whole bar.
func _ctl_key(key: String, cb: Callable) -> Button:
	var b := Panels.styled_button(I18n.t(key), cb)
	b.set_meta("i18n_key", key)
	return b


## Re-labels control-bar buttons after a language switch.
func _relang_controls() -> void:
	for bar in [_controls, _right_spine]:
		if bar == null or not is_instance_valid(bar):
			continue
		for k in bar.get_children():
			if k is Button and (k as Button).has_meta("i18n_key"):
				(k as Button).text = I18n.t(String((k as Button).get_meta("i18n_key")))
	_resize_controls()


## Re-dresses the control bar after a font or contrast change.
##
## This used to set only `normal`, leaving `hover` holding a stylebox built
## against the *previous* palette — so after switching to high contrast the
## buttons went white until the pointer touched them, then flashed back to
## parchment. Routing through the one button factory makes that class of
## mismatch impossible.
func _refresh_controls() -> void:
	for bar in [_controls, _right_spine]:
		if bar == null or not is_instance_valid(bar):
			continue
		for k in bar.get_children():
			if k is Button:
				Panels.style_button(k as Button)
	_resize_controls()


func _record_goal() -> void:
	if _market != null:
		_market.deliver_letters(state)
	if executor.record_wish(state, db):
		_pending_award = NotebookView.award(self)
	JourneyGuideCore.reconcile(state, db, executor)


func _refresh_hud() -> void:
	_record_goal()
	TravellerStoryView.discover(self)
	# Choices can advance time outside the travel and market screens too.
	if clock.date.jdn != state.jdn:
		clock = WorldClock.new(state.jdn)
		if _audio_ready():
			_audio.set_jdn(state.jdn)
	var used := 0
	for n in state.goods.values():
		used += int(n)
	var here := db.get_record(state.city)
	Panels.Art.set_place(self, here)
	var currency := String(here.get("market", {}).get("currency", "")) if here.has("market") else ""
	_hud.refresh(state, clock, _city_name(state.city), used,
		String(here.get("culture", "latin")), currency)
	var chart_intel := state.revealed.duplicate()
	for road in state.unlocked_routes:
		if not chart_intel.has(road):
			chart_intel[road] = 1
	_map.set_current(state.city, chart_intel)
	_map.set_journey(state.journey_legs)


func _open_save_manager() -> void:
	_build_save_manager()
	_save_manager.active_slot = _active_slot
	_save_manager.refresh()
	FolioMotion.present(_save_layer)


func _on_manual_save(slot: String) -> void:
	if state == null or slot != _active_slot:
		return
	if _save(slot):
		_say("[color=#4a6a4a]%s[/color]" % I18n.t("ui.save.saved") % SaveManager.slot_name(slot))
		_save_manager.trust_slot_header(slot)
	else:
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("ui.save.save_failed") % SaveManager.slot_name(slot))
		_save_manager.mark_slot_for_deep_check(slot)


func _on_manual_load(slot: String) -> void:
	if state == null:
		if _begin_loaded(slot):
			_save_layer.hide()
		else:
			_save_manager.mark_slot_for_deep_check(slot)
			_save_layer.hide()
			_show_desk_load_error(slot)
		return
	if _load(slot):
		_save_layer.visible = false
	else:
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("ui.save.load_failed") % SaveManager.slot_name(slot))
		_save_manager.mark_slot_for_deep_check(slot)


func _on_backup_load(slot: String) -> void:
	if state == null:
		if SaveGame.restore_backup(slot):
			_on_manual_load(slot)
		else:
			_save_layer.hide()
			_show_desk_load_error(slot)
		return
	if SaveGame.restore_backup(slot) and _load(slot):
		_say("[color=#4a6a4a]%s[/color]" % I18n.t("ui.save.restored") % SaveManager.slot_name(slot))
		_save_layer.visible = false
	else:
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("ui.save.restore_failed") % SaveManager.slot_name(slot))
	_save_manager.refresh()


func _say(line: String) -> void:
	_log.text += line + "\n"
	_log.scroll_to_line(_log.get_line_count())
	_journal_title()


## Journals an effect result for the player, dropping the raw audit trail.
##
## EffectExecutor's log_lines are `op:reason` slugs authored for debugging and
## save-replay ("coins:fare-camel", "days:travel-rt-…"). Printed verbatim they
## leak English onto the journal — the reader asked "why is there English on
## my screen". The player-facing story is already carried by resultText and the
## HUD; the audit trail belongs in a log file, not the journal. A line that is
## not an `op:reason` slug (already-translated prose) is kept.
func _log_effects(res) -> void:
	if res == null or not (res as Object).has_method("get"):
		return
	for line in res.log_lines:
		if _is_audit_slug(line):
			continue
		_say("  · %s" % line)


## True for the `op:reason` audit format the executor emits — a bare slug with
## a colon, no spaces. Translated prose lines never match this shape.
func _is_audit_slug(line: String) -> bool:
	if not line.contains(":") or line.contains(" "):
		return false
	var head := line.substr(0, line.find(":"))
	return head != "" and head == head.to_lower()


## Arrival: fire the entry event if there is one, else enter the city.
func _arrive() -> void:
	_present_arrival(_stage_arrival())


func _stage_arrival() -> Dictionary:
	# Stranding guard: however the player got here, a city with not one known
	# road out of it is a dead end — every exit button stays greyed and the
	# run stalls. Arrival usually reveals the outbound roads (travel.depart);
	# this is the safety net for the openings that don't.
	travel.ensure_way_out(state, clock.month())
	_record_goal()
	_reading_checkpoint = {}
	_pending_pages_in_sequence = 0
	var ev := {} if state.city == "kinsay" else events.pick("entry", state, rng, _ctx())
	if not ev.is_empty():
		_reading_checkpoint = {"entry": ev.id}
	return ev


func _present_arrival(ev: Dictionary, save_now := true) -> void:
	_refresh_hud()
	if _audio_ready(): _audio.set_jdn(state.jdn)
	if save_now:
		_autosave()
	var city := db.get_record(state.city)
	# End of passage: the transit plate (possibly held through a road event)
	# gives way to the entry art or the city itself. Clear it unconditionally
	# so a held plate can never sit over the arrival screen.
	_hide_transit()
	# The Hangzhou entry event is available through Xiu in the field notes.
	if state.city == "kinsay":
		_open_city()
		return
	# Prefer a dedicated entry plate when one exists.
	var entry_art := MapArt.city_entry(String(city.get("id", "")))
	if entry_art != null and _transit_layer != null:
		_transit_chart.hide()
		_transit_day.visible = false
		_transit_progress.visible = false
		_transit_hint.visible = false
		_transit_tex.texture = entry_art
		_travel_air.bind(entry_art, SceneDensity.weather(city), str(city.get("band", "")))
		_transit_label.text = I18n.t(city.get("name", ""))
		_transit_layer.visible = true
		var entry_generation := _transit_generation
		get_tree().create_timer(0.7).timeout.connect(func():
			if entry_generation == _transit_generation and is_instance_valid(_transit_layer):
				_hide_transit())
	if ev.is_empty():
		_open_city()
	else:
		_show_event(ev)


func _ctx() -> Dictionary:
	var c := db.get_record(state.city)
	return {
		"jdn": state.jdn, "month": clock.month(), "year": clock.year(),
		"band": c.get("band", ""),
	}


func _clear_panel() -> void:
	if is_instance_valid(_map):
		_map.clear_preview()
	_panel.remove_meta("roads_origin")
	_reset_panel_scroll()
	for ch in _panel.get_children():
		ch.queue_free()


## `ScrollContainer` keeps its offset when its content is replaced.  Clearing
## a panel alone therefore leaves its next screen open halfway down on the
## same frame.  Reset once now and once deferred after layout settles.
func _reset_panel_scroll() -> void:
	if _panel_scroll != null and is_instance_valid(_panel_scroll):
		_panel_scroll.scroll_vertical = 0


func _reset_panel_scroll_after_layout() -> void:
	_reset_panel_scroll()


func _leave_field() -> void:
	_bag.erase("section")
	var beats := get_node_or_null("EastBeats") as AudioStreamPlayer
	if beats:
		beats.stop()


func _open_field(section := "") -> void:
	_leave_field()
	FieldDesk.show_section(self, section, false)


func _field_changed(section: String) -> void:
	clock = WorldClock.new(state.jdn)
	if _audio_ready():
		_audio.set_jdn(state.jdn)
	_refresh_hud()
	_sync_city_status()
	_autosave()
	FieldDesk.show_section(self, section, true)


func _read_street(id: String) -> void:
	if not _city_view.visible or _dialog_layer.visible or not CityLifeCore.blocked_reason(state).is_empty():
		return
	var page := db.get_record(id)
	if not EventMachine.inline_street(page, state.city):
		return
	if not state.notebook.any(func(row): return row.kind == "event" and row.id == id):
		if events.choose(page,0,state,rng,_ctx()).resolved:
			_autosave()
	if _audio_ready():
		_audio.sfx("page")


func _on_site_chosen(event_id: String) -> void:
	if event_id in ["ev-voyage-east6-3a", "ev-voyage-east6-3b"] \
			and FieldDesk.East.examining(state) and not FieldDesk.East.resolved(state, FieldDesk.East.branch(state)) \
			and not FieldDesk.East.marked(state, "skip"):
		_open_field("east")
		return
	_field_site(event_id)


func _field_site(event_id: String) -> void:
	var ev := events.site(event_id, state)
	if ev.is_empty():
		return
	if event_id.begins_with("ev-voyage-") or event_id.begins_with(Letters.PREFIX):
		if not _reading_checkpoint.is_empty() or not CityLifeCore.blocked_reason(state).is_empty():
			return
		if EventMachine.played(state, event_id) or not conditions.evaluate(ev.get("when", {}), state, _ctx()):
			return
	_bag.layer.hide()
	_show_event(ev)


func _on_dialog_choice(index: int) -> void:
	_dialog_layer.visible = false
	if not _current_event.is_empty():
		_on_choice(_current_event, index)


func _on_event_dismissed() -> void:
	_dialog_layer.visible = false
	var was_reading := not _reading_checkpoint.is_empty()
	# The same checkpoint is dismissed after a reload. Reopen the chapter
	# without repeating unlock rewards or depending on translated UI text.
	if preload("res://core/world/travelogue.gd").is_finale(_reading_checkpoint.get("event","")):
		_pending_chapter = true
	_reading_checkpoint = {}
	# A result page that was shown ahead of a queued consequence: the chain
	# fires now, on the player's own "continue". If nothing is left to chain,
	# fall through to the normal city flow — a dismissal must never strand
	# the player on a closed dialog.
	if _result_then_chain:
		_result_then_chain = false
		if _show_next_pending_event():
			return
	# Journey completion and advancing the queue save their own checkpoints.
	if was_reading and state.active_journey.is_empty():
		_autosave()
	# “稍后再说” pauses a committed consequence instead of silently hiding a
	# durable active_event with no way back to it.
	if state != null and not state.active_event.is_empty() \
			and state.active_event == String(_current_event.get("id", "")):
		_show_pending_pause()
	elif state != null and not state.active_journey.is_empty():
		_complete_journey()
	elif _city_view.visible:
		if _audio_ready():
			_audio.set_place(db.get_record(state.city))
		_open_city()
	else:
		_open_city()


## Applies a market order. The screen produces effects; the executor applies
## them; the HUD reflects them. No shortcut, or the audit trail breaks.
## What you are carrying, and what it is worth here. The player had no way to
## see the hold at all outside the market screen.
func _build_bag() -> void:
	_bag = Panels.overlay(self, Vector2(560, 420))
	var box: VBoxContainer = _bag["box"]
	Panels.apply_card(_bag.panel, "ledger")
	var header := HBoxContainer.new()
	box.add_child(header)
	_bag["title"] = Panels.label("", UiScale.title(), Palette.ink())
	header.add_child(_bag.title)
	header.add_child(Panels.spring())
	_bag["switch_view"] = Panels.styled_button("", func():
		if _bag.search.visible:
			_open_bag()
		else:
			_open_notebook())
	header.add_child(Panels.translated_button("craft.book",_craft.open_book))
	header.add_child(_bag.switch_view)
	var search := LineEdit.new()
	_bag["search"] = search
	search.clear_button_enabled = true
	search.text_changed.connect(func(query: String): NotebookView.filter_rows(self, query))
	box.add_child(search)
	_bag["purse"] = Panels.label("", UiScale.ui(), Palette.accent())
	_bag.purse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_bag.purse)
	box.add_child(Panels.rule())
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_bag["list"] = list
	var bag_row := HBoxContainer.new()
	bag_row.add_theme_constant_override("separation", 8)
	bag_row.add_child(Panels.translated_button("ui.codex", func():
		_bag["layer"].visible = false
		_open_codex()))
	var close_btn := Panels.translated_button("ui.close", func(): FolioMotion.dismiss(_bag["layer"]))
	bag_row.add_child(Panels.spring())
	bag_row.add_child(close_btn)
	box.add_child(bag_row)


## Closing the book (GDD §14). Two screens in one overlay: first what stopping
## here would mean, then — only after the player says so — the epilogue itself.
##
## The confirmation is not ceremony. Ending is the one irreversible thing a
## player can do from the map, and the panel that offers it also states which
## ending they would get, so the choice is made with the outcome visible rather
## than as a gamble on a button labelled "停笔".
func _build_ending() -> void:
	_ending_ui = Panels.overlay(self, Vector2(680, 460))
	var scene := TextureRect.new()
	Panels.soften(scene)
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_ui.layer.add_child(scene)
	_ending_ui.layer.move_child(scene, 0)
	_ending_ui["scene"] = scene
	var box: VBoxContainer = _ending_ui["box"]
	var title := Panels.translated_label("ui.ending", UiScale.title(), Palette.ink())
	box.add_child(title)
	_ending_ui["title"] = title

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", UiScale.body())
	scroll.add_child(body)
	_ending_ui["body"] = body

	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	box.add_child(row)
	row.add_child(Panels.translated_button("craft.book",_craft.open_book))
	var confirm := Panels.translated_button("ui.end_now", _confirm_ending)
	row.add_child(confirm)
	_ending_ui["confirm"] = confirm
	var keep := Panels.translated_button("ui.keep_going", func(): FolioMotion.dismiss(_ending_ui["layer"]))
	row.add_child(keep)
	_ending_ui["keep"] = keep
	var desk := Panels.translated_button("ui.desk.save_return", _save_and_return)
	row.add_child(desk)
	_ending_ui["desk"] = desk
	var heirloom := OptionButton.new()
	heirloom.visible = false
	heirloom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heirloom)
	_ending_ui["heirloom"] = heirloom
	var successor := Panels.primary_button(I18n.t("ui.death.successor"), _continue_lineage)
	successor.visible = false
	row.add_child(successor)
	_ending_ui["successor"] = successor


func _style_last_page() -> void:
	var panel: PanelContainer = _ending_ui.panel
	var body: RichTextLabel = _ending_ui.body
	var viewport := get_viewport_rect().size
	panel.custom_minimum_size = Vector2(minf(700, viewport.x - 36), minf(488, viewport.y - 48))
	_ending_ui.scene.texture = MapArt.city_scene(db.get_record(state.city))
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color.WHITE if UiScale.high_contrast else Palette.PANEL
	surface.set_corner_radius_all(5)
	surface.border_width_top = 4
	surface.border_color = Palette.accent()
	surface.shadow_size = 20
	surface.shadow_color = Color(0.02, 0.05, 0.05, 0.34)
	surface.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", surface)
	panel.get_node("ReadingOrnament").hide()
	body.add_theme_font_size_override("normal_font_size", UiScale.body() + 2)
	body.add_theme_constant_override("line_separation", roundi(UiScale.body() * 0.4))
	body.add_theme_color_override("default_color", Palette.ink())
	_ending_ui.title.add_theme_color_override("font_color", Palette.accent())
	_ending_ui.title.add_theme_font_size_override("font_size", UiScale.title())


func _open_ending() -> void:
	_style_last_page()
	var body: RichTextLabel = _ending_ui["body"]
	_ending_ui["title"].text = I18n.t("ui.ending.title")
	_ending_ui["confirm"].visible = true
	_ending_ui["keep"].visible = true
	_ending_ui.desk.show()
	_ending_ui["successor"].visible = false
	_ending_ui["heirloom"].visible = false

	var ind := I18n.gap()
	var lines := "[color=#6a5a48]%s[/color]\n\n" % I18n.t("ui.ending.intro")
	lines += ind + I18n.t("ui.ending.journey") % [state.visited.size(), state.days_elapsed] + "\n"
	lines += ind + I18n.t("ui.ending.path") % [
		_city_name(state.start_city) if not state.start_city.is_empty() else I18n.t("ui.not_started"),
		_city_name(state.city)] + "\n"
	var achievement := NotebookView.award(self)
	if not achievement.is_empty():
		lines += ind + achievement + "\n"
	lines += ind + I18n.t("ui.ending.ledger") % [
		Panels.money(state.coins), state.retainers.size(), state.codex.size()] + "\n"
	body.text = lines
	if is_instance_valid(_ending_ui.get("sticker_preview")):
		_ending_ui.sticker_preview.hide()
	_ending_ui["layer"].visible = true


func _show_earned_sticker(e: Dictionary) -> void:
	var preview := MapArt.sticker_icon(String(e.get("sticker", "")))
	if _ending_ui.has("sticker_preview"):
		var old: Node = _ending_ui["sticker_preview"]
		if is_instance_valid(old):
			old.queue_free()
	if preview != null:
		var tr := TextureRect.new()
		tr.texture = preview
		tr.custom_minimum_size = Vector2(64, 64)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		(_ending_ui["box"] as VBoxContainer).add_child(tr)
		_ending_ui["sticker_preview"] = tr
	_ending_ui["layer"].visible = true


func _confirm_ending() -> void:
	if not _ending_ui.confirm.visible:
		return
	var e := _ending.best(state)
	_show_earned_sticker(e)
	_ending_ui["title"].text = I18n.t(String(e.get("name", "")))
	_ending_ui["confirm"].visible = false
	var text := _ending.epilogue(state, e, clock) + FieldDesk.epilogue(self) + TravellerStoryView.epilogue(self)
	_ending_ui["body"].text = text
	(_ending_ui.body.get_parent() as ScrollContainer).scroll_vertical = 0

	# The sticker is earned by reaching the ending, so it is recorded like any
	# other change to the world: through the executor, with a reason.
	var sid := String(e.get("sticker", ""))
	if not sid.is_empty():
		executor.execute(state, [{"op": "sticker", "value": sid,
			"reason": "ending-%s" % e.get("id", "")}], {"rng": rng, "event_id": "ending"})
		var preview := _ending_ui.get("sticker_preview") as TextureRect
		if is_instance_valid(preview):
			preview.custom_minimum_size = Vector2(72, 72)
		_autosave()
	_say("[color=#4a6a4a]· %s[/color]" % (I18n.t("log.journey_ended") % I18n.t(String(e.get("name", "")))))
	_refresh_hud()


func _open_death() -> void:
	if state == null or not bool(state.life.get("deceased", false)):
		return
	var ending_record := _ending.best(state)
	var volume := LegacyBookCore.current_volume(state)
	if volume.is_empty():
		volume = LegacyBookCore.archive(state, String(ending_record.get("id", "")))
		executor.execute(state, [{"op": "legacy_archive", "value": volume,
			"reason": "life-closed"}], {"rng": rng, "event_id": "death:archive"})
	if _game_context != null:
		_game_context.set("pending_legacy", {
			"volume": volume,
			"lineage": state.legacy.duplicate(true),
		})
		_game_context.set("pending_heirloom", "")

	_style_last_page()
	if is_instance_valid(_ending_ui.get("sticker_preview")):
		_ending_ui.sticker_preview.hide()
	_ending_ui["title"].text = I18n.t("ui.death.title")
	_ending_ui["confirm"].visible = false
	_ending_ui["keep"].visible = false
	_ending_ui.desk.hide()
	_ending_ui["successor"].visible = true
	var heirloom: OptionButton = _ending_ui["heirloom"]
	heirloom.clear()
	heirloom.add_item(I18n.t("ui.death.no_heirloom"))
	heirloom.set_item_metadata(0, "")
	for item_id in volume.get("heirloom_options", []):
		var item_name := I18n.t("item.%s.name" % String(item_id).trim_prefix("it-"))
		if item_name.begins_with("item."):
			item_name = String(item_id)
		heirloom.add_item(item_name)
		heirloom.set_item_metadata(heirloom.item_count - 1, String(item_id))
	heirloom.visible = true

	var cause := String(state.life.get("cause", ""))
	var cause_key := "life.cause.%s" % cause
	var cause_text := I18n.t(cause_key)
	if cause_text == cause_key:
		cause_text = cause.replace("-", " ")
	var epilogue := _ending.epilogue(state, ending_record, clock)
	_ending_ui["body"].text = "%s\n\n%s\n\n%s\n\n[color=#6a5a48]——%s[/color]" % [
		I18n.t("ui.death.where") % [_city_name(state.city), cause_text],
		I18n.t("ui.death.legacy"), epilogue,
		I18n.t(String(ending_record.get("name", "")))]
	_ending_ui["layer"].visible = true
	_save("auto")


func _continue_lineage() -> void:
	var heirloom: OptionButton = _ending_ui["heirloom"]
	if heirloom.item_count > 0 and _game_context != null:
		_game_context.set("pending_heirloom",
			String(heirloom.get_item_metadata(heirloom.selected)))
	get_tree().reload_current_scene()


## The party: who travels with you, what they carry, and what leaving costs.
func _build_party() -> void:
	_party = Panels.overlay(self, Vector2(640, 460))
	Panels.apply_card(_party.panel, "ledger")
	var box: VBoxContainer = _party["box"]
	box.add_child(Panels.translated_label("ui.party", UiScale.title(), Palette.ink()))
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	_party["list"] = list
	var close := Panels.translated_button("ui.close", func(): FolioMotion.dismiss(_party["layer"]))
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(close)


func _open_party() -> void:
	var list: VBoxContainer = _party["list"]
	for c in list.get_children():
		c.queue_free()

	# What the hold is on each kind of road, so the player can see the shape of
	# the party rather than one number.
	list.add_child(Panels.label(I18n.t("ui.party.cargo_slots") % [
		_roster.effective_slots(state, "land"), _roster.effective_slots(state, "sea")],
		UiScale.ui(), Palette.ink_soft()))

	if state.retainers.is_empty():
		list.add_child(Panels.translated_label("ui.party.alone", UiScale.body(), Palette.ink_soft()))
	for m in state.retainers:
		list.add_child(_party_row(m))
		Companions.member(self, list, m)
	Companions.history(self, list)

	# Hiring pool, if this place has one.
	var pool := _roster.candidates(state, state.city, "open")
	if not pool.is_empty():
		list.add_child(Panels.label("", UiScale.ui(), Palette.ink()))
		list.add_child(Panels.translated_label("ui.party.hire_here", UiScale.ui(), Palette.ink()))
		for r in pool:
			list.add_child(_hire_row(r))

	var short := _roster.divined_shortlist(state, state.city, rng)
	if not short.is_empty():
		list.add_child(Panels.label("", UiScale.ui(), Palette.ink()))
		list.add_child(Panels.translated_label("ui.party.divined_pick", UiScale.ui(), Palette.ink()))
		for entry in short:
			list.add_child(_divined_hire_row(entry))
	FolioMotion.present(_party.layer)


func _on_hire_confirmed(rec: Dictionary) -> void:
	var res := executor.execute(state, _roster.hire_effects(rec),
		{"rng": rng, "event_id": "hire"})
	_log_effects(res)
	_refresh_hud()
	if not res.applied.is_empty():
		_sync_city_status()
		_autosave()
	_open_party()


func _party_row(m: Dictionary) -> Control:
	var rid := String(m.get("id", ""))
	var rec := db.get_record(rid)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Palette.panel_style(true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var here := db.get_record(state.city)
	var culture := String(here.get("culture", "latin"))
	var portrait := MapArt.retainer_portrait(rid, culture, String(rec.get("gender", "")))
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.custom_minimum_size = Vector2(48, 60)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)

	var seal := MapArt.seal_wax()
	if seal == null:
		seal = MapArt.contract_art("sealed")
	if seal != null:
		var st := TextureRect.new()
		st.texture = seal
		st.custom_minimum_size = Vector2(28, 28)
		st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(st)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(Panels.label(I18n.t(rec.get("name", rid)), UiScale.ui(), Palette.ink()))

	var cargo: Dictionary = rec.get("cargo", {})
	var carries := "—"
	if not cargo.is_empty():
		carries = I18n.t("ui.party.carry_fmt") % [
			I18n.fmt("cargo.%s" % cargo.get("condition", "always")), int(cargo.get("slots", 0))]
	col.add_child(Panels.label(I18n.t("ui.party.wage_line") % [
		Panels.money(int(rec.get("wage", {}).get("amount", 0))),
		carries, int(m.get("mood", 16)), I18n.fmt(_roster.birth_known(state, rid))],
		UiScale.ui() - 3, Palette.ink_soft()))

	# Dismissal must state the cost before it happens (GDD §11.7).
	var of := _roster.overflow_if_leaving(state, _market, rid, "land")
	var btn := Panels.translated_button("ui.dismiss", Callable())
	btn.pressed.connect(func():
		var over := int(of["over"])
		if over > 0:
			_say("[color=#8a4a3a]%s[/color]"
				% I18n.t("ui.party.dismiss_overflow") % [I18n.t(rec.get("name", rid)), over])
			return
		var res := executor.execute(state, _roster.dismiss_effects(rid),
			{"rng": rng, "event_id": "dismiss"})
		_log_effects(res)
		_refresh_hud()
		_autosave()
		_open_party())
	if int(of["over"]) > 0:
		btn.tooltip_text = I18n.t("ui.party.dismiss_tip") % int(of["over"])
	row.add_child(btn)
	return panel


func _hire_row(rec: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Palette.panel_style(true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var here := db.get_record(state.city)
	var culture := String(here.get("culture", "latin"))
	var portrait := MapArt.retainer_portrait(String(rec.get("id", "")), culture, String(rec.get("gender", "")))
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.custom_minimum_size = Vector2(48, 60)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	else:
		var initial := Panels.label(I18n.t(rec.name).right(2) if I18n.lang() == "zh" else I18n.t(rec.name).left(1), UiScale.ui(), Palette.accent())
		initial.custom_minimum_size = Vector2(48, 60)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(initial)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var identity := Panels.label(I18n.t(rec.get("name", "")), UiScale.body() + 1, Palette.ink())
	identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(identity)
	var cargo: Dictionary = rec.get("cargo", {})
	var note := I18n.t("ui.party.wage") % Panels.money(int(rec.get("wage", {}).get("amount", 0)))
	if not cargo.is_empty():
		note += I18n.gap() + I18n.t("ui.party.carry_fmt") % [
			I18n.fmt("cargo.%s" % cargo.get("condition", "always")), int(cargo.get("slots", 0))]
	var terms := Panels.label(note, UiScale.ui() - 1, Palette.ink_soft())
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(terms)

	var btn := Panels.translated_button("ui.hire", Callable())
	btn.set_meta("retainer_cargo_slots", int(cargo.get("slots", 0)))
	btn.pressed.connect(func():
		_hire_ui.open(rec, culture, "open"))
	row.add_child(btn)
	return panel


func _divined_hire_row(entry: Dictionary) -> Control:
	var rec: Dictionary = entry.get("retainer", {})
	var verdict := String(entry.get("verdict", ""))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Palette.panel_style(true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var here := db.get_record(state.city)
	var culture := String(here.get("culture", "latin"))
	var portrait := MapArt.retainer_portrait(String(rec.get("id", "")), culture, String(rec.get("gender", "")))
	if portrait != null:
		var tr := TextureRect.new()
		tr.texture = portrait
		tr.custom_minimum_size = Vector2(48, 60)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	else:
		var initial := Panels.label(I18n.t(rec.name).right(2) if I18n.lang() == "zh" else I18n.t(rec.name).left(1), UiScale.ui(), Palette.accent())
		initial.custom_minimum_size = Vector2(48, 60)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(initial)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var identity := Panels.label(I18n.t(rec.get("name", "")), UiScale.body() + 1, Palette.ink())
	identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(identity)
	col.add_child(Panels.label(I18n.fmt(verdict), UiScale.ui() - 3, Palette.ink_soft()))

	var btn := Panels.translated_button("ui.hire", Callable())
	btn.pressed.connect(func():
		_hire_ui.open(rec, culture, "divined", verdict))
	row.add_child(btn)
	return panel


func _open_codex() -> void:
	FolioMotion.present(_codex_layer)
	_codex_view.open(state)


func _open_book(book_id: String = "") -> void:
	_ensure_book_reader()
	if _book_layer == null or _book_view == null:
		return
	FolioMotion.present(_book_layer)
	_book_view.open(book_id)


func _ensure_book_reader() -> void:
	## Desk opens before `_begin` builds the play overlays — create the reader
	## on demand so the seven covers work on the parchment screen too.
	if _book_layer != null and is_instance_valid(_book_layer):
		return
	_book_layer = Control.new()
	_book_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_book_layer.visible = false
	_book_layer.z_index = 80
	add_child(_book_layer)
	var bscrim := ColorRect.new()
	bscrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	bscrim.color = Palette.scrim_color()
	bscrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_book_layer.add_child(bscrim)
	var bcentre := CenterContainer.new()
	bcentre.set_anchors_preset(Control.PRESET_FULL_RECT)
	bcentre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_layer.add_child(bcentre)
	_book_view = preload("res://game/screens/book_reader.gd").new()
	_book_view.setup(db)
	bcentre.add_child(_book_view)
	_book_view.closed.connect(func(): FolioMotion.dismiss(_book_layer))
	FolioMotion.bind(_book_layer, "book")
	Panels.make_dismissable(_book_layer, _book_view,
		func() -> void:
			if _book_layer != null:
				_book_layer.visible = false)


func _step() -> Dictionary:
	return JourneyGuideCore.next_step(state, db.get_record(state.city), db, conditions,
		travel, _ctx(), clock.month())


func _track(kind: String, id := "") -> void:
	if not CityLifeCore.blocked_reason(state).is_empty() or not _reading_checkpoint.is_empty():
		return
	if not JourneyGuideCore.valid(state, db, kind, id):
		return
	executor.execute(state, [VoyageLog.bookmark(kind, id)])
	_autosave()
	_bag.layer.hide()
	_city_detail_layer.hide()
	_clear_panel()
	_open_city()


func _follow_guide() -> void:
	if not _reading_checkpoint.is_empty() or not CityLifeCore.blocked_reason(state).is_empty():
		return
	var step := _step()
	match step.kind:
		"ask":
			var link := JourneyGuideCore.Routes.directions(travel, state, step.target)
			if JourneyGuideCore.Routes.ask(travel, state, step.target):
				_refresh_hud()
				_autosave()
				_say(I18n.t("ui.track.directions") % [_city_name(link.from), _city_name(link.to)])
			if _city_view.visible:
				_open_city()
			else:
				_show_roads()
		"explore":
			_on_site_chosen(step.site)
		"depart", "prepare":
			_show_roads(RoadPanelOrigin.CITY)
		_:
			_open_bag()


func _note(list: VBoxContainer, text: String) -> void:
	var line := Panels.label(text, UiScale.ui(), Palette.ink())
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(line)


func _action(list: VBoxContainer, text: String, callback: Callable) -> Button:
	var btn := Panels.styled_button(text, callback)
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(btn)
	return btn


func _investigate(opening: String, source: String) -> void:
	if not VoyageLog.investigate(state, travel, opening, source):
		return
	_refresh_hud()
	_autosave()
	_open_bag(true, NotebookView.notice(self, "lead", opening))


func _add_pursuits(list: VBoxContainer, enquire: bool) -> void:
	var step := _step()
	if step.kind == "resume":
		return
	_note(list, _journey_guide_text(db.get_record(state.city), false, step))
	var free: bool = state.pursuit.get("kind") == "free"
	if free:
		_action(list, I18n.t("ui.track.suggest"), _open_bag.bind(true))
	else:
		_action(list, I18n.t("ui.track.roam"), _track.bind("free"))
	var goal := JourneyGuideCore.goal_for(state, db)
	if not goal.is_empty() and JourneyGuideCore.valid(state, db, "wish", goal.target):
		_action(list, I18n.t("ui.track.wish"), _track.bind("wish", goal.target))
	_add_voyage_log(list, false)
	FieldDesk.VIEWS.handoff.add_pending(self, list)
	if VoyageLog.entries(state, db, true).size() == VoyageLog.HANDOFFS.size():
		if JourneyGuideCore.valid(state, db, "city", state.start_city):
			_action(list, I18n.t("ui.track.review") % _city_name(state.start_city), _track.bind("city", state.start_city))
		_action(list, I18n.t("ui.stay.entry"), func():
			_bag.layer.hide()
			_open_city_life())
		_action(list, I18n.t("ui.track.close"), func():
			_bag.layer.hide()
			_open_ending())
	if free and not enquire:
		return
	var local_openings := VoyageLog.local_leads(state, db)
	var leads := local_openings.duplicate()
	for id in VoyageLog.nearby(state, travel):
		if id not in leads and not state.leads.has(id):
			leads.append(id)
	var heard: Array[String] = []
	for id in state.leads:
		if JourneyGuideCore.valid(state, db, "lead", id):
			if state.leads[id].has(state.city):
				heard.push_front(id)
			else:
				heard.append(id)
	if state.city in ["kilwa","sofala"]:
		preload("res://game/ui/soundings_notes.gd").add(self, list)
	if not leads.is_empty() or not heard.is_empty():
		list.add_child(Panels.heading(I18n.t("ui.track.leads")))
	for end in VoyageLog.entries(state, db, true):
		var line := str(end.id).get_slice("-", 2)
		if state.city == "kinsay" and line == "east6":
			var mapped := str(end.id).get_slice("-", 3).begins_with("5a")
			_note(list, I18n.t("ui.track.alo_map" if mapped else "ui.track.alo_return"))
		elif state.city == "cascar" and line == "inner5":
			_note(list, I18n.t("ui.track.cascar_return"))
	# Keep further opportunities reachable even when closer ones fill
	# the first two slots. A second source shares its opening's slot.
	var overflow := VBoxContainer.new()
	var extra := 0
	var visible_openings := leads.slice(0, 2)
	for opening in leads:
		if state.leads.get(opening, {}).has(state.city):
			continue
		var section := list if opening in visible_openings else overflow
		if section == overflow and opening not in heard:
			extra += 1
		var event := db.get_record(opening)
		var title := I18n.t(event.title)
		if opening not in local_openings:
			_note(section, I18n.t("ui.track.nearby") % _city_name(event.when.cities[0]))
		for method in ["person","record"]:
			var btn := _action(section, I18n.t("ui.track." + method) % title, _investigate.bind(opening, method))
			btn.set_meta("investigate", opening + "/" + method)
	for opening in heard:
		if opening not in visible_openings and visible_openings.size() < 2:
			visible_openings.append(opening)
		var section := list if opening in visible_openings else overflow
		if section == overflow:
			extra += 1
		var event := db.get_record(opening)
		var key := "ui.track.clue." + opening.get_slice("-", 2)
		var dest: String = event.when.cities[0]
		for source in state.leads[opening]:
			for witness in VoyageLog.lead_sources(state, opening, source):
				var kind := "read" if witness == "record" else "heard"
				var text := I18n.t("ui.track." + kind) % [_city_name(source), _city_name(dest)]
				if witness not in ["person", "record"]:
					var name := I18n.t("ui.soundings.title") if witness == "soundings" else NotebookView.brief(self, "event", witness)
					if not name.is_empty():
						text += " · " + I18n.t("ui.notebook.source") % name
				_note(section, text)
		if I18n.has(key):
			_note(section, I18n.t(key))
		var follow := _action(section, I18n.t("ui.track.track") % I18n.t(event.title), _track.bind("lead", opening))
		follow.set_meta("lead", opening)
	if extra > 0:
		overflow.hide()
		var more := _action(list, I18n.t("ui.track.more") % extra, func(): overflow.visible = not overflow.visible)
		more.set_meta("more_leads", extra)
		list.add_child(overflow)
	else:
		overflow.free()


func _add_voyage_log(list: VBoxContainer, finished: bool) -> void:
	var scenes := VoyageLog.entries(state, db, finished)
	if scenes.is_empty():
		return
	var zh := I18n.lang() == "zh"
	var caption := "未完的约定" if zh else "Promises to keep"
	if finished:
		caption = "走过的路" if zh else "Completed voyages"
	list.add_child(Panels.heading(caption))
	for scene in scenes:
		var opening := db.get_record(VoyageLog.first_id(scene))
		var place := _city_name(scene.when.cities[0])
		var line := I18n.t(opening.title) + "   →   " + place + " · " + I18n.t(scene.title)
		var previous := VoyageLog.previous_choice(scene, state, db)
		if finished:
			if not previous.is_empty():
				line += "\n" + ("沿途的决定　" if zh else "Along the way  ") + I18n.t(previous.label)
			line += "\n" + I18n.t(scene.choices[0].resultText)
			var page := FirstFour.page(scene, FirstFour.line_of(state.character), state.flags)
			if page.has("personal"):
				line += "\n" + I18n.t(page.choices[0].next)
		else:
			if not I18n.t(scene.title).contains("/5"):
				line += "  " + String(scene.id).get_slice("-", 3).left(1) + "/5"
			if not previous.is_empty():
				line += "\n" + ("上次选择　" if zh else "Last choice  ") + I18n.t(previous.label)
				line += "\n" + I18n.t(previous.resultText).get_slice("\n\n", 0)
				if previous.has("next"):
					line += "\n" + I18n.t(previous.next).get_slice("\n\n", 0)
			var task := FirstFour.task_key(scene.id)
			if not task.is_empty() and I18n.has(task):
				line += "\n" + place + " · " + I18n.t(task)
		var note := Panels.label(line, UiScale.ui(), Palette.ink())
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(note)
		if not finished and CityLifeCore.blocked_reason(state).is_empty():
			var id := VoyageLog.first_id(scene)
			var label := "ui.track.current" if state.pursuit.get("id") == id else "ui.track.now"
			var btn := _action(list, I18n.t(label) + " · " + place, _track.bind("voyage", id))
			btn.set_meta("opening", id)
			var dest: String = scene.when.cities[0]
			if dest != state.city and int(state.revealed.get(dest, 0)) > 0:
				_action(list, I18n.t("ui.track.look") % place, func():
					_bag.layer.hide()
					_on_city_clicked(db.get_record(dest)))
		if finished:
			var image := MapArt.voyage_result(scene.id)
			if image:
				var plate := TextureRect.new()
				plate.texture = image
				plate.custom_minimum_size = Vector2(0, 184)
				plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
				list.add_child(plate)


func _add_inherited_pages(list: VBoxContainer) -> void:
	for volume in state.legacy.get("volumes", []):
		if not volume is Dictionary or not volume.get("voyage_pages") is Array:
			continue
		var lines := PackedStringArray()
		for id in volume.voyage_pages:
			if not str(id).begins_with("ev-voyage-"):
				continue
			var scene := db.get_record(str(id))
			if not scene.is_empty():
				lines.append(_city_name(scene.when.cities[0]) + " · " + I18n.t(scene.title))
		if lines.is_empty():
			continue
		var pages := Panels.label("\n".join(lines), UiScale.ui(), Palette.ink_soft())
		pages.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pages.hide()
		_action(list, I18n.t("ui.track.inherited") % _city_name(volume.last_city), func(): pages.visible = not pages.visible)
		list.add_child(pages)


func _add_voyage_starts(list: VBoxContainer) -> void:
	var leads: Array[String] = []
	for event in db.get_table("events"):
		var id := String(event.id)
		if not id.begins_with("ev-voyage-") or not id.ends_with("-1") or VoyageLog.started(state, id):
			continue
		var city_id := String(event.when.cities[0])
		var label := _city_name(city_id) + "   ·   " + I18n.t(event.title)
		if city_id == state.city:
			leads.push_front("◆ " + label)
		else:
			leads.append(label)
	if leads.is_empty():
		return
	var caption := "打听沿途的故事" if I18n.lang() == "zh" else "Ask about other voyages"
	var note := Panels.label("\n".join(leads), UiScale.ui(), Palette.ink())
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.visible = false
	var toggle := Panels.styled_button(caption + "  (%d)" % leads.size(), func(): note.visible = not note.visible)
	toggle.name = "VoyageLeads"
	list.add_child(toggle)
	list.add_child(note)


func _open_notebook(keep_query := false) -> void:
	_leave_field()
	_bag.title.text = I18n.t("ui.notebook.title")
	_bag.switch_view.text = I18n.t("ui.bag")
	_bag.search.placeholder_text = I18n.t("ui.notebook.find")
	if not keep_query:
		_bag.search.text = ""
	_bag.search.show()
	_bag.purse.hide()
	NotebookView.open(self)
	FolioMotion.present(_bag.layer)


func _open_bag(enquire := false, receipt := "") -> void:
	_leave_field()
	_bag.title.text = I18n.t("ui.bag")
	_bag.switch_view.text = I18n.t("ui.notebook.title")
	_bag.search.hide()
	_bag.purse.show()
	_bag.erase("entries")
	var list: VBoxContainer = _bag["list"]
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	if not receipt.is_empty():
		_note(list, receipt)
	var person_name := String(state.character.get("person_name", ""))
	if not person_name.is_empty():
		var role := db.get_record(String(state.character.get("archetype_id", "")))
		var role_key := FirstFour.role_name(FirstFour.line_of(state.character), role.get("name", ""))
		list.add_child(Panels.label(I18n.t("ui.bag.traveller") % [
			I18n.t(person_name), I18n.t(role_key)],
			UiScale.body(), Palette.ink()))

	TravellerStoryView.add_to_bag(self, list)
	var goal := _goal_text()
	if not goal.is_empty():
		var line := Panels.label(goal, UiScale.ui(), Palette.ink_soft())
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.name = "TravelGoal"
		list.add_child(line)
	if not FieldDesk.sections(state).is_empty() and _reading_checkpoint.is_empty():
		_action(list, I18n.t("ui.field.desk") + I18n.gap() + _city_name(state.city), _open_field)
	_add_pursuits(list, enquire)
	(list.get_parent() as ScrollContainer).scroll_vertical = 0
	list.add_child(Panels.heading(I18n.t("ui.folio.cargo")))
	var order := Market.Freight.active(state)
	if not order.is_empty():
		_note(list, preload("res://game/ui/freight_board.gd").summary(db, order))
	var here := db.get_record(state.city)
	var rows := 0
	for gid in state.goods:
		var g := db.get_record(String(gid))
		if g.is_empty():
			continue
		var n := int(state.goods[gid])
		var line := I18n.t("ui.cargo.bulk_line") % [I18n.t(g.get("name", "")), n, int(g.get("bulk", 1)) * n]
		if here.has("market"):
			var basis: Dictionary = state.purchases.get(gid, {})
			var offer := _market.sale_quote(g, here, state.jdn, state.seed, basis)
			if offer.blocked:
				line += I18n.gap() + I18n.t("ui.market.local_grant")
			else:
				line += I18n.gap() + I18n.t("ui.cargo.sell_here") % Panels.money(offer.net)
		list.add_child(_icon_line(MapArt.goods_icon(String(gid)), line, String(gid)))
		rows += 1

	for it in state.items:
		list.add_child(_icon_line(MapArt.item_icon(String(it)),
			I18n.fmt("item.%s" % it), String(it)))
		rows += 1

	if rows == 0:
		list.add_child(Panels.translated_label("ui.cargo.empty_hands", UiScale.ui(), Palette.ink_soft()))

	_bag.purse.text = I18n.t("ui.cargo.purse_line") % [
		_market.cargo_used(state), state.cargo_slots, Panels.money(state.coins)]
	list.add_child(Panels.rule())
	list.add_child(Panels.heading(I18n.t("ui.folio.notes")))
	# Learned arts and the codex belong here too — they are what the journey
	# actually accumulates.
	if not state.learned_divinations.is_empty():
		var arts: Array[String] = []
		for d in state.learned_divinations:
			arts.append(I18n.t("div.%s.name" % d))
		list.add_child(Panels.label(I18n.t("ui.bag.arts_known") % I18n.list(
			PackedStringArray(arts)), UiScale.ui(), Palette.ink_soft()))
	list.add_child(Panels.label(I18n.t("ui.bag.codex_stickers") % [
		state.codex.size(), state.stickers.size()], UiScale.ui(), Palette.ink_soft()))
	_add_voyage_starts(list)
	_add_voyage_log(list, true)
	_add_inherited_pages(list)
	FolioMotion.present(_bag.layer)


func _icon_line(icon: Texture2D, text: String, id := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(Panels.goods_mark(id, icon, text, Metrics.icon_lg()))
	var lbl := Panels.label(text, UiScale.ui(), Palette.ink())
	# Without wrapping, a long English goods row sets the list's minimum width,
	# which inflates the bag panel past the window and drags the close button
	# off-screen with it.
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	return row


## Reader settings, reachable from anywhere including the city interior.
## All map-and-journal commands that used to crowd the top-right bar live here
## now, so the top of the screen stays clear of the map art.
func _build_settings() -> void:
	if not _settings.is_empty():
		_settings.layer.queue_free()
	_settings = Panels.overlay(self, Vector2(600, 600))
	var shell: VBoxContainer = _settings["box"]
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	shell.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", Metrics.md())
	scroll.add_child(content)
	_settings["box"] = content
	_settings["scroll"] = scroll
	var close := Panels.translated_button("ui.close", func(): FolioMotion.dismiss(_settings.layer))
	close.set_meta("i18n_key", "ui.close")
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	shell.add_child(close)
	_settings.layer.resized.connect(func(): Panels.fit_panel(_settings.panel, Vector2(600, 600)))
	_fill_settings(_settings["box"])
	FolioMotion.bind(_settings.layer, "settings")


## Populates the settings box. Extracted so a language switch can rebuild the
## panel text in place: every button label is authored against the current
## I18n, so switching zh/en must re-read them rather than restyle stale ones.
func _setting_row(box: VBoxContainer, key: String, value: String, callback: Callable) -> Button:
	var row := HBoxContainer.new()
	var label := Panels.label(I18n.t(key).strip_edges().trim_suffix("：").trim_suffix(":"), UiScale.ui(), Palette.ink())
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := Panels.styled_button(value, callback)
	button.name = key.replace(".", "_")
	button.custom_minimum_size.x = 162
	row.add_child(button)
	box.add_child(row)
	return button


func _on_off(enabled: bool) -> String:
	return I18n.t("ui.high_contrast_on" if enabled else "ui.high_contrast_off")


func _apply_preferences(key: String) -> void:
	UiScale.save()
	_restyle_all()
	_rebuild_settings_text()
	var current := _settings.box.find_child(key.replace(".", "_"), true, false) as Button
	if current:
		current.grab_focus()


func _save_and_return() -> void:
	if state == null or state.life.get("deceased", false):
		return
	if not _save("auto"):
		# Never leave the live game behind on a failed write.
		var warning := AcceptDialog.new()
		warning.dialog_text = I18n.t("ui.desk.save_failed")
		warning.confirmed.connect(warning.queue_free)
		warning.canceled.connect(warning.queue_free)
		add_child(warning)
		warning.popup_centered()
		return
	get_tree().reload_current_scene()


func _fill_settings(box: VBoxContainer) -> void:
	box.add_theme_constant_override("separation", Metrics.sm())
	box.add_child(Panels.translated_label("ui.settings" if state == null else "ui.folio.menu", UiScale.title(), Palette.ink()))
	if state != null:
		var tools := HFlowContainer.new()
		box.add_child(tools)
		for entry in [["ui.manage_saves", _open_save_manager], ["ui.books_desk", _open_book],
				["ui.codex", _open_codex], ["annex.open", _open_divination_annex], ["ui.ending", _open_ending],
				["ui.desk.save_return", _save_and_return]]:
			var callback: Callable = entry[1]
			tools.add_child(Panels.index_row(Panels.translated_button(entry[0], func():
				_settings.layer.hide()
				callback.call())))
	box.add_child(Panels.rule())
	box.add_child(Panels.heading(I18n.t("ui.folio.read")))
	_setting_row(box, "ui.font_size_fmt", UiScale.label(), func():
		UiScale.cycle()
		_apply_preferences("ui.font_size_fmt"))
	_setting_row(box, "ui.high_contrast", _on_off(UiScale.high_contrast), func():
		UiScale.high_contrast = not UiScale.high_contrast
		_apply_preferences("ui.high_contrast"))
	_setting_row(box, "ui.language", I18n.t("ui.lang_%s" % I18n.lang()), func():
		I18n.load_lang("zh" if I18n.lang() == "en" else "en")
		_apply_preferences("ui.language")
		if _hud != null:
			_hud.build()
			_refresh_hud())
	box.add_child(Panels.rule())
	box.add_child(Panels.heading(I18n.t("ui.folio.sound")))
	var mute := _setting_row(box, "ui.sound", _on_off(_audio_ready() and not _audio.muted), Callable())
	mute.pressed.connect(func():
		if _audio_ready():
			_audio.toggle_mute()
			mute.text = _on_off(not _audio.muted))
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", Metrics.md())
	volume_row.add_child(Panels.translated_label("ui.volume", UiScale.ui(), Palette.ink()))
	var volume := HSlider.new()
	volume.min_value = -60.0
	volume.max_value = 6.0
	volume.step = 1.0
	volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume.tooltip_text = I18n.t("ui.volume")
	var level := Panels.label("", UiScale.ui(), Palette.ink_soft())
	level.custom_minimum_size.x = 76
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _audio_ready():
		volume.value = _audio.volume_db
		volume.value_changed.connect(func(v: float): _audio.volume_db = v)
	level.text = "%d dB" % volume.value
	volume.value_changed.connect(func(v: float): level.text = "%d dB" % v)
	volume_row.add_child(volume)
	volume_row.add_child(level)
	box.add_child(volume_row)
	_setting_row(box, "ui.reduce_motion", _on_off(Motion.reduce_motion), func():
		Motion.reduce_motion = not Motion.reduce_motion
		_apply_preferences("ui.reduce_motion"))


## Language switch rebuilds the settings column so every label re-reads the
## new locale instead of showing stale text from the previous one.
func _rebuild_settings_text() -> void:
	if not _settings.has("box"):
		return
	var box: VBoxContainer = _settings["box"]
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	_fill_settings(box)


func _on_traded() -> void:
	var effects: Array = _market_view.take_pending()
	if effects.is_empty():
		return
	var before := state.coins
	var res := executor.execute(state, effects, {"rng": rng, "event_id": "market:" + state.city})
	_log_effects(res)
	if _audio_ready():
		_audio.sfx("coin" if state.coins != before else "nav_cloth")
	_refresh_hud()
	_sync_city_status()
	_market_view.refresh()
	_autosave()


func _leave_market() -> void:
	_market_layer.hide()
	_open_city()


func _open_market() -> void:
	var c := db.get_record(state.city)
	if c.is_empty() or not c.has("market"):
		return
	FolioMotion.present(_market_layer)
	_market_view.open(c, state, state.jdn)


func _open_city() -> void:
	if is_instance_valid(_melibar):
		_leave_melibar()
	if CityLifeCore.retired(state):
		_open_city_life()
		return
	var c := db.get_record(state.city)
	# Market-only towns (including Cairo) still have a usable city interior.
	# An empty exploration list must not send the traveller back to the map.
	if c.is_empty():
		_show_roads(RoadPanelOrigin.CITY)
		return
	if _audio_ready():
		_audio.set_place(c)
	Panels.Art.set_place(self, c)
	_city_view.visible = true
	var step := _step()
	_city_view.preferred = step.get("site", "")
	_city_view.show_city(c, state, conditions, _ctx())
	_sync_city_status(step)
	if _pending_chapter or _pending_roster or not _pending_award.is_empty():
		var notice := _pending_award
		if _pending_chapter or _pending_roster:
			if not notice.is_empty(): notice += "\n"
			notice += I18n.t("first.unlocked" if _pending_roster else "craft.bound")
		_say(notice)
		NotebookView.announce(self, notice, _pending_chapter, _pending_roster)
		_pending_award = ""
		_pending_chapter = false
		_pending_roster = false
	if not _city_view.preferred.is_empty():
		_city_view.focus_event.call_deferred(_city_view.preferred)
	elif not _dialog_layer.visible:
		_city_view.guide_button.grab_focus.call_deferred()
	if is_instance_valid(_walk):
		_walk.hide()
		_city_view.set_walking(false)
	if state.city != "kinsay" and is_instance_valid(_walk):
		_walk.queue_free()
		_walk = null


func _leave_melibar(action := "") -> void:
	if not is_instance_valid(_melibar):
		return
	_melibar.hide()
	_melibar.queue_free()
	_melibar = null
	_city_view.set_walking(false)
	if state.city != "melibar":
		return
	_city_view.focus_walk_button()
	if action == "market":
		_open_market()
	elif not action.is_empty():
		for card in _city_view._figures.get_children():
			if card is Button and card.get_meta("event_id", "") == action and not card.disabled:
				if card.toggle_mode:
					card.button_pressed = true
					_city_view.focus_event(action)
				else:
					card.pressed.emit()
				return


func _open_walk() -> void:
	if state.city == "melibar" and state.active_journey.is_empty():
		if is_instance_valid(_melibar):
			return
		_melibar = load("res://game/melibar/walk.gd").new()
		_melibar.setup(_city_view._figures, _city_view.preferred)
		_melibar.leave.connect(_leave_melibar)
		_city_view.set_walking(true)
		_city_view.add_child(_melibar)
		return
	if state.city != "kinsay" or not state.active_journey.is_empty():
		return
	if not is_instance_valid(_walk):
		if _use_3d:
			_walk = load("res://game/kinsay/walk_3d.gd").new()
		else:
			_walk = preload("res://game/kinsay/walk.gd").new()
		_walk.name = "KinsayWalk"
		_walk.blocked = func(): return _top_modal() != null
		_walk.city_requested.connect(_show_city_menu)
		_walk.event_requested.connect(_on_site_chosen)
		_walk.market_requested.connect(_open_market)
		_walk.changed.connect(_on_walk_changed)
		_city_view.add_child(_walk)
		if not _use_3d:
			_walk.air.rest_behind(_port_shot)
			_walk.air.rest_behind(_transit_tex)
	_city_view.set_walking(true)
	if _use_3d:
		_walk.bind(state, db, conditions, executor, _ctx(), _walk_restore)
		_walk_restore = {}
	else:
		_walk.bind(state, db, conditions, executor, _ctx())


func _show_city_menu() -> void:
	_walk.hide()
	_city_view.set_walking(false)
	_city_view.show_city(db.get_record(state.city), state, conditions, _ctx())
	_city_view.focus_walk_button()


func _on_walk_changed() -> void:
	_refresh_hud()
	_sync_city_status()
	if not _save("auto"):
		_walk.warn_save()


func _goal_text() -> String:
	var goal := JourneyGuideCore.goal_for(state, db)
	var target := String(goal.get("target", ""))
	if target.is_empty():
		return ""
	var line := FirstFour.line_of(state.character)
	if not line.is_empty() and not FirstFour.finished(state):
		return I18n.t("first.goal") % [_city_name(target), I18n.t("first." + line + ".task")]
	var network: bool = goal.get("type") == "network"
	var key := "ui.guide.goal_network" if network else "ui.guide.goal_reach"
	if JourneyGuideCore.achieved(state, goal):
		key = "ui.guide.goal_connected" if network else "ui.guide.goal_arrived"
	return I18n.t(key) % _city_name(target)


func _journey_guide_text(city: Dictionary, include_goal := true, step: Dictionary = {}) -> String:
	if step.is_empty():
		step = JourneyGuideCore.next_step(state, city, db, conditions, travel, _ctx(), clock.month())
	var next_text := ""
	match step.kind:
		"explore":
			next_text = I18n.t("ui.guide.explore") % I18n.t(db.get_record(step.site).title)
		"depart", "prepare":
			next_text = I18n.t("ui.track.next" if step.kind == "depart" else "ui.guide.prepare") % _city_name(step.destination)
			if step.get("source", "").begins_with("ev-voyage-coast8-") and not state.flags.has("soundings.checked"):
				var message := "ui.soundings.ready" if Soundings.seen(state, "copy") else "ui.track.rope"
				next_text = I18n.t(message) + " " + next_text
			for reason in step.get("reasons", []):
				next_text += " " + preload("res://game/ui/road_advice.gd").explain(reason, state, step.opens)
		"ask":
			next_text = I18n.t("ui.track.ask") % _city_name(step.target)
		"choose", "free":
			return I18n.t("ui.track." + step.kind)
		"resume":
			return I18n.t("ui.continue_pending")
		"blocked":
			return preload("res://game/ui/road_advice.gd").blocked(step, state)
		_:
			return I18n.t("ui.track.unreachable")
	var goal := _goal_text() if include_goal else ""
	if step.has("task"):
		var task := I18n.t(step.task)
		if step.kind == "explore":
			return task
		goal = _city_name(step.target) + " · " + task
	elif step.has("opening"):
		var title := I18n.t(db.get_record(step.opening).title)
		if step.has("source"):
			title = I18n.t("ui.track.source") % title
		if step.kind in ["depart","prepare"] and step.target != step.destination:
			title = I18n.t("ui.track.route") % [title, _city_name(step.target)]
		if step.get("evidence", "") != "":
			title += " · " + I18n.t("ui.track.recent") % I18n.t(step.evidence)
		elif step.kind != "explore":
			var clue := "ui.track.clue." + str(step.opening).get_slice("-", 2)
			if I18n.has(clue) and not str(step.get("source","")).begins_with("ev-voyage-coast8-"):
				title += " · " + I18n.t(clue)
		if step.kind == "explore" and step.site == step.opening:
			var clue := "ui.track.clue." + str(step.opening).get_slice("-", 2)
			if I18n.has(clue):
				next_text = I18n.t(clue)
		else:
			goal = title
	elif step.has("target") and state.pursuit.get("kind") in ["city","wish"]:
		goal = I18n.t("ui.track.track") % _city_name(step.target)
	if goal.is_empty():
		return I18n.t("ui.guide.next_only") % next_text
	return I18n.t("ui.guide.line") % [goal, next_text]


## Autosave on arrival. GDD's journeys run to four hundred days; losing one to
## a crash is the kind of thing a player does not come back from.
func _autosave() -> void:
	if not _save("auto"):
		# Save failure must never block arrival, but it must be visible. Silent
		# failure gives the player false confidence until the next launch.
		_say("[color=#8a4a3a]· %s[/color]" % I18n.t("log.autosave_failed"))


func _save(slot: String) -> bool:
	if not _active_slot.is_empty():
		if slot != "auto" and slot != _active_slot:
			return false
		slot = _active_slot
	return _write_snapshot(slot)


func _write_snapshot(slot: String, create_only := false) -> bool:
	# Wall-clock time comes from the presentation layer; the kernel never reads it.
	var extra := {"archetype": _archetype_id, "run_rng_seed": _run_rng_seed,
		"chain_page": _pending_pages_in_sequence, "reading": _reading_checkpoint}
	if not _active_slot.is_empty():
		extra["journey_slot"] = _active_slot
	if state.city == "kinsay":
		if is_instance_valid(_walk) and _use_3d and _walk.state == state:
			extra["kinsay_view"] = _walk.street.snapshot()
		elif not _walk_restore.is_empty():
			extra["kinsay_view"] = _walk_restore
	var saved := SaveGame.write(slot, state, clock, extra,
		Time.get_datetime_string_from_system(true), create_only)
	if saved:
		_register_first_clear()
	return saved


func _register_first_clear() -> void:
	if _more_available or FirstFour.line_of(state.character) not in FirstFour.STARTERS or not FirstFour.finished(state):
		return
	_more_available = FirstFour.register_clear(state)
	if _more_available:
		_pending_roster = true
	else:
		_say(I18n.t("first.retry"))


func _load(slot: String) -> bool:
	var doc := SaveGame.read(slot)
	if doc.is_empty():
		return false
	var previous := _active_slot
	if not previous.is_empty() or SaveGame.numbered(slot):
		_active_slot = slot
	if _restore_document(doc):
		_save_manager.active_slot = _active_slot
		return true
	_active_slot = previous
	return false


func _restore_document(doc: Dictionary) -> bool:
	var back := SaveGame.deserialize(doc, db)
	if back.is_empty():
		return false
	if is_instance_valid(_city_table):
		_city_table.reset_session()
	if is_instance_valid(_street):
		_street.close()
	state = back["state"]
	var view_data: Variant = back.extra.get("kinsay_view", {})
	_walk_restore = view_data if view_data is Dictionary and state.city == "kinsay" else {}
	EffectExecutor.restore_purse(state)
	_pending_award = ""
	_pending_chapter = false
	_pending_roster = false
	_register_first_clear()
	var previous_award := _city_view.get_node_or_null("WishAward")
	if previous_award:
		_city_view.remove_child(previous_award)
		previous_award.queue_free()
	_hide_transit()
	_travel_confirm_layer.hide()
	_city_view.hide()
	_current_event = {}
	_reading_checkpoint = {}
	_result_then_chain = false
	if is_instance_valid(_walk):
		_walk.hide()
		_city_view.set_walking(false)
	clock = back["clock"]
	_archetype_id = String(state.character.get("archetype_id", back.extra.get("archetype", "")))
	if not _archetype_id.is_empty() and not state.character.has("archetype_id"):
		state.character["archetype_id"] = _archetype_id
	# The RNG is reseeded from the saved seed, so a loaded world continues
	# deterministically rather than diverging from the run that produced it.
	_run_rng_seed = String(back.extra.get("run_rng_seed", state.seed))
	rng = Rng.new(_run_rng_seed)
	# Older saves recorded these visits before their follow-on stories gained
	# flags. Restore the prerequisites from the once-only visit history.
	var legacy_site_flags := {
		"ev-gap-basora-scene": "fl-basora-aunt-basket-safe",
		"ev-gap-ninive-scene": "fl-ninive-bowl-sent",
		"ev-gap-ispahan-scene": "fl-ispahan-blue-cloth-ready",
		"ev-gap-novogardia-scene": "fl-novogardia-scale-ready",
	}
	var site_flag_effects: Array = []
	for event_id in legacy_site_flags:
		var flag_id := String(legacy_site_flags[event_id])
		if state.once_fired.get(event_id, false) and not state.flags.get(flag_id, false):
			site_flag_effects.append({"op": "flag", "value": flag_id,
				"reason": "restored-completed-city-visit"})
	if not site_flag_effects.is_empty():
		executor.execute(state, site_flag_effects, {"rng": rng,
			"event_id": "legacy-city-site-flags"})
	_say("[color=#4a6a4a]%s[/color]" % I18n.t("ui.load.banner") % [_city_name(state.city), state.days_elapsed])
	executor.record_wish(state, db, true)
	# Restored numbers are not news. Without this the HUD would light up the
	# whole bar blue on load, as though the player had just earned three
	# hundred days and a purse in one step.
	if _hud != null:
		_hud.silence_next()
	# Same stranding guard as arrival: a loaded world must never pin the
	# player inside a city with no known way out.
	travel.ensure_way_out(state, clock.month())
	_refresh_hud()
	_map.center_on(state.city)
	if _audio_ready():
		_audio.set_jdn(state.jdn)
		if not state.active_journey.is_empty():
			var origin := db.get_record(String(state.active_journey.get("origin", state.city)))
			_audio.set_place(origin)
			_audio.set_travel(_journey_scene())
		else:
			_audio.set_place(db.get_record(state.city))
	_dialog_layer.visible = false
	_market_layer.visible = false
	if _city_detail_layer != null:
		_city_detail_layer.visible = false
	_codex_layer.visible = false
	if _book_layer != null:
		_book_layer.visible = false
	_craft.close()
	_bag["layer"].visible = false
	_pending_pages_in_sequence = maxi(0, int(back.extra.get("chain_page", 0)))
	if _city_life_layer != null:
		_city_life_layer.hide()
	if CityLifeCore.retired(state):
		_open_city_life()
		return true
	# A terminal save resumes at its closing page.  It must never reopen the
	# city beneath the ending or archive the same life twice on repeated loads.
	if bool(state.life.get("deceased", false)):
		_open_death()
		return true
	if not state.active_journey.is_empty():
		# A resumed journey has not been through the departure screen, so the
		# bottom-right panel would sit blank behind the queued road event (and
		# then the arrival's entry event) — reading as "the route vanished".
		# Populate it now; every route renders disabled with "journey in
		# progress", which is the same state the roads panel shows mid-trip.
		_show_roads(RoadPanelOrigin.RESUME)
	if _resume_reading(back.extra.get("reading", {})) or _show_next_pending_event():
		return true
	if not state.active_journey.is_empty():
		_complete_journey()
	else:
		_open_city()
	return true


## An already applied choice must only replay the text, never its effects.
## Absent or obsolete presentation data falls through to the durable FIFO.
func _resume_reading(page: Variant) -> bool:
	if not page is Dictionary or page.is_empty() or not state.active_event.is_empty():
		return false
	if page.has("entry"):
		if not state.active_journey.is_empty() or not state.pending_events.is_empty():
			return false
		var entry := events.pick("entry", state, rng, _ctx())
		if entry.is_empty() or entry.id != page.entry:
			return false
		_reading_checkpoint = page
		_show_event(entry)
		return true
	var event_id := str(page.get("event", ""))
	# A malformed or stale checkpoint must never disclose an unplayed ending.
	if (event_id.begins_with("ev-voyage-") or event_id.begins_with(Letters.PREFIX)) \
			and not state.once_fired.get(event_id, false):
		return false
	var ev := Trades.page(event_id, state) if event_id.begins_with(Trades.PREFIX) else db.get_record(event_id)
	if event_id.begins_with(Letters.PREFIX):
		ev = Letters.page(event_id)
	ev = FirstFour.page(ev, FirstFour.line_of(state.character), state.flags)
	var index := int(page.get("choice", -1))
	var choices: Array = ev.get("choices", [])
	if index < 0 or index >= choices.size():
		return false
	var key := String(choices[index].get("resultText", ""))
	if key.is_empty() or not I18n.has(key):
		return false
	if key != page.get("result", ""):
		var old_key := Letters.legacy_result(event_id, index)
		if old_key.is_empty() or old_key != page.get("result", ""):
			return false
		page = page.merged({"result": key}, true)
	_reading_checkpoint = page
	_current_event = ev
	_result_then_chain = not state.pending_events.is_empty()
	_present_result(key, ev, index, true)
	return true


func _sync_city_status(step: Dictionary = {}) -> void:
	if _city_view == null or not _city_view.has_method("set_status"):
		return
	var c := db.get_record(state.city)
	if _city_view.visible:
		if step.is_empty():
			step = _step()
		_city_view.set_journey_guide(_journey_guide_text(c, true, step))
		var key: String = {"depart":"ui.set_out","prepare":"ui.set_out","choose":"ui.bag",
			"ask":"ui.track.ask_button","explore":"ui.track.local_button",
			"free":"ui.bag","blocked":"ui.bag"}.get(step.kind, "ui.track.action")
		_city_view.guide_button.text = I18n.t(key)
		_city_view.guide_button.accessibility_name = _city_view._guide.text + " " + I18n.t(key)
		_city_view.guide_button.disabled = step.kind == "resume"
		_city_view.news_button.visible = step.kind not in ["free","resume","choose","blocked"]
		_city_view.inquiry_button.visible = not FieldDesk.sections(state).is_empty()
		_city_view.inquiry_button.text = I18n.t("ui.field.desk")
		_city_view.news_button.text = I18n.t("ui.track.news")
	var g := clock.date.civil(String(c.get("culture", "latin")))
	_city_view.set_status(state.coins, _market.cargo_used(state),
		state.cargo_slots, state.days_elapsed,
		I18n.t("ui.date.full") % [g["year"], g["month"], g["day"]])


func _close_city() -> void:
	var unfolding := _city_view.visible
	_show_roads(RoadPanelOrigin.CITY)
	if unfolding and not _city_view.visible:
		FolioMotion.turn(_map, "map")


func _restyle_all() -> void:
	Panels.Art.set_place(self, db.get_record(state.city) if state != null else {}, true)
	for layer in _modal_entries().layers:
		var fx := layer.get_node_or_null("FolioMotion") as FolioMotion
		if fx:
			fx.restyle()
	theme = Panels.ui_theme()
	_relang_controls()
	if _audio_ready():
		_on_mute_changed(_audio.muted)
	if _log:
		_log.add_theme_font_size_override("normal_font_size", UiScale.body())
		_log.add_theme_color_override("default_color", Palette.ink())
	if _journal_toggle:
		Panels.style_button(_journal_toggle)
	for wrap in [_log_wrap, _panel_wrap]:
		if wrap != null and is_instance_valid(wrap):
			Panels.apply_card(wrap, "book" if wrap == _log_wrap else "atlas")
	if _hud and _hud.has_method("restyle"):
		_hud.restyle()
	if _dialog and _dialog.has_method("restyle"):
		if state != null and not _current_event.is_empty():
			if _dialog.is_result_page():
				_dialog.field_context = FieldDesk.context(state, _current_event.id, true)
			else:
				FieldDesk.prepare_reading(self, _current_event)
		_dialog.set_chain_context(_pending_context())
		if _dialog.is_result_page() and _reading_checkpoint.has("choice"):
			_dialog.receipt = NotebookView.receipt(self, _reading_checkpoint.event, _reading_checkpoint.choice)
		_dialog.restyle()
	if _city_view and _city_view.has_method("restyle"):
		_city_view.restyle()
	if _market_view and _market_view.has_method("restyle"):
		_market_view.restyle()
	if _city_detail_card and _city_detail_card.has_method("restyle"):
		_city_detail_card.restyle()
	if _codex_view and _codex_view.has_method("restyle"):
		_codex_view.restyle()
	if _book_view and _book_view.has_method("restyle"):
		_book_view.restyle()
	if _save_manager != null:
		_save_manager.restyle()
	if _annex_view != null:
		_annex_view.restyle()
	if _city_life_view != null:
		_city_life_view.restyle()
	# The overlays have no restyle() of their own, and used to be skipped
	# entirely — switching to high contrast left the bag, party, ending,
	# settings and hire panels on the old parchment. Those are exactly the
	# panels a reader who just asked for high contrast is about to open.
	for ui in [_bag, _party, _ending_ui, _settings]:
		if ui is Dictionary and ui.has("layer") and is_instance_valid(ui["layer"]):
			Panels.restyle_tree(ui["layer"])
	if state != null and _ending_ui.has("scene") and _ending_ui.layer.visible:
		_style_last_page()
	if _hire_ui != null and _hire_ui.has_method("restyle"):
		_hire_ui.restyle()
	_refresh_controls()
	if state != null:
		_sync_city_status()
		if _panel != null and _panel.has_meta("roads_origin") and not _city_view.visible:
			_show_roads(_panel.get_meta("roads_origin"))
		if _bag.has("list") and _bag.layer.visible:
			if _bag.has("section"):
				_open_field(_bag.section)
			elif _bag.search.visible:
				_open_notebook(true)
			else:
				_open_bag()
	# The docks grew or shrank, so the map has more or less room than it did.
	_resize_docks()
	_apply_projection()
	if _map:
		_map.queue_redraw()


func _examine_detail(id: String, point: int) -> void:
	if _top_modal() != _dialog_layer or id != _current_event.get("id") or _dialog.is_result_page() or _dialog._submitted:
		return
	if SceneWork.examine(db, state, executor, id, point):
		_dialog.comparison.sync(state.flags)
		_autosave()
		if _audio_ready():
			_audio.sfx("page")


func _work_requested(id: String) -> void:
	if _top_modal() != _dialog_layer or id != _current_event.get("id") or _dialog.is_result_page():
		return
	var page := SceneWork.entry(db, state, id)
	if page.is_empty() or page.done:
		return
	if page.first or page.get("local",false):
		_scene_work.open(db, state, executor, page)
	elif SceneWork.act(db, state, executor, id, "show"):
		_work_changed()
		if _audio_ready():
			_audio.sfx("page")


func _work_changed() -> void:
	_dialog.work_page = SceneWork.entry(db, state, _current_event.id)
	if _dialog.work_page.get("done", false):
		_dialog.refresh_work()
		_dialog.reveal_response.call_deferred()
		_sync_city_status()
	_autosave()


func _show_event(ev: Dictionary) -> void:
	_scene_work.close()
	_dialog.work_page = SceneWork.entry(db, state, ev.id)
	ev = FirstFour.page(ev, FirstFour.line_of(state.character), state.flags)
	_current_event = ev
	_result_then_chain = false  # a new page invalidates any stale result-then-chain
	var states := events.choice_states(ev, state, _ctx())
	var art: Texture2D = null
	var c := db.get_record(state.city)
	var culture := String(c.get("culture", "latin")) if not c.is_empty() else "latin"
	Panels.Art.set_place(self, c)
	_apply_story_scene(ev, c)
	art = MapArt.event_portrait(ev, culture) if not String(ev.id).begins_with("ev-zayton-") else null
	_dialog_layer.visible = true
	_dialog.lead_origin = ""
	var sources: Dictionary = state.leads.get(ev.id, {})
	if not sources.is_empty():
		_dialog.lead_origin = db.get_record(sources.keys()[0]).get("name", "")
	FieldDesk.prepare_reading(self, ev)
	var context := _pending_context()
	if ev.has("sender"):
		context = I18n.t("letter.from") % [_city_name(ev.sender), RoadAdvice.date(ev.written)]
	var previous := events.prior_response(ev,state)
	if ev.id == "ev-thread-caiju-return" and not previous.is_empty():
		previous = "bank.play" if state.flags.get("thread.choice.caiju.1",false) else "bank.stop"
	var town_action := FieldDesk.town_source(db,state,ev.id)
	if not town_action.is_empty():
		previous = town_action.label
	_dialog.show_event(ev, states, art, context, previous, town_action)
	if _dialog.has_method("animate_choices"):
		_dialog.animate_choices()
	if _audio_ready():
		_audio.sfx("page")
		_audio.play_voyage_cue(ev.id)


## Keep the authored route immutable. During departure it may be a locally
## supplied route, while a resumed leg must look it up by its saved ID.
func _journey_scene(route: Dictionary = {}) -> Dictionary:
	var leg := state.active_journey
	if route.is_empty():
		route = db.get_record(String(leg.get("route", "")))
	var transport := db.get_record(String(leg.get("mode", "")))
	if route.is_empty():
		# Even if a route disappeared from the tables, the save knows its mode.
		var kinds: Array = transport.get("kinds", [])
		route = leg.merged({"kind": kinds[0] if not kinds.is_empty() else "land"})
	return route.merged({"kind": RoadAdvice.scenery(route, transport)}, true)


func _apply_story_scene(ev: Dictionary, city: Dictionary, sync_audio := true) -> void:
	var shot := preload("res://game/zayton/port.gd").shot(String(ev.id))
	var place := city
	if not state.active_journey.is_empty():
		place = _journey_scene()
		var plate := "scene-band-west-caravan"
		if place.kind == "sea":
			plate = "scene-voyage-sea"
		elif place.kind == "river":
			plate = "scene-hangzhou-lake" if city.get("band", "") == "china" else "scene-band-west-riverport"
		elif city.get("band", "") == "europe":
			plate = "scene-region-chr"
		elif city.get("band", "") == "india":
			plate = "scene-band-india-bazaar"
		elif city.get("band", "") == "maritime_asia":
			plate = "scene-band-maritime-spice"
		elif city.get("band", "") == "steppe":
			plate = "scene-band-steppe-yamroad"
		elif city.get("band", "") == "china":
			# The "bridge" sheet contains three stacked paintings.
			plate = "scene-band-china-yamen" # single bridge landscape
		elif city.get("band", "") == "central_asia":
			plate = "scene-band-central-yam"
		shot = MapArt.tex(plate)
	if shot == null:
		shot = MapArt.event_scene(ev, city)
	_port_shot.visible = shot != null
	_port_shot.texture = shot
	# A city view can stand in for a sheltered scene. Keep the painting but
	# suppress all outdoor movement, including dry wind and birds.
	_story_air.bind(null if SceneDensity.sheltered(ev) else shot,
		SceneDensity.weather(place, ev), str(city.get("band", "")))
	if sync_audio and _audio_ready():
		if state.active_journey.is_empty():
			_audio.set_place(city, ev)
		else:
			_audio.set_travel(place, ev)
	_dialog.location_key = String(city.get("name", "")) if state.active_journey.is_empty() else "ui.story.road"


func _present_result(key: String, ev: Dictionary, index: int, restoring := false) -> void:
	var city := db.get_record(state.city)
	# Live choices already mixed their result. Restored pages skip both the
	# choice and its audio callback, so they need to rebuild the ambience.
	_apply_story_scene(SceneDensity.result_scene(ev, key), city, restoring)
	_dialog_layer.visible = true
	var portrait := MapArt.voyage_result(str(ev.get("id", "")))
	if portrait == null and not String(ev.get("id", "")).begins_with("ev-zayton-"):
		portrait = MapArt.event_portrait(ev, String(city.get("culture", "latin")))
	_dialog.receipt = NotebookView.receipt(self, ev.id, index)
	_dialog.field_context = FieldDesk.context(state, ev.id, true)
	_dialog.show_result(key, ev, index, portrait)
	if _audio_ready():
		_audio.play_voyage_cue(String(ev.get("id", "")), index)


func _pending_context() -> String:
	if _pending_pages_in_sequence <= 0 or state == null or state.active_event.is_empty():
		return ""
	var remaining := maxi(state.pending_events.size() - 1, 0)
	if remaining == 0:
		return I18n.t("ui.story.scene") % _pending_pages_in_sequence
	return I18n.t("ui.chain.progress_fmt") % [_pending_pages_in_sequence, remaining]


## GDD §19: the player must always be able to tell source from invention.
func _origin_tag(rec: Dictionary) -> String:
	var note: String = _dialog._origin_note(rec)
	return "[color=#7a6a4a](%s)[/color]" % note if not note.is_empty() else ""


func _on_choice(ev: Dictionary, index: int) -> void:
	var choices: Array = ev.get("choices", [])
	if index >= 0 and index < choices.size():
		var choice: Dictionary = choices[index]
		var cast_method := String(choice.get("divination", ""))
		if not cast_method.is_empty() and not _method_allowed_in_journey(cast_method):
			_dialog_layer.visible = false
			_say("[color=#8a4a3a]· %s[/color]" % I18n.t("annex.journey_blocked"))
			_open_city()
			return
		for effect in choice.get("effects", []):
			if String(effect.get("op", "")) == "learn_divination":
				var method := String(effect.get("value", ""))
				if method not in state.learned_divinations:
					_start_lesson(ev, index, method)
					return
	_resolve_choice(ev, index)


func _start_lesson(ev: Dictionary, index: int, method: String) -> void:
	if not _method_allowed_in_journey(method):
		_dialog_layer.visible = false
		_say("[color=#8a4a3a]· %s[/color]" % I18n.t("annex.journey_blocked"))
		_open_city()
		return
	_lesson_event = ev
	_lesson_choice_index = index
	_lesson_method = method
	var lesson := db.get_record("lesson-%s" % method)
	if lesson.is_empty():
		push_error("Missing divination lesson configuration for %s" % method)
		_on_lesson_failed(method)
		return
	_lesson_annex = false
	_dialog_layer.visible = false
	_lesson_ui.start(method, divination_catalog.merge_lesson(method, lesson), rng.fork(
		"lesson:%s:%s" % [ev.get("id", "?"), method]))
	preload("res://game/minigames/atelier.gd").room(_lesson_layer, _lesson_ui._frame.scene)
	_lesson_layer.visible = true


func _method_allowed_in_journey(method: String) -> bool:
	if state == null:
		return false
	return divination_catalog.available_in_journey(method,
		String(state.character.get("era_id", "era-1292")))


func _on_lesson_passed(method: String) -> void:
	if _lesson_annex and method == _lesson_method:
		_lesson_layer.visible = false
		_lesson_annex = false
		_say("[color=#4a6a4a]· %s[/color]" % I18n.t("annex.practice_complete"))
		_clear_lesson_pending()
		_open_divination_annex()
		return
	if method != _lesson_method or _lesson_event.is_empty():
		return
	_lesson_layer.visible = false
	var ev := _lesson_event
	var index := _lesson_choice_index
	_clear_lesson_pending()
	_say("[color=#4a6a4a]· %s[/color]" % I18n.t("log.lesson_passed") % I18n.t(
		db.get_record(method).get("name", method)))
	_resolve_choice(ev, index, method)


func _on_lesson_failed(method: String) -> void:
	_lesson_layer.visible = false
	if _lesson_annex:
		_lesson_annex = false
		_clear_lesson_pending()
		_open_divination_annex()
		return
	if not _lesson_event.is_empty() and _lesson_choice_index >= 0:
		var choices: Array = _lesson_event.get("choices", [])
		if _lesson_choice_index < choices.size():
			var choice: Dictionary = choices[_lesson_choice_index]
			var fail_effects: Array = choice.get("lessonFailEffects", [])
			if not fail_effects.is_empty():
				var fail_result := executor.execute(state, fail_effects, {
					"rng": rng,
					"event_id": "%s:lesson-failed" % _lesson_event.get("id", "?"),
				})
				_log_effects(fail_result)
	_say("[color=#8a4a3a]· %s[/color]" % I18n.t("log.lesson_failed") % I18n.t(
		db.get_record(method).get("name", method)))
	_clear_lesson_pending()
	_open_city()


func _on_lesson_skipped(method: String) -> void:
	_lesson_layer.visible = false
	if _lesson_annex:
		_lesson_annex = false
		_clear_lesson_pending()
		_open_divination_annex()
		return
	_say(I18n.t("ui.skip_learn_fmt") % I18n.t(db.get_record(method).get("name", method)))
	_clear_lesson_pending()
	_open_city()


func _cancel_lesson() -> void:
	if not _lesson_layer.visible:
		return
	_on_lesson_skipped(_lesson_method)


func _clear_lesson_pending() -> void:
	_lesson_event = {}
	_lesson_choice_index = -1
	_lesson_method = ""


func _open_divination_annex() -> void:
	if _annex_view != null:
		_annex_view.refresh()
	FolioMotion.present(_annex_layer)


func _practice_annex_method(method: String) -> void:
	var lesson := db.get_record("lesson-%s" % method)
	if lesson.is_empty():
		return
	_annex_layer.visible = false
	_lesson_event = {}
	_lesson_choice_index = -1
	_lesson_method = method
	_lesson_annex = true
	_lesson_ui.start(method, divination_catalog.merge_lesson(method, lesson),
		rng.fork("annex-lesson:%s:%d" % [method, state.jdn]))
	preload("res://game/minigames/atelier.gd").room(_lesson_layer, _lesson_ui._frame.scene)
	_lesson_layer.visible = true


func _resolve_choice(ev: Dictionary, index: int, lesson_passed: String = "") -> void:
	var coins_before := state.coins
	var choose_ctx := _ctx()
	var result_text_key := ""
	if not lesson_passed.is_empty():
		choose_ctx["lesson_passed"] = lesson_passed
	if state.active_event == String(ev.get("id", "")):
		choose_ctx["event_committed"] = true
	var res := events.choose(ev, index, state, rng, choose_ctx)
	if not res.resolved:
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("ui.choice.stale"))
		if state.active_event == String(ev.get("id", "")):
			_show_event(ev)
		elif _city_view.visible:
			_sync_city_status()
		else:
			_open_city()
		return
	var choices: Array = ev.get("choices", [])
	if index >= 0 and index < choices.size():
		result_text_key = String((choices[index] as Dictionary).get("resultText", ""))
		if not result_text_key.is_empty():
			_say("  · %s" % I18n.t(result_text_key))
	if _audio_ready():
		_audio.on_effect_result(res, {}, db.get_record(state.city), coins_before,
			SceneDensity.result_scene(ev, result_text_key))
	_log_effects(res)
	if not res.reading.is_empty():
		_say("")
		var sym := DivinationResultView.symbol_texture(res.reading)
		if sym != null and _dialog != null:
			# Surface the cast symbol briefly in the journal header line.
			_say("[color=#6a5a48]%s[/color]" % I18n.t("ui.method_bracket") % DivinationResultView.method_name(
				String(res.reading.get("method", ""))))
		_say(DivinationResultView.as_richtext(res.reading))
	if not res.rejected.is_empty():
		_say("  [color=#8a4a3a]%s[/color]" % I18n.t("ui.choice.rejected") % res.rejected.size())
	if state.active_event == String(ev.get("id", "")):
		executor.execute(state, [
			{
				"op": "dequeue_event",
				"value": state.active_event,
				"reason": "resolved-queued-event",
			},
			{
				"op": "active_event",
				"value": "",
				"reason": "closed-queued-event",
			},
		], {"rng": rng, "event_id": "queued-event-resolved"})
	_refresh_hud()
	if state.pending_events.is_empty():
		_pending_pages_in_sequence = 0
	_reading_checkpoint = {} if result_text_key.is_empty() else {
		"event": ev.id, "choice": index, "result": result_text_key}
	# A committed choice may have changed the FIFO, active event, inventory or
	# journey checkpoint. Save at this boundary so quitting between pages never
	# rolls the player back to a choice that has already been applied.
	_autosave()
	# A choice may enqueue one or more authored consequences. Resolve the FIFO
	# before returning to city exploration so a branch can never silently end
	# between “what I chose” and “what happened because of it”.
	# But a choice with a result text owes the player that page FIRST — the
	# chain follows on dismissal, so no authored result ever goes unread.
	if not result_text_key.is_empty() and not state.pending_events.is_empty():
		var successor := str(state.pending_events.front())
		if not FieldDesk.joined_result(self, successor).is_empty() and not _consequence_completed(db.get_record(successor)):
			var checkpoint := _reading_checkpoint
			_reading_checkpoint = {}
			if _show_next_pending_event():
				return
			_reading_checkpoint = checkpoint
		_result_then_chain = true
		_present_result(result_text_key, ev, index)
		return
	if _show_next_pending_event():
		return
	if not state.pending_events.is_empty():
		_show_pending_pause()
		return
	if not state.active_journey.is_empty():
		if result_text_key.is_empty():
			_complete_journey()
			return
		# The result page must be dismissed before arrival; otherwise the player
		# sees the city transition before they can read what the choice caused.
		_present_result(result_text_key, ev, index)
		return
	if not result_text_key.is_empty():
		_present_result(result_text_key, ev, index)
		return
	if _city_view.visible:
		var city := db.get_record(state.city)
		if _audio_ready():
			_audio.set_place(city)
		_city_view.show_city(city, state, conditions, _ctx())
		_sync_city_status()
	else:
		_open_city()


func _show_next_pending_event() -> bool:
	if state != null and not state.active_event.is_empty():
		var resumed := db.get_record(state.active_event)
		if not resumed.is_empty() and _consequence_completed(resumed):
			_skip_completed_consequence(state.active_event, true)
		elif not resumed.is_empty():
			_city_view.visible = false
			_pending_pages_in_sequence = maxi(1, _pending_pages_in_sequence)
			_show_event(resumed)
			return true
		else:
			executor.execute(state, [
			{
				"op": "dequeue_event",
				"value": state.active_event,
				"reason": "discarded-missing-active-event",
			},
			{
				"op": "recovery",
				"id": "skipped_events",
				"value": state.active_event,
				"reason": "missing-active-event",
			},
			{
				"op": "active_event",
				"value": "",
				"reason": "cleared-missing-active-event",
			},
			], {"rng": rng, "event_id": "active-event-recovery"})
	while state != null and not state.pending_events.is_empty():
		var event_id := String(state.pending_events[0])
		var next := db.get_record(event_id)
		if not next.is_empty() and _consequence_completed(next):
			_skip_completed_consequence(event_id, false)
			continue
		if next.is_empty():
			push_error("Missing queued consequence event: %s" % event_id)
			executor.execute(state, [
				{
					"op": "dequeue_event",
					"value": event_id,
					"reason": "discarded-missing-queued-event",
				},
				{
					"op": "recovery",
					"id": "skipped_events",
					"value": event_id,
					"reason": "missing-queued-event",
				},
			], {"rng": rng, "event_id": "consequence-recovery"})
			continue
		executor.execute(state, [{
			"op": "active_event",
			"value": event_id,
			"reason": "opened-queued-event",
		}], {"rng": rng, "event_id": "consequence-queue"})
		_pending_pages_in_sequence += 1
		_autosave()
		_city_view.visible = false
		_show_event(next)
		return true
	_pending_pages_in_sequence = 0
	return false


func _consequence_completed(ev: Dictionary) -> bool:
	return bool(ev.get("once", false)) and EventMachine.played(state, ev.get("id", ""))


## Old saves and two branches can queue the same once-only consequence.
## EventMachine correctly refuses to reward it twice; advance past it here
## instead of opening an event whose every click is permanently rejected.
func _skip_completed_consequence(event_id: String, clear_active: bool) -> void:
	var fx: Array = []
	if not state.pending_events.is_empty() and String(state.pending_events[0]) == event_id:
		fx.append({"op": "dequeue_event", "value": event_id,
			"reason": "already-resolved-consequence"})
	if clear_active:
		fx.append({"op": "active_event", "value": "", "reason": "already-resolved-consequence"})
	executor.execute(state, fx, {"rng": rng, "event_id": "completed-consequence-recovery"})
	_autosave()


func _show_pending_pause() -> void:
	_hide_transit()
	_dialog_layer.visible = false
	_city_view.visible = false
	_clear_panel()
	_panel.add_child(Panels.heading(I18n.t("ui.pending_consequences")))
	_panel.add_child(Panels.label(
		I18n.t("ui.chain.paused"),
		UiScale.ui(), Palette.ink_soft()))
	_panel.add_child(Panels.primary_button(I18n.t("ui.continue_pending"), _continue_pending))


func _continue_pending() -> void:
	if _show_next_pending_event():
		return
	if not state.active_journey.is_empty():
		_complete_journey()
	else:
		_open_city()


## The road list. The origin is explicit because the same panel is used from
## the city, map, arrival and resume paths, each with a different safe return.
## Routes are deliberately rendered before optional city actions: the player
## asking "where can I go?" must see a destination without scrolling.
func _road_budget(routes: Array) -> String:
	return preload("res://game/ui/road_advice.gd").summary(state, travel, routes, TREATMENT_COST)


static func _next_open_month(route: Dictionary, month: int) -> int:
	return Travel.next_open_month(route, month)


const PassagePlan = preload("res://core/city/passage_plan.gd")
const RoadAdvice = preload("res://game/ui/road_advice.gd")


func _add_work_button(route: Dictionary, days: int, label: String, parent: VBoxContainer = null) -> void:
	var waiting := label == "ui.road_advice.wait"
	var plan := PassagePlan.quote(state, db, days, waiting, label == "ui.road_advice.team")
	if plan.is_empty():
		return
	var text := I18n.t(label) % plan.days if waiting else I18n.t(label) % [
		I18n.t("ui.stay.job." + plan.work.job), plan.days, Panels.money(plan.work.income)]
	if not route.is_empty() and parent == null:
		text = _city_name(travel.other_end(route, state.city)) + I18n.gap() + text
	text += "\n" + I18n.t("ui.road_advice.by") % [RoadAdvice.date(state.jdn + plan.days), Panels.money(plan.balance)]
	if plan.days < days:
		text = I18n.t("ui.road_advice.stop") + "\n" + text
	var button := Panels.styled_button(text, Callable())
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.set_meta("day_work" if parent == null else "stay_option", route.get("id", "care"))
	button.set_meta("offer", label)
	var owner_state := state
	button.pressed.connect(func():
		if button.disabled or button.is_queued_for_deletion() or not _panel.is_ancestor_of(button) or owner_state != state:
			return
		if parent != null and not parent.visible:
			return
		button.disabled = true
		var current := _care_work_days() if route.is_empty() else travel.preparation_days(route, state)
		if (parent != null or days == current) and PassagePlan.commit(state, db, executor, plan):
			clock = WorldClock.new(state.jdn)
			_refresh_hud()
			if _audio_ready():
				_audio.set_jdn(state.jdn)
			_autosave()
			_say(text)
		else:
			_say(I18n.t("ui.road_advice.stale"))
		_show_roads(RoadPanelOrigin.CITY))
	(_panel if parent == null else parent).add_child(button)


func _stay_options(route: Dictionary, days: int) -> void:
	var fare := travel.usable_fare(route, state)
	if fare < 0:
		return
	var options := VBoxContainer.new()
	_action(_panel, I18n.t("ui.road_advice.other"), func(): options.visible = not options.visible)
	_panel.add_child(options)
	options.hide()
	var earn := travel.earning_days(route,state,fare)
	if earn > 0 and earn < days:
		_add_work_button(route, earn, "ui.road_advice.work_fare", options)
	var month := Travel.next_open_month(route, clock.month())
	if month > 0:
		var year := clock.year() + int(month < clock.month())
		var until := GameDate.from_gregorian(year, month, 1).jdn - state.jdn
		if until > 1:
			_add_work_button(route, until, "ui.road_advice.wait", options)
	var team_days := travel.earning_days(route,state,fare,true)
	if team_days > 0:
		_add_work_button(route, team_days, "ui.road_advice.team", options)
	_add_work_button(route, 1, "ui.road_advice.manual", options)
	_add_work_button(route, 1, "ui.road_advice.wait", options)


## In a settlement without a market the traveller can still lighten a
## load. A second, explicit action confirms the irreversible loss.
func _offer_unload(good_id: String) -> void:
	var name_key := "good.%s.name" % good_id
	var item := I18n.t(name_key)
	var prompt := VBoxContainer.new()
	_action(_panel, I18n.t("ui.track.leave_lot") % item, func(): prompt.visible = not prompt.visible)
	_panel.add_child(prompt)
	prompt.hide()
	_note(prompt, I18n.t("ui.track.confirm_lot") % item)
	_action(prompt, I18n.t("ui.track.confirm_drop"), func():
		if not prompt.is_visible_in_tree() or prompt.is_queued_for_deletion() or _step().get("entry") != "market":
			return
		prompt.hide()
		executor.execute(state, [{"op":"goods","id":good_id,"value":-1,"reason":"unload-without-market"}])
		_refresh_hud()
		_autosave()
		_show_roads(RoadPanelOrigin.CITY))


func _care_work_days() -> int:
	if state.life.stage == MortalityCore.STABLE:
		return 0
	return CityLifeCore.days_to_earn(state, TREATMENT_COST - state.coins)


func _show_roads(origin: RoadPanelOrigin = RoadPanelOrigin.MAP) -> void:
	if CityLifeCore.retired(state):
		_open_city_life()
		return
	_city_view.visible = false
	_clear_panel()
	_panel.set_meta("roads_origin", origin)
	var here := db.get_record(state.city)
	if origin == RoadPanelOrigin.CITY:
		_panel.add_child(Panels.translated_button("ui.back_to_city", _open_city))
	else:
		_panel.add_child(Panels.translated_button("ui.back_to_map",
			func() -> void: _clear_panel()))

	_panel.add_child(Panels.heading(I18n.t("ui.routes_from") % _city_name(state.city)))
	var guide_step: Dictionary = JourneyGuideCore.next_step(state, here, db,
		conditions, travel, _ctx(), clock.month())
	var guide_label := Panels.label(_journey_guide_text(here, false, guide_step), UiScale.ui(), Palette.ink_soft())
	guide_label.set_meta("journey_guide", true)
	guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Optional activities belong below the tickets. Keep any obstacle to
	# this departure, such as cargo, health or a shortage of funds, above.
	var local_tip: bool = guide_step.kind in ["ask", "choose", "free", "explore"] and guide_step.get("entry") != "market"
	if not local_tip:
		_panel.add_child(guide_label)
	if guide_step.get("source", "").begins_with("ev-voyage-coast8-") and Soundings.available(state, "copy"):
		var copy := _action(_panel, I18n.t("ui.soundings.copy"), func():
			if Soundings.act(state, executor, "copy"):
				_autosave()
				_show_roads(origin))
		copy.set_meta("sounding", "copy")
	elif state.city == "sofala" and Soundings.seen(state, "copy") and not Soundings.seen(state, "checked"):
		_note(_panel, NotebookView.notice(self, "soundings", "copy"))
	if guide_step.kind == "blocked":
		_action(_panel, I18n.t("ui.bag"), _follow_guide)
	if guide_step.get("entry") == "market":
		if here.has("market"):
			_action(_panel, I18n.t("ui.track.unload"), _open_market)
		else:
			for good_id in state.goods:
				_offer_unload(good_id)

	var any := false
	var known_routes: Array = []
	for route in travel.routes_from(state.city):
		if travel.is_route_known(route, state):
			known_routes.append(route)
	var budget := _road_budget(known_routes)
	if not budget.is_empty():
		var notice := Panels.label(budget, UiScale.ui(), Palette.ink_soft())
		notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel.add_child(notice)
	var life_stage := String(state.life.get("stage", MortalityCore.STABLE))
	if life_stage != MortalityCore.STABLE and not state.life.deceased:
		var care := Panels.primary_button(I18n.t("ui.life.seek_care") % [
				int(TREATMENT_COST / Market.FEN), TREATMENT_DAYS], _seek_care)
		care.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		care.disabled = state.coins < TREATMENT_COST
		_panel.add_child(care)
		if care.disabled:
			_add_work_button({}, _care_work_days(), "ui.road_advice.work_care")
	# Put unfamiliar destinations first so the route list suggests a clear way on.
	known_routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_dest := travel.other_end(a, state.city)
		var b_dest := travel.other_end(b, state.city)
		var suggested := String(guide_step.get("destination", ""))
		if not suggested.is_empty() and (a_dest == suggested) != (b_dest == suggested):
			return a_dest == suggested
		var a_unvisited := a_dest not in state.visited and a_dest != state.start_city
		var b_unvisited := b_dest not in state.visited and b_dest != state.start_city
		if a_unvisited != b_unvisited:
			return a_unvisited
		return _city_name(a_dest).naturalcasecmp_to(_city_name(b_dest)) < 0
	)
	var freight := Market.Freight.active(state)
	for r in known_routes:
		var dest := travel.other_end(r, state.city)
		if any:
			_panel.add_child(Panels.rule())
		var modes: Array = r.get("modes", []).duplicate()
		if r.id == guide_step.get("route") and guide_step.get("mode") in modes:
			modes.erase(guide_step.mode)
			modes.push_front(guide_step.mode)
		for mode in modes:
			var av := travel.availability(r, state, clock.month(), String(mode))
			var days: int = av.days
			var cost := Panels.money(av.cost)
			var btn := Panels.styled_button(I18n.t("ui.route_button_fmt") % [
				_city_name(dest), RoadAdvice.transport_name(r, mode), days, cost], Callable())
			if Travel.prepaid(r, mode, state):
				btn.text += " · " + I18n.t("ferry.prepaid")
			if av.ok:
				btn.text += "\n" + I18n.t("ui.road_advice.estimate") % [RoadAdvice.date(state.jdn + days), RoadAdvice.danger(av.risk)]
				if freight.get("target") == dest:
					btn.text += "\n" + preload("res://game/ui/freight_board.gd").passage(db, state, freight, av)
			if _map != null:
				btn.focus_entered.connect(_map.preview.bind(dest, String(mode)))
				btn.mouse_entered.connect(_map.preview.bind(dest, String(mode)))
				btn.icon = preload("res://game/map/illuminated_atlas.gd").vehicle(String(mode), here.coord[0])
				btn.add_theme_constant_override("icon_max_width", 30)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			btn.set_meta("route_id", r.id)
			btn.set_meta("mode", mode)
			btn.disabled = not av["ok"]
			if not av["ok"]:
				var rr: Array[String] = []
				var next_month := _next_open_month(r, clock.month())
				for reason in av["reasons"]:
					rr.append(preload("res://game/ui/road_advice.gd").explain(
						String(reason), state, next_month))
				var why := I18n.list(PackedStringArray(rr))
				btn.text += I18n.gap() + I18n.t("ui.why_fmt") % why
				btn.tooltip_text = why
			else:
				btn.tooltip_text = I18n.t("ui.route.tooltip") % [_city_name(dest), days, cost]
				btn.pressed.connect(_on_depart.bind(r, String(mode)))
			if dest not in state.visited and dest != state.start_city:
				Panels.tag_button(btn, I18n.t("ui.route.new_badge"))
			_panel.add_child(btn)
			any = true
		Companions.preparation(self, _panel, r, origin)
		var days_needed := travel.preparation_days(r, state)
		if days_needed > 0 and _care_work_days() == 0:
			var closed := Travel.next_open_month(r, clock.month()) > 0
			_add_work_button(r, days_needed, "ui.road_advice.work_wait" if closed else "ui.road_advice.work_fare")
		if _care_work_days() == 0:
			_stay_options(r, days_needed)
	if not any:
		_panel.add_child(Panels.translated_label("ui.no_routes", UiScale.ui(), Palette.ink_faint()))
		_panel.add_child(Panels.translated_label("ui.no_routes_hint", UiScale.ui(), Palette.ink_soft()))

	# Secondary city actions remain available below the primary route area.
	# They are intentionally not duplicated above the route list.
	_panel.add_child(Panels.rule())
	_panel.add_child(Panels.heading(I18n.t("ui.city.explore_more")))
	if local_tip:
		_panel.add_child(guide_label)
		_action(_panel, I18n.t("ui.track.action") if guide_step.kind in ["ask","explore"] else I18n.t("ui.bag"), _follow_guide)
	_panel.add_child(Panels.index_row(Panels.translated_button("ui.stay.entry", _open_city_life)))
	if life_stage in [MortalityCore.GRAVE, MortalityCore.DYING] \
				and not bool(state.life.get("legacy_prepared", false)):
		_panel.add_child(Panels.translated_button("ui.life.prepare_legacy",
			_prepare_legacy))

	var here_sites: Array = []
	var commission := Trades.offer(state)
	var letter := Letters.offer(state)
	if not letter.is_empty():
		here_sites.append(letter.id)
	if guide_step.has("site"):
		here_sites.append(guide_step.site)
	if not commission.is_empty():
		here_sites.append(commission.id)
	for site_id in here.get("sites", []):
		if site_id not in here_sites:
			here_sites.append(site_id)
	if here.has("mentorEvent") and here["mentorEvent"] not in here_sites:
		here_sites.append(here["mentorEvent"])
	for sid in here_sites:
		var sev: Dictionary
		if sid == letter.get("id"):
			sev = letter
		elif sid == commission.get("id"):
			sev = commission
		else:
			sev = db.get_record(str(sid))
		if sev.is_empty() or (sev.get("once", false) and EventMachine.played(state, sev["id"])):
			continue
		if not conditions.evaluate(sev.get("when", {}), state, _ctx()):
			continue
		var sbtn := Panels.styled_button(
			"◆ %s" % I18n.t(sev.get("title", "")), _on_site_chosen.bind(str(sid)))
		sbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_panel.add_child(sbtn)

	if here.has("market"):
		var mbtn := Panels.translated_button("ui.open_market", _open_market)
		mbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_panel.add_child(mbtn)

	# Route choices are the purpose of this surface.  The deferred reset also
	# covers reopening it after a longer city/action list has changed the
	# scrollbar's maximum on the next layout pass.
	call_deferred("_reset_panel_scroll_after_layout")


func _on_depart(route: Dictionary, mode: String) -> void:
	_travel_confirm.inset.plot(_map, state.city, travel.other_end(route, state.city), mode)
	_travel_confirm.open(route, mode, state.city, state, TREATMENT_COST)
	FolioMotion.present(_travel_confirm_layer)


func _perform_depart(route: Dictionary, mode: String) -> void:
	_travel_confirm_layer.visible = false
	# Capture origin before depart moves WorldState (goto + reveal_map).
	var origin_id := String(state.city)
	var suggested := ""
	if state.pursuit.get("kind") in ["voyage", "lead", "city", "wish"]:
		suggested = _step().get("destination", "")
	var trip := travel.depart(route, mode, state, rng)
	if not bool(trip.get("ok", false)):
		var reasons: Array[String] = []
		for reason in trip.get("reasons", []):
			reasons.append(Panels.explain_reason(String(reason)))
		_say("[color=#8a4a3a]%s[/color]" % I18n.t("ui.route.cannot") % I18n.list(
			PackedStringArray(reasons)))
		# A road the player is standing in may still be a town interior —
		# returning to a bare map would strand them outside their own city.
		var origin_rec := db.get_record(origin_id)
		_show_roads(RoadPanelOrigin.CITY if not origin_rec.is_empty()
			else RoadPanelOrigin.MAP)
		return
	if not suggested.is_empty() and trip.destination != suggested and not state.flags.get("field.journey.detour", false):
		executor.execute(state, [{"op":"field_note", "id":"journey.detour", "reason":"departed-off-course"}])
	var life_fx := MortalityCore.exposure_effects(state, int(trip.get("days", 0)),
		int(trip.get("risk", 0)), trip.get("hazards", []),
		rng.fork("mortality:%s" % route.get("id", "?")), String(route.get("id", "road")))
	if not life_fx.is_empty():
		var life_result := executor.execute(state, life_fx, {
			"rng": rng, "event_id": "mortality:%s" % route.get("id", "?")})
		_log_effects(life_result)
		_refresh_hud()
		if bool(state.life.get("deceased", false)):
			executor.execute(state, [{"op": "end_journey", "value": true,
				"reason": "journey-ended-by-death"}], {"rng": rng, "event_id": "death"})
			_open_death()
			return
	var scene_route := _journey_scene(route)
	if _audio_ready():
		_audio.on_depart(route)
		_audio.set_travel(scene_route)
	# If the road holds an encounter, keep the transit plate on screen for the
	# whole passage: the beat it used to show was swallowed by the event dialog
	# opening instantly on top, which read as "the return trip had no animation".
	# With no encounter the plate runs its countdown, then arrival completes.
	var has_pending := not state.pending_events.is_empty()
	var transit_seconds := clampf(float(int(trip["days"])) * 0.09, 1.8, 3.6)
	_show_transit(scene_route, mode, String(trip["destination"]), int(trip["days"]),
		has_pending, _complete_journey if not has_pending else Callable())

	# N2 M2 — stroke the road as a fire-and-forget visual. Must not await:
	# ANIMATION_PLAN §4 — animation must not gate game logic (or smoke tests).
	# The stroke length is the countdown's own, so the ink keeps pace with the
	# day counter instead of finishing in the first half-second.
	_map.animate_route(origin_id, String(trip["destination"]), int(trip["days"]),
		String(scene_route.kind), bool(route.get("trunk", false)),
		transit_seconds)

	# Wages fall due on the road (GDD §11). Unpaid means goodwill, not debt.
	var wage_fx := _roster.pay_effects(state, int(trip["days"]))
	if not wage_fx.is_empty():
		var wr := executor.execute(state, wage_fx, {"rng": rng, "event_id": "wages"})
		_log_effects(wr)

	# Spoilage and theft resolve per leg — GDD §9.2's brake is fares AND losses.
	var losses := _market.travel_losses(state, route, int(trip["days"]), rng.fork("cargo"))
	if not losses.is_empty():
		var contract := Market.Freight.active(state)
		var lr := executor.execute(state, losses, {"rng": rng, "event_id": "cargo-loss"})
		_log_effects(lr)
		if not contract.is_empty() and Market.Freight.active(state).is_empty():
			_say(I18n.t("ui.freight.lost") % I18n.t(db.get_record(contract.id).name))
	clock = WorldClock.new(state.jdn)
	if _audio_ready(): _audio.set_jdn(state.jdn)
	_say("[color=#4a6a4a]%s[/color]" % I18n.t("ui.route.departed") % [
		_city_name(trip["destination"]), trip["days"], Panels.money(int(trip["cost"]))])

	# Route-specific encounters were deterministically queued by Travel before
	# the location changed. Checkpoint here so quitting inside a road event
	# resumes that event and still completes the arrival afterwards.
	_pending_pages_in_sequence = 0
	_reading_checkpoint = {}
	_result_then_chain = false
	_refresh_hud()
	_autosave()
	if not state.pending_events.is_empty():
		if _show_next_pending_event():
			return
		_complete_journey()
		return
	# No encounter queued: the departure countdown plays out (or is skipped),
	# then arrival completes through the callback handed to _show_transit.
	# WorldState already moved during depart; only the presentation waits.


func _seek_care() -> void:
	if state == null or state.coins < TREATMENT_COST or state.life.stage == MortalityCore.STABLE \
			or not CityLifeCore.blocked_reason(state).is_empty() \
			or bool(state.life.get("deceased", false)):
		return
	var condition_id := ""
	var conditions_list: Array = state.life.get("conditions", [])
	if not conditions_list.is_empty():
		condition_id = String(conditions_list[0].get("id", ""))
	var effects: Array = [
		{"op": "coins", "value": -TREATMENT_COST, "reason": "local-treatment"},
		{"op": "days", "value": TREATMENT_DAYS, "reason": "local-treatment"},
	]
	effects.append_array(MortalityCore.treatment_effects(state, 24, condition_id, "local-treatment"))
	var result := executor.execute(state, effects, {"rng": rng, "event_id": "local-treatment"})
	clock = WorldClock.new(state.jdn)
	_log_effects(result)
	_say(I18n.t("ui.life.care_result") % [int(state.life.get("vitality", 100)),
		I18n.t("life.stage.%s" % String(state.life.get("stage", MortalityCore.STABLE)))])
	_refresh_hud()
	_autosave()
	_show_roads(RoadPanelOrigin.CITY)


func _prepare_legacy() -> void:
	var result := executor.execute(state, [{"op": "prepare_legacy", "value": true,
		"reason": "entrusted-book-and-map"}], {"rng": rng, "event_id": "prepare-legacy"})
	_log_effects(result)
	_say(I18n.t("ui.life.legacy_prepared"))
	_refresh_hud()
	_show_roads(RoadPanelOrigin.CITY)


func _complete_journey() -> void:
	if state == null or state.active_journey.is_empty():
		# Arrival callbacks can race with a skipped transit tween or a repeated
		# continue click. Once the journey is closed, arriving again would replay
		# entry art and duplicate the next entry event.
		return
	var report := RoadAdvice.arrival(state, _city_name(state.city))
	if not report.is_empty():
		_say(report)
	if not state.active_journey.is_empty():
		executor.execute(state, [{
			"op": "end_journey",
			"value": true,
			"reason": "journey-events-complete",
		}], {"rng": rng, "event_id": "journey-complete"})
	clock = WorldClock.new(state.jdn)
	Companions.arrive(self)
	_arrive()


## Map cards are information about any known place, never a teleport action.
## Re-check the live state here: the card may have survived a load, or a
## pending story/journey may have appeared since its buttons were rendered.
func _enter_city_from_card(city_id: String) -> void:
	if state == null or city_id != state.city or bool(state.life.get("deceased", false)):
		return
	if _city_detail_layer == null or not _city_detail_layer.visible or _top_modal() != _city_detail_layer:
		return
	if not state.active_journey.is_empty():
		_city_detail_card.show_city(db.get_record(state.city), state)
		return
	_city_detail_layer.visible = false
	# Resuming a committed event uses the same FIFO/recovery path as loading
	# and the existing Continue control. Opening the city must not skip it.
	if _show_next_pending_event():
		return
	if not state.pending_events.is_empty():
		_show_pending_pause()
		return
	_open_city()


func _on_city_clicked(c: Dictionary) -> void:
	if state == null:
		return
	var known: int = state.revealed.get(c.get("id", ""), 0)
	if c.get("id") == state.city or known > 0:
		Panels.Art.set_place(_city_detail_layer, c)
		_city_detail_card.show_city(c, state)
		FolioMotion.present(_city_detail_layer)
	else:
		_say("[color=#6a6a6a]%s[/color]" % I18n.t("ui.route.unknown"))


func _city_name(cid: String) -> String:
	var c := db.get_record(cid)
	return I18n.t(c.get("name", cid)) if not c.is_empty() else cid


func _build_audio_controls() -> void:
	# A1: mute must be reachable before any sustained drone settles in.
	var btn := Button.new()
	Panels.style_button(btn)
	btn.name = "MuteBtn"
	btn.text = I18n.t("ui.mute")
	btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn.offset_left = -96
	btn.offset_right = -12
	btn.offset_top = 10
	btn.pressed.connect(_on_mute_pressed)
	add_child(btn)
	if _audio_ready():
		_audio.mute_changed.connect(_on_mute_changed)
		_on_mute_changed(_audio.muted)


func _on_mute_pressed() -> void:
	if _audio_ready(): _audio.toggle_mute()


func _on_mute_changed(is_muted: bool) -> void:
	var btn := get_node_or_null("MuteBtn") as Button
	if btn:
		btn.text = I18n.t("ui.unmute") if is_muted else I18n.t("ui.mute")


func _build_city_life() -> void:
	_city_life_layer = Control.new()
	_city_life_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_city_life_layer.hide()
	add_child(_city_life_layer)
	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	_city_life_layer.add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_city_life_layer.add_child(center)
	_city_life_view = preload("res://game/screens/city_life_view.gd").new()
	center.add_child(_city_life_view)
	_city_life_view.closed.connect(func(): FolioMotion.dismiss(_city_life_layer, _close_city_life))
	_city_life_view.action_requested.connect(_on_city_life_action)
	_city_life_view.new_journey_requested.connect(func(): get_tree().reload_current_scene())
	Panels.make_dismissable(_city_life_layer, _city_life_view, _close_city_life)


func _open_city_life() -> void:
	if state == null or bool(state.life.get("deceased", false)): return
	var c := db.get_record(state.city)
	if c.is_empty(): return
	_city_life_view.open(c, state)
	FolioMotion.present(_city_life_layer)


func _close_city_life() -> void:
	if state != null and CityLifeCore.retired(state): return
	_city_life_layer.hide()
	_open_city()


func _on_city_life_action(op: String, value: Variant) -> void:
	if op not in ["city_work", "city_borrow", "city_repay", "retire_journey"]: return
	var result := executor.execute(state, [{"op": op, "value": value, "reason": "city-livelihood"}], _ctx())
	if result.applied.is_empty():
		_city_life_view.show_result(I18n.t("ui.stay.rejected"))
		return
	clock = WorldClock.new(state.jdn)
	var message := ""
	match op:
		"city_work":
			var record: Dictionary = CityLifeCore.work_history(state).back()
			message = I18n.t("ui.stay.work_result") % [I18n.t("ui.stay.job." + record.job), record.months, Panels.money(record.income)]
		"city_borrow": message = I18n.t("ui.stay.borrowed")
		"city_repay": message = I18n.t("ui.stay.repaid")
	_refresh_hud()
	_sync_city_status()
	if _audio_ready(): _audio.set_jdn(state.jdn)
	if not message.is_empty(): _say(message)
	_city_life_view.show_result(message)
	_autosave()
