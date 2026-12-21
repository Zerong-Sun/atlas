extends SceneTree

## Controlled first-choice journeys. Isolate incidental encounters, but click
## actual road buttons and commit real fare, season, work and enquiry effects.
## Generate docs/qa/exploration_matrix.csv from lines prefixed "CSV " on PASS.
const Guide = preload("res://core/world/journey_guide.gd")
const Book = preload("res://core/world/voyage_log.gd")
const SEED := "matrix"
# Independent first preferences from docs/VOYAGE_HANDOFFS.md, sections A/B/C.
const EXPECTED := {
	"coast8":"south3", "coast4":"west1", "west5":"west4", "coast1":"coast4",
	"coast3":"coast6", "east1":"east4", "south4":"coast7",
	"east5":"east6", "coast7":"coast8", "inner5":"inner6", "inner6":"inner7",
	"coast2":"coast1", "south1":"south2", "coast11":"south3", "south3":"south4",
	"west1":"west2", "west3":"west5", "inner2":"inner3",
	"coast5":"coast6", "coast6":"west1", "coast9":"south3", "coast10":"inner4",
	"coast12":"inner2", "east2":"east1", "east3":"east4", "east4":"east5",
	"east6":"south1", "south2":"south3", "south5":"west2", "west2":"west3",
	"west4":"west5", "west6":"inner1", "inner1":"inner2", "inner3":"inner5",
	"inner4":"inner5", "inner7":"east1",
}

# Intercept only the transition to the full-screen confirmation/dialog.
# Keep the actual signal bindings, button gating and action handlers.
class RoadPanel extends "res://game/screens/main.gd":
	var picked := ""
	func _on_depart(route: Dictionary, mode: String) -> void:
		picked = route.id + "/" + mode
	func _on_site_chosen(event_id: String) -> void:
		picked = event_id
	func _refresh_hud() -> void:
		pass
	func _autosave() -> void:
		pass
	func _say(_line: String) -> void:
		pass


var db := ContentDb.new()
var cond := ConditionEvaluator.new(db)
var exec := EffectExecutor.new()
var machine := EventMachine.new(db, cond, exec)
var travel := Travel.new(db, exec, cond)
var rng := Rng.new(SEED)
var panel := RoadPanel.new()
var failures := 0
var groups := {}
var cases := {}
var indirect := 0
var seen := {}
var graph := {}


func require(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func fresh(city: String) -> WorldState:
	var s := WorldState.new()
	s.seed = SEED
	s.coins = 1000000
	s.jdn = GameDate.from_gregorian(1292, 5, 1).jdn
	s.city = city
	for road in travel.routes_from(city):
		s.revealed[road.id] = 1
	return s


func reload_state(s: WorldState) -> WorldState:
	return SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state


func move(s: WorldState, road: Dictionary, mode := "") -> bool:
	if mode.is_empty():
		var work := travel.preparation_days(road, s)
		if work > 0:
			exec.execute(s, [{"op":"day_work","value":CityLife.day_quote(s,work),"reason":"season"}])
		for m in road.modes:
			if travel.availability(road, s, WorldClock.new(s.jdn).month(), m).ok:
				mode = m
				break
	var dest := travel.other_end(road, s.city)
	var balance := s.coins
	var trip := travel.depart(road, mode, s, rng)
	if not trip.ok or s.city != dest or s.coins != balance - trip.cost:
		return false
	s.pending_events.clear()
	exec.execute(s, [{"op":"end_journey","value":true,"reason":"controlled"}])
	return true


# Only fixture setup may use the complete graph. Audits below never supply a route.
func visit(s: WorldState, city: String) -> void:
	if city == s.city:
		return
	for road in Guide.Routes.shortest(travel, graph, s.city, city):
		require(move(s, road), "fixture " + road.id)
	require(s.city == city, "fixture arrival " + city)


func step(s: WorldState) -> Dictionary:
	return Guide.next_step(s, db.get_record(s.city), db, cond, travel, {}, WorldClock.new(s.jdn).month())


func click(s: WorldState, hint: Dictionary) -> bool:
	panel.state = s
	panel.clock = WorldClock.new(s.jdn)
	panel.picked = ""
	panel._show_roads()
	var button: Button
	for b in panel._panel.get_children():
		if not b is Button or b.disabled or not b.visible or b.pressed.get_connections().is_empty():
			continue
		match hint.kind:
			"depart":
				if b.get_meta("route_id","") == hint.route and b.get_meta("mode","") == hint.mode:
					button = b
			"prepare":
				if b.get_meta("day_work","") == hint.route:
					button = b
			"ask", "explore":
				if b.text == I18n.t("ui.track.action"):
					button = b
	if button != null:
		button.pressed.emit()
	var clicked := button != null
	for b in panel._panel.get_children():
		b.free()
	return clicked


func track(s: WorldState, kind: String, id: String) -> void:
	require(Guide.valid(s, db, kind, id), "invalid " + kind + "/" + id)
	exec.execute(s, [Book.bookmark(kind, id)])


func follow(s: WorldState, expected: Dictionary, trace: Array, handoff: bool) -> bool:
	var history := []
	var opening := Book.first_id(expected)
	var target: String = expected.when.cities[0]
	for i in 24:
		var hint := step(s)
		var key := [s.city, hint.kind, hint.get("target",""), s.revealed.size(), hint.get("reasons",[])]
		if key in history:
			trace.append("loop@" + s.city)
			return false
		history.append(key)
		if hint.get("opening") != opening or s.once_fired.get(expected.id, false):
			return false
		# The Sofala invitation first sends us to compare soundings on Kilwa.
		var stop := "kilwa" if handoff and s.city == "sofala" else target
		if hint.get("target") != stop:
			return false
		var before := s.coins
		var date := s.jdn
		var link := Guide.Routes.directions(travel, s, target) if hint.kind == "ask" else {}
		if not click(s, hint):
			trace.append("missing-button@" + s.city)
			return false
		match hint.kind:
			"explore":
				trace.append("open:" + panel.picked)
				return hint.site == expected.id and panel.picked == expected.id \
					and expected.id in db.get_record(s.city).sites and machine.choose(expected, 0, s, rng).resolved
			"ask":
				trace.append("learn:" + str(link.get("road","")))
				if link.is_empty() or not travel.is_route_known(db.get_record(link.road), s):
					return false
			"prepare":
				trace.append("work:%dd+%d" % [s.jdn - date, s.coins - before])
				if s.jdn <= date or s.coins <= before or travel.preparation_days(db.get_record(hint.route),s) > 0:
					return false
			"depart":
				if panel.picked != hint.route + "/" + hint.mode or not move(s, db.get_record(hint.route), hint.mode):
					return false
				trace.append("%s:%s-%d" % [s.city, hint.mode, before - s.coins])
				if s.city != hint.destination:
					return false
				# Accept the rumour for navigation only, after testing the first
				# untracked recommendation. The story must still be unopened.
				if handoff:
					track(s, "lead", opening)
					handoff = false
			_:
				return false
	return false


func report(s: WorldState, scenario: String, label: String, expected: Dictionary, exclude := "") -> void:
	var id := scenario + "/" + label
	require(not seen.has(id), "duplicate " + id)
	seen[id] = true
	cases[scenario] = cases.get(scenario, 0) + 1
	var hint := step(s)
	var group: String = scenario + "/" + hint.kind
	groups[group] = groups.get(group, 0) + 1
	var date := GameDate.new(s.jdn).to_gregorian()
	var trace := []
	var ok := false
	if exclude.is_empty():
		ok = follow(s.duplicate_state(), expected, trace, scenario == "end")
	else:
		# Exhausted handoff. The spent opening must not be revived by the
		# earlier ending. The replacement is allowed to be a local site.
		var copy := s.duplicate_state()
		ok = hint.get("opening") != exclude and hint.get("site") != exclude and click(copy, hint)
		trace.append("exclude:" + exclude + "/button:" + panel.picked)
		if ok and hint.kind == "explore":
			ok = panel.picked == hint.site and machine.choose(db.get_record(hint.site), 0, copy, rng).resolved
		elif ok and hint.kind == "depart":
			ok = panel.picked == hint.route + "/" + hint.mode and move(copy, db.get_record(hint.route), hint.mode)
	require(ok, id + " trace=" + str(trace) + " expected=" + str(expected.get("id","")) + " hint=" + str(hint.get("opening","")))
	print("CSV ", ",".join([scenario, label, s.seed, "%04d-%02d-%02d" % [date.year,date.month,date.day],
		s.city, str(s.coins), str(expected.get("id","")), hint.kind, hint.get("opening",""),
		hint.get("target",""), hint.get("destination",hint.get("site","")), hint.get("mode",""),
		" > ".join(trace), "PASS" if ok else "FAIL"]))


func same_city(before: WorldState, finale: Dictionary, opening: Dictionary) -> void:
	# Accept the new story BEFORE submitting the previous finale.
	var started := before.duplicate_state()
	require(machine.choose(opening, 0, started, rng).resolved, opening.id)
	var finished := started.duplicate_state()
	var pending := Book.pending(started, db, opening.id)
	require(machine.choose(finale, 0, started, rng).resolved, finale.id)
	report(reload_state(started), "active", finale.id, pending)
	for i in 4:
		var next := Book.pending(finished, db, opening.id)
		visit(finished, next.when.cities[0])
		require(machine.choose(next, 0, finished, rng).resolved, next.id)
	require(finished.pursuit.id == Book.first_id(finale), "other ending changed bookmark " + finale.id)
	visit(finished, before.city)
	require(machine.choose(finale, 0, finished, rng).resolved, finale.id)
	report(reload_state(finished), "spent", finale.id, {}, opening.id)


func journeys() -> void:
	for start in db.get_table("events"):
		if not start.id.begins_with("ev-voyage-") or not start.id.ends_with("-1"):
			continue
		var s := fresh(start.when.cities[0])
		var scene: Dictionary = start
		for i in 5:
			var before := s.duplicate_state()
			require(machine.choose(scene, 0, s, rng).resolved, scene.id)
			if i == 4:
				var line: String = EXPECTED[str(start.id).get_slice("-",2)]
				var opening := db.get_record("ev-voyage-%s-1" % line)
				require(s.leads.get(opening.id, {}).has(s.city), "missing source " + scene.id)
				report(reload_state(s), "end", scene.id, opening)
				if opening.when.cities[0] == s.city:
					same_city(before, scene, opening)
				break
			var next := Book.pending(s, db, start.id)
			var target: String = next.when.cities[0]
			var direct := {}
			for road in travel.routes_from(s.city):
				var city := travel.other_end(road, s.city)
				if city == target:
					direct = road
					continue
				if not travel.routes_from(city).any(func(r): return travel.other_end(r, city) == target):
					indirect += 1
				var side := s.duplicate_state()
				var label := str(scene.id) + "/" + city
				require(move(side, road), label + " detour")
				report(side, "detour", label, next)
			require(move(s, direct), scene.id + " direct")
			scene = next


func hubs() -> void:
	for hub in [["aden","coast12","south4","coast7"], ["ormus","coast12","inner1","inner2"],
			["cambaluc","east2","inner7","east1"]]:
		var s := fresh(hub[0])
		var scenes := []
		for line in hub.slice(1):
			var scene := db.get_record("ev-voyage-%s-1" % line)
			for i in 5:
				if scene.is_empty() or scene.when.cities[0] == hub[0]:
					break
				visit(s, scene.when.cities[0])
				require(machine.choose(scene, 0, s, rng).resolved, scene.id)
				scene = Book.pending(s, db, Book.first_id(scene))
			if scene.is_empty() or scene.when.cities[0] != hub[0]:
				require(false, "absent hub " + hub[0] + " in " + line)
				return
			scenes.append(scene)
		visit(s, hub[0])
		for order in [[0,1],[1,0]]:
			var copy := s.duplicate_state()
			var third: Dictionary = scenes[2]
			if hub[0] == "aden":
				require(machine.choose(third, 0, copy, rng).resolved, third.id)
				third = Book.pending(copy, db, third.id)
			track(copy, "voyage", Book.first_id(third))
			for index in order:
				require(machine.choose(scenes[index], 0, copy, rng).resolved, scenes[index].id)
				copy = reload_state(copy)
				require(copy.pursuit.id == Book.first_id(third), "hub switched " + hub[0])
			report(copy, "hub", hub[0] + "/" + str(order[0]), third)


func _init() -> void:
	db.load_all()
	I18n.load_lang("zh")
	panel.db = db
	panel.conditions = cond
	panel.executor = exec
	panel.travel = travel
	panel._city_view = Control.new()
	panel._panel = VBoxContainer.new()
	graph = Guide.Routes.graph(travel, WorldState.new(), false)
	print("CSV scenario,case,seed,date,city,balance_fen,expected_scene,action,opening,target,first_stop_or_site,mode,execution_fen,result")
	journeys()
	hubs()
	require(cases == {"detour":438,"end":36,"active":11,"spent":11,"hub":6}, "case counts " + str(cases))
	require(indirect == 268, "indirect detours " + str(indirect))
	print("MATRIX cases=",cases," indirect=",indirect," groups=",groups," failures=",failures)
	panel._panel.free()
	panel._city_view.free()
	panel.free()
	quit(int(failures > 0))
