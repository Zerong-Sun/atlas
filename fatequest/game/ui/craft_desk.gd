extends RefCounted
const FolioMotion = preload("res://game/fx/folio_motion.gd")

const Craft = preload("res://core/city/craft.gd")
const Journal = preload("res://core/world/travelogue.gd")
const Chart = preload("res://game/ui/craft_chart.gd")
const Sketch = preload("res://game/ui/route_sketch.gd")
const Road = preload("res://game/ui/road_advice.gd")
const SEALS := ["◆","●","▲"]
var main
var layer: Control
var panel: PanelContainer
var list: VBoxContainer
var scroll: ScrollContainer
var head: Label
var close_button: Button
var generation := 0
var q := {}
var work := {}
var sheet: Chart
const Balance = preload("res://game/ui/parcel_balance.gd")
var balance: Balance
var lot_buttons: Array[Button] = []
var weight_label: Label
var feedback: Label
var tools: HFlowContainer
var volume := -1
var book := {}
var tab := 0
var offset := 0

func build(host) -> void:
	main = host
	var ui := Panels.overlay(main,Vector2(760,586))
	layer = ui.layer
	layer.name = "CraftAndTravelogue"
	panel = ui.panel
	Panels.apply_card(panel,"ledger")
	var row := HBoxContainer.new()
	ui.box.add_child(row)
	head = Panels.label("",UiScale.title(),Palette.accent())
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(head)
	close_button = Panels.translated_button("ui.close",close)
	row.add_child(close_button)
	ui.box.add_child(Panels.rule())
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui.box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",10)
	scroll.add_child(list)
	Panels.make_dismissable(layer,panel,close)
	main.get_viewport().size_changed.connect(_fit)

func _fit() -> void:
	if is_instance_valid(panel):
		Panels.fit_panel(panel,Vector2(760,586))

func close() -> void:
	generation += 1
	layer.hide()

func _start(title: String) -> void:
	generation += 1
	head.text = title
	close_button.text = I18n.t("ui.close")
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	if not layer.visible:
		main.move_child(layer,-1)
		FolioMotion.present(layer)
	_fit()

func _row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",8)
	row.add_theme_constant_override("v_separation",6)
	list.add_child(row)
	return row

func _label(text: String, accent := false) -> Label:
	var l := Panels.label(text,UiScale.body() if accent else UiScale.ui(),Palette.accent() if accent else Palette.ink())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(l)
	return l

func _button(parent: Control, text: String, action: Callable, primary := false) -> Button:
	var token := generation
	var guarded := func():
		if token == generation and layer.visible and main._top_modal() == layer:
			action.call()
	var b := Panels.primary_button(text,guarded) if primary else Panels.styled_button(text,guarded)
	if parent == list:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(b)
	return b

func _t(id: String) -> String:
	return I18n.t("craft."+id)

func _helper(city: String) -> String:
	return I18n.t(Craft.helper_key(main.db,city))

func _city(id: String) -> String:
	return main._city_name(id)

func open_job(route := "") -> void:
	var s: WorldState = main.state
	if not CityLife.blocked_reason(s).is_empty(): return
	var origin := Craft.waiting(s)
	if not origin.is_empty():
		_start(_city(s.city)+"  ·  "+_t("meet") % _helper(origin))
		_label(_t("return") % [_helper(origin),_city(origin),_t("job."+Craft.role(s))],true)
		_label(_t("terms"))
		_button(list,_t("ticket"),_redeem.bind(origin,true),true).disabled = Craft.credit(s)
		_button(list,_t("cash"),_redeem.bind(origin,false))
		if Craft.credit(s): _label(_t("held"))
		return
	q = Craft.offer(main.travel,s,route)
	if q.is_empty(): return
	work = {}
	_start(_city(s.city)+"  ·  "+_t("job."+q.job))
	_label(_t("brief."+q.job) % _helper(s.city))
	match q.kind:
		"chart": _chart()
		"trade": _trade()
		"order": _order()

func _chart() -> void:
	var row := _row()
	var destinations := OptionButton.new()
	Panels.style_button(destinations)
	var links := Craft.destinations(main.travel,main.state)
	for i in links.size():
		destinations.add_item(_city(links[i].city)+("  · "+_t("new") if not links[i].known else ""))
		if links[i].route == q.route: destinations.select(i)
	row.add_child(destinations)
	destinations.item_selected.connect(func(i):
		if destinations.is_inside_tree(): open_job(links[i].route))
	var rotate := _button(row,_t("rotate"),_rotate)
	rotate.name = "RotatePatch"
	work = {"turns":q.turns,"direction":-1,"pins":[]}
	sheet = Chart.new()
	sheet.turns = q.turns
	sheet.direction = q.direction
	sheet.accessibility_name = _t("repair")
	list.add_child(sheet)
	sheet.touched.connect(_touch)
	feedback = _label(_t("repair"),true)
	tools = _row()

func _touch(index: int) -> void:
	if not layer.visible or main._top_modal() != layer or not is_instance_valid(sheet) or not sheet.is_inside_tree(): return
	if work.turns != 0:
		if index == 1: _rotate()
		return
	if work.direction == -1 or work.pins.size() >= 3: return
	if index != work.pins.size():
		feedback.text = _t("next") % ["A","B","C"][work.pins.size()]
		return
	work.pins.append(index)
	sheet.pins = work.pins.size()
	sheet.queue_redraw()
	feedback.text = _t("marked") % ["A","B","C"][index]
	if sheet.pins == 3: _finish(_t("mapped") % [_city(q.city),_city(q.stop),_t("dir."+str(q.direction))])

func _rotate() -> void:
	if work.turns == 0: return
	work.turns = (work.turns+1)%4
	sheet.turns = work.turns
	sheet.queue_redraw()
	if work.turns:
		feedback.text = _t("gap")
		return
	list.find_child("RotatePatch",true,false).disabled = true
	feedback.text = _t("orient") % _city(q.stop)
	for i in 8:
		_button(tools,_t("dir."+str(i)),_orient.bind(i))

func _orient(index: int) -> void:
	if work.direction != -1: return
	if index != q.direction:
		feedback.text = _t("wrong_dir")
		return
	work.direction = index
	sheet.ready_to_draw = true
	feedback.text = _t("trace")
	for child in tools.get_children():
		tools.remove_child(child)
		child.queue_free()
	for i in 3:
		_button(tools,["A","B","C"][i],_touch.bind(i))

func _trade() -> void:
	work = {"inspected":[],"selected":-1,"margin":0,"round":0,"lot":0,"weights":q.weight-2}
	_label(_t("spec") % [I18n.t(main.db.get_record(q.good).name),q.weight,SEALS[q.seal]],true)
	balance = Balance.new()
	balance.icon = MapArt.goods_icon(q.good)
	list.add_child(balance)
	tools = _row()
	lot_buttons.clear()
	for i in 3:
		lot_buttons.append(_button(tools,_t("open") % (i+1),_inspect.bind(i)))
	var weights := _row()
	_button(weights,_t("less"),_adjust.bind(-1))
	weight_label = Panels.label("",UiScale.body(),Palette.ink())
	weights.add_child(weight_label)
	_button(weights,_t("more_weight"),_adjust.bind(1))
	_button(weights,_t("confirm_lot"),_choose_lot,true)
	feedback = _label("",true)
	_inspect(0)

func _adjust(delta: int) -> void:
	work.weights = clampi(work.weights+delta,q.weight-3,q.weight+2)
	_inspect(work.lot)

func _inspect(index: int) -> void:
	work.lot = index
	var lot := Craft.lot(q,index)
	var amount := _t("jin") % work.weights
	balance.compare(lot.weight,work.weights,SEALS[lot.seal],amount)
	weight_label.text = _t("weights") % amount
	for i in 3:
		Panels.select_button(lot_buttons[i],i==index)
	if work.weights==lot.weight:
		if index not in work.inspected: work.inspected.append(index)
		lot_buttons[index].text = _t("lot") % [index+1,lot.weight,SEALS[lot.seal]]
	var status := "level" if work.weights==lot.weight else ("light" if work.weights<lot.weight else "heavy")
	feedback.text = _t("weigh") % [index+1,SEALS[lot.seal],_t(status)]

func _choose_lot() -> void:
	var lot := Craft.lot(q,work.lot)
	if work.weights != lot.weight:
		feedback.text = _t("balance")
		return
	if work.lot != q.sound:
		feedback.text = _t("weight" if lot.weight != q.weight else "seal")
		return
	work.selected = work.lot
	_bid()

func _bid() -> void:
	_start(_t("job."+q.job)+"  ·  "+I18n.t(main.db.get_record(q.good).name))
	_label(_t("bid."+q.job) % [work.selected+1,Panels.money(q.ask)],true)
	_label(_t("bid_rule"))
	feedback = _label(_t("round"))
	var row := _row()
	for i in 4:
		_button(row,Panels.money(q.ask+q.sign*i*50)+" "+_t("silver"),_offer.bind(i*50))

func _offer(margin: int) -> void:
	if margin > q.limit:
		work.round += 1
		if work.round == 1:
			feedback.text = _t("counter") % Panels.money(q.ask+q.sign*q.limit)
			return
		margin = 0
	work.margin = margin
	_finish(_t("agreed") % [I18n.t(main.db.get_record(q.good).name),Panels.money(q.ask+q.sign*margin)])

func _order() -> void:
	work = {"order":[]}
	_label(_t("task."+q.job),true)
	feedback = _label(_t("order"))
	for i in q.order:
		var b := _button(list,_t("piece."+q.job+"."+str(i)),_place.bind(i))
		b.set_meta("piece",i)

func _place(i: int) -> void:
	if i != work.order.size():
		feedback.text = _t("retry")
		return
	work.order.append(i)
	for b in list.get_children():
		if b.get_meta("piece",-1) == i:
			b.disabled = true
			b.text = str(i+1)+"   "+b.text
	feedback.text = _t("steps") % work.order.size()
	if work.order.size()==3: _finish(_t("done."+q.job))

func _finish(text: String) -> void:
	var fee := Craft.pay(q,work)
	if fee <= 0: return
	_start(_t("job."+q.job)+"  ·  "+_t("settle"))
	_label(text,true)
	if q.kind != "trade" or main.db.get_record(q.city).has("market"):
		_label(_t("benefit."+q.job))
	_label(_t("lesson") % _helper(q.city))
	_button(list,_t("paid") % Panels.money(fee),_commit.bind(false))
	_button(list,_t("teach") % Panels.money(fee-100),_commit.bind(true),true)
	_label(_t("cost"))

func _commit(teach: bool) -> void:
	var before: int = main.state.coins
	if not Craft.settle(main.travel,main.state,q,work,teach):
		close()
		return
	_receipt(_t("promise") % _helper(q.city) if teach else _t("settled"),main.state.coins-before)

func _redeem(origin: String, ticket: bool) -> void:
	var before: int = main.state.coins
	if Craft.redeem(main.state,main.executor,origin,ticket):
		_receipt(_t("held") if ticket else _t("thanks") % _helper(origin),main.state.coins-before)

func _receipt(text: String, amount: int) -> void:
	main._refresh_hud()
	# A day of work can unlock a letter or change the available sites.
	var step: Dictionary = main._step()
	main._city_view.preferred = step.get("site","")
	main._city_view.show_city(main.db.get_record(main.state.city),main.state,main.conditions,main._ctx())
	main._sync_city_status(step)
	main._autosave()
	_start(_t("receipt"))
	_label(text,true)
	if amount > 0: _label(_t("received") % [Panels.money(amount),Panels.money(main.state.coins)])
	if not Craft.finished(main.state) or not Craft.waiting(main.state).is_empty():
		_button(list,_t("more"),open_job)
	_button(list,_t("book"),open_book)
	_button(list,I18n.t("ui.close"),close,true)

func open_book(end := -1) -> void:
	tab = 0
	offset = 0
	book = Journal.assemble(main.state,main.db,end)
	volume = book.end
	_render_book()

func _turn(index: int, first := 0) -> void:
	tab = index
	offset = first
	_render_book()

func _render_book() -> void:
	var name_key := str(main.state.character.get("person_name",""))
	var author := I18n.t(name_key) if not name_key.is_empty() and I18n.has(name_key) else _t("traveller")
	_start(_t("title") % author)
	var volumes := Journal.chapters(main.state)
	if not volumes.is_empty():
		var selector := OptionButton.new()
		selector.fit_to_longest_item = false
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Panels.style_button(selector)
		selector.add_item(_t("live"))
		for i in volumes.size():
			var id: String = main.state.notebook[volumes[i]].id
			var record: Dictionary = main.db.get_record(id)
			var name := I18n.t(record.title) if record.has("title") else Road.date(main.state.notebook[volumes[i]].jdn)
			selector.add_item(_t("volume") % [i+1,name])
			if volumes[i] == volume: selector.select(i+1)
		list.add_child(selector)
		selector.item_selected.connect(func(i):
			if selector.is_inside_tree(): open_book(-1 if i == 0 else volumes[i-1]))
	var row := _row()
	for i in 4:
		var b := _button(row,_t("tab."+str(i)),_turn.bind(i),i==tab)
		b.set_meta("leaf",i)
	list.add_child(Panels.rule())
	match tab:
		0: _route_page()
		1: _people_page()
		2: _choices_page(book.choices,true)
		3:
			_label(_t("regrets"),true)
			_choices_page(book.regrets,false)
			if not book.open.is_empty():
				list.add_child(Panels.rule())
				_label(_t("unfinished"),true)
				for note in book.open: _label(_unwritten(note))

func _unwritten(note: Dictionary) -> String:
	if note.kind == "event":
		return _t("unclosed") % [_person(note.id.get_slice("-",2)),_city(note.city)]
	var at: String = note.source if note.id.get_slice(".",2) == "meet" else note.city
	return _helper(note.id.get_slice(".",3))+" · "+_city(at)+" · "+_t("pending."+note.id.get_slice(".",2))

func _stats() -> String:
	return _t("stats") % [Road.date(book.date),book.days,maxi(0,book.stops.size()-1),book.choices.size()]

func _itinerary() -> String:
	var names := PackedStringArray()
	for id in book.stops: names.append(_city(id))
	return "  →  ".join(names)

func _route_page() -> void:
	if book.stops.is_empty(): return
	_label(_stats(),true)
	var map := Sketch.new()
	list.add_child(map)
	map.configure(main.db,book.stops)
	_label(_itinerary())
	var actions := _row()
	_button(actions,_t("save"),_export)
	var lines := leg_lines()
	if not lines.is_empty():
		var details := _label("\n".join(lines))
		details.hide()
		_button(actions,_t("tickets"),func(): details.visible = not details.visible)
	if not book.finished.is_empty():
		_label(_t("seal") % I18n.t(book.finished.back()),true)
	var last: int = book.choices.size()-1
	while last >= 0 and not book.choices[last].row.id.begins_with("ev-voyage-"):
		last -= 1
	if last >= 0:
		var entry: Dictionary = book.choices[last]
		var line: String = entry.row.id.get_slice("-",2)
		_label(_t("caption") % [_city(book.people[line]),_person(line),_city(entry.row.city),I18n.t(entry.label)])
		var passage := _excerpt(entry)
		if not passage.is_empty(): _label(passage)
	elif book.stops.size()>1:
		_label(_t("opening") % [_city(book.stops[0]),_city(book.stops[-1]),book.people.size()])
	else:
		_label(_t("first") % _city(book.stops[0]))

func leg_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for leg in book.legs:
		if not leg.has("mode") or not leg.has("cost") or not leg.has("route"): continue
		var road: Dictionary = main.db.get_record(leg.route)
		if leg.mode not in road.get("modes",[]): continue
		var when := Road.date(int(leg.get("arrival_jdn",leg.jdn)))
		var line := _t("leg") % [when,_city(leg.from),_city(leg.to),Road.transport_name(road,leg.mode),Panels.money(int(leg.cost))]
		if leg.has("credit"): line += " · "+_t("credit_used") % Panels.money(int(leg.credit))
		if leg.get("shared_seats",false): line += " · "+_t("shared")
		lines.append(line)
	return lines

func _export() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.html"])
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	dialog.current_file = "Travelogue-"+Road.date(book.date)+".html"
	dialog.title = _t("save")
	var token := generation
	dialog.file_selected.connect(func(path: String):
		if token == generation and layer.visible:
			save_copy(path if path.to_lower().ends_with(".html") else path+".html")
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	layer.add_child(dialog)
	dialog.popup_centered_ratio(.75)

func save_copy(path: String) -> bool:
	const PrintBook = preload("res://game/ui/travelogue_print.gd")
	var ok := PrintBook.write_copy(path,PrintBook.render(self))
	_label(_t("saved") % path if ok else _t("failure"),true)
	scroll.set_deferred("scroll_vertical",1000000)
	return ok

func _person(id: String) -> String:
	if id.begins_with("local."): return I18n.t("local."+Journal.Local.role(id.get_slice(".",1))+".name")
	if id.begins_with("companion."): return I18n.t(main.db.get_record(id.get_slice(".",1)).name)
	if id.begins_with("helper."): return _helper(id.trim_prefix("helper."))
	return _t("person."+id)

func _people_page() -> void:
	if book.people.is_empty(): _label(_t("alone"))
	for id in book.people:
		var place := _city(book.people[id])
		_label(_person(id)+"   ·   "+place,true)
		var key := "craft."
		for item in book.choices:
			var entry: Dictionary = item.row
			if id.begins_with("helper."):
				if entry.id.begins_with(key) and entry.id.get_slice(".",3) == book.people[id]:
					var stop: String = entry.source if entry.id.get_slice(".",2)=="meet" else entry.city
					_label(_city(stop)+"  ·  "+I18n.t(item.label))
			elif entry.id == id or entry.id.begins_with(id+".") or entry.id.begins_with("ev-voyage-"+id+"-"):
				_label(_city(entry.city)+"  ·  "+I18n.t(item.label))
		list.add_child(Panels.rule())

func _choices_page(items: Array, allow_marks: bool) -> void:
	if items.is_empty():
		_label(_t("empty" if allow_marks else "no_regrets"))
		return
	var end := mini(offset+10,items.size())
	for i in range(offset,end):
		var entry: Dictionary = items[i]
		var row: Dictionary = entry.row
		_label(_entry_title(entry),true)
		_label(_entry_text(entry))
		var passage := _excerpt(entry)
		if not passage.is_empty(): _label(passage)
		if allow_marks and entry.decision and volume == -1 and CityLife.blocked_reason(main.state).is_empty():
			var flag := Journal.regret_key(entry.index,row)
			var marked: bool = main.state.flags.has(flag)
			var b := _button(_row(),_t("unmark" if marked else "mark"),_mark.bind(flag))
			b.set_meta("regret",flag)
		list.add_child(Panels.rule())
	var page := _row()
	if offset>0: _button(page,I18n.t("ui.notebook.previous"),_turn.bind(tab,offset-10))
	if end<items.size(): _button(page,I18n.t("ui.notebook.next"),_turn.bind(tab,end))

func _mark(flag: String) -> void:
	if not CityLife.blocked_reason(main.state).is_empty() or volume != -1: return
	var pos := scroll.scroll_vertical
	var op := "unflag" if main.state.flags.has(flag) else "flag"
	main.executor.execute(main.state,[{"op":op,"value":flag,"reason":"personal-reflection"}])
	main._autosave()
	book = Journal.assemble(main.state,main.db)
	_render_book()
	scroll.set_deferred("scroll_vertical",pos)

func _entry_title(item: Dictionary) -> String:
	var row: Dictionary = item.row
	var place := _city(row.source if row.kind=="field" and row.id.get_slice(".",2)=="meet" else row.city)
	if row.source.begins_with("rt-"):
		var road: Dictionary = main.db.get_record(row.source)
		var start: String = road.get("from","") if row.city == road.get("to") else road.get("to","")
		if not start.is_empty(): place = _city(start)+" → "+place
	return Road.date(row.jdn)+"  ·  "+place+"  ·  "+I18n.t(item.title)

func _entry_text(item: Dictionary) -> String:
	var row: Dictionary = item.row
	var line := I18n.t(item.label)
	if row.kind=="field" and row.source != "" and row.id.get_slice(".",2) in ["paid","teach"]:
		var record: Dictionary = main.db.get_record(row.source)
		if record.has("name"):
			var task := "marked_route" if record.has("coord") else "checked_good"
			line = (_t(task) % I18n.t(record.name))+"  ·  "+line
	if row.has("deal"):
		line += "  ·  "+_t("deal") % Panels.money(row.deal)
	if row.has("coin_delta"):
		line += "    "+("+" if row.coin_delta > 0 else "−")+Panels.money(absi(row.coin_delta))+" "+_t("silver")
	return line

func _excerpt(item: Dictionary) -> String:
	var passages := PackedStringArray()
	for field in ["result","followup"]:
		var key: String = item.get(field,"")
		if key.is_empty() or not I18n.has(key): continue
		# Keep the consequence, leave out directions to the next stop.
		var prose := I18n.t(key).split("\n\n")
		if not prose.is_empty() and prose[-1].contains("→"): prose.remove_at(prose.size()-1)
		passages.append_array(prose)
	return "\n".join(passages)
