extends RefCounted

## Day work includes board. Companions find their own lodging in town. A
## scheduled change ends the batch, and stale offers are never re-priced.
const Port = preload("res://core/world/port_inquiry.gd")


static func quote(state: WorldState, db: ContentDb, days: int, wait := false, team := false) -> Dictionary:
	if days < 1 or days > 366 or not CityLife.blocked_reason(state).is_empty():
		return {}
	var limit := days
	var year := WorldClock.new(state.jdn).year() + 1
	var turn := GameDate.from_gregorian(year, 1, 1).jdn - state.jdn
	if turn <= limit and not Roster.new(db).yearly_effects(state, year).is_empty():
		limit = turn
	var due := int(state.city_life.get("debt", {}).get("due_jdn", -1))
	if due > state.jdn:
		limit = mini(limit, due - state.jdn)
	if state.city == "fuju" and Port.seen(state, "post") and not Port.replied(state):
		var age := Port.letter_age(state)
		if age >= 0 and age < Port.LETTER_DAYS:
			limit = mini(limit, Port.LETTER_DAYS - age)
	if state.life.stage == Mortality.DYING:
		limit = mini(limit, maxi(1, int(state.life.stage_since_jdn) + Mortality.CRISIS_GRACE_DAYS - state.jdn - 1))
	var work := {} if wait else CityLife.day_quote(state, limit, team)
	var income := int(work.get("income", 0))
	if state.coins > EffectExecutor.COIN_MAX - income:
		return {}
	return {"city":state.city, "start":state.jdn, "days":limit, "requested":days, "balance":state.coins + income,
		"work":work, "team":team, "life":state.life.duplicate(true), "party":state.retainers.duplicate(true)}


static func commit(state: WorldState, db: ContentDb, executor: EffectExecutor, plan: Dictionary) -> bool:
	if plan.is_empty() or plan != quote(state, db, plan.requested, plan.work.is_empty(), plan.team):
		return false
	var effect := {"op":"days", "value":plan.days, "reason":"wait-for-passage"} if plan.work.is_empty() else {
		"op":"day_work", "value":plan.work, "reason":"earn-passage"}
	var effects := [effect]
	var start := WorldClock.new(state.jdn).year()
	var end := WorldClock.new(state.jdn + plan.days).year()
	if end != start:
		effects.append_array(Roster.new(db).yearly_effects(state, end))
	if not executor.preview(state, effects).rejected.is_empty():
		return false
	return executor.execute(state, effects).rejected.is_empty()
