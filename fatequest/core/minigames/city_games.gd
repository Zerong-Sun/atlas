extends RefCounted

## City catalogue and one-shot settlement. No debit until the final throw or
## explicit surrender; a paid table has the same dice on reload.
const Trial = preload("res://core/minigames/city_trial.gd")
const Dice = preload("res://core/minigames/harbor_dice.gd")
const Quay = preload("res://core/minigames/quay.gd")
const STAKES := {"practice": 0, "small": 300, "large": 1200, "pearls": 10000, "tabriz-pearls": 14000}
const PEARLS := ["pearls", "tabriz-pearls"]
const WAGES := [200, 400, 600]
# A loaded save creates a new WorldState even if seed, city and day match.
var _owner: WorldState
var sheet := 0
var trial: Trial
var dice: Dice
var quay: Quay
var city: String
var day: int
var stake := ""
var promised := -1
var delivered := false
var first_clear := false
var settled := false
var result := 0
var reward := 0
var discovery := ""

static func entry(id: String) -> String:
	if id in Dice.LIMITS: return "games.dice"
	if id == "kinsay": return "games.quay"
	if id in Trial.JOBS: return "jobs."+Trial.JOBS[id]
	return ""

static func paid_key(world: WorldState) -> String:
	return "harbor-%s-%d" % [world.city, world.jdn]

# One local purse. A cash loss costs the captain one trading day per silver.
# Dated flags survive old save formats without adding a new world-state field.
static func purse_days(wager: String) -> int:
	return int(STAKES[wager]) / 100 if wager in ["small","large"] else 0

static func _win_key(city_id: String, date: int, wager: String) -> String:
	return "harbor-win-%s-%d-%s" % [city_id,date,wager]

static func cash_wait(world: WorldState) -> int:
	for wager in ["large","small"]:
		var days := purse_days(wager)
		for age in days:
			if world.flags.has(_win_key(world.city,world.jdn-age,wager)):
				return days-age
	return 0

static func available(world: WorldState, wager: String) -> bool:
	if world.city not in Dice.LIMITS or wager not in STAKES: return false
	if not CityLife.blocked_reason(world).is_empty(): return false
	if wager == "practice": return true
	if world.flags.has(paid_key(world)): return false
	if wager in PEARLS:
		return world.city == "ormus" and int(world.goods.get(wager, 0)) > 0 \
			and not world.flags.has("pearl-won") and not world.flags.has("pearl-lost")
	return cash_wait(world)==0 and world.coins >= int(STAKES[wager])

func _bind(world: WorldState) -> bool:
	if _owner != null or not CityLife.blocked_reason(world).is_empty(): return false
	_owner = world
	city = world.city
	day = world.jdn
	return true

func start(world: WorldState, wager: String, practice_index: int = 0) -> bool:
	if not available(world, wager) or not _bind(world): return false
	stake = wager
	var seed := world.seed + ":" + paid_key(world)
	if wager == "practice": seed += ":practice:%d" % practice_index
	dice = Dice.new(city, Rng.new(seed))
	return true

func start_quay(world: WorldState, level: int, page := 0) -> bool:
	if page < 0 or page > Trial.Pack.SIZE: return false
	if world.city != "kinsay" or level not in range(Quay.LEVELS.size()) or not _bind(world): return false
	sheet = page
	quay = Quay.new(level,sheet)
	return true

func start_job(world: WorldState, level: int, page := 0) -> bool:
	if page < 0 or page > Trial.Pack.SIZE: return false
	if world.city not in Trial.JOBS or level not in range(WAGES.size()) or not _bind(world): return false
	sheet = page
	var seed := "%s:%s:%d:%d"%[world.seed,city,day,level]
	if page != 0 and Trial.JOBS[city] == "tile": seed = "mosaic:%d:%d" % [level,page]
	trial = Trial.new(Trial.JOBS[city],level,Rng.new(seed),sheet)
	return true

static func _effect(op: String, value: Variant, reason: String) -> Dictionary:
	return {"op": op, "value": value, "reason": reason}

func settle(world: WorldState, executor: EffectExecutor, surrender := false, exhibition := false) -> bool:
	if sheet > 0 and not exhibition: return false
	if exhibition and dice != null and stake != "practice": return false
	if settled or _owner == null or world != _owner or world.city != city or world.jdn != day:
		return false
	if not CityLife.blocked_reason(world).is_empty() or (surrender and (dice == null or dice.turn == Dice.ROUNDS)):
		return false
	var effects: Array = []
	var reason := "jobs."+trial.kind if trial != null else entry(city)
	if dice != null:
		if not available(world, stake) or (dice.turn < Dice.ROUNDS and not surrender): return false
		result = -1 if surrender else signi(dice.margin())
		if not surrender and promised in range(3):
			delivered = dice.load_value(dice.fleet[promised]) == int(dice.limits[promised])
		if stake != "practice":
			if delivered:
				effects.append(_effect("flag","delivery-%s-%d" % [city,promised],"games.dice"))
			effects.append(_effect("flag", paid_key(world), "games.dice"))
			if result > 0 and purse_days(stake) > 0:
				effects.append(_effect("flag",_win_key(city,day,stake),"games.dice"))
			if stake in PEARLS and result != 0:
				effects.append(_effect("flag", "pearl-won" if result > 0 else "pearl-lost", "games.dice"))
			if stake in PEARLS and result < 0:
				var loss := _effect("goods", -1, "games.dice")
				loss.id = stake
				effects.append(loss)
			else:
				reward = result * int(STAKES[stake])
	else:
		var mark: String
		var level: int
		if trial != null and trial.status == "won":
			level = trial.level
			mark = "job-%s-%d" % [trial.kind, level]
		elif quay != null and quay.solved():
			level = quay.level
			mark = "quay-%d" % level
		else:
			return false
		first_clear = not world.flags.has(mark)
		if first_clear:
			reward = WAGES[level]
			effects.append(_effect("flag", mark, reason))
	# The opening desk only checks the outcome. Never dispatch effects from it.
	if exhibition:
		first_clear = false
		reward = 0
		settled = true
		return true
	# A captain will talk after a friendly game too. A wager never gates a fact.
	var fact := ""
	if quay != null:
		fact = "port.crate"
	elif trial != null and trial.kind == "echo":
		fact = "journey.echo"
	elif dice != null and not surrender and result > 0:
		fact = "journey.sailing"
	if not fact.is_empty() and not world.flags.get("field." + fact, false):
		effects.append({"op":"field_note", "id":fact, "reason":"quayside-conversation"})
	else:
		fact = ""
	if reward != 0:
		effects.append(_effect("coins", reward, reason))
	if not executor.preview(world, effects).rejected.is_empty(): return false
	var previous := world.coins
	executor.execute(world, effects)
	reward = world.coins - previous
	discovery = fact
	settled = true
	return true
