extends "res://game/ui/story_visit.gd"

const Links = preload("res://core/city/story_links.gd")
const Pages = preload("res://game/ui/journey_notebook.gd")


func _link_buttons() -> void:
	for id in Links.available(state):
		var name_key: String = "link."+id+".title"
		var label := I18n.t(name_key)
		if Links.phase(state,id) == "arrive":
			label = I18n.t("link.hand") % label
		_button(label,"link_"+id,_link_page.bind(id))


func _link_page(id: String) -> void:
	var stage := Links.phase(state,id)
	if stage.is_empty():
		return
	_clear()
	instruction.show()
	var prefix := "link."+id+"."
	title.text = I18n.t(prefix+"title")
	instruction.text = I18n.t(prefix+"intro")
	match stage:
		"read","test":
			var sources := Links.sources(state,id)
			var lines := PackedStringArray()
			for i in 2:
				var step := "left" if i == 0 else "right"
				var read_it := Links.seen(state,id,step)
				var label := I18n.t(prefix+"local") if sources[i].begins_with("local.") else Pages.field_text(sources[i],"title")
				var number := str(i+1)
				if read_it:
					lines.append(number+"  "+Pages.field_text(sources[i],"body"))
				if stage == "read":
					var callback := _link_act.bind(id,step)
					var tag := "✓" if read_it else number
					var pin := _button(tag,"page_"+step,callback,Vector2(.24+.52*i,.78))
					var line: String = Links.CASES[id][i]
					if line != "local":
						pin.icon = preload("res://game/ui/keepsakes.gd").picture(Visit.Local.ORIGINS.find_key(line))
					else:
						pin.icon = art.texture
					pin.expand_icon = true
					pin.custom_minimum_size = Vector2(114,75)
					pin.tooltip_text = label
					pin.accessibility_name = label
					pin.disabled = read_it
					_button(tag+"  "+label,"link_"+step,callback).disabled = read_it
			speech.text = "\n\n".join(lines)
			if stage == "read":
				instruction.text += "\n"+I18n.t("link.compare")
			else:
				for pick in Links.PICKS:
					_button(I18n.t(prefix+pick),"link_"+pick,_link_act.bind(id,pick))
		"choose":
			instruction.text = I18n.t(prefix+"solved")
			var city := I18n.t(db.get_record(Links.other(state,id)).name)
			_button(I18n.t("link.keep"),"link_keep",_link_confirm.bind(id,"keep"))
			_button(I18n.t("link.carry") % city,"link_carry",_link_confirm.bind(id,"carry"))
		"arrive":
			instruction.text = Pages.field_text("link."+id+".carry","body")
			_button(I18n.t("link.hand") % title.text,"link_arrive",_link_act.bind(id,"arrive"))
	_footer()


func _link_confirm(id: String, action: String) -> void:
	_clear()
	var city := I18n.t(db.get_record(Links.other(state,id)).name)
	instruction.text = I18n.t("link.keep") if action == "keep" else I18n.t("link.carry") % city
	_button(I18n.t("visit.rethink"),"rethink",_link_page.bind(id))
	_button(I18n.t("visit.confirm"),"link_confirm",_link_act.bind(id,action))
	_footer()


func _link_act(id: String, action: String) -> void:
	var stage := Links.phase(state,id)
	if not Links.act(state,executor,id,action):
		if stage == "test" and action in Links.PICKS:
			_link_page(id)
			_say(I18n.t("link."+id+".retry")+"\n\n"+speech.text)
		return
	changed.emit()
	sound.emit("page")
	if stage in ["read","test"]:
		_link_page(id)
		return
	_clear()
	var note := "link."+id+"."+action
	title.text = Pages.field_text(note,"title")
	instruction.text = Pages.field_text(note,"body")
	_say(I18n.t("ui.notebook.saved") % title.text)
	if action == "carry":
		speech.text += "\n"+I18n.t("link.destination") % I18n.t(db.get_record(Links.destination(state,id)).name)
	else:
		speech.text += "\n"+I18n.t("link.trust") % (1 if action == "keep" else 2)
		var source: String = state.notebook.back().source
		if source in Visit.Local.ORIGINS:
			instruction.text += "\n\n"+I18n.t("link.tip."+Visit.Local.ORIGINS[source])
	_footer()
