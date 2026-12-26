extends "res://game/ui/scene_work.gd"

## Shared painting and keyboard controls with the ordinary street view.
const Visit = preload("res://core/city/story_visit.gd")
const Road = preload("res://game/ui/road_advice.gd")
var _market: Market
var _line_id := ""
var _shown_order := {}


func _open_visit(line: String) -> void:
	if line != Visit.here(state) or line.is_empty():
		return
	_line_id = line
	if not _market or _market.db != db:
		_market = Market.new(db)
	_visit_page()


func _copy(suffix: String) -> String:
	if suffix.begins_with("b.") and Visit.evidence(state, _line_id) == "unload":
		var alternate := "ferry.visit."+suffix.trim_prefix("b.")
		if I18n.has(alternate):
			return I18n.t(alternate)
	return I18n.t("visit." + _line_id + "." + suffix)


func _choice(label: String, action: String, confirm := false) -> Button:
	var callback := _confirm_visit.bind(label,action) if confirm else _visit_act.bind(action)
	return _button(label,"visit_"+action,callback)


func _exit_visit() -> void:
	_line_id = ""
	_painting()


func _footer() -> void:
	_button(I18n.t("visit.street"),"street",_exit_visit)
	_fit()
	for pin in pins:
		if pin.get_meta("work_action","") in ["inspect_near","inspect_far"] and pin.text != "✓":
			pin.grab_focus()
			return
	for b in controls.get_children():
		if not b.disabled:
			b.grab_focus()
			break


func _confirm_visit(label: String, action: String) -> void:
	_clear()
	instruction.text = label
	var days := Visit.duration(_market,state,_line_id,action)
	if days > 0:
		speech.text = Road.expiring(state,days)
	_button(I18n.t("visit.rethink"),"rethink",_visit_page)
	_choice(I18n.t("visit.confirm"),action)
	_footer()


func _visit_page() -> void:
	_clear()
	instruction.show()
	var arm := Visit.branch(state,_line_id)
	var phase := Visit.phase(state,_line_id)
	title.text = _copy("title")
	instruction.text = _copy(arm+".intro")
	match phase:
		"assign":
			var available := Visit.helpers(db,state)
			for id in available:
				var person := I18n.t(available[id])
				_choice(_copy(id.get_slice(":",0)) % person,id,true)
			var keeper := Visit.keeper(state)
			var help := _choice(_copy(keeper),keeper,true)
			if keeper == "keeper" and state.coins < 50:
				help.disabled = true
				speech.text = I18n.t("visit.short")
			_choice(_copy("solo"),"solo",true)
		"look":
			_locations(arm)
		"judge":
			instruction.text = _copy(arm+".near")+"\n\n"+_copy(arm+".far")
			speech.text = _copy(arm+".question")
			if _line_id == "coast8":
				var count := Visit.progress(state)
				title.text += " · "+I18n.t("visit.order") % (count+1)
				for step in ["two","three","one"]:
					var taken: int = Visit.DRILLS[arm].find(step)
					var text := _copy(arm+"."+step)
					if taken < count:
						_choice("✓ %d  " % (taken+1)+text,step).disabled = true
					else:
						_choice(text,step)
			else:
				for action in ["one","two"]:
					_choice(_copy(arm+"."+action),action)
		"choose":
			instruction.text = _copy(arm+".right")+"\n"+_copy("stakes")
			if _line_id == "coast1":
				_offer()
			else:
				for action in Visit.ENDS[_line_id]:
					var b := _choice(_copy(action),action,true)
					if action == "pay" and state.coins < 50:
						b.disabled = true
						speech.text = I18n.t("visit.short")
		"reply":
			_reply()
		"home":
			title.text = I18n.t("visit.home")
			var result := Visit.outcome(state,_line_id)
			if result == "expired" and not state.flags.has(Visit.key(_line_id,"expired")):
				instruction.text = _copy("missed")
			else:
				instruction.text = I18n.t("ui.field.visit."+_line_id+"."+result+".body")
			if _line_id == "coast1" and result == "delivered":
				var response := Visit.first(state,"coast1",["accepted","borrowed"])
				if not response.is_empty():
					instruction.text += "\n"+I18n.t("ui.field.visit.coast1."+response+".body")
			_choice(_copy("return"),"home")
	if phase in ["judge","choose","assign","home"]:
		_review_pin()
	_footer()


func _review_pin() -> void:
	var label := I18n.t("visit.review")
	var pin := _button(label,"review",_review,Vector2(.21,.79))
	pin.icon = preload("res://game/ui/keepsakes.gd").picture(Visit.Local.ORIGINS.find_key(_line_id))
	pin.custom_minimum_size = Vector2(176,78)
	pin.expand_icon = true
	pin.tooltip_text = I18n.t("ui.field.work."+_line_id+"."+_source()+".title")


func _source() -> String:
	return "local" if state.flags.get("field.work."+_line_id+".local",false) else "proof"


func _review() -> void:
	_clear()
	var key := "ui.field.work."+_line_id+"."
	title.text = I18n.t(key+_source()+".title")
	instruction.text = I18n.t(key+_source()+".body")
	var arm := Visit.branch(state,_line_id)
	if Visit.inspected(state,_line_id,"proved"):
		instruction.text += "\n\n"+I18n.t("ui.field.visit."+_line_id+"."+Visit.evidence(state,_line_id)+".body")
	var used := "used_"+arm
	if state.flags.get("field.work."+_line_id+"."+used,false):
		speech.text = I18n.t(key+used+".body")
	_button(I18n.t("visit.resume"),"resume",_visit_page)
	_footer()


func _locations(arm: String) -> void:
	if _line_id == "coast9":
		var job := Visit.first(state,_line_id,Visit.JOBS)
		instruction.text = I18n.t("ui.field.visit.coast9."+job+".body")
	var place: Array = Visit.Local.PLACES[state.city]
	for i in 2:
		var step := "near" if i == 0 else "far"
		var seen := Visit.inspected(state,_line_id,step)
		var label := _copy(step)
		var pos := Vector2(place[1+2*i],place[2+2*i])/100.0
		var tag := "✓" if seen else str(i+1)
		var pin := _button(tag,"inspect_"+step,_visit_act.bind(step),pos)
		pin.tooltip_text = label
		pin.accessibility_name = label
		_choice(tag+"  "+label,step)
		if seen:
			speech.text = _copy(arm+"."+step)


func _offer() -> void:
	var q := Visit.quote(_market,state)
	_shown_order = q.order
	var lot: Dictionary = q.lot
	speech.text = _copy("quote") % [Panels.money(lot.total),Panels.money(lot.bid),lot.bulk]
	speech.text += " "+(_copy("ask") % Panels.money(lot.ask) if lot.ask > 0 else _copy("import"))
	_choice(_copy("sell"),"sell",true)
	_choice(_copy("sample") % [Road.date(state.jdn+Visit.READY),Road.date(state.jdn+Visit.LAST)],"sample",true)
	if q.reason.is_empty():
		var row: Dictionary = q.order
		_choice(_copy("ship") % [Panels.money(row.cost),Panels.money(row.fare),
			Road.date(row.due),Panels.money(row.net),Panels.money(row.margin)],"ship",true)
		var routes := Visit.fitting_routes(_market,state,q)
		if not routes.is_empty():
			var terms := I18n.t("depth.terms") % [Road.date(Visit.fitting_due(state)),Panels.money(row.net+Market.Freight.FITTING)]
			_button(terms,"trial",_trial.bind(routes,terms))
	else:
		speech.text += "\n"+_copy(q.reason)


func _trial(routes: Array, terms: String, retry := false) -> void:
	_clear()
	var arm := Visit.branch(state,"coast1")
	instruction.text = terms+"\n"+I18n.t("depth.pattern."+arm)
	for leg in routes:
		speech.text += I18n.t("depth.leg") % [I18n.t("transport."+leg.mode+".name"),Road.date(leg.eta),
			Panels.money(leg.fare),Road.danger(leg.risk),I18n.t("depth.yes" if leg.on_time else "depth.no"),Panels.money(leg.profit)]+"\n"
	if retry:
		instruction.text += "\n"+I18n.t("depth.retry")
	if routes.any(func(leg): return leg.on_time):
		var receipt := I18n.t("depth.confirm") % [Panels.money(_shown_order.cost),terms,Road.date(_shown_order.due)]
		if arm == "a":
			_button(I18n.t("depth.ink"),"ink",_trial.bind(routes,terms,true))
		_button(I18n.t("depth.hand."+arm),"hand",_confirm_visit.bind(receipt,"fit"))
		_button(I18n.t("depth.tailor"),"tailor",_confirm_visit.bind(receipt,"fit"))
	else:
		instruction.text += "\n"+I18n.t("depth.too_late")
	_button(I18n.t("visit.rethink"),"rethink",_visit_page)
	_footer()


func _reply() -> void:
	var age := Visit.age(state)
	instruction.text = I18n.t("ui.field.visit.coast1.sample.body")
	if age > Visit.LAST:
		_choice(_copy("expired"),"expired")
		return
	speech.text = _copy("dates") % [Road.date(state.jdn-age+Visit.READY),Road.date(state.jdn-age+Visit.LAST)]
	if age < Visit.READY:
		_choice(_copy("wait") % (Visit.READY-age),"wait",true)
	else:
		_choice(_copy("paid"),"paid")


func _visit_act(action: String) -> void:
	var line := _line_id
	if line.is_empty() or line != Visit.here(state):
		return
	var phase := Visit.phase(state,line)
	var result := Visit.outcome(state,line)
	var stale: bool = action in ["ship","fit"] and Visit.quote(_market,state).order != _shown_order
	if stale or not Visit.act(_market,state,executor,line,action):
		if phase == "judge":
			var arm := Visit.branch(state,line)
			_say(_copy(arm+".question")+"\n"+_copy(arm+".wrong"))
		elif phase != "look":
			_visit_page()
			_say(I18n.t("visit.changed"))
		return
	changed.emit()
	sound.emit("page")
	if phase in ["look","judge"] or action == "wait":
		_visit_page()
		return
	var step := "home_"+result if phase == "home" else action.get_slice(":",0)
	if action == "fit":
		step = "fitted"
	var key := "ui.field.visit."+line+"."+step
	_clear()
	title.text = I18n.t(key+".title")
	instruction.text = I18n.t(key+".body")
	_say(I18n.t("ui.notebook.saved") % title.text)
	if phase == "home" and result in Visit.HOME_TRUST:
		speech.text += " · "+I18n.t("visit.home_bonus")
	if Visit.here(state) == line:
		_button(I18n.t("visit.continue"),"continue",_visit_page)
	else:
		var dest := Visit.destination(state,line)
		if not dest.is_empty():
			speech.text += "\n"+I18n.t("visit."+("deliver" if dest=="genoa" else "later")) % I18n.t(db.get_record(dest).name)
	_footer()
