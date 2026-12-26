extends RefCounted

## One introduction per town, used on a named road. Reuse paid-service
## flags so a free favour cannot stack with, or overwrite, the same service.
const Local = preload("res://core/city/neighbours.gd")
const Company = preload("res://core/retainer/companions.gd")
const SERVICES := ["ask","escort","supplies"]
const LETTERS := ["delay","promise","kept_word","changed","bequeath","witness","agree","amend"]


static func valid(id: String) -> bool:
	var parts := id.split(".")
	return parts.size()==2 and parts[0] in SERVICES and parts[1] in Local.PLACES


static func familiar(s: WorldState) -> bool:
	return Local.status(s,s.city) in ["kept","late"] or s.reputation("city",s.city)>=2


static func service_page(s: WorldState) -> String:
	if Local.status(s,s.city) in ["lie","miss"]:
		return ""
	for service in SERVICES:
		if s.flags.has("field.trail."+service+"."+s.city):
			return ""
	if familiar(s):
		return "friend"
	return "scout" if Local.marked(s,s.city,"look") else ""


static func weather(road: Dictionary, jdn: int) -> String:
	# Local three-day observation, not a prediction of an encounter roll.
	for hazard in ["snow","storm","sand"]:
		if hazard in road.get("hazards",[]) and (jdn + str(road.id).hash()) % 3 == 0:
			return hazard
	return ""


static func routes(db: ContentDb, s: WorldState) -> Dictionary:
	var page := service_page(s)
	if page.is_empty():
		return {}
	var out := {}
	var travel := Travel.new(db,EffectExecutor.new())
	var delay := int(page=="scout")
	var month := WorldClock.new(s.jdn+delay).month()
	for road in travel.routes_from(s.city):
		if not travel.is_route_known(road,s) or road.modes.is_empty():
			continue
		var months: Array = road.get("season",{}).get("open",[])
		if not months.is_empty() and month not in months:
			continue
		var risk := 0
		for mode in road.modes:
			risk = maxi(risk,Company.risk(s,road,travel.total_risk(road,mode)))
		var offers := []
		if risk>0:
			var convoy := not weather(road,s.jdn).is_empty() or Local.role(s.city) in ["caravan","inn","shore"]
			offers.append("escort" if convoy and not Company.ready(s,road,"escort") else "ask")
		if not s.goods.is_empty():
			offers.append("supplies")
		for service in offers:
			if Company.ready(s,road,service):
				continue
			var effects := []
			if delay:
				effects.append({"op":"days","value":1,"reason":"scout"})
			var destination := travel.other_end(road,s.city)
			# In bad weather the escort also scouts ahead. Existing directions
			# are never replaced, and the risk floor stays zero.
			if service=="escort" and not weather(road,s.jdn).is_empty() and not Company.ready(s,road,"ask") and risk>1:
				effects.append({"op":"flag","value":Company.road_key(road,"ask"),"reason":"weather-scout"})
			effects.append({"op":"flag","value":Company.road_key(road,service),"reason":"local-help"})
			effects.append({"op":"field_note","id":"trail."+service+"."+s.city,
				"source":destination,"remember":true,"receipt":true,"reason":"local-help"})
			out[service+":"+road.id] = effects
	return {page:out} if not out.is_empty() else {}


static func inherited(s: WorldState) -> String:
	var volumes: Array = s.legacy.get("volumes",[])
	if volumes.is_empty() or not volumes.back() is Dictionary:
		return ""
	var place: Variant = volumes.back().get("question_city")
	return place if place is String and place in Local.PLACES else ""


static func question(s: WorldState) -> String:
	if s.flags.has("field.trail.bequeath"):
		for city in Local.PLACES:
			if s.flags.has("trail.question."+city):
				return city
	return ""


static func reflection(s: WorldState) -> String:
	for id in ["delay","promise"]:
		if s.flags.has("field.trail."+id) and not s.flags.has("field.trail.kept_word") and not s.flags.has("field.trail.changed"):
			return id
	return ""
