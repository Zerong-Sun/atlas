extends SceneTree

const Story = preload("res://core/life/traveller_story.gd")
const View = preload("res://game/ui/traveller_story.gd")
var failures := 0
var executor := EffectExecutor.new()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _init() -> void:
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for role in Story.JOBS:
			var key := "ui.field." + Story.PREFIX + Story.craft(fixture(30, role))
			check(I18n.has(key + ".title") and I18n.has(key + ".body"), "trade copy")
	for age in [18, 29, 30, 49, 50, 60]:
		for role in Story.JOBS:
			check(occupation(age, role), "occupation %d %s" % [age, role])
	check(family(), "letter")
	print("TRAVELLER_STORY cases=54 failures=", failures)
	quit(int(failures > 0))


func fixture(age := 30, role := "merchant") -> WorldState:
	var s := WorldState.new()
	s.seed = "family"
	s.character = {"archetype_id":role, "opening_past":{"id":"courier"}}
	s.city = "kinsay"
	s.coins = 100
	s.jdn = GameDate.from_gregorian(1292, 4, 11).jdn
	s.birthdate_jdn = GameDate.from_gregorian(1292-age, 4, 11).jdn
	s.fate = {"travel":10, "wealth":17, "rapport":21}
	return s


func occupation(age: int, role: String) -> bool:
	var s := fixture(age, role)
	check(Story.discoveries(s).is_empty() and Story.choices(s).is_empty(), "sealed opening")
	s.journey_legs.append({"from":"tauris", "to":"kinsay", "jdn":s.jdn})
	s.active_journey = {"route":"test"}
	check(Story.stage(s) == 0 and not Story.resolve(s, executor, "read"), "no discovery before arrival")
	s.active_journey.clear()
	check(Story.discoveries(s) == ["courier"], "past")
	check(Story.resolve(s, executor, "read") and not Story.resolve(s, executor, "read"), "record once")
	s.city_life.work_history = [{"job":"laundry"}]
	check(Story.unread(s) == ["gift_rapport"], "gift")
	var opt := "apprentice" if age < 30 else ("hire" if age < 50 else "teach")
	check(Story.choices(s) == [opt, "send"], "age threshold")
	s.best_trade = {"profit":50}
	check(Story.unread(s) == ["gift_rapport", "difficulty_travel"], "difficulty")
	s.active_event = "ev-road-20"
	check(not Story.resolve(s, executor, opt), "pending choice")
	s.active_event = ""
	var before: int = s.fate[Story.JOBS[role]]
	check(Story.resolve(s, executor, opt), "resolve workshop")
	var page := Story.PREFIX + Story.craft(s)
	check(s.notebook.any(func(n): return n.id == page), "trade notes")
	check(s.days_elapsed == 1 and Story.choices(s).is_empty(), "one day")
	if opt == "apprentice":
		check(s.fate[Story.JOBS[role]] == before + 2, "trained")
	elif opt == "hire":
		check(s.coins == 350, "paid")
	else:
		check(s.reputation("city", "kinsay") == 2 and s.fate.rapport == 22, "taught")
	var child := fixture()
	child.legacy.volumes.append(LegacyBook.archive(s))
	child.days_elapsed = 60
	child.best_trade = {"profit":100}
	check("copy" in Story.choices(child) and Story.resolve(child, executor, "copy"), "family craft")
	check(child.fate.wealth == 18 and child.coins == 100, "practice without transferring funds")
	return true


func family() -> bool:
	var s := fixture()
	s.days_elapsed = 50
	s.best_trade = {"profit":100}
	s.coins = 0
	check(not Story.resolve(s, executor, "send") and s.notebook.is_empty(), "no money")
	s.coins = 50
	check(Story.resolve(s, executor, "send") and s.coins == 0, "post")
	check(not Story.resolve(s, executor, "send"), "no duplicate")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	executor.execute(s, [{"op":"days", "value":13, "reason":"wait"}])
	check(not Story.resolve(s, executor, "reply"), "not before two weeks")
	executor.execute(s, [{"op":"days", "value":1, "reason":"wait"}])
	check(Story.resolve(s, executor, "reply") and s.fate.rapport == 23, "reply")
	check(not Story.resolve(s, executor, "reply"), "no second reply")
	var child := fixture()
	child.legacy.volumes.append(LegacyBook.archive(s))
	child.days_elapsed = 55
	child.city_life.work_history = [{"job":"laundry"}]
	child = SaveGame.deserialize(SaveGame.serialize(child, WorldClock.new(child.jdn))).state
	check(Story.resolve(child, executor, "visit"), "letter leads to visit")
	check(child.reputation("city", "kinsay") == 2 and child.coins == 100, "family connection")
	return true
