extends SceneTree

const Work = preload("res://core/narrative/scene_work.gd")
const Visit = preload("res://core/city/story_visit.gd")
const Four = preload("res://core/character/first_four.gd")
const Journal = preload("res://core/world/notebook.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
const Art = preload("res://game/ui/field_art.gd")
const Names = preload("res://core/narrative/field_sheets.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var events := EventMachine.new(db,ConditionEvaluator.new(db),executor)
var rng := Rng.new("field-cases")
var fails := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL ",label)


func start() -> WorldState:
	var s := WorldState.new()
	s.seed = "test"
	s.jdn = GameDate.from_gregorian(1325,6,14).jdn
	s.coins = 70000
	return s


func play(s: WorldState,id: String,choice := 0) -> void:
	s.city = db.get_record(id).when.cities[0]
	check(events.choose(events.site(id,s),choice,s,rng).resolved,id)


func examine(s: WorldState,id: String) -> void:
	var key := Work.comparison_id(id)
	var day := s.jdn
	var money := s.coins
	check(Journal.valid_field(key),key)
	for suffix in [".question",".0",".1"]:
		check(I18n.has(key+suffix),key+suffix)
	for suffix in [".title",".body"]:
		check(I18n.has("ui.field."+key+suffix),key+suffix)
	check(Work.examine(db,s,executor,id,1),id+" first")
	check(not Work.examine(db,s,executor,id,1),id+" duplicate")
	check(not s.flags.has("field."+key),id+" partial")
	check(Work.examine(db,s,executor,id,0),id+" complete")
	check(s.flags.has("field."+key) and s.jdn == day and s.coins == money,id+" saved")
	check(not Work.examine(db,s,executor,id,0),id+" spent")
	check(Journal.restore(s.notebook).any(func(r): return r.id==key),id+" restores")


func ferry(named: bool,turn: int,by_water: bool) -> void:
	var s := start()
	if named:
		var c := Four.candidate(db,rng,"east5")
		s.character = {"first_line":"east5","archetype_id":c.id,"person_name":c.person_name,"start_city":c.start,"goal":c.goal}
	var stem := "ev-voyage-east5-"
	play(s,stem+"1",1)
	s.city = "chinghianfu"
	var local := Work.entry(db,s,Four.DOCK)
	check(local.get("local",false),"local")
	check(Work.act(db,s,executor,Four.DOCK,"test",2),"dock calendar")
	var legacy := s.duplicate_state()
	play(legacy,Four.DOCK)
	check(not legacy.flags.has(Four.UNLOAD) and events.site(stem+"4b",legacy).body.begins_with("ev."),"legacy")
	play(s,Four.DOCK,2 if named else 1)
	check(s.flags.has(Four.UNLOAD) and not s.flags.has("first.east5.2b"),"honest")
	check(Visit.evidence(s,"east5")=="unload","tally")
	check(Logbook.previous_choice(db.get_record(stem+"3b"),s,db).get("label")=="ferry.unload","recap")
	var market := Market.new(db)
	for action in ["near","far","one"]:
		check(Visit.act(market,s,executor,"east5",action),"dock "+action)
	check(s.flags.has("field.visit.east5.unload"),"local receipt")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
	var net := Travel.new(db,executor)
	var road := db.get_record(Four.CROSSING)
	check(net.fare(road,"riverboat",legacy)>0,"working earns the passage")
	var bare := s.duplicate_state()
	bare.coins = 0
	bare.revealed[road.id] = 1
	var guide := preload("res://core/world/known_routes.gd").toward(net,bare,"suju")
	check(guide.kind=="depart" and guide.mode=="riverboat" and guide.gap==0,"free passage when broke")
	var before := s.coins
	var mode := "riverboat" if by_water else "camel"
	var quote := net.availability(road,s,6,mode)
	check(quote.ok and (quote.cost==0 and quote.days==3 if by_water else quote.cost>0),"dock quote")
	var trip := net.depart(road,mode,s,rng)
	check(trip.ok and s.city=="suju" and before-s.coins==quote.cost,"dock sale")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
	check(s.flags.get(Four.BOARDED if by_water else Four.PASSED_ON,false),"seat decision persists")
	var repeat := s.duplicate_state()
	repeat.city = "chinghianfu"
	check(net.fare(road,"riverboat",repeat)>0,"no second free passage")
	executor.execute(s,[{"op":"end_journey","reason":"test"}])
	s.pending_events.clear()
	play(s,stem+"3b")
	s = SaveGame.deserialize(SaveGame.serialize(s, WorldClock.new(s.jdn))).state as WorldState
	check(events.site(stem+"4b",s).body=="ferry.4b.body","later")
	play(s,stem+"4b",turn)
	var id := stem+("5bc" if turn==0 else "5bd")
	var page := events.site(id,s)
	check(page.body.begins_with("ferry.") and I18n.has(page.body),id)
	var result: String = page.choices[0].resultText
	check(result.ends_with(".end" if by_water else ".sent") and I18n.has(result),id+" remembers passage")
	s.city = db.get_record(id).when.cities[0]
	check(not events.choose(db.get_record(id),0,s,rng).resolved, "stale non-unload version")
	check(not EventMachine.played(s,id), "stale version leaves ending available")
	play(s,id)


func _init() -> void:
	db.load_all()
	var letters := preload("res://core/narrative/letters.gd")
	for key in MapArt.MAIL_ART:
		for prefix in ["","copies:","private:"]:
			var letter := letters.page("ev-mail:"+prefix+key)
			check(not letter.is_empty() and MapArt.event_portrait(letter,"") != null, "letter "+key)
	for row in db.get_table("events"):
		if row.id.begins_with("ev-order-"):
			check(MapArt.event_portrait(row,"") != null, row.id)
	for i in 68:
		var sheet := Art.detail(i)
		check(Rect2(Vector2.ZERO,sheet.texture.get_size()).encloses(sheet.region),"crop "+str(i))
		check(sheet.points[0].distance_to(sheet.points[1])>.2,"separate "+str(i))
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for line in Work.LINES+Work.PAIRS:
			for arm in ["a","b"]:
				var s := start()
				var stem: String = "ev-voyage-"+line+"-"
				play(s,stem+"1",int(arm=="b"))
				var second: String = stem+"2"+arm
				s.city = db.get_record(second).when.cities[0]
				if line in Work.LINES:
					var pick: int = {"east5":2,"coast1":0,"coast9":3,"coast8":1}[line]
					check(not Work.act(db,s,executor,second,"show"),"no credit")
					check(Work.act(db,s,executor,second,"test",pick,true,true),second)
					check(not Work.act(db,s,executor,second,"test",pick,true,true),"no repeat")
					check(not s.flags.has("field.work."+line+".proof"),"no false source")
				play(s,second)
				if line in Work.LINES:
					check(Visit.here(s)==line,"eligible "+line)
				var id: String = stem+"3"+arm
				s.city = db.get_record(id).when.cities[0]
				examine(s,id)
				play(s,id)
				check(I18n.has(Work.comparison_id(stem+"4"+arm,"4")+".echo"),id+" echo")
		for id in Names.LOCAL:
			var s := start()
			s.city = "goa" if id=="ev-road-13" else db.get_record(id).when.cities[0]
			if id=="ev-thread-caiju-return":
				play(s,"ev-thread-caiju")
			else:
				s.active_event = id
			examine(s,id)
		for named in [false,true]:
			for turn in 2:
				for by_water in [true,false]:
					ferry(named,turn,by_water)
	print("FIELD SHEETS checks=",checks," failures=",fails)
	quit(int(fails>0))
