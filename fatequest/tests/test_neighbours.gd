extends SceneTree

const Local = preload("res://core/city/neighbours.gd")
const Journal = preload("res://game/ui/journey_notebook.gd")
const Notes = preload("res://core/world/notebook.gd")
var exe := EffectExecutor.new()
var db := ContentDb.new()
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",label)
		failures += 1


func trip(s: WorldState, dest: String, days: int) -> void:
	exe.execute(s,[{"op":"days","value":days,"reason":"journey"},{"op":"goto","value":dest,"reason":"arrival"}])


func run(city: String) -> bool:
	var s := WorldState.new()
	s.city = city
	s.jdn = 2200000
	check(Notes.valid_field("local."+city+".home") == (city in Local.ORIGINS), "only authored returns")
	var other := "venice" if city != "venice" else "goa"
	check(Local.act(s,exe,"look",city),city + " look")
	check(Local.act(s,exe,"take",city),city + " promise")
	check(not Local.act(s,exe,"answer",city),city + " own answer refused")
	check(not Local.act(s,exe,"lie",city),city + " no return without travel")
	s.pending_events.append("pending")
	check(Local.options(s).is_empty(), "pending")
	s.pending_events.clear()
	if city in Local.ORIGINS:
		exe.execute(s,[{"op":"field_note","id":"work."+Local.ORIGINS[city]+".proof","remember":true,"reason":"proof"}])
		check(not Local.homecoming(s),"no premature return")
	trip(s,other,15)
	check(Local.act(s,exe,"look",other) and not Local.act(s,exe,"take",other),"only one promise")
	check(not Local.act(s,exe,"answer",other),"wrong recipient")
	var missed := s.duplicate_state()
	trip(missed,city,46)
	for step in ["miss","lie"]:
		var broken := missed.duplicate_state()
		check(Local.act(broken,exe,step,city) and Local.active(broken).is_empty(), step)
		check(not Local.act(broken,exe,"mend",city),"requires coin")
		broken.coins = 50
		check(Local.act(broken,exe,"mend",city) and broken.coins == 0,"repair")
		check(not Local.act(broken,exe,"gift",city),"no gift after repair")
	check(Local.act(s,exe,"answer",city) and not Local.act(s,exe,"answer",city),"one signed reply")
	for tardy in [false,true]:
		var returned := s.duplicate_state()
		trip(returned,city,46 if tardy else 45)
		var result := "late" if tardy else "kept"
		check(Local.act(returned,exe,result,city),city+" "+result)
		check(returned.reputation("city",city) == (1 if tardy else 2),"different trust")
		check(not Local.act(returned,exe,result,city),"no second report")
		check(Local.act(returned,exe,"gift",city) and not Local.act(returned,exe,"gift",city),"gift once")
		check(returned.coins == 150 and Local.active(returned) == "","settled")
		if city in Local.ORIGINS:
			check(Local.act(returned,exe,"home",city) and not Local.act(returned,exe,"home",city),"home once")
		check(Notes.restore(returned.notebook,returned.jdn) == returned.notebook,"dated notebook")
		for row in returned.notebook:
			for part in ["title","body"]:
				var copy := Journal.field_text(row.id,part)
				check(not copy.is_empty() and not copy.contains("local.") and not copy.contains("city."),row.id+copy.left(15))
	return true


func _init() -> void:
	db.load_all()
	var memory := WorldState.new()
	memory.city = "caiju"
	memory.seed = "memory"
	memory.jdn = 2200000
	memory.days_elapsed = 4
	memory.memory_days = {"start":0, "today":4, "future":5, "bad":"yesterday", "negative":-1}
	var loaded := SaveGame.deserialize(SaveGame.serialize(memory, WorldClock.new(memory.jdn)))
	check(not loaded.is_empty() and loaded.state.memory_days == {"start":0, "today":4}, "preserve valid dates only")
	for lang in ["zh","en"]:
		I18n.load_lang(lang)
		for c in db.get_table("cities"):
			check(c.id in Local.PLACES and run(c.id),"missing "+c.id)
			var a: Array = Local.PLACES[c.id]
			check(Vector2(a[1],a[2]).distance_to(Vector2(a[3],a[4]))>15,c.id+" overlapping stops")
	print("NEIGHBOURS cities=",Local.PLACES.size()," checks=",checks," failures=",failures)
	quit(int(failures > 0))
