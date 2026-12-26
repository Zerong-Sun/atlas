class_name EventMachine
extends RefCounted

const Logbook = preload("res://core/world/voyage_log.gd")
const FirstFour = preload("res://core/character/first_four.gd")
const Letters = preload("res://core/narrative/letters.gd")
const Trades = preload("res://core/character/trade_stories.gd")

## Picks and resolves events. See docs/CODE_PLAN.md §6.

var db: ContentDb
var conditions: ConditionEvaluator
var executor: EffectExecutor
var _market: Market


func _init(p_db: ContentDb, p_cond: ConditionEvaluator, p_exec: EffectExecutor) -> void:
	db = p_db
	conditions = p_cond
	executor = p_exec


static func played(state: WorldState, id: String) -> bool:
	if state.once_fired.get(id, false):
		return true
	if not id.begins_with("ev-voyage-"):
		return false
	# A legacy finale also closes the opening and all stale branch flags.
	var opening := "ev-voyage-" + id.get_slice("-", 2) + "-1"
	return Logbook.started(state, opening) if id == opening else Logbook.completed(state, opening)


## Only plain directions can be read inline. Extra conditions, costs or
## decisions must use the normal event dialog, even on a street-view id.
static func inline_street(page: Dictionary, city: String) -> bool:
	if page.get("id", "") != "ev-thread-" + city + "-view" or page.get("once", false):
		return false
	var choices: Array = page.get("choices", [])
	if choices.size() != 1:
		return false
	var choice: Dictionary = choices[0]
	for key in choice:
		if key not in ["label", "resultText", "effects"]:
			return false
	var effects: Array = choice.get("effects", [])
	return effects.size() == 1 and effects[0].get("op") == "reveal_map" and effects[0].get("value") == city


## Static city sites and the current traveller's offer share one lookup.
func site(id: String, state: WorldState) -> Dictionary:
	if id.begins_with(Letters.PREFIX):
		var letter := Letters.offer(state)
		return letter if letter.get("id") == id else {}
	if not id.begins_with(Trades.PREFIX):
		return FirstFour.page(db.get_record(id), FirstFour.line_of(state.character), state.flags)
	var trade := Trades.offer(state)
	return trade if trade.get("id", "") == id else {}


func candidates(kind: String, state: WorldState, ctx: Dictionary = {}) -> Array:
	var out: Array = []
	for e in db.get_table("events"):
		if e.get("kind", "") != kind:
			continue
		if e.get("once", false) and played(state, e["id"]):
			continue
		if not conditions.evaluate(e.get("when", {}), state, ctx):
			continue
		out.append(e)
	return out


## Deterministic pick: the fork label includes the location and the day, so the
## same arrival on the same date always yields the same encounter, and a player
## cannot reroll an event by re-entering a city.
func pick(kind: String, state: WorldState, rng: Rng, ctx: Dictionary = {}) -> Dictionary:
	var list := candidates(kind, state, ctx)
	if list.is_empty():
		return {}
	list.sort_custom(func(a, b): return int(b.get("priority", 0)) < int(a.get("priority", 0)))
	var top: Array = list.filter(func(e): return int(e.get("priority", 0)) == int(list[0].get("priority", 0)))
	var label := "event:%s:%s:%s" % [kind, state.city, str(ctx.get("jdn", 0))]
	return top[rng.fork(label).next_int(top.size())]


## Return a key so the dialog can change language without replaying an effect.
func prior_response(ev: Dictionary, state: WorldState) -> String:
	var id := String(ev.get("id", ""))
	var first := "ev-thread-" + state.city
	if id == first + "-return" and state.once_fired.get(first, false):
		var prefix := "thread.choice." + state.city + "."
		# Older saves record a meeting but no option. Never invent a memory.
		if state.flags.has(prefix + "0") != state.flags.has(prefix + "1"):
			var choices: Array = db.get_record(first).get("choices", [])
			if choices.size() == 2:
				return choices[int(state.flags.has(prefix + "1"))].get("resultText", "")
	if id.begins_with(Trades.PREFIX) and state.flags.has("trade.started"):
		var stage := "share" if state.flags.has("trade.share") else "cash"
		if id.get_slice(":", 2) == stage and Trades.offer(state).get("id") == id:
			var option := "b" if stage == "share" else "a"
			return "trade.%s.open.%s.result" % [id.get_slice(":", 1), option]
	return ""


## Rebuild from the live state both when drawing the button and on press.
## Never write a particular day's price into a shared event record.
func _choice_state(ch: Dictionary, state: WorldState, ctx: Dictionary) -> Dictionary:
	var visible := conditions.evaluate(ch.get("showWhen", null), state, ctx)
	var needs = ch.get("needs", null)
	var ok := conditions.evaluate(needs, state, ctx)
	var reasons: Array = [] if ok else conditions.explain(needs, state, ctx)
	if ch.has("purchase"):
		if _market == null:
			_market = Market.new(db)
		var offer := _market.story_offer(ch.purchase, state)
		if offer.is_empty():
			return {"choice":ch, "visible":false, "enabled":false, "reasons":[]}
		ch = ch.duplicate()
		ch["offer"] = offer
		ch["effects"] = offer.effects + ch.effects
		if state.coins < offer.total:
			reasons.append("explain.need_coins:" + Market.Silver.text(offer.total))
			ok = false
		if not offer.fits:
			reasons.append("trade.no_cargo_room:%d" % offer.bulk)
			ok = false
	return {"choice":ch, "visible":visible, "enabled":visible and ok, "reasons":reasons}


## Which choices the player may take, and why the others are barred.
func choice_states(ev: Dictionary, state: WorldState, ctx: Dictionary = {}) -> Array:
	var out: Array = []
	for ch in ev.get("choices", []):
		out.append(_choice_state(ch, state, ctx))
	return out


func choose(ev: Dictionary, index: int, state: WorldState, rng: Rng, ctx: Dictionary = {}) -> EffectExecutor.EffectResult:
	if String(ev.get("id", "")).begins_with(Letters.PREFIX) and ev != Letters.offer(state):
		return EffectExecutor.EffectResult.new()
	if String(ev.get("id", "")).begins_with(Trades.PREFIX) and ev != Trades.offer(state):
		return EffectExecutor.EffectResult.new()
	var id: String = ev.get("id", "")
	var revised: bool = id in FirstFour.SETTLEMENTS and state.flags.get(FirstFour.UNLOAD, false)
	if ev.has("personal") or ev.has("ferry") or revised:
		if ev != FirstFour.page(db.get_record(id), FirstFour.line_of(state.character), state.flags):
			return EffectExecutor.EffectResult.new()
	var choices: Array = ev.get("choices", [])
	if index < 0 or index >= choices.size():
		push_error("choice index %d out of range for %s" % [index, ev.get("id", "?")])
		return EffectExecutor.EffectResult.new()
	var ch: Dictionary = choices[index]
	# A queued consequence is already committed by an earlier resolved choice;
	# its original candidate condition must not make it impossible later.
	# Ordinary UI references are not committed and must be revalidated.
	if not bool(ctx.get("event_committed", false)) \
			and not conditions.evaluate(ev.get("when", null), state, ctx):
		push_error("event %s is no longer available" % ev.get("id", "?"))
		return EffectExecutor.EffectResult.new()
	var option := _choice_state(ch, state, ctx)
	ch = option.choice
	if not option.visible:
		push_error("choice %d of %s is hidden" % [index, ev.get("id", "?")])
		return EffectExecutor.EffectResult.new()

	# A once-event that already fired must not resolve again. pick() filters on
	# once_fired, but a city screen offering its sites directly bypasses pick —
	# so re-entering an explored place re-applied its effects. Idempotent ops
	# (codex, sticker) hid this; `coins` and `days` would have stacked.
	if ev.get("once", false) and played(state, ev.get("id", "")):
		return EffectExecutor.EffectResult.new()

	if not option.enabled:
		if ch.has("purchase"):
			return EffectExecutor.EffectResult.new()
		push_error("choice %d of %s is not available" % [index, ev.get("id", "?")])
		return EffectExecutor.EffectResult.new()
	# Learning is a gameplay gate, not merely a presentation convention.
	# Preflight every outcome branch before any fee, random cast, or other
	# effect can apply. This also closes authored pass/fail learning bypasses.
	var outcome_lists: Array = [
		ch.get("effects", []),
		ch.get("pass", {}).get("effects", []),
		ch.get("fail", {}).get("effects", []),
	]
	for outcome in outcome_lists:
		for effect in outcome:
			if String(effect.get("op", "")) != "learn_divination":
				continue
			var learning := String(effect.get("value", ""))
			if learning not in state.learned_divinations \
					and String(ctx.get("lesson_passed", "")) != learning:
				push_error("choice %d of %s requires passed lesson '%s'" % [
					index, ev.get("id", "?"), learning])
				return EffectExecutor.EffectResult.new()

	var effects: Array = []
	var reading: Dictionary = {}

	# Cast through the open registry when a choice names a method. Authored
	# pass/fail branches remain as narrative extras after the cast effects.
	if ch.has("divination"):
		var mid := String(ch["divination"])
		if mid not in state.learned_divinations:
			push_error("divination '%s' used but not learned" % mid)
			return EffectExecutor.EffectResult.new()

		var dctx := DivinationContext.new(state, rng.fork("divcast:%s:%s" % [ev.get("id", "?"), str(index)]))
		dctx.jdn = state.jdn
		dctx.subject = String(ch.get("subject", ctx.get("subject", state.city)))
		if dctx.subject == "$to":
			# Road encounters can survive a save between departure and arrival.
			dctx.subject = str(state.active_journey.get("destination", ctx.get("to", state.city)))
		dctx.question = String(ch.get("question", ""))
		dctx.spread = String(ch.get("spread", ""))
		dctx.exit_a = String(ch.get("exit_a", ctx.get("exit_a", "")))
		dctx.exit_b = String(ch.get("exit_b", ctx.get("exit_b", "")))
		dctx.birthdate_jdn = int(ctx.get("birthdate_jdn", state.birthdate_jdn))

		reading = DivinationRegistry.cast(mid, dctx)
		for e in reading.get("effects", []):
			effects.append(e)

		var fate_key := "rapport"
		var conf := 0.7
		var d := db.get_record(mid)
		if not d.is_empty():
			conf = float(d.get("outputs", {}).get("confidence", 0.7))
		var chance := divination_success_chance(conf, int(state.fate.get(fate_key, 15)))
		var roll := rng.fork("div:%s:%s" % [ev.get("id", "?"), str(index)]).next()
		var branch: String = "pass" if roll < chance else "fail"
		for e in ch.get(branch, {}).get("effects", []):
			var ee: Dictionary = e.duplicate(true)
			if ee.get("value") is String and ee["value"] == "$subject":
				ee["value"] = dctx.subject
			effects.append(ee)
	else:
		effects = ch.get("effects", []).duplicate()
	if ev.get("once", false):
		if ev.get("id") == "ev-thread-" + state.city:
			effects.append({"op": "flag", "value": "thread.choice.%s.%d" % [state.city, index],
				"reason": "local-contact"})
		effects.append({
			"op": "fire_event",
			"value": String(ev.get("id", "")),
			"reason": "once-event-resolved",
		})

	if str(ev.get("id", "")).begins_with("ev-voyage-"):
		effects.append_array(preload("res://core/world/voyage_log.gd").on_choice(ev, state, db))
	effects.append_array(Letters.on_choice(str(ev.get("id", "")), index, state))
	var effect_ctx := ctx.duplicate(true)
	effect_ctx["rng"] = rng
	effect_ctx["event_id"] = ev.get("id", "anon")
	# Only a validated choice writes a page. Queued encounters, opening a
	# dialog, reading a result and effect previews are not choices.
	if ev.has("title") and ev.has("id"):
		effect_ctx["notebook_choice"] = index
	var res := executor.execute(state, effects, effect_ctx)
	res.reading = reading
	res.resolved = true
	return res


## Never 0%, never 100%. GDD §4.2: a "下下" fate is a different game, not a
## lost one — it must keep a real chance, and "上上" must keep a real risk.
static func divination_success_chance(confidence: float, fate_value: int) -> float:
	return clampf(confidence * (0.6 + 0.4 * fate_value / 31.0), 0.05, 0.95)
