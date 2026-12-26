extends SceneTree

## Comparison reel at 30 fps. Left is the unmodified drawing. Right is the
## live game rig, rendered at its normal resolution over the regional painting.
const Stage = preload("res://game/minigames/opponent.gd")
const Leaf = preload("res://game/minigames/atelier.gd")
const OUT := "res://build/playtest/portraits/"
const PORTS := {"venice":"venice-quay","zayton":"quanzhou-harbor","ormus":"hormuz-port","tauris":"tabriz-bazaar"}
const CAST := ["zhou","lin","jin","mira","sahl","nadir","selma","bjorn","beatrice","venice","zayton","ormus","tauris"]
var frame := 0

func _initialize() -> void:
	call_deferred("_run")

func _art(tex: Texture2D, box: Rect2) -> TextureRect:
	var item := TextureRect.new()
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.texture = tex
	item.position = box.position
	item.size = box.size
	root.add_child(item)
	return item

func _label(x: int, y: int, w: int, pt: int, pigment: Color) -> Label:
	var title := Panels.label("",pt,pigment)
	title.add_theme_font_override("font",Panels.title_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(x,y)
	title.size.x = w
	root.add_child(title)
	return title

func _run() -> void:
	I18n.load_lang("zh")
	root.size = Vector2i(1280,720)
	var paper := _art(Leaf.GROUND,Rect2(0,0,1280,720))
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var title := _label(0,27,1280,32,Palette.ink())
	var number := _label(1065,38,160,17,Palette.accent())
	var source := _art(null,Rect2(87,102,492,501))
	var region := _art(null,Rect2(645,77,610,542))
	region.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Leaf.mask(region)
	var rig := Stage.new()
	root.add_child(rig)
	rig.position = Vector2(1320,0)
	var pose := _art(rig.viewport.get_texture(),Rect2(734,112,432,492))
	pose.material = rig.stage.get_child(0).material
	var left := _label(87,629,492,20,Palette.accent())
	var right := _label(704,629,492,20,Palette.accent())
	var movie := "--reel" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	for id in CAST:
		var teaching: bool = id not in PORTS
		title.text = I18n.t(("lesson.mentor."+id+".name") if teaching else ("parlor."+id))
		number.text = "%02d    /    %02d"%[CAST.find(id)+1,CAST.size()]
		left.text = "导师原画" if teaching else "人物参考"
		right.text = "讲解与回应" if teaching else "桌边应手"
		if teaching:
			source.texture = Stage.Art.portrait(id)
			region.texture = Stage.Art.texture("scene-"+Stage.Art.CAST[id][1])
		else:
			source.texture = load("res://assets/art/"+Stage.ROLES[id]+".webp")
			region.texture = load("res://assets/art/scene-"+PORTS[id]+".webp")
		rig.seat(id,null,teaching)
		rig.player.play("Explain" if teaching else "Offer")
		rig.player.pause()
		rig.set_process(false)
		rig.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for cycle in 2:
			var clip: String = (["Explain","Encourage"] if teaching else ["Offer","Salute"])[cycle]
			rig.player.play(clip)
			rig.player.pause()
			var length := roundi(30*rig.player.current_animation_length)
			for i in range(length):
				var proof := cycle==0 and i==(17 if teaching else 9)
				if not movie and not proof: continue
				rig.player.seek(i/30.,true)
				if i==0 or not movie:
					for k in 2: await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				if proof and im.save_png(OUT+id+"-pair.png")!=OK:
					quit(1)
					return
				if movie:
					if im.save_jpg(OUT+"frames/%04d.jpg"%frame,.97)!=OK:
						quit(1)
						return
					frame += 1
		print(id," ",frame)
	quit(0)
