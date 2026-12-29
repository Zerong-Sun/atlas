extends SubViewportContainer
## The existing city cards own eligibility. Walking only changes the approach.
signal leave(action: String)
const PORT = preload("res://game/melibar/port.tscn")
const LOCATIONS = {
	"ev-melibar-a":1, "ev-melibar-b":8, "ev-melibar-battuta-a":0,
	"ev-melibar-seedlings":9, "ev-thread-p1-011":1,
	"ev-thread-melibar":2, "ev-thread-melibar-return":2, "ev-thread-melibar-view":2,
	"ev-voyage-south2-4a":1, "ev-voyage-south2-4b":0,
	"ev-voyage-south3-2a":0, "ev-voyage-south3-2b":0,
	"ev-leaf-03-1928":7, "ev-leaf-03-1934":0,
}
var port
var tasks := {}
var target := ""
var prompt := Button.new()
var list := PanelContainer.new()
var page := SubViewport.new()
var zh := I18n.lang() == "zh"

func setup(figures: Control, preferred: String) -> void:
	for card in figures.get_children():
		if card is Button and not card.disabled and not card.get_meta("done",false):
			var id := str(card.get_meta("event_id",""))
			if LOCATIONS.has(id):
				tasks[id] = str(card.get_meta("street_title",id))
	tasks["market"] = "买卖货物" if zh else "Trade goods"
	target = preferred if tasks.has(preferred) else tasks.keys()[0]

func _ready() -> void:
	name = "MelibarWalk"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	page.own_world_3d = true
	page.size_2d_override = Vector2i(1280,800)
	page.size_2d_override_stretch = true
	add_child(page)
	port = PORT.instantiate()
	page.add_child(port)
	var back := Button.new()
	back.text = "返回城内  Esc" if zh else "Back  Esc"
	back.position = Vector2(927,23)
	back.custom_minimum_size = Vector2(166,44)
	back.pressed.connect(func(): leave.emit(""))
	page.add_child(back)
	var book := Button.new()
	book.text = "城中故事  J" if zh else "Stories  J"
	book.position = Vector2(745,23)
	book.custom_minimum_size = Vector2(168,44)
	book.pressed.connect(toggle_list)
	page.add_child(book)
	prompt.position = Vector2(30,673)
	prompt.custom_minimum_size = Vector2(420,52)
	prompt.pressed.connect(activate)
	page.add_child(prompt)
	list.position = Vector2(306,76)
	var paper := StyleBoxFlat.new()
	paper.bg_color=Color("132626f5")
	paper.set_corner_radius_all(12)
	paper.set_content_margin_all(12)
	list.add_theme_stylebox_override("panel",paper)
	var box := VBoxContainer.new()
	var head := Label.new()
	head.text = "  选择故事，前往现场后按空格互动   ·   古里港推想复原" if zh else "  Choose a scene, then use Space on arrival"
	box.add_child(head)
	for id in tasks:
		var b := Button.new()
		b.text = str(port.place_name(LOCATIONS.get(id,0)))+"   /   "+tasks[id]
		b.custom_minimum_size = Vector2(650,38)
		b.pressed.connect(track.bind(id))
		box.add_child(b)
	list.add_child(box)
	page.add_child(list)
	list.hide()
	port.menu.visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	port.set_process(not list.visible)
	prompt.visible = not list.visible and not port.menu.visible and port.hint.visible

func toggle_list() -> void:
	port.menu.hide()
	list.visible = not list.visible
	_sync()

func track(id: String) -> void:
	if not tasks.has(id): return
	target = id
	list.hide()
	port.jump(LOCATIONS.get(id,0))
	_sync()

func distance(id: String) -> float:
	var p = port.places[LOCATIONS.get(id,0)]
	return port.pos.distance_to(Vector2(p[1],p[2]))

func activate() -> void:
	if not prompt.visible: return
	if distance(target) > 10.0 or port.mode == 2:
		track(target)
	else:
		leave.emit(target)

func key(event: InputEventKey) -> void:
	if not event.pressed or event.echo: return
	match event.keycode:
		KEY_ESCAPE:
			if list.visible: toggle_list()
			elif port.menu.visible: port.toggle()
			else: leave.emit("")
		KEY_J: toggle_list()
		KEY_SPACE: activate()
		_:
			if not list.visible:
				port._unhandled_input(event)
				_sync()

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(port): return
	if not list.visible and not port.menu.visible and port.mode != 2 and distance(target)>10.0 and port.pos.distance_to(Vector2(-58,163.62))>10.0:
		for id in tasks:
			if distance(id)<=10.0:
				target=id
				break
	var near: bool = distance(target)<=10.0 and port.mode!=2
	var verb := ("互动" if zh else "Interact") if near else ("前往" if zh else "Go")
	var place = port.place_name(LOCATIONS.get(target,0))
	var pin = port.places[LOCATIONS.get(target,0)]
	port.destination = Vector2(pin[1],pin[2])
	prompt.text = "  %s · %s  /  %s    %d m    %s  " % [verb,place,tasks[target],roundi(distance(target)),"空格" if zh else "Space"]
