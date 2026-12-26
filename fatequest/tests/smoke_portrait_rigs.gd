extends SceneTree

## Exercise the stage independently of puzzle state. Time is advanced explicitly.
const Stage = preload("res://game/minigames/opponent.gd")
const Mentor = preload("res://game/ui/lesson_mentor.gd")
var failures := 0
var actions := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _run() -> void:
	I18n.load_lang("zh")
	var stage := Stage.new()
	root.add_child(stage)
	await process_frame
	var ids := Stage.ROLES.keys() + Stage.Art.CAST.keys()
	for id in ids:
		var teaching: bool = id in Stage.Art.CAST
		stage.seat(id,null,teaching)
		var player := stage.player
		var clips := ["Offer","Think","Salute","Rue"]
		if teaching: clips.append_array(["Explain","Encourage"])
		check(player.current_animation == "Watch",id+" initial pose")
		player.advance(5.0)
		check(player.is_playing() and player.current_animation == "Watch",id+" idle loop")
		actions += 1
		var rig := stage.actor.find_child("*Skeleton*",true,false) as Skeleton3D
		var skull := rig.get_bone_parent(rig.find_bone("Eyes"))
		for clip in clips:
			stage.react(clip,clip)
			check(player.current_animation == clip,id+" plays "+clip)
			var length := player.current_animation_length
			player.advance(0)
			var rest := rig.get_bone_pose_rotation(skull)
			for tick in 14: player.advance(length/30.0)
			check(rest.angle_to(rig.get_bone_pose_rotation(skull))>.008,id+" head motion "+clip)
			for tick in 23: player.advance(length/30.0)
			check(player.current_animation == "Watch",id+" returns after "+clip)
			actions += 1
		stage.react("Offer","old")
		stage.hide()
		check(not player.is_playing() and not stage.is_processing(),id+" hidden stops")
		check(stage.viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,id+" hidden viewport")
		stage.show()
		check(player.current_animation == "Watch",id+" resumes")
	check(ids.size()==13 and actions==83,"cast coverage")

	stage.seat("ormus",null)
	var other := Stage.new()
	root.add_child(other)
	other.seat("ormus",null)
	stage.react("Think","test")
	check(other.player.current_animation=="Watch","independent actors")
	stage.react("Offer","test")
	Motion.reduce_motion = true
	await process_frame
	await process_frame
	check(not stage.player.is_playing(),"stop during gesture")
	check(not other.player.is_playing(),"stop during idle")
	Motion.reduce_motion = false
	await process_frame
	await process_frame
	check(stage.player.current_animation=="Watch","resume after reduced motion")
	stage.seat("venice",null)
	check(stage.line.text.is_empty(),"no previous speaker text")
	stage.hide()
	stage.react("Offer","new caption")
	stage.seat("zayton",null)
	check(stage.line.text=="new caption","keep current caption when widening the table")
	stage.react("missing","updated")
	check(stage.player.current_animation=="Watch" and stage.line.text=="updated","unknown gesture keeps text")
	stage.seat("unknown",null,true)
	check(not stage.visible and not stage.player.is_playing(),"unavailable teacher hidden")
	stage.seat("venice",null)
	stage.seat("unknown",null)
	check(not stage.visible and not stage.player.is_playing(),"unavailable player hidden")

	var mentor := Mentor.new()
	root.add_child(mentor)
	mentor.setup({"kind":"parity","title":"challenge.iching.title"})
	mentor.inspect()
	Motion.duration_scale = 0
	mentor.react("inspect")
	check(mentor.portrait.visible and not mentor.figure.visible,"same mood still refreshes quiet mode")
	Motion.duration_scale = 1
	await process_frame
	await process_frame
	check(not mentor.portrait.visible and mentor.figure.visible,"restore without a dialogue action")
	for node in [mentor,stage,other]: node.queue_free()
	await process_frame
	print("PORTRAIT_RIGS actors=",ids.size()," clips=",actions," failures=",failures)
	quit(1 if failures else 0)
