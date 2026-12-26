extends SceneTree

const Art = preload("res://game/ui/lesson_art.gd")
var failures := 0

func _init() -> void:
	call_deferred("_run")

func _ok(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var main = load("res://game/screens/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._begin(main.db.get_record("merchant"))
	await process_frame
	var cast: Dictionary = {}
	var themes := {}
	var symbols := {}
	for locale in ["zh", "en"]:
		I18n.load_lang(locale)
		for method in main.divination_catalog.methods():
			main._practice_annex_method(method)
			await process_frame
			await process_frame
			var view = main._lesson_ui._challenge_view
			var engine = view.engine
			var board = view._board
			cast[view._mentor.mentor_id] = true
			var score = view.get_node("LessonMusic")
			_ok(score.track_id == ("reading" if method == "tarot" else method),"lesson music "+method)
			var stream := load(score.BASE+score.track_id+".ogg") as AudioStreamOggVorbis
			_ok(stream != null and stream.get_length()>35, "decoded loop "+method)
			themes[score.track_id] = true
			symbols[Art.index_symbol(engine.config)] = true
			if DisplayServer.get_name() != "headless":
				_ok(score.playing and score.stream.loop and score.bus == "Music","loop playing "+method)
				_ok(score.stream != stream and not stream.loop, "cached audio stays unchanged "+method)
			var ground = board.get_node("PaintedGround")
			_ok(ground.texture == Art.scene(engine.config) and ground.mouse_filter == Control.MOUSE_FILTER_IGNORE, "regional surface "+method)
			_ok(view._mentor.portrait.material is ShaderMaterial, "portrait mask "+method)
			var figure = view._mentor.figure
			_ok(figure.visible and figure.port == view._mentor.mentor_id, "teacher seated "+method)
			var skeleton: Skeleton3D = figure.actor.find_child("*Skeleton*",true,false)
			_ok(skeleton != null and skeleton.get_bone_count() == 12, "teacher skeleton "+method)
			for part in ["Head","GripL","GripR","Mantle"]:
				var surface := figure.actor.find_child(part,true,false) as MeshInstance3D
				_ok(surface != null and surface.skin != null and surface.get_aabb().size.z > .12,"sculpted "+part+" "+method)
				if surface:
					var ink := surface.material_override as ShaderMaterial
					_ok(ink != null and ink.get_shader_parameter("pigment") == Art.portrait(figure.port),"portrait pigment "+part+" "+method)
			_ok(figure.player.has_animation("Explain") and figure.player.has_animation("Encourage"), "teacher responses "+method)
			_ok(Art.prop(Art.instrument(engine.config)) != null, "instrument " + method)
			_ok(main._lesson_ui._frame.scene != null, "scene " + method)
			_ok(not view._dialogue.text.contains("lesson."), "translated dialogue " + locale + method)
			var moves: int = engine.moves
			view._mentor.talk()
			var conversation: String = view._dialogue.text
			view._mentor.talk()
			_ok(conversation != view._dialogue.text, "talk alternates " + method)
			view._mentor.inspect()
			_ok(figure.player.current_animation == "Explain","inspect gestures "+method)
			if OS.get_environment("FQ_TEACHERS")=="1" and locale=="zh" and DisplayServer.get_name()!="headless":
				figure.player.seek(.5,true)
				await RenderingServer.frame_post_draw
				DirAccess.make_dir_recursive_absolute("res://build/playtest/teachers")
				_ok(root.get_texture().get_image().save_png("res://build/playtest/teachers/"+method+".png")==OK, "teacher shot")
			_ok(engine.moves == moves and not engine.assisted, "conversation has no puzzle side effects")
			# Readable feedback remains available with all decorative motion disabled.
			Motion.reduce_motion = true
			view._mentor.react("tease", true)
			_ok(not figure.visible and not figure.player.is_playing() and view._mentor.portrait.texture != null,"quiet portrait "+method)
			_ok(view._dialogue.visible_characters == -1, "reduced motion reveals dialogue immediately")
			view._mentor.respond("wrong", "submit", 2, 0, "active")
			_ok(view._mentor._last_mood == "support", "repeat mistakes switch to support")
			var tip := I18n.t("lesson.stage.tip_%s" % engine.kind)
			if engine.variant in ["story","water","gates","moving","palaces","remainders"]:
				tip = I18n.t("challenge.ui.%s_rule" % engine.variant)
			_ok(view._dialogue.text.contains(tip), "support includes mechanism advice")
			var point := Vector2(175, 65)
			match engine.kind:
				"parity": point = Vector2(253, 68)
				"rings": point = Vector2(board.size.x * 0.5, 96)
				"route": point = board._grid_point(int(engine.state.solution[1]))
				"trace":
					point = board._grid_point(int(engine.state.source[0]))
					_ok(board.action_at(point).is_empty(), "preview cannot change a trace")
					view._find_button(view, "hide", 0).pressed.emit()
				"memory":
					point = Vector2(50, 65)
					_ok(board.action_at(point).is_empty(), "preview cannot turn a stave")
					view._find_button(view, "hide", 0).pressed.emit()
				"draft": point = Vector2(55, 60)
				"cycle": point = Vector2(board.size.x * 0.5, 44)
				"numbers": point = Vector2(65, 95)
				"timing": view._find_button(view, "hint", 0).pressed.emit()
			var target: Dictionary = board.action_at(point)
			_ok(not target.is_empty(), "instrument has a direct hit target " + method)
			var before: Dictionary = engine.state.duplicate(true)
			var click := InputEventMouseButton.new()
			click.position = point
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			board._gui_input(click)
			_ok(engine.state != before if engine.kind != "draft" else engine.state == before, "direct gesture obeys game semantics " + method)
			_ok(board._effect == 0, "reduced motion suppresses particles")
			if engine.kind == "rings":
				_ok(board.action_at(point, true).action == "left", "ring reverse gesture")
			if engine.kind == "route":
				var route_before: Array = engine.state.path.duplicate()
				view._board_action("cell", int(engine.state.blocked[0]))
				_ok(engine.state.path == route_before, "blocked terrain cannot bypass disabled buttons")
			engine.status = "failed"
			_ok(board.action_at(point).is_empty(), "failed challenge rejects instrument input")
			main._on_lesson_skipped(method)
			_ok(not score.playing,"music stops on exit "+method)
			Motion.reduce_motion = false
	_ok(themes.size()==24 and symbols.size()==24,"one theme and index symbol per method")
	_ok(cast.size() == 9, "nine distinct mentors cover all methods")
	# Contrast mode uses the project's contrast paper, not a hardcoded pale bubble.
	UiScale.high_contrast = true
	main._practice_annex_method("tarot")
	await process_frame
	var style = main._lesson_ui._challenge_view._dialogue_panel.get_theme_stylebox("panel")
	_ok(not main._lesson_ui._challenge_view._board.get_node("PaintedGround").visible, "suppress decorative scene in contrast mode")
	_ok(style.bg_color == Palette.panel_style().bg_color, "dialogue respects high contrast")
	UiScale.high_contrast = false
	print("LESSON_PRESENTATION: %s · 24 methods × zh/en, nine mentors, direct input, support, reduced motion, contrast" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
