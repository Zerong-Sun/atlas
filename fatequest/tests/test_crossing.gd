extends "res://tests/test_wayside.gd"


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	I18n.load_lang("zh")
	towns()
	for choice in 5:
		crossing(choice)
	packing()
	print("CROSSING checks=",checks," failures=",failures)
	quit(int(failures>0))


func traveller(city: String) -> WorldState:
	var s := WorldState.new()
	s.city = city
	s.seed = "shoal"
	s.jdn = GameDate.from_gregorian(1325,6,14).jdn
	s.coins = 30000
	return s


func towns() -> void:
	var s := traveller("charchan")
	step(s,"seal","rub")
	check(not Trail.act(db,s,executor,"salt","well"),"no early shortcut")
	var merchant := s.duplicate_state()
	merchant.character.archetype_id = "merchant"
	step(merchant,"salt","well")
	var guide := s.duplicate_state()
	guide.character.archetype_id = "steppe"
	step(guide,"salt","guide")
	step(s,"salt","taste")
	step(s,"salt","well")
	s = restore(s)
	check(Travel.Company.ready(s,db.get_record("rt-charchan-cotan"),"ask"),"well directions")
	s = traveller("dufar")
	step(s,"holes","trace")
	if not Trail.low(s.jdn):
		step(s,"flood","wait")
	step(s,"ebb","chain")
	check(Travel.Company.ready(s,db.get_record("rt-aden-dufar"),"ask"),"post directions")


func crossing(index: int) -> void:
	var s := traveller("kilwa")
	var travel := Travel.new(db,executor)
	var route := db.get_record("rt-kilwa-sofala")
	var id := "ev-kilwa-shoal"
	var ev := db.get_record(id)
	var events := EventMachine.new(db,travel.conditions,executor)
	var rng := Rng.new("shoal")
	s.revealed[route.id] = 1
	if index == 2:
		step(s,"sand","ask_pilot")
	if index == 3:
		executor.execute(s,Roster.new(db).hire_effects(db.get_record("npc-ormus-sailor")))
	if index == 4:
		s.character.archetype_id = "cartographer"
		step(s,"sand","chart")
	var trip := travel.depart(route,"ship",s,rng)
	check(trip.ok and trip.encounters == [id],"one authored crossing")
	s = restore(s)
	var choices := events.choice_states(ev,s)
	for i in 5:
		check(choices[i].visible == (i < 2 or i == index),"crew and inquiry gates")
	var before := s.jdn
	var ctx := {"event_committed":true}
	check(events.choose(ev,index,s,rng,ctx).resolved,"choice accepted")
	check(s.jdn == before+int(index==1),"only outer channel takes a day")
	check(not events.choose(ev,index,s,rng,ctx).resolved,"one encounter")
	s.pending_events.clear()
	executor.execute(s,[{"op":"end_journey","reason":"test"}])
	s = restore(s)
	check(id not in travel.encounter_ids(route,s,"ship",rng,s.jdn),"no second fork")
	var quote := travel.availability(route,s,WorldClock.new(s.jdn).month(),"ship")
	check(quote.risk == 3-int(index in [1,2,4]),"return risk")
	check(Travel.Company.ready(s,route,"supplies") == (index==3),"sailor braces cargo")
	var back := travel.depart(route,"ship",s,rng)
	check(back.ok and not Travel.Company.ready(s,route,"supplies") and back.risk==quote.risk,"consumed")


func packing() -> void:
	var s := traveller("cacanfu")
	step(s,"cloth","soak")
	step(s,"wick","weft")
	s.goods.tea = 1
	s.cargo_slots = 1
	check(not Trail.act(db,s,executor,"wrap","pack"),"no room")
	s.cargo_slots = 2
	step(s,"wrap","pack")
	s = restore(s)
	var travel := Travel.new(db,executor)
	check(market.cargo_used(s)==2 and travel.cargo_used(s)==2,"shared cargo")
	var sold := s.duplicate_state()
	executor.execute(sold,[{"op":"goods","id":"tea","value":-1,"reason":"sold"}])
	check(not sold.flags.has("trail.wrapped"),"no phantom wrap")
	step(s,"packed","unpack")
	step(s,"wrap","pack")
	var road := db.get_record("rt-cacanfu-cambaluc")
	s.revealed[road.id] = 1
	check(travel.depart(road,"foot",s,Rng.new("wrap")).ok,"depart")
	var raw := s.duplicate_state()
	raw.active_journey.erase("tea_wrap")
	check(not Trail.wrapped(s) and s.active_journey.get("tea_wrap",false),"one journey")
	var protected := false
	for i in 100:
		var rolls := market.travel_losses(raw,road,60,Rng.new(str(i)))
		if not rolls.is_empty() and rolls[0].reason=="spoiled-on-the-road":
			protected = market.travel_losses(s,road,60,Rng.new(str(i))).is_empty()
			break
	check(protected,"same roll prevented")
	s = traveller("kinsay")
	step(s,"teacher","lesson")
	check(Trail.has(s,"lesson"),"non-twitch path")
