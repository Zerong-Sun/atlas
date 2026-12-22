extends SceneTree

const Visit = preload("res://core/city/story_visit.gd")
const Journal = preload("res://game/ui/journey_notebook.gd")
const Notes = preload("res://core/world/notebook.gd")
const KEYS := {"east5":["two","one"],"coast9":["two","one"],"coast1":["one","two"]}
var db := ContentDb.new()
var market: Market
var executor := EffectExecutor.new()
var failures := 0
var checks := 0
var paths := 0


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",why)


func restore(s: WorldState) -> WorldState:
	var back := SaveGame.deserialize(SaveGame.serialize(s,WorldClock.new(s.jdn)),db)
	check(not back.is_empty() and back.state.notebook == s.notebook,"notes survive save")
	return back.get("state",s)


func act(s: WorldState, line: String, action: String) -> bool:
	return Visit.act(market,s,executor,line,action)


func days(s: WorldState, count: int) -> void:
	executor.execute(s,[{"op":"days","value":count,"reason":"test"}])


func go(s: WorldState, city: String) -> void:
	days(s,3)
	executor.execute(s,[{"op":"goto","value":city,"reason":"test"}])


func world(line: String, arm: String) -> WorldState:
	var s := WorldState.new()
	s.seed = "story-visit"
	s.city = Visit.TOWNS[line]
	s.jdn = 2193055
	s.coins = 30000
	s.cargo_slots = 5
	s.revealed["rt-milan-genoa"] = 1
	s.flags["field.work."+line+".proof"] = true
	check(Visit.here(s).is_empty(),"proof alone")
	s.once_fired["ev-voyage-"+line+"-2"+arm] = true
	var conflict := s.duplicate_state()
	conflict.flags["field.work."+line+(".used_a" if arm == "b" else ".used_b")] = true
	check(Visit.here(conflict).is_empty(),"conflicting evidence")
	var skipped := s.duplicate_state()
	skipped.flags.clear()
	check(Visit.here(skipped).is_empty(),"skipped work")
	s.pending_events.append("ev-test")
	check(Visit.here(s).is_empty() and not act(s,line,"near"),"pending")
	s.pending_events.clear()
	check(Visit.here(s) == line,"right town")
	return s


func helpers(s: WorldState) -> void:
	var party := s.duplicate_state()
	party.coins = 0
	check(not act(party,"coast9","keeper") and party.notebook.is_empty(),"cannot borrow a half silver")
	party.flags["field.local.honnavar.kept"] = true
	check(act(party,"coast9","friend") and party.coins == 0,"return a favour")
	party = s.duplicate_state()
	check(act(party,"coast9","keeper") and party.coins == s.coins-50,"paid watch")
	var rid := "npc-ormus-interpreter"
	for job in ["watch","chase"]:
		party = s.duplicate_state()
		var action: String = job+":"+rid
		check(not act(party,"coast9",action),"no imaginary party")
		executor.execute(party,Roster.new(db).hire_effects(db.get_record(rid)))
		party.retainers[0].present = false
		check(not act(party,"coast9",action),"absent interpreter")
		party.retainers[0].present = true
		var mood: int = party.retainers[0].mood
		check(act(party,"coast9",action) and party.retainers[0].mood == mood+1,"trusted companion")
		check(party.jdn == s.jdn and not act(party,"coast9",action),"one assignment")
		check(restore(party).notebook.back().source == rid,"named witness")
		check(Visit.phase(restore(party),"coast9")=="look","job persisted")
	party = s.duplicate_state()
	var porter := db.get_table("retainers").filter(func(r): return "porter" in r.roles and not r.has("teaches"))
	if not porter.is_empty():
		executor.execute(party,Roster.new(db).hire_effects(porter[0]))
		check(not act(party,"coast9","chase:"+porter[0].id),"only an interpreter can translate")


func solve(line: String, arm: String) -> WorldState:
	var s := world(line,arm)
	if line == "coast9":
		helpers(s)
		var date := s.jdn
		check(act(s,line,"solo") and s.jdn == date+1,"solo day")
	check(not act(s,line,Visit.ENDS[line][0]),"no blind settlement")
	var step := "near" if arm == "a" else "far"
	check(act(s,line,step) and not act(s,line,step),"one source")
	s = restore(s)
	check(not act(s,line,"one") and not act(s,line,"two"),"no guess without second witness")
	check(act(s,line,"near" if step == "far" else "far"),"both sources")
	var answers: Array
	if line == "coast8":
		answers = ["one","two","three"] if arm == "a" else ["three","one","two"]
	else:
		answers = [KEYS[line][0 if arm == "a" else 1]]
	for a in answers:
		var flags := s.flags.duplicate()
		check(not act(s,line,"one" if a != "one" else "two") and s.flags == flags,"retry from same step")
		check(act(s,line,a),"judgement "+line+arm)
		s = restore(s)
	check(s.notebook.back().id == "visit."+line+".evidence_"+arm,"branch evidence")
	check(Visit.phase(s,line) == "choose","choice ready")
	return s


func home(s: WorldState, line: String, result: String) -> void:
	var city: String = Visit.Local.ORIGINS.find_key(line)
	check(Visit.destination(s,line) == city,"go home "+result)
	var no_trip := s.duplicate_state()
	no_trip.city = city
	check(not act(no_trip,line,"home"),"no fake return")
	go(s,city)
	var before := s.reputation("city",city)
	check(act(s,line,"home") and not act(s,line,"home"),"one response "+result)
	check(s.reputation("city",city) == before + int(result in Visit.HOME_TRUST),"home standing")
	s = restore(s)
	check(Visit.destination(s,line).is_empty(),"completed")
	for row in s.notebook:
		if row.kind != "field":
			continue
		var title := Journal.field_text(row.id,"title")
		check(title.length() > 0 and (I18n.lang() != "zh" or title.length() <= 10),row.id)
		check(not Journal.field_text(row.id,"body").is_empty(),row.id)
	paths += 1


func contract(s: WorldState) -> void:
	var order := Market.Freight.active(s)
	check(order.get("sample",false) and order.target == "genoa","signed sample")
	check(s.notebook.back().coin_delta == -order.cost and s.goods[Visit.BEAD] == 1,"price locked")
	check(Visit.destination(s,"coast1") == "genoa","deliver first")
	for op in ["loss","cancel","late"]:
		var other := s.duplicate_state()
		match op:
			"loss": executor.execute(other,[{"op":"goods","id":Visit.BEAD,"value":-1,"reason":"test"}])
			"cancel": executor.execute(other,[{"op":"freight","id":Visit.BEAD,"value":null,"reason":"test"}])
			"late": days(other,order.due-other.jdn+1)
		check(Visit.outcome(other,"coast1") == "unsold",op)
		home(other,"coast1","unsold")
	go(s,"genoa")
	var before := s.coins
	var sale := market.sell_effects(db.get_record(Visit.BEAD),db.get_record(s.city),s.jdn,s.seed,s.purchases[Visit.BEAD])
	check(executor.execute(s,sale).rejected.is_empty() and s.coins >= before+order.net,"market guarantee")
	check(s.notebook.back().coin_delta == s.coins-before,"actual proceeds")
	check(Visit.outcome(s,"coast1") == "delivered","sale recorded")
	home(restore(s),"coast1","delivered")


func sample(s: WorldState) -> void:
	check(not act(s,"coast1","paid") and s.notebook.back().coin_delta == 50,"deposit only")
	for invalid in [-1,s.days_elapsed+1,null]:
		var broken := s.duplicate_state()
		broken.memory_days[Visit.key("coast1","sample")] = invalid
		check(Visit.outcome(broken,"coast1") == "expired" and not act(broken,"coast1","wait"),"invalid sample day")
	for delay in [0,1,2,7,8]:
		var other := s.duplicate_state()
		days(other,delay)
		if delay < 2:
			check(act(other,"coast1","wait") and Visit.age(other) == 2,"only remaining wait")
		if delay <= 7:
			check(act(other,"coast1","paid") and other.coins == s.coins+100,"balance at "+str(delay))
			check(not act(other,"coast1","paid"),"no duplicate balance")
			home(other,"coast1","paid")
		else:
			check(not act(other,"coast1","paid") and act(other,"coast1","expired") and other.coins == s.coins,"expired")
			home(other,"coast1","expired")


func run(line: String, arm: String) -> bool:
	var solved := solve(line,arm)
	if line == "coast1":
		for reason in ["fare","full","mixed"]:
			var blocked := solved.duplicate_state()
			match reason:
				"fare": blocked.coins = 0
				"full": blocked.cargo_slots = 0
				"mixed": blocked.goods[Visit.BEAD] = 1
			var before := blocked.coins
			check(Visit.quote(market,blocked).reason == reason and not act(blocked,line,"ship") and before == blocked.coins,"blocked "+reason)
			check(act(blocked,line,"sell"),"broker without cargo")
	if line == "east5":
		var poor := solved.duplicate_state()
		poor.coins = 0
		check(not act(poor,line,"pay") and poor.notebook == solved.notebook and poor.city_reputation.is_empty(),"no partial debt")
	for action in Visit.ENDS[line]:
		var s := solved.duplicate_state()
		check(act(s,line,action) and not act(s,line,action),"one ending "+action)
		s = restore(s)
		check(s.notebook.back().jdn == s.jdn,"receipt dated on completion")
		check(Visit.outcome(s,line) == action,"saved choice")
		match action:
			"sample": sample(s)
			"ship": contract(s)
			_: home(s,line,action)
	return true


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for line in Visit.TOWNS:
			for arm in ["a","b"]:
				check(run(line,arm),"complete "+line+arm)
	check(not Notes.valid_field("visit.coast9.paid") and not Notes.valid_field("visit.east5.home_ship"),"reject impossible records")
	check(paths == 68,"all paths")
	print("VISIT paths=",paths," checks=",checks," failures=",failures)
	quit(int(failures>0))
