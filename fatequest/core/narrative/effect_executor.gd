class_name EffectExecutor
extends RefCounted

const Notebook = preload("res://core/world/notebook.gd")
const CityLifeCore = preload("res://core/city/city_life.gd")
const MortalityCore = preload("res://core/life/mortality.gd")

## The ONLY writer of WorldState. See docs/ARCHITECTURE.md §2.1, CODE_PLAN.md §3.
##
## Execution semantics are load-bearing for save replay — do not "optimise" them:
##   1. Instructions run IN ORDER. No reordering, no batching.
##   2. `chance` rolls use rng.fork(event_id + ":" + index), so the same
##      instruction in the same event resolves identically on replay.
##   3. A rejected instruction does NOT roll back earlier ones. Prevent bad
##      states with `when` at authoring time rather than with transactions here.
##   4. `days` queues clock events; it does not expand them inline (that recurses).


## A purse ceiling far above any reachable fortune, but low enough that adding
## to it cannot wrap a 64-bit integer.
const COIN_MAX := 1_000_000_000_000


class EffectResult extends RefCounted:
	var applied: Array[Dictionary] = []
	var rejected: Array[Dictionary] = []
	var log_lines: Array[String] = []
	var queued_days: int = 0
	var queued_events: Array[String] = []
	var reading: Dictionary = {}  ## last DivinationRegistry.cast payload, if any
	## Set by EventMachine only after the choice passes every core preflight.
	## An empty applied list is not enough to tell: valid chance effects may all
	## miss, while an invalid choice must not be narrated or dequeued.
	var resolved := false


## Migrate the playable copy after checksum validation. Do not debit old
## purses or round them again when saving and reloading.
static func restore_purse(state: WorldState) -> void:
	state.coins = Market.Silver.up(state.coins)
	for basis in state.purchases.values():
		if basis is Dictionary and basis.has("unit"):
			basis.unit = Market.Silver.price(int(basis.unit))


## Record the departure and the first completed wish in this lifetime.
## Loading a pre-achievement save must not invent a date for an old meeting.
func record_wish(state: WorldState, db: ContentDb, restoring := false) -> bool:
	var goal := JourneyGuide.goal_for(state, db)
	var target := str(goal.get("target", ""))
	var kind := str(goal.get("type", ""))
	if kind not in ["reach", "network"] or not db.get_record(target).has("coord"):
		return false
	var origin := str(state.character.get("start_city", state.start_city))
	if origin.is_empty():
		origin = state.start_city
	if origin.is_empty():
		origin = db.get_record(str(state.character.get("archetype_id", ""))).get("start", "")
	if not db.get_record(origin).has("coord"):
		return false
	var start := maxi(0, state.jdn - state.days_elapsed)
	var key := "wish." + kind + "." + target
	if not state.flags.get(key, false):
		state.flags[key] = true
		state.notebook.push_front(Notebook.entry("wish", kind, origin, start, -1, target))
	if not state.active_journey.is_empty() or state.flags.get("earned." + key, false):
		return false
	if not JourneyGuide.achieved(state, goal):
		return false
	# An entry scene may itself cost days. Date the achievement by the
	# completed passage or meeting, even when the notice appears later.
	var day := 0 if restoring else state.jdn
	if kind == "reach":
		for leg in state.journey_legs:
			if leg.get("to") == target:
				day = int(leg.get("arrival_jdn", leg.get("jdn", day)))
				break
	else:
		for row in state.notebook:
			if row.kind == "event" and row.city == target and row.id == "ev-thread-" + target:
				day = row.jdn
				break
	state.flags["earned." + key] = true
	_remember(state, Notebook.entry("achievement", kind, target, day, -1, origin))
	return not restoring


func execute(state: WorldState, effects: Array, ctx: Dictionary = {}) -> EffectResult:
	return _run(state, effects, ctx)


## For itinerary simulations on a scratch copy only. Ordinary goto also
## records a visit, which must never be inferred from a price estimate.
func project_stop(preview_state: WorldState, city: String, coins: int, jdn: int) -> void:
	preview_state.city = city
	preview_state.coins = coins
	preview_state.jdn = jdn


## Same code path as execute(), on a deep copy. Two implementations would drift.
func preview(state: WorldState, effects: Array, ctx: Dictionary = {}) -> EffectResult:
	return _run(state.duplicate_state(), effects, ctx)


func _run(state: WorldState, effects: Array, ctx: Dictionary) -> EffectResult:
	var res := EffectResult.new()
	var rng: Rng = ctx.get("rng", Rng.new(state.seed))
	var event_id: String = ctx.get("event_id", "anon")
	if CityLifeCore.retired(state):
		for effect in effects: res.rejected.append(effect)
		return res

	# Capture the decision before it can consume days or move the traveller.
	var place := state.city
	var date := state.jdn
	var balance := state.coins
	var decision: Dictionary
	if ctx.has("notebook_choice"):
		var route := str(state.active_journey.get("route", ""))
		decision = Notebook.entry("event", event_id, place, date, ctx.notebook_choice, route)
		_remember(state, decision)
	for i in effects.size():
		var e: Dictionary = effects[i]
		if not e.has("op"):
			push_error("Effect missing 'op' at index %d of %s" % [i, event_id])
			continue
		if not e.has("reason") or String(e["reason"]).is_empty():
			# G10. Enforced at runtime as well as in schema because an effect
			# without a reason makes "why did my coins change" unanswerable.
			push_error("Effect '%s' missing 'reason' at %s[%d]" % [e["op"], event_id, i])
			continue

		var chance := float(e.get("chance", 1.0))
		if chance < 1.0:
			var roll := rng.fork("%s:%d" % [event_id, i]).next()
			if roll >= chance:
				res.rejected.append(e)
				continue

		if _apply(state, e, res, place):
			if e.op == "field_note":
				var recorded := state.jdn if e.get("receipt",false) else date
				var row := Notebook.entry("field", e.id, place, recorded, -1, str(e.get("source","")))
				if e.has("deal"):
					row["deal"] = e.deal
				if e.get("receipt",false) and decision.is_empty():
					decision = row
				_remember(state, row)
			elif e.op == "lead":
				_remember(state, Notebook.entry("lead", e.id, place, date, -1, str(e.value)))
			elif e.op == "reveal_route" and e.has("origin"):
				_remember(state, Notebook.entry("route", e.value, place, date, -1, e.origin))
			elif e.op == "flag" and str(e.value).begins_with("soundings."):
				var fact := str(e.value).trim_prefix("soundings.")
				if fact in Notebook.SOUNDINGS:
					_remember(state, Notebook.entry("soundings", fact, place, date))
			res.applied.append(e)
			res.log_lines.append("%s:%s" % [e["op"], e["reason"]])
		else:
			res.rejected.append(e)

	if not decision.is_empty() and event_id.begins_with("ev-voyage-") and event_id.get_slice("-",3).begins_with("5"):
		decision["legs"] = state.journey_legs.size()
		decision["closed"] = state.jdn

	# Save the actual net change, including capped payments. Reading an old
	# journal after a price revision must never recalculate a past transaction.
	if not decision.is_empty() and balance != state.coins:
		decision["coin_delta"] = state.coins - balance
	return res


## The caller records only information acquired explicitly in the market.
func remember_quote(state: WorldState, row: Dictionary) -> void:
	_remember(state, row)


func _remember(state: WorldState, row: Dictionary) -> void:
	if row not in state.notebook:
		state.notebook.append(row)


func _apply(state: WorldState, e: Dictionary, res: EffectResult, place: String) -> bool:
	var op := String(e["op"])
	var val: Variant = e.get("value", null)
	var id := String(e.get("id", ""))

	if CityLifeCore.retired(state):
		return false
	match op:
		"city_work", "day_work":
			if typeof(val) != TYPE_DICTIONARY or String(val.get("city", "")) != state.city:
				return false
			var quote: Dictionary
			if op == "day_work":
				quote = CityLifeCore.day_quote(state, int(val.get("days", 0)), val.get("job") == "team")
				if quote.is_empty() or quote != val or state.coins > COIN_MAX - int(quote.income):
					return false
			else:
				quote = CityLifeCore.work_quote(state, String(val.get("job", "")), int(val.get("months", 0)))
				if not quote.get("ok", false): return false
			if op == "day_work":
				state.city_life["work_credit"] = quote.credit
			var record := quote.duplicate(true)
			record.erase("credit")
			record.erase("ok")
			record["city"] = state.city
			record["start_jdn"] = state.jdn
			state.jdn += int(quote.days)
			state.days_elapsed += int(quote.days)
			res.queued_days += int(quote.days)
			record["end_jdn"] = state.jdn
			state.coins = mini(COIN_MAX, state.coins + int(quote.income))
			state.city_reputation[state.city] = state.reputation("city", state.city) + int(quote.reputation)
			var history: Array = state.city_life.get("work_history", [])
			history.append(record)
			state.city_life["work_history"] = history
		"city_borrow":
			if not CityLifeCore.blocked_reason(state).is_empty() or CityLifeCore.debt_due(state) > 0:
				return false
			if state.coins > COIN_MAX - CityLifeCore.PRINCIPAL: return false
			state.coins += CityLifeCore.PRINCIPAL
			state.city_life["debt"] = {"city": state.city, "borrowed_jdn": state.jdn,
				"due_jdn": state.jdn + CityLifeCore.days_for_months(state.jdn, 12),
				"principal": CityLifeCore.PRINCIPAL, "repayment": CityLifeCore.PRINCIPAL + CityLifeCore.LOAN_FEE}
		"city_repay":
			var due := CityLifeCore.debt_due(state)
			if not CityLifeCore.blocked_reason(state).is_empty() or due <= 0 or state.coins < due:
				return false
			state.coins -= due
			state.city_life["debt"] = {}
		"retire_journey":
			if not CityLifeCore.blocked_reason(state).is_empty() or String(val) not in ["failed", "settled"]:
				return false
			state.city_life["ending"] = {"kind": String(val), "city": state.city, "jdn": state.jdn}
		"coins":
			var delta := int(val)
			if delta < 0 and state.coins + delta < 0:
				return false  # cannot go into debt; author should gate with `when`
			# Clamp the top as well. Normal play never approaches it, but a save
			# file is editable, and an overflowed purse wraps to a NEGATIVE
			# balance — a state nothing in the game can recover from.
			if delta > 0 and state.coins > COIN_MAX - delta:
				state.coins = COIN_MAX
			else:
				state.coins += delta
		"days":
			var d := int(val)
			state.days_elapsed += d
			state.jdn += d
			res.queued_days += d
		"vitality":
			if bool(state.life.get("deceased", false)):
				return false
			state.life["vitality"] = clampi(
				int(state.life.get("vitality", 100)) + int(val), 0, 100)
		"life_stage":
			var stage := String(val)
			# `deceased` is a compound terminal transition and may only be
			# entered through the death op, which also records cause and date.
			if stage not in MortalityCore.VALID_STAGES or stage == MortalityCore.DECEASED \
					or bool(state.life.get("deceased", false)):
				return false
			state.life["stage"] = stage
			state.life["stage_since_jdn"] = state.jdn
		"condition_add":
			if typeof(val) != TYPE_DICTIONARY or String(val.get("id", "")).is_empty():
				return false
			var conditions: Array = state.life.get("conditions", [])
			var condition_id := String(val.get("id", ""))
			for condition in conditions:
				if String(condition.get("id", "")) == condition_id:
					condition["severity"] = maxi(int(condition.get("severity", 1)),
						int(val.get("severity", 1)))
					state.life["conditions"] = conditions
					return true
			conditions.append((val as Dictionary).duplicate(true))
			state.life["conditions"] = conditions
		"condition_remove":
			var remove_id := String(val)
			var existing: Array = state.life.get("conditions", [])
			var kept: Array = []
			for condition in existing:
				if String(condition.get("id", "")) != remove_id:
					kept.append(condition)
			if kept.size() == existing.size():
				return false
			state.life["conditions"] = kept
		"prepare_legacy":
			state.life["legacy_prepared"] = bool(val)
		"death":
			if bool(state.life.get("deceased", false)):
				return false
			state.life["deceased"] = true
			state.life["stage"] = MortalityCore.DECEASED
			state.life["stage_since_jdn"] = state.jdn
			state.life["death_jdn"] = state.jdn
			state.life["cause"] = String(val)
		"legacy_archive":
			if typeof(val) != TYPE_DICTIONARY:
				return false
			var volumes: Array = state.legacy.get("volumes", [])
			volumes.append((val as Dictionary).duplicate(true))
			state.legacy["volumes"] = volumes
		"goods":
			var n: int = state.goods.get(id, 0) + int(val)
			if n < 0:
				return false
			if n == 0:
				state.goods.erase(id)
				if id == "tea":
					state.flags.erase("trail.wrapped")
				# An empty hold has no cost basis. Leaving a stale one behind
				# would price the next lot of this good at the old figure.
				state.purchases.erase(id)
			else:
				state.goods[id] = n
				var prev: Dictionary = state.purchases.get(id, {})
				if int(val) > 0:
					# Provenance: units granted here are braked from resale in
					# this city (GDD §9.2). Per-city counts, not a scalar: a
					# second grant elsewhere must not move the mark, and one
					# market buy must not wipe it (both were live exploits).
					var g: Dictionary = prev.get("granted", {})
					g[state.city] = int(g.get(state.city, 0)) + int(val)
					prev["granted"] = g
					state.purchases[id] = prev
				elif int(val) < 0:
					# Deliver the paid unit named by the contract. Other removals
					# still consume gifts first, preserving their city of origin.
					var left := -int(val)
					var g: Dictionary = prev.get("granted", {})
					for c in ([] if e.get("delivered", false) else g.keys()):
						if left <= 0:
							break
						var have := int(g[c])
						var take := mini(have, left)
						left -= take
						if have - take > 0:
							g[c] = have - take
						else:
							g.erase(c)
					if g.is_empty():
						prev.erase("granted")
					if prev.has("bought") and left > 0:
						var held := int(prev.bought)
						var total := int(prev.get("total", int(prev.get("unit", 0)) * held))
						# Allocate whole half-silver units; preserve total cost as
						# mixed lots are sold, delivered or lost on the road.
						for i in mini(left, held):
							total -= int(prev.unit)
							held -= 1
							if held > 0:
								prev.unit = Market.Silver.share(total, held)
						prev.bought = held
						prev.total = total
					if e.get("delivered", false) or int(prev.get("bought", 0)) == 0:
						prev.erase("freight")
					state.purchases[id] = prev
		"item":
			if String(val) not in state.items:
				state.items.append(String(val))
		"remove_item":
			state.items.erase(String(val))
		"cargo_slots":
			state.cargo_slots = maxi(0, state.cargo_slots + int(val))
		"reputation":
			var scope := String(e.get("scope", "city"))
			var key := id if not id.is_empty() else state.city
			var t: Dictionary = state.city_reputation if scope == "city" else state.band_reputation
			t[key] = int(t.get(key, 0)) + int(val)
		"faith":
			state.faith = String(val)
		"language":
			if String(val) not in state.languages:
				state.languages.append(String(val))
		"fate":
			# GDD: fate bars are 0-31 individual-values. Clamp, never wrap.
			var k := id if not id.is_empty() else "travel"
			state.fate[k] = clampi(int(state.fate.get(k, 0)) + int(val), 0, 31)
		"unlock_route":
			if String(val) not in state.unlocked_routes:
				state.unlocked_routes.append(String(val))
			# An open road is necessarily a known road. Keeping map intel in
			# sync here prevents a route from being usable while invisible.
			state.revealed[String(val)] = maxi(1, int(state.revealed.get(String(val), 0)))
		"reveal_map":
			var cur: int = state.revealed.get(String(val), 0)
			state.revealed[String(val)] = mini(cur + 1, 3)
		"reveal_city", "reveal_route":
			var reveal_id := String(val)
			var level := clampi(int(e.get("level", 1)), 1, 3)
			state.revealed[reveal_id] = maxi(level, int(state.revealed.get(reveal_id, 0)))
		"queue_event":
			var queued_id := String(val)
			if queued_id.is_empty():
				return false
			state.pending_events.append(queued_id)
			res.queued_events.append(queued_id)
		"dequeue_event":
			var expected := String(val)
			if state.pending_events.is_empty():
				return false
			if not expected.is_empty() and state.pending_events[0] != expected:
				return false
			state.pending_events.remove_at(0)
		"active_event":
			state.active_event = String(val)
		"pursuit":
			if not val is Dictionary or val.get("kind") not in ["free", "none", "voyage", "city", "wish", "lead"]:
				return false
			state.pursuit = {"kind":val.kind, "id":str(val.get("id", ""))}
		"field_note":
			if not Notebook.valid_field(id) or state.flags.get("field." + id, false):
				return false
			state.flags["field." + id] = true
			if e.get("remember", false):
				state.memory_days["field." + id] = state.days_elapsed
		"lead":
			const Logbook = preload("res://core/world/voyage_log.gd")
			if not Notebook.is_opening(id) or Logbook.started(state, id) or not val is String or val.is_empty():
				return false
			if val in Logbook.lead_sources(state, id, place):
				return false
			if not state.leads.has(id):
				state.leads[id] = {}
			if not state.leads[id].has(place):
				state.leads[id][place] = val
		"fire_event":
			state.once_fired[String(val)] = true
		"journey":
			if typeof(val) != TYPE_DICTIONARY:
				return false
			state.active_journey = (val as Dictionary).duplicate(true)
		"end_journey":
			if not state.active_journey.is_empty() and not state.journey_legs.is_empty():
				# Encounters can add days after goto recorded the base travel time.
				state.journey_legs.back()["arrival_jdn"] = state.jdn
				var apprentice := str(state.active_journey.get("apprentice",""))
				if apprentice.begins_with("craft.") and Notebook.valid_field(apprentice):
					_remember(state,Notebook.entry("field",apprentice,state.city,state.jdn,-1,state.city))
			state.active_journey.clear()
		"recovery":
			var bucket := id if not id.is_empty() else "general"
			var facts: Array = state.recovery.get(bucket, [])
			facts.append(val)
			state.recovery[bucket] = facts
		"learn_divination":
			if String(val) not in state.learned_divinations:
				state.learned_divinations.append(String(val))
		"flag":
			state.flags[String(val)] = true
			if e.get("remember", false) and not state.memory_days.has(String(val)):
				state.memory_days[String(val)] = state.days_elapsed
		"unflag":
			state.flags.erase(String(val))
		"goto":
			# Arrival is the only moment a city becomes part of the journey, so
			# the record is kept here rather than by whoever happens to move the
			# player. The origin is captured on the first move: a run starts with
			# the player already standing somewhere, and that first city belongs
			# in the book too.
			var dest := String(val)
			if not state.city.is_empty() and dest != state.city:
				var leg := {"from": state.city, "to": dest, "jdn": state.jdn}
				if state.active_journey.get("destination") == dest and state.active_journey.get("origin") == state.city:
					for field in ["mode","route","cost","departure_jdn","credit","shared_seats"]:
						if state.active_journey.has(field): leg[field] = state.active_journey[field]
				state.journey_legs.append(leg)
			if state.start_city.is_empty() and not state.city.is_empty():
				state.start_city = state.city
				state.visited.append(state.city)
			if dest not in state.visited:
				state.visited.append(dest)
			state.city = dest
			if state.pursuit.get("kind") == "city" and state.pursuit.get("id") == dest:
				state.pursuit = {"kind":"none", "id":""}
		"leg":
			# The longest single road walked, for the epilogue's {longestRoute}.
			# Ties keep the first: the road that was hard *first* is the one a
			# traveller tells stories about.
			var km := int(val)
			if km > int(state.longest_leg.get("km", 0)):
				state.longest_leg = {
					"route": String(e.get("id", "")),
					"km": km,
					"days": int(e.get("days", 0)),
				}
		"bought":
			# Cost basis, kept as a running average so that selling a mixed lot
			# cannot be gamed by ordering. The average runs over BOUGHT units
			# only — a free grant must not water the basis down, or a
			# loss-making sale would record a phantom profit in {richestTrade}.
			# Erased by the goods op when the last unit leaves the hold. The
			# market unit is NOT a grant: the goods op stamped it in this city,
			# and this op takes that stamp back — a purchase can neither wipe
			# nor launder any other unit's grant.
			var bid := String(e.get("id", ""))
			var unit := int(val)
			var prev: Dictionary = state.purchases.get(bid, {})
			var bought_cnt := int(prev.get("bought", 0)) + 1
			var old_unit := int(prev.get("unit", 0))
			var total := int(prev.get("total", old_unit * (bought_cnt - 1))) + unit
			var out := {"band": String(e.get("band", "")), "unit": Market.Silver.share(total, bought_cnt),
				"total": total, "bought": bought_cnt}
			out["origin"] = state.city
			if prev.has("freight"):
				out["freight"] = prev.freight
			if prev.has("granted"):
				var g: Dictionary = prev["granted"]
				var c := String(state.city)
				var cnt := int(g.get(c, 0)) - 1
				if cnt > 0:
					g[c] = cnt
				else:
					g.erase(c)
				if not g.is_empty():
					out["granted"] = g
			state.purchases[bid] = out
		"freight":
			var basis: Dictionary = state.purchases.get(id, {})
			if val == null:
				return basis.erase("freight")
			if not Market.Freight.active(state).is_empty() or basis.get("origin") != state.city \
					or basis.has("granted") or int(basis.get("bought", 0)) < 1 \
					or not Market.Freight.valid_terms(val, id, state.jdn) or val.origin != state.city or val.issued != state.jdn:
				return false
			basis["freight"] = val.duplicate()
		"trade":
			# The best single sale, for {richestTrade}. Losses are ignored — the
			# field asks what the player is remembered for, not their worst day.
			var profit := int(val)
			if profit > int(state.best_trade.get("profit", 0)):
				state.best_trade = {"good": String(e.get("id", "")), "profit": profit}
		"sticker":
			if String(val) not in state.stickers:
				state.stickers.append(String(val))
		"codex":
			if String(val) not in state.codex:
				state.codex.append(String(val))
		"recruit":
			var rid := String(val)
			for m in state.retainers:
				if String(m.get("id", "")) == rid:
					return false          # already travelling with you
			if not state.city.is_empty() and not rid.is_empty():
				state.flags["recruited." + state.city] = true
			if rid.begins_with("npc-"):
				_remember(state,Notebook.entry("field","companion."+rid,state.city,state.jdn))
			state.retainers.append({
				"id": rid,
				"joined_jdn": state.jdn,
				"mood": 16,               # 0-31, like every other bar
				"present": true,
				"seal": 3,
			})
		"dismiss":
			var rid2 := String(val)
			var idx := -1
			for i in state.retainers.size():
				if String(state.retainers[i].get("id", "")) == rid2:
					idx = i
					break
			if idx < 0:
				return false
			state.retainers.remove_at(idx)
		"retainer_mood":
			var rid3 := id if not id.is_empty() else String(val)
			for m in state.retainers:
				if String(m.get("id", "")) == rid3:
					m["mood"] = clampi(int(m.get("mood", 16)) + int(val), 0, 31)
					return true
			return false
		"reveal_birth":
			if id.is_empty():
				return false
			for m in state.retainers:
				if String(m.get("id", "")) == id:
					# The seal counts DOWN toward full knowledge (GDD §11.4).
					m["seal"] = maxi(0, int(m.get("seal", 3)) - maxi(1, int(val)))
					return true
			return false
		"etiquette":
			# Per-culture-region familiarity (CODE_PLAN §3.2). Level 0 = outsider,
			# higher values grant access to culturally-gated choices.
			var region := String(e.get("scope", ""))
			if region.is_empty():
				push_error("etiquette effect missing scope")
				return false
			state.etiquette[region] = clampi(int(state.etiquette.get(region, 0)) + int(val), 0, 31)
		_:
			push_error("Unknown effect op: %s" % op)
			return false
	return true
