extends RefCounted

const Games = preload("res://core/minigames/city_games.gd")
const Reading = preload("res://core/divination/challenge_engine.gd")
var failed := false

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL: "+label)
		failed = true

func run() -> bool:
	_practice_sets()
	_purse()
	_preview_and_rhythm()
	_session_boundaries()
	_job_rules()
	_lesson_variants()
	var world := WorldState.new()
	world.seed = "minigames"
	world.city = "ormus"
	world.jdn = 2233445
	world.coins = 299
	var executor := EffectExecutor.new()
	check(not Games.available(world,"small"),"cannot overdraw purse")
	check(not Games.available(world,"pearls"),"cannot pledge missing cargo")
	world.coins = 1200
	var first := Games.new()
	var second := Games.new()
	check(first.start(world,"small") and second.start(world,"large"),"cash tables")
	check(first.dice.pair == second.dice.pair,"same dice for different sums")
	check(not first.settle(world,executor),"cannot cash out early")
	check(first.dice.play(0,0,true) >= 0 and first.dice.play(0,1,true) == -1,"only one flip")
	check(first.dice.play(0,0,false) >= 0 and first.dice.play(0,0,false) == -1,"two dice per hold")
	check(first.dice.turn == 2 and first.dice.value([4,4],0) == 0,"overload scores zero")
	check(first.settle(world,executor,true) and world.coins == 900,"surrender pays once")
	check(not second.settle(world,executor,true) and not first.settle(world,executor,true),"double settlement")
	var restored: WorldState = SaveGame.deserialize(SaveGame.serialize(world,WorldClock.new(world.jdn))).state
	check(not Games.available(restored,"small") and Games.available(restored,"practice"),"cap survives reload")
	world.jdn += 1
	check(Games.available(world,"small"),"next day opens table")
	for wager: String in ["small","large","pearls","tabriz-pearls"]:
		world.coins = 1200
		world.goods = {wager:1}
		world.purchases = {wager:{"bought":1,"unit":8000}}
		for result in [-1,0,1]:
			var w := world.duplicate_state()
			var g := Games.new()
			check(g.start(w,wager),"valid stake")
			for i in 6:
				check(g.dice.play(0,i%3,false) >= 0,"six legal responses")
			check(g.dice.play(0,0,false) == -1,"terminal lock")
			g.promised = 0
			g.dice.fleet = [[3,4],[4,4],[4,5]]
			g.dice.rival = [[2,3],[1,3],[2,5]]
			if result < 0: g.dice.fleet = [[6,6],[5,6],[5,6]]
			if result == 0: g.dice.fleet = g.dice.rival.duplicate(true)
			check(g.settle(w,executor) and g.result == result,"ship comparison")
			check(w.flags.has("delivery-ormus-0") == (result > 0),"delivery needs exact capacity")
			var lost: bool = wager in Games.PEARLS and result < 0
			check(w.coins == 1200 + (0 if lost else result * Games.STAKES[wager]),"exact payout")
			check(w.goods.has(wager) != lost and w.purchases.has(wager) != lost,"cargo and provenance")
			if wager in Games.PEARLS:
				check(w.flags.has("pearl-won") == (result > 0) and w.flags.has("pearl-lost") == lost,"story outcome")
			check(not g.settle(w,executor),"terminal settlement")
	# The promise and the wager can have opposite outcomes.
	for wager in ["small","practice"]:
		var w := world.duplicate_state()
		var g := Games.new()
		check(g.start(w,wager),"delivery table")
		g.promised = 0
		for i in 6: g.dice.play(0,i%3,false)
		g.dice.fleet = [[3,4],[6,6],[5,6]]
		g.dice.rival = [[2,3],[1,3],[2,5]]
		check(g.settle(w,executor) and g.result == -1 and g.delivered,"deliver despite a lost wager")
		var saved: WorldState = SaveGame.deserialize(SaveGame.serialize(w,WorldClock.new(w.jdn))).state
		check(saved.flags.has("delivery-ormus-0") == (wager == "small"),"only paid deliveries persist")
	for city: String in Games.Dice.LIMITS:
		var results := [0,0,0]
		var tactical := [0,0,0]
		for i in 200:
			var g := Games.Dice.new(city,Rng.new("harbor:%d" % i))
			for lane in [0,1,2,0,1,2]:
				if g.play(0,lane,false) < 0: return false
			results[1+signi(g.margin())] += 1
			var player := Games.Dice.new(city,Rng.new("harbor:%d" % i))
			for roll in 6:
				if not _play_for_capacity(player): return false
			tactical[1+signi(player.margin())] += 1
		print("harbor ",city," fixed first die A-B-C twice, loss/draw/win ",results)
		print("harbor ",city," fit to capacity, loss/draw/win ",tactical)
		check(tactical[2] > results[2],"a visible-board strategy beats fixed moves")
		check(not results.has(0),"all outcomes reachable")
	var q := Games.Quay.new(0)
	var before := q.boxes.duplicate()
	check(not q.move(3) and q.history.is_empty(),"blocked input")
	q.move(0)
	q.move(0)
	q.move(1)
	q.undo()
	check(q.boxes == before and q.history.size() == 2,"undo restores cargo")
	q.boxes[0] = Vector2i(1,1)
	check(q.hint() == -1,"a cornered crate needs undo")
	for level in 3:
		var route := Games.Quay.new(level)
		for i in [12,27,37][level]:
			if not route.move(route.hint()):
				check(false,"hint gave an illegal move")
				break
		check(route.solved() and route.hint() == -1,"shortest route from each quay")
	var tarot := Reading.new()
	tarot.configure({"kind":"reading","lives":3,"rounds":3},Rng.new("guest"))
	check(tarot.submit().code == "incomplete" and tarot.mistakes == 0,"no penalty for empty reading")
	tarot.act("cell",tarot.state.answer[1])
	tarot.act("cell",tarot.state.answer[0])
	check(tarot.submit().code == "wrong","roles matter in readings")
	tarot.act("undo")
	for i in 18:
		if tarot.status != "active": break
		var step := tarot.suggestion()
		if step.action == "submit": tarot.submit()
		else: tarot.act(step.action,step.index)
	check(tarot.status == "passed","can recover from a reversed reading")
	print("test_minigames: ", "FAIL" if failed else "PASS")
	return not failed

func _play_for_capacity(g: Games.Dice) -> bool:
	var move := g.advice()
	return g.play(move.index,move.ship,move.flip) >= 0

func _job_rules() -> void:
	var world := WorldState.new()
	world.seed = "jobs"
	world.jdn = 2211000
	world.coins = 0
	var executor := EffectExecutor.new()
	for city: String in Games.Trial.JOBS:
		world.city = city
		var g := Games.new()
		check(not g.start_job(world,3) and g.start_job(world,0),"valid city contract")
		check(not g.start_job(world,0) and not g.settle(world,executor),"one job, no early wages")
		var job := g.trial
		var start := job.s.duplicate(true)
		check(not job.play(-1) and job.s == start,"invalid input is inert")
		match job.kind:
			"chase":
				for i in 6: job.play(4)
				check(job.status=="escaped","camel reaches its gate")
			"reef":
				job.play(1)
				check(job.status=="stranded","a reef grounds the boat")
			"bid":
				check(job.play(4) and not job.play(4) and job.s.profit == -1,"inspection is paid once")
				for i in 3: job.play(3)
				check(job.status=="short","declining all lots earns nothing")
			"jade":
				check(not job.play(9),"empty scale")
				job.play(0)
				check(not job.play(9),"unequal loads")
				job.play(10)
				job.play((job.genuine+1)%4)
				check(job.status=="stone","wrong guess")
			"tile":
				for i in job.s.budget: job.play(8)
				check(job.status=="cracked","firing deadline")
			"echo":
				job.play(8)
				check(not job.play(10),"no hits during call")
				job.tick(15.0)
				check(job.status=="miss","silence cannot win")
		check(not job.play(0) and not job.undo() and not g.settle(world,executor) and world.coins==0,"loss is final and free")
	for level in 3:
		var echo := Games.Trial.new("echo",level,Rng.new("rhythm"))
		echo.play(8)
		var interval: float = Games.Trial.BEATS[level]
		echo.tick(interval*8.5)
		for i in 8:
			if Games.Trial.RHYTHMS[level][i]=="1": check(echo.play(10),"response on beat")
			echo.tick(interval)
		check(echo.status=="won" and echo.s.faults==0,"timed echo")
		for seed_index in 20:
			var tile := Games.Trial.new("tile",level,Rng.new(str(seed_index)))
			for i in 9:
				for j in 3:
					if tile.s.tiles[i] != tile.solution[i]: tile.play(i)
			check(tile.status=="won","reachable mosaic within budget")
	world.city = "maldive"
	var trip := Games.new()
	trip.start_job(world,0)
	for digit in "0212012": trip.trial.play(int(digit))
	world.jdn += 1
	check(not trip.settle(world,executor),"stale trip")
	world.jdn -= 1
	check(trip.settle(world,executor) and not trip.settle(world,executor) and world.coins == 200,"one wage")
	var restored: WorldState = SaveGame.deserialize(SaveGame.serialize(world,WorldClock.new(world.jdn))).state
	check(restored.flags.has("job-reef-0"),"first wage saved")

func _lesson_variants() -> void:
	var game := Reading.new()
	for variant in ["coins","moving","blocks"]:
		game.configure({"kind":"cast","variant":variant,"rounds":1},Rng.new("cast"))
		check(game.options().size() == {"coins":4,"moving":2,"blocks":3}[variant],"different observation questions")
	for variant in ["zodiac","jyotisha","palaces"]:
		game.configure({"kind":"rings","variant":variant,"rounds":1},Rng.new("gears"))
		var prev: int = game.state.rings[1]
		game.act("right",0)
		check(posmod(game.state.rings[1]-prev,12) == {"zodiac":1,"jyotisha":11,"palaces":2}[variant],"gear direction and ratio")
	game.configure({"kind":"memory","variant":"dream","rounds":1},Rng.new("cards"))
	check(game.matching(0,1) and not game.matching(0,0),"dream association")
	game.configure({"kind":"draft","variant":"astro","rounds":1},Rng.new("dice"))
	game.act("cell",0)
	game.act("cell",1)
	check(game.state.selected == [1],"only one face of each die")
	game.configure({"kind":"route","variant":"gates","rounds":1},Rng.new("door"))
	for i in [1,2,3]: game.act("cell",game.state.solution[i])
	check(not game.legal_step(12) and game.legal_step(game.state.solution[4]),"first gate forces a diagonal")
	game.configure({"kind":"trace","variant":"water","rounds":1},Rng.new("wave"))
	game.act("hide")
	var before: Array = game.state.selected.duplicate()
	game.act("cell",12)
	for i in 25:
		check(((i in game.state.selected) != (i in before)) == (i in [7,11,12,13,17]),"ripple neighbourhood")

func _session_boundaries() -> void:
	var w := WorldState.new()
	w.seed = "bounds"
	w.city = "ormus"
	w.jdn = 2233445
	w.coins = 1200
	var executor := EffectExecutor.new()
	var table := Games.new()
	check(table.start(w,"large"),"exact purse accepted")
	var other := w.duplicate_state()
	check(not table.settle(other,executor,true) and other.coins == 1200,"another world on the same date cannot settle")
	for block in ["event","journey","pending","death"]:
		var blocked := w.duplicate_state()
		match block:
			"event": blocked.active_event = "active"
			"journey": blocked.active_journey = {"route":"road"}
			"pending": blocked.pending_events.append("queued")
			"death": blocked.life.deceased = true
		check(not Games.available(blocked,"practice"),"blocked city "+block)
	w.goods = {"pearls":2}
	w.purchases = {"pearls":{"bought":1,"unit":8000,"granted":{"ormus":1}}}
	table = Games.new()
	check(table.start(w,"pearls") and table.settle(w,executor,true),"surrender a mixed lot")
	check(w.goods.pearls==1 and w.purchases.pearls=={"bought":1,"unit":8000} and w.coins==1200,"partial pearl loss retains bought cost")
	w.jdn += 1
	check(not Games.available(w,"pearls"),"one marriage across days")
	w.city = "zayton"
	w.coins = EffectExecutor.COIN_MAX-1
	table = Games.new()
	table.start_job(w,0)
	table.trial.play(9)
	table.trial.tick(10)
	for i in [0,2,4,6]: table.trial.play(i)
	table.trial.play(10)
	check(table.settle(w,executor) and table.reward == 1 and table.first_clear and w.coins == EffectExecutor.COIN_MAX,"show only credited amount at purse ceiling")
	var full := Games.new()
	full.start_job(w,1)
	full.trial.play(9)
	full.trial.tick(10)
	for i in [0,1,3,5]: full.trial.play(i)
	full.trial.play(10)
	check(full.settle(w,executor) and full.first_clear and full.reward == 0 and w.flags.has("job-echo-1"),"first clear persists even with no room for wages")

func _preview_and_rhythm() -> void:
	for city in Games.Dice.LIMITS:
		for seed_id in 30:
			var a := Games.Dice.new(city,Rng.new(str(seed_id)))
			var b := Games.Dice.new(city,Rng.new(str(seed_id)))
			for turn in 6:
				for i in 2:
					for ship in 3:
						a.preview(i,ship,true)
						a.preview(i,ship,false)
				check(a.pair==b.pair and a.fleet==b.fleet and a.rival==b.rival,"preview is pure")
				var flip := turn == seed_id%6
				var predicted := a.preview(turn%2,turn%3,flip)
				check(predicted==b.play(turn%2,turn%3,flip) and a.play(turn%2,turn%3,flip)==predicted,"preview matched")
			check(a.preview(1,2,false)==-1,"no preview after close")
	var echo := Games.Trial.new("echo",0,Rng.new("early"))
	echo.play(8)
	var beat: float = Games.Trial.BEATS[0]
	echo.tick(beat*8.05)
	echo.play(10)
	echo.tick(beat*2.45)
	for i in 3:
		echo.play(10)
		echo.tick(beat*2)
	check(echo.status=="won" and echo.s.faults==1 and echo.s.errors[0]=="early","one early hit costs one fault")

func _purse() -> void:
	for wager in ["small","large"]:
		var w := WorldState.new()
		w.seed = "port-purse"
		w.city = "ormus"
		w.jdn = 2222222
		w.goods = {"pearls":1}
		w.coins = 1200
		var game := Games.new()
		check(game.start(w,wager),"cash play starts")
		for i in 6: game.dice.play(0,i%3,false)
		game.dice.fleet = [[1,6],[2,6],[3,6]]
		game.dice.rival = [[1,1],[1,1],[1,1]]
		check(game.settle(w,EffectExecutor.new()),"cash win")
		var wait_days := Games.purse_days(wager)
		var restored: WorldState = SaveGame.deserialize(SaveGame.serialize(w,WorldClock.new(w.jdn))).state
		restored.jdn += wait_days-1
		check(Games.cash_wait(restored)==1 and not Games.available(restored,"large") and not Games.available(restored,"small"),"both stakes share a purse after reload")
		check(Games.available(restored,"practice") and Games.available(restored,"pearls"),"story and practice independent")
		restored.city = "venice"
		check(Games.available(restored,"small"),"other port untouched")
		restored.city = "ormus"
		restored.jdn += 1
		check(Games.available(restored,wager),"purse restored on due date")

func _practice_sets() -> void:
	var count := 0
	var executor := EffectExecutor.new()
	for city in ["kinsay","cascar","maldive","zayton","tauris","cotan","samarcanda"]:
		var w := WorldState.new()
		w.city = city
		w.seed = "practice"
		for stage in 3:
			for sheet in range(1,Games.Trial.Pack.SIZE+1):
				var game := Games.new()
				if city == "kinsay":
					check(game.start_quay(w,stage,sheet),"practice warehouse")
					var q := game.quay
					for step in q.par:
						var move := q.hint()
						if move<0 or not q.move(move):
							check(false,"quay hint "+str([stage,sheet,step]))
							break
					check(q.solved() and q.history.size()==q.par,"verified par "+str([stage,sheet]))
				else:
					check(game.start_job(w,stage,sheet),"practice "+city)
					var job := game.trial
					match job.kind:
						"chase","reef","tile":
							while job.status=="play" and job.history.size()<40:
								var before := job.s.duplicate(true)
								var a := job.next_move()
								check(before==job.s,"route hint pure")
								if a<0 or not job.play(a): break
							if job.kind=="chase": check(job.s.turn==4+2*stage,"earliest catch")
							if job.kind=="reef": check(job.s.waits==stage,"minimum waits")
						"bid":
							var path: String = Games.Trial.Pack.AUCTION[stage][sheet-1][1]
							job.play(4)
							for a in path: job.play(int(a))
						"echo":
							job.play(9)
							job.tick(10)
							for i in 8:
								if job.rhythm[i]=="1": job.play(i)
							job.play(10)
						"jade":
							for weighing in 2:
								var group: int = roundi(job.s.possible.size()/3.0)
								if group<1: break
								for i in group*2:
									job.play(job.s.possible[i])
									if i>=group: job.play(job.s.possible[i])
								job.play(9)
							if not job.s.guess: job.play(10)
							check(job.s.possible.size()==1,"unique suspect")
							job.play(job.s.possible[0])
					check(job.status=="won","play set "+str([city,stage,sheet]))
				check(not game.settle(w,executor),"a practice sheet cannot draw a wage")
				check(game.settle(w,executor,false,true) and game.reward==0 and w.coins==0 and w.flags.is_empty(),"gallery settlement")
				count += 1
	print("practice sheets checked ",count)
