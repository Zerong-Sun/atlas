extends "res://tests/test_story_visit.gd"


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for arm in ["a","b"]:
			for seed_value in ["road","roads"]:
				var s := solve("coast1",arm)
				s.seed = seed_value
				verify(s)
	print("TRIAL CUFF checks=",checks," failures=",failures)
	quit(int(failures>0))


func verify(s: WorldState) -> void:
	var due := Visit.fitting_due(s)
	var q := Visit.quote(market,s)
	var routes := Visit.fitting_routes(market,s,q)
	check(routes.size()==3,"three routes")
	for row in routes:
		check(row.on_time == (row.mode != "foot" or due == s.jdn+9),"clerk's opening")
		check(row.profit == q.order.margin+q.order.fare-row.fare+(550 if row.on_time else 0),"net")
	var poor := s.duplicate_state()
	poor.coins = q.lot.total
	check(not act(poor,"coast1","fit"),"fare reserved")
	poor = s.duplicate_state()
	poor.cargo_slots = 0
	check(not act(poor,"coast1","fit"),"full pack")
	var old := s.duplicate_state()
	old.memory_days.clear()
	check(not act(old,"coast1","fit") and act(old,"coast1","ship"),"undated proof")
	var late := s.duplicate_state()
	days(late,6)
	check(Visit.fitting_due(restore(late)) == due and not act(late,"coast1","fit"),"no refresh")
	var start := s.jdn
	check(act(s,"coast1","fit") and not act(s,"coast1","fit"),"one shipment")
	s = restore(s)
	var order := Market.Freight.active(s)
	check(s.jdn == start+1 and order.get("fitting_due") == due,"one day saved")
	var lost := s.duplicate_state()
	executor.execute(lost,[{"op":"goods","id":Visit.BEAD,"value":-1,"reason":"loss"}])
	check(Market.Freight.active(restore(lost)).is_empty(),"cargo lost")
	for day in [due,due+1,order.due,order.due+1]:
		var at := s.duplicate_state()
		days(at,day-at.jdn-3)
		go(at,"genoa")
		at = restore(at)
		var good := db.get_record(Visit.BEAD)
		var dest := db.get_record(at.city)
		var bid := market.proceeds(good,dest,day,s.seed,at.purchases[Visit.BEAD].band)
		var floor_net: int = 0 if day > order.due else order.net + (550 if day <= due else 0)
		var sale := market.sell_effects(good,dest,day,s.seed,at.purchases[Visit.BEAD])
		var before := at.coins
		check(executor.execute(at,sale).rejected.is_empty(),"settle")
		check(at.coins-before == maxi(bid.net,floor_net) and Market.Freight.active(at).is_empty(),"single payout")
		if day <= order.due:
			var result := "accepted" if day <= due else "borrowed"
			check(at.flags.has(Visit.key("coast1",result)),"return pattern")
			if day == due or day == due+1:
				var back := at.duplicate_state()
				go(back,"milan")
				var key := "star" if day==due else "patch"
				var action := "winter" if day==due else "lining"
				check(Travel.Wayside.act(db,back,executor,key,action),"workshop revisited")
				check(not Travel.Wayside.act(db,back,executor,key,action),"winter cuff once")
			home(at,"coast1","delivered")
