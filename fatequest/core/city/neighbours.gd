extends RefCounted

## A local question travels with the player. Only a signed reply obtained
## elsewhere can settle it. Derive the relationship from durable effects,
## never from the presence of a notebook row or a UI visit counter.
const PLACES = preload("res://core/city/street_points.gd").PLACES
const ORIGINS := {"caiju":"east5","venice":"coast1","goa":"coast9","malindi":"coast8"}
const DAYS := 60
const STEPS := ["look","take","answer","kept","late","miss","lie","mend","gift","home"]
const TRUST := {"kept":2,"late":1,"lie":-2,"miss":-1,"mend":1}


static func valid(id: String) -> bool:
	return id.get_slice_count(".") == 3 and id.get_slice(".",0) == "local" \
		and id.get_slice(".",1) in PLACES and id.get_slice(".",2) in STEPS \
		and (id.get_slice(".",2) != "home" or id.get_slice(".",1) in ORIGINS)


static func role(city: String) -> String:
	return city if city in ["bruges","barcelona"] else PLACES[city][0]


static func key(city: String, step: String) -> String:
	return "field.local." + city + "." + step


static func marked(s: WorldState, city: String, step: String) -> bool:
	return s.flags.get(key(city,step),false)


static func active(s: WorldState) -> String:
	for flag: String in s.flags:
		if flag.begins_with("errand.") and s.flags[flag]:
			var town := flag.trim_prefix("errand.")
			if town in PLACES and status(s,town) in ["take","answer"]:
				return town
	return ""


static func status(s: WorldState, city: String) -> String:
	for step in ["mend","lie","miss","kept","late","answer","take","look"]:
		if marked(s,city,step):
			return step
	return "new"


static func remaining(s: WorldState, home: String) -> int:
	return DAYS - (s.days_elapsed - int(s.memory_days.get(key(home,"take"),0)))


static func arrived(s: WorldState, since: String) -> bool:
	if s.journey_legs.is_empty() or not s.flags.get(since,false):
		return false
	var leg: Dictionary = s.journey_legs.back()
	var arrival := int(leg.get("arrival_jdn",leg.get("jdn",0)))
	# Saves predating the observation clock need independent evidence that
	# this person travelled on, not just an old visit to the starting town.
	if not s.memory_days.has(since):
		return since.ends_with(".proof") and (s.flags.has(since.trim_suffix("proof")+"used_a") \
			or s.flags.has(since.trim_suffix("proof")+"used_b")) and leg.get("to") == s.city
	var start := s.jdn - s.days_elapsed + int(s.memory_days[since])
	return leg.get("to") == s.city and leg.get("from") != s.city and arrival > start and arrival <= s.jdn


static func homecoming(s: WorldState) -> bool:
	return s.city in ORIGINS and (marked(s,s.city,"home") or
		arrived(s,"field.work." + ORIGINS[s.city] + ".proof"))


static func options(s: WorldState) -> Dictionary:
	var out := {}
	var city := s.city
	if city not in PLACES or not CityLife.blocked_reason(s).is_empty():
		return out
	var stage := status(s,city)
	var home := active(s)
	if homecoming(s) and not marked(s,city,"home"):
		out.home = city
	if stage == "new":
		out.look = city
	if home != "" and city != home and status(s,home) == "take" and arrived(s,key(home,"take")):
		out.answer = home
	if stage == "look" and home.is_empty():
		out.take = city
	if stage in ["take","answer"] and home == city:
		if arrived(s,key(city,"take")):
			if stage == "answer":
				out["kept" if remaining(s,home) >= 0 else "late"] = home
			else:
				out.lie = home
		if stage == "take":
			out.miss = home
	if stage in ["lie","miss"] and s.coins >= 50:
		out.mend = city
	if stage in ["kept","late"] and not marked(s,city,"gift") and s.coins <= EffectExecutor.COIN_MAX-150:
		out.gift = city
	return out


static func act(s: WorldState, executor: EffectExecutor, action: String, origin: String) -> bool:
	if options(s).get(action,"") != origin or origin.is_empty() or marked(s,origin,action):
		return false
	var effects := [{"op":"field_note","id":"local."+origin+"."+action,"remember":true,"reason":"neighbour"}]
	if action == "take":
		effects.append({"op":"flag","value":"errand."+origin,"reason":"neighbour"})
	if action in ["kept","late","miss","lie"]:
		effects.append({"op":"unflag","value":"errand."+origin,"reason":"neighbour"})
	if TRUST.has(action):
		effects.append({"op":"reputation","scope":"city","id":origin,"value":TRUST[action],"reason":"neighbour"})
	if action in ["mend","gift"]:
		effects.append({"op":"coins","value":-50 if action=="mend" else 150,"reason":"neighbour"})
	return executor.execute(s,effects,{"event_id":"local."+origin}).rejected.is_empty()
