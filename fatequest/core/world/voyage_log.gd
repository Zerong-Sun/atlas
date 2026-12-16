extends RefCounted

## A transition flag names the exact next scene. Keep the flag as a record of
## the path, and use once_fired to tell an outstanding visit from an old one.
static func entries(state: WorldState, db: ContentDb, finished := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key in state.flags:
		var flag := String(key)
		if not flag.begins_with("fl-voyage-") or not state.flags[key]:
			continue
		var id := "ev-" + flag.trim_prefix("fl-")
		var step := id.get_slice("-", 3)
		if finished != bool(state.once_fired.get(id, false)) or (finished and not step.begins_with("5")):
			continue
		var event := db.get_record(id)
		if not event.is_empty():
			out.append(event)
	return out


static func first_id(event: Dictionary) -> String:
	return "ev-voyage-" + String(event.id).get_slice("-", 2) + "-1"
