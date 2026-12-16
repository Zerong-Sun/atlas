extends SceneTree

## Exercise real main-screen save/restore without touching any player slots.
class SandboxMain extends "res://game/screens/main.gd":
	var test_slot := "story_check_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]

	func _save(slot: String) -> bool:
		return super._save(test_slot if slot == "auto" else slot)

	func reload_checkpoint() -> bool:
		return _load(test_slot)

var failures := 0
var elapsed := 0.0

func _process(delta: float) -> bool:
	elapsed += delta
	if elapsed > 65:
		printerr("STORY_CHECKPOINT watchdog")
		quit(1)
	return false

func check(ok: bool, label: String) -> void:
	print("CHECK ", label, " ", ok)
	if not ok:
		failures += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var main := SandboxMain.new()
	root.tree_exiting.connect(SaveGame.erase.bind(main.test_slot))
	root.add_child(main)
	await process_frame
	main._begin_zayton()
	await process_frame
	var ev := main.db.get_record("ev-zayton-entry")
	check(main._current_event == ev and main._dialog_layer.visible, "opening on arrival")
	var roll := main.rng.fork("travel:next-leg").next_int(999999)
	check(main.reload_checkpoint(), "arrival autosaved")
	check(main._dialog_layer.visible and main._current_event == ev, "entry survives load")
	check(main.rng.fork("travel:next-leg").next_int(999999) == roll, "same fork after reload")
	main._resolve_choice(ev, 0)
	var day := main.state.jdn
	check(main.clock.date.jdn == day, "choice updates calendar")
	var key := String(ev.choices[0].resultText)
	check(main._dialog_layer.visible and main._dialog._result_key == key, "immediate result")
	# Recreate the actual desk. Reusing the old dialog would mask stale text.
	var slot := main.test_slot
	main.queue_free()
	await process_frame
	main = SandboxMain.new()
	main.test_slot = slot
	root.add_child(main)
	await process_frame
	check(main._begin_loaded(slot), "result autosaved")
	check(main._dialog._chosen == 0 and main._dialog._event.id == ev.id, "choice recall after restart")
	check(main._dialog_layer.visible and main._dialog._result_key == key and main.state.jdn == day, "result before queued page on reload")
	if main._result_then_chain:
		main._on_event_dismissed()
	check(main.state.active_event == "ev-zayton-ledger-consequence", "first consequence")
	var page := main._pending_context()
	main._on_event_dismissed()
	main._continue_pending()
	check(page == main._pending_context(), "pausing does not renumber current page")
	main._resolve_choice(main._current_event, 0)
	main._on_event_dismissed()
	var second := main._pending_context()
	check(page != second and main.state.active_event.ends_with("-resolution"), "second consequence")
	main._on_event_dismissed()
	main._continue_pending()
	check(main._pending_context() == second, "second page survives pause")
	check(main.reload_checkpoint() and main._pending_context() == second, "preserve chain number on load")
	main._resolve_choice(main._current_event, 0)
	if main._dialog_layer.visible:
		main._on_event_dismissed()
	check(main._city_view.visible and not main._dialog_layer.visible, "finished chain returns to city")
	var route := main.db.get_record("rt-chamba-zayton")
	main._on_depart(route, "ship")
	check(main.reload_checkpoint() and not main._travel_confirm_layer.visible, "discard stale departure")
	check(main._city_view.visible and not main._dialog_layer.visible, "dismissed result stays dismissed")
	var legacy := SaveGame.serialize(main.state, main.clock)
	check(main._restore_document(legacy) and main._city_view.visible, "legacy save without page data")
	legacy = SaveGame.serialize(main.state, main.clock, {
		"reading": {"event": ev.id, "choice": 0, "result": "removed.result"}})
	check(main._restore_document(legacy) and not main._dialog_layer.visible,
		"obsolete text falls back to city")
	# Two branches of the same journey, one with a guaranteed encounter.
	var road := main.db.get_record("rt-tauris-baldacum").duplicate(true)
	road.season = {}
	road.encounters = ["ev-road-22"]
	for encounter in [false, true]:
		main.state.city = "tauris"
		main.state.coins = 100000
		main.state.items.append("travel-papers")
		main.state.revealed[road.id] = 1
		road.risk = 5 if encounter else 0
		var mode := "foot" if encounter else "camel"
		var fare := main.travel.total_cost(road, mode)
		main._perform_depart(road, mode)
		check(main.state.coins == 100000 - fare, "correct fare")
		check(not main.state.active_journey.is_empty(), "departed")
		if encounter:
			check(main.state.active_event == "ev-road-22", "road event open")
			main._on_event_dismissed()
			check(not main._transit_layer.visible, "paused road leaves continue accessible")
			main._continue_pending()
			main._resolve_choice(main._current_event, 1)
		var cost_after := main.state.coins
		var arrival_day := main.state.jdn
		check(main.reload_checkpoint(), "road save loads")
		if encounter:
			check(main._dialog_layer.visible and not main._dialog._result_key.is_empty()
				and not main.state.active_journey.is_empty(), "road result precedes arrival")
			main._on_event_dismissed()
		check(main.state.city == "baldacum" and main.state.active_journey.is_empty()
			and main.state.coins == cost_after and main.state.jdn == arrival_day,
			"arrival charged once")
		check(main._dialog_layer.visible and main._current_event.id == "ev-baldacum-entry",
			"arrival opens destination")
		main._on_event_dismissed()
	print("STORY_CHECKPOINT failures=", failures)
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)
