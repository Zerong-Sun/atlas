extends Control

## Standalone play. No journey reference, save hooks or character creation.
const Games = preload("res://core/minigames/city_games.gd")
const Table = preload("res://game/minigames/city_table.gd")
const Lesson = preload("res://game/ui/divination_lesson.gd")
const Leaf = preload("res://game/minigames/atelier.gd")
const Art = preload("res://game/ui/lesson_art.gd")
const STOPS := ["venice","zayton","ormus","kinsay","cascar","tauris","echo","maldive","samarcanda","cotan"]
const MARKS := {
	"kinsay":preload("res://assets/minigames/atelier/chest.svg"),
	"cascar":preload("res://assets/art/marker-camel.webp"),
	"tauris":preload("res://assets/art/item-silk.webp"),
	"echo":preload("res://assets/minigames/atelier/drum.svg"),
	"maldive":preload("res://assets/art/marker-ship.webp"),
	"samarcanda":preload("res://assets/minigames/atelier/faience.svg"),
	"cotan":preload("res://assets/minigames/atelier/jade.svg")
}
var db: ContentDb
var catalogue: DivinationCatalog
var table := Table.new()
var menu := CenterContainer.new()
var study := CenterContainer.new()
var lesson := Lesson.new()
var grid := GridContainer.new()
var tabs := HBoxContainer.new()
var featured: Button
var last: Button
var intro := false
var visit := "parlor-%d"%Time.get_ticks_usec()

func _ready() -> void:
	set_meta("folio_region","east_asia")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Palette.scrim_color()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for pane in [menu,study]:
		add_child(pane)
		pane.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	Panels.apply_card(card,"atlas")
	menu.add_child(card)
	Panels.fit_panel(card,Vector2(1016,628))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",14)
	card.add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	top.add_child(Leaf.Art.emblem(58))
	var title := Panels.label(I18n.t("parlor.title"),26,Palette.accent())
	title.add_theme_font_override("font",Panels.title_font())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(Leaf.dress(Panels.translated_button("parlor.exit",close)))
	body.add_child(Panels.translated_label("parlor.free",17,Palette.ink()))
	body.add_child(tabs)
	for i in 3:
		var tab := Panels.translated_button("parlor.tab%d"%i,_page.bind(i))
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(tab)
	featured = Leaf.dress(Panels.primary_button(I18n.t("parlor.tour"),_tour))
	featured.name = "ThreePorts"
	featured.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	featured.focus_entered.connect(func(): last = featured)
	body.add_child(featured)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(scroll)
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",10)
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(grid)
	study.hide()
	study.add_child(lesson)
	for done in [lesson.passed,lesson.skipped,lesson.failed]:
		done.connect(_return.unbind(1))
	table.exhibition = true
	add_child(table)
	table.visibility_changed.connect(func():
		if not table.visible: _return())
	var music := get_node_or_null("/root/AudioDirector")
	if music and music.intro_active():
		intro = true
		music.stop_intro(.22)
	_page(0)

func _page(page: int) -> void:
	for i in 3: Panels.select_button(tabs.get_child(i),i == page)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	featured.visible = page == 0
	if page == 0:
		for i in STOPS.size():
			var id: String = STOPS[i]
			var city := "zayton" if id=="echo" else id
			var game := I18n.t("jobs.echo" if id=="echo" else Games.entry(city))
			var image: Texture2D = MARKS.get(id,Table.Table.SHIPS.get(id))
			_entry(id,game+"\n"+I18n.t("city."+city+".name"),image,_city.bind(city,id=="echo"))
	else:
		for method in catalogue.methods().slice((page-1)*12,page*12):
			var config: Dictionary = db.get_record("lesson-"+method).challenge
			_entry(method,I18n.t(config.title),Art.prop(Art.index_symbol(config)),_study.bind(method))
	grid.get_child(0).grab_focus()

func _entry(id: String, copy: String, icon: Texture2D, cb: Callable) -> void:
	var button := Panels.styled_button(copy,cb)
	button.name = id
	button.icon = icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width",46)
	button.add_theme_font_size_override("font_size",17)
	button.custom_minimum_size.y = 74
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.focus_entered.connect(func(): last = button)
	grid.add_child(Leaf.dress(button))

func _tour() -> void:
	menu.hide()
	table.start_tour()

func _city(city: String, song: bool) -> void:
	var scratch := WorldState.new()
	scratch.city = city
	scratch.seed = visit
	menu.hide()
	table.open(scratch,EffectExecutor.new())
	if song: table._job_menu()

func _study(method: String) -> void:
	menu.hide()
	study.show()
	var record := catalogue.merge_lesson(method,db.get_record("lesson-"+method)).duplicate(true)
	record.challenge.free_play = true
	lesson.start(method,record,Rng.new("study-%d"%Time.get_ticks_usec()))

func _return() -> void:
	if table.tour != null: return
	study.hide()
	menu.show()
	if is_instance_valid(last): last.grab_focus()

func close() -> void:
	if table.visible:
		table.close()
	elif study.visible:
		_return()
	else:
		if intro: get_node("/root/AudioDirector").play_intro()
		hide()
		queue_free()
