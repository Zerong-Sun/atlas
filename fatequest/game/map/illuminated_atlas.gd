extends RefCounted

## Fixed geography is shared by the map, city bookplates and itinerary insets.
## Camera zoom changes the size of the miniatures more slowly than the ground.
const RIDGES := preload("res://assets/atlas/ridges.webp")
const SHAPES := ["foothill","karst","rock","snow","dune","palm"]
var skyline: Array[Rect2] = []
const SHEET := preload("res://assets/atlas/towns.webp")
const CHART := [
	preload("res://assets/atlas/chart-0-0.webp"), preload("res://assets/atlas/chart-1-0.webp"),
	preload("res://assets/atlas/chart-0-1.webp"), preload("res://assets/atlas/chart-1-1.webp")]
const BEASTS := [
	[126.1, 22.5, "serpent"], [64, -7, "whale"], [87, 57, "griffin"], [-15, 28, "whale"],
	[113, -15, "roc"], [26, 21, "griffin"], [54, 2, "roc"], [9, 61, "serpent"]]
# Longitude, latitude, minimum scale, water, Chinese and English marginalia.
const NAMES := [
	[81,40,1,false,"塔里木盆地","Tarim Basin"], [88,32,1,false,"青藏高原","Tibetan Plateau"],
	[84,28,1.7,false,"喜马拉雅山脉","Himalaya"], [75,38,2,false,"帕米尔高原","Pamir"],
	[103,44,1,false,"戈壁","Gobi"], [18,24,1,false,"撒哈拉","Sahara"],
	[68,-2,1,true,"印度洋","Indian Ocean"], [126,27,1,true,"东海","East China Sea"],
	[114,16,1,true,"南海","South China Sea"], [64,15,1,true,"阿拉伯海","Arabian Sea"],
	[87,13,1,true,"孟加拉湾","Bay of Bengal"], [35,44,1,true,"黑海","Black Sea"],
	[51,42,1,true,"里海","Caspian Sea"], [16,35,1,true,"地中海","Mediterranean Sea"],
	[44,23,1,false,"阿拉伯高原","Arabian Plateau"], [28,1,1,false,"刚果盆地","Congo Basin"],
	[-14,42,1,true,"大西洋","Atlantic Ocean"], [118,53,1,false,"西伯利亚","Siberia"],
	[10,46.6,2,false,"阿尔卑斯山脉","Alps"], [44,43,2,false,"高加索山脉","Caucasus"],
	[53,31,2,false,"伊朗高原","Iranian Plateau"], [78,16,2,false,"德干高原","Deccan Plateau"],
	[32.9,-1,2,true,"维多利亚湖","Lake Victoria"], [60,45,2,true,"咸海","Aral Sea"],
	[76,46,2,true,"巴尔喀什湖","Lake Balkhash"], [108,53,2,true,"贝加尔湖","Lake Baikal"],
	[80,43,2,false,"天山","Tian Shan"], [100,37,3,true,"青海湖","Qinghai Lake"],
	[105,30.4,2.8,false,"四川盆地","Sichuan Basin"], [117.4,27.8,3,false,"武夷山","Wuyi Mountains"],
	[110.6,25.2,3,false,"南岭","Nanling"], [108,33.8,3,false,"秦岭","Qin Mountains"],
	[115,31,3,true,"长江","Yangtze"], [115,36.3,3,true,"黄河","Yellow River"],
	[120.2,23.5,3,true,"澎湖水道","Penghu Channel"], [109,19.2,3,false,"琼州","Hainan"],
	[123.7,18.4,3,true,"吕宋海峡","Luzon Strait"], [114,22,4,true,"珠江口","Pearl River Estuary"],
	[116.3,29.2,6,true,"鄱阳湖","Lake Poyang"], [112.7,29.1,6,true,"洞庭湖","Lake Dongting"],
	[120,31.2,6,true,"太湖","Lake Tai"], [104.3,13,4,true,"洞里萨湖","Tonle Sap"],
	[101,3.6,3,true,"马六甲海峡","Strait of Malacca"], [109,-5,3,true,"爪哇海","Java Sea"],
	[77,9.8,4,false,"西高止山","Western Ghats"], [82,25.5,3,true,"恒河","Ganges"],
	[101,20,3,false,"掸邦高原","Shan Plateau"], [97,28,3,false,"横断山脉","Hengduan Mountains"],
	[47,33,3,false,"扎格罗斯山","Zagros"], [52,27,2,true,"波斯湾","Persian Gulf"],
	[38.5,20,2,true,"红海","Red Sea"], [31,25,3,true,"尼罗河","Nile"],
	[0,33.5,2,false,"阿特拉斯山脉","Atlas Mountains"], [38,10,2,false,"阿比西尼亚高原","Abyssinian Highlands"],
	[39.3,-6,3,true,"桑给巴尔海峡","Zanzibar Channel"], [16,42,3,true,"亚得里亚海","Adriatic Sea"],
	[11,40,3,true,"第勒尼安海","Tyrrhenian Sea"], [25,38,3,true,"爱琴海","Aegean Sea"],
	[2,42.7,3,false,"比利牛斯山","Pyrenees"], [22,47.5,3,false,"喀尔巴阡山","Carpathians"],
	[4,56,2,true,"北海","North Sea"], [20,57,2,true,"波罗的海","Baltic Sea"],
	[0,50.4,4,true,"英吉利海峡","English Channel"], [7,50.5,4,true,"莱茵河","Rhine"],
	[32,61,3,true,"拉多加湖","Lake Ladoga"], [60,58,2,false,"乌拉尔山脉","Urals"],
	[35,39,2,false,"安纳托利亚高原","Anatolian Plateau"], [31,37,4,false,"托罗斯山脉","Taurus Mountains"],
	[65,40,3,false,"红沙沙漠","Kyzylkum"], [71,35,3,false,"兴都库什山","Hindu Kush"],
	[90,40.2,3,true,"罗布泊","Lop Nur"], [97,47,3,false,"阿尔泰山","Altai"]]

static var towns: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas/towns.json"))
static var paths: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas/paths.json"))
static var scenery: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/atlas/scenery.json"))
var stamps: Array = []
var sheets: Array[Rect2] = []
var creatures: Array = []
var beasts: Array[Sprite2D] = []
var features: Array = []


static func town(id: String) -> Texture2D:
	if not towns.has(id):
		return null
	var xy: Array = towns[id]
	var stamp := AtlasTexture.new()
	stamp.atlas = SHEET
	stamp.region = Rect2(xy[0], xy[1], 256, 224)
	stamp.filter_clip = true
	return stamp


static func vehicle(mode: String, lon: float) -> Texture2D:
	match mode:
		"ship": return MapArt.tex("marker-ship" if lon>98 else ("ic-travel-sail" if lon>40 else "ic-travel-ship"))
		"horse", "post": return MapArt.tex("ic-travel-horse")
		"camel": return MapArt.tex("marker-camel")
		"riverboat": return MapArt.tex("ic-travel-row")
		"foot", "pilgrim": return MapArt.tex("ic-travel-boot")
	return MapArt.tex("ic-travel-bactrian")


func bind(canvas: Node2D) -> void:
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://game/shaders/atlas_ink.gdshader")
	for point in BEASTS:
		var beast := Sprite2D.new()
		beast.material = ink
		beast.texture = MapArt.map_ornament("beast-" + point[2])
		beast.hide()
		canvas.add_child(beast)
		beasts.append(beast)


func project(p: MapProjection) -> void:
	sheets.clear()
	stamps.clear()
	features.clear()
	creatures.clear()
	for y in 2:
		for x in 2:
			var start := p.to_view(-46 + 96*x, rad_to_deg(atan(sinh(deg_to_rad(104.0 - 72*y)))))
			var end := p.to_view(50 + 96*x, rad_to_deg(atan(sinh(deg_to_rad(32.0 - 72*y)))))
			sheets.append(Rect2(start, end-start))
	var textures := {}
	for point in scenery:
		var kind: String = point[2]
		var grove := kind in ["forest","dune"]
		if kind == "forest" and point[1] < 24 and point[0] > 25:
			kind = "palm"
		var variant := absi(roundi(float(point[0])*181 + float(point[1])*317)) % 12
		var row := SHAPES.find(kind)
		var key := row*12+variant
		if not textures.has(key):
			if row < 0:
				textures[key] = MapArt.map_ornament(kind)
			else:
				var stamp := AtlasTexture.new()
				stamp.atlas = RIDGES
				stamp.region = Rect2(256*variant,144*row,256,144)
				stamp.filter_clip = true
				textures[key] = stamp
		var width: float = (34.0 + 25.0*point[3]) if grove else (48.0 + 63.0*point[3])
		width *= .78 + variant * .031
		stamps.append([p.to_view(point[0],point[1]),textures[key],width,grove,point[3]])
	for feature in NAMES:
		features.append([p.to_view(feature[0],feature[1]),feature])
	for point in BEASTS:
		creatures.append(p.to_view(point[0],point[1]))


func ground(canvas: CanvasItem, visible: Rect2) -> void:
	for i in sheets.size():
		if visible.intersects(sheets[i]):
			canvas.draw_texture_rect(CHART[i],sheets[i],false)


func relief(canvas: Node2D, visible: Rect2, zoom: float) -> void:
	skyline.clear()
	var scale := pow(zoom/6.0, 0.63)
	for mark in stamps:
		if not visible.has_point(mark[0]):
			continue
		var small: bool = mark[3]
		if (small and zoom < 2.4) or (zoom < 1.7 and mark[4] < 0.88):
			continue
		var tex: Texture2D = mark[1]
		var sz := tex.get_size() * (float(mark[2])*scale / tex.get_width())
		var box := Rect2(canvas.to_screen(mark[0]) - sz * Vector2(.5,.81),sz)
		if not small:
			skyline.append(box.grow(-box.size.y*.24))
		canvas.draw_texture_rect(tex,box,false,Color(1,1,1,.79 if small else .83))
	for i in beasts.size():
		var sprite := beasts[i]
		sprite.visible = sprite.texture != null and visible.has_point(creatures[i])
		if sprite.visible:
			sprite.position = canvas.to_screen(creatures[i])
			sprite.scale = Vector2.ONE * clampf(66.0*sqrt(zoom),68,200) / sprite.texture.get_width()
			sprite.modulate.a = .85


func names(canvas: Node2D, bounds: Rect2, used: Array[Rect2]) -> void:
	var font := Panels.title_font()
	var zoom: float = canvas.zoom
	var pts := maxi(14,UiScale.map_label()+3)
	used.append_array(skyline)
	for beast in creatures:
		var w := clampf(66.0*sqrt(zoom),68,200)
		used.append(Rect2(canvas.to_screen(beast)-Vector2(.5,.3)*w,Vector2(1,.6)*w))
	for row in features:
		var f: Array = row[1]
		if zoom < f[2]:
			continue
		var center: Vector2 = canvas.to_screen(row[0])
		if not bounds.has_point(center):
			continue
		var label: String = f[4] if I18n.lang()=="zh" else f[5]
		var fs := pts+3 if f[2] <= 1 and zoom > 2 else pts
		var size := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var area := Rect2(center-size*.5,size).grow(4)
		var free := false
		for gap in [0,24,-24,42,-42]:
			var box := Rect2(area.position+Vector2(0,gap),area.size)
			if bounds.encloses(box) and not used.any(func(r): return r.intersects(box)):
				center.y += gap
				used.append(box.grow(9))
				free = true
				break
		if not free:
			continue
		var pos := (center-size*.5+Vector2(0,font.get_ascent(fs))).round()
		var color := Color("234855") if f[3] else Color("624026")
		canvas.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,4,Color("f7ebcd",.77))
		canvas.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)
