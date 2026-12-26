extends SceneTree

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ", message)
		failures += 1

func _init() -> void:
	var db := ContentDb.new()
	db.load_all()
	var cond := ConditionEvaluator.new(db)
	var machine := EventMachine.new(db, cond, EffectExecutor.new())
	var rng := Rng.new("threads")
	var views := 0
	for page in db.get_table("events"):
		if not page.id.begins_with("ev-thread-") or not page.id.ends_with("-view"):
			continue
		var city: String = page.when.cities[0]
		check(EventMachine.inline_street(page, city), page.id)
		check(not EventMachine.inline_street(page, "elsewhere"), "stale street")
		var changed: Dictionary = page.duplicate(true)
		changed.choices[0].purchase = {"id":"salt", "quantity":1}
		check(not EventMachine.inline_street(changed, city), "paid street")
		changed.choices[0].erase("purchase")
		changed.choices[0].effects[0].value = "elsewhere"
		check(not EventMachine.inline_street(changed, city), "wrong map")
		changed.choices.append(page.choices[0])
		check(not EventMachine.inline_street(changed, city), "new decision")
		views += 1
	check(views == 103, "inline street coverage")
	var traveller := WorldState.new()
	traveller.jdn = 2200000
	var pending := []
	for city in db.get_table("cities"):
		var arrival := db.get_record(city.entryEvent)
		var guest := WorldState.new()
		guest.city = city.id
		guest.jdn = 2200000
		check(machine.choose(arrival, arrival.choices.size() - 1, guest, rng).resolved, arrival.id)
		check(guest.pending_events.size() == 1, arrival.id)
		if not guest.pending_events.is_empty():
			var next := db.get_record(guest.pending_events[0])
			check(next.id in city.sites and cond.evaluate(next.when, guest, {}), next.id)
			check(machine.choose(next, 0, guest, rng, {"event_committed": true}).resolved, next.id)
		var first := "ev-thread-" + String(city.id)
		var last := first + "-return"
		check(first in city.sites and last in city.sites, city.id)
		for id in city.sites:
			if String(id).begins_with("ev-thread-p") and String(id).get_slice("-", 2).length() == 2:
				pending.append(db.get_record(id))
		for option in 2:
			var s := WorldState.new()
			s.jdn = 2200000
			s.city = city.id
			s.seed = "local"
			var end := db.get_record(last)
			check(not cond.evaluate(end.when, s, {}), last)
			check(machine.choose(db.get_record(first), option, s, rng).resolved, first)
			s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
			check(cond.evaluate(end.when, s, {}), last)
			check(machine.prior_response(end, s) == db.get_record(first).choices[option].resultText, last)
			var legacy := s.duplicate_state()
			var prefix := "thread.choice.%s." % city.id
			legacy.flags.erase(prefix + str(option))
			check(machine.prior_response(end, legacy).is_empty(), last + " old save")
			legacy.flags[prefix + "0"] = true
			legacy.flags[prefix + "1"] = true
			check(machine.prior_response(end, legacy).is_empty(), last + " ambiguous")
			check(machine.choose(end, 0, s, rng).resolved, last)
			check(s.once_fired.get(last, false), last)
	var count := pending.size()
	for first in 2:
		for amount in 2:
			var s := WorldState.new()
			s.seed = "oil"
			s.jdn = 2200000
			s.city = "accon"
			var delivery := db.get_record("ev-thread-p0-010")
			var lamp := db.get_record("ev-thread-p0-006")
			check(machine.choose(db.get_record("ev-thread-p0-008"), first, s, rng).resolved, "letter")
			check(machine.choose(db.get_record("ev-thread-p0-009"), 0, s, rng).resolved, "certificate")
			check(not cond.evaluate(delivery.when, s, {}), "cannot deliver before collection")
			s.city = "hierusalem"
			check(machine.choose(lamp, amount, s, rng).resolved, "collect")
			s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
			check(not cond.evaluate(delivery.when, s, {}), "cannot deliver in Jerusalem")
			s.city = "accon"
			var prior := s.coins
			check(machine.choose(delivery, 0, s, rng).resolved and s.coins == prior + 1500, "fare")
			check(s.once_fired.get(delivery.id, false), "no repeat fare")
	check(count == 165, "Expected 165 threads, got %s" % count)
	while not pending.is_empty():
		var start := pending.size()
		for event in pending.duplicate():
			traveller.city = event.when.cities[0]
			if cond.evaluate(event.when, traveller, {}):
				check(machine.choose(event, 0, traveller, rng).resolved, event.id)
				pending.erase(event)
		if pending.size() == start:
			for event in pending:
				check(false, event.id)
			break
	print("THREADS ", count, " failures=", failures)
	quit(1 if failures else 0)
