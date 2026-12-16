extends RefCounted
## Pure dialogue projection. A choice is rechecked against current flags before
## it can produce effects, including when a second click arrives after a save.
const ROUTES := {
	"bridge": ["ming", "rope", "ming"],
	"pepper": ["qiao", "mat", "qiao"],
	"song": ["lan", "bell", "lan"],
}
const EVENTS := {
	"potter": "ev-kinsay-entry", "ming": "ev-kinsay-a", "qiao": "ev-kinsay-b",
	"lan": "ev-kinsay-c", "reader": "ev-kinsay-mentor-jiaobei",
	"fang": "ev-kinsay-umbrellastall", "letter": "ev-kinsay-battuta-a",
}
const STEPS := {
	"take_bridge": ["bridge", 1, "ming.wait"], "record": ["bridge", 2, "rope.after"],
	"mark": ["bridge", 3, "ming.road"], "smooth": ["bridge", 3, "ming.pay"],
	"take_pepper": ["pepper", 1, "qiao.wait"], "sort": ["pepper", 2, "mat.after"],
	"weigh": ["pepper", 2, "mat.after"], "confirm": ["pepper", 3, "qiao.after"],
	"take_song": ["song", 1, "lan.wait"], "hear": ["song", 2, "bell.after"],
	"family": ["song", 3, "lan.family"], "boats": ["song", 3, "lan.boats"],
}

static func stage(state: WorldState, story: String) -> int:
	for i in [3,2,1]:
		if state.flags.has("kinsay.%s.%d" % [story,i]):
			return i
	return 0

static func lead(state: WorldState, story: String) -> String:
	var step := stage(state,story)
	return ROUTES[story][step] if step < 3 else ""

static func line(state: WorldState, id: String) -> String:
	var bridge := stage(state,"bridge")
	var pepper := stage(state,"pepper")
	var song := stage(state,"song")
	match id:
		"ming": return ["ming.idle","ming.wait","ming.report","ming.after"][bridge]
		"qiao":
			var report := "qiao.separate" if state.flags.has("kinsay.sort") else "qiao.return"
			return ["qiao.idle","qiao.wait",report,"qiao.after"][pepper]
		"lan": return ["lan.idle","lan.wait","lan.report","lan.after"][song]
		"rope": return ["rope.idle","rope.look","rope.after","rope.after"][bridge]
		"mat": return ["mat.idle","mat.look","mat.after","mat.after"][pepper]
		"bell": return ["bell.idle","bell.listen","bell.after","bell.after"][song]
		"potter":
			if state.once_fired.has(EVENTS.potter):
				return "potter.after"
	return id+".idle"

static func options(state: WorldState, id: String) -> Array:
	match line(state,id):
		"ming.idle": return ["take_bridge"]
		"ming.report": return ["mark","smooth"]
		"qiao.idle": return ["take_pepper"]
		"qiao.separate","qiao.return": return ["confirm"]
		"lan.idle": return ["take_song"]
		"lan.report": return ["family","boats"]
		"rope.look": return ["record"]
		"mat.look": return ["sort","weigh"]
		"bell.listen": return ["hear"]
		"bell.after","lan.after":
			if stage(state,"song") == 3:
				return ["again"]
	return []

static func resolve(state: WorldState, id: String, action: String) -> Dictionary:
	if state.city != "kinsay" or action not in options(state,id) or not STEPS.has(action):
		return {}
	var step: Array = STEPS[action]
	var effects: Array = [
		{"op":"flag","value":"kinsay.%s.%d" % [step[0],step[1]]},
		{"op":"flag","value":"kinsay."+action},
	]
	var reward := "ready"
	match action:
		"mark":
			effects.append({"op":"reveal_city","value":"suju","level":1})
			effects.append({"op":"reveal_route","value":"rt-kinsay-suju","level":1})
			reward = "route"
		"smooth":
			effects.append({"op":"coins","value":300})
			reward = "wage"
		"confirm":
			if state.flags.has("kinsay.sort"):
				effects.append({"op":"reputation","value":1,"id":"kinsay"})
				reward = "rep"
			else:
				effects.append({"op":"coins","value":200})
				reward = "pay"
		"family","boats":
			effects.append({"op":"flag","value":"kinsay.lit"})
			reward = "tune"
	for e: Dictionary in effects:
		e.reason = "kinsay-walk-"+action
	return {"effects":effects,"line":step[2],"reward":reward}
