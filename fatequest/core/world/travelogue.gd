extends RefCounted

## A finished chapter is a prefix of the real ledger, not a reconstruction
## from today's wallet, current employer or map knowledge.
const Local = preload("res://core/city/neighbours.gd")
const Logbook = preload("res://core/world/voyage_log.gd")
const Craft = preload("res://core/city/craft.gd")
const Four = preload("res://core/character/first_four.gd")
const Trades = preload("res://core/character/trade_stories.gd")

static func is_finale(id: String) -> bool:
	return id.begins_with("ev-voyage-") and id.get_slice_count("-") == 4 \
		and id.get_slice("-",3) in Logbook.endings(id)


static func chapters(s: WorldState) -> Array:
	var out := []
	for i in s.notebook.size():
		var row: Dictionary = s.notebook[i]
		if row.kind == "event" and row.choice == 0 and is_finale(row.id):
			out.append(i)
	return out

static func regret_key(index: int, row: Dictionary) -> String:
	return "memory.regret.%d.%s.%d" % [index,row.id,row.choice]

static func assemble(s: WorldState, db: ContentDb, end := -1) -> Dictionary:
	if end not in chapters(s):
		end = -1
	var last: int = s.notebook.size() if end < 0 else end+1
	var day: int = s.jdn if end < 0 else s.notebook[end].get("closed",s.notebook[end].jdn)
	var book := {"legs":[],"stops":[],"people":{},"choices":[],"open":[],"regrets":[],"finished":[],"date":day,
		"days":maxi(0,s.days_elapsed-(s.jdn-day)),"end":end}
	var origin := s.start_city if not s.start_city.is_empty() else s.city
	if not origin.is_empty(): book.stops.append(origin)
	for leg in s.journey_legs:
		if end >= 0 and book.legs.size() >= int(s.notebook[end].get("legs",s.journey_legs.size())): break
		if end >= 0 and int(leg.get("jdn",0)) > day: break
		book.stops.append(leg.to)
		book.legs.append(leg)
	var flags := {}
	var personal_line := Four.line_of(s.character)
	var unfinished := {}
	var promises := {}
	for i in last:
		var row: Dictionary = s.notebook[i]
		var id: String = row.id
		var entry := {"index":i,"row":row,"title":"","label":"","decision":true}
		if row.kind == "field" and id.begins_with("local.") and Local.valid(id):
			var home := id.get_slice(".",1)
			var person := "local."+Local.role(home)+".name"
			book.people["local."+home] = home
			entry.title = person
			entry.label = "local."+id.get_slice(".",2)+".title"
		elif row.kind == "field" and id.begins_with("companion."):
			var npc := db.get_record(id.get_slice(".",1))
			if not npc.has("name"): continue
			book.people[id] = row.city
			entry.title = npc.name
			entry.label = "craft.recruit"
		elif row.kind == "field" and Craft.valid(id):
			var place := id.get_slice(".",3)
			var step := id.get_slice(".",2)
			entry.decision = step not in ["meet","spent"]
			entry.title = "craft.job."+id.get_slice(".",1)
			entry.label = "craft.log."+step+".title"
			if step != "paid":
				book.people["helper."+place] = place
			if step in ["teach","meet","credit"]:
				promises[place] = row
			else:
				promises.erase(place)
		elif row.kind == "event":
			var page := db.get_record(id)
			if id.begins_with(Trades.PREFIX): page = Trades.page(id,s)
			if id.begins_with("ev-mail:"): page = preload("res://core/narrative/letters.gd").page(id)
			if page.is_empty(): continue
			if id.begins_with("ev-voyage-"):
				var line := id.get_slice("-",2)
				if not book.people.has(line): book.people[line] = row.city
				if is_finale(id):
					unfinished.erase(line)
					book.finished.append(page.title)
				else:
					unfinished[line] = row
				page = Four.page(page,personal_line,flags)
			entry.title = page.get("title","")
			if row.choice < 0 or row.choice >= page.get("choices",[]).size(): continue
			entry.label = page.choices[row.choice].label
			if id.begins_with("ev-voyage-"):
				var chosen: Dictionary = page.choices[row.choice]
				entry["result"] = chosen.get("resultText","")
				entry["followup"] = chosen.get("next","")
				# Replay the player's own work up to this point in the book.
				# Later decisions must not change an earlier chapter.
				for effect in chosen.get("effects",[]):
					if effect.op != "flag": continue
					if effect.value == Four.UNLOAD:
						flags[Four.UNLOAD] = true
						flags[Four.PASSED_ON] = s.flags.get(Four.PASSED_ON,false)
					elif str(effect.value).begins_with("first."+personal_line+"."):
						flags[effect.value] = true
		else:
			continue
		book.choices.append(entry)
		if s.flags.has(regret_key(i,row)): book.regrets.append(entry)
	for row in promises.values(): book.open.append(row)
	for row in unfinished.values(): book.open.append(row)
	return book
