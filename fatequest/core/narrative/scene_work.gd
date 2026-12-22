extends RefCounted

## Optional work within a voyage page. A visit never resolves the underlying
## decision. Keep the proof separate from the later, branch-specific use.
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
	if step != "1":
		var other_use := "used_b" if step == "2a" else "used_a"
		if not state.flags.has("field." + prefix + "proof") or state.flags.has("field." + prefix + other_use):
			return {}
	var note := prefix + ("proof" if step == "1" else "used_" + step.right(1))
	return {"id":event_id, "line":line, "first":step == "1", "note":note,
		"done":state.flags.has("field." + note), "prefix":prefix}


static func seen(state: WorldState, work: Dictionary, point: int) -> bool:
	return state.flags.has(work.prefix + "point" + str(point))


static func ready(state: WorldState, work: Dictionary) -> bool:
	return seen(state, work, 0) and seen(state, work, 1)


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
		if work.first:
			if action != "test" or not ready(state, work) or not answer(work.line, pick, flipped, moved):
				return false
		elif action != "show":
			return false
		effects.append({"op":"field_note", "id":work.note, "remember":true, "reason":"scene-evidence"})
		if not work.first:
			effects.append({"op":"reputation", "value":1, "scope":"city", "id":state.city, "reason":"local-witness"})
	return executor.execute(state, effects, {"event_id":event_id}).rejected.is_empty()
