extends RefCounted

## The notebook shares the inventory's focus trap, scrolling and back button.
## Keep translated summaries in the open view only. Reopening a page never
## runs the event or reveals choices the traveller did not take.
const Road = preload("res://game/ui/road_advice.gd")
const Links = preload("res://core/city/story_links.gd")
const Visit = preload("res://core/city/story_visit.gd")
const Neighbours = preload("res://core/city/neighbours.gd")
const Notebook = preload("res://core/world/notebook.gd")
const Trades = preload("res://core/character/trade_stories.gd")
const Guide = preload("res://core/world/journey_guide.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
const FirstFour = preload("res://core/character/first_four.gd")
const Reports = preload("res://game/ui/market_reports.gd")
const PAGE_SIZE := 15


static func _event(main, id: String) -> Dictionary:
	if id.begins_with("ev-mail:"):
		return preload("res://core/narrative/letters.gd").page(id)
	return Trades.page(id, main.state) if id.begins_with(Trades.PREFIX) else main.db.get_record(id)


static func _title(main, kind: String, id: String) -> String:
	if kind == "soundings":
		return I18n.t("ui.soundings." + id)
	var key := str(_event(main, id).get("title", ""))
	if key.is_empty() or not I18n.has(key):
		return ""
	return I18n.t(key).trim_prefix("远行 · ").trim_prefix("Voyage · ")


static func field_text(id: String, part: String) -> String:
	if id.begins_with("companion.npc-"):
		var name_key := "npc."+id.get_slice(".",1)+".name"
		if I18n.has(name_key):
			return I18n.t("craft.join."+part) % I18n.t(name_key)
		return ""
	if id.begins_with("craft.") and Travel.Craft.valid(id):
		return I18n.t("craft.log."+id.get_slice(".",2)+"."+part)
	if id.begins_with("trail.") and Travel.Wayside.Help.valid(id.trim_prefix("trail.")):
		return I18n.t("ui.field.trail."+id.get_slice(".",1)+"."+part)
	if part == "body" and id.begins_with("compare.") and Notebook.valid_field(id):
		return "\n\n".join([I18n.t(id+".0"), I18n.t(id+".1"), I18n.t("ui.field."+id+".body")])
	if id.begins_with("local.") and Notebook.valid_field(id):
		var origin := id.get_slice(".",1)
		var step := id.get_slice(".",2)
		var who := Neighbours.role(origin)
		var prefix := "local." + who + "."
		if part == "title":
			return I18n.t("local." + step + ".title")
		var body := I18n.t(prefix + step) if step in ["look","answer","home"] else I18n.t("local." + step + ".body")
		if step == "take":
			body = I18n.t(prefix + "ask") + "\n" + body
		elif step in ["kept","late"]:
			body += "\n" + I18n.t(prefix + "change")
		return I18n.t("city." + origin + ".name") + " · " + I18n.t(prefix + "name") + "\n" + body
	var key := "ui.field." + id + "." + part
	return I18n.t(key) if I18n.has(key) else ""


static func deadline(s: WorldState, home: String) -> String:
	var left := Neighbours.remaining(s,home)
	var key := "local.deadline" if left >= 0 else "local.overdue"
	return I18n.t(key) % [I18n.t("city." + home + ".name"),absi(left)]


static func brief(main, kind: String, id: String, choice := -1, archive_flags: Variant = null) -> String:
	if kind == "field":
		return field_text(id,"title")
	var key := "ui.notebook.brief."
	match kind:
		"lead": key += "lead." + id.get_slice("-", 2)
		"soundings": key += "soundings." + id
		_: key += id
	# Even an empty set of inherited flags belongs to the predecessor.
	# Choice 1 means different things for Lin An and a public traveller.
	if kind == "event" and id in [FirstFour.DOCK, "ev-voyage-east5-5bc", "ev-voyage-east5-5bd"]:
		var flags: Dictionary = archive_flags if archive_flags is Dictionary else (
			main.state.flags if main.get("state") != null else {})
		if flags.get(FirstFour.UNLOAD, false) or (id == FirstFour.DOCK and choice == 2):
			return I18n.t("ferry.brief" if id == FirstFour.DOCK else "ferry." + id.get_slice("-", 3) + ".brief")
	# A lead or an undated record may have no reliable choice.
	if kind == "event" and id.begins_with("ev-voyage-") and choice in [0, 1]:
		var decision := key + "." + str(choice)
		if I18n.has(decision):
			return I18n.t(decision)
	if I18n.has(key):
		return I18n.t(key)
	var title := _title(main, kind, id)
	if I18n.lang() != "zh" or id.begins_with("ev-mail:"):
		return title
	# A local decision often already is a short account of what happened.
	# Keep whole phrases, never a ten-character cut in the middle of a name.
	var event := _event(main, id)
	if choice >= 0 and choice < event.get("choices", []).size():
		var action := I18n.t(event.choices[choice].label).get_slice("，收 ", 0)
		if action.length() <= 10 and action not in ["回街上去", "继续"] and not action.contains("《"):
			return action
	# Keep the event after a modern place name, e.g. 喀法初见 vs 喀法街谈.
	var alias_start := title.find("（")
	var alias_end := title.find("）")
	if alias_start >= 0 and alias_end > alias_start:
		title = title.left(alias_start) + title.substr(alias_end + 1)
	return title.split(" · ")[-1]


static func notice(main, kind: String, id: String, choice := -1) -> String:
	return I18n.t("ui.notebook.saved") % brief(main, kind, id, choice)


static func payment(row: Dictionary) -> String:
	var delta := int(row.get("coin_delta", 0))
	if delta == 0:
		return ""
	var key := "ui.notebook.paid" if delta < 0 else "ui.notebook.received"
	return I18n.t(key) % Panels.money(absi(delta))


static func receipt(main, id: String, choice: int) -> String:
	var notes := PackedStringArray()
	var entries: Array = main.state.notebook
	for i in range(entries.size() - 1, -1, -1):
		var row: Dictionary = entries[i]
		if row.kind == "event":
			if row.id != id or row.choice != choice:
				return ""
			notes.insert(0, notice(main, "event", id, choice))
			if row.has("coin_delta"):
				notes.insert(0, payment(row))
			return "\n".join(notes)
		if row.kind == "lead" and row.source == id:
			notes.append(notice(main, "lead", row.id))
	return ""


static func award(main) -> String:
	var goal := Guide.goal_for(main.state, main.db)
	if goal.get("type") not in ["network", "reach"] or not goal.has("target"):
		return ""
	if not main.state.flags.get("earned.wish." + goal.type + "." + goal.target, false):
		return ""
	return I18n.t("ui.wish.earned") % [I18n.t("ui.wish.award_" + goal.type), main._city_name(goal.target)]


static func announce(main, text: String, bound := false, unlocked := false) -> void:
	# A second achievement can arrive while the first banner is still visible.
	var previous := main._city_view.get_node_or_null("WishAward") as Control
	if previous:
		main._city_view.remove_child(previous)
		previous.queue_free()
	var banner := PanelContainer.new()
	banner.name = "WishAward"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", Palette.panel_style())
	var label := Panels.label(text, UiScale.body(), Palette.ink())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var column := VBoxContainer.new()
	banner.add_child(column)
	column.add_child(label)
	if unlocked or bound:
		var last := preload("res://core/world/travelogue.gd").chapters(main.state)
		if not last.is_empty():
			column.add_child(Panels.translated_button("craft.read",main._craft.open_book.bind(last.back())))
	if unlocked:
		var desk := Panels.translated_button("ui.desk.save_return", main._save_and_return)
		column.add_child(desk)
	main._city_view.add_child(banner)
	# Place the notice over the illustration, clear of the purse and city actions.
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	banner.offset_right = -24
	banner.offset_left = banner.offset_right - minf(560, main._city_view.size.x * 0.49)
	banner.offset_top = main._city_view._columns.offset_top + main._city_view._head.get_combined_minimum_size().y + 12
	banner.offset_bottom = banner.offset_top
	main.get_tree().create_timer(12.0 if unlocked or bound else 4.0).timeout.connect(banner.queue_free)


static func _summary(main, row: Dictionary) -> String:
	var title := ""
	if row.kind == "quote":
		var item: Dictionary = main.db.get_record(row.id)
		if not item.has("base") or not main.db.get_record(row.source).has("market"):
			return ""
		title = main._city_name(row.source) + " · " + I18n.t(item.name)
		if row.medium != "request" and not row.has("archive"):
			title += " · " + I18n.t("ui.intel.valid" if Market.fresh(row, main.state.jdn) else "ui.intel.expired")
	elif row.kind in ["wish", "achievement"]:
		if not main.db.get_record(row.source).has("coord") or not main.db.get_record(row.city).has("coord"):
			return ""
		if row.kind == "achievement":
			title = I18n.t("ui.wish.award_" + row.id)
		else:
			title = I18n.t("ui.wish." + row.id) % main._city_name(row.source)
	elif row.kind == "route":
		var dest: String = main.travel.other_end(main.db.get_record(row.id), row.source)
		if not dest.is_empty():
			title = main._city_name(row.source) + " → " + main._city_name(dest)
	else:
		title = brief(main, row.kind, row.id, row.choice, row.get("archive_flags"))
	if title.is_empty() or (row.kind == "soundings" and row.id not in Notebook.SOUNDINGS):
		return ""
	var category := str(row.kind)
	if category == "event":
		if row.id.begins_with("ev-voyage-"):
			category = "voyage"
		elif row.id.begins_with(Trades.PREFIX):
			category = "trade"
	var date := I18n.t("ui.notebook.day")
	if row.jdn > 0:
		var day := GameDate.new(row.jdn)
		var d := day.to_gregorian()
		date = "%04d-%02d-%02d" % [d.year, d.month, d.day]
		var culture: String = main.db.get_record(row.city).get("culture", "")
		if not culture.is_empty():
			var local := day.civil(culture)
			if local.day != d.day or local.month != d.month or local.year != d.year:
				date += I18n.t("ui.notebook.local") % [local.year, local.month, local.day]
	var place := I18n.t("ui.notebook.place")
	if not row.city.is_empty() and main.db.get_record(row.city).has("coord"):
		place = main._city_name(row.city)
		if row.source.begins_with("rt-"):
			# Travel.depart has already moved state.city to the destination.
			var route: Dictionary = main.db.get_record(row.source)
			var origin: String = route.get("from", "") if route.get("to") == row.city else route.get("to", "")
			if not origin.is_empty():
				place = main._city_name(origin) + " → " + place
	var kind := I18n.t("ui.notebook." + category)
	var proof := Reports.category(row)
	if not proof.is_empty():
		kind += " · " + I18n.t("ui.intel." + proof)
	return "%s   ·   %s\n%s  ·  %s" % [date, place, kind, title]


static func open(main) -> void:
	var search: LineEdit = main._bag.search
	search.add_theme_stylebox_override("normal", Palette.panel_style(true))
	search.add_theme_stylebox_override("focus", Palette.button_style(Palette.State.FOCUS_RING))
	search.add_theme_font_size_override("font_size", UiScale.ui())
	for color in ["font_color", "caret_color", "clear_button_color", "clear_button_color_pressed"]:
		search.add_theme_color_override(color, Palette.ink())
	search.add_theme_color_override("font_placeholder_color", Palette.ink_soft())
	search.accessibility_name = search.placeholder_text
	var entries := []
	var rows := Notebook.entries(main.state, main.db)
	# Pin the personal destination above the dated entries. A lead or a
	# temporary city bookmark never replaces the original itinerary.
	main._bag.erase("wish")
	var pinned := rows.find_custom(func(row): return row.kind == "wish")
	if pinned >= 0:
		var wish: Dictionary = rows.pop_at(pinned)
		var summary := _summary(main, wish)
		if not summary.is_empty():
			var terms: String = summary + " " + main._goal_text() + " " + I18n.t("ui.track.wish")
			main._bag.wish = {"row":wish, "summary":summary, "search":terms}
	# Volumes are appended at succession. Read newest first without
	# reversing the original array (successors can start in earlier eras).
	var volumes: Array = main.state.legacy.get("volumes", [])
	for i in range(volumes.size() - 1, -1, -1):
		var volume: Variant = volumes[i]
		if volume is Dictionary:
			var inherited := Notebook.restore(volume.get("notebook"))
			inherited.reverse()
			var archive_flags := {}
			if volume.get("personal_actions") is Array:
				for flag in volume.personal_actions:
					if flag is String and flag.begins_with("first."):
						archive_flags[flag] = true
			for note in inherited:
				note["archive_flags"] = archive_flags
				note["first_line"] = FirstFour.line_of(volume.get("predecessor", {}))
				note["archive"] = I18n.t("ui.track.inherited") % main._city_name(volume.get("last_city", ""))
				rows.append(note)
	for row in rows:
		var summary := _summary(main, row)
		if not summary.is_empty():
			if row.has("archive"):
				summary = row.archive + "\n" + summary
			var search_text := summary
			if row.kind == "quote":
				search_text += " " + Reports.report(row)
			if row.kind == "field":
				search_text += " " + field_text(row.id,"body")
			if row.kind in ["event", "lead"]:
				search_text += " " + _title(main, row.kind, row.id)
			entries.append({"row": row, "summary": summary, "search": search_text})
	main._bag["entries"] = entries
	filter_rows(main, search.text)


static func _search_term(query: String) -> String:
	var text := query.strip_edges()
	var parts := text.replace("年", "-").replace("月", "-").trim_suffix("日").replace("/", "-").replace(".", "-").split("-", false)
	if parts.size() not in [2, 3] or not parts[0].is_valid_int():
		return text
	for part in parts:
		if not part.is_valid_int() or part.length() > 4:
			return text
	var date := "%04d-%02d" % [int(parts[0]), int(parts[1])]
	return date + ("-%02d" % int(parts[2]) if parts.size() == 3 else "")


static func filter_rows(main, query: String, start := 0) -> void:
	var list: VBoxContainer = main._bag.list
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var entries: Array = main._bag.get("entries", [])
	var matches := 0
	var needle := _search_term(query)
	var wish: Dictionary = main._bag.get("wish", {})
	if not wish.is_empty() and (needle.is_empty() or wish.search.findn(needle) >= 0):
		_add_entry(main, list, wish, true)
	var order := Market.Freight.active(main.state)
	if not order.is_empty():
		var text := preload("res://game/ui/freight_board.gd").summary(main.db, order)
		if needle.is_empty() or text.findn(needle) >= 0:
			main._note(list, text)
	for item in entries:
		if not needle.is_empty() and item.search.findn(needle) == -1:
			continue
		matches += 1
		if matches <= start:
			continue
		if matches > start + PAGE_SIZE:
			main._action(list, I18n.t("ui.notebook.next"), filter_rows.bind(main, query, start + PAGE_SIZE))
			break
		_add_entry(main, list, item)
	if start > 0:
		var previous: Button = main._action(list, I18n.t("ui.notebook.previous"), filter_rows.bind(main, query, start - PAGE_SIZE))
		list.move_child(previous, 0)
	if matches == 0 and list.get_child_count() == 0:
		main._note(list, I18n.t("ui.notebook.empty" if entries.is_empty() else "ui.notebook.none"))
	(list.get_parent() as ScrollContainer).scroll_vertical = 0


static func _add_entry(main, list: VBoxContainer, item: Dictionary, pinned := false) -> void:
	var details := VBoxContainer.new()
	details.hide()
	var button: Button = main._action(list, item.summary, func():
		if details.get_child_count() == 0:
			_read(main, details, item.row)
		details.visible = not details.visible)
	if pinned:
		button.set_meta("wish", item.row.source)
	else:
		button.set_meta("entry", item.row.id)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.add_child(details)


static func _read(main, details: VBoxContainer, row: Dictionary) -> void:
	var id: String = row.id
	if row.kind == "quote":
		Reports.read(main, details, row)
		return
	if row.kind == "achievement":
		main._note(details, I18n.t("ui.guide.goal_connected" if id == "network" else "ui.guide.goal_arrived") % main._city_name(row.city))
		return
	if row.kind == "wish":
		var target: String = row.source
		main._note(details, I18n.t("ui.wish.intro") % [main._city_name(row.city), main._city_name(target)])
		if row.has("archive"):
			return
		var line := FirstFour.line_of(main.state.character)
		if not line.is_empty():
			main._note(details, I18n.t("first." + line + ".intro"))
			if FirstFour.finished(main.state):
				if line in FirstFour.STARTERS and FirstFour.unlocked():
					main._note(details, I18n.t("first.unlocked"))
				else:
					main._note(details, I18n.t("first.completed") % main._city_name(target))
			else:
				main._note(details, I18n.t("first." + line + ".task"))
				var opening := FirstFour.opening(line)
				var scene := Logbook.pending(main.state, main.db, opening)
				if not Logbook.started(main.state, opening):
					scene = main.db.get_record(opening)
				if not scene.is_empty():
					var task := I18n.t(FirstFour.task_key(scene.id))
					main._note(details, main._city_name(scene.when.cities[0]) + " · " + task)
				if main._reading_checkpoint.is_empty() and CityLife.blocked_reason(main.state).is_empty():
					main._action(details, I18n.t("first.follow"), main._track.bind("wish", target))
				return
		var earned := award(main)
		if not earned.is_empty():
			main._note(details, earned)
			return
		if id == "network":
			if target in main.state.visited:
				main._note(details, I18n.t("ui.wish.pending") % main._city_name(target))
			main._note(details, I18n.t("ui.wish.contact") % main._city_name(target))
		if main.state.pursuit.get("kind") == "wish":
			main._note(details, I18n.t("ui.wish.current"))
		elif main._reading_checkpoint.is_empty() and CityLife.blocked_reason(main.state).is_empty() and Guide.valid(main.state, main.db, "wish", target):
			var follow: Button = main._action(details, I18n.t("ui.track.wish"), main._track.bind("wish", target))
			follow.set_meta("track_wish", target)
		return
	if row.kind == "route":
		var dest: String = main.travel.other_end(main.db.get_record(id), row.source)
		main._note(details, I18n.t("ui.track.directions") % [main._city_name(row.source), main._city_name(dest)])
		if not row.has("archive") and Guide.valid(main.state, main.db, "city", dest):
			main._action(details, I18n.t("ui.track.track") % main._city_name(dest), main._track.bind("city", dest))
		return
	if row.kind == "field":
		if id in ["visit.coast9.watch","visit.coast9.chase"] and not row.get("source","").is_empty():
			var member: Dictionary = main.db.get_record(row.source)
			if member.has("roles"):
				main._note(details,I18n.t(member.name))
		main._note(details, field_text(id,"body"))
		if id.begins_with("trail.") and Travel.Wayside.Help.valid(id.trim_prefix("trail.")) and row.get("source","") in Neighbours.PLACES:
			main._note(details,main._city_name(row.city)+" → "+main._city_name(row.source))
		if id in ["trail.beans","trail.letter","trail.reply"] and not row.has("archive"):
			var meeting := Travel.Wayside.appointment(main.state)
			if not meeting.is_empty():
				main._note(details,Road.appointment(main.state))
				if Travel.Wayside.remaining(main.state)<0:
					meeting = "caiju"
				if meeting != main.state.city and main._reading_checkpoint.is_empty() and Guide.valid(main.state,main.db,"city",meeting):
					main._action(details,I18n.t("ui.track.track") % main._city_name(meeting),main._track.bind("city",meeting))
		if id == "trail.bequeath" and row.has("archive") and main._reading_checkpoint.is_empty() and Guide.valid(main.state,main.db,"city",row.city):
			main._action(details,I18n.t("ui.track.track") % main._city_name(row.city),main._track.bind("city",row.city))
		if row.has("coin_delta"):
			main._note(details,payment(row))
		var section := id.get_slice(".", 0)
		if section == "link":
			var case_id := id.get_slice(".",1)
			if not Links.valid(id):
				return
			if not id.ends_with(".carry") and row.get("source","") in Neighbours.ORIGINS:
				var next: String = Neighbours.ORIGINS[row.source]
				main._note(details,I18n.t("link.tip."+next))
				if not row.has("archive") and main._reading_checkpoint.is_empty() and not Logbook.started(main.state,"ev-voyage-"+next+"-1"):
					_follow_link(main,details,next)
			elif id.ends_with(".carry") and row.get("source","") in Links.places(case_id):
				var city: String = row.source
				main._note(details,I18n.t("link.sent") % main._city_name(city))
				if not row.has("archive") and main._reading_checkpoint.is_empty() and Links.destination(main.state,case_id) == city:
					main._note(details,I18n.t("link.destination") % main._city_name(city))
					if city != main.state.city and Guide.valid(main.state,main.db,"city",city):
						main._action(details,I18n.t("ui.track.track") % main._city_name(city),main._track.bind("city",city))
			return
		if section in ["work","visit"] and not row.has("archive"):
			var line := id.get_slice(".",1)
			if section == "visit" and main._reading_checkpoint.is_empty() and line in Visit.TOWNS:
				_link_hints(main,details,line)
			var dest := Visit.destination(main.state,line)
			if dest.is_empty():
				return
			var target: String = main._city_name(dest)
			var result := Visit.outcome(main.state,line)
			if result in ["unsold","expired"]:
				main._note(details,I18n.t("visit.coast1.missed") if result == "expired" else field_text("visit.coast1.unsold","body"))
			if dest == Visit.TOWNS[line]:
				main._note(details,I18n.t("visit.find") % [target,I18n.t("visit."+line+".title")])
				if result == "sample":
					var start: int = main.state.jdn - Visit.age(main.state)
					main._note(details,I18n.t("visit.coast1.dates") % [Road.date(start+Visit.READY),Road.date(start+Visit.LAST)])
			else:
				main._note(details,I18n.t("visit."+("deliver" if dest=="genoa" else "later")) % target)
			if dest != main.state.city and main._reading_checkpoint.is_empty() and Guide.valid(main.state,main.db,"city",dest):
				main._action(details,I18n.t("ui.track.track") % target,main._track.bind("city",dest))
			return
		if section == "local" and not row.has("archive"):
			var home := id.get_slice(".",1)
			if home == Neighbours.active(main.state) and id.get_slice(".",2) in ["take","answer"]:
				main._note(details,deadline(main.state,home))
				if Neighbours.status(main.state,home) == "answer" and main.state.city != home:
					main._note(details,I18n.t("local.carry"))
					if main._reading_checkpoint.is_empty() and Guide.valid(main.state,main.db,"city",home):
						main._action(details,I18n.t("ui.track.track") % main._city_name(home),main._track.bind("city",home))
			return
		if section == "handoff" and not row.has("archive"):
			var line := id.get_slice(".", 1)
			var handoff = main.FieldDesk.VIEWS.handoff
			if not handoff.Case.destination(main.state, line).is_empty():
				handoff.follow(main, details, line)
				return
			if line not in handoff.Case.local(main.state):
				return
		if id in ["journey.echo", "journey.sailing", "port.crate"] and main.state.city == row.city:
			section = "crew"
		if not row.has("archive") and section in main.FieldDesk.sections(main.state) and main._reading_checkpoint.is_empty():
			main._action(details, I18n.t("ui.field.tab." + section), main._open_field.bind(section))
		return
	if row.kind == "soundings":
		main._note(details, I18n.t("ui.soundings.title") + "\n" + I18n.t("ui.soundings." + id + ".result"))
		return
	var event := _event(main, id)
	if row.kind == "lead":
		var dest: String = main._city_name(event.when.cities[0])
		if row.source in ["person", "record"]:
			var key := "ui.track.read" if row.source == "record" else "ui.track.heard"
			main._note(details, I18n.t(key) % [main._city_name(row.city), dest])
		else:
			var source := I18n.t("ui.soundings.title") if row.source == "soundings" else brief(main, "event", row.source)
			if not source.is_empty():
				main._note(details, I18n.t("ui.notebook.source") % source)
			main._note(details, I18n.t("ui.notebook.toward") % dest)
		main._note(details, I18n.t("ui.track.clue." + id.get_slice("-", 2)))
	else:
		var line: String = row.get("first_line", FirstFour.line_of(main.state.character))
		event = FirstFour.page(event, line, row.get("archive_flags", main.state.flags))
		if not str(event.get("personal", "")).is_empty():
			main._note(details, I18n.t(event.personal))
		if event.has("body"):
			main._note(details, I18n.t(event.body))
		if row.choice >= 0 and row.choice < event.choices.size():
			var chosen: Dictionary = event.choices[row.choice]
			main._note(details, I18n.t("ui.notebook.choice") % I18n.t(chosen.label))
			for key in ["resultText", "next"]:
				if not str(chosen.get(key, "")).is_empty():
					main._note(details, I18n.t(chosen[key]))
			if row.has("coin_delta"):
				main._note(details, payment(row))
	if row.has("archive") or not id.begins_with("ev-voyage-") or not CityLife.blocked_reason(main.state).is_empty():
		return
	var opening := Logbook.first_id(event)
	var kind := "lead" if Guide.valid(main.state, main.db, "lead", opening) else "voyage"
	if Guide.valid(main.state, main.db, kind, opening):
		var target := event if kind == "lead" else Logbook.pending(main.state, main.db, opening)
		var city: String = main._city_name(target.when.cities[0])
		if main.state.pursuit.get("id") == opening:
			main._note(details, I18n.t("ui.track.current") + " · " + city)
		else:
			var track: Button = main._action(details, I18n.t("ui.track.track") % city, main._track.bind(kind, opening))
			track.set_meta("opening", opening)


static func _link_hints(main, details: VBoxContainer, line: String) -> void:
	var s: WorldState = main.state
	if Visit.first(s,line,Visit.ENDS[line]).is_empty():
		return
	for id in Links.CASES:
		var pair: Array = Links.CASES[id]
		if line not in pair or Links.done(s,id) or not Links.destination(s,id).is_empty():
			continue
		var towns := Links.places(id)
		if pair[1] == "local":
			if Visit.destination(s,line).is_empty():
				if Neighbours.marked(s,towns[0],"look"):
					main._note(details,I18n.t("link.ready") % [main._city_name(towns[0]),I18n.t("link."+id+".title")])
				else:
					main._note(details,I18n.t("link.local") % main._city_name(towns[0]))
		elif not Links.host(s,id).is_empty():
			var city := Links.host(s,id)
			main._note(details,I18n.t("link.ready") % [main._city_name(city),I18n.t("link."+id+".title")])
			if Guide.valid(s,main.db,"city",city):
				main._action(details,I18n.t("ui.track.track") % main._city_name(city),main._track.bind("city",city))
		elif not Links.sources(s,id).is_empty():
			main._note(details,I18n.t("link.pair") % [main._city_name(towns[0]),main._city_name(towns[1]),I18n.t("link."+id+".title")])
	var next := Links.suggestion(s,line)
	if not next.is_empty() and (not Visit.branch(s,next).is_empty() or Guide.valid(s,main.db,"city",Neighbours.ORIGINS.find_key(next))):
		_follow_link(main,details,next)


static func _follow_link(main, details: VBoxContainer, next: String) -> void:
	var s: WorldState = main.state
	var target: String = Visit.TOWNS[next]
	if Visit.branch(s,next).is_empty():
		var home: String = Neighbours.ORIGINS.find_key(next)
		var opening := _title(main,"event","ev-voyage-"+next+"-1")
		main._note(details,I18n.t("link.follow") % [main._city_name(home),opening,main._city_name(target)])
		target = home
	else:
		main._note(details,I18n.t("link.resume") % [main._city_name(target),I18n.t("visit."+next+".title")])
	if target != s.city and Guide.valid(s,main.db,"city",target):
		main._action(details,I18n.t("ui.track.track") % main._city_name(target),main._track.bind("city",target))
