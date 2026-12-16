extends SceneTree

const RETURN := "ev-alexandria-judge-return"
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func _init() -> void:
	var db := ContentDb.new()
	db.load_all()
	var exec := EffectExecutor.new()
	var machine := EventMachine.new(db, ConditionEvaluator.new(db), exec)
	var rng := Rng.new("gate")
	for choice in [0, 1, 2]:
		var s := WorldState.new()
		s.seed = "gate"
		s.city = "alexandria"
		s.jdn = 2200000
		var gate := db.get_record("ev-alexandria-battuta-a")
		check(machine.choose(gate, choice, s, rng).resolved, "gate")
		var doc := SaveGame.serialize(s, WorldClock.new(s.jdn))
		var old := doc.duplicate(true)
		old.state.erase("memory_days")
		check(SaveGame.deserialize(SaveGame._seal(old)).state.memory_days.is_empty(), "legacy")
		s = SaveGame.deserialize(doc).state
		check(s.memory_days.has("fl-alexandria-books") == (choice == 2), "remember")
		exec.execute(s, [{"reason":"test","op":"days","value":729}, {"reason":"test","op":"goto","value":"babylonia-cairus"}, {"reason":"test","op":"goto","value":"alexandria"}])
		check(machine.pick("entry", s, rng).get("id") != RETURN, "too early")
		exec.execute(s, [{"reason":"test","op":"days","value":1}])
		check(machine.pick("entry", s, rng).get("id") != RETURN, "still in town")
		exec.execute(s, [{"reason":"test","op":"goto","value":"babylonia-cairus"}, {"reason":"test","op":"goto","value":"alexandria"}])
		var ev := machine.pick("entry", s, rng)
		check((ev.get("id") == RETURN) == (choice == 2), "return")
		if ev.get("id") == RETURN:
			for n in [0, 1]:
				var st := SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
				check(machine.choose(ev, n, st, rng).resolved, "reunion")
				check(machine.pick("entry", st, rng).get("id") != RETURN, "only once")
				check(st.revealed.has("babylonia-cairus") == (n == 1), "map")
	print("NARRATIVE_RETURN failures=", failures)
	quit(1 if failures else 0)
