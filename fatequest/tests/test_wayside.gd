extends "res://tests/test_story_links.gd"

const Trail = preload("res://core/city/wayside.gd")


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for id in Trail.NOTES:
			check(Notes.valid_field("trail."+id),"legal note "+id)
			for part in ["title","body"]:
				check(not Journal.field_text("trail."+id,part).is_empty(),id+" "+part)
		for end in ["keep","carry"]:
			appointments(end)
		ferry()
	print("WAYSIDE checks=",checks," failures=",failures)
	quit(int(failures>0))


func step(s: WorldState, page: String, action: String) -> void:
	check(Trail.act(db,s,executor,page,action),page+" "+action)
	check(not Trail.act(db,s,executor,page,action),"double click "+action)


func appointments(end: String) -> void:
	var s := WorldState.new()
	s.seed = "wayside"
	s.city = "caiju"
	s.jdn = 2193055
	s.coins = 10000
	check(Visit.Local.act(s,executor,"look",s.city),"see the drawing")
	investigate(s,"east5","a")
	go(s,"caiju")
	check(act(s,"east5","home"),"return")
	for action in ["left","right","two",end]:
		check(Links.act(s,executor,"basket",action),"basket "+action)
	if end == "carry":
		go(s,"chinghianfu")
		check(Links.act(s,executor,"basket","arrive"),"deliver pattern")
	var origin := s.city
	check(Trail.wages(s).is_empty(),"no immediate return")
	go(s,"suju")
	check(Trail.wages(s).has("news_home" if end=="keep" else "news_shop"),"news")
	go(s,origin)
	s = restore(s)
	var page := "bean_board" if end=="keep" else "margin"
	var before := s.coins
	var trust := s.city_reputation.duplicate()
	var direct := s.duplicate_state()
	step(direct,page,"alone")
	step(direct,"crossed","quiet")
	step(s,page,"beans" if end=="keep" else "letter")
	var late := s.duplicate_state()
	days(late,16)
	if late.city != "caiju":
		check(Trail.wages(late).has("away"),"forwarding address")
		go(late,"caiju")
	step(late,"late","find")
	step(late,"crossed","listen")
	if end=="keep":
		step(s,"early","wait_market")
	else:
		step(s,"sent","await_reply")
		step(s,"mail","reply")
		go(s,"suju")
		days(s,9)
	s = restore(s)
	step(s,"present","meet")
	step(s,"crossed","listen")
	check(Trail.wages(restore(s)).is_empty() and s.coins==before and s.city_reputation==trust,"no extrinsic rewards")


func ferry() -> void:
	var s := WorldState.new()
	s.seed = "wayside"
	s.city = "caiju"
	s.jdn = 2193055
	s.revealed[Trail.FERRY] = 1
	var travel := Travel.new(db,executor)
	var route := db.get_record(Trail.FERRY)
	var base := travel.total_cost(route,"ship")
	var other := s.duplicate_state()
	step(other,"tracks","ask")
	step(s,"tracks","walk")
	check(Trail.has(other,"ruts") and not Trail.has(s,"boards"),"two discovery paths")
	s.goods["sugar"] = 1
	check(Trail.ferry_discount(s,route,"ship")==0,"high water")
	step(s,"high","wait")
	step(s,"low","tell")
	s = restore(s)
	s.coins = base-50
	var quote := travel.availability(route,s,WorldClock.new(s.jdn).month(),"ship")
	check(quote.ok and quote.cost == s.coins,"actual fare gate")
	var trip := travel.depart(route,"ship",s,Rng.new("ruts"))
	check(trip.ok and s.coins == 0 and trip.cost == quote.cost,"ramp payment")
	check(Trail.ferry_discount(s,route,"ship")==0,"outbound only")
	check(Trail.pages(db,s).is_empty(),"no in-transit decisions")
