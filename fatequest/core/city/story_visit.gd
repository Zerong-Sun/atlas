extends RefCounted

## The player may finish the voyage before coming back to the street.
## Read the actual second stop, not the voyage log's inferred completion.
const Four = preload("res://core/character/first_four.gd")
const Local = preload("res://core/city/neighbours.gd")
const TOWNS := {"east5":"chinghianfu", "coast1":"milan", "coast9":"honnavar", "coast8":"mombasa"}
const ENDS := {
	"east5":["notice","copy","pay"],
	"coast1":["sell","sample","ship"],
	"coast9":["witness","seal"],
	"coast8":["crew","pilot"],
}
const JOBS := ["watch","chase","keeper","friend","solo"]
const DRILLS := {"a":["one","two","three"], "b":["three","one","two"]}
const HOME_TRUST := ["copy","pay","paid","delivered","seal","pilot"]
const BEAD := "glass-bead"
const READY := 2
const LAST := 7


static func valid(id: String) -> bool:
	if id.get_slice_count(".") != 3 or id.get_slice(".",0) != "visit":
		return false
	var line := id.get_slice(".",1)
	var step := id.get_slice(".",2)
	if line not in ENDS:
		return false
	if line == "east5" and step == "unload":
		return true
	if step in ["evidence_a","evidence_b"]:
		return true
	if line == "coast9" and step in JOBS:
		return true
	if line == "coast1" and step in ["fitted","accepted","borrowed","paid","expired","delivered","home_paid","home_expired","home_delivered","home_unsold"]:
		return true
	return step in ENDS[line] or (step.begins_with("home_") and step.trim_prefix("home_") in ENDS[line] and step not in ["home_sample","home_ship"])


static func key(line: String, step: String) -> String:
	return "field.visit." + line + "." + step


static func branch(s: WorldState, line: String) -> String:
	if line not in TOWNS or not (s.flags.get("field.work." + line + ".proof", false) or s.flags.get("field.work."+line+".local", false)):
		return ""
	var a: bool = s.once_fired.get("ev-voyage-" + line + "-2a", false)
	var b: bool = s.once_fired.get("ev-voyage-" + line + "-2b", false)
	if a == b or s.flags.get("field.work." + line + (".used_b" if a else ".used_a"), false):
		return ""
	return "a" if a else "b"


static func first(s: WorldState, line: String, steps: Array) -> String:
	for step in steps:
		if s.flags.get(key(line,step), false):
			return step
	return ""


static func age(s: WorldState) -> int:
	var day: Variant = s.memory_days.get(key("coast1","sample"))
	return s.days_elapsed - day if day is int and day >= 0 and day <= s.days_elapsed else LAST + 1


static func outcome(s: WorldState, line: String) -> String:
	var result := first(s,line,ENDS[line])
	if result == "sample":
		var reply := first(s,line,["paid","expired"])
		if reply.is_empty() and age(s) > LAST:
			return "expired"
		return reply if not reply.is_empty() else "sample"
	if result == "ship":
		if s.flags.get(key(line,"delivered"),false):
			return "delivered"
		return "ship" if Market.Freight.active(s).get("sample",false) else "unsold"
	return result


static func destination(s: WorldState, line: String) -> String:
	if branch(s,line).is_empty():
		return ""
	var result := outcome(s,line)
	if result in ["","sample"]:
		return TOWNS[line]
	if result == "ship":
		return "genoa"
	if s.flags.get(key(line,"home_" + result),false):
		return ""
	return Local.ORIGINS.find_key(line)


static func here(s: WorldState) -> String:
	if not CityLife.blocked_reason(s).is_empty():
		return ""
	var line: String = Local.ORIGINS.get(s.city,"")
	if line.is_empty() and s.city in TOWNS.values():
		line = TOWNS.find_key(s.city)
	if line.is_empty() or branch(s,line).is_empty():
		return ""
	var result := outcome(s,line)
	if s.city == TOWNS[line]:
		if result.is_empty() or result == "sample":
			return line
		if result == "expired" and first(s,line,["expired","home_expired"]).is_empty():
			return line
	elif destination(s,line) == s.city and Local.arrived(s,key(line,first(s,line,ENDS[line]))):
		return line
	return ""


static func inspected(s: WorldState, line: String, spot: String) -> bool:
	return s.flags.get("visit." + line + "." + spot,false)


static func phase(s: WorldState, line: String) -> String:
	if Local.ORIGINS.get(s.city) == line:
		return "home"
	if line == "coast1" and not outcome(s,line).is_empty():
		return "reply"
	if line == "coast9" and first(s,line,JOBS).is_empty():
		return "assign"
	if not inspected(s,line,"near") or not inspected(s,line,"far"):
		return "look"
	if not inspected(s,line,"proved"):
		return "judge"
	return "choose"


static func keeper(s: WorldState) -> String:
	return "friend" if Local.status(s,"honnavar") in ["kept","late"] else "keeper"


static func helpers(db: ContentDb, s: WorldState) -> Dictionary:
	var out := {}
	for member in s.retainers:
		if not member.get("present",true) or not member.get("id") is String:
			continue
		var rec := db.get_record(member.id)
		if not rec.has("roles") or rec.has("teaches"):
			continue
		out["watch:" + member.id] = rec.name
		if "interpreter" in rec.get("roles",[]):
			out["chase:" + member.id] = rec.name
	return out


## The sample belongs to the workshop. The original blue bead travels
## separately with the story. Only a wholesale shipment uses player cargo.
static func quote(market: Market, s: WorldState) -> Dictionary:
	var lot := market.story_offer({"id":BEAD,"quantity":1},s)
	var q := {"lot":lot,"order":{},"reason":""}
	if not Market.Freight.active(s).is_empty():
		q.reason = "busy"
	elif s.goods.has(BEAD):
		q.reason = "mixed"
	elif not lot.fits:
		q.reason = "full"
	else:
		var city := market.db.get_record(s.city)
		var good := market.db.get_record(BEAD)
		q.reason = "fare"
		for leg in market.departures(city,s,s.jdn):
			if leg.city.id != "genoa" or leg.room < lot.bulk:
				continue
			if q.order.is_empty() or leg.fare < q.order.fare:
				q.order = Market.Freight.offer(market,s,city,leg,good,lot.total,false)
				q.order["sample"] = true
				q.reason = "" if s.coins >= lot.total + leg.fare else "fare"
	return q


## The clerk's opening date is fixed by the investigation, not by signing.
## Older proofs without a dated evidence page keep the ordinary shipment.
static func fitting_due(s: WorldState) -> int:
	var evidence := key("coast1","evidence_"+branch(s,"coast1"))
	var day: int = s.memory_days.get(evidence,-1)
	if day < 0 or day > s.days_elapsed:
		return 0
	return s.jdn - s.days_elapsed + day + (7 if s.seed.hash() % 2 == 0 else 9)


static func fitting_routes(market: Market, s: WorldState, q: Dictionary) -> Array:
	var rows := []
	if not q.reason.is_empty() or fitting_due(s) <= s.jdn:
		return rows
	for leg in market.departures(market.db.get_record(s.city),s,s.jdn+1):
		if leg.city.id != "genoa" or leg.room < q.lot.bulk or leg.fare + q.lot.total > s.coins:
			continue
		var eta: int = s.jdn + 1 + leg.days
		var on_time := eta <= fitting_due(s)
		var net: int = q.order.net + (Market.Freight.FITTING if on_time else 0)
		rows.append({"eta":eta,"mode":leg.mode,"risk":leg.risk,"on_time":on_time,
			"profit":net-q.lot.total-leg.fare,"fare":leg.fare})
	return rows


static func progress(s: WorldState) -> int:
	for i in 2:
		if not inspected(s,"coast8","step"+str(i)):
			return i
	return 2


static func answer(s: WorldState, line: String) -> String:
	var arm := branch(s,line)
	if line == "coast8":
		return DRILLS[arm][progress(s)]
	return {"east5":"two","coast1":"one","coast9":"two"}[line] if arm == "a" else \
		{"east5":"one","coast1":"two","coast9":"one"}[line]


static func _note(line: String, step: String) -> Dictionary:
	return {"op":"field_note","id":"visit."+line+"."+step,"remember":true,"receipt":true,"reason":"street-witness"}


static func _change(op: String, amount: int) -> Dictionary:
	return {"op":op,"value":amount,"reason":"street-witness"}


static func _trust(city: String, amount: int) -> Dictionary:
	return {"op":"reputation","scope":"city","id":city,"value":amount,"reason":"street-witness"}


static func _effects(market: Market, s: WorldState, line: String, action: String) -> Array:
	var effects := []
	match phase(s,line):
		"home":
			if action != "home":
				return []
			var result := outcome(s,line)
			effects.append(_note(line,"home_"+result))
			if result in HOME_TRUST:
				effects.append(_trust(s.city,1))
		"assign":
			if action == "solo":
				effects.append(_change("days",1))
			elif action == keeper(s):
				if action == "keeper":
					effects.append(_change("coins",-50))
			elif helpers(market.db,s).has(action):
				effects.append({"op":"retainer_mood","id":action.get_slice(":",1),"value":1,"reason":"trusted-with-cargo"})
			else:
				return []
			var job := _note(line,action.get_slice(":",0))
			if action.contains(":"):
				job.source = action.get_slice(":",1)
			effects.append(job)
		"look":
			if action not in ["near","far"] or inspected(s,line,action):
				return []
			effects.append({"op":"flag","value":"visit."+line+"."+action,"reason":"street-evidence"})
		"judge":
			if action != answer(s,line):
				return []
			var mark := "proved"
			if line == "coast8" and progress(s) < 2:
				mark = "step"+str(progress(s))
			if mark == "proved":
				effects.append(_note(line,evidence(s,line)))
			effects.append({"op":"flag","value":"visit."+line+"."+mark,"reason":"street-evidence"})
		"reply":
			var days := age(s)
			if days > LAST and action == "expired":
				effects.append(_note(line,"expired"))
			elif days < READY and action == "wait":
				effects.append(_change("days",READY-days))
			elif days >= READY and days <= LAST and action == "paid":
				effects.append(_change("coins",100))
				effects.append(_note(line,"paid"))
			else:
				return []
		"choose":
			if action not in ENDS[line] and not (line == "coast1" and action == "fit"):
				return []
			match action:
				"notice": effects.append(_trust(s.city,2))
				"copy": effects.append(_change("days",1))
				"pay":
					effects.append(_change("coins",-50))
					effects.append(_trust(s.city,1))
				"sell":
					effects.append(_change("coins",50))
					effects.append(_trust(s.city,1))
				"sample": effects.append(_change("coins",50))
				"ship","fit":
					var q := quote(market,s)
					if not q.reason.is_empty():
						return []
					if action == "fit":
						if not fitting_routes(market,s,q).any(func(leg): return leg.on_time):
							return []
						q.order.fitting_due = fitting_due(s)
					effects.append_array(q.lot.effects)
					effects.append({"op":"freight","id":BEAD,"value":q.order,"reason":"milan-glass"})
				"witness","crew": effects.append(_trust(s.city,1))
			if action == "fit":
				effects.append(_change("days",1))
				effects.append(_note(line,"fitted"))
				action = "ship"
			effects.append(_note(line,action))
	return effects


## Preview the same time costs the executor will commit, including variable waits.
static func duration(market: Market, s: WorldState, line: String, action: String) -> int:
	var days := 0
	for effect in _effects(market,s,line,action):
		if effect.op == "days":
			days += int(effect.value)
	return days


static func act(market: Market, s: WorldState, executor: EffectExecutor, line: String, action: String) -> bool:
	if line.is_empty() or here(s) != line:
		return false
	var effects := _effects(market,s,line,action)
	if effects.is_empty():
		return false
	for e in effects:
		if e.op == "coins" and s.coins + e.value > EffectExecutor.COIN_MAX:
			return false
	var context := {"event_id":"visit."+line}
	if not executor.preview(s,effects,context).rejected.is_empty():
		return false
	return executor.execute(s,effects,context).rejected.is_empty()


static func evidence(s: WorldState,line: String) -> String:
	if line == "east5" and branch(s,line) == "b" and s.flags.get(Four.UNLOAD, false):
		return "unload"
	return "evidence_"+branch(s,line)
