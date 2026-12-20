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


## Recover the choice that opened the current page, never its unread result.
## Require the previous scene to have fired. Partial older saves still have
## a usable destination even if the recap cannot be reconstructed.
static func previous_choice(scene: Dictionary, state: WorldState, db: ContentDb) -> Dictionary:
	var id := str(scene.get("id", ""))
	var step := id.get_slice("-", 3)
	if step.length() < 2 or step[0] not in ["2", "3", "4", "5"]:
		return {}
	var prev := "1" if step[0] == "2" else str(int(step[0]) - 1) + step[1]
	var source := id.trim_suffix(step) + prev
	if not state.once_fired.get(source, false):
		return {}
	var flag := "fl-" + id.trim_prefix("ev-")
	if not state.flags.get(flag, false):
		return {}
	for choice in db.get_record(source).get("choices", []):
		for effect in choice.get("effects", []):
			if effect.op == "flag" and effect.value == flag:
				return choice
	return {}
