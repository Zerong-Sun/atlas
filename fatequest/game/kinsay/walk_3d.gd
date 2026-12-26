extends Control
## City overlay. The underlying city and event machine retain ownership of the
## campaign, saves and modal screens. No second campaign or local save file.
signal city_requested
signal event_requested(event_id: String)
signal market_requested
signal changed
const Street = preload("res://game/kinsay/street.gd")
const Stories = preload("res://core/city/kinsay_stories.gd")
const Chart = preload("res://game/kinsay/chart.gd")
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
var street: Street
var chimes: Chimes
var river := AudioStreamPlayer.new()
var hud: Control
var title: Label
var objective: Label
var controls: Label
var prompt: Button
var city: Button
var map_button: Button
var pins := {}
var journal: ColorRect
var dialogue: PanelContainer
var panel: VBoxContainer
var buttons: Array[Button] = []
var chart: Chart
var notes: VBoxContainer
var close_chart: Button
var heading: Label
var key_guide: Label
var notice: Label
var notice_left := 0.0
var active_story := ""
var viewport: SubViewport
var film := ShaderMaterial.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var container := SubViewportContainer.new()
	container.stretch = true
	film.shader = preload("res://game/kinsay/film.gdshader")
	container.material = film
	container.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	container.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	street = Street.new()
	viewport.add_child(street)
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
	_make_map()
	_make_dialogue()
	visibility_changed.connect(_sync_visibility)
	_sync_visibility()

func _sync_visibility() -> void:
	var enabled := is_visible_in_tree()
	street.process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	street.district.reflected.get_viewport().render_target_update_mode = viewport.render_target_update_mode
	if enabled:
		if not river.playing:
			river.play()
	else:
		river.stop()
		chimes.stop()
		_close_panels()

func bind(world: WorldState, data: ContentDb, cond: ConditionEvaluator,
		exec: EffectExecutor, ctx: Dictionary, stored: Dictionary) -> void:
	if state != world:
		street.restore_save(stored)
		active_story = ""
	state = world
	db = data
	conditions = cond
	executor = exec
	context = ctx
	street.update_story(state)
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
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hud)
	var plate := PanelContainer.new()
	plate.position = Vector2(24,22)
	plate.add_theme_stylebox_override("panel",_style(INK,Color("b99c69"),18))
	hud.add_child(plate)
	var column := VBoxContainer.new()
	plate.add_child(column)
	title = _label("",21,GOLD)
	column.add_child(title)
	objective = _label("",16)
	column.add_child(objective)
	var right := HBoxContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	right.offset_top = 22
	right.offset_right = -24
	right.add_theme_constant_override("separation",9)
	hud.add_child(right)
	map_button = _button("",_map)
	right.add_child(map_button)
	city = _button("",func(): city_requested.emit())
	right.add_child(city)
	controls = _label("",15)
	controls.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	controls.grow_horizontal = GROW_DIRECTION_BOTH
	controls.grow_vertical = GROW_DIRECTION_BEGIN
	controls.offset_bottom = -17
	controls.add_theme_stylebox_override("normal",_style(Color("142729cc"),Color.TRANSPARENT,13))
	hud.add_child(controls)
	prompt = _button("",_interact)
	prompt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	prompt.grow_horizontal = GROW_DIRECTION_BOTH
	prompt.grow_vertical = GROW_DIRECTION_BEGIN
	prompt.offset_bottom = -74
	prompt.add_theme_color_override("font_color",GOLD)
	hud.add_child(prompt)
	notice = _label("",17,GOLD)
	notice.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	notice.grow_horizontal = GROW_DIRECTION_BOTH
	notice.offset_top = 95
	notice.add_theme_stylebox_override("normal",_style(INK,GOLD))
	notice.hide()
	hud.add_child(notice)
	for id: String in Street.LOCATIONS:
		var marker := _label("◆",19,GOLD)
		marker.add_theme_constant_override("outline_size",5)
		marker.add_theme_color_override("font_outline_color",INK)
		hud.add_child(marker)
		pins[id] = marker

func _make_map() -> void:
	journal = ColorRect.new()
	journal.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	journal.color = Color("102123a8")
	add_child(journal)
	var page := PanelContainer.new()
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.anchor_left = .066
	page.anchor_right = .934
	page.anchor_top = .095
	page.anchor_bottom = .905
	page.add_theme_stylebox_override("panel",_style(Color("172e30fa"),GOLD,23))
	journal.add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",13)
	page.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	heading = _label(_t("notes"),25,GOLD)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	close_chart = _button(_t("back")+"   M",_close_panels)
	head.add_child(close_chart)
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation",18)
	v.add_child(h)
	chart = Chart.new()
	chart.street = street
	chart.size_flags_horizontal = SIZE_EXPAND_FILL
	chart.size_flags_stretch_ratio = 1.6
	h.add_child(chart)
	notes = VBoxContainer.new()
	notes.size_flags_horizontal = SIZE_EXPAND_FILL
	notes.alignment = BoxContainer.ALIGNMENT_CENTER
	notes.add_theme_constant_override("separation",11)
	h.add_child(notes)
	key_guide = _label("",14)
	key_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(key_guide)
	journal.hide()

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
	heading.text = _t("notes")
	key_guide.text = _t("3d.legend")+"     /     "+_t("3d.foot")
	close_chart.text = _t("back")+"   M"
	city.text = _t("town")+"   Esc"
	map_button.text = _t("chart")+"   M"
	controls.text = _t("3d.controls")
	var focus := active_story
	if focus.is_empty() or Stories.stage(state,focus) == 3:
		focus = ""
		for story: String in Stories.ROUTES:
			if Stories.stage(state,story) < 3:
				if focus.is_empty() or Stories.stage(state,story) > 0:
					focus = story
				if Stories.stage(state,story) > 0:
					break
	active_story = focus
	objective.text = _t("done") if focus.is_empty() else _t(focus+".%d"%Stories.stage(state,focus))
	for id: String in pins:
		var lead := false
		for story: String in Stories.ROUTES:
			lead = lead or Stories.lead(state,story) == id
		pins[id].text = "◆" if lead else "◇"
		pins[id].modulate = Color.WHITE if lead else Color("fff6ce")

func _map() -> void:
	if journal.visible:
		_close_panels()
		return
	if dialogue.visible:
		return
	chart.state = state
	chart.queue_redraw()
	for child in notes.get_children():
		notes.remove_child(child)
		child.queue_free()
	for story: String in Stories.ROUTES:
		var step := Stories.stage(state,story)
		var row := _button(("✓  " if step == 3 else "◇  ")+_t(story+".title")+"   %d / 3"%step,
			_track.bind(story))
		notes.add_child(row)
		var body := _label(_t(story+".%d"%step),16)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		notes.add_child(body)
	if Stories.stage(state,"song") == 3:
		notes.add_child(_button(_t("morning" if street.district.evening else "night"),_switch_light))
	journal.show()
	hud.hide()
	street.can_move = false
	close_chart.grab_focus()

func _track(story: String) -> void:
	_close_panels()
	if Stories.stage(state,story) < 3:
		active_story = story
		var diff: Vector3 = street.body.position-Street.LOCATIONS[Stories.lead(state,story)]
		street.yaw = atan2(diff.x,diff.z)
		street.pitch = .24
	_refresh()

func _switch_light() -> void:
	var op := "unflag" if street.district.evening else "flag"
	executor.execute(state,[{"op":op,"value":"kinsay.lit","reason":"kinsay-light-view"}])
	street.update_story(state)
	changed.emit()
	_close_panels()

func _close_panels() -> void:
	dialogue.hide()
	journal.hide()
	hud.show()
	street.talking = ""
	street.can_move = true
	buttons.clear()

func _interact() -> void:
	if street.nearest.is_empty() or not hud.visible:
		return
	street.talking = street.nearest
	var id := street.talking
	_show_line(Stories.line(state,id))
	if id == "bell" and Stories.stage(state,"song")==1:
		chimes.play_phrase(false)

func _show_line(key: String, reward := "") -> void:
	var id := street.talking
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	buttons.clear()
	hud.hide()
	dialogue.show()
	street.can_move = false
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
	var result := Stories.resolve(state,street.talking,action)
	if result.is_empty():
		return
	var applied := executor.execute(state,result.effects,{"event_id":"kinsay-walk-"+action})
	if not applied.rejected.is_empty():
		_close_panels()
		return
	active_story = Stories.STEPS[action][0]
	street.update_story(state)
	if result.reward == "tune":
		chimes.play_phrase(true)
	_refresh()
	_show_line(result.line,result.reward)
	changed.emit()

func warn_save() -> void:
	notice.text = _t("fail")
	notice_left = 6.0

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
			KEY_M: _map()
			KEY_F:
				if hud.visible:
					_interact()
				elif dialogue.visible and buttons.size()==1:
					_close_panels()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
				var i: int = event.keycode-KEY_1
				if dialogue.visible and i < buttons.size():
					buttons[i].pressed.emit()
			_: return
		get_viewport().set_input_as_handled()
	elif hud.visible and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		street.yaw -= event.relative.x*.006
		street.pitch = clampf(street.pitch+event.relative.y*.005,-.08,1.15)
		get_viewport().set_input_as_handled()
	elif hud.visible and event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			street.distance = clampf(street.distance+(-.56 if event.button_index == MOUSE_BUTTON_WHEEL_UP else .56),2.6,8.5)
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not state:
		return
	film.set_shader_parameter("dusk",street.district.dusk)
	street.can_move = hud.visible and not blocked.call() and (get_window().has_focus() or DisplayServer.get_name() == "headless")
	var p := street.body.position
	var shore := minf(absf(p.z)-4.5,p.x+26.)
	var level := -21.0-clampf(shore,0,11)*1.8
	if not hud.visible or not street.can_move:
		level -= 8
	river.volume_db = move_toward(river.volume_db,level,delta*24)
	if not hud.visible:
		return
	var area := "south" if p.z > 0 else "north"
	if p.x < -18:
		area = "lake"
	elif absf(p.z) < 5:
		area = "canal"
	elif p.x < -6 and p.z < -10:
		area = "temple"
	title.text = _t(area)+"    "+_t("dusk" if street.district.evening else "day")
	notice_left -= delta
	notice.visible = notice_left > 0
	var near := street.nearest
	prompt.visible = not near.is_empty()
	if prompt.visible:
		prompt.text = "F    "+_t("talk" if street.people.has(near) else "inspect")+"    "+_t(near)
	for id: String in pins:
		var marker: Label = pins[id]
		var target: Vector3 = Street.LOCATIONS[id]+Vector3.UP*(2.39 if street.people.has(id) else 1.47)
		var dist := p.distance_to(target)
		marker.visible = dist < (23 if marker.text=="◆" else 11) and street.camera.is_position_in_frustum(target)
		if marker.visible:
			var screen := street.camera.unproject_position(target)*size/Vector2(viewport.size)
			marker.position = screen-marker.size*.5
			marker.visible = screen.y > 94 and screen.y < size.y-87
