extends SceneTree

const Logbook = preload("res://core/world/voyage_log.gd")
const Guide = preload("res://core/world/journey_guide.gd")
const Book = preload("res://core/world/travelogue.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ", message)
		failures += 1

func _coast_ending(voyage: String) -> String:
	match voyage:
		"coast1", "coast2", "coast3", "coast4": return "end-coast-europe"
		"coast5", "coast6": return "end-coast-maghreb"
		"coast7", "coast8": return "end-coast-eastafrica"
		"coast9", "coast10", "coast11", "coast12": return "end-coast-ocean"
		_: return ""


func _init() -> void:
	var db := ContentDb.new()
	db.load_all()
	var cond := ConditionEvaluator.new(db)
	var exec := EffectExecutor.new()
	var machine := EventMachine.new(db, cond, exec)
	var travel := Travel.new(db, exec, cond)
	var rng := Rng.new("stories")
	var ending := Ending.new(db)
	var coast_outcomes := 0
	var endings := {}
	var cities := {}
	var visited := {}
	I18n.load_lang("zh")
	for start in db.get_table("events"):
		if not start.id.begins_with("ev-voyage-") or not start.id.ends_with("-1"):
			continue
		for first in 2:
			for turn in 2:
				var s := WorldState.new()
				s.seed = "stories"
				s.jdn = GameDate.from_gregorian(1292, 5, 1).jdn
				s.coins = 1000000
				var scene: Dictionary = start
				var previous := {}
				s.city = start.when.cities[0]
				for stage in 5:
					var city := db.get_record(s.city)
					cities[s.city] = true
					visited[scene.id] = true
					check(scene.id in city.sites, scene.id)
					check(scene in machine.candidates("site", s), scene.id)
					if stage > 0:
						var hint := Guide.next_step(s, city, db, cond, travel, {}, 5)
						check(hint.get("site") == scene.id, scene.id + " guide")
						check(Logbook.previous_choice(scene, s, db) == previous, scene.id + " remembered choice")
						check(hint.get("evidence") == previous.label, scene.id + " evidence")
						var task: String = hint.get("task", "")
						check(I18n.has(task) and I18n.t(previous.resultText).get_slice("\n\n", 1).contains(I18n.t(task)),
							scene.id + " same instruction after travel")
					var pick := first if stage == 0 else (turn if stage == 3 else 0)
					previous = scene.choices[pick]
					check(machine.choose(scene, pick, s, rng).resolved, scene.id)
					check(scene not in machine.candidates("site", s), scene.id + " once")
					s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
					var active := Logbook.entries(s, db)
					if stage == 4:
						check(active.is_empty(), scene.id)
						check(Logbook.entries(s, db, true) == [scene], scene.id + " finished")
						var coastal: bool = scene.id.begins_with("ev-voyage-coast")
						var options := ["a", "b"] if coastal else ["c", "d"]
						var suffix: String = "5" + ["a", "b"][first] + options[turn]
						check(scene.id == String(start.id).trim_suffix("1") + suffix, scene.id + " branch after reload")
						if coastal:
							var expected := _coast_ending(String(scene.id).get_slice("-", 2))
							check(ending.best(s).id == expected, scene.id + " regional ending")
							coast_outcomes += 1
						var book := Book.assemble(s,db)
						check(book.finished == [scene.title] and book.open.is_empty() and book.choices.size()==5,
							scene.id + " closed volume")
						check(book.people.size()==1 and I18n.has("craft.person."+scene.id.get_slice("-",2)),
							scene.id + " named encounter")
						check(book.legs.size()==4 and book.stops.back()==s.city, scene.id + " itinerary")
						var paid := s.coins
						check(scene not in machine.candidates("site", s), scene.id + " once after reload")
						check(not machine.choose(scene, 0, s, rng).resolved and s.coins == paid, scene.id + " duplicate payout")
						endings[scene.id] = true
						break
					check(active.size() == 1, scene.id + " journal")
					if active.is_empty():
						break
					scene = active[0]
					check(not cond.evaluate(scene.when, s, {}), scene.id + " wrong city")
					var dest: String = scene.when.cities[0]
					var step := Guide.next_step(s, city, db, cond, travel, {}, 5)
					check(step.get("destination") == dest, scene.id + " route")
					check(step.get("task") == Guide.FirstFour.task_key(scene.id), scene.id + " task before travel")
					# Use real fares, seasons and compatible transport. The travel tests
					# exercise incidental road encounters separately from the city arcs.
					var arrived := false
					for road in travel.routes_from(s.city):
						if travel.other_end(road, s.city) != dest:
							continue
						for wait_month in 13:
							for mode in road.modes:
								if not travel.availability(road, s, WorldClock.new(s.jdn).month(), mode).ok:
									continue
								var before := s.coins
								var trip := travel.depart(road, mode, s, rng)
								arrived = trip.ok and s.city == dest and s.coins == before - trip.cost
								s.pending_events.clear()
								exec.execute(s, [{"op":"end_journey","value":true,"reason":"test"}])
								break
							if arrived:
								break
							s.jdn += 30
						break
					check(arrived, scene.id + " no usable transport")
					if not arrived:
						break
	check(coast_outcomes == 48, "regional outcomes")
	check(cities.size() == db.cities().size() and visited.size() == 396 and endings.size() == 144, "coverage")
	print("VOYAGES cities=", cities.size(), " scenes=", visited.size(), " endings=", endings.size(), " failures=", failures)
	quit(1 if failures else 0)
