extends RefCounted

## Optional work within a voyage page. A visit never resolves the underlying
## decision. Keep the proof separate from the later, branch-specific use.
const Sheets = preload("res://core/narrative/field_sheets.gd")
const PAIRS = Sheets.PAIRS
const LINES = preload("res://core/character/first_four.gd").STARTERS


static func entry(db: ContentDb, state: WorldState, event_id: String) -> Dictionary:
	if not event_id.begins_with("ev-voyage-") or not CityLife.blocked_reason(state).is_empty():
		return {}
	var line := event_id.get_slice("-", 2)
	var step := event_id.get_slice("-", 3)
	if event_id.get_slice_count("-") != 4 or line not in LINES or step not in ["1", "2a", "2b"]:
		return {}
	var ev := db.get_record(event_id)
	if ev.is_empty() or EventMachine.played(state, event_id) or not ConditionEvaluator.new(db).evaluate(ev.when, state):
		return {}
	var prefix := "work." + line + "."
	var local := step != "1" and not state.flags.has("field." + prefix + "proof")
	if step != "1":
		var other_use := "used_b" if step == "2a" else "used_a"
		if state.flags.has("field." + prefix + other_use):
			return {}
		if local:
			if state.flags.has("field." + prefix + "used_" + step.right(1)):
				return {}
			return {"id":event_id, "line":line, "first":false, "local":true,
				"note":prefix+"local", "done":state.flags.has("field."+prefix+"local"), "prefix":prefix}
	var note := prefix + ("proof" if step == "1" else "used_" + step.right(1))
	return {"id":event_id, "line":line, "first":step == "1", "note":note,
		"done":state.flags.has("field." + note), "prefix":prefix}


static func seen(state: WorldState, work: Dictionary, point: int) -> bool:
	return state.flags.has(work.prefix + "point" + str(point))


static func ready(state: WorldState, work: Dictionary) -> bool:
	return work.get("local", false) or seen(state, work, 0) and seen(state, work, 1)


## The wrist test needs two independent adjustments. A single tide reading
## cannot distinguish a fixed stake from driftwood. Errors are safe to retry.
static func answer(line: String, pick: int, flipped: bool, moved: bool) -> bool:
	match line:
		"east5": return pick == 2
		"coast1": return pick == 0 and flipped and moved
		"coast9": return pick == 3
		"coast8": return pick == 1 and moved
	return false


static func act(db: ContentDb, state: WorldState, executor: EffectExecutor, event_id: String,
		action: String, pick := -1, flipped := false, moved := false) -> bool:
	var work := entry(db, state, event_id)
	if work.is_empty() or work.done:
		return false
	var effects := []
	if action == "inspect":
		if not work.first or pick not in [0, 1] or seen(state, work, pick):
			return false
		effects.append({"op":"flag", "value":work.prefix + "point" + str(pick), "reason":"scene-observation"})
	else:
		if work.first or work.get("local", false):
			if action != "test" or not ready(state, work) or not answer(work.line, pick, flipped, moved):
				return false
		elif action != "show":
			return false
		effects.append({"op":"field_note", "id":work.note, "remember":true, "reason":"scene-evidence"})
		if not work.first and not work.get("local", false):
			effects.append({"op":"reputation", "value":1, "scope":"city", "id":state.city, "reason":"local-witness"})
	return executor.execute(state, effects, {"event_id":event_id}).rejected.is_empty()


## Third stops stand on their own. Even someone who missed the first
## experiment can compare the evidence brought here by the public voyage.
static func comparison_id(event_id: String, stage := "3") -> String:
	if stage == "3" and event_id in Sheets.LOCAL:
		return Sheets.LOCAL[event_id]
	var line := event_id.get_slice("-", 2)
	var step := event_id.get_slice("-", 3)
	if (line not in LINES and line not in PAIRS) or step not in [stage+"a", stage+"b"] or event_id != "ev-voyage-"+line+"-"+step:
		return ""
	return "compare." + line + "." + step.right(1)


static func examine(db: ContentDb, state: WorldState, executor: EffectExecutor, event_id: String, point: int) -> bool:
	var key := comparison_id(event_id)
	var committed: bool = state.active_event == event_id and not CityLife.retired(state) and not state.life.get("deceased",false)
	var road := event_id == "ev-road-13"
	if road and not committed:
		return false
	if key.is_empty() or point not in [0, 1] or (not committed and not CityLife.blocked_reason(state).is_empty()):
		return false
	var ev := db.get_record(event_id)
	if ev.is_empty() or EventMachine.played(state, event_id) or (not road and not ConditionEvaluator.new(db).evaluate(ev.when, state)):
		return false
	if state.flags.get("field."+key, false) or state.flags.get(key+str(point), false):
		return false
	var effects := [{"op":"flag", "value":key+str(point), "reason":"scene-observation"}]
	if state.flags.get(key+str(1-point), false):
		effects.append({"op":"field_note", "id":key, "remember":true, "reason":"scene-comparison"})
	return executor.execute(state, effects, {"event_id":event_id}).rejected.is_empty()
