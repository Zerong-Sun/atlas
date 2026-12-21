class_name JourneyGuide
extends RefCounted

const FirstFour = preload("res://core/character/first_four.gd")
const VoyageLog = preload("res://core/world/voyage_log.gd")

## Older sheets can retain the starting city without a copy of the wish.
static func goal_for(state: WorldState, db: ContentDb) -> Dictionary:
	var goal: Variant = state.character.get("goal")
	if goal is Dictionary and not goal.is_empty():
		return goal
	var archetype := db.get_record(String(state.character.get("archetype_id", "")))
	var regional: Dictionary = archetype.get("regionalStart", {})
	var origin := str(state.character.get("start_city", state.start_city))
	if not origin.is_empty() and origin == regional.get("start"):
		return regional.goal
	return archetype.get("goal", {})


## A meeting belongs to the city where it happened.
static func achieved(state: WorldState, goal: Dictionary) -> bool:
	var target := String(goal.get("target", ""))
	if target.is_empty():
		return false
	if goal.get("type") != "network":
		return target in state.visited
	var first := "ev-thread-" + target
	if state.once_fired.get(first, false) or state.once_fired.get(first + "-return", false) \
			or state.flags.get("fl-local-" + target, false) or state.flags.get("recruited." + target, false):
		return true
	if state.flags.get("trade.network", false):
		var role := String(state.character.get("archetype_id", ""))
		for stage in ["cash", "share"]:
			if state.once_fired.get("ev-trade:%s:%s:%s" % [role, stage, target], false):
				return true
	return false


const Routes = preload("res://core/world/known_routes.gd")


static func valid(state: WorldState, db: ContentDb, kind: String, id: String) -> bool:
	match kind:
		"free", "none":
			return id.is_empty()
		"voyage":
			return not VoyageLog.pending(state, db, id).is_empty()
		"city":
			return id != state.city and (int(state.revealed.get(id, 0)) > 0 or id in state.visited) \
				and db.get_record(id).has("coord")
		"wish":
			var goal := goal_for(state, db)
			return goal.get("target") == id and (not achieved(state, goal) or (
				not FirstFour.line_of(state.character).is_empty() and not FirstFour.finished(state)))
		"lead":
			return state.leads.has(id) and not VoyageLog.started(state, id) \
				and id.begins_with("ev-voyage-") and id.ends_with("-1") and db.get_record(id).has("when")
	return false


static func reconcile(state: WorldState, db: ContentDb, executor: EffectExecutor) -> void:
	if not state.pursuit.is_empty() and not valid(state, db, str(state.pursuit.get("kind", "")), str(state.pursuit.get("id", ""))):
		executor.execute(state, [VoyageLog.bookmark("none")])


static func _site(id: String, city: String) -> Dictionary:
	return {"kind":"explore","site":id,"entry":"site","target":city}


static func _scene(scene: Dictionary, state: WorldState, db: ContentDb,
		conditions: ConditionEvaluator, travel: Travel, ctx: Dictionary) -> Dictionary:
	var dest: String = scene.when.cities[0]
	var step: Dictionary
	if dest != state.city:
		step = Routes.toward(travel, state, dest)
	elif scene.id in db.get_record(dest).get("sites", []) and not state.once_fired.get(scene.id, false) \
			and conditions.evaluate(scene.when, state, ctx):
		step = _site(scene.id, dest)
	else:
		step = {"kind":"blocked","entry":"bag","target":dest,"reasons":conditions.explain(scene.when, state, ctx)}
	step["opening"] = VoyageLog.first_id(scene)
	var task := FirstFour.task_key(scene.id)
	if not task.is_empty():
		step["task"] = task
	step["evidence"] = VoyageLog.previous_choice(scene, state, db).get("label", "")
	return step


## The first part of a distant lead can be checked without learning the
## remaining roads. Never reveal the whole itinerary on the map.
static func follow_up(state: WorldState, db: ContentDb, conditions: ConditionEvaluator,
		travel: Travel, ctx: Dictionary) -> Dictionary:
	for end in VoyageLog.entries(state, db, true):
		if state.city not in end.when.cities:
			continue
		var line := str(end.id).get_slice("-", 2)
		for other in VoyageLog.HANDOFFS.get(line, []):
			var opening := "ev-voyage-%s-1" % other
			var scene := VoyageLog.pending(state, db, opening)
			if scene.is_empty():
				if VoyageLog.started(state, opening):
					continue
				scene = db.get_record(opening)
			if scene.is_empty():
				continue
			var step := _scene(scene, state, db, conditions, travel, ctx)
			if line == "coast8" and scene.id == opening and not state.flags.has("soundings.checked"):
				step = Routes.toward(travel, state, "kilwa")
				step["opening"] = opening
			if step.kind != "blocked":
				step["source"] = end.id
				return step
	return {}


static func next_step(state: WorldState, city: Dictionary, db: ContentDb,
		conditions: ConditionEvaluator, travel: Travel, ctx: Dictionary,
		month: int) -> Dictionary:
	var block := CityLife.blocked_reason(state)
	if not block.is_empty():
		return {"kind":"resume","entry":"resume","reasons":[block]}
	var kind := str(state.pursuit.get("kind", ""))
	var id := str(state.pursuit.get("id", ""))
	if kind == "free":
		return {"kind":"free","entry":"bag"}
	var line := FirstFour.line_of(state.character)
	if not line.is_empty() and (kind in ["", "none", "wish"]) and not FirstFour.finished(state):
		var opening := FirstFour.opening(line)
		var chapter := VoyageLog.pending(state, db, opening) if VoyageLog.started(state, opening) else db.get_record(opening)
		if not chapter.is_empty():
			return _scene(chapter, state, db, conditions, travel, ctx)
	if kind == "voyage":
		var scene := VoyageLog.pending(state, db, id)
		if not scene.is_empty():
			return _scene(scene, state, db, conditions, travel, ctx)
	if kind == "lead" and valid(state, db, kind, id):
		return _scene(db.get_record(id), state, db, conditions, travel, ctx)
	if kind in ["city","wish"] and valid(state, db, kind, id):
		if state.city != id:
			return Routes.toward(travel, state, id)
		# A network wish still needs a meeting at this stop.
		return _site("ev-thread-" + id, id)
	var active := VoyageLog.entries(state, db)
	if state.pursuit.is_empty() and active.size() == 1:
		return _scene(active[0], state, db, conditions, travel, ctx)
	if state.pursuit.is_empty() and active.size() > 1:
		return {"kind":"choose","entry":"bag"}
	var goal := goal_for(state, db)
	if goal.get("type") == "network" and goal.get("target") == state.city and not achieved(state, goal):
		var meeting := "ev-thread-" + state.city
		if meeting in city.get("sites", []) and conditions.evaluate(db.get_record(meeting).get("when", {}), state, ctx):
			return _site(meeting, state.city)
	for scene in active:
		if state.city in scene.when.cities:
			return _scene(scene, state, db, conditions, travel, ctx)
	for opening in VoyageLog.local_leads(state, db):
		if opening in city.get("sites", []):
			return _scene(db.get_record(opening), state, db, conditions, travel, ctx)
	var handoff := follow_up(state, db, conditions, travel, ctx)
	if not handoff.is_empty():
		return handoff
	if not active.is_empty():
		return {"kind":"choose","entry":"bag"}

	var sites: Array = (city.get("sites", []) as Array).duplicate()
	if city.has("mentorEvent"):
		sites.append(city["mentorEvent"])
	var explored_here := false
	var first_site := ""
	for site_id in sites:
		var event := db.get_record(String(site_id))
		if event.is_empty():
			continue
		var local_id := String(event.get("id", ""))
		if local_id.begins_with("ev-voyage-") and EventMachine.played(state, local_id):
			continue
		if bool(state.once_fired.get(local_id, false)):
			if not local_id.begins_with("ev-voyage-"):
				explored_here = true
		elif first_site.is_empty() and conditions.evaluate(event.get("when", {}), state, ctx):
			first_site = local_id
	if not explored_here and not first_site.is_empty():
		return _site(first_site, state.city)

	var goal_distances := _goal_distances(db, state)
	if not goal_distances.is_empty() and not goal_distances.has(state.city):
		return Routes.toward(travel, state, goal.target)
	var current_distance := int(goal_distances.get(state.city, 9999))
	var best_ready := ""
	var best_ready_score := 1000000
	var best_prepare := ""
	var best_prepare_score := 1000000
	for route in travel.routes_from(state.city):
		if not travel.is_route_known(route, state):
			continue
		var dest := travel.other_end(route, state.city)
		if dest.is_empty():
			continue
		var visited := dest in state.visited
		var distance := int(goal_distances.get(dest, 9999))
		# A return trip is useful when it moves the traveler toward their goal.
		# Otherwise prefer a fresh place over retracing the same road.
		if visited and (distance >= current_distance or distance == 9999):
			continue
		var score := distance * 2 + (1 if visited else 0)
		if score < best_prepare_score:
			best_prepare_score = score
			best_prepare = dest
		for mode in route.get("modes", []):
			if travel.availability(route, state, month, String(mode)).get("ok", false):
				if score < best_ready_score:
					best_ready_score = score
					best_ready = dest
				break
	if not best_ready.is_empty():
		if current_distance < 9999 and best_ready_score >= current_distance * 2 \
				and best_prepare_score <= current_distance * 2 and best_prepare_score < best_ready_score:
			return _road_step(travel, state, best_prepare, month)
		return _road_step(travel, state, best_ready, month)
	if not best_prepare.is_empty():
		return _road_step(travel, state, best_prepare, month)
	if not first_site.is_empty():
		return _site(first_site, state.city)
	return {"kind":"free","entry":"bag"}


static func _road_step(travel: Travel, state: WorldState, dest: String, month: int) -> Dictionary:
	var result := Routes.toward(travel, state, dest)
	# Scenario previews can explicitly request a different departure month.
	if month != WorldClock.new(state.jdn).month() and result.has("route"):
		var road := travel.db.get_record(result.route)
		var q := travel.availability(road, state, month, result.mode)
		result.kind = "depart" if q.ok else "prepare"
		result.reasons = q.reasons
	return result


static func _goal_distances(db: ContentDb, state: WorldState) -> Dictionary:
	var goal := goal_for(state, db)
	var target := String(goal.get("target", ""))
	if target.is_empty() or achieved(state, goal):
		return {}
	var predecessors := {}
	for route in db.get_table("routes"):
		if route.id not in state.unlocked_routes and int(state.revealed.get(route.id, 0)) == 0:
			continue
		var origin := String(route.get("from", ""))
		var dest := String(route.get("to", ""))
		if not predecessors.has(dest):
			predecessors[dest] = []
		(predecessors[dest] as Array).append(origin)
		if bool(route.get("reverse", false)):
			if not predecessors.has(origin):
				predecessors[origin] = []
			(predecessors[origin] as Array).append(dest)
	var distances := {target: 0}
	var pending: Array[String] = [target]
	var index := 0
	while index < pending.size():
		var city := pending[index]
		index += 1
		for previous in predecessors.get(city, []):
			var previous_id := String(previous)
			if distances.has(previous_id):
				continue
			distances[previous_id] = int(distances[city]) + 1
			pending.append(previous_id)
	return distances
