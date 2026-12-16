extends SceneTree

var failures := 0

func check(ok: bool, msg: String) -> void:
	if not ok:
		printerr("FAIL ", msg)
		failures += 1

func _init() -> void:
	var db := ContentDb.new()
	db.load_all()
	DivinationData.bind(db)
	DivinationBootstrap.register_all()
	var exec := EffectExecutor.new()
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), exec)
	var rng := Rng.new("pilots")
	var count := 0
	for ev in db.get_table("events"):
		var id := String(ev.id)
		var city := id.get_slice("-", 1)
		if city not in ["tauris", "alexandria", "zayton", "kinsay", "cambaluc",
				"baldacum", "samarcanda", "ormus", "cascar", "lop"] \
				and id not in ["ev-road-08", "ev-road-22", "ev-road-desert-voices"]:
			continue
		for i in ev.choices.size():
			var s := WorldState.new()
			s.city = id.split("-")[1]
			s.jdn = 2200000
			s.coins = 100000
			s.languages.assign(["persian", "chinese"])
			s.cargo_slots = 20
			var c: Dictionary = ev.choices[i]
			if c.has("divination"):
				s.learned_divinations.append(c.divination)
			if c.get("needs", {}).get("coins", {}).has("max") or c.get("showWhen", {}).get("coins", {}).has("max"):
				s.coins = 1500
			var ctx := {"event_committed":true}
			for fx in c.get("effects", []):
				if fx.op == "learn_divination":
					ctx.lesson_passed = fx.value
			var res := machine.choose(ev, i, s, rng, ctx)
			check(res.resolved and res.rejected.is_empty(), "%s %d %s" % [id, i, res.rejected])
			count += 1

	# Play the promise through both ports. No forced eligibility here.
	var promise := db.get_record("ev-alexandria-battuta-b")
	var visit := db.get_record("ev-zayton-greeting")
	var home := db.get_record("ev-alexandria-greeting-home")
	for i in [0, 1, 2]:
		var s := WorldState.new()
		s.city = "alexandria"
		s.jdn = 2200000
		s.seed = "promise"
		check(machine.choose(promise, i, s, rng).resolved, "promise")
		exec.execute(s, [{"op":"goto","value":"zayton","reason":"test"}])
		check((visit in machine.candidates("site", s)) == (i == 0), "only promise unlocks")
		if i == 0:
			for j in [0, 1]:
				var st := SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
				check(machine.choose(visit, j, st, rng).resolved, "greeting")
				check(visit not in machine.candidates("site", st), "already delivered")
				exec.execute(st, [{"op":"goto","value":"alexandria","reason":"test"}])
				check((home in machine.candidates("site", st)) == (j == 0), "reply")
				if j == 0:
					check(machine.choose(home, 0, st, rng).resolved, "delivered reply")
					check(home not in machine.candidates("site", st), "only once")
	print("PILOT CHOICES ", count, " failures=", failures)
	quit(1 if failures else 0)
