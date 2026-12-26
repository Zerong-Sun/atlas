extends "res://game/ui/story_links.gd"

const Local = preload("res://core/city/neighbours.gd")
const Journal = preload("res://game/ui/journey_notebook.gd")
signal visit
signal shop

var _person := false
var _receipt := ""
var _far := false


func explore(data: ContentDb, world: WorldState, exec: EffectExecutor, site: String) -> void:
	if world.city not in Local.PLACES or not CityLife.blocked_reason(world).is_empty():
		return
	_line_id = ""
	_person = false
	_far = false
	_receipt = ""
	open(data, world, exec, {"line":"", "site":site})
	back.text = I18n.t("local.back")


func _enter(market: bool) -> void:
	close()
	if market:
		shop.emit()
	else:
		visit.emit()


func _select(person: bool) -> void:
	_person = person
	_far = not person
	_receipt = ""
	if not person and Local.status(state,state.city) == "new":
		_act("look",state.city)
		return
	_painting()
	sound.emit("page")


func _act(action: String, origin: String) -> void:
	if not Local.act(state,executor,action,origin):
		return
	_receipt = Journal.field_text("local."+origin+"."+action,"body")
	_receipt += "\n" + I18n.t("ui.notebook.saved") % I18n.t("local."+action+".title")
	if action=="look":
		_receipt += "\n"+I18n.t("trail.hint") % I18n.t("local."+Local.role(origin)+".name")
	changed.emit()
	sound.emit("page")
	_painting()


func _trail(page: String, receipt := "") -> void:
	var pages := Travel.Wayside.pages(db,state)
	_clear()
	instruction.show()
	title.text = I18n.t("city."+state.city+".name")
	instruction.text = receipt
	if pages.has(page):
		title.text = I18n.t("trail."+page+".title")
		speech.text = I18n.t("trail."+page+".body")
		if page in ["friend","scout","family","pass_on"]:
			speech.text = I18n.t("local."+Local.role(state.city)+".name")+" · "+speech.text
		if page == "family":
			speech.text += "\n"+I18n.t("local."+Local.role(state.city)+".look")
		if page == "annotate":
			speech.text += "\n"+I18n.t("local."+Local.role(state.city)+".answer")
		if page == "reflect":
			speech.text += "\n"+Journal.field_text("trail."+Travel.Wayside.Help.reflection(state),"body")
		for action in pages[page]:
			var effects: Array = pages[page][action]
			var label := I18n.t("trail.directions" if action.begins_with("ask:") else "trail.act."+action.get_slice(":",0))
			if action.contains(":"):
				var route := db.get_record(action.get_slice(":",1))
				var hazard := Travel.Wayside.Help.weather(route,state.jdn)
				var target: String = effects.back().source
				if action.begins_with("escort:") and effects.any(func(e): return e.get("op")=="flag" and str(e.value).ends_with(".ask")):
					label = I18n.t("trail.double")
				label = I18n.t("city."+target+".name")+" · "+label
				if not hazard.is_empty():
					label += " · "+I18n.t("trail."+hazard)
			for effect in effects:
				if effect.op == "days":
					label += I18n.t("trail.days") % effect.value
			_button(label,"trail_do_"+action,_trail_act.bind(page,action))
	var target := Travel.Wayside.appointment(state)
	if not target.is_empty():
		var post := target == "suju"
		var due := state.jdn + (14 if post else 2) - Travel.Wayside.age(state,"letter" if post else "beans")
		if due >= state.jdn:
			speech.text += "\n"+I18n.t("trail.post" if post else "trail.home") % Road.date(due)
	_button(I18n.t("visit.street"),"street",_painting)
	_fit()
	controls.get_child(0).grab_focus()


func _trail_act(page: String, action: String) -> void:
	var effects := Travel.Wayside.apply_choice(db,state,executor,page,action)
	if effects.is_empty():
		_painting()
		return
	var receipt := ""
	for effect in effects:
		if effect.op == "field_note":
			if effect.get("source","") in Local.PLACES:
				receipt += I18n.t("city."+effect.source+".name")+" · "
				if effects.any(func(e): return e.get("reason")=="weather-scout"):
					receipt += I18n.t("ui.field.trail.ask.body")+"\n"
			receipt += Journal.field_text(effect.id,"body")+"\n"
	changed.emit()
	sound.emit("page")
	_trail(Travel.Wayside.follow(db,state,page),receipt.strip_edges())


func _painting() -> void:
	_clear()
	art.show()
	sketch.hide()
	var city := state.city
	var place: Array = Local.PLACES[city]
	var local := "local." + str(place[0]) + "."
	var stage := Local.status(state,city)
	var actions := Local.options(state)
	var home := Local.active(state)
	var person_name := I18n.t(local+"name")
	var memory := Local.homecoming(state)
	var near := person_name if not memory else I18n.t(local+"object")
	var far := I18n.t("local.look.action") if stage == "new" else I18n.t("local.revisit")
	title.text = I18n.t(db.get_record(city).name) + " · " + person_name
	var intro := I18n.t(local + ("change" if stage in ["kept","late"] else "look"))
	if not _person and stage == "new":
		intro = I18n.t("local.intro")
	if memory and not _person and not _far and _receipt.is_empty():
		intro = I18n.t(local+"home")
	if _person and "answer" in actions:
		intro = ""
	elif _person:
		match stage:
			"new": intro = I18n.t("local.first")
			"look": intro = I18n.t(local+"ask") if home.is_empty() else I18n.t("local.busy")
			"take": intro = I18n.t(local+"ask")
			"answer": intro = I18n.t(local+"answer")
			"lie","miss","mend": intro = I18n.t("local."+stage+".again")
			"kept","late":
				intro = I18n.t("local."+stage+".again")+"\n"+intro
		if "mend" not in actions and stage in ["lie","miss"]:
			intro += "\n" + I18n.t("local.short")
	if not _receipt.is_empty():
		intro = ""
	if _far and _receipt.is_empty() and Travel.Wayside.Help.service_page(state) != "":
		intro += "\n"+I18n.t("trail.hint") % person_name
	if not home.is_empty():
		intro += "\n" + Journal.deadline(state,home)
		if city != home and "answer" in actions:
			intro += "\n" + I18n.t("local."+Local.role(home)+".ask")
		elif city != home and Local.status(state, home) == "answer":
			intro += "\n" + I18n.t("local.carry")
	instruction.text = intro.strip_edges()
	instruction.visible = not instruction.text.is_empty()
	speech.text = _receipt
	var line := Visit.here(state)
	if not line.is_empty() and not _person:
		var label := I18n.t("visit.home") if Local.ORIGINS.has(city) else I18n.t("visit."+line+".title")
		var follow := _button(label,"story_visit",_open_visit.bind(line))
		follow.set_meta("primary_action",true)
		Panels.style_button(follow)
	if not _person:
		_link_buttons()
		var pages := Travel.Wayside.pages(db,state)
		for page in pages:
			if page not in ["pass_on","consult","scout","friend"]:
				_button(I18n.t("trail."+page+".title"),"trail_"+page,_trail.bind(page))
	for i in 2:
		var label := near if i == 0 else far
		var pos := Vector2(place[1+2*i],place[2+2*i]) / 100.0
		var pin := _button(str(i+1),"street"+str(i),_select.bind(i==0),pos)
		pin.tooltip_text = label
		pin.accessibility_name = label
		if i == 0 and memory:
			pin.text = ""
			pin.icon = preload("res://game/ui/keepsakes.gd").picture(city)
			pin.expand_icon = true
			pin.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pin.custom_minimum_size = Vector2(105,90)
		_button(str(i+1)+"  "+label,"place"+str(i),_select.bind(i==0))
	for action: String in actions:
		# A second click on the acceptance receipt must not cancel the errand.
		if not _person or action == "look" or (action == "miss" and not _receipt.is_empty()):
			continue
		var btn := _button(I18n.t("local."+action+".action"),action,_act.bind(action,actions[action]))
		btn.set_meta("primary_action",true)
		Panels.style_button(btn)
	if _person:
		for page in Travel.Wayside.pages(db,state):
			if page in ["pass_on","consult","scout","friend"]:
				_button(I18n.t("trail."+page+".title"),"trail_"+page,_trail.bind(page))
	if not _person and not work.site.is_empty():
		_button(I18n.t("local.site") % work.site,"visit",_enter.bind(false))
	if not _person and db.get_record(city).has("market"):
		_button(I18n.t("ui.market"),"market",_enter.bind(true))
	_fit()
	pins[0 if _person or stage != "new" else 1].grab_focus()
