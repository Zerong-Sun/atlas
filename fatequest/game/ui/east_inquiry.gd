extends RefCounted

const Case = preload("res://core/world/east_inquiry.gd")
const RATE := 22050
const CELL := 6174  # 280 ms per half-beat, no real-time input


static func available(state: WorldState) -> bool:
	return Case.available(state)


static func _t(id: String) -> String:
	return I18n.t("ui.east." + id)


static func _text(id: String) -> String:
	return I18n.t("ui.field.east." + id + ".body")


static func _do(main, action: String) -> void:
	var list: VBoxContainer = main._bag.list
	var focused := list.get_viewport().gui_get_focus_owner()
	var index := focused.get_index() if focused != null and focused.get_parent() == list else -1
	if not Case.act(main.state, main.executor, action):
		return
	main._field_changed("east")
	# Rebuilding the notebook removes the previous focus owner. Keep keyboard
	# users near the action, including when a question becomes an answer.
	var next: Button
	if index >= 0:
		for child in list.get_children():
			if child is Button and child.has_meta("east"):
				if next == null or absi(child.get_index() - index) < absi(next.get_index() - index):
					next = child
		if next:
			next.grab_focus.call_deferred()
	if action.begins_with("view."):
		(list.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0)


static func _button(main, list: VBoxContainer, id: String, callback := Callable()) -> Button:
	var state: WorldState = main.state
	var button: Button = main._action(list, _t("act." + id), func():
		if not list.is_visible_in_tree() or state != main.state or main._bag.get("section") != "east":
			return
		if callback.is_valid():
			callback.call()
		else:
			_do(main, id))
	button.set_meta("east", id)
	return button


static func _continue_scene(main, event_id: String) -> void:
	if Case.local_scene(main.state) == event_id:
		main._field_site(event_id)


static func add(main, list: VBoxContainer) -> void:
	var state: WorldState = main.state
	if not available(state):
		return
	var arm := Case.branch(state)
	var site := Case.local_scene(state)
	var port := Case.examining(state)
	var puzzle := port and not Case.resolved(state, arm)
	var actions := Case.actions(state)
	if puzzle:
		main._note(list, _t("question." + arm))
	elif port:
		var method := "demo_" if Case.seen(state, "demo_" + arm) else "solved_"
		main._note(list, _text(method + arm))
	elif state.city == "tanpiju" and Case.has_sketches(state):
		main._note(list, _t("compare"))
	else:
		main._note(list, _t("place." + state.city))
	for id in Case.testimony(state):
		if Case.seen(state, id):
			main._note(list, _text(id))
		elif id in actions:
			_button(main, list, id)
	if arm == "a" and Case.has_sketches(state) and state.city in ["tanpiju", "zayton"]:
		_sketch(main, list, actions)
	if port and arm == "b":
		_music(main, list)
	if puzzle:
		_judgment(main, list, arm, actions)
	if not site.is_empty():
		if not puzzle or Case.marked(state, "skip"):
			_button(main, list, "site." + site.trim_prefix(Case.PREFIX).left(1), _continue_scene.bind(main, site))
		elif "skip" in actions:
			_button(main, list, "skip")
	if state.city == "tanpiju" and not arm.is_empty() and site.is_empty():
		main._note(list, _t("next." + arm))


static func _judgment(main, list: VBoxContainer, arm: String, actions: Array) -> void:
	var state: WorldState = main.state
	var theory := Case.selected(state, "guess", Case.THEORIES[arm])
	if not theory.is_empty():
		main._note(list, _t("guess") % _t("act.guess." + theory))
		if theory != Case.ANSWER[arm]:
			main._note(list, _text("wrong_" + arm))
		elif not Case.ready(state, arm):
			main._note(list, _t("check." + arm))
	if "verify" in actions:
		_button(main, list, "verify")
	for guess in Case.THEORIES[arm]:
		if "guess." + guess in actions:
			_button(main, list, "guess." + guess)
	for hint in ["detail", "position", "demo"]:
		if hint in actions:
			_button(main, list, hint)
		elif Case.marked(state, hint):
			main._note(list, _t(hint + "." + arm))


static func _sketch(main, list: VBoxContainer, actions: Array) -> void:
	var state: WorldState = main.state
	var view := Case.selected(state, "view", Case.VIEWS)
	if view.is_empty() or (state.city == "tanpiju" and view in ["shore", "deck", "flood"]):
		view = "alo"
	var drawing := Control.new()
	drawing.custom_minimum_size.y = 166
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawing.draw.connect(_draw.bind(drawing, view, Case.seen(state, "corner"), Case.seen(state, "base")))
	list.add_child(drawing)
	main._note(list, _t("caption." + view))
	# The same details can be marked without pointer precision or colour.
	for id in ["corner", "base"]:
		if id in actions:
			_button(main, list, id)
		else:
			main._note(list, _text(id))
	for name in Case.VIEWS:
		if name != view and "view." + name in actions:
			_button(main, list, "view." + name)


static func _draw(canvas: Control, view: String, corner: bool, base: bool) -> void:
	var scale := minf(canvas.size.x / 340.0, canvas.size.y / 166.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Palette.panel())
	canvas.draw_set_transform(canvas.size * 0.5 - Vector2(170, 83) * scale, 0, Vector2.ONE * scale)
	var ink := Palette.ink()
	var blue := Palette.accent()
	var red := Palette.loss()
	var high := view == "flood"
	var water := 107.0 if high else 129.0
	var shift := -22.0 if high else 0.0
	# Keep the house fixed to the posts, move the foreground rail with the tide.
	if view in ["alo", "overlay", "shore"]:
		for x in [103, 146, 192, 235]:
			canvas.draw_rect(Rect2(x, 92, 7, 54), ink, false, 2)
			canvas.draw_line(Vector2(x + 2, 101), Vector2(x + 4, 123), ink, 1)
		canvas.draw_polyline(PackedVector2Array([Vector2(86, 91), Vector2(254, 91), Vector2(254, 97), Vector2(86, 97), Vector2(86, 91)]), ink, 2)
	for i in 3:
		for j in 5:
			var x := 12 + j * 66 + (i % 2) * 9
			var y := water + i * 9
			canvas.draw_polyline([Vector2(x, y), Vector2(x + 20, y + 2), Vector2(x + 50, y - 1)], blue, 1.5, true)
	# Both sketches have the same broken top right corner.
	canvas.draw_polyline([Vector2(74, 40), Vector2(168, 12), Vector2(265, 37), Vector2(247, 37), Vector2(247, 88), Vector2(94, 88), Vector2(94, 40), Vector2(74, 40)], ink, 2, true)
	for i in 8:
		canvas.draw_line(Vector2(108 + i * 17, 40), Vector2(108 + i * 17, 88), Palette.edge(), 1)
	canvas.draw_rect(Rect2(136, 43, 68, 40), Palette.panel())
	canvas.draw_polyline([Vector2(136, 83), Vector2(136, 43), Vector2(190, 43), Vector2(188, 52), Vector2(204, 54), Vector2(204, 83), Vector2(136, 83)], ink, 3)
	canvas.draw_line(Vector2(170, 43), Vector2(170, 83), ink, 2)
	if view in ["sailor", "deck", "flood", "overlay"]:
		var hull := PackedVector2Array([Vector2(55, 90), Vector2(285, 90), Vector2(262, 123), Vector2(82, 123), Vector2(55, 90)])
		for i in hull.size():
			hull[i].y += shift
		if view != "overlay":
			canvas.draw_colored_polygon(hull, Palette.panel())
		canvas.draw_polyline(hull, blue, 3, true)
		for y in [99, 109, 118]:
			canvas.draw_line(Vector2(81, y + shift), Vector2(261, y + shift), blue, 1)
		for x in [85, 248]:
			canvas.draw_rect(Rect2(x, 33 + shift, 7, 57), blue, false, 2)
		canvas.draw_line(Vector2(85, 32 + shift), Vector2(255, 32 + shift), blue, 2)
	if corner:
		canvas.draw_arc(Vector2(198, 48), 17, -0.4, TAU, 48, red, 3, true)
	if base:
		canvas.draw_arc(Vector2(143, 112 + shift), 23, 0, TAU, 48, red, 3, true)


static func _music(main, list: VBoxContainer) -> void:
	if main.state.flags.get("field.journey.echo", false):
		main._note(list, I18n.t("ui.field.journey.echo.body"))
	main._note(list, _t("meter"))
	for id in Case.BOATS:
		var heard := Case.seen(main.state, id)
		var button := _button(main, list, "listen." + id, _listen.bind(main, id))
		if not heard:
			continue
		button.text = _t("replay") % button.text
		var grid := HBoxContainer.new()
		grid.add_theme_constant_override("separation", 2)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(grid)
		for beat in Case.BEATS[id]:
			var cell := Panels.label(_t("beat." + beat), UiScale.ui(), Palette.ink())
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var tile := Palette.inset_style()
			tile.content_margin_left = 1
			tile.content_margin_right = 1
			cell.add_theme_stylebox_override("normal", tile)
			grid.add_child(cell)
		main._note(list, _text(id))


static func _listen(main, id: String) -> void:
	if not Case.examining(main.state) or Case.branch(main.state) != "b":
		return
	if not Case.seen(main.state, id):
		_do(main, "listen." + id)
	if DisplayServer.get_name() == "headless" or AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")):
		return
	var player := main.get_node_or_null("EastBeats") as AudioStreamPlayer
	if player == null:
		player = AudioStreamPlayer.new()
		player.name = "EastBeats"
		player.bus = "SFX"
		main.add_child(player)
		main._bag.layer.hidden.connect(player.stop)
	player.stop()
	player.stream = sample(id)
	player.play()


## Short pitched wooden strikes, then a sustained call and response. Audio
## and printed cells consume the same score, including the extra rest.
static func sample(boat: String) -> AudioStreamWAV:
	var score: Array = Case.BEATS[boat]
	var data := PackedByteArray()
	data.resize(CELL * score.size() * 2)
	for i in score.size():
		var beat: String = score[i]
		if beat in ["rest", "hold"]:
			continue
		var length := CELL * (2 if beat in ["land", "reply"] else 1)
		var frequency := float({"pull":196, "tap":294, "land":392, "reply":330}[beat])
		if beat == "reply":
			frequency += (Case.BOATS.find(boat) - 1) * 23
		for frame in length:
			var t := float(frame) / RATE
			var phase := TAU * frequency * t
			var envelope := minf(1.0, t * 125) * exp(-t * (4 if length > CELL else 24))
			envelope *= minf(1.0, (length - frame) / 420.0)
			var value := envelope * (sin(phase) + 0.25 * sin(2 * phase) + 0.12 * sin(3 * phase))
			data.encode_s16((i * CELL + frame) * 2, roundi(14200 * value))
	var wave := AudioStreamWAV.new()
	wave.mix_rate = RATE
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.data = data
	return wave
