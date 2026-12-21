extends SceneTree

const Letters = preload("res://core/narrative/letters.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var events := EventMachine.new(db, ConditionEvaluator.new(db), executor)
var rng := Rng.new("correspondence")
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func _init() -> void:
	call_deferred("_run")


func _wait(s: WorldState, days: int) -> void:
	executor.execute(s, [{"op":"days", "value":days, "reason":"test"}])


func _journey(copy: int, gift: int) -> void:
	var s := WorldState.new()
	s.seed = "letters"
	s.city = "kinsay"
	s.jdn = GameDate.from_gregorian(1292, 3, 8).jdn
	var original := s.jdn
	var first := db.get_record("ev-thread-kinsay")
	check(events.choose(first, 0, s, rng).resolved, "real encounter")
	s.notebook.clear()
	_wait(s, 4)
	s.city = "zayton"
	check(Letters.offer(s).is_empty(), "too early")
	_wait(s, 1)
	s.city = "kinsay"
	check(Letters.offer(s).is_empty(), "still at home")
	s.city = "zayton"
	s.active_journey = {"route":"rt-kinsay-zayton"}
	check(Letters.offer(s).is_empty(), "no post in transit")
	s.active_journey.clear()
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	var letter := events.site("ev-mail:chorus", s)
	check(letter.get("sender") == "kinsay" and letter.get("written") == original, "origin and date")
	if letter.is_empty():
		return
	s.city = "tauris"
	check(not events.choose(letter, copy, s, rng).resolved, "stale page")
	s.city = "zayton"
	var start := s.jdn
	check(events.choose(letter, copy, s, rng).resolved, "send reply")
	check(s.jdn == start + int(copy == 0), "cost of copying")
	check(not events.choose(letter, copy, s, rng).resolved, "cannot reuse")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state
	_wait(s, 11)
	s.city = "tauris"
	check(Letters.offer(s).is_empty(), "second letter too early")
	_wait(s, 1)
	s.city = "zayton"
	check(Letters.offer(s).is_empty(), "must move again")
	s.city = "tauris"
	var follow := Letters.offer(s)
	check(follow.get("id") == ["ev-mail:copies:chorus", "ev-mail:private:chorus"][copy], "dispatch matters")
	if follow.is_empty():
		return
	var before := s.coins
	var rep := s.reputation("city", s.city)
	check(events.choose(follow, gift, s, rng).resolved, "receive")
	check(s.coins == before + ([250, 150][copy] if gift == 0 else 0), "exact silver")
	check(s.reputation("city", s.city) == rep + 2 * gift, "gift to school")
	check(not events.choose(follow, gift, s, rng).resolved and Letters.offer(s).is_empty(), "complete once")
	check(s.notebook.size() == 2 and s.notebook.back().id == follow.id, "journal")


func _run() -> void:
	db.load_all()
	var sources := Letters.SOURCES.duplicate(true)
	sources["ev-order-venice"] = Letters.ORDERS
	sources["ev-trade:polo:share:zayton"] = Letters.TRADES
	var state := WorldState.new()
	state.city = "kinsay"
	for lang in ["zh", "en"]:
		I18n.load_lang(lang)
		for source in sources:
			for i in sources[source].size():
				var kind: String = sources[source][i]
				var effects := Letters.on_choice(source, i, state)
				check(effects[0].value == Letters.PREFIX + kind, source)
				for prefix in ["", "copies:", "private:"]:
					var page := Letters.page(Letters.PREFIX + prefix + kind)
					check(I18n.has(page.title) and I18n.has(page.body), page.title)
					check(lang == "en" or I18n.t(page.title).length() <= 10, "short title")
					for action in page.choices:
						check(I18n.has(action.label) and I18n.has(action.resultText), action.label)
	for invalid in ["ev-mail:", "ev-mail:copies", "ev-mail:bait", "ev-mail:private:private", "ev-mail:knot:more"]:
		check(Letters.page(invalid).is_empty(), "bad mail id")
	for copy in 2:
		for gift in 2:
			_journey(copy, gift)
	print("LETTERS checks=", checks, " failures=", failures)
	quit(int(failures > 0))
