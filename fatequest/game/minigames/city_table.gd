extends Control

signal changed
const Games = preload("res://core/minigames/city_games.gd")
const Leaf = preload("res://game/minigames/atelier.gd")
const Table = preload("res://game/minigames/table.gd")
const Score = preload("res://game/minigames/score.gd")
var model: Games
var world: WorldState
var effects: EffectExecutor
var board := Table.new()
var score := Score.new()
var actions := VBoxContainer.new()
var title: Label
var phase := ""
var promise := -1
var guide: Button
var advice: Label
var move_label: Label
var underway := false
var move_hint: Label

var pending := ""
var quitting := false
var practice_index := 0
var last := ""
var scroll := ScrollContainer.new()
var close_button: Button
var landscape := TextureRect.new()
const PLATES := {"venice":"venice-quay", "zayton":"quanzhou-harbor", "ormus":"hormuz-port", "kinsay":"kinsay"}

func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(score)
	var shade := ColorRect.new()
	shade.color = Palette.scrim_color()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(center)
	var paper := PanelContainer.new()
	Panels.apply_card(paper,"atlas")
	center.add_child(paper)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	paper.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(Leaf.Art.emblem(58))
	title = Panels.label("",25,Palette.accent())
	title.add_theme_font_override("font",Panels.title_font())
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	guide = Panels.translated_button("games.guide",_rules)
	header.add_child(Leaf.dress(guide))
	close_button = Panels.translated_button("games.close",close)
	header.add_child(Leaf.dress(close_button))
	column.add_child(Panels.rule())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",18)
	column.add_child(row)
	row.add_child(board)
	board.picked.connect(_pick)
	board.loaded.connect(_load_ship)
	board.job_pressed.connect(_touch_job)
	board.stepped.connect(_move)
	set_process(false)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	actions.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_theme_constant_override("separation",9)
	var sidebar := VBoxContainer.new()
	sidebar.size_flags_horizontal = SIZE_EXPAND_FILL
	sidebar.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.add_child(sidebar)
	sidebar.add_child(actions)
	landscape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	landscape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	landscape.size_flags_vertical = SIZE_EXPAND_FILL
	landscape.mouse_filter = MOUSE_FILTER_IGNORE
	Leaf.mask(landscape)
	landscape.set_meta("decorative_panel_art",true)
	sidebar.add_child(landscape)
	resized.connect(_fit)

func _fit() -> void:
	var width := clampf(size.x-90,540,1016)
	var side := minf(520,width*.52)
	board.custom_minimum_size = Vector2(side,side*436/520)
	board.size_flags_vertical = SIZE_SHRINK_CENTER
	scroll.custom_minimum_size = Vector2(width-side-18,minf(size.y-150,456))

func open(state: WorldState, executor: EffectExecutor) -> void:
	if visible or Games.entry(state.city).is_empty() or not CityLife.blocked_reason(state).is_empty(): return
	world = state
	close_button.text = _t("close")
	guide.text = _t("guide")
	promise = -1
	if state.city in PLATES:
		landscape.texture = load("res://assets/art/scene-%s.webp" % PLATES[state.city])
	else:
		landscape.texture = load("res://assets/art/city-%s-entry.webp"%state.city)
	landscape.visible = not UiScale.high_contrast
	Leaf.room(self, landscape.texture)
	board.set_scene(landscape.texture,state.city)
	effects = executor
	title.text = I18n.t(Games.entry(world.city)) + "   ·   " + I18n.t("city."+world.city+".name")
	show()
	_fit()
	if world.city in Games.Trial.JOBS and world.city != "zayton":
		_job_menu()
	else:
		score.begin("quay" if world.city == "kinsay" else world.city)
		_lobby()

func _t(key: String) -> String:
	return I18n.t("games."+key)

func _line(copy: String, highlight := false) -> Label:
	var label := Panels.label(copy,18 if highlight else 16,Palette.accent() if highlight else Palette.ink())
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(label)
	return label

func _button(id: String, copy: String, cb: Callable, primary := false, parent: Container = null) -> Button:
	var b := Panels.primary_button(copy,cb) if primary else Panels.styled_button(copy,cb)
	Leaf.dress(b)
	b.name = id
	if copy in ["↑","←","↓","→","↗","↘","↑↑","←←","↓↓","→→"]:
		Leaf.direction(b,copy)
	b.add_theme_font_size_override("font_size",16)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	(parent if parent else actions).add_child(b)
	return b

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	actions.add_child(row)
	return row

func _clear() -> void:
	phase = ""
	board.live = false
	guide.visible = false
	board.illustrate = false
	board.show_pair = false
	board.show_pearls = false
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0
	board.game = model
	board.queue_redraw()

func _rules() -> void:
	underway = phase == "turn"
	_clear()
	phase = "rules"
	board.show_pair = true
	board.stop_motion()
	_line(_t("guide"),true)
	for i in 4: _line(_t("rule%d" % i))
	_button("Back",_t("back"),_back,true).grab_focus()

func _back() -> void:
	if underway: _turn()
	else: _lobby()

func _tale() -> void:
	_clear()
	phase = "tale"
	board.illustrate = true
	_line(_t(world.city+"_title"),true)
	_line(_t(world.city+"_tale"))
	_line(_t("delivery"))
	for lane in [0,2]:
		var key := world.city+str(lane)
		if world.flags.has("delivery-%s-%d" % [world.city,lane]):
			_line(_t(key+"_after"))
		else:
			var order := _t(key)+"  ·  %s / %d" % [char(65+lane),model.dice.limits[lane]]
			_button("Order%d"%lane,order,_promise.bind(lane))
	_button("Return",_t("decline"),_promise.bind(-1))

func _promise(lane: int) -> void:
	promise = lane
	_lobby()

func _order() -> String:
	return _t(world.city+str(promise))+"  ·  %s / %d" % [char(65+promise),model.dice.limits[promise]]

func _lobby() -> void:
	board.stop_motion()
	board.promised = promise
	pending = ""
	quitting = false
	model = Games.new()
	board.selected = 0
	board.flip = false
	_clear()
	if world.city == "kinsay":
		landscape.texture = Table.Plates.scene("kinsay")
		model.start_quay(world,0)
		_line(_t("quay_intro"),true)
		_line(_t("quay_rules"))
		for i in Games.WAGES.size():
			var pay := _t("paid") if world.flags.has("quay-%d" % i) else _t("wage") % Panels.money(Games.WAGES[i])
			_button("Shift%d"%i,_t("shift%d"%i)+"    ·    "+pay,_shift.bind(i))
		return
	model.start(world,"practice",practice_index)
	guide.visible = true
	board.show_pair = true
	_line(_t(world.city),true)
	_line(_t("rules"))
	_line(_t("purse") % Panels.money(world.coins))
	var choices := _row()
	_button("Practice",_t("practice"),_start.bind("practice"),true,choices)
	_button("Tale",_t("tale") if promise < 0 else _t("change"),_tale,false,choices)
	if world.city == "zayton": _button("Song",_j("echo"),_job_menu)
	if promise >= 0: _line(_order(),true)
	if world.flags.has(Games.paid_key(world)):
		_line(_t("tomorrow"))
	else:
		var row := _row()
		for id: String in ["small","large"]:
			_button(id,_t("bet")%Panels.money(Games.STAKES[id]),_confirm.bind(id),false,row).disabled = not Games.available(world,id)
	if world.city == "ormus":
		if world.flags.has("pearl-won"): _line(_t("remember_win"))
		elif world.flags.has("pearl-lost"): _line(_t("remember_loss"))
		else:
			_line(_t("pearl_intro"))
			for id: String in Games.PEARLS:
				if Games.available(world,id):
					_button(id,_t("pledge") % I18n.t("good."+id+".name"),_confirm.bind(id))

func _confirm(id: String) -> void:
	pending = id
	_clear()
	board.show_pearls = id in Games.PEARLS
	var sum := Panels.money(Games.STAKES[id])
	_line(_t("pledge_story") if id in Games.PEARLS else _t("wager"),true)
	if id in Games.PEARLS:
		_line(_t("risk_goods") % [sum,I18n.t("good."+id+".name")])
	else:
		_line(_t("risk") % [sum,sum])
	_line(_t("limit"))
	_button("Cancel",_t("cancel"),_lobby)
	_button("Accept",_t("accept"),_start.bind(id),true)
	actions.get_node("Cancel").grab_focus()

func _start(id: String) -> void:
	if id != "practice" and pending != id: return
	model = Games.new()
	if not model.start(world,id,practice_index):
		_lobby()
		return
	model.promised = promise
	practice_index += 1
	pending = ""
	last = ""
	score.hit("cast")
	board.animate("roll",.42)
	_turn()

func _on_turn() -> bool:
	return visible and model.dice != null and not model.settled and not quitting and phase == "turn"

func _turn() -> void:
	_clear()
	phase = "turn"
	board.live = true
	board.show_pair = true
	var d := model.dice
	var caption := _t("practice")
	if model.stake in Games.PEARLS: caption = _t("pledge") % I18n.t("good."+model.stake+".name")
	elif model.stake != "practice": caption = _t("bet") % Panels.money(Games.STAKES[model.stake])
	guide.visible = true
	_line(_t("round") % (d.turn+1)+"    ·    "+caption,true)
	if promise >= 0: _line(_order())
	_line(_t("turn_rule"))
	var pair := _row()
	pair.name = "Dice"
	for i in 2: _button("Die%d"%i,"",_pick.bind(i),false,pair)
	_button("Flip","",_flip).disabled = d.flipped
	_line("",true).name = "Allocation"
	var ships := _row()
	ships.name = "Ships"
	for i in 3:
		_button("Ship%d"%i,"",_load_ship.bind(i),false,ships).disabled = d.fleet[i].size() == 2
	if last != "": _line(last)
	if model.stake == "practice":
		_button("Tip",_t("tip"),_advise)
		advice = _line("")
		advice.hide()
	_preview()
	pair.get_child(board.selected).grab_focus()

func _preview() -> void:
	var d := model.dice
	var held := d.pair[board.selected]
	if board.flip: held = 7-held
	for i in 2:
		var b: Button = actions.get_node("Dice/Die%d"%i)
		b.text = _t("take") % (held if board.selected == i else d.pair[i])
		b.set_meta("primary_action",board.selected == i)
		Panels.style_button(b)
		b.add_theme_font_size_override("font_size",16)
	var flip_button: Button = actions.get_node("Flip")
	flip_button.text = _t("spent" if d.flipped else ("restore" if board.flip else "flip"))
	actions.get_node("Allocation").text = _t("load") % [held,d.pair[1-board.selected]]
	for i in 3:
		var n := d.load_value(d.fleet[i])+held
		var full: bool = d.fleet[i].size() == 2
		var preview := "—" if full else ("%d/%d" % [n,d.limits[i]])
		if not full and n > int(d.limits[i]): preview = "%d → 0" % n
		actions.get_node("Ships/Ship%d"%i).text = char(65+i)+"  "+preview
	board.queue_redraw()

func _advise() -> void:
	var move := model.dice.advice()
	var reason := "spare" if model.dice.fleet[move.ship].is_empty() else "fit"
	if move.space < 0: reason = "bust"
	advice.text = _t("suggest_flip" if move.flip else "suggest") % [model.dice.pair[move.index],char(65+move.ship)]+" "+_t(reason)
	advice.show()
	scroll.ensure_control_visible.call_deferred(advice)

func _pick(i: int) -> void:
	if not _on_turn() or board.delivering() or i == board.selected: return
	board.stop_motion()
	board.selected = i
	board.animate("select",.16)
	board.flip = false
	_preview()

func _flip() -> void:
	if not _on_turn() or board.delivering() or model.dice.flipped: return
	board.flip = not board.flip
	score.hit("tick")
	board.animate("flip",.24)
	_preview()

func _load_ship(i: int) -> void:
	if not _on_turn(): return
	if board.delivering(): return
	var spare := model.dice.pair[1-board.selected]
	var reply := model.dice.play(board.selected,i,board.flip)
	if reply < 0: return
	last = _t("reply") % [spare,char(65+reply)]
	board.deliver(i,reply,board.selected)
	board.selected = 0
	board.flip = false
	if model.dice.turn == Games.Dice.ROUNDS: _finish()
	else:
		score.hit("cast")
		_turn()

func _shift(i: int) -> void:
	landscape.texture = load("res://assets/art/scene-kinsay.webp")
	board.stop_motion()
	model = Games.new()
	if not model.start_quay(world,i): return
	_quay()

func _quay() -> void:
	_clear()
	var q := model.quay
	phase = "quay"
	board.live = true
	move_label = _line("",true)
	_line(_t("quay%d"%q.level))
	_line(_t("quay_rules"))
	var grid := GridContainer.new()
	grid.columns = 3
	actions.add_child(grid)
	for i in [-1,0,-1,1,2,3]:
		if i < 0: grid.add_child(Control.new())
		else: _button("Move%d"%i,["↑","←","↓","→"][i],_move.bind(i),false,grid)
	var row := _row()
	_button("Undo",I18n.t("challenge.ui.undo"),_undo,false,row)
	_button("Restart",I18n.t("challenge.ui.retry"),_shift.bind(q.level),false,row)
	_button("Hint",_t("hint"),_quay_hint,false,row)
	move_hint = _line("",true)
	_update_quay()
	_button("Shifts",_t("again"),_lobby)
	grid.get_child(1).grab_focus()

func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed): return
	if phase == "job" and model.trial.kind == "echo" and event.keycode == KEY_SPACE and not model.trial.s.manual and model.trial.s.clock >= 0:
		get_viewport().set_input_as_handled()
		if not event.echo: _job_act(10)
		return
	if phase != "quay": return
	var i := [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT,KEY_W,KEY_A,KEY_S,KEY_D].find(event.keycode)
	if i >= 0:
		get_viewport().set_input_as_handled()
		_move(i%4)

func _move(i: int) -> void:
	var q := model.quay
	var old := q.porter
	var cargo := q.boxes.duplicate()
	if not q.move(i): return
	board.porter_from = old
	board.boxes_from = cargo
	board.animate("walk",.13)
	if cargo != q.boxes: score.hit("slide")
	if q.solved(): _finish()
	else: _update_quay()

func _update_quay() -> void:
	var q := model.quay
	move_label.text = _t("shift%d"%q.level)+"   ·   "+_t("steps")%q.history.size()
	actions.find_child("Undo",true,false).disabled = q.history.is_empty()
	move_hint.hide()
	board.queue_redraw()

func _quay_hint() -> void:
	var step := model.quay.hint()
	move_hint.text = _t("dead") if step < 0 else _t("go") % ["↑","←","↓","→"][step]
	move_hint.show()

func _undo() -> void:
	board.stop_motion()
	model.quay.undo()
	_update_quay()

func _discovery() -> void:
	if model.discovery.is_empty():
		return
	var key := "ui.field." + model.discovery
	_line(I18n.t("ui.notebook.saved") % I18n.t(key + ".title"), true)
	_line(I18n.t(key + ".body"))


func _finish(surrender := false) -> void:
	if model.settled: return
	_clear()
	if not model.settle(world,effects,surrender):
		quitting = false
		_line(_t("expired"))
		return
	quitting = false
	if model.quay:
		landscape.texture = Table.Plates.scene("kinsay")
		_line(_t("quay_done"),true)
		_line(_t("quay_after%d" % model.quay.level))
		_line(_t("steps") % model.quay.history.size())
		if model.quay.level < 2:
			_button("Next",_t("next"),_shift.bind(model.quay.level+1),true)
		_line(_t("paid") if not model.first_clear else _t("wage")%Panels.money(model.reward))
	else:
		_line(_t("surrendered" if surrender else ["loss","draw","win"][model.result+1]),true)
		if not surrender:
			_line(last)
			var d := model.dice
			var won := 0
			var lost := 0
			for i in 3:
				var diff := d.value(d.fleet[i],i)-d.value(d.rival[i],i)
				if diff > 0: won += 1
				if diff < 0: lost += 1
			_line(_t("score") % [won,lost,3-won-lost])
			if promise >= 0:
				_line(_t(world.city+str(promise)+"_after" if model.delivered else "missed"))
			elif model.stake not in Games.PEARLS: _line(_t(world.city+"_after"))
		if model.stake in Games.PEARLS and model.result != 0:
			_line(_t("pearl_win" if model.result > 0 else "pearl_loss"))
		if model.stake == "practice": _line(_t("practice"))
		elif model.stake in Games.PEARLS and model.result < 0: _line("−1  "+I18n.t("good."+model.stake+".name"))
		else: _line(_t("net")%Panels.money(model.reward))
	_line(_t("purse")%Panels.money(world.coins))
	promise = -1
	_button("Again",_t("again"),_lobby,model.quay == null)
	_button("Done",_t("close"),close)
	_discovery()
	if model.dice != null and model.result <= 0:
		_line(I18n.t("ui.field.alternative"))
	if model.first_clear or not model.discovery.is_empty() or (model.dice != null and model.stake != "practice"):
		changed.emit()
	var director := get_node_or_null("/root/AudioDirector")
	if director: director.sfx("chime" if model.result > 0 or model.quay else "wood")

# Loading replaces the entire journey. Do not prompt for surrender or let
# pending buttons carry actions, music or an old WorldState into the new one.
func reset_session() -> void:
	set_process(false)
	hide()
	board.stop_motion()
	board.job_art.previous = {}
	promise = -1
	pending = ""
	quitting = false
	underway = false
	practice_index = 0
	model = null
	world = null
	effects = null
	_clear()

func close() -> void:
	board.stop_motion()
	set_process(false)
	score.stream_paused = false
	if phase == "rules":
		_back()
		return
	if phase == "tale":
		_lobby()
		return
	if quitting:
		quitting = false
		_turn()
		return
	if _on_turn() and model.stake != "practice":
		quitting = true
		_clear()
		board.show_pair = true
		_line(_t("forfeit"),true)
		_button("Resume",_t("resume"),close,true)
		_button("Concede",_t("concede"),_finish.bind(true))
		actions.get_node("Resume").grab_focus()
		return
	hide()

func _j(key: String) -> String:
	return I18n.t("jobs."+key)

func _job_menu() -> void:
	set_process(false)
	board.stop_motion()
	board.job_art.previous = {}
	board.job_art.selected = -1
	score.stream_paused = false
	var key: String = Games.Trial.JOBS[world.city]
	score.begin(key)
	model = Games.new()
	if not model.start_job(world,0):
		hide()
		return
	_clear()
	phase = "job_menu"
	title.text = _j(key)+"   ·   "+I18n.t("city."+world.city+".name")
	_line(_j(key+"_voice"),true)
	_line(_j(key+"_rule"))
	for i in Games.WAGES.size():
		var wage := _t("paid") if world.flags.has("job-%s-%d"%[key,i]) else _t("wage")%Panels.money(Games.WAGES[i])
		var b := _button("Stage%d"%i,"%s   ·   %s"%[_j(key+str(i)),wage],_job_begin.bind(i))
		if i == 0: b.grab_focus()
	if key == "echo": _button("DiceTable",_t("dice"),_return_to_dice)

func _return_to_dice() -> void:
	score.begin("zayton")
	title.text = _t("dice")+"   ·   "+I18n.t("city.zayton.name")
	_lobby()

func _job_begin(level: int) -> void:
	set_process(false)
	model = Games.new()
	if not model.start_job(world,level):
		hide()
		return
	board.stop_motion()
	board.job_art.previous = {}
	board.job_art.selected = -1
	score.stream_paused = false
	_job_render()

func _job_button(parent: Container, index: int, text: String, disabled := false) -> Button:
	var b := _button("Play%d"%index,text,_job_act.bind(index),false,parent)
	b.disabled = disabled
	return b

func _job_render(focus := -1) -> void:
	_clear()
	var game := model.trial
	var s := game.s
	phase = "job"
	board.live = true
	_line(_j(game.kind+str(game.level)),true)
	_line(_j(game.kind+"_rule"))
	match game.kind:
		"chase":
			for row in 2:
				if row == 1 and not s.sprint: break
				var line := _row()
				for i in 4:
					var id := i+5*row
					_job_button(line,id,["↑","←","↓","→"][i].repeat(row+1),game.destination(id)<0)
				if not row: _job_button(line,4,_j("stay"))
		"reef":
			var row := _row()
			for i in 3: _job_button(row,i,["↗","→","↘"][i],s.lane+i-1 not in range(3))
			_job_button(row,3,_j("wait"),s.waits >= 2)
		"tile","jade":
			var row: HBoxContainer
			for i in (9 if game.kind == "tile" else s.pans.size()):
				if i%3 == 0: row = _row()
				if game.kind == "tile":
					var tile := _job_button(row,i,str(i+1))
					tile.icon = Leaf.ROSE
					tile.expand_icon = true
					tile.add_theme_constant_override("icon_max_width",22)
					continue
				var tag := _j(["off","left","right"][s.pans[i]])
				if s.get("guess",false): tag = _j("pick")
				_job_button(row,i,str(i+1)+" "+tag)
			if game.kind == "jade":
				row = _row()
				if not s.guess: _job_button(row,9,_j("weigh"),s.pans.count(1)==0 or s.pans.count(1)!=s.pans.count(2))
				if s.weighs < 2: _job_button(row,10,_j("return" if s.guess else "guess"))
		"bid":
			var row := _row()
			for i in 3:
				var price := int(s.lots[s.turn][0])+i
				_job_button(row,i,_j("offer")%price,s.cash<price)
			row = _row()
			_job_button(row,3,_j("pass"))
			_job_button(row,4,_j("inspect"),s.checked or s.cash < 1)
		"echo":
			if s.clock < 0:
				_job_button(actions,8,_j("live"))
				_job_button(actions,9,_j("manual"))
			elif s.manual and s.beat >= 8:
				var row := _row()
				for i in 8:
					if i == 4: row = _row()
					_job_button(row,i,str(i+1)+(" ✓" if i in s.hits else ""))
				_job_button(actions,10,_j("check"))
			elif not s.manual:
				_job_button(actions,10,_j("tap"),s.beat < 8)
			else: _line(_j("listen"),true)
	var nav := _row()
	if game.kind in ["chase","reef","tile"]:
		_button("StepBack",I18n.t("challenge.ui.undo"),_job_undo,false,nav).disabled = game.history.is_empty()
	_button("Restart",I18n.t("challenge.ui.retry"),_job_begin.bind(game.level),false,nav)
	_button("Jobs",_j("jobs"),_job_menu,false,nav)
	var target := actions.find_child("Play%d"%focus,true,false) as Button
	if target == null or target.disabled:
		for b in actions.find_children("Play*","Button",true,false):
			if not b.disabled:
				target = b
				break
	if target != null and not target.disabled: target.grab_focus()

func _job_undo() -> void:
	if phase != "job" or not model.trial.undo(): return
	board.stop_motion()
	board.job_art.previous = {}
	_job_render()

func _touch_job(index: int) -> void:
	if phase != "job" or not visible: return
	# Looking at a lot must never silently spend the inspection fee.
	if model.trial.kind == "bid":
		var inspect := actions.find_child("Play4",true,false) as Button
		if inspect and not inspect.disabled:
			inspect.grab_focus()
			board.animate("inspect",.35)
		return
	_job_act(index)

func _job_act(index: int) -> void:
	if phase != "job" or not visible: return
	var game := model.trial
	var old := game.s.duplicate(true)
	if not game.play(index): return
	if game.kind == "echo":
		if old.clock < 0:
			score.stream_paused = true
			set_process(true)
		elif game.status == "play": score.hit("clap")
	else:
		score.hit("glaze" if game.kind in ["tile","jade"] else "slide")
		board.job_art.previous = old
		board.job_art.selected = index
		board.animate("job",.36 if game.kind == "jade" else .24)
	if game.status != "play": _job_finish()
	elif game.kind == "echo" and not game.s.manual and old.clock >= 0: board.queue_redraw()
	else: _job_render(index)

func _process(dt: float) -> void:
	if phase != "job" or not visible or model.trial.kind != "echo":
		set_process(false)
		return
	var game := model.trial
	var old := int(game.s.beat)
	var period: float = Games.Trial.BEATS[game.level]
	var last_sound := floori(game.s.clock/period-.5)
	game.tick(dt)
	var at := int(game.s.beat)
	if game.status != "play":
		_job_finish()
		return
	if old < 8 and at >= 8: _job_render(10)
	var sound := floori(game.s.clock/period-.5)
	if last_sound != sound and (sound < 8 or not game.s.manual):
		score.hit("call" if sound < 8 and Games.Trial.RHYTHMS[game.level][sound]=="1" else "tick")
	board.queue_redraw()

func _job_finish() -> void:
	set_process(false)
	score.stream_paused = false
	_clear()
	phase = "job_end"
	var game := model.trial
	if game.status == "won" and model.settle(world,effects):
		_line(_j(game.kind+"_won"),true)
		_line(_t("paid") if not model.first_clear else _t("wage")%Panels.money(model.reward))
		_discovery()
		if model.first_clear or not model.discovery.is_empty(): changed.emit()
		if game.level < 2: _button("Next",_j("next"),_job_begin.bind(game.level+1),true).grab_focus()
		score.hit("glaze")
	else:
		_line(_t("expired") if game.status=="won" else _j(game.status),true)
		if game.kind == "jade": _line(_j("stone_id")%(game.genuine+1))
		if game.kind == "echo":
			_line(_j("errors") % game.s.faults)
			_line(I18n.t("ui.field.alternative"))
	var again := _button("Restart",I18n.t("challenge.ui.retry"),_job_begin.bind(game.level))
	if not actions.has_node("Next"): again.grab_focus()
	_button("Jobs",_j("jobs"),_job_menu)
