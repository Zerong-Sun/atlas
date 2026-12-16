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
	var rng := Rng.new("supplement")
	var visited := {}
	for city in db.get_table("cities"):
		for option in 2:
			var s := WorldState.new()
			s.seed = "supplement"
			s.city = city.id
			s.jdn = 2200000
			var first := true
			for id in city.sites:
				if not String(id).begins_with("ev-leaf-"):
					continue
				var e := db.get_record(id)
				var fresh := WorldState.new()
				fresh.city = city.id
				fresh.jdn = s.jdn
				check(cond.evaluate(e.when, fresh, {}) == first, id + " initial gate")
				first = false
				check(e.when.cities == [city.id] and e.choices.size() == 2, id)
				check(cond.evaluate(e.when, s, {}), id + " unlocked")
				check(machine.choose(e, option, s, rng).resolved, id + " play")
				s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
				var flag := String(id).replace("ev-", "fl-")
				check(s.flags.has(flag) and s.flags.has(flag + "-" + str(option)), id + " persisted")
				check(not s.flags.has(flag + "-" + str(1 - option)), id + " exclusive")
				check(s.once_fired.has(id), id + " once")
				check(not machine.choose(e, 1 - option, s, rng).resolved, id + " replay")
				visited[id] = visited.get(id, 0) + 1
	for event in db.get_table("events"):
		if String(event.id).begins_with("ev-leaf-"):
			check(visited.get(event.id, 0) == 2, event.id + " detached")
	check(not visited.is_empty(), "missing supplement")
	print("supplement ", visited.size(), " scenes, both paths, failures ", failures)
	quit(1 if failures else 0)
