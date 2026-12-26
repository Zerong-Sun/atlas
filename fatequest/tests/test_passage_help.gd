extends "res://tests/test_crossing.gd"

const Help = preload("res://core/city/passage_help.gd")


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		verify_leaves()
		for city in db.cities():
			verify_local(city)
		weather()
		comparison()
	print("WORLD cities=",db.cities().size()," checks=",checks," failures=",failures)
	quit(int(failures>0))


func verify_local(city: Dictionary) -> void:
	var s := traveller(city.id)
	for road in Travel.new(db,executor).routes_from(s.city):
		s.revealed[road.id] = 1
	s.goods.tea = 1
	check(Help.routes(db,s).is_empty(),"not trusted yet")
	check(Visit.Local.act(s,executor,"look",s.city),"see "+city.id)
	var pages := Help.routes(db,s)
	if not pages.has("scout"):
		s.jdn = GameDate.from_gregorian(1325,1,14).jdn
		pages = Help.routes(db,s)
	check(pages.has("scout"),"reachable "+city.id)
	if pages.is_empty():
		return
	var before := s.jdn
	var other := s.duplicate_state()
	other.city_reputation[city.id] = 2
	check(Help.routes(db,other).has("friend"),"favour "+city.id)
	var first: String = pages.scout.keys()[0]
	step(s,"scout",first)
	check(s.jdn==before+1,"stranger spends a day")
	var help: String = Help.routes(db,other).friend.keys()[0]
	step(other,"friend",help)
	check(other.jdn==before,"standing saves time")
	check(Help.routes(db,other).is_empty(),"one favour per place")
	check(Travel.Company.ready(other,db.get_record(help.get_slice(":",1)),help.get_slice(":",0)),"road preparation")
	check(not Journal.field_text(other.notebook.back().id,"title").is_empty(),"entry title")
	check(Notes.restore(other.notebook)==other.notebook,"valid per-town notes")
	check(not Notes.valid_field("trail.ask.forged"),"unknown city rejected")
	check(Trail.pages(db,other).has("pass_on"),"question "+city.id)


func verify_leaves() -> void:
	var s := traveller("caiju")
	s.learned_divinations.append("iching")
	step(s,"consult","promise")
	check(not Trail.leaves(s).has("reflect"),"must travel")
	go(s,"chinghianfu")
	s = restore(s)
	check(Help.reflection(s)=="promise","question in transit")
	step(s,"reflect","changed")
	check(Help.reflection(s)=="","settled")
	check(Visit.Local.act(s,executor,"look",s.city),"local scene")
	step(s,"pass_on","bequeath")
	var volume := LegacyBook.archive(restore(s))
	check(volume.question_city=="chinghianfu","legacy question")
	var heir := traveller("caiju")
	heir.legacy.volumes = [volume]
	executor.execute(heir,LegacyBook.inheritance_effects(volume))
	check(not Trail.leaves(heir).has("family") and not Trail.has(heir,"bequeath"),"no inherited action")
	go(heir,"chinghianfu")
	heir = restore(heir)
	step(heir,"family","witness")
	for choice in ["agree","amend"]:
		var branch := heir.duplicate_state()
		step(branch,"annotate",choice)
		check(not Trail.leaves(restore(branch)).has("family"),"annotation persists")
		check(branch.legacy.volumes[0] == volume,"original unchanged")
	heir.legacy.volumes = [{}]
	check(Help.inherited(heir).is_empty(),"old book")
	heir.legacy.volumes = [{"question_city":9}]
	check(Help.inherited(heir).is_empty(),"bad optional extension")


func weather() -> void:
	var s := traveller("kilwa")
	var road := db.get_record("rt-kilwa-sofala")
	s.revealed[road.id] = 1
	s.city_reputation.kilwa = 2
	for i in 3:
		if not Help.weather(road,s.jdn).is_empty():
			break
		days(s,1)
	var travel := Travel.new(db,executor)
	step(s,"friend","escort:"+road.id)
	s = restore(s)
	var quote := travel.availability(road,s,WorldClock.new(s.jdn).month(),"ship")
	check(quote.risk==1,"wind convoy scouts ahead")
	var trip := travel.depart(road,"ship",s,Rng.new("convoy"))
	check(trip.risk==1 and not Travel.Company.ready(s,road,"ask") and not Travel.Company.ready(s,road,"escort"),"consumed once")


func comparison() -> void:
	var s := traveller("milan")
	s.revealed["rt-milan-genoa"] = 1
	var good := db.get_record("woolen-cloth")
	var row := {"jdn":s.jdn,"choice":4000,"id":good.id,"source":"genoa","medium":"letter"}
	var quote := market.comparison(s,good,row)
	check(quote.fare==100 and quote.extra==quote.dedicated+100,"fare once")
	days(s,15)
	check(market.comparison(s,good,row).is_empty(),"no stale comparison")
