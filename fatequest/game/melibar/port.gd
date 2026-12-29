extends Node3D
const D="res://assets/melibar/"
const places=[
 ["香料市集",-58,163.62,-90,164,0],["西岸锚地",-194,126,-240,162,0],
 ["米什卡尔清真寺",27,-29,1,42,0],["聚礼清真寺",36,-9,53,6,0],
 ["穆春迪清真寺",30,-71,39,-51,0],["塔利神庙",516,103,486,116,0],
 ["王宫",350,203.5,326,247,0],["王家水池",317,356,277,420,0],
 ["河口船埠",-189,-321,-139,-352,0],["安帕蒂庭院",365,83,365,107,0],
 ["全城鸟瞰",-492,94,175,128,940]]
var roads=JSON.parse_string(FileAccess.get_file_as_string(D+"roads.json"))
var mirror=SubViewport.new()
var reflected=Camera3D.new()
var pools=[]
var shader=ShaderMaterial.new()
var camera=Camera3D.new()
var sun=DirectionalLight3D.new()
var env=Environment.new()
var hero=MeshInstance3D.new()
var drops=GPUParticles3D.new()
var world=JSON.parse_string(FileAccess.get_file_as_string(D+"city.json"))
var zones={}
var active={}
var pending=[]
var lod={}
var origin=Vector3.INF
var pos=Vector2.ZERO
var destination=Vector2.ZERO
var last_ground=Vector2(-58,163.62)
var height=0.
var yaw=0.
var pitch=0.
var zoom=3.85
var mode=0
var step=4.
var poses=[]
var npc=[]
var rainy=false
var bake=true
var time=0.
var chart=preload("res://game/melibar/chart.gd").new()
var wire=false
var menu=PanelContainer.new()
var district:Label
var hint:Label
var zh=I18n.lang()=="zh"
const EN=["Spice bazaar","Western anchorage","Mishkal Mosque","Jama Mosque","Muchundi Mosque","Tali Temple","Palace","Royal tank","River wharf","Ampati court","Aerial view"]
func place_name(i):
 return places[i][0] if zh else EN[i]
var size_px=1024 if OS.get_environment("FQ_MELIBAR_LOW")=="1" else 2048

func bytes(path):
 return FileAccess.get_file_as_bytes(D+path+".bin")

func build_reflection():
 mirror.size=Vector2i(640,400) if size_px==2048 else Vector2i(384,240)
 mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(mirror)
 mirror.world_3d=get_viewport().world_3d
 mirror.add_child(reflected)
 reflected.cull_mask=1
 reflected.current=true
 var mat=ShaderMaterial.new()
 mat.shader=load("res://game/melibar/water.gdshader")
 mat.set_shader_parameter("reflection",mirror.get_texture())
 for spec in [[0,0,70,52],[277,420,138,116],[483,42,52,50]]:
  var pool=MeshInstance3D.new()
  pool.mesh=PlaneMesh.new()
  pool.mesh.size=Vector2(spec[2],spec[3])
  pool.layers=2
  pool.material_override=mat
  pool.position=Vector3(spec[0],-.832,-spec[1])
  pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(pool)
  pools.append(pool)
func reflect_pools():
 var run=false
 for pool in pools:
  pool.visible=height<38 and camera.position.distance_to(pool.position)<pool.mesh.size.x*.6+45
  run=run or pool.visible
 mirror.render_target_update_mode=SubViewport.UPDATE_ALWAYS if run else SubViewport.UPDATE_DISABLED
 if run:
  reflected.position=camera.position
  reflected.position.y=-1.664-camera.position.y
  reflected.rotation=Vector3(-camera.rotation.x,camera.rotation.y,0)
  reflected.fov=camera.fov
func test_roads():
 var count=0
 for path in roads:
  for i in path.size()-1:
   var a=Vector2(path[i][0],path[i][1])
   var b=Vector2(path[i+1][0],path[i+1][1])
   var steps=ceili(a.distance_to(b)*10)
   for j in steps+1:
    var point=a.lerp(b,float(j)/max(1,steps))
    if not clear_at(point):push_error("Blocked: "+str(point))
    count+=1
 print("ROAD TEST ",count)
func load_material():
 shader.shader=load("res://game/melibar/port.gdshader")
 shader.set_shader_parameter("road",ImageTexture.create_from_image(Image.create_from_data(2048,2048,false,Image.FORMAT_L8,bytes("road"))))
 var pal=bytes("bazaar_palette")
 var pools_mask=Image.create_from_data(8192,768,false,Image.FORMAT_L8,bytes("pools"))
 pools_mask.generate_mipmaps()
 shader.set_shader_parameter("pools_mask",ImageTexture.create_from_image(pools_mask))
 var market_floor=Image.create_from_data(4096,384,false,Image.FORMAT_L8,bytes("market_light"))
 market_floor.generate_mipmaps()
 shader.set_shader_parameter("market_floor",ImageTexture.create_from_image(market_floor))
 var market_shops=Image.create_from_data(1024,768,false,Image.FORMAT_L8,bytes("shop_light"))
 shader.set_shader_parameter("market_shops",ImageTexture.create_from_image(market_shops))
 shader.set_shader_parameter("palette",ImageTexture.create_from_image(Image.create_from_data(pal.size()/16,1,false,Image.FORMAT_RGBAF,pal)))
 var bottom=Image.create_from_data(2048,2048,false,Image.FORMAT_RGB8,bytes("light0"))
 shader.set_shader_parameter("irradiance",ImageTexture.create_from_image(bottom))
 var lights:Array[Image]=[]
 for i in range(1,5):
  lights.append(Image.create_from_data(768,768,false,Image.FORMAT_RGB8,bytes("light"+str(i))))
 var lut=Texture2DArray.new()
 lut.create_from_images(lights)
 shader.set_shader_parameter("upper",lut)
 for t in ["Diffuse","PBR"]:
  var layers:Array[Image]=[]
  for key in world[2]:
   var im=Image.new()
   var err=im.load_jpg_from_buffer(bytes(key+"_"+t+str(size_px)))
   assert(err==OK,key)
   im.convert(Image.FORMAT_RGBA8)
   im.generate_mipmaps()
   layers.append(im)
  var tex=Texture2DArray.new()
  tex.create_from_images(layers)
  shader.set_shader_parameter("pigment" if t=="Diffuse" else "relief",tex)

func read_mesh(path):
 var blob=bytes(path)
 var length=blob.decode_u32(0)
 if not length:return null
 var data=blob.slice(4).decompress(length,FileAccess.COMPRESSION_DEFLATE)
 var a=[]
 a.resize(Mesh.ARRAY_MAX)
 var n=length/40
 a[Mesh.ARRAY_VERTEX]=data.slice(0,n*12).to_vector3_array()
 a[Mesh.ARRAY_NORMAL]=data.slice(n*12,n*24).to_vector3_array()
 a[Mesh.ARRAY_TEX_UV]=data.slice(n*24,n*32).to_vector2_array()
 a[Mesh.ARRAY_TEX_UV2]=data.slice(n*32).to_vector2_array()
 var mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 mesh.surface_set_material(0,shader)
 return mesh

func chunk(path):
 var node=MeshInstance3D.new()
 node.mesh=read_mesh(path)
 node.name=path
 add_child(node)
 return node

func stream():
 var center=Vector3(pos.x,pos.y,height)
 if center.distance_to(origin)>9:
  origin=center
  pending.clear()
  for c in world[0]:
   var d=Vector2(c[0],c[1]).distance_to(pos)
   var key=c[2]
   var rank=0 if d<78 and height<62 else (1 if d<157 and height<145 else 2)
   if d>260+height*1.9:
    if active.has(key):
     active[key].queue_free()
     active.erase(key)
     lod.erase(key)
   elif lod.get(key,-1)!=rank:pending.append([d,key,rank])
  pending.sort_custom(func(a,b):return a[0]>b[0])
 var start=Time.get_ticks_usec()
 while pending.size() and Time.get_ticks_usec()-start<4200:
  var c=pending.pop_back()
  var key=c[1]
  if active.has(key):active[key].queue_free()
  active[key]=chunk(key+"_"+str(c[2]))
  lod[key]=c[2]

func lighting():
 var w=WorldEnvironment.new()
 add_child(w)
 w.environment=env
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 var sky=PanoramaSkyMaterial.new()
 var hdr=Image.create_from_data(2048,1024,false,Image.FORMAT_RGBAH,bytes("sky16"))
 hdr.generate_mipmaps()
 sky.panorama=ImageTexture.create_from_image(hdr)
 sky.energy_multiplier=.44
 env.sky_rotation=Vector3(0,2.12+PI,0)
 env.sky.sky_material=sky
 env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 env.ambient_light_energy=.59
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=.86
 env.fog_light_energy=.52
 env.fog_aerial_perspective=.12
 env.ssao_enabled=RenderingServer.get_current_rendering_method()=="forward_plus"
 env.ssao_radius=1.1
 env.ssao_intensity=1.55
 env.ssr_enabled=false
 env.adjustment_enabled=true
 env.adjustment_contrast=1.08
 env.adjustment_saturation=.9
 env.ssr_max_steps=36
 if env.ssao_enabled:get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
 env.fog_enabled=true
 env.fog_light_color=Color("d4e2e0")
 env.fog_sky_affect=.25
 add_child(sun)
 sun.position=Vector3(-64,47,63)
 sun.look_at(Vector3.ZERO)
 sun.light_color=Color("ffe1b3")
 sun.light_energy=.98 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.55
 sun.shadow_enabled=true
 sun.directional_shadow_max_distance=85.
 sun.shadow_normal_bias=.5
 sun.light_angular_distance=.85 if env.ssao_enabled else 0.
 add_child(drops)
 drops.amount=2400
 drops.lifetime=.75
 drops.visibility_aabb=AABB(Vector3(-14,-18,-14),Vector3(28,32,28))
 var process=ParticleProcessMaterial.new()
 process.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
 process.emission_box_extents=Vector3(12,1,12)
 process.gravity=Vector3(2,-8,0)
 process.direction=Vector3(.07,-1,0)
 process.spread=2
 process.initial_velocity_min=22.
 process.initial_velocity_max=25.
 drops.process_material=process
 var mesh=BoxMesh.new()
 mesh.size=Vector3(.006,.32,.006)
 var mat=StandardMaterial3D.new()
 mat.albedo_color=Color(.8,.94,1.,.37)
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mesh.material=mat
 drops.draw_pass_1=mesh
 drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 drops.emitting=false

func cell(p):
 return Vector2i(floor(p.x/16),floor(p.y/16))
func collisions():
 for b in world[1]:
  var p=Vector2(b[0],b[1])
  var s=Vector2(b[2]+.23,b[3]+.23)
  var r=Vector2.ONE*s.length()
  var lo=cell(p-r)
  var hi=cell(p+r)
  for x in range(lo.x,hi.x+1):
   for y in range(lo.y,hi.y+1):
    var k=Vector2i(x,y)
    if not zones.has(k):zones[k]=[]
    zones[k].append([p,s,-b[4] if b.size()>4 else 0.])
func clear_at(p):
 if p.x< -202 or p.x>780 or p.y< -324 or p.y>650:return false
 for b in zones.get(cell(p),[]):
  var v=(p-b[0]).rotated(b[2]).abs()
  if v.x<b[1].x and v.y<b[1].y:return false
 return true
func ground(p):
 return .015+min(p.x+177,0)*1.38/(39-6*sin(.024*p.y)-2*sin(.12*p.y))
func label_at(p,sz):
 var l=Label.new()
 l.position=p
 l.add_theme_font_size_override("font_size",sz)
 l.add_theme_color_override("font_color",Color("fff2d2"))
 l.add_theme_constant_override("outline_size",6)
 l.add_theme_color_override("font_outline_color",Color("102528"))
 add_child(l)
 return l

func ui():
 var mini=preload("res://game/melibar/mini.gd").new()
 mini.port=self
 mini.position=Vector2(1066,84)
 mini.size=Vector2(176,176)
 mini.clip_contents=true
 mini.mouse_filter=Control.MOUSE_FILTER_IGNORE
 add_child(mini)
 district=label_at(Vector2(30,22),24)
 hint=label_at(Vector2(30,744),19)
 var button=Button.new()
 button.text="  地图  M  " if zh else " Map  M "
 button.position=Vector2(1110,23)
 button.custom_minimum_size=Vector2(130,44)
 button.pressed.connect(toggle)
 add_child(button)
 menu.position=Vector2(124,52)
 menu.custom_minimum_size=Vector2(1032,694)
 var style=StyleBoxFlat.new()
 style.bg_color=Color("112a2bf6")
 style.set_corner_radius_all(15)
 style.set_content_margin_all(28)
 menu.add_theme_stylebox_override("panel",style)
 add_child(menu)
 var list=VBoxContainer.new()
 menu.add_child(list)
 var title=Label.new()
 title.text="古里港   /   CALICUT            ·         点击地图自由飞行     /     选择目的地"
 if not zh:title.text="CALICUT   /   Choose a destination or click the map to fly"
 title.add_theme_font_size_override("font_size",23)
 list.add_child(title)
 var body=HBoxContainer.new()
 list.add_child(body)
 body.add_theme_constant_override("separation",20)
 chart.custom_minimum_size=Vector2(610,586)
 chart.port=self
 body.add_child(chart)
 var row=GridContainer.new()
 row.columns=1
 row.add_theme_constant_override("v_separation",6)
 row.add_theme_constant_override("h_separation",12)
 body.add_child(row)
 for i in places.size()+1:
  var b=Button.new()
  b.text=("%02d    "%(i+1))+place_name(i) if i<places.size() else ("返回探索" if zh else "Back")
  b.custom_minimum_size=Vector2(340,43)
  b.add_theme_font_size_override("font_size",20)
  row.add_child(b)
  if i<places.size():b.pressed.connect(jump.bind(i))
  else:b.pressed.connect(toggle)
 menu.hide()
func toggle():
 menu.visible=not menu.visible
 chart.queue_redraw()

func change(n):
 if n==2 and mode!=2:
  last_ground=pos
  height=3.
 if mode==2 and n!=2:
  if not clear_at(pos):pos=last_ground
  height=0.
 if n==3 and mode!=3:yaw=TAU-hero.rotation.y
 elif mode==3 and n!=3:yaw=PI-hero.rotation.y
 mode=n
 zoom=1.92 if mode!=3 else 3.28
 pitch=[-.045,0.,-.26,-.1][n]
 camera.fov=[39,41,61,53][n]
func jump(i):
 var place=places[i]
 menu.hide()
 mode=0
 pos=Vector2(place[1],place[2])
 yaw=atan2(place[3]-pos.x,place[4]-pos.y)
 hero.rotation.y=PI-yaw
 if place[5]>0:
  mode=2
  camera.fov=51 if place[5]>400 else 61
  height=place[5]
  pitch=-atan2(height-2,pos.distance_to(Vector2(place[3],place[4])))
 else:
  last_ground=pos
  height=0
  change(0)
  if i>0:
   pitch=.095
   zoom=2.75
   camera.fov=47
   if i==2:
    change(1)
    camera.fov=34
    pitch=.095
 origin=Vector3.INF

func _unhandled_input(e):
 if e is InputEventKey and e.pressed and not e.echo:
  match e.keycode:
   KEY_M:toggle()
   KEY_R:jump(0)
   KEY_1,KEY_2,KEY_3,KEY_4:change(e.keycode-KEY_1)
   KEY_C:change((mode+1)%4)
   KEY_F:
    wire=not wire
    shader.set_shader_parameter("edges",wire)
   KEY_B:
    bake=not bake
    shader.set_shader_parameter("baked",bake)
   KEY_T:
    rainy=not rainy
    drops.emitting=rainy
    sun.light_energy=.62 if rainy else (.98 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.55)
    shader.set_shader_parameter("wet",float(rainy))
   KEY_H:
    hint.visible=not hint.visible
    district.visible=hint.visible
    for node in get_children():
     if node is Button:node.visible=hint.visible
 if menu.visible:return
 if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
  yaw+=e.relative.x*.004
  pitch=clamp(pitch-e.relative.y*.004,-1.48,1.4)
 if e is InputEventMouseButton and e.pressed and e.button_index in [4,5]:
  var k=.9 if e.button_index==4 else 1.11
  if mode in [0,3]:zoom=clamp(zoom*k,.65,10.)
  else:camera.fov=clamp(camera.fov*k,25.,90.)

func _ready():

 load_material()
 lighting()
 add_child(camera)
 camera.far=3400
 camera.current=true
 chunk("base_0")
 collisions()
 build_reflection()

 for i in 14:poses.append(read_mesh("walk"+str(i)))
 add_child(hero)
 for block in range(-7,2):
  var stall=chunk("stalls"+str(block))
  if FileAccess.file_exists(D+"goods"+str(block)+".bin"):
   var grains=chunk("goods"+str(block))
   grains.visibility_range_end=28.
  stall.visibility_range_end=56.
  stall.visibility_range_end_margin=4.
 var foot=PlaneMesh.new()
 foot.size=Vector2(.87,.78)
 var contact=ShaderMaterial.new()
 contact.shader=Shader.new()
 contact.shader.code="shader_type spatial; render_mode unshaded,depth_draw_never; void fragment(){ ALBEDO=vec3(.018,.011,.005); ALPHA=.52*(1.-smoothstep(.02,.5,length(UV-.5))); }"
 foot.material=contact
 for i in 7:
  var person=MeshInstance3D.new()
  add_child(person)
  npc.append(person)
  person.scale=Vector3.ONE*(.93+.022*i)
  person.set_instance_shader_parameter("garb",[Color("9f451f"),Color("426147"),Color("af8963"),Color("4c405a"),Color("bb944d"),Color("593124"),Color("305361")][i])
 for walker in [hero]+npc:
  var shade=MeshInstance3D.new()
  shade.mesh=foot
  shade.position.y=.006
  shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  walker.add_child(shade)
 ui()
 jump(0)


func held(key):
 return float(Input.is_physical_key_pressed(key))

func _process(delta):
 if menu.visible:
  return
 var dt=min(delta,.08)
 time+=dt
 var f=Vector2(sin(yaw),cos(yaw))
 var side=Vector2(f.y,-f.x)
 var speed=(55. if mode==2 else 4.5) if held(KEY_SHIFT) else (12. if mode==2 else 1.65)
 var move=(f*(held(KEY_W)-held(KEY_S))+side*(held(KEY_D)-held(KEY_A))).limit_length()*dt*speed
 if mode==2:
  pos=(pos+move).clamp(Vector2(-750,-610),Vector2(950,850))
  height=clamp(height+dt*speed*(held(KEY_E)-held(KEY_Q)),.55,1000.)
 elif move.length()>0:
  if mode==3:change(0)
  var prev=pos
  if clear_at(pos+Vector2(move.x,0)):pos.x+=move.x
  if clear_at(pos+Vector2(0,move.y)):pos.y+=move.y
  if pos!=prev:
   step=fmod(step+pos.distance_to(prev)*11.5,14.)
   hero.rotation.y=atan2(pos.x-prev.x,prev.y-pos.y)
 hero.visible=mode in [0,3]
 hero.position=Vector3(pos.x,ground(pos),-pos.y)
 hero.mesh=poses[int(step)]
 for i in npc.size():
  var u=fmod(time*(.94+i*.046)+[24.,48.,69.,115.,138.,158.,172.][i],196.)
  var o=npc[i]
  o.position=Vector3(-50-min(u,196-u),.014,[-165.2,-162.7,-164.5,-163.55,-165.,-162.55,-163.9][i])
  o.visible=o.position.distance_to(hero.position)<39 and height<60
  if o.visible:
   o.mesh=poses[int(time*(.94+i*.046)*11.5+i*4)%14]
   o.rotation.y=-PI/2 if u<98 else PI/2
 var eye=pos
 var h=height if mode==2 else ground(pos)+[1.53,1.59,0.,.93][mode]
 if mode in [0,3]:
  var ray=-f*zoom*cos(pitch)+side*(.53 if mode==0 else 0.)
  var ratio=1.
  for j in range(1,26):
   if not clear_at(pos+ray*(j*.04)):
    ratio=(j-1)*.04
    break
  eye+=ray*ratio
  h-=zoom*sin(pitch)*ratio
  if eye.distance_to(pos)<.38:
   hero.visible=false
   h=ground(pos)+1.59
 camera.position=Vector3(eye.x,max(ground(eye)+.15,h),-eye.y)
 camera.rotation=Vector3(pitch,-yaw,0)
 camera.near=max(.07,height*.03)

 drops.position=camera.position+Vector3.UP*9
 env.fog_density=(.007 if rainy else .00155)/(1.+.012*height)
 reflect_pools()
 stream()
 var near=100.
 var area="椰林民居" if zh else "Palm gardens"
 for p in places:
  var dist=pos.distance_to(Vector2(p[1],p[2]))
  if dist<near:
   near=dist
   area=place_name(places.find(p))
 district.text="古里港       /    "+area+"    ·    "+["越肩","第一人称","自由飞行","人物环视"][mode]
 hint.text="WASD 移动    Shift 加速    拖动旋转    滚轮缩放    1–4 视角    Q/E 升降    T 雨季    F 线框    R 复位    H 隐藏界面"

 if not zh:
  district.text="Calicut   /   "+area+"   ·   "+["Shoulder","First person","Flight","Orbit"][mode]
  hint.text="WASD move    Shift sprint    Drag to look    1–4 cameras    Q/E height    T rain    F wireframe    R reset    H HUD"
