extends PanelContainer

signal choice_taken(index: int)
signal work_requested(id: String)
signal dismissed()
signal reading_changed(active: bool)

var work_page := {}
var _work_box: VBoxContainer
var companion_present := false
var join_results := false
var _tools: VBoxContainer

var field_context := ""
var _field_context: Label
var receipt := ""
var _receipt: Label
var lead_origin := ""

var _title: Label
var _origin: Label
var _context: Label
var _body: RichTextLabel
var _scroll: ScrollContainer
var _choices: VBoxContainer
var _page: VBoxContainer
var _portrait: TextureRect
var comparison := preload("res://game/ui/evidence_plate.gd").new()
var _folio: PanelContainer
var _illustration: TextureRect
const Cast = preload("res://game/fx/cast.gd")
var _actor: Cast
var _inline_actor: Cast
var _root: VBoxContainer
var _footer: HBoxContainer
var _leave: Button
var _keyboard_hint: Label
var _generation := 0
var _submitted := false
var _event: Dictionary = {}
var _cue: Label
var _turn: Tween
var _numbers: Array[Button] = []

const PAPER := Palette.PANEL
const OCHRE := Palette.RED
var _states: Array = []
var _result_key := ""
var location_key := ""
var _chosen := -1
var _emblem: Control
var _town_item := TextureRect.new()
var _previous_response := ""
var _chain_context := ""


func _ready() -> void:
	clip_contents = true
	_root = VBoxContainer.new()
	_root.add_theme_constant_override("separation", Metrics.md())
	add_child(_root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Metrics.lg())
	_root.add_child(head)
	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.visible = false
	head.add_child(_portrait)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	_title = Label.new()
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_origin = Label.new()
	_origin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_origin)
	titles.add_child(_title)
	_context = Label.new()
	_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_context)
	_emblem = Panels.Art.emblem(84, true)
	head.add_child(_emblem)
	_town_item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_town_item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_town_item.custom_minimum_size = Vector2(68,56)
	_town_item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_town_item.hide()
	head.add_child(_town_item)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Palette.GOLD
	_root.add_child(rule)
	_cue = Label.new()
	_cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cue.max_lines_visible = 2
	_cue.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_root.add_child(_cue)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_body = RichTextLabel.new()
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.selection_enabled = true
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll.follow_focus = true
	_scroll.focus_mode = Control.FOCUS_ALL
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", Metrics.lg())
	_scroll.add_child(_page)
	_field_context = Label.new()
	_field_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_field_context)
	_page.add_child(_body)
	_page.add_child(comparison)
	comparison.minimum_size_changed.connect(_fit_scroll.call_deferred)
	_work_box = VBoxContainer.new()
	_page.add_child(_work_box)
	_work_box.minimum_size_changed.connect(_fit_scroll.call_deferred)
	_tools = VBoxContainer.new()
	_page.add_child(_tools)
	_receipt = Label.new()
	_receipt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_receipt)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_body.resized.connect(func(): _fit_scroll.call_deferred())

	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", Metrics.sm())
	_page.add_child(_choices)
	_choices.minimum_size_changed.connect(_fit_scroll.call_deferred)
	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", Metrics.md())
	_root.add_child(_footer)
	_keyboard_hint = Panels.label("", maxi(UiScale.ui() - 2, 10), Palette.ink_faint())
	_keyboard_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_keyboard_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer.add_child(_keyboard_hint)
	_leave = Panels.styled_button("", request_dismiss)
	_leave.tooltip_text = I18n.t("ui.event.pause_hint")
	_footer.add_child(_leave)
	get_viewport().size_changed.connect(_fit_scroll)
	restyle()


func restyle() -> void:
	if _root == null:
		return
	var paper := Panels.card_style("story")
	paper.content_margin_left = 30
	paper.content_margin_right = 30
	paper.content_margin_top = 22
	paper.content_margin_bottom = 18
	add_theme_stylebox_override("panel", paper)
	Panels.decorate(self, "story")
	_title.add_theme_font_override("font", Panels.title_font())
	_title.add_theme_font_size_override("font_size", UiScale.title())
	_title.add_theme_color_override("font_color", Palette.ink())
	for label in [_origin, _context, _keyboard_hint, _cue, _receipt, _field_context]:
		label.add_theme_font_size_override("font_size", maxi(UiScale.ui() - 1, 14))
		label.add_theme_color_override("font_color", OCHRE if label == _cue else Palette.accent())
	_keyboard_hint.add_theme_color_override("font_color", Palette.ink_faint())
	_body.add_theme_font_size_override("normal_font_size", UiScale.body() + 2)
	_body.add_theme_color_override("default_color", Palette.ink())
	_body.add_theme_constant_override("paragraph_separation", 0)
	_keyboard_hint.text = I18n.t("ui.story.keys")
	_leave.tooltip_text = I18n.t("ui.event.pause_hint")
	if not _event.is_empty() or not _result_key.is_empty():
		_render_page()
	_fit_scroll()


func _clear_choices() -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


func show_event(ev: Dictionary, choice_states: Array, portrait: Texture2D = null,
		chain_context: String = "", previous_response: String = "", town_action: Dictionary = {}) -> void:
	_town_item.texture = null
	if not town_action.is_empty():
		_town_item.texture = MapArt.goods_icon(town_action.purchase.id) if town_action.has("purchase") else MapArt.tex("ic-misc-map")
	_previous_response = previous_response
	_submitted = false
	_event = ev
	_chosen = -1
	_states = choice_states
	_result_key = ""
	_chain_context = chain_context
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	restyle()
	_scroll.scroll_vertical = 0
	if is_visible_in_tree():
		_scroll.grab_focus()
	visible = true
	call_deferred("_fit_scroll")


func show_result(result_key: String, ev: Dictionary = {}, index: int = -1, portrait: Texture2D = null) -> void:
	_chosen = index
	_previous_response = ""
	_submitted = false
	_result_key = result_key
	_event = ev
	_states = []
	_chain_context = ""
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	restyle()
	_scroll.scroll_vertical = 0
	if is_visible_in_tree():
		_scroll.grab_focus()
	visible = true
	animate_choices()
	call_deferred("_fit_scroll")


func _render_page() -> void:
	_generation += 1
	_clear_choices()
	_numbers.clear()
	_choices.add_theme_constant_override("separation", 7)
	var is_result := not _result_key.is_empty()
	comparison.visible = not is_result and comparison.event_id == _event.get("id") and not comparison.key.is_empty()
	if comparison.visible:
		comparison.restyle()
	_title.text = I18n.t(_event.get("title", "ui.choice_result_title"))
	_origin.text = I18n.t(location_key) if not location_key.is_empty() else ""
	_origin.visible = not _origin.text.is_empty()
	_cue.text = ""
	if is_result and _chosen >= 0 and _chosen < _event.get("choices", []).size():
		_cue.text = "›  " + I18n.t(_event.choices[_chosen].label)
	_cue.visible = not _cue.text.is_empty()
	_town_item.visible = not is_result and _town_item.texture != null
	_emblem.visible = not _town_item.visible
	_context.text = _chain_context
	_context.visible = not _chain_context.is_empty() and not is_result
	var body_key := _result_key if is_result else String(_event.get("body", ""))
	var text := I18n.t(body_key)
	if not is_result and not str(_event.get("personal", "")).is_empty():
		text = I18n.t(_event.personal) + "\n\n" + text
	if is_result and _chosen >= 0 and _chosen < _event.get("choices", []).size():
		var next_key := String(_event.choices[_chosen].get("next", ""))
		if not next_key.is_empty():
			text += "\n\n" + I18n.t(next_key)
	if not is_result and not _previous_response.is_empty():
		var previous := I18n.t(_previous_response).get_slice("\n\n", 0)
		if not previous.is_empty() and previous != _previous_response:
			text = "‹  " + previous + "\n\n" + text
	if not is_result and not lead_origin.is_empty():
		text = I18n.t("ui.track.recognized") % I18n.t(lead_origin) + "\n\n" + text
	_body.add_theme_constant_override("line_separation", roundi(UiScale.body() * (0.2 if _event.has("personal") else 0.4)))
	_body.text = _auto_paragraphs(text if text != body_key else "")
	# Let the original final scene land before any invitation to revisit.
	_page.move_child(_field_context, 1 if is_result else 0)
	_field_context.text = field_context
	_field_context.visible = not field_context.is_empty()
	_receipt.text = receipt if is_result else ""
	_receipt.visible = not _receipt.text.is_empty()
	refresh_work()
	_reading_options(is_result)
	_footer.visible = not is_result
	if is_result:
		var token := _generation
		var next := Panels.primary_button(I18n.t("ui.continue_pending"),
			func(): _dismiss_page(token))
		_ink_button(next, true)
		_choices.add_child(next)
	else:
		var any_open := false
		for i in _states.size():
			if not _states[i].get("visible", true):
				continue
			any_open = any_open or bool(_states[i]["enabled"])
			var option := _make_choice(_states[i], i)
			_choices.add_child(option)
			_numbers.append(option)
			_ink_button(option, false, _numbers.size(), _choice_cost_hint(_states[i]["choice"]))
		# Retire the old control as well as its callback. An already queued click
		# must never dismiss the next page synchronously opened by this signal.
		_footer.remove_child(_leave)
		_leave.queue_free()
		var token := _generation
		_leave = Panels.styled_button(
			I18n.t("ui.hold_for_now") if any_open else I18n.t("ui.walk_away"),
			func(): _dismiss_page(token))
		_leave.tooltip_text = I18n.t("ui.event.pause_hint")
		_leave.flat = true
		for mode in ["normal", "hover", "pressed"]:
			_leave.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
		_footer.add_child(_leave)
	if _submitted:
		_disable_actions()


func is_result_page() -> bool:
	return not _result_key.is_empty()


func _ink_button(btn: Button, primary: bool, number := 0, cost := "") -> void:
	var inset := 42 if number > 0 else 14
	for mode in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(6)
		if UiScale.high_contrast:
			box.set_border_width_all(1)
			box.border_color = Color.BLACK
		box.content_margin_left = inset
		box.content_margin_right = 14
		box.content_margin_top = 10
		box.content_margin_bottom = 10 + (UiScale.ui() + 6 if not cost.is_empty() else 0)
		box.bg_color = Palette.accent() if primary else (Color.WHITE if UiScale.high_contrast else Palette.PANEL_DEEP)
		if mode == "hover" or mode == "pressed":
			box.bg_color = Palette.LAPIS_DARK if primary else Palette.PANEL_SUNK
		if mode == "focus":
			box.draw_center = false
			box.set_border_width_all(2)
			box.border_color = OCHRE if primary else Palette.accent()
		if mode == "disabled":
			box.bg_color = Palette.panel()
		if not primary and not UiScale.high_contrast and mode == "normal":
			box.bg_color = Color("ccae76", 0.15)
			box.border_width_bottom = 1
			box.border_color = Color(Palette.EDGE, 0.30)
		btn.add_theme_stylebox_override(mode, box)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(key, Color.WHITE if primary else Palette.ink())
	btn.add_theme_font_size_override("font_size", UiScale.ui() + 1)
	if number > 0:
		var numeral := Panels.label(str(number), UiScale.ui(), Palette.ink_faint() if btn.disabled else Palette.accent())
		numeral.mouse_filter = Control.MOUSE_FILTER_IGNORE
		numeral.position = Vector2(15, 10)
		btn.add_child(numeral)
	if not cost.is_empty():
		var note := Panels.label(cost, UiScale.ui() - 2, OCHRE)
		note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		note.offset_top = -UiScale.ui() - 13
		note.offset_left = inset
		note.offset_bottom = -7
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_child(note)


func shortcut(key: Key) -> bool:
	if key in [KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]:
		var page := int(_scroll.size.y * 0.85)
		if key == KEY_HOME or key == KEY_END:
			_scroll.scroll_vertical = 0 if key == KEY_HOME else int(_scroll.get_v_scroll_bar().max_value)
		else:
			_scroll.scroll_vertical += page if key == KEY_PAGEDOWN else -page
		return true
	if key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and is_result_page():
		request_dismiss()
		return true
	var slot := int(key) - KEY_1
	if slot < 0 or slot >= mini(_numbers.size(), 9):
		return false
	var b := _numbers[slot]
	if not b.disabled:
		_submit_choice(int(b.get_meta("choice_index")), _generation)
	return true


func set_chain_context(text: String) -> void:
	_chain_context = text


func _disable_actions() -> void:
	for child in _choices.get_children():
		if child is BaseButton:
			child.disabled = true
	_leave.disabled = true


func _make_choice(s: Dictionary, index: int) -> Button:
	var label := I18n.t(s["choice"].get("label", ""))
	# Local stories use a shared suffix to state their mechanical reward.
	# The action and any agreed price stay visible, the outcome waits.
	for suffix in [" · 声望 +1", " · Standing +1"]:
		label = label.trim_suffix(suffix)
	if s.choice.has("offer"):
		var offer: Dictionary = s.choice.offer
		label += "\n" + I18n.t("ui.market.story_space") % offer.bulk
		if offer.ask:
			label += " · " + I18n.t("ui.market.story_ask") % Panels.money(offer.ask)
		if offer.bid:
			label += " · " + I18n.t("ui.market.story_bid") % Panels.money(offer.bid)
	var btn := Panels.styled_button(label, Callable())
	if s.choice.has("fee") and s.choice.fee > 0:
		btn.text += I18n.t("trade.fee") % Panels.money(s.choice.fee)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.set_meta("choice_index", index)
	btn.disabled = not s["enabled"]
	if btn.disabled:
		var why: Array[String] = []
		for reason in s["reasons"]:
			why.append(I18n.fmt(String(reason)))
		var joined := I18n.list(PackedStringArray(why))
		btn.text += I18n.gap() + I18n.t("ui.why_fmt") % joined
		btn.tooltip_text = joined
	else:
		var token := _generation
		btn.pressed.connect(func(): _submit_choice(index, token))
	return btn


## Only immediate, unconditional costs are shown. Branch outcomes and gains
## remain discoveries; a player should still know the silver and days they
## commit before pressing a choice.
func _choice_cost_hint(choice: Dictionary) -> String:
	var coins_spent := 0
	var days := 0
	for effect in choice.get("effects", []):
		if effect.has("when") or float(effect.get("chance", 1.0)) < 1.0:
			continue
		match String(effect.get("op", "")):
			"coins": coins_spent += maxi(0, -int(effect.get("value", 0)))
			"days": days += maxi(0, int(effect.get("value", 0)))
	var parts: Array[String] = []
	if coins_spent > 0:
		parts.append(I18n.t("ui.choice.cost_coins") % Panels.money(coins_spent))
	if days > 0:
		parts.append(I18n.t("ui.choice.cost_one_day") if days == 1 else I18n.t("ui.choice.cost_days") % days)
	if parts.is_empty():
		return ""
	return I18n.t("ui.choice.cost_hint") % I18n.list(PackedStringArray(parts))


func _lock_page(token: int) -> bool:
	if token != _generation or _submitted or not is_visible_in_tree():
		return false
	_submitted = true
	_disable_actions()
	return true


func _submit_choice(index: int, token: int) -> void:
	if _lock_page(token):
		choice_taken.emit(index)


func _dismiss_page(token: int) -> void:
	if _lock_page(token):
		dismissed.emit()


func request_dismiss() -> void:
	_dismiss_page(_generation)


func animate_choices() -> void:
	if _turn != null:
		_turn.kill()
	_body.modulate.a = 1.0
	_choices.modulate.a = 1.0
	if Motion.reduce_motion:
		return
	# The page stays still. Ink deepens before the actions come into focus.
	# Nothing waits for a timer to become selectable.
	_turn = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	_turn.tween_property(_body, "modulate:a", 1.0, Motion.dur(0.23)).from(0.24)
	Motion.stagger_in(_choices.get_children(), 0.045, 0.20)


## The illustration shares the dialog scrim. Narrow windows keep the same
## texture in the header so neither the buttons nor the text get squeezed.
func setup_illustration(layer: Control) -> void:
	_folio = PanelContainer.new()
	_folio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := StyleBoxFlat.new()
	mat.bg_color = PAPER
	mat.set_content_margin_all(7)
	mat.set_border_width_all(1)
	mat.border_color = OCHRE
	mat.shadow_color = Color(0.05, 0.03, 0.0, 0.38)
	mat.shadow_size = 12
	mat.shadow_offset = Vector2(0, 5)
	_folio.add_theme_stylebox_override("panel", mat)
	_illustration = TextureRect.new()
	_illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_folio.add_child(_illustration)
	_actor = Cast.new()
	_illustration.add_child(_actor)
	_inline_actor = Cast.new()
	_portrait.add_child(_inline_actor)
	_folio.hide()
	layer.add_child(_folio)


func _fit_illustration(vp: Vector2, left_edge: float) -> void:
	if not _folio:
		return
	var side := floorf(minf(minf(left_edge - 54, vp.y - 96), 448))
	if comparison.visible:
		# The investigation takes the place of the large portrait. On small
		# screens it flows with the story instead of covering its actions.
		var inline := side < 250 or vp.y < 570 or (side < 318 and UiScale.body() > 18)
		var host := _page if inline else _folio.get_parent()
		var width := minf(300, vp.x - 130) if inline else minf(side, vp.y - 235)
		comparison.board.custom_minimum_size = Vector2.ONE * (width - 20)
		if comparison.get_parent() != host:
			comparison.reparent(host, false)
			if inline:
				_page.move_child(comparison, _body.get_index()+1)
		if not inline:
			comparison.size = Vector2(width, comparison.get_combined_minimum_size().y)
			# Anchor the image during a drag even as the caption wraps.
			comparison.position = Vector2((left_edge-width)*.5, maxf(12, floorf((vp.y-width-128)*.5)))
	var large := not comparison.visible and _portrait.texture is AtlasTexture and side >= 168 \
		and str(_event.get("id", "")).begins_with("ev-voyage-")
	_portrait.visible = _portrait.texture != null and not large
	_folio.visible = large
	_illustration.texture = _portrait.texture if large else null
	_actor.bind(_illustration)
	_inline_actor.bind(_portrait)
	_folio.self_modulate.a = 0.0 if _actor.visible else 1.0
	if large:
		_folio.size = Vector2.ONE * side
		_folio.position = Vector2(left_edge - side - 26, floorf((vp.y - side) * 0.5))


func _fit_scroll() -> void:
	if _root == null:
		return
	var vp := get_viewport_rect().size
	var compact := vp.y < 700 or vp.x < 920
	# Keep both alternatives in sight while reading a longer scene. Small
	# windows and large type can still scroll the entire page as one unit.
	var personal := _event.has("personal") or _work_box.visible
	var pin := personal and not is_result_page() and vp.y >= 600 and vp.x >= 900 and UiScale.body() <= 21
	if pin and _choices.get_parent() == _page:
		_choices.reparent(_root, false)
		_root.move_child(_choices, _footer.get_index())
	elif not pin and _choices.get_parent() == _root:
		_choices.reparent(_page, false)
	# Keep the optional action beside the decisions. Longer follow-up prose
	# belongs in the scrollable page, even if the choices remain pinned.
	var pin_work: bool = pin and _work_box.visible and not work_page.get("done", false)
	if pin_work and _work_box.get_parent() == _page:
		_work_box.reparent(_root, false)
		_root.move_child(_work_box, _choices.get_index())
	elif not pin_work and _work_box.get_parent() == _root:
		_work_box.reparent(_page, false)
		_page.move_child(_work_box, _body.get_index() + 1)
	var width := minf(vp.x - 36, clampf(vp.x * (0.53 if personal else 0.49), 560, 780) + (UiScale.body() - 17) * 12)
	var centre := get_parent() as CenterContainer
	if centre != null:
		centre.anchor_left = maxf(0.0, 1.0 - (width + 2 * clampf(vp.x * 0.055, 20, 104)) / vp.x)
		_fit_illustration(vp, (vp.x * (1.0 + centre.anchor_left) - width) * 0.5)
	var height := vp.y - 42
	_root.add_theme_constant_override("separation", 7 if compact else 12)
	if _portrait.texture is AtlasTexture:
		_portrait.custom_minimum_size = Vector2.ONE * (96 if compact else 144)
	else:
		_portrait.custom_minimum_size = Vector2(50, 64) if compact else Vector2(66, 84)
	_keyboard_hint.visible = vp.x >= 780 and not _numbers.is_empty()
	custom_minimum_size.x = width
	var padding := get_theme_stylebox("panel").get_minimum_size().y
	var fixed := _root.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var available := maxf(64, height - padding - fixed)
	_keyboard_hint.text = I18n.t("first.scroll" if personal and _page.get_combined_minimum_size().y > available else "ui.story.keys")
	_scroll.custom_minimum_size.y = minf(available, _page.get_combined_minimum_size().y + 4)
	custom_minimum_size.y = minf(height, maxf(300, _root.get_combined_minimum_size().y + padding))
	size = custom_minimum_size


## Editorial provenance for inspection outside the scene.
func _origin_note(ev: Dictionary) -> String:
	var lore: Dictionary = ev.get("lore", {})
	var ref: Dictionary = lore.get("ref", {})
	var book := String(ref.get("book", ""))
	if book.is_empty() or lore.get("origin") == "authored":
		return I18n.t("ui.source_authored")
	if not lore.get("reviewed", false):
		return I18n.t("ui.source_lead")
	var chapter := String(ref.get("chapterId", ""))
	var credit := I18n.t("source.book." + book)
	return "%s · %s %s" % [I18n.t("ui.source_hybrid"), credit, chapter]


## A wall of unbroken prose is hard to track however wide the column, and the
## entry chapters in the tables are written as one long paragraph. When a body
## has no blank-line breaks and runs long, split it at sentence ends so each
## paragraph stays within a comfortable reading length.
static func _auto_paragraphs(text: String, max_chars: int = 120) -> String:
	if not text.contains("\n") and text.length() > 46 and text.contains("。“"):
		text = text.replace("。“", "。\n\n“")
	if text.is_empty() or text.contains("\n\n") or text.length() <= max_chars:
		return text
	var out := ""
	var buf := ""
	var ends := "。！？；.!?;"
	for i in text.length():
		var ch := text[i]
		buf += ch
		if ends.contains(ch) and buf.length() >= max_chars:
			if i + 1 < text.length() and "”’」』".contains(text[i + 1]):
				continue
			if ch == "." and i + 1 < text.length() and text[i + 1].is_valid_int():
				continue
			out += buf.strip_edges() + "\n\n"
			buf = ""
		elif "”’」』".contains(ch) and buf.length() >= max_chars and i > 0 and ends.contains(text[i - 1]):
			out += buf.strip_edges() + "\n\n"
			buf = ""
	out += buf
	return out.strip_edges()


func refresh_work() -> void:
	for node in _work_box.get_children():
		_work_box.remove_child(node)
		node.queue_free()
	_work_box.visible = not is_result_page() and not work_page.is_empty() and work_page.id == _event.get("id")
	if not _work_box.visible:
		return
	var note := "ui.field." + str(work_page.note)
	var key := str(work_page.prefix) + "open" if work_page.first else note + ".action"
	if work_page.done:
		var copy := I18n.t("ui.notebook.saved") % I18n.t(note + ".title")
		if not work_page.first:
			copy = I18n.t(note + ".body") + "\n" + copy
			if not work_page.get("local", false):
				copy += " · " + I18n.t("work.standing")
			copy += "\n" + I18n.t("visit.after") % I18n.t("visit."+work_page.line+".title")
		var line := Panels.label(copy, UiScale.body(), Palette.accent())
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_work_box.add_child(line)
		return
	var token := _generation
	var id := str(work_page.id)
	var action := Panels.primary_button(I18n.t(key), Callable())
	action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action.set_meta("scene_work", id)
	action.pressed.connect(func():
		if token == _generation and action.is_visible_in_tree() and not _submitted:
			work_requested.emit(id))
	_work_box.add_child(action)


func reveal_response() -> void:
	_fit_scroll()
	if _work_box.visible and work_page.get("done", false) and not work_page.first:
		_scroll.ensure_control_visible.call_deferred(_work_box)


func _reading_options(is_result: bool) -> void:
	for child in _tools.get_children():
		_tools.remove_child(child)
		child.queue_free()
	_tools.visible = false
	if is_result:
		return
	var can_join := false
	for choice in _event.get("choices", []):
		for effect in choice.get("effects", []):
			if effect.op == "queue_event" and not choice.get("resultText", "").is_empty():
				can_join = true
	var id := str(_event.get("id", ""))
	if I18n.has("ui.story.gist." + id):
		var options := HFlowContainer.new()
		_tools.add_child(options)
		var hint := Panels.label("", UiScale.body(), Palette.ink())
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.hide()
		_tools.add_child(hint)
		for method in ["gist", "ask", "companion"]:
			if method == "companion" and not companion_present:
				continue
			var key := "ui.story." + str(method)
			var option := Panels.styled_button(I18n.t(key), func():
				hint.text = I18n.t(key + "." + id)
				hint.show())
			option.set_meta("interpret", method)
			options.add_child(option)
	if can_join:
		var join := CheckBox.new()
		for color in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			join.add_theme_color_override(color, Palette.ink())
		join.add_theme_font_size_override("font_size", UiScale.ui())
		join.text = I18n.t("ui.story.join")
		join.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		join.button_pressed = join_results
		join.toggled.connect(func(active: bool):
			join_results = active
			reading_changed.emit(active))
		_tools.add_child(join)
	_tools.visible = _tools.get_child_count() > 0
