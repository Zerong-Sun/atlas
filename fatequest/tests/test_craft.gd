extends SceneTree

const Craft = preload("res://core/city/craft.gd")
const Book = preload("res://core/world/travelogue.gd")
const Four = preload("res://core/character/first_four.gd")
const Routes = preload("res://core/world/known_routes.gd")
var db := ContentDb.new()
var executor := EffectExecutor.new()
var net := Travel.new(db,executor)
var rng := Rng.new("craft-test")
var fails := 0
var count := 0

func check(ok: bool,label: String) -> void:
	count += 1
	if not ok:
		fails += 1
		if fails < 12: printerr("FAIL ",label)

func fresh(city: String,job: String) -> WorldState:
	var s := WorldState.new()
	s.jdn = GameDate.from_gregorian(1325,6,14).jdn
	s.coins = 10000
	s.start_city = city
	s.city = city
	s.visited.append(city)
	s.seed = "local-"+city
	s.character = {"archetype_id":job}
	return s

func reload(s: WorldState) -> WorldState:
	return SaveGame.deserialize(SaveGame.serialize(s,WorldClock.new(s.jdn)),db).state

func solution(q: Dictionary) -> Dictionary:
	match q.kind:
		"chart": return {"turns":0,"direction":q.direction,"pins":[0,1,2]}
		"order": return {"order":[0,1,2]}
		_: return {"selected":q.sound,"inspected":[q.sound],"weights":q.weight,"margin":q.limit}

func geography() -> void:
	for city in db.cities():
		for role in Craft.ROLES:
			var s := fresh(city.id,role)
			s.life.vitality = 76
			var q := Craft.offer(net,s)
			var tag: String = city.id+" "+role
			check(not q.is_empty(),tag)
			if q.is_empty(): continue
			check(not Craft.settle(net,s,q,{},true),tag+" incomplete")
			if q.kind=="trade":
				check(db.get_record(q.good).has("base"),tag+" actual good")
				var labels := 0
				for i in 3:
					var lot := Craft.lot(q,i)
					labels += int(lot.seal==q.seal and lot.weight==q.weight)
				check(labels==1,tag+" one match")
				var bad := solution(q)
				bad.margin = q.limit+50
				check(Craft.pay(q,bad)==0,tag+" price limit")
			check(Craft.settle(net,s,q,solution(q),false),tag+" work")
			check(s.days_elapsed==1 and s.coins==10000+Craft.pay(q,solution(q)) and s.reputation("city",city.id)==1,tag+" fee")
			check(not Craft.settle(net,s,q,solution(q),true),tag+" duplicate")
			if q.kind=="chart":
				check(s.revealed.get(q.stop,0)>=2 and s.revealed.get(q.route,0)==3,tag+" ink")
			match role:
				"steppe": check(Travel.Company.ready(s,db.get_record(q.route),"ask"),tag+" prepared road")
				"healer": check(s.life.vitality==79,tag+" restored")
				"translator","pilgrim-scholar": check(s.etiquette.get(city.culture)==1,tag+" custom")
				"scribe","battuta": check(s.reputation("band",city.band)==1,tag+" account")
				"merchant","polo":
					if city.has("market"):
						check(s.notebook.back().kind=="quote",tag+" market evidence")
			check(not s.flags.has("craft.follow."+s.city),tag+" independent")

func arrive(s: WorldState) -> void:
	# Omit incidental road encounters, but do finish the actual booked leg.
	s.pending_events.clear()
	executor.execute(s,[{"op":"end_journey","reason":"fixture"}])

func meeting(ticket: bool) -> void:
	var s := fresh("caiju","cartographer")
	var q := Craft.offer(net,s,Travel.Wayside.FERRY)
	check(Craft.settle(net,s,q,solution(q),true),"teach")
	s = reload(s)
	check(s.coins==10150 and s.reputation("city","caiju")==2,"share payment")
	var ferry := db.get_record(Travel.Wayside.FERRY)
	check(net.depart(ferry,"ship",s,rng).ok,"follow actual departure")
	check(not Craft.redeem(s,executor,"caiju",ticket),"no meeting on the road")
	s = reload(s)
	check(not Craft.redeem(s,executor,"caiju",ticket),"no early claim after reload")
	arrive(s)
	arrive(s)
	s = reload(s)
	check(Craft.waiting(s)=="caiju" and s.city=="chinghianfu","apprentice waiting")
	var road := db.get_record(Four.CROSSING)
	if not ticket:
		check(net.depart(road,"foot",s,rng).ok,"leave before meeting")
		arrive(s)
		check(Craft.waiting(s).is_empty() and not Craft.redeem(s,executor,"caiju",false),"no remote claim")
		check(net.depart(road,"foot",s,rng).ok,"return to the meeting place")
		arrive(s)
		s = reload(s)
		check(Craft.waiting(s)=="caiju","still waiting after detour")
	var before := s.coins
	check(Craft.redeem(s,executor,"caiju",ticket),"reunion")
	check(not Craft.redeem(s,executor,"caiju",not ticket),"no double gift")
	s = reload(s)
	check(Craft.credit(s)==ticket and s.coins==before+(0 if ticket else 150),"saved credit")
	if ticket:
		s.coins = 0
		var guide := Routes.toward(net,s,"suju")
		check(guide.kind=="depart" and guide.gap==0,"ticket usable with no cash")
		check(not net.depart(road,"camel",s,rng).ok and Craft.credit(s),"failed purchase keeps credit")
		s.flags[Four.UNLOAD]=true
		check(net.depart(road,"riverboat",s,rng).ok,"prepaid first")
		check(not Craft.credit(s),"credit stays at issuing town")
		arrive(s)
		check(not Travel.prepaid(road,"riverboat",s),"no free reverse trip")
		s.coins = net.fare(road,"foot",s)
		check(net.depart(road,"foot",s,rng).ok,"pay for return")
		arrive(s)
		s = reload(s)
		check(s.coins == 0 and Craft.credit(s),"unspent after free crossing")
		var full := net.total_cost(road,"foot")
		check(net.depart(road,"foot",s,rng).ok,"zero fare from voucher")
		arrive(s)
		s = reload(s)
		check(not s.flags.has("craft.ticket.chinghianfu") and not s.flags.has("craft.payer.chinghianfu.caiju"),"once only")
		var leg: Dictionary = s.journey_legs.back()
		check(leg.cost==0 and leg.credit==full and leg.arrival_jdn==s.jdn,"actual discount preserved")
	var volume := Book.assemble(reload(s),db)
	check(volume.people.has("helper.caiju") and volume.open.is_empty(),"remembered reunion")
	check(volume.choices.size()==(4 if ticket else 3),"saved decisions")

func chapter() -> void:
	var s := fresh("caiju","cartographer")
	var em := EventMachine.new(db,ConditionEvaluator.new(db),executor)
	for step in ["1","2b","3b","4b","5bd"]:
		var id: String = "ev-voyage-east5-"+step
		var dest: String = db.get_record(id).when.cities[0]
		executor.execute(s,[{"op":"goto","value":dest,"reason":"fixture"}])
		check(em.choose(em.site(id,s),int(step in ["1","2b","4b"]),s,rng).resolved,id)
	var ends := Book.chapters(s)
	check(ends.size()==1,"one chapter")
	if ends.is_empty(): return
	var end: int = ends[0]
	var sealed := Book.assemble(s,db,end)
	check(sealed.people.has("east5") and sealed.choices[1].label=="ferry.unload" and sealed.stops.size()==5,"true actions")
	executor.execute(s,[{"op":"goto","value":"suju","reason":"fixture"},{"op":"days","value":3,"reason":"fixture"}])
	s = reload(s)
	check(Book.assemble(s,db,end)==sealed,"stable chapter after same-day detour and reload")
	var row: Dictionary = s.notebook[end]
	executor.execute(s,[{"op":"flag","value":Book.regret_key(end,row),"reason":"fixture"}])
	var now := Book.assemble(reload(s),db)
	check(now.regrets.size()==1 and now.stops.size()==6 and now.stops.back()=="suju","regret and return")

func boundaries() -> void:
	var s := fresh("caiju","merchant")
	var q := Craft.offer(net,s)
	var work := solution(q)
	var baseline := s.coins
	for patch in [{"round":-1},{"round":3},{"round":2},{"margin":25},{"inspected":null},{"weights":q.weight-1}]:
		var wrong := work.merged(patch,true)
		check(not Craft.settle(net,s,q,wrong,true),"invalid negotiation "+str(patch))
		check(s.coins==baseline and s.notebook.is_empty() and s.days_elapsed==0,"no partial settlement")
	check(Craft.pay(q,work.merged({"round":2,"margin":0},true))==150,"second refusal")
	s.jdn += 1
	check(not Craft.settle(net,s,q,work,false),"expired offer")
	s.jdn -= 1
	s.character.archetype_id = "polo"
	check(not Craft.settle(net,s,q,work,false),"borrowed offer")
	s.character.archetype_id = "merchant"
	s.city = "suju"
	check(not Craft.settle(net,s,q,work,false),"different city")
	s.city = "caiju"
	s.coins = EffectExecutor.COIN_MAX-50
	check(Craft.settle(net,s,q,work,false),"purse near cap")
	var book := Book.assemble(reload(s),db)
	var receipt: Dictionary = book.choices.front().row
	check(receipt.coin_delta==50 and receipt.deal==q.ask-q.limit,"actual deposit and agreed price saved separately")
	var old := {"from":"caiju","to":"chinghianfu"}
	s.journey_legs = [old,old.merged({"cost":"unknown","jdn":[],"mode":false,"credit":-1})]
	check(reload(s).journey_legs==[old,old],"ignore damaged receipt without losing the stop")
	var sketch := preload("res://game/ui/route_sketch.gd").new()
	sketch.coords = PackedVector2Array([Vector2.ZERO,Vector2(1,-1)])
	var points := sketch.project(Vector2(760,186))
	check(absf((points[1]-points[0]).angle()+PI/4)<0.01,"north-east remains north-east on a wide page")
	sketch.free()

func _init() -> void:
	db.load_all()
	I18n.load_lang("zh")
	check(Craft.bearing([0,0],[1,1])==1 and Craft.bearing([0,0],[-1,0])==6,"bearings")
	geography()
	boundaries()
	meeting(true)
	meeting(false)
	chapter()
	print("CRAFT cities=",db.cities().size()," roles=",Craft.ROLES.size()," checks=",count," failures=",fails)
	quit(int(fails>0))
