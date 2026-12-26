extends RefCounted

## A decision is offered and applied from the same freshly-built list. Dates
## come from first observations, never from opening a page or reading a note.
const Help = preload("res://core/city/passage_help.gd")
const Local = preload("res://core/city/neighbours.gd")
const NOTES := ["ruts","boards","vendor","beans","letter","reply","meeting","missed","alone","listen","quiet",
	"stamp","water","well","guide","posts","chain","sample","weft","reed","chart","lesson","winter","lining","news"] + Help.LETTERS
const FERRY := "rt-caiju-chinghianfu"
const PORTER_FEE := 50
const MARKET_DAY := 2
const LETTER_WINDOW := 14
const REPLY_DELAY := 2


static func has(s: WorldState, id: String) -> bool:
	return s.flags.get("field.trail."+id,false)


static func note(id: String) -> Dictionary:
	return {"op":"field_note","id":"trail."+id,"remember":true,"receipt":true,"reason":"wayside"}


static func day(count := 1) -> Dictionary:
	return {"op":"days","value":count,"reason":"wayside"}


## A missing date cannot be reconstructed from the current day. Let the
## porter leave a forwarding address rather than resetting a wait forever.
static func remaining(s: WorldState) -> int:
	var target := appointment(s)
	if target.is_empty():
		return -1
	var post := target == "suju"
	var start: Variant = s.memory_days.get("field.trail.letter" if post else "field.trail.beans")
	if not start is int or start < 0 or start > s.days_elapsed:
		return -1
	return (LETTER_WINDOW if post else MARKET_DAY) - (s.days_elapsed - start)


static func low(jdn: int) -> bool:
	return jdn % 2 == 0


static func ferry_discount(s: WorldState, route: Dictionary, mode: String, loading := false, date := -1) -> int:
	if s.city == "caiju" and route.get("id") == FERRY and mode == "ship" \
			and low(s.jdn if date < 0 else date) and has(s,"ruts") and (loading or not s.goods.is_empty()):
		return PORTER_FEE
	return 0


static func landing(s: WorldState) -> Dictionary:
	if s.city != "caiju":
		return {}
	if not has(s,"ruts"):
		return {"tracks":{"walk":[note("ruts")],"ask":[note("boards"),note("ruts")]}}
	var actions := {}
	if not low(s.jdn):
		actions.wait = [day()]
	if not has(s,"vendor"):
		actions.tell = [note("vendor")]
	return {"low" if low(s.jdn) else "high":actions}


static func appointment(s: WorldState) -> String:
	if has(s,"meeting") or has(s,"missed") or has(s,"alone"):
		return ""
	if has(s,"beans"):
		return "caiju"
	if has(s,"letter"):
		return "suju"
	return ""


static func wages(s: WorldState) -> Dictionary:
	if has(s,"listen") or has(s,"quiet"):
		return {}
	if has(s,"meeting") or has(s,"alone") or has(s,"missed"):
		return {"crossed":{"listen":[note("listen")],"quiet":[note("quiet")]}} if s.city == meeting_place(s) else {}
	var target := appointment(s)
	if not target.is_empty():
		var post := target == "suju"
		var until := remaining(s)
		if until < 0:
			if s.city == "caiju":
				return {"late":{"find":[day(),note("missed")]}}
			return {"away":{}}
		if post and not has(s,"reply"):
			var wait := until - (LETTER_WINDOW - REPLY_DELAY)
			if wait > 0:
				return {"sent":{"await_reply":[day(wait)]}}
			return {"mail":{"reply":[note("reply")]}}
		if s.city != target:
			return {"to_port" if post else "to_home":{}}
		if not post and until > 0:
			return {"early":{"wait_market":[day(until)]}}
		return {"present":{"meet":[note("meeting")]}}
	var keep := "field.link.basket.keep"
	var carry := "field.link.basket.arrive"
	if s.city == "caiju" and Local.arrived(s,keep):
		return {"bean_board":{"beans":[note("beans")],"alone":[day(),note("alone")]}}
	if s.city == "chinghianfu" and Local.arrived(s,carry):
		return {"margin":{"letter":[note("letter")],"alone":[day(),note("alone")]}}
	if has(s,"news"):
		return {}
	if (s.city != "caiju" and Local.arrived(s,keep)) or (s.city != "chinghianfu" and Local.arrived(s,carry)):
		return {"news_home" if s.flags.has(keep) else "news_shop":{"news":[note("news")]}}
	return {}


static func meeting_place(s: WorldState) -> String:
	if has(s,"missed"):
		return "caiju"
	if has(s,"alone"):
		return "caiju" if s.flags.has("field.link.basket.keep") else "chinghianfu"
	return "suju" if has(s,"letter") else "caiju"


## A road favour uses the same consume-on-departure mark as paid services.
## Never overwrite a service already bought.
static func favour(s: WorldState, road: String, service: String, id: String) -> Array:
	var key := "party.road."+road+"."+service
	if s.flags.has(key):
		return []
	return [note(id),{"op":"flag","value":key,"reason":"local-help"},
		{"op":"reveal_map","value":road,"reason":"local-help"}]


static func discoveries(db: ContentDb, s: WorldState) -> Dictionary:
	var actions := {}
	var job: String = s.character.get("archetype_id","")
	match s.city:
		"milan":
			if has(s,"winter") or has(s,"lining") or not Local.arrived(s,"field.visit.coast1.delivered"):
				return {}
			if s.flags.has("field.visit.coast1.accepted"):
				return {"star":{"winter":[note("winter")]}}
			if s.flags.has("field.visit.coast1.borrowed"):
				return {"patch":{"lining":[note("lining")]}}
		"charchan":
			if not has(s,"stamp"):
				return {"seal":{"rub":[note("stamp")]}}
			if has(s,"well") or has(s,"guide"):
				return {}
			if not has(s,"water"):
				actions.taste = [note("water")]
			if has(s,"water") or job in ["merchant","polo"] or s.flags.has("trade.skill.merchant"):
				actions.well = favour(s,"rt-charchan-cotan","ask","well")
			if job == "steppe" or ConditionEvaluator.new(db).evaluate({"has_retainer":{"role":"guide"}},s):
				actions.guide = favour(s,"rt-charchan-pein","escort","guide")
			return {"salt":actions}
		"dufar":
			if has(s,"chain"):
				return {}
			if not has(s,"posts"):
				return {"holes":{"trace":[note("posts")]}}
			if not low(s.jdn):
				return {"flood":{"wait":[day()]}}
			return {"ebb":{"chain":favour(s,"rt-aden-dufar","ask","chain")}}
		"cacanfu":
			if has(s,"weft"):
				return {}
			if not has(s,"sample"):
				return {"cloth":{"soak":[note("sample")]}}
			return {"wick":{"weft":[note("weft")]}}
		"kilwa":
			if s.once_fired.has("ev-kilwa-shoal") or has(s,"reed") or has(s,"chart"):
				return {}
			actions.ask_pilot = [note("reed")]
			if job in ["cartographer","scribe"] or s.flags.has("trade.skill.cartographer"):
				actions.chart = [note("chart")]
			return {"sand":actions}
	return {}


static func wrapped(s: WorldState) -> bool:
	return s.flags.has("trail.wrapped") and s.goods.get("tea",0) > 0


static func wrap_effect(enable: bool) -> Dictionary:
	return {"op":"flag" if enable else "unflag","value":"trail.wrapped","reason":"tea-wrap"}


static func packing(db: ContentDb, s: WorldState) -> Dictionary:
	if wrapped(s):
		return {"packed":{"unpack":[wrap_effect(false)]}}
	var learned := has(s,"weft") or has(s,"lesson") or s.flags.has("field.port.crate")
	if not learned and s.city == "kinsay":
		return {"teacher":{"lesson":[day(),note("lesson")]}}
	if learned and s.goods.get("tea",0)>0:
		if Market.new(db).cargo_free(s)<1:
			return {"full":{}}
		return {"wrap":{"pack":[wrap_effect(true)]}}
	return {}


static func leaves(s: WorldState) -> Dictionary:
	var out := {}
	var question := Help.reflection(s)
	if not question.is_empty():
		if Local.arrived(s,"field.trail."+question):
			out.reflect = {"kept_word":[note("kept_word")],"changed":[note("changed")]}
	elif not s.learned_divinations.is_empty() and not has(s,"kept_word") and not has(s,"changed"):
		out.consult = {"delay":[note("delay")],"promise":[note("promise")]}
	if not has(s,"bequeath") and Local.marked(s,s.city,"look"):
		out.pass_on = {"bequeath":[note("bequeath"),{"op":"flag","value":"trail.question."+s.city,"reason":"open-question"}]}
	if Help.inherited(s)==s.city and not has(s,"agree") and not has(s,"amend"):
		if has(s,"witness"):
			out.annotate = {"agree":[note("agree")],"amend":[note("amend")]}
		else:
			out.family = {"witness":[note("witness")]}
	return out


static func pages(db: ContentDb, s: WorldState) -> Dictionary:
	if not CityLife.blocked_reason(s).is_empty() or s.city not in Local.PLACES:
		return {}
	var out := wages(s)
	out.merge(landing(s))
	out.merge(discoveries(db,s))
	out.merge(packing(db,s))
	out.merge(Help.routes(db,s))
	out.merge(leaves(s))
	for page in out:
		for action in out[page].keys():
			if out[page][action].is_empty():
				out[page].erase(action)
	return out


static func follow(db: ContentDb, s: WorldState, page: String) -> String:
	var choices := pages(db,s)
	if choices.has(page):
		return page
	var group := {}
	match page:
		"tracks","high": group = landing(s)
		"wrap","packed","teacher","wick": group = packing(db,s)
		"seal","salt","holes","flood","cloth": group = discoveries(db,s)
		"bean_board","margin","sent","mail","early","present","late": group = wages(s)
		"family": return "annotate" if choices.has("annotate") else ""
	return "" if group.is_empty() else group.keys()[0]


static func act(db: ContentDb, s: WorldState, executor: EffectExecutor, page: String, action: String) -> bool:
	return not apply_choice(db,s,executor,page,action).is_empty()


static func apply_choice(db: ContentDb, s: WorldState, executor: EffectExecutor, page: String, action: String) -> Array:
	var effects: Array = pages(db,s).get(page,{}).get(action,[])
	if effects.is_empty() or not executor.preview(s,effects).rejected.is_empty():
		return []
	return effects if executor.execute(s,effects).rejected.is_empty() else []
