extends Control
## City overlay. The underlying city and event machine retain ownership of the
## campaign, saves and modal screens. No second campaign or local save file.
signal city_requested
signal event_requested(event_id: String)
signal market_requested
signal changed
const Stories = preload("res://core/city/kinsay_stories.gd")
const Chimes = preload("res://game/kinsay/chimes.gd")
const INK := Color("142729ed")
const GOLD := Color("ffd688")
const PAPER := Color("fff3d9")
var state: WorldState
var db: ContentDb
var conditions: ConditionEvaluator
var executor: EffectExecutor
var context: Dictionary
var blocked: Callable
const STOPS := ["potter", "ming", "rope", "fang", "letter", "qiao", "mat", "tea", "reader", "lan", "bell"]
var talking := ""
var backdrop: TextureRect
const Atmosphere = preload("res://game/fx/atmosphere.gd")
var air: Atmosphere
var chimes: Chimes
var river := AudioStreamPlayer.new()
var hud: MarginContainer
var notes: VBoxContainer
var stops: GridContainer
var dialogue: PanelContainer
var panel: VBoxContainer
var buttons: Array[Button] = []
var notice: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop = TextureRect.new()
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(backdrop)
	air = Atmosphere.new()
	backdrop.add_child(air)
	chimes = Chimes.new()
	chimes.bus = "Music"
	add_child(chimes)
	var stream := preload("res://assets/audio/ambient/river.ogg").duplicate() as AudioStreamOggVorbis
	stream.loop = true
	river.stream = stream
	river.bus = "Ambient"
	river.volume_db = -25
	add_child(river)
	_make_hud()
	_make_dialogue()
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _sync_visibility() -> void:
	var enabled := is_visible_in_tree()
	if enabled:
		if not river.playing:
			river.play()
	else:
		river.stop()
		chimes.stop()
		_close_panels()

func bind(world: WorldState, data: ContentDb, cond: ConditionEvaluator,
		exec: EffectExecutor, ctx: Dictionary) -> void:
	state = world
	db = data
	conditions = cond
	executor = exec
	context = ctx
	show()
	_refresh()

func _t(key: String) -> String:
	return I18n.t("walk."+key)

func _style(bg: Color, line: Color, margin := 14) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(5)
	box.set_border_width_all(1)
	box.border_color = line
	box.set_content_margin_all(margin)
	box.content_margin_top = margin*.61
	box.content_margin_bottom = margin*.61
	return box

func _label(copy: String, pt: int, color := PAPER) -> Label:
	var label := Panels.label(copy,pt,color)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

func _button(copy: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = copy
	button.custom_minimum_size.y = 40
	button.add_theme_font_size_override("font_size",16)
	for kind: String in ["normal","hover","pressed","focus"]:
		button.add_theme_color_override("font_"+("" if kind=="normal" else kind+"_")+"color",PAPER)
		button.add_theme_stylebox_override(kind,_style(INK if kind=="normal" else Color("295353"),
			Color("a68352") if kind=="normal" else GOLD,13))
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button

func _make_hud() -> void:
	hud = MarginContainer.new()
	hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		hud.add_theme_constant_override("margin_"+side, 36)
	add_child(hud)
	var row := HBoxContainer.new()
	hud.add_child(row)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",_style(INK,GOLD,24))
	card.size_flags_vertical = SIZE_SHRINK_CENTER
	card.custom_minimum_size.x = 404
	row.add_child(card)
	notes = VBoxContainer.new()
	notes.add_theme_constant_override("separation",10)
	card.add_child(notes)
	row.add_spacer(false)
	stops = GridContainer.new()
	stops.columns = 2
	stops.size_flags_vertical = SIZE_SHRINK_CENTER
	stops.add_theme_constant_override("h_separation",8)
	stops.add_theme_constant_override("v_separation",10)
	row.add_child(stops)
	notice = _label(_t("fail"),17,GOLD)
	notice.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	notice.grow_horizontal = GROW_DIRECTION_BOTH
	notice.add_theme_stylebox_override("normal",_style(INK,GOLD))
	notice.hide()
	add_child(notice)

func _make_dialogue() -> void:
	dialogue = PanelContainer.new()
	dialogue.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	dialogue.anchor_left = .12
	dialogue.anchor_right = .88
	dialogue.offset_bottom = -32
	dialogue.grow_vertical = GROW_DIRECTION_BEGIN
	dialogue.add_theme_stylebox_override("panel",_style(INK,GOLD,24))
	add_child(dialogue)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation",13)
	dialogue.add_child(panel)
	dialogue.hide()

func _refresh() -> void:
	for parent: Container in [notes, stops]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()
	var evening := state.flags.has("kinsay.lit")
	backdrop.texture = preload("res://assets/art/scene-hangzhou-lake.webp") if evening else preload("res://assets/art/city-kinsay-entry.webp")
	air.bind(backdrop.texture, "", "china")
	backdrop.modulate = Color("abb0de") if evening else Color.WHITE
	notes.add_child(_label(_t("notes"),25,GOLD))
	notes.add_child(_label(_t("dusk" if evening else "day"),16))
	var leads: Array[String] = []
	for story: String in Stories.ROUTES:
		var step := Stories.stage(state,story)
		var lead := Stories.lead(state,story)
		var row := _button(_t(story+".title")+"     %d / 3"%step, _interact.bind(lead))
		row.disabled = lead.is_empty()
		notes.add_child(row)
		if not lead.is_empty():
			leads.append(lead)
		var hint := _label(_t(story+".%d"%step),16)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notes.add_child(hint)
	if Stories.stage(state,"song") == 3:
		notes.add_child(_button(_t("morning" if evening else "night"),_switch_light))
	notes.add_child(_label(_t("legend"),15,GOLD))
	for id: String in STOPS:
		var button := _button(("◆  " if id in leads else "") + _t(id), _interact.bind(id))
		button.name = id
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		if id in leads:
			button.add_theme_color_override("font_color", GOLD)
		stops.add_child(button)
	stops.add_child(_button(_t("town")+"  Esc",func(): city_requested.emit()))
	if hud.is_visible_in_tree():
		stops.get_child(0).grab_focus()

func _switch_light() -> void:
	var op := "unflag" if state.flags.has("kinsay.lit") else "flag"
	executor.execute(state,[{"op":op,"value":"kinsay.lit","reason":"kinsay-light-view"}])
	_refresh()
	changed.emit()

func _close_panels() -> void:
	dialogue.hide()
	hud.show()
	if is_visible_in_tree() and not talking.is_empty():
		stops.get_node(talking).grab_focus()
	talking = ""
	buttons.clear()

func _interact(id: String) -> void:
	if not hud.is_visible_in_tree() or blocked.call() or id not in STOPS:
		return
	talking = id
	_show_line(Stories.line(state,id))
	if id == "bell" and Stories.stage(state,"song")==1:
		chimes.play_phrase(false)

func _show_line(key: String, reward := "") -> void:
	var id := talking
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	buttons.clear()
	hud.hide()
	dialogue.show()
	var name_row := HBoxContainer.new()
	panel.add_child(name_row)
	var speaker := _label(_t(id),23,GOLD)
	speaker.size_flags_horizontal = SIZE_EXPAND_FILL
	name_row.add_child(speaker)
	name_row.add_child(_label(_t("fiction" if reward.is_empty() else reward),16,GOLD))
	var words := _label(_t(key),maxi(18,UiScale.body()))
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_constant_override("line_spacing",5)
	panel.add_child(words)
	var choices := HFlowContainer.new()
	choices.add_theme_constant_override("h_separation",9)
	choices.add_theme_constant_override("v_separation",6)
	panel.add_child(choices)
	if reward.is_empty():
		for action: String in Stories.options(state,id):
			_option(choices,_t("take" if action.begins_with("take_") else action),_choose.bind(action))
		if Stories.EVENTS.has(id):
			var ev := db.get_record(Stories.EVENTS[id])
			if not ev.is_empty() and not state.once_fired.has(ev.id) and conditions.evaluate(ev.get("when",{}),state,context):
				_option(choices,I18n.t(ev.title),_original.bind(ev.id))
		if id in ["qiao","tea"]:
			_option(choices,I18n.t("ui.market"),_trade)
	_option(choices,_t("quit"),_close_panels)
	buttons.front().grab_focus()

func _option(row: HFlowContainer, caption: String, callback: Callable) -> void:
	var opt := _button("%d   %s"%[buttons.size()+1,caption],callback)
	row.add_child(opt)
	buttons.append(opt)

func _original(id: String) -> void:
	_close_panels()
	event_requested.emit(id)

func _trade() -> void:
	_close_panels()
	market_requested.emit()

func _choose(action: String) -> void:
	if action=="again":
		chimes.play_phrase(true)
		_close_panels()
		return
	var result := Stories.resolve(state,talking,action)
	if result.is_empty():
		return
	var applied := executor.execute(state,result.effects,{"event_id":"kinsay-walk-"+action})
	if not applied.rejected.is_empty():
		_close_panels()
		return
	if result.reward == "tune":
		chimes.play_phrase(true)
	_refresh()
	_show_line(result.line,result.reward)
	changed.emit()

func warn_save() -> void:
	notice.text = _t("fail")
	notice.show()
	get_tree().create_timer(6.0).timeout.connect(notice.hide)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not state or blocked.call():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if hud.visible:
					city_requested.emit()
				else:
					_close_panels()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				var i: int = event.keycode-KEY_1
				if dialogue.visible and i < buttons.size():
					buttons[i].pressed.emit()
			_: return
		get_viewport().set_input_as_handled()
