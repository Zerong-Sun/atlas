extends SceneTree
## Resolve the same city art, voyage portraits and music groups as the game.
## Print a Markdown inventory without writing to the project or the player's saves.
const Music = preload("res://game/audio/audio_director.gd")

func _init() -> void:
	var db := ContentDb.new()
	db.load_all()
	I18n.load_lang("zh")
	var rows: Array[String] = []
	var shots := {}
	var groups := {}
	var missing := 0
	var entries := 0
	var scenes := 0
	var portraits := 0
	var overrides := 0
	for city: Dictionary in db.cities():
		var scene := MapArt.city_scene(city)
		var plate := scene.resource_path.get_file() if scene else "缺图"
		shots[plate] = shots.get(plate, 0) + 1
		if not scene:
			missing += 1
		var entry := MapArt.city_entry(city.id)
		if entry:
			entries += 1
		var group := Music._music_culture(city.culture)
		groups[group] = groups.get(group, 0) + 1
		var starts: Array[String] = []
		var count := 0
		for id: String in city.get("sites", []):
			if not id.begins_with("ev-voyage-"):
				continue
			var event := db.get_record(id)
			count += 1
			scenes += 1
			if id.ends_with("-1"):
				starts.append(I18n.t(event.title).trim_prefix("远行 · "))
			if MapArt.event_portrait(event, city.culture):
				portraits += 1
			if MapArt.event_scene(event, city) != scene:
				overrides += 1
		rows.append("|%s|%s|%s|%s|%s|%s|%d|%s|" % [
			I18n.t(city.name), city.id, plate, "有" if entry else "—",
			city.culture, group, count, "、".join(starts)])
	rows.sort()
	print("# 地点与远行素材对照表\n")
	print("按 Godot 运行时查询。入城列表示可取到入城图，实际播放还取决于入城流程。曲组按地点默认文化统计，特殊混音与现场曲另计。远行场数含互斥分支。\n")
	print("共 %d 处，%d 张不同城景，%d 处没有城景，%d 处有入城图。%d 场远行中，%d 场另配场景，%d 场配有人物或线索插图。\n" % [
		rows.size(), shots.size() - int(shots.has("缺图")), missing, entries, scenes, overrides, portraits])
	for group in ["shared","latin","indian_ocean"]:
		print("- %s 覆盖 %d 处" % [group,groups.get(group,0)])
	print("\n|地点|编号|城景|入城|文化|曲组|远行场数|首幕|\n|---|---|---|---|---|---|---:|---|")
	print("\n".join(rows))
	quit(1 if missing or I18n.missing_keys().size() else 0)
