extends SceneTree

# Hold the city fixed for 90 calendar days. A player may work every day and
# takes the same stake whenever eligible. No trade, loading or pearl delivery.
const Games = preload("res://core/minigames/city_games.gd")
const RUNS := 40
const START := 3600
const RESERVE := 1200
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var executor := EffectExecutor.new()
	for wager in ["none","small","large"]:
		for style in (["work"] if wager == "none" else ["fixed","fit"]):
			var totals := [0,0]
			var below := [0,0]
			var dips := 0
			var games := 0
			for city in Games.Dice.LIMITS:
				for i in RUNS:
					var w := WorldState.new()
					w.seed = "income-%d" % i
					w.city = city
					w.jdn = 2233445
					w.coins = START
					var dipped := false
					for day in range(1,91):
						if wager!="none" and Games.available(w,wager):
							var g := Games.new()
							if not g.start(w,wager):
								quit(1)
								return
							for turn in 6:
								var move := g.dice.advice() if style=="fit" else {"index":0,"ship":turn%3,"flip":false}
								g.dice.play(move.index,move.ship,move.flip)
							if not g.settle(w,executor):
								quit(1)
								return
							games += 1
						dipped = dipped or w.coins<RESERVE
						var quote := CityLife.day_quote(w,1)
						w.coins += quote.income
						w.city_life.work_credit = quote.credit
						w.jdn += 1
						if day in [30,90]:
							var index := int(day==90)
							totals[index] += w.coins
							if w.coins < RESERVE: below[index] += 1
					if dipped: dips += 1
			var n := RUNS*Games.Dice.LIMITS.size()
			print("BUDGET ",wager," ",style," n=",n," tables=",games," mean30=",snappedf(totals[0]/(100.0*n),.01)," mean90=",snappedf(totals[1]/(100.0*n),.01)," below=",below," any_dip=",dips)
	quit()
