extends RefCounted

## Each case has two sources and one test that distinguishes the explanations.
## Progress lives in effects. Notebook rows are for reading, never prerequisites.
const Logbook = preload("res://core/world/voyage_log.gd")
const Visit = preload("res://core/city/story_visit.gd")
const Local = preload("res://core/city/neighbours.gd")
const CASES := {
	"basket":["east5","local","two"],
	"buttons":["coast1","local","three"],
	"plank":["coast9","local","one"],
	"net":["coast8","local","two"],
	"smudge":["east5","coast1","three"],
	"wages":["east5","coast9","one"],
	"bell":["east5","coast8","two"],
	"thread":["coast1","coast9","two"],
	"lantern":["coast1","coast8","one"],
	"oars":["coast9","coast8","three"],
}
const PICKS := ["one","two","three"]


static func valid(id: String) -> bool:
	return id.get_slice_count(".") == 3 and id.get_slice(".",0) == "link" \
		and id.get_slice(".",1) in CASES and id.get_slice(".",2) in ["keep","carry","arrive"]


static func places(id: String) -> Array:
	var pair: Array = CASES[id]
	if pair[1] == "local":
		return [Local.ORIGINS.find_key(pair[0]),Visit.TOWNS[pair[0]]]
	return [Visit.TOWNS[pair[0]],Visit.TOWNS[pair[1]]]


static func _evidence(s: WorldState, line: String) -> String:
	var arm := Visit.branch(s,line)
	if arm.is_empty() or not Visit.inspected(s,line,"proved") or Visit.first(s,line,Visit.ENDS[line]).is_empty():
		return ""
	# The first build of the investigation stored the verdict without a separate page.
	var other := "evidence_b" if arm == "a" else "evidence_a"
	if s.flags.get(Visit.key(line,other),false):
		return ""
	return "visit."+line+".evidence_"+arm


static func sources(s: WorldState, id: String) -> Array:
	var pair: Array = CASES[id]
	var first := _evidence(s,pair[0])
	if first.is_empty():
		return []
	if pair[1] == "local":
		var home: String = places(id)[0]
		var result := Visit.outcome(s,pair[0])
		if not Local.marked(s,home,"look") or not s.flags.get(Visit.key(pair[0],"home_"+result),false):
			return []
		return [first,"local."+home+".look"]
	var second := _evidence(s,pair[1])
	return [] if second.is_empty() else [first,second]


static func done(s: WorldState, id: String) -> bool:
	return s.flags.get("field.link."+id+".keep",false) or s.flags.get("field.link."+id+".arrive",false)


static func destination(s: WorldState, id: String) -> String:
	if id not in CASES or done(s,id) or not s.flags.get("field.link."+id+".carry",false):
		return ""
	var target := ""
	for city in places(id):
		if s.flags.get("link."+id+".to_"+city,false):
			if not target.is_empty():
				return ""
			target = city
	return target


static func seen(s: WorldState, id: String, step: String) -> bool:
	return s.flags.get("link."+id+"."+step,false)


static func host(s: WorldState, id: String) -> String:
	for city in places(id):
		if seen(s,id,"host_"+city):
			return city
	return ""


static func phase(s: WorldState, id: String) -> String:
	if id not in CASES or not CityLife.blocked_reason(s).is_empty() or done(s,id):
		return ""
	var towns := places(id)
	if s.city not in towns:
		return ""
	var since := "field.link."+id+".carry"
	if s.flags.get(since,false):
		return "arrive" if destination(s,id) == s.city and Local.arrived(s,since) else ""
	if seen(s,id,"host_"+other(s,id)):
		return ""
	if (CASES[id][1] == "local" and s.city != towns[0]) or sources(s,id).is_empty():
		return ""
	if not seen(s,id,"left") or not seen(s,id,"right"):
		return "read"
	return "choose" if seen(s,id,"solved") else "test"


static func available(s: WorldState) -> Array:
	var out := []
	for id in CASES:
		if not phase(s,id).is_empty():
			out.append(id)
	return out


static func other(s: WorldState, id: String) -> String:
	var towns := places(id)
	return towns[1] if s.city == towns[0] else towns[0]


static func _flag(id: String, action: String) -> Dictionary:
	return {"op":"flag","value":"link."+id+"."+action,"reason":"compare-notes"}


static func act(s: WorldState, executor: EffectExecutor, id: String, action: String) -> bool:
	var effects := []
	var stage := phase(s,id)
	match stage:
		"read":
			if action not in ["left","right"] or seen(s,id,action):
				return false
			if host(s,id).is_empty():
				effects.append(_flag(id,"host_"+s.city))
			effects.append(_flag(id,action))
		"test":
			if action != CASES[id][2]:
				return false
			effects.append(_flag(id,"solved"))
		"choose","arrive":
			if (stage == "choose" and action not in ["keep","carry"]) or (stage == "arrive" and action != "arrive"):
				return false
			var source := ""
			if action == "carry":
				source = other(s,id)
				effects.append(_flag(id,"to_"+source))
			else:
				if CASES[id][1] == "local":
					var next := suggestion(s,CASES[id][0])
					if not next.is_empty() and Visit.branch(s,next).is_empty():
						source = Local.ORIGINS.find_key(next)
						effects.append({"op":"reveal_city","value":source,"reason":"traveller-tip"})
				effects.append({"op":"reputation","scope":"city","id":s.city,"value":2 if action == "arrive" else 1,"reason":"teach-neighbours"})
			effects.append({"op":"field_note","id":"link."+id+"."+action,"remember":true,
				"source":source,"reason":"compare-notes"})
		_:
			return false
	var context := {"event_id":"link."+id}
	if not executor.preview(s,effects,context).rejected.is_empty():
		return false
	return executor.execute(s,effects,context).rejected.is_empty()


## A clue can be skipped at its one-time opening. Never send the player back
## for an unavailable test or to a branch whose record contradicts the proof.
static func suggestion(s: WorldState, line: String) -> String:
	if line not in Visit.TOWNS or _evidence(s,line).is_empty() or not Visit.destination(s,line).is_empty():
		return ""
	var fresh := ""
	for candidate in Visit.TOWNS:
		if candidate == line or not Visit.first(s,candidate,Visit.ENDS[candidate]).is_empty():
			continue
		var prefix: String = "ev-voyage-"+candidate+"-"
		if s.flags.get("field.work."+candidate+".proof",false):
			if not Visit.branch(s,candidate).is_empty():
				return candidate
			continue
		if fresh.is_empty() and not Logbook.started(s,prefix+"1"):
			fresh = candidate
	return fresh
