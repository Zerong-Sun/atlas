extends Node3D
## A walkable, fictional quarter of Kinsay. Y = 0 is the quay, north is -Z.
const Figure = preload("res://game/kinsay/traveller.gd")
const Model = preload("res://game/kinsay/model.gd")
const WATER := -0.82
const BEAM := Color("50372b")
const DARK := Color("2b2420")
const OAK := Color("795036")
const GOLD := Color("a17b4f")
const RED := Color("773427")
const ROOF := Color("373d40")
const JADE := Color("405852")
const STONE := Color("aca492")
const PAPER := Color("f4ebdb")
const BRIDGES := [1.0,-17.0,20.0]
const UP := Vector3.UP
var m: Model
var dice := RandomNumberGenerator.new()
var boats: Array[Node3D] = []
var lamps: Array[Node3D] = []
var drying: Node3D
var rail_marker: Node3D
var sun: DirectionalLight3D
var env: Environment
var reflected: Camera3D
var water := ShaderMaterial.new()
var sky_paint := ShaderMaterial.new()
var time := 0.0
var dusk := 0.0
var evening := false
var petals: MultiMesh
var lantern_glows: Array[OmniLight3D] = []

func _batch(title: String) -> void:
	if m:
		m.finish()
	var group := Node3D.new()
	group.name = title
	add_child(group)
	m = Model.new(group)

func _ready() -> void:
	dice.seed = 12920411
	_weather()
	_batch("Quays")
	_quays()
	_batch("Crossings")
	for x: float in BRIDGES:
		_bridge(x, x == 1.0)
	_batch("NorthBank")
	for spec: Array in [[-20,-18,6,5,1],[-4.8,-17,5,6,2],[6.7,-16,7,5,2],
			[14,-15,6,6,1],[22,-18,8,6,2],[-13,-26,8,5,2],[0,-26,8,5,1],
			[10,-26,7,5,2],[21,-27,9,6,2],[-23,-26,7,5,1]]:
		_house(spec[0],spec[1],spec[2],spec[3],spec[4],0)
	_pagoda(-11.5,-18.5,5)
	_gate(Vector3(1,0,-12))
	_batch("SouthBank")
	for spec: Array in [[-20,19,7,6,1],[-11,17,8,6,2],[-3,19,6,6,1],
			[6,20,8,6,2],[15,16,6,5,2],[23,16,7,6,1],[15,26,9,5,2],
			[-10,26,8,6,2],[3,27,9,6,1],[-22,27,8,6,2],[24,26,7,6,1]]:
		_house(spec[0],spec[1],spec[2],spec[3],spec[4],PI)
	_batch("LakePavilion")
	_pavilion(-23,11)
	_batch("Shops")
	_market()
	_batch("Orchards")
	for loc: Vector2 in [Vector2(-6,7),Vector2(-20,-6),Vector2(12,7),Vector2(26,-7),
			Vector2(-24,-20),Vector2(10,-20),Vector2(-8,-10),Vector2(-24,19),
			Vector2(24,10),Vector2(3,16),Vector2(-2,-21),Vector2(17,-21)]:
		_tree(loc.x,loc.y,true)
	for loc: Vector2 in [Vector2(-24,5.7),Vector2(-15,9),Vector2(-4,-6.5),
			Vector2(15,-6.1),Vector2(25,5.8),Vector2(-24,-13),Vector2(-15,-12)]:
		_tree(loc.x,loc.y,false)
	_batch("BeyondTheWalls")
	_horizon()
	m.finish()
	m = null
	_boats_and_lights()
	_petal_shower()
	_set_light()

func _weather() -> void:
	var world := WorldEnvironment.new()
	env = Environment.new()
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_paint.shader = preload("res://game/kinsay/sky.gdshader")
	sky_paint.set_shader_parameter("spring",preload("res://assets/kinsay/scans/kloofendal_48d_partly_cloudy_puresky_2k.hdr"))
	sky_paint.set_shader_parameter("evening",preload("res://assets/kinsay/scans/qwantani_sunset_puresky_2k.hdr"))
	env.sky.sky_material = sky_paint
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_sky_affect = 0.06
	env.fog_density = 0.0065
	env.fog_light_energy = .91
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32
	sun.shadow_bias = 0.095
	sun.shadow_normal_bias = 2.0
	add_child(sun)
	for loc: Vector3 in [Vector3(-23.3,2.5,-7.6),Vector3(-23,2.6,11),Vector3(1,2.68,6.1),
			Vector3(1,2.68,-6.1),Vector3(7,2.3,-9.7),Vector3(-11,2.3,10.4)]:
		var glow := OmniLight3D.new()
		glow.position = loc
		glow.light_color = Color("ffd290")
		glow.omni_range = 5.2
		add_child(glow)
		lantern_glows.append(glow)
	_set_light()
	# Render the skyline from below the water plane. Layer 2 is the water
	# itself and the paving, which must never occlude or feed back into it.
	var mirror := SubViewport.new()
	mirror.name = "WaterReflection"
	mirror.size = Vector2i(512,288)
	mirror.world_3d = get_world_3d()
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror.positional_shadow_atlas_size = 0
	add_child(mirror)
	reflected = Camera3D.new()
	reflected.cull_mask = 1
	mirror.add_child(reflected)
	var lake := MeshInstance3D.new()
	lake.mesh = PlaneMesh.new()
	lake.scale = Vector3(120,1,120)
	lake.position.y = WATER
	lake.layers = 2
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.shader = preload("res://game/kinsay/water.gdshader")
	water.set_shader_parameter("reflection",mirror.get_texture())
	lake.material_override = water
	add_child(lake)

func reflect_view(cam: Camera3D) -> void:
	var view := cam.global_transform
	view.origin.y = 2*WATER - view.origin.y
	view.basis.x.y *= -1
	view.basis.z.y *= -1
	view.basis.y = view.basis.z.cross(view.basis.x)
	reflected.global_transform = view
	reflected.fov = cam.fov
	var ratio := get_viewport().get_visible_rect().size.aspect()
	var viewport := reflected.get_viewport() as SubViewport
	if viewport.size.x != roundi(288 * ratio):
		viewport.size = Vector2i(roundi(288 * ratio),288)

func _set_light() -> void:
	for lamp in lantern_glows:
		lamp.visible = dusk > .05
		lamp.light_energy = dusk*1.55
	var light_dir := Vector3(lerpf(-.54,-.88,dusk),lerpf(.71,.238,dusk),lerpf(.62,.345,dusk)).normalized()
	if Model.halo.shader:
		Model.halo.set_shader_parameter("dusk",dusk)
		Model.ridges.set_shader_parameter("dusk",dusk)
		Model._mat.set_shader_parameter("dusk",dusk)
	sun.look_at_from_position(light_dir*30, Vector3.ZERO)
	sun.light_color = Color("ffebcf").lerp(Color("ff9257"),dusk)
	sun.light_energy = lerpf(.601,.46,dusk)
	env.ambient_light_color = Color("becfec").lerp(Color("abb0e0"),dusk)
	env.ambient_light_energy = lerpf(.60,.62,dusk)
	env.fog_light_color = Color("c2c9c9").lerp(Color("b68c94"),dusk)
	sky_paint.set_shader_parameter("dusk",dusk)
	sky_paint.set_shader_parameter("sun_dir",light_dir)
	water.set_shader_parameter("dusk",dusk)
	water.set_shader_parameter("sun_dir",light_dir)

func _quays() -> void:
	for side: int in [-1,1]:
		var center := Vector3(1,-1,side*14.25)
		m.part("masonry",center,Vector3(54,1.89,19.5),Color.WHITE)
		m.solid(center,Vector3(54,2,19.5),0,false)
		m.part("paving",Vector3(1,-.045,side*14.25),Vector3(54,.09,19.5),Color.WHITE)
		for i in 54:
			var edge := Vector3(-25.5+i,0,side*4.54)
			m.box(edge-UP*.39,Vector3(.986,.86,.31),STONE.darkened(dice.randf_range(.04,.23)))
			m.box(edge,Vector3(.99,.08,.42),STONE)
		# Openings line up exactly with each bridge deck.
		var last := -26.0
		for x: float in [-17,1,20,30]:
			var half := 1.9 if x == 1 else 1.55
			var end := minf(x-half,28)
			m.solid(Vector3((last+end)*.5,1,4.46*side),Vector3(end-last,3,.16),0,false)
			for i in range(ceili(last+.35),floori(end-.25),3):
				var p := Vector3(i,.29,4.6*side)
				m.post(p,.105,.66,DARK)
				m.post(p+UP*.22,.12,.12,OAK)
			last = x+half
		m.solid(Vector3(1,2,24*side),Vector3(56,5,.28))
		m.solid(Vector3(-26,1.6,14*side),Vector3(.18,4,20),0,false)
		m.solid(Vector3(28,2,14*side),Vector3(.18,5,20))
		for i in 6:
			m.box(Vector3(28.3,1.05,side*(6+i*3.5)),Vector3(.6,2.4,3.5),PAPER)
			m.box(Vector3(28.3,2.28,side*(6+i*3.5)),Vector3(.9,.2,3.5),ROOF)
			m.box(Vector3(28.22,1.2,side*(4.25+i*3.5)),Vector3(.75,2.45,.22),STONE)
	# Keep the sub-water mirror clear of the underside of the street.
	m.finish()
	for item in m.root.get_children():
		if item is GeometryInstance3D:
			item.layers = 2
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m = null

func _bridge(x: float, stone: bool) -> void:
	m.place(Vector3(x,0,0))
	var w := 3.8 if stone else 3.1
	var rise := 1.5 if stone else .64
	var count := 24
	var length := 11.6
	var trim := STONE if stone else OAK
	for i in count:
		var u := float(i)/count*2-1
		var v := float(i+1)/count*2-1
		var a := Vector3(0,rise*(1-u*u),u*length*.5)
		var b := Vector3(0,rise*(1-v*v),v*length*.5)
		var tilt := -atan2(b.y-a.y,b.z-a.z)
		var span := a.distance_to(b)
		var mid := (a+b)*.5 - Basis(Vector3.RIGHT,tilt).y*.105
		m.part("paving" if stone else "block",mid,Vector3(w,.21,span-.008),Color("e4e1d9") if stone else trim,Basis(Vector3.RIGHT,tilt))
		m.solid(mid,Vector3(w,.21,span+.01),tilt,false)
		for side: int in [-1,1]:
			var edge := Vector3(side*(w*.5-.085),0,0)
			var lo := a+edge
			var hi := b+edge
			if stone:
				var bottom_a := Vector3(lo.x, .93-3.7*u*u,lo.z)
				var bottom_b := Vector3(hi.x, .93-3.7*v*v,hi.z)
				m.quad(lo,hi,bottom_b,bottom_a,STONE.darkened(.18+float(i%2)*.05))
				m.beam(bottom_a,bottom_b,.21,STONE)
			m.beam(lo-UP*.19,hi-UP*.19,.22,trim.darkened(.27))
			for y: float in [.34,.76]:
				m.beam(lo+UP*y,hi+UP*y,.095,RED if stone else BEAM)
			if i%2 == 0 or i == count-1:
				m.post(lo+UP*.39,.095,.95,BEAM)
				m.post(lo+UP*.84,.11,.105,BEAM)
				m.oval(lo+UP*.97,Vector3(.17,.19,.17),OAK)
	for side: int in [-1,1]:
		m.solid(Vector3(side*(w*.5-.085),1.2,0),Vector3(.18,4,11.7),0,false)
		if not stone:
			for z: int in [-3,3]:
				m.post(Vector3(side*1.26,-.42,z),.15,1.97,BEAM)
	m.place(Vector3.ZERO)

# Sweep a curved hipped roof from a short ridge to flared corners. The tile
# ribs follow the same profile so they meet the ridge and turn with the eaves.
func _roof(y: float, width: float, depth: float, h: float, tiled := true) -> void:
	var rx := width*.5
	var rz := depth*.5
	var ridge := maxf(.05,rx-rz*.74)
	var corners := [Vector3(-rx,0,-rz),Vector3(rx,0,-rz),Vector3(rx,0,rz),Vector3(-rx,0,rz)]
	for face in 4:
		var a: Vector3 = corners[face]
		var b: Vector3 = corners[(face+1)%4]
		var count := ceili(a.distance_to(b)/(.27 if tiled else .8))
		var prior: Array[Vector3] = []
		for i in count+1:
			var f := float(i)/count
			var base := a.lerp(b,f)
			var tip := Vector3(lerpf(signf(a.x),signf(b.x),f)*ridge,y+h,0)
			var points: Array[Vector3] = []
			for k in 5:
				var u := k*.25
				var p := tip.lerp(base,u)
				p.y = y+h*(pow(1-u,1.7)+.215*pow(absf(f*2-1),4)*u*u)
				points.append(p)
				if k == 0:
					continue
				if i > 0:
					m.quad(prior[k-1],prior[k],p,points[k-1],ROOF.lightened((i%3)*.017))
				if tiled or i == count:
					m.beam(points[k-1],p,.058 if i != count else .145,
						Color("444645") if i != count else Color("5b5b52"))
			if i > 0:
				m.beam(prior[-1],points[-1],.145,ROOF)
				m.beam(prior[-1]-UP*.104,points[-1]-UP*.104,.09,OAK)
			prior = points
	m.box(Vector3(0,y+h+.025,0),Vector3(ridge*2+.18,.21,.21),ROOF)
	for s: int in [-1,1]:
		m.beam(Vector3(s*ridge,y+h,0),Vector3(s*(ridge+.33),y+h+.27,0),.16,ROOF)

func _house(x: float,z: float,w: float,d: float,levels: int,angle: float) -> void:
	m.place(Vector3(x,0,z),angle)
	var wall := PAPER.lerp(Color("d5c8ac"),dice.randf()*.45)
	var trim := [BEAM,Color("604035"),Color("523828")][dice.randi_range(0,2)] as Color
	var step := 3.1
	var h := step*levels
	m.part("plaster",UP*(h*.5),Vector3(w,h,d),wall)
	m.solid(UP*(h*.5),Vector3(w,h,d))
	m.solid(UP*(h+.65),Vector3(w+1.24,1.66,d+1.24),0,true,true)
	m.part("masonry",UP*.21,Vector3(w+.17,.42,d+.15),Color("aaa59c"))
	for floor_id in levels:
		var y := floor_id*step
		for height: float in [.42,2.55,2.87]:
			m.box(UP*(y+height),Vector3(w+.12,.15,d+.15),trim)
		for side: int in [-1,1]:
			for k in 4:
				m.box(Vector3(side*w*.5,y+1.55,d*(k/3.0-.5)),Vector3(.17,3.1,.17),trim)
		var bays := roundi(w/1.65)
		var pitch := w/bays
		for i in bays+1:
			var p := Vector3(pitch*i-w*.5,y,d*.5+.06)
			m.box(p+UP*1.55,Vector3(.17,3.1,.18),trim)
			# Bracket arms carry the purlin above each bay. Stone shoes keep
			# exposed post ends clear of the rising damp at street level.
			m.box(p+Vector3(0,2.72,.14),Vector3(.26,.19,.48),trim)
			m.box(p+Vector3(0,2.91,.29),Vector3(.44,.155,.57),trim)
			m.beam(p+Vector3(0,2.285,.04),p+Vector3(0,2.85,.52),.116,OAK)
			if floor_id==0:
				m.post(p+UP*.185,.162,.37,STONE)
				m.post(p+UP*.335,.18,.085,STONE)
			if i == bays:
				continue
			p.x += pitch*.5
			var door := i == floori(bays*.5) and floor_id == 0
			var sill := .06 if door else 1.0
			m.box(p+UP*(sill+2.47)*.5,Vector3(pitch-.18,2.47-sill,.09),DARK)
			m.box(p+UP*1.81,Vector3(pitch-.35,1.1,.115),Color("eab06c") if i%3 else Color("8f6960"))
			for j in 5:
				m.box(p+Vector3((j-2)*(pitch-.32)*.21,1.81,.08),Vector3(.04,1.18,.05),trim)
			for j in 3:
				m.box(p+Vector3(0,1.4+j*.41,.08),Vector3(pitch-.34,.045,.05),trim)
			if door:
				m.box(p+Vector3(0,1.25,.1),Vector3(.09,2.44,.04),OAK)
				for k in 8:
					m.box(p+Vector3((k-3.5)*(pitch-.26)/8.,.646,.073),
						Vector3((pitch-.31)/8.,1.153,.054),trim.lightened(.024*(k%3)))
				m.part("paving",p+Vector3(0,.061,.227),Vector3(pitch+.2,.122,.49),Color("bcb4a4"))
				for sign_x: int in [-1,1]:
					m.post(p+Vector3(.13*sign_x,1.08,.13),.043,.09,GOLD)
			# Woven reed blinds tied at different heights on the upper gallery.
			if floor_id == 1 and (i+int(absf(x)))%3 == 1:
				var drop := .38+.17*((i+int(absf(z)))%4)
				var centre := p+Vector3(0,2.5-drop*.5,.174)
				m.box(centre,Vector3(pitch-.29,drop,.032),Color("9c8156"))
				for lath in ceili(drop/.045):
					m.box(centre+Vector3(0,drop*.5-.045*lath,.022),Vector3(pitch-.27,.014,.023),Color("735d3b"))
				for edge: float in [-.28,.28]:
					m.box(centre+Vector3(edge*pitch,0,.044),Vector3(.019,drop,.012),DARK)
				m.beam(centre+Vector3(-pitch*.43,-drop*.5,.042),centre+Vector3(pitch*.43,-drop*.5,.042),.073,OAK,.073,"post")
		if floor_id > 0:
			m.box(UP*y,Vector3(w+.96,.16,d+1.13),ROOF)
			for i in range(0,ceili(w*3)):
				m.post(Vector3(i*.33-w*.5,y+.44,d*.5+.53),.036,.8,RED)
			m.box(Vector3(0,y+.83,d*.5+.53),Vector3(w+.33,.11,.12),BEAM)
	# Recessed timber rafters and two horizontal fascia boards.
	for k in ceili(w/.274):
		m.beam(Vector3(-w*.5+k*.274,h-.16,d*.5),Vector3(-w*.5+k*.274,h-.024,d*.5+.67),.078,BEAM)
	m.box(UP*(h-.144)+Vector3(0,0,d*.5+.48),Vector3(w+.32,.131,.13),BEAM)
	if levels==2:
		_lantern(Vector3(w*.5-.38,2.21,d*.5+.56))
	_roof(h,w+1.44,d+1.44,1.58)
	m.place(Vector3.ZERO)

func _pagoda(x: float,z: float,levels: int) -> void:
	m.place(Vector3(x,0,z))
	m.solid(UP*5,Vector3(6.4,10,6.4))
	for i in levels:
		var y := i*3.48
		var w := 6.3-i*.66
		m.part("plaster",UP*(y+1.57),Vector3(w,3.15,w),Color("ddc5ab"))
		m.box(UP*(y+.16),Vector3(w+.42,.32,w+.42),STONE)
		for side: int in [-1,1]:
			for j in 5:
				var f := (j-2)*w*.215
				m.box(Vector3(f,y+1.55,side*w*.5),Vector3(.17,3.05,.2),RED)
				m.box(Vector3(side*w*.5,y+1.55,f),Vector3(.2,3.05,.17),RED)
				if j == 4:
					continue
				m.box(Vector3(f+w*.1075,y+1.62,side*w*.5),Vector3(w*.159,1.49,.12),DARK)
				m.box(Vector3(side*w*.5,y+1.62,f+w*.1075),Vector3(.12,1.49,w*.159),DARK)
			for s: int in [-1,1]:
				_lantern(Vector3(side*w*.5,y+2.23,s*(w*.5+.21)))
		m.box(UP*(y+2.78),Vector3(w+.73,.19,w+.73),JADE)
		_roof(y+2.98,w+2.76,w+2.76,1.9)
	m.post(UP*(levels*3.48+2),.1,3,GOLD)
	for i in 6:
		m.post(UP*(levels*3.48+1.35+i*.35),.49-i*.064,.23,GOLD,"cone")
	m.place(Vector3.ZERO)

func _gate(p: Vector3) -> void:
	m.place(p)
	for side: int in [-1,1]:
		m.post(Vector3(2.32*side,2.08,0),.238,4.16,RED)
		m.post(Vector3(2.32*side,.28,0),.34,.56,STONE)
		m.solid(Vector3(2.32*side,2,0),Vector3(.52,4,.52))
		_lantern(Vector3(1.76*side,2.95,0))
		m.beam(Vector3(2.32*side,2.8,0),Vector3(1.31*side,3.7,0),.15,OAK)
	for y: float in [3.6,4.12]:
		m.box(UP*y,Vector3(6.25,.25,.34),RED)
	m.box(UP*3.86,Vector3(2.35,.83,.38),GOLD)
	m.box(UP*3.86,Vector3(2.24,.73,.43),JADE.darkened(.51))
	_sign("行 在",Vector3(0,3.85,.23),.009)
	_roof(4.32,7.28,2.41,1.04)
	m.place(Vector3.ZERO)

func _sign(words: String, p: Vector3, pixels: float) -> void:
	var signboard := Label3D.new()
	signboard.text = words
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Kaiti SC","STKaiti","Songti SC","SimSun","Noto Serif CJK SC"])
	signboard.font = font
	signboard.font_size = 64
	signboard.pixel_size = pixels
	signboard.outline_size = 0
	signboard.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	signboard.modulate = Color("ffe19a")
	signboard.transform = m.frame * Transform3D(Basis.IDENTITY,p)
	add_child(signboard)

func _lantern(p: Vector3) -> void:
	m.part("aura",p,Vector3.ONE*.8,Color.WHITE)
	m.part("Frame",p,Vector3.ONE,Color.WHITE)
	m.part("Silk",p,Vector3.ONE,Color.WHITE)

func _pavilion(x: float,z: float) -> void:
	m.place(Vector3(x,0,z))
	for s: int in [-1,1]:
		for t: int in [-1,1]:
			var base := Vector3(s*2.1,0,t*2.1)
			m.post(base+UP*1.6,.145,3.2,RED)
			m.post(base+UP*.18,.23,.36,STONE)
			m.solid(base+UP*1.6,Vector3(.32,3.2,.32))
			_lantern(base+UP*2.26+Vector3(t*.41,0,0))
		m.box(Vector3(0,3,2.1*s),Vector3(4.92,.36,.29),JADE)
		m.box(Vector3(s*2.1,3,0),Vector3(.29,.36,4.92),OAK)
	m.solid(UP*3.86,Vector3(5.6,1.52,5.6),0,true,true)
	_roof(3.19,6.4,6.4,2.2)
	m.post(UP*5.66,.24,.64,GOLD,"cone")
	m.place(Vector3.ZERO)

func _market() -> void:
	_stall(Vector3(7,0,-11),Color("82503a"),"胡 椒",false)
	_stall(Vector3(14,0,-10),JADE,"茶",false)
	_stall(Vector3(-11,0,12),Color("795f4b"),"方 記",true)
	for j in 3:
		m.place(Vector3(-14+j*1.65,0,11.1),PI)
		var h := 1.56+(j%2)*.3
		m.post(UP*h*.5,.029,h,BEAM)
		m.post(UP*h,.85,.34,[RED,PAPER,JADE][j],"cone")
		for i in 12:
			var a := TAU*i/12
			m.beam(UP*(h+.18),Vector3(cos(a)*.85,h-.16,sin(a)*.85),.017,OAK)
	m.place(Vector3.ZERO)
	for p: Vector3 in [Vector3(5,0,5.48),Vector3(6,0,6.03),Vector3(18,0,6),
			Vector3(18.9,0,6.35),Vector3(-21,0,-7),Vector3(5,0,-9.4),Vector3(12.3,0,-8.9)]:
		_basket(p)
	for p: Vector3 in [Vector3(-10,0,-13),Vector3(16,0,7.4),Vector3(22,0,-11)]:
		m.box(p+UP*.78,Vector3(1.8,.09,.89),OAK)
		m.box(p+UP*.85,Vector3(.82,.04,.49),PAPER)
		for side: int in [-1,1]:
			m.box(p+Vector3(.75*side,.38,0),Vector3(.13,.76,.75),BEAM)
		m.solid(p+UP*.4,Vector3(1.8,.8,.89),0,false)
	# Bunting follows the arc of the supporting lines.
	for x: float in [1.0,20.0,-17.0]:
		for side: int in [-1,1]:
			var z := side*6.1
			for s: int in [-1,1]:
				m.post(Vector3(x+s*2.75,1.98,z),.08,3.96,BEAM)
				m.solid(Vector3(x+s*2.75,1.98,z),Vector3(.15,3.96,.15),0,false)
				m.post(Vector3(x+s*2.75,3.87,z),.125,.19,GOLD)
			var last := Vector3(x-2.75,3.83,z)
			for i in range(1,11):
				var t := i*.1
				var p := Vector3(x+5.5*(t-.5),3.28+2.2*(t-.5)*(t-.5),z)
				m.beam(last,p,.022,BEAM)
				if i in [1,9] or (x==1. and i==5):
					_lantern(p-UP*.34)
				last = p
	for i in 11:
		var p := Vector3(10.7+i%4*.59,.11,-19.2-floorf(i/4.)*.66)
		m.oval(p,Vector3(.57,.38,.66),Color("bd8543"))
	m.solid(Vector3(11.6,.22,-19.85),Vector3(2.3,.44,2),0,false)
	_batch("PepperMat")
	drying = m.root
	m.box(Vector3(11.59,.48,-19.8),Vector3(2.45,.07,1.95),GOLD)
	for i in 120:
		m.part("bud",Vector3(dice.randf_range(10.5,12.7),.548,dice.randf_range(-20.6,-19)),Vector3(.09,.08,.09),DARK)
	_batch("CarpentersChalk")
	rail_marker = m.root
	m.box(Vector3(1.27,.82,-6.6),Vector3(.86,.62,.08),OAK)
	m.post(Vector3(1.27,.43,-6.6),.048,.86,BEAM)
	for i in 4:
		m.box(Vector3(1.04+i*.135,.84,-6.55),Vector3(.05,.37,.02),PAPER)
	m.beam(Vector3(.91,.69,-6.55),Vector3(1.58,1,-6.55),.05,PAPER)

func _basket(p: Vector3) -> void:
	m.part("Woven",p,Vector3.ONE,Color.WHITE)
	m.solid(p+UP*.34,Vector3(.69,.68,.69),0,false)

func _stall(p: Vector3, cloth: Color, title: String, reverse: bool) -> void:
	m.place(p,PI if reverse else 0)
	m.solid(UP*.52,Vector3(3.95,1.04,1.48),0,false)
	m.solid(UP*2.84,Vector3(4.5,.59,2.76),0,true,true)
	m.box(UP*.45,Vector3(3.9,.91,1.39),BEAM)
	for i in 14:
		m.box(Vector3(i*.276-1.78,.48,.71),Vector3(.264,.84,.046),OAK.darkened(.04*(i%4)))
	m.box(UP*.94,Vector3(4.1,.12,1.62),OAK)
	for side: int in [-1,1]:
		m.post(Vector3(side*1.91,1.48,0),.075,2.96,DARK)
		m.solid(Vector3(side*1.91,1.49,0),Vector3(.15,3,.15))
		_lantern(Vector3(side*1.73,2.01,1.02))
	for j in 12:
		var x := (j-5.5)*.39
		var c := cloth if j%2 else cloth.lightened(.039)
		m.box(Vector3(x,2.78,0),Vector3(.397,.067,2.73),c,Basis(Vector3.RIGHT,.24))
		m.box(Vector3(x,2.35,1.32),Vector3(.396,.27,.07),c)
		m.box(Vector3(x,2.23,1.32),Vector3(.396,.039,.073),GOLD)
	for i in 5:
		var base := Vector3(i*.72-1.44,1.1,.16)
		m.post(base,.29,.23,Color("d49d55"),"pot")
		for j in 14:
			m.part("bud",base+Vector3(dice.randf_range(-.21,.21),.14+dice.randf()*.08,dice.randf_range(-.2,.2)),
				Vector3(.14,.15,.14),[Color("759042"),DARK,RED,GOLD,JADE][i])
	m.box(Vector3(0,2.41,1.39),Vector3(1.74,.58,.11),DARK)
	_sign(title,Vector3(0,2.41,1.46),.0067)
	m.place(Vector3.ZERO)

func _tree(x: float, z: float, pink: bool) -> void:
	var trunk := Vector3(x,0,z)
	m.solid(trunk+UP*1.6,Vector3(.53,3.2,.53))
	m.solid(trunk+UP*4.6,Vector3(4.8,3.35,4.8),0,true,true)
	var tree := Node3D.new()
	tree.position = trunk
	tree.rotation.y = dice.randf()*TAU
	tree.scale = Vector3.ONE*dice.randf_range(.85,1.06)
	add_child(tree)
	var prefix := "Peach" if pink else "Willow"
	for suffix: String in ["Wood","Leaf"]:
		var part := MeshInstance3D.new()
		part.mesh = Figure.kit(prefix+suffix).mesh
		part.lod_bias = .55
		part.material_override = Figure.paint
		if suffix == "Leaf":
			var leaves := ShaderMaterial.new()
			leaves.shader = preload("res://game/kinsay/leaves.gdshader")
			part.material_override = leaves
		tree.add_child(part)
	var tint := Color("d59786") if pink else Color("788060")
	for j in 38:
		var pos := trunk+Vector3(dice.randf_range(-2.6,2.6),.014,dice.randf_range(-2,2))
		m.part("bud",pos,Vector3(.048,.007,.034),tint.lightened(.26))
	for j in 10:
		var offset := Vector3(cos(j*2.4),0,sin(j*2.4))*dice.randf_range(.26,.59)
		for blade in 5:
			var ground := trunk+offset+Vector3(.11*sin(blade*4.),0,.11*cos(blade*4.))
			m.beam(ground,ground+Vector3(.115*sin(j+blade),dice.randf_range(.084,.267),.117*cos(j+blade)),.023,Color("67713e"),.014)

func _horizon() -> void:
	# Staggered ridgelines with a low near shore, high misty peaks beyond.
	for layer in 3:
		var last := Vector3.ZERO
		var col := [Color("455e62"),Color("668387"),Color("829497")][layer] as Color
		for i in 1081:
			var a := TAU*i/1080.
			var r := 52.+28.*layer
			var h := 3.+layer*6.1+(1.+sin(7*a+layer*2.3))*(1.12+layer)
			h += sin(a*16+layer*2.4)*1.35+sin(a*28)*.8+sin(a*57+layer)*.4
			h += sin(92*a+.35)*.155 + sin(133*a+2.4)*.068
			var p := Vector3(cos(a)*r,h,sin(a)*r)
			if i > 0:
				m.quad(last,p,Vector3(p.x,-2,p.z),Vector3(last.x,-2,last.z),col)
			last = p
			if layer == 0 and p.x < -22:
				# Uneven tree crowns break up the nearest shoreline.
				var tangent := Vector3(-sin(a),0,cos(a))
				var base := p-Vector3(cos(a),0,sin(a))*.27-UP*.48
				var peak := base+UP*(.54+.7*dice.randf()+.82*absf(sin(a*28)))
				var sprig := Color("41594d").lightened(dice.randf()*.065)
				m.quad(base-tangent*.59,base+tangent*.55,peak+tangent*.069,peak-tangent*.11,sprig)
	# Terraces connect the pagoda and its timber gallery to the waterline.
	m.place(Vector3(-48.3,0,-7))
	for j in 4:
		var w := 8.4-j*1.14
		m.box(UP*(-.46+j*.93),Vector3(w+.12,1.04,w),Color("536056"))
		m.box(UP*(.065+j*.93),Vector3(w+.41,.153,w+.41),Color("687066"))
	m.box(UP*3.13,Vector3(4.6,.55,4.6),DARK)
	for i in 4:
		m.box(UP*(4.5+i*1.85),Vector3(3.6-.39*i,2.55,3.6-.39*i),RED)
		for bay in 3:
			m.box(Vector3(1.807-.195*i,4.51+i*1.85,(bay-1)*(.94-.1*i)),Vector3(.045,1.025,.5),DARK)
		_roof(5.6+i*1.85,5.3-.46*i,5.3-.46*i,1.34,false)
	m.post(UP*13.13,.17,2.4,GOLD,"cone")
	for i in 48:
		var a := i*2.4
		var p := Vector3(cos(a),0,sin(a))*dice.randf_range(36,58)
		if p.x < -28:
			continue
		m.place(p)
		var h := dice.randf_range(4.3,10.1)
		m.box(UP*(h*.5),Vector3(8,h,7),STONE)
		_roof(h,10,9,2,false)
	m.place(Vector3.ZERO)
	for i in 30:
		var p := Vector3(dice.randf_range(-47,-31),WATER,dice.randf_range(-27,23))
		m.part("leaf",p,Vector3(.52,.056,.48),Color("648353"))
		m.oval(p+UP*.09,Vector3(.25,.15,.25),Color("ff9c91"))

func _boats_and_lights() -> void:
	for p: Vector3 in [Vector3(-8,WATER,.3),Vector3(10,WATER,-1),Vector3(25,WATER,2),
			Vector3(-29,WATER,-8),Vector3(-37,WATER,6),Vector3(-46,WATER,-24)]:
		_batch("Sampan")
		m.root.position = p
		boats.append(m.root)
		m.root.rotation.y = .12 if p.x > -26 else 1.32
		m.part("Hull",Vector3.ZERO,Vector3.ONE,Color.WHITE)
		for s: int in [-1,1]:
			_lantern(Vector3(2.29*s,1.18,.594))
	for i in 23:
		_batch("FloatingLight")
		lamps.append(m.root)
		m.root.position = Vector3(dice.randf_range(-34,-27),WATER,dice.randf_range(-16,15))
		m.post(UP*.08,.26,.12,OAK)
		m.part("lit",UP*.27,Vector3(.31,.28,.31),Color("ffdf77"))
		m.post(UP*.42,.22,.035,RED)
		m.part("aura",UP*.31,Vector3.ONE,Color.WHITE)
	m.finish()
	m = null

func _petal_shower() -> void:
	petals = MultiMesh.new()
	petals.transform_format = MultiMesh.TRANSFORM_3D
	var mesh := QuadMesh.new()
	mesh.size = Vector2(.049,.03)
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color("ffc8be")
	mesh.material = mat
	petals.mesh = mesh
	petals.instance_count = 220
	var node := MultiMeshInstance3D.new()
	node.multimesh = petals
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _process(delta: float) -> void:
	time += delta
	var target := 1.0 if evening else 0.0
	if dusk != target:
		dusk = move_toward(dusk,target,delta*.39)
		_set_light()
	for i in boats.size():
		boats[i].position.y = WATER+.044*sin(time*1.4+i*1.7)
		boats[i].rotation.x = sin(time+i)*.037
	for i in lamps.size():
		lamps[i].visible = evening
		lamps[i].position.y = WATER+.048*sin(time*2.1+i)
		lamps[i].rotation.y = time*.17+i
	if Motion.reduce_motion:
		petals.visible_instance_count = 0
		return
	petals.visible_instance_count = -1
	for i in petals.instance_count:
		var p := Vector3(fposmod(i*11.13+time*.52,52)-26,5.9-fposmod(i*1.35+time*.54,7.0),
			fposmod(i*7.437,37.0)-18+sin(time*1.2+i))
		petals.set_instance_transform(i,Transform3D(Basis(Vector3(.71,0,.71).normalized(),i+time*2),p))
