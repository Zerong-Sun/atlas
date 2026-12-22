extends "res://tests/test_story_visit.gd"

const Links = preload("res://core/city/story_links.gd")
const SOLUTIONS := {"basket":"two","buttons":"three","plank":"one","net":"two","smudge":"three",
	"wages":"one","bell":"two","thread":"two","lantern":"one","oars":"three"}


func investigate(s: WorldState, line: String, arm: String) -> void:
	go(s,Visit.TOWNS[line])
	s.flags["field.work."+line+".proof"] = true
	s.once_fired["ev-voyage-"+line+"-2"+arm] = true
	if line == "coast9":
		check(act(s,line,"solo"),"watch cargo")
	check(act(s,line,"near") and act(s,line,"far"),"ask both witnesses")
	for i in (3 if line == "coast8" else 1):
		check(act(s,line,Visit.answer(s,line)),"judge "+line)
	check(act(s,line,Visit.ENDS[line][0]),"settle "+line)


func play(s: WorldState, id: String, reverse: bool) -> void:
	check(id in Links.available(s),"available "+id)
	var conflict := s.duplicate_state()
	var line: String = Links.CASES[id][0]
	conflict.once_fired["ev-voyage-"+line+"-2a"] = true
	conflict.once_fired["ev-voyage-"+line+"-2b"] = true
	check(Links.phase(conflict,id).is_empty(),"inconsistent arms")
	var legacy := s.duplicate_state()
	legacy.flags.erase("field."+Links.sources(s,id)[0])
	legacy.notebook.clear()
	check(Links.phase(legacy,id) == "read","older verdict without separate note")
	s.pending_events.append("ev-test")
	check(not Links.act(s,executor,id,"left"),"open event")
	s.pending_events.clear()
	var step := "right" if reverse else "left"
	check(Links.act(s,executor,id,step) and not Links.act(s,executor,id,step),"once per page")
	s = restore(s)
	var away := s.duplicate_state()
	go(away,Links.other(s,id))
	check(Links.host(away,id) == s.city and Links.phase(away,id).is_empty(),"witness stays in original city")
	check(not Links.act(s,executor,id,SOLUTIONS[id]),"requires both pages")
	check(Links.act(s,executor,id,"left" if reverse else "right"),"second page")
	check(not Links.act(s,executor,id,"carry"),"no blind choice")
	for pick in Links.PICKS:
		if pick != SOLUTIONS[id]:
			var snapshot := s.flags.duplicate()
			check(not Links.act(s,executor,id,pick) and s.flags == snapshot,"retry costs nothing")
	check(Links.act(s,executor,id,SOLUTIONS[id]),"joint inference "+id)
	s = restore(s)
	var before := s.reputation("city",s.city)
	var coins := s.coins
	var date := s.jdn
	var stay := s.duplicate_state()
	check(Links.act(stay,executor,id,"keep") and stay.reputation("city",s.city) == before+1,"teach locally")
	if Links.CASES[id][1] == "local":
		var target: String = Visit.Local.ORIGINS.find_key(Links.suggestion(s,Links.CASES[id][0]))
		check(stay.revealed.get(target,0) == 1 and stay.notebook.back().source == target,"one city tip")
		check(s.revealed != stay.revealed and s.pursuit == stay.pursuit,"keep the current goal")
	check(Links.done(restore(stay),id) and not Links.act(stay,executor,id,"carry"),"no second ending")
	var city := Links.other(s,id)
	check(Links.act(s,executor,id,"carry") and s.reputation("city",s.city) == before,"no early reward")
	check(s.coins == coins and s.jdn == date and not Links.act(s,executor,id,"keep"),"no undeclared cost")
	s = restore(s)
	check(Links.destination(s,id) == city and s.notebook.back().source == city,"destination saved")
	var fake := s.duplicate_state()
	fake.city = city
	check(not Links.act(fake,executor,id,"arrive"),"no travel")
	go(s,"genoa")
	check(not Links.act(s,executor,id,"arrive"),"wrong city")
	days(s,120)
	go(s,city)
	before = s.reputation("city",city)
	check(Links.act(s,executor,id,"arrive") and s.reputation("city",city) == before+2,"arrival "+id)
	s = restore(s)
	if Links.CASES[id][1] == "local":
		check(s.revealed.get(s.notebook.back().source,0) == 1,"tip on delivery")
	check(not Links.act(s,executor,id,"arrive") and Links.destination(s,id).is_empty(),"no duplicate reward")
	paths += 1


func scenario(id: String, a: String, b: String, reverse: bool) -> void:
	var pair: Array = Links.CASES[id]
	var towns := Links.places(id)
	var s := WorldState.new()
	s.seed = "story-links"
	s.city = towns[0]
	s.jdn = 2193055
	s.coins = 10000
	if pair[1] == "local":
		if reverse:
			check(Visit.Local.act(s,executor,"look",s.city),"street first")
		investigate(s,pair[0],a)
		go(s,towns[0])
		check(Links.phase(s,id).is_empty(),"await home response")
		check(act(s,pair[0],"home"),"return to origin")
		var probe := s.duplicate_state()
		var follow := Links.suggestion(probe,pair[0])
		check(not follow.is_empty() and follow != pair[0],"another line to investigate")
		probe.once_fired["ev-voyage-"+follow+"-1"] = true
		check(Links.suggestion(probe,pair[0]) != follow,"skip an unavailable opening")
		probe.flags["field.work."+follow+".proof"] = true
		probe.once_fired["ev-voyage-"+follow+"-2a"] = true
		check(Links.suggestion(probe,pair[0]) == follow,"prefer an existing investigation")
		if not reverse:
			check(Links.phase(s,id).is_empty(),"await observation")
			check(Visit.Local.act(s,executor,"look",s.city),"street last")
	else:
		investigate(s,pair[1] if reverse else pair[0],b if reverse else a)
		check(Links.phase(s,id).is_empty(),"one line cannot stand in for two")
		investigate(s,pair[0] if reverse else pair[1],a if reverse else b)
	var sources := Links.sources(s,id)
	if sources.size() != 2:
		check(false,"two sources "+id)
		return
	check(sources[0].ends_with("evidence_"+a) and sources[1].ends_with("look" if b.is_empty() else "evidence_"+b),"actual branches")
	for src in sources:
		check(not Journal.field_text(src,"body").is_empty(),"readable evidence")
	play(s,id,reverse)


func simultaneous() -> void:
	var s := WorldState.new()
	s.seed = "several-witnesses"
	s.city = "caiju"
	s.jdn = 2193055
	s.coins = 10000
	for line in ["coast1","coast9","coast8","east5"]:
		investigate(s,line,"a")
	var active := Links.available(s)
	check(active.size() == 3,"three investigations on one street")
	for id in ["smudge","wages","bell"]:
		check(Links.act(s,executor,id,"left") and Links.act(s,executor,id,"right"),"two independent pages")
		check(Links.act(s,executor,id,SOLUTIONS[id]) and Links.act(s,executor,id,"carry"),"carry "+id)
	s = restore(s)
	for id in ["bell","wages","smudge"]:
		var city := Links.destination(s,id)
		go(s,city)
		check(Links.act(s,executor,id,"arrive"),"deliver in reverse order "+id)
		check(Links.done(s,id),"complete "+id)


func _init() -> void:
	db.load_all()
	market = Market.new(db)
	check(Links.CASES.keys() == SOLUTIONS.keys(),"all ten cases")
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for id in SOLUTIONS:
			for step in ["keep","carry","arrive"]:
				var key: String = "link."+id+"."+step
				var title := Journal.field_text(key,"title")
				check(Notes.valid_field(key) and not title.is_empty() and (title.length() <= 10 if lang == "zh" else title.split(" ",false).size() <= 10),key)
				check(not Journal.field_text(key,"body").is_empty(),key)
			for suffix in ["title","intro","one","two","three","retry","solved"]:
				check(I18n.has("link."+id+"."+suffix),"translation "+id+suffix)
			for a in ["a","b"]:
				for b in ([""] if Links.CASES[id][1] == "local" else ["a","b"]):
					for reverse in [false,true]:
						scenario(id,a,b,reverse)
	simultaneous()
	check(not Notes.valid_field("link.basket.solved") and not Notes.valid_field("link.fake.keep"),"invalid notes")
	check(paths == 128,"10 stories, both orders and languages")
	print("LINKS paths=",paths," checks=",checks," failures=",failures)
	quit(int(failures>0))
