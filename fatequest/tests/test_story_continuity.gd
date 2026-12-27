extends SceneTree

## One isolated starting state per authored choice. Locations, learned methods
## and stock are fixtures. Resolution, effects and the journal use game code.
## test_voyages and test_threads cover acquisition of the preceding flags.
const Book = preload("res://core/world/notebook.gd")
const View = preload("res://game/ui/journey_notebook.gd")
var db := ContentDb.new()
var conditions := ConditionEvaluator.new(db)
var events := EventMachine.new(db, conditions, EffectExecutor.new())
var rng := Rng.new("continuity")
var failures := 0
var choices := 0
var queued := 0
var payments := []


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func play(page: Dictionary, index: int) -> void:
	var s := WorldState.new()
	var tag := "%s/%d" % [page.id, index]
	var title := View.brief(self, "event", page.id, index)
	check(not title.strip_edges().is_empty() and title.length() <= 10, tag + " notebook title " + title)
	s.seed = tag
	var when: Dictionary = page.get("when", {})
	var action: Dictionary = page.choices[index]
	var needs: Dictionary = action.get("needs", {})
	var ctx := {"year":1292, "month":int(when.get("season", [5])[0])}
	for field in ["mode", "band", "route"]:
		if when.has(field + "s"):
			ctx[field] = when[field + "s"][0]
	s.jdn = GameDate.from_gregorian(ctx.year, ctx.month, 10).jdn
	s.birthdate_jdn = s.jdn - 8766
	s.city = when.get("cities", ["tauris"])[0]
	s.coins = int(action.get("showWhen", {}).get("coins", needs.get("coins", {})).get("max", 1000000))
	if action.get("subject") == "$to":
		s.active_journey = {"destination":"baldacum"}
	for flag in when.get("flags", []):
		s.flags[flag] = true
	if when.has("return_after"):
		s.days_elapsed = int(when.return_after.days)
		s.memory_days[when.return_after.memory] = 0
		s.journey_legs.append({"from":"babylonia-cairus", "to":s.city, "arrival_jdn":s.jdn})
	# Acquire the optional shoal choices through the same actions as a traveller.
	# The generic fixture supplies location and funds, but no pilot, crew or chart.
	if page.id == "ev-kilwa-shoal":
		match action.label:
			"shoal.pole":
				check(Travel.Wayside.act(db,s,events.executor,"sand","ask_pilot"),tag+" pilot")
			"shoal.line":
				var hire := Roster.new(db).hire_effects(db.get_record("npc-ormus-sailor"))
				check(events.executor.execute(s,hire).rejected.is_empty(),tag+" sailor")
			"shoal.chart":
				s.character.archetype_id = "cartographer"
				check(Travel.Wayside.act(db,s,events.executor,"sand","chart"),tag+" chart")
	if needs.has("has_good"):
		s.goods[needs.has_good] = 1
	if needs.has("language"):
		s.languages.append(needs.language)
	s.learned_divinations.assign(needs.get("learned_divination", []))
	for effect in action.get("effects", []):
		if effect.op == "learn_divination":
			ctx.lesson_passed = effect.value
	if not (conditions.evaluate(when, s, ctx) and events.choice_states(page, s, ctx)[index].enabled):
		check(false, tag + " preconditions")
		return
	var date := s.jdn
	var place := s.city
	var balance := s.coins
	var result := events.choose(page, index, s, rng, ctx)
	check(result.resolved and result.rejected.is_empty(), tag + " rejected " + str(result.rejected))
	check(not s.revealed.has("$to"), tag + " unresolved destination")
	if page.id == "ev-road-bazi-counsel" and index == 0:
		check(s.revealed.has("baldacum"), tag + " road reading should reveal its destination")
	var notes := Book.restore(s.notebook, s.jdn)
	check(notes.any(func(n): return n.id == page.id and n.city == place and n.jdn == date and n.choice == index),
		tag + " missing or inaccurate notebook entry")
	for row in notes:
		if row.kind != "event" or row.id != page.id:
			continue
		var delta := s.coins - balance
		check(row.get("coin_delta", 0) == delta, tag + " recorded payment")
		if delta != 0:
			payments.append([row, delta])
		else:
			check(View.payment(row).is_empty(), tag + " spurious payment")
	choices += 1
	for effect in action.get("effects", []):
		if effect.op != "queue_event":
			continue
		queued += 1
		var next := db.get_record(effect.value)
		check(effect.value in s.pending_events and not EventMachine.played(s, effect.value), tag + " queue")
		check(conditions.evaluate(next.get("when"), s, ctx), tag + " wrong follow-up conditions")
		check(events.choice_states(next, s, ctx).any(func(x): return x.enabled), tag + " dead end")


func _init() -> void:
	db.load_all()
	I18n.load_lang("zh")
	DivinationData.bind(db)
	DivinationBootstrap.register_all()
	var pages := db.get_table("events")
	for page in pages:
		if page.id.begins_with("ev-coast-road-") or page.id in [
			"ev-road-fork-tarot", "ev-road-bazi-counsel", "ev-road-geomancy-counsel",
			"ev-road-astrodice-counsel", "ev-road-jiaobei-counsel"]:
			var afloat: bool = page.id in ["ev-road-astrodice-counsel", "ev-road-jiaobei-counsel"] \
				or (page.id.begins_with("ev-coast-road-") and int(page.id.get_slice("-", 3)) >= 6)
			var modes: Array = page.when.get("modes", [])
			check(not modes.is_empty(), page.id + " needs a travel mode")
			for mode in modes:
				check((mode in ["ship", "riverboat"]) == afloat, page.id + " incompatible with " + mode)
		if page.kind == "road" or page.id == "ev-lop-caravanserai":
			var broke := WorldState.new()
			broke.coins = 0
			check(events.choice_states(page, broke).any(func(x): return x.enabled), page.id + " stranded without coins")
		for index in page.choices.size():
			play(page, index)
	check(pages.size() >= 1796 and choices >= 3201 and queued >= 430, "coverage")
	check(payments.size() >= 85, "payment coverage")
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for pair in payments:
			var delta: int = pair[1]
			var verb := ("付出" if delta < 0 else "收到") if lang == "zh" else ("paid" if delta < 0 else "received")
			var expected := verb + " " + Panels.money(absi(delta))
			check(View.payment(pair[0]).contains(expected), pair[0].id + " " + expected)
	print("PAYMENTS decisions=", payments.size(), " languages=2")
	print("CONTINUITY events=", pages.size(), " choices=", choices, " queued=", queued, " failures=", failures)
	quit(int(failures > 0))
