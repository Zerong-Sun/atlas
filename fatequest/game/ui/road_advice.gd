extends RefCounted

## Read-only preflight. Availability and costs always come from the same quote
## that departure uses. The summary counts roads, not the modes on each road.
const Stay = preload("res://core/city/city_life.gd")
const Health = preload("res://core/life/mortality.gd")

# The short crossing uses a ship's cargo and fare rules. On the ticket
# it is a local ferry, and the view from the deck is a river.
static func transport_name(route: Dictionary, mode: String) -> String:
	if route.get("id") == Travel.Wayside.FERRY and mode == "ship":
		return I18n.t("ferry.crossing")
	return I18n.t("transport.%s.name" % mode)


static func scenery(route: Dictionary, transport: Dictionary) -> String:
	if route.get("id") == Travel.Wayside.FERRY and transport.get("id") == "ship":
		return "river"
	return Travel.movement_kind(route, transport)


static func condition(state: WorldState) -> String:
	return I18n.t("ui.road_advice.condition") % [
		int(state.life.vitality), I18n.t("life.stage." + String(state.life.stage))]


static func summary(state: WorldState, travel: Travel, routes: Array, care_cost: int) -> String:
	var count := 0
	var care: bool = state.life.stage != Health.STABLE and not state.life.deceased
	var show_job: bool = care and state.coins < care_cost
	var month := WorldClock.new(state.jdn).month()
	for route in routes:
		var can_go := false
		for mode in route.modes:
			var quote := travel.availability(route, state, month, mode)
			can_go = can_go or quote.ok
			if "travel.closed_season" in quote.reasons or state.coins < int(quote.cost) + (care_cost if care else 0):
				show_job = true
		if can_go:
			count += 1
	var lines := [I18n.t("ui.road_advice.funds") % Panels.money(state.coins),
		I18n.t("ui.road_advice.passable") % count]
	if care:
		lines.append(condition(state))
		if state.coins < care_cost:
			lines.append(I18n.t("ui.road_advice.care_short") % Panels.money(care_cost - state.coins))
	if show_job:
		var job: Dictionary = Stay.jobs(state)[0]
		var offer := Stay.work_quote(state, job.id, 1)
		if offer.ok:
			lines.append(I18n.t("ui.road_advice.work") % [
				I18n.t("ui.stay.job." + job.id), Panels.money(offer.income)])
	return "  ·  ".join(lines)


static func explain(reason: String, state: WorldState, next_month: int) -> String:
	if reason.begins_with("travel.cannot_afford:"):
		var gap := int(reason.get_slice(":", 1)) - state.coins
		return I18n.t("ui.road_advice.short") % Panels.money(gap)
	if reason == "travel.closed_season" and next_month > 0:
		var clock := WorldClock.new(state.jdn)
		var year := clock.year() + int(next_month < clock.month())
		var days := GameDate.from_gregorian(year, next_month, 1).jdn - state.jdn
		return I18n.t("ui.road_advice.opens") % [next_month, days]
	return Panels.explain_reason(reason)


static func blocked(step: Dictionary, state: WorldState) -> String:
	if step.get("target") == state.city:
		return I18n.t("ui.track.unavailable")
	var details := PackedStringArray()
	for reason in step.get("reasons", []):
		if reason.begins_with("travel.needs_item:") or reason == "travel.route_locked":
			details.append(Panels.explain_reason(reason))
	details.append(I18n.t("ui.track.unreachable"))
	return " · ".join(details)


static func confirmation(state: WorldState, quote: Dictionary, care_cost: int) -> String:
	var left := state.coins - int(quote.cost)
	var summary_text := I18n.t("ui.road_advice.after") % Panels.money(left) if left >= 0 else (
		I18n.t("ui.road_advice.short") % Panels.money(-left))
	if state.life.stage == Health.STABLE:
		return summary_text
	var lines := [summary_text, condition(state)]
	if left < care_cost and care_cost > 0:
		lines.append(I18n.t("ui.road_advice.care_and_fare") % Panels.money(care_cost - left))
	# Mirror the two existing risk gates without rolling RNG or touching state.
	if state.life.stage == Health.DYING:
		var since := int(state.life.stage_since_jdn)
		if since >= 0 and state.jdn + int(quote.days) - since >= Health.CRISIS_GRACE_DAYS:
			lines.append(I18n.t("ui.road_advice.fatal"))
		elif quote.risk >= 2:
			lines.append(I18n.t("ui.road_advice.critical"))
	return "  ·  ".join(lines)


static func date(jdn: int) -> String:
	var day := GameDate.new(jdn).to_gregorian()
	return "%04d-%02d-%02d" % [day.year, day.month, day.day]


static func appointment(state: WorldState, days := 0) -> String:
	var target := Travel.Wayside.appointment(state)
	if target.is_empty():
		return ""
	var left := Travel.Wayside.remaining(state)
	if left < 0:
		return I18n.t("trail.away.body")
	var line := I18n.t("trail.post" if target == "suju" else "trail.home") % date(state.jdn+left)
	if days > left:
		line += " · "+I18n.t("trail.miss_by") % (days-left)
	return line


## Days spent in town can invalidate an agreement even without travelling.
static func expiring(state: WorldState, days: int) -> String:
	var warnings := PackedStringArray()
	var left := Travel.Wayside.remaining(state)
	if left >= 0 and days > left:
		warnings.append(appointment(state,days))
	var order := Market.Freight.active(state)
	if not order.is_empty():
		var due: int = order.get("fitting_due",-1)
		if state.jdn+days > order.due:
			warnings.append(I18n.t("trail.order_late") % date(order.due))
		elif due >= state.jdn and state.jdn+days > due:
			warnings.append(I18n.t("trail.trial_late") % date(due))
	var home := Travel.Wayside.Local.active(state)
	if not home.is_empty():
		var remaining := Travel.Wayside.Local.remaining(state,home)
		if remaining >= 0 and days > remaining:
			warnings.append(I18n.t("trail.promise_late") % date(state.jdn+remaining))
	return "\n".join(warnings)


static func arrival(state: WorldState, city: String) -> String:
	var leg := state.active_journey
	if not leg.has("opening_coins"):
		return ""
	var expected := int(leg.departure_jdn) + int(leg.days)
	var other := state.coins + int(leg.cost) - int(leg.opening_coins)
	var line := I18n.t("ui.road_advice.actual") % [city, date(expected), date(state.jdn),
		Panels.money(leg.cost), Panels.money(other), leg.encounters.size()]
	if state.jdn > expected:
		line += " " + I18n.t("ui.road_advice.road") % (state.jdn - expected)
	return line


## Keep exact hazard rolls out of ticket previews and route comparisons.
static func danger(risk: int) -> String:
	if risk <= 1:
		return I18n.t("ui.road_advice.calm")
	if risk <= 3:
		return I18n.t("ui.road_advice.guarded")
	return I18n.t("ui.road_advice.danger")
