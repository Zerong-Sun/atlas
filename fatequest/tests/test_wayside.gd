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
	var advice = preload("res://game/ui/road_advice.gd")
	var window := 2 if end=="keep" else 14
	check(Trail.remaining(s)==window,"clock starts at the invitation")
	check(advice.expiring(s,window).is_empty(),"can meet on last day")
	check(advice.expiring(s,window+1).contains(I18n.t("trail.miss_by") % 1),"warn before crossing deadline")
	var missing := s.duplicate_state()
	missing.memory_days.clear()
	missing = restore(missing)
	check(Trail.wages(missing).has("late" if missing.city=="caiju" else "away"),"missing appointment clock has recovery")
	check(not Trail.act(db,missing,executor,"early","wait_market") and not Trail.act(db,missing,executor,"sent","await_reply"),"no endless undated wait")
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
	var worker := s.duplicate_state()
	worker.coins -= 50
	var work_days := travel.preparation_days(route,worker)
	var work := CityLife.day_quote(worker,work_days)
	executor.execute(worker,[{"op":"day_work","value":work,"reason":"ferry"}])
	check(travel.availability(route,worker,WorldClock.new(worker.jdn).month(),"ship").ok,"work covers actual departure tide")
	var empty := s.duplicate_state()
	empty.goods.clear()
	empty.coins = 10000
	var good := db.get_record("sugar")
	var price := market.buy_price(good,db.get_record("caiju"),empty.jdn,empty.seed)
	var row := {"medium":"letter","jdn":empty.jdn,"id":good.id,"source":"chinghianfu","choice":price+1000}
	var comparison := market.comparison(empty,good,row)
	check(comparison.get("fare")==base-50 and comparison.get("extra")==1050 and comparison.get("dedicated")==100,"first lot unlocks cheaper loading")
	for offer in Market.Freight.offers(market,empty):
		if offer.target=="chinghianfu":
			check(offer.fare==base-50,"signed offer includes loading concession")
	empty.coins = price+base-100
	check(market.comparison(empty,good,row).is_empty(),"cannot pay both fare and cost")
	for parity in 2:
		for team in [true,false]:
			for coins in range(0,base+1,50):
				var worker_state := s.duplicate_state()
				worker_state.coins = coins
				worker_state.jdn += parity
				var count := travel.earning_days(route,worker_state,travel.usable_fare(route,worker_state),team)
				for shift in count+1:
					var income := int(CityLife.day_quote(worker_state,shift,team).get("income",0))
					var ticket := base - (50 if (worker_state.jdn+shift)%2==0 else 0)
					check((coins+income>=ticket)==(shift==count),"first feasible crossing")
	var trip := travel.depart(route,"ship",s,Rng.new("ruts"))
	check(trip.ok and s.coins == 0 and trip.cost == quote.cost,"ramp payment")
	check(Trail.ferry_discount(s,route,"ship")==0,"outbound only")
	check(Trail.pages(db,s).is_empty(),"no in-transit decisions")
