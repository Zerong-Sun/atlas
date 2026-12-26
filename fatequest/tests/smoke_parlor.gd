extends SceneTree

const Games = preload("res://core/minigames/city_games.gd")
var failures := 0
var elapsed := 0.0
var gui := DisplayServer.get_name() != "headless"

func _initialize() -> void:
	call_deferred("_run")

func _process(dt: float) -> bool:
	elapsed += dt
	if elapsed > 120: quit(1)
	return false

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ",message)
		failures += 1

func shot(label: String) -> void:
	await process_frame
	if not gui: return
	await create_timer(.56).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/playtest/parlor")
	check(root.get_texture().get_image().save_png("res://build/playtest/parlor/"+label+".png")==OK,label)

func _run() -> void:
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await shot("desk")
	for locale in ["zh","en"]:
		I18n.load_lang(locale)
		var button: Button = main.find_child("FreePlay",true,false)
		check(button.is_visible_in_tree(),"desk entry")
		button.pressed.emit()
		await shot("tables-"+locale)
		var room = main._parlor
		check(room.grid.get_child_count()==10 and main._top_modal()==room,"ten stops")
		var table = room.table
		room.featured.pressed.emit()
		var start: Array = table.model.dice.pair.duplicate()
		for port in 3:
			if port > 0: table.actions.get_node("ContinueTour").pressed.emit()
			check(table.model.dice.flipped == (port>0),"carry flip cost")
			if port == 0:
				table._flip()
				await shot("tour-"+locale)
			for lane in [0,1,2,0,1,2]:
				while table.board.delivering(): await process_frame
				table._load_ship(lane)
			check(table.tour.results.size()==port+1 and not table.tour.bank(table.model),"bank once")
			check(table.world.coins==0 and table.world.flags.is_empty(),"no tour reward in journey")
		check(table.tour.points == 2*table.tour.results.count(1)+table.tour.results.count(0),"tour result")
		table.actions.find_child("ReplayTour",true,false).pressed.emit()
		check(not table.tour.spent and table.tour.results.is_empty() and table.model.dice.pair==start,"repeat tour")
		room.close()
		for id in room.STOPS:
			room.grid.get_node(id).pressed.emit()
			await process_frame
			check(table.visible and table.exhibition and table.world.coins==0,"free "+id)
			check(table.actions.find_child("small",true,false)==null,"no wager")
			if id in ["venice","ormus","zayton","tauris"]:
				check(table.opponent.port==id and table.opponent.visible,"actor "+id)
				var player: AnimationPlayer = table.opponent.player
				var skeleton: Skeleton3D = table.opponent.actor.find_child("*Skeleton*",true,false)
				check(skeleton != null and skeleton.get_bone_count()>=10,"rig")
				var face := table.opponent.actor.find_child("Head",true,false) as MeshInstance3D
				check(face != null and face.get_aabb().size.z > .4 and face.skin != null,"modeled head "+id)
				if face:
					var pigment := face.material_override as ShaderMaterial
					check(pigment != null and pigment.get_shader_parameter("pigment") is Texture2D,"ink "+id)
				if id == "ormus" or id == "tauris":
					var prop := table.opponent.actor.find_child("Pearls" if id == "ormus" else "Brocade",true,false) as MeshInstance3D
					check(prop != null and prop.skin != null and prop.material_override != null,"trade prop "+id)
				for clip in ["Watch","Offer","Think","Salute","Rue"]:
					check(player.has_animation(clip),"clip "+clip)
				player.play("Offer")
				player.seek(0,true)
				var arm := skeleton.find_bone("SleeveL")
				var other_arm := skeleton.find_bone("SleeveR")
				var other_rest := skeleton.get_bone_pose_rotation(other_arm)
				var rest := skeleton.get_bone_pose_rotation(arm)
				player.seek(.30,true)
				check(maxf(rest.angle_to(skeleton.get_bone_pose_rotation(arm)),
					other_rest.angle_to(skeleton.get_bone_pose_rotation(other_arm)))>.1,"elbow moves "+id)
			if id in Games.Dice.LIMITS:
				table._start("practice")
				await shot(id+"-"+locale)
				var first: Array = table.model.dice.pair.duplicate()
				for i in 6:
					while table.board.delivering(): await process_frame
					var d = table.model.dice
					var hint: Dictionary = d.advice()
					table._pick(hint.index)
					if hint.flip: table._flip()
					var lane: int = d.preview(hint.index,hint.ship,hint.flip)
					var old: int = d.rival[lane].size()
					table._load_ship(hint.ship)
					check(d.rival[lane].size()==old+1,"preview equals response")
				check(table.model.settled and table.world.flags.is_empty(),"no diary or income")
				if id=="venice": await shot("result-"+locale)
				table.actions.find_child("Repeat",true,false).pressed.emit()
				check(table.model.dice.pair == first and table.model.dice.turn == 0,"same pair on replay")
				table._lobby()
				table.actions.find_child("Expert",true,false).pressed.emit()
				check(table.model.dice.flipped and not table.actions.has_node("Tip"),"expert")
			elif id == "kinsay":
				table.actions.find_child("NextPage",true,false).pressed.emit()
				check(table.sheet==1,"browse practice warehouse")
				await shot("sheets-"+locale)
				table.actions.find_child("PrevPage",true,false).pressed.emit()
				table._shift(0)
				for digit in "001322110023": table._move(int(digit))
				check(table.model.settled and table.world.flags.is_empty() and table.world.coins==0,"no wages")
				table.actions.get_node("FreshSheet").pressed.emit()
				check(table.model.sheet == 1 and table.model.quay.history.is_empty(),"fresh practice warehouse")
				for i in table.model.quay.par: table._move(table.model.quay.hint())
				check(table.model.settled and table.solved.size()==2,"first two storage seals")
			else:
				table.actions.find_child("NextPage",true,false).pressed.emit()
				table._job_begin(0)
				check(table.model.sheet==1,"job page forwarded")
				if id in ["cascar","samarcanda","maldive"]:
					table.actions.find_child("RouteTip",true,false).pressed.emit()
					check(table.move_hint.visible,"job route guidance")
					if id=="maldive": await shot("reef-"+locale)
					for step in 35:
						if table.phase!="job": break
						table._job_act(table.model.trial.next_move())
					check(table.model.settled and table.world.coins==0,"finish a new route "+id)
					table.actions.get_node("FreshSheet").pressed.emit()
					check(table.model.sheet==2 and table.phase=="job","next unsolved set")
				if id == "tauris":
					table._job_act(4)
					await shot("bid-"+locale)
				if id == "echo": check(not table.opponent.visible,"song hides dice opponent")
			room.close()
			await process_frame
			check(room.menu.visible and not table.score.playing,"clean return")
		Motion.reduce_motion = true
		room.grid.get_node("venice").pressed.emit()
		table._start("practice")
		check(not table.opponent.player.is_playing(),"still pose in reduced motion")
		table._load_ship(0)
		check(not table.board.delivering() and table.model.dice.turn==1,"immediate reduced turn")
		room.close()
		Motion.reduce_motion = false
		for page in [1,2]:
			room._page(page)
			check(room.grid.get_child_count()==12,"twelve studies")
			if page == 1: await shot("studies-"+locale)
			for entry in room.grid.get_children():
				entry.pressed.emit()
				await process_frame
				var view = room.lesson._challenge_view
				check(view.engine.status=="active","study "+entry.name)
				_feedback_check(view)
				if entry.name=="tarot":
					view._act("cell",0)
					await shot("tarot-"+locale)
					view._act("retry")
					for chapter in 3:
						for guest in 3:
							check(view.engine.state.scene==chapter*3+guest,"next guest")
							for action in ["case","wrong","next","clue","why"]:
								var key := "reading.%s%d"%[action,chapter*3+guest]
								check(I18n.t(key)!=key,"translation "+key)
							view._act("ask")
							for slot in view.engine.state.answer: view._act("cell",slot)
							view._act("submit")
						check(view.engine.status=="passed","finished guest chapter")
						if chapter==0: await shot("reading-end-"+locale)
						view._find_button(view,"fresh",0).pressed.emit()
						view._act("retry")
						if chapter==0:
							await shot("reading-new-"+locale)
							var hand: Dictionary = view.engine.state.duplicate(true)
							view._board_action("look",2)
							view._find_button(view,"next",0).pressed.emit()
							check(view._board.examined==3,"inspect and move one card")
							await shot("detail-"+locale)
							view._find_button(view,"look",0).pressed.emit()
							check(view._board.examined==-1 and hand==view.engine.state and view.engine.moves==0,"inspect is free")
					check(view.engine.state.scene==0,"first guests return")
				room.close()
				check(room.menu.visible and not view.get_node("LessonMusic").playing,"study closes")
		room.close()
		await process_frame
		check(main.state==null and SaveGame.list_slots().is_empty(),"no journey created")
	main.queue_free()
	await process_frame
	print("PARLOR failures ",failures)
	quit(1 if failures else 0)

# Exercise the failure path as well as the auto-solved rounds in the lesson smoke.
func _feedback_check(view) -> void:
	var engine = view.engine
	var s: Dictionary = engine.state
	if not engine.ready_to_check():
		check(view._submit_button.disabled,"incomplete selection locked")
		view._act("submit")
		check(engine.mistakes == 0 and engine.status == "active","no charge before a complete choice")
	match engine.kind:
		"cast":
			view._act("cast")
			for choice in engine.options():
				if choice != s.answer:
					view._act("choose",choice)
					break
		"timing":
			s.phase = 0.0
		"numbers","draft":
			var count: int = s.values.size() if engine.kind == "numbers" else s.cards.size()
			var wrong: Array = []
			for a in count:
				for b in count:
					for c in count:
						if a == b or a == c or b == c: continue
						if engine.variant == "astro" and (a>1 or b not in [2,3] or c<4): continue
						if not engine.valid_hand([a,b,c]):
							wrong = [a,b,c]
							break
					if wrong: break
				if wrong: break
			if wrong.is_empty(): return
			for index in wrong: view._act("cell",index)
		_: return
	check(not view._submit_button.disabled,"complete choice can submit")
	view._act("submit")
	var note: String = view._feedback.text
	check(engine.mistakes==1 and not note.is_empty() and note!=I18n.t("challenge.ui.wrong") and not note.contains("parlor."),"specific feedback "+engine.kind+" "+note)
