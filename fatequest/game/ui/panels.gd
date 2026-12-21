class_name Panels
extends RefCounted
const FolioMotion := preload("res://game/fx/folio_motion.gd")

## Shared UI furniture: buttons, labels, rules, and the overlay shell.
##
## Overlays are built here rather than as scenes so they can be raised from
## anywhere — the city interior covers the whole screen, so a panel that only
## existed on the map screen would be unreachable exactly where the player
## wants it.
##
## Every button in the game is now dressed by `style_button` below. That code
## used to be copied into five files, which is why the states drifted: some
## call sites set three, some set two, and the map's own control bar dropped
## its hover style entirely whenever the font size changed. One function means
## a button cannot end up half-styled.

## Applies the full state set to a button — normal / hover / pressed / focus /
## disabled — plus a pointer cursor and a keyboard-reachable focus ring.
##
## `focusable` defaults to true because the whole game was FOCUS_NONE: Tab did
## nothing, arrow keys did nothing, and the game could not be played without a
## mouse. Only decorative controls (a portrait you click) should opt out.
static func style_button(b: Button, focusable: bool = true) -> Button:
	b.focus_mode = Control.FOCUS_ALL if focusable else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", UiScale.ui())
	var primary := bool(b.get_meta("primary_action", false))
	var light := bool(b.get_meta("index_row", false))
	var selected := bool(b.get_meta("selected_tab", false))
	var normal := Palette.button_style(Palette.State.NORMAL, primary, light)
	if selected:
		normal.draw_center = true
		normal.bg_color = Palette.HC_PANEL if UiScale.high_contrast else Palette.PANEL_SUNK
		normal.border_width_left = 4
		normal.border_color = Palette.accent()
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", Palette.button_style(Palette.State.HOVER, primary, light))
	b.add_theme_stylebox_override("pressed", Palette.button_style(Palette.State.PRESSED, primary, light))
	b.add_theme_stylebox_override("focus", Palette.button_style(Palette.State.FOCUS_RING, primary))
	var disabled := Palette.button_style(Palette.State.NORMAL, false, light)
	disabled.bg_color = Palette.panel() if UiScale.high_contrast else Color("ebe8e3")
	b.add_theme_stylebox_override("disabled", disabled)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(color, Color.WHITE if primary else Palette.ink())
	b.add_theme_color_override("font_disabled_color", Palette.ink_faint())
	# A control smaller than a fingertip is a control the player misses.
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, Metrics.tap_target())
	if b.has_node("NewCityBadge"):
		_fit_button_badge(b)
	Motion.button_feedback(b)
	if b.has_meta("manuscript"):
		preload("res://game/minigames/atelier.gd").dress(b)
	return b


## Currency stays exact at the point of choice: 350 fen is 3.5 silver, not 3.
static func money(fen: int) -> String:
	var amount := absi(fen)
	var whole := amount / Market.FEN
	var cents := amount % Market.FEN
	var sign_prefix := "-" if fen < 0 else ""
	if cents == 0:
		return "%s%d" % [sign_prefix, whole]
	return ("%s%d.%02d" % [sign_prefix, whole, cents]).trim_suffix("0")


static func explain_reason(reason: String) -> String:
	if reason.begins_with("travel.cannot_afford:"):
		return I18n.t("ui.route.need_fare") % money(int(reason.get_slice(":", 1)))
	return I18n.fmt(reason)


static func styled_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## The one action a panel exists to offer — buy, hire, depart, stop writing.
static func primary_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.set_meta("primary_action", true)
	if cb.is_valid():
		b.pressed.connect(cb)
	return style_button(b)


static func index_row(b: Button) -> Button:
	b.set_meta("index_row", true)
	return style_button(b)


## The two faces share an em square and baseline across scripts. The writing
## system can change in the middle of a name without changing the font run.
const QUILL := preload("res://assets/fonts/FarRoadsQuill.ttf")
const JOURNAL := preload("res://assets/fonts/FarRoadsJournal.ttf")
static var _paint: ShaderMaterial


static func title_font() -> Font:
	return QUILL



static func soften(scene: TextureRect) -> void:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://game/shaders/paint.gdshader")
	scene.material = _paint


static func label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	if size == UiScale.title():
		l.add_theme_font_override("font", title_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.set_meta("font_role", "title" if size == UiScale.title() else "body" if size == UiScale.body() else "ui")
	return l


static func translated_label(key: String, font_size: int, color: Color) -> Label:
	var result := label(I18n.t(key), font_size, color)
	result.set_meta("i18n_key", key)
	return result


static func translated_button(key: String, callback: Callable) -> Button:
	var result := styled_button(I18n.t(key), callback)
	result.set_meta("i18n_key", key)
	return result


## Reading furniture is passive: ornaments never consume pointer events.
const Art := preload("res://game/ui/illumination.gd")
const PAPER := preload("res://assets/folio/leaf.png")


static func card_style(kind: String = "story") -> StyleBox:
	if UiScale.high_contrast:
		return Palette.panel_style()
	var paper := StyleBoxTexture.new()
	paper.texture = PAPER
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		paper.set_texture_margin(side, 31)
		paper.set_expand_margin(side, 13)
	paper.content_margin_left = Metrics.lg() + (5 if kind == "book" else 2)
	paper.content_margin_right = Metrics.lg() + 2
	paper.content_margin_top = Metrics.md() + 4
	paper.content_margin_bottom = Metrics.md() + 4
	return paper


static func reading_style() -> StyleBox:
	var s := card_style("story")
	s.content_margin_left = Metrics.xl()
	s.content_margin_right = Metrics.xl()
	s.content_margin_top = Metrics.lg()
	s.content_margin_bottom = Metrics.lg()
	return s


static func apply_card(panel: Control, kind: String) -> void:
	panel.set_meta("card_kind", kind)
	panel.add_theme_stylebox_override("panel", card_style(kind))
	decorate(panel, kind)


static func decorate(panel: Control, kind: String = "story") -> void:
	panel.set_meta("card_kind", kind)
	if panel.has_node("ReadingOrnament"):
		panel.get_node("ReadingOrnament").kind = kind
		panel.get_node("ReadingOrnament").queue_redraw()
		return
	var ornament := ReadingOrnament.new()
	ornament.kind = kind
	ornament.name = "ReadingOrnament"
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(ornament)
	panel.move_child(ornament, 0)


class ReadingOrnament extends Control:
	var kind := "story"
	var gutter := 0.0
	func _ready() -> void:
		add_to_group(&"illuminations")
		resized.connect(queue_redraw)

	func _draw() -> void:
		if UiScale.high_contrast:
			return
		var rect := Rect2(-position, get_parent().size).grow(-5)
		if kind == "cover":
			Art.spread(self, gutter)
			rect = Rect2(Vector2(gutter, 0), size - Vector2(gutter, 0)).grow(-12)
			draw_rect(rect.grow(-4), Palette.GOLD, false, 1, true)
			draw_rect(rect.grow(4), Palette.LAPIS, false, 3, true)
			for edge in [rect.position.y, rect.end.y]:
				var midpoint := Vector2(rect.get_center().x, edge)
				for side in [-1, 1]:
					for n in 5:
						var x: int = side * (25 + n * 10)
						draw_circle(midpoint + Vector2(x, 0), 1.5, Palette.GOLD)

		if rect.size.x < 60 or rect.size.y < 32:
			return
		var line := Color(Palette.EDGE, 0.56)
		var id := Art.region(self)
		var ink := Art.pigment(id)
		if kind == "book" and get_parent().get_meta("local_index", false):
			Art.margin(self, rect, id)
		draw_rect(rect, line, false, 1, true)
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var d: Vector2 = Vector2.ONE - corner * 2
			var at: Vector2 = rect.position + corner * rect.size
			draw_set_transform(at, 0, d)
			draw_polyline(PackedVector2Array([Vector2(0, 24), Vector2(0, 0), Vector2(24, 0)]), ink, 1.5, true)
			draw_polyline(PackedVector2Array([Vector2(0, 13), Vector2(9, 4), Vector2(4, 4), Vector2(4, 9), Vector2(13, 0)]), Palette.EDGE, 1, true)
			if kind == "cover":
				Art.flower(self, Vector2(16, 16), id, 1.2)
				if corner.y == 0:
					var branch := Rect2(28, 7, 78, 58) if I18n.lang() == "zh" else Rect2(28, 5, 44, 29)
					Art.place(self, Art.BOUGH, branch, 0.78)
				else:
					Art.place(self, Art.LOTUS, Rect2(36, 6, 52, 36), 0.78)
			elif Art.REGIONS.has(id):
				Art.flower(self, Vector2(6, 6), id, 0.76)
			if kind in ["atlas", "cover"]:
				draw_arc(Vector2.ZERO, 17, 0, PI / 2, 18, line, 1, true)
		draw_set_transform(Vector2.ZERO)
		var a := rect.position
		var b := rect.end
		if kind == "ledger":
			draw_line(a + Vector2(6, 16), Vector2(a.x + 6, b.y - 16), Color(Palette.VERMILION, 0.65), 1, true)
			for y in range(24, int(rect.size.y) - 16, 20):
				draw_line(a + Vector2(0, y), a + Vector2(6, y), line, 1, true)
		elif kind == "book" and not get_parent().get_meta("local_index", false):
			for x in [5, 8]:
				draw_line(a + Vector2(x, 16), Vector2(a.x + x, b.y - 16), line, 1, true)
		elif kind == "notice":
			draw_dashed_line(a + Vector2(28, 3), Vector2(b.x - 28, a.y + 3), line, 1, 4)
		if rect.size.y > 100:
			var mid := Vector2(rect.get_center().x, a.y)
			if Art.REGIONS.has(id):
				for side in [-1, 1]:
					draw_line(mid + Vector2(side * 18, 0), mid + Vector2(side * 63, 0), ink, 2, true)
					draw_circle(mid + Vector2(side * 65, 0), 2.2, Palette.GOLD)
			for i in range(-1, 2):
				var centre := mid + Vector2(i * 11, 0)
				var r := 4 if i == 0 else 2
				draw_colored_polygon(PackedVector2Array([centre + Vector2.UP*r, centre + Vector2.RIGHT*r,
					centre + Vector2.DOWN*r, centre + Vector2.LEFT*r]), Palette.VERMILION if i == 0 else Palette.GOLD)


## Small ink drawings for goods that previously shared one generic basket.
class GoodsMark extends Control:
	var kind: String

	func _draw() -> void:
		var unit := minf(size.x, size.y) / 48
		draw_set_transform(size * 0.5, 0, Vector2.ONE * unit)
		var ink := Palette.ink()
		var blue := Palette.accent()
		var gold := Palette.GOLD
		var red := Palette.VERMILION
		match kind:
			"glass-lamps":
				for side: int in [-1, 1]:
					draw_line(Vector2(0, -21), Vector2(15 * side, 3), Palette.edge(), 1.5, true)
				var bowl := PackedVector2Array([Vector2(-10,-11), Vector2(10,-11), Vector2(7,-4),
					Vector2(15,3), Vector2(11,11), Vector2(4,14), Vector2(8,18), Vector2(-8,18),
					Vector2(-4,14), Vector2(-11,11), Vector2(-15,3), Vector2(-7,-4), Vector2(-10,-11)])
				draw_colored_polygon(bowl, blue)
				draw_polyline(bowl, ink, 1.4, true)
				for y in [-9, -3, 10, 16]:
					draw_line(Vector2(-6,y), Vector2(6,y), gold, 2, true)
				for x in [-8, 0, 8]:
					draw_circle(Vector2(x,4), 2.5, gold)
			"rosewater":
				draw_rect(Rect2(-3,-17,6,19), gold)
				draw_rect(Rect2(-5,-20,10,5), blue)
				draw_circle(Vector2(0,6), 13, blue)
				draw_arc(Vector2(0,6), 11, 0, TAU, 36, gold, 1.5, true)
				for i in 6:
					draw_circle(Vector2(0,6) + Vector2.from_angle(i * TAU / 6) * 5, 3.5, Color("f1c7b0"))
				draw_circle(Vector2(0,6), 3, red)
			"myrrh":
				for at in [Vector2(-4,-8), Vector2(6,-4), Vector2(-11,0), Vector2(0,2), Vector2(11,2)]:
					draw_circle(at, 6, ink)
					draw_circle(at, 5, red)
					draw_circle(at - Vector2(2,2), 2, gold)
				draw_colored_polygon(PackedVector2Array([Vector2(-19,4), Vector2(19,4), Vector2(9,17), Vector2(-9,17)]), blue)
				draw_line(Vector2(-19,4), Vector2(19,4), gold, 3, true)
				draw_line(Vector2(-10,14), Vector2(10,14), gold, 2, true)
			"it-letter-of-introduction":
				draw_rect(Rect2(-20,-14,40,28), Color("ede0bc"))
				draw_rect(Rect2(-20,-14,40,28), ink, false, 2)
				draw_polyline(PackedVector2Array([Vector2(-20,-14), Vector2(0,2), Vector2(20,-14)]), ink, 2, true)
				draw_circle(Vector2.ZERO, 6, red)
				draw_circle(Vector2.ZERO, 3, gold)


static func goods_mark(id: String, icon: Texture2D, title: String, extent: float) -> Control:
	var result: Control
	if not icon is AtlasTexture and id in ["glass-lamps", "rosewater", "myrrh", "it-letter-of-introduction"]:
		var mark := GoodsMark.new()
		mark.kind = id
		result = mark
	elif icon == null or icon.resource_path.ends_with("ic-ritual-basket.webp"):
		var stamp := label(title.left(1), mini(int(extent), UiScale.body() + 6), Palette.accent())
		stamp.add_theme_font_override("font", title_font())
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result = stamp
	else:
		var art := TextureRect.new()
		art.texture = icon
		if icon is AtlasTexture:
			art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		result = art
	result.custom_minimum_size = Vector2.ONE * extent
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func badge(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "NewCityBadge"
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := Palette.panel_style()
	style.bg_color = Palette.HC_PANEL if UiScale.high_contrast else Color("f1e3d7")
	style.border_color = Palette.ink() if UiScale.high_contrast else Palette.VERMILION
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", style)
	var text_label := label(text, maxi(12, UiScale.ui() - 2), Palette.ink())
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(text_label)
	return p


static func tag_button(button: Button, text: String) -> void:
	var tag := badge(text)
	button.add_child(tag)
	button.resized.connect(func(): _fit_button_badge(button))
	_fit_button_badge(button)


static func _fit_button_badge(button: Button) -> void:
	var tag := button.get_node("NewCityBadge") as PanelContainer
	tag.size = tag.get_combined_minimum_size()
	tag.position = Vector2(maxf(0, button.size.x - tag.size.x - 10), maxf(0, (button.size.y - tag.size.y) * 0.5))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := button.get_theme_stylebox(state).duplicate() as StyleBox
		box.content_margin_right = tag.size.x + 22
		button.add_theme_stylebox_override(state, box)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, tag.size.y + 12)


static func select_button(button: Button, selected: bool) -> void:
	button.set_meta("selected_tab", selected)
	index_row(button)
	button.set_pressed_no_signal(selected)


static var _reading_tip_claimed := false

## One onboarding hint per installation, consumed only by a visible overflowing reader.
## No repeated percentages or "finished reading" announcements.
static func reading_hint(scroll: ScrollContainer) -> Label:
	scroll.follow_focus = true
	var hint := label("", maxi(12, UiScale.ui() - 3), Palette.ink_faint())
	hint.name = "ReadingProgress"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.hide()
	var update := func():
		if not is_instance_valid(hint) or not scroll.is_inside_tree(): return
		var bar := scroll.get_v_scroll_bar()
		if hint.get_meta("tip_owner", false):
			if bar.value > 0 or not scroll.is_visible_in_tree():
				hint.hide()
				hint.set_meta("tip_owner", false)
			return
		hint.hide()
		if _reading_tip_claimed or not scroll.is_visible_in_tree() or bar.max_value - bar.page < 1: return
		var prefs := ConfigFile.new()
		prefs.load(UiScale.CFG)
		if prefs.get_value("ui", "reading_tip_seen", false):
			_reading_tip_claimed = true
			return
		_reading_tip_claimed = true
		prefs.set_value("ui", "reading_tip_seen", true)
		prefs.save(UiScale.CFG)
		hint.text = I18n.t("ui.reading.once")
		hint.set_meta("tip_owner", true)
		hint.show()
	scroll.get_v_scroll_bar().changed.connect(update)
	scroll.get_v_scroll_bar().value_changed.connect(func(_value): update.call())
	scroll.visibility_changed.connect(update)
	update.call_deferred()
	return hint


static func fit_panel(panel: Control, preferred: Vector2) -> void:
	if not panel.is_inside_tree(): return
	panel.custom_minimum_size = preferred.min(panel.get_viewport_rect().size - Vector2(48, 48))
	panel.size = panel.custom_minimum_size


static func ui_theme() -> Theme:
	var result := Theme.new()
	result.default_font = JOURNAL
	for slot in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		result.set_font(slot, "RichTextLabel", QUILL if slot.begins_with("bold") else JOURNAL)
	result.default_font_size = UiScale.ui()
	var track := StyleBoxFlat.new()
	track.bg_color = Palette.PANEL_DEEP if not UiScale.high_contrast else Color.WHITE
	track.content_margin_left = 4
	track.content_margin_right = 4
	var grabber := track.duplicate() as StyleBoxFlat
	grabber.bg_color = Palette.edge()
	grabber.set_corner_radius_all(4)
	grabber.set_expand_margin(SIDE_LEFT, -2)
	grabber.set_expand_margin(SIDE_RIGHT, -1)
	result.set_stylebox("scroll", "VScrollBar", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		result.set_stylebox(state, "VScrollBar", grabber)
	return result


## A section heading inside a panel. Overlays used to run one flat list of rows
## top to bottom, so "what I am carrying" and "what it is worth here" had the
## same visual weight and the eye had nowhere to rest.
static func heading(text: String) -> Label:
	var h := label(text, UiScale.body() + 1, Palette.accent())
	h.add_theme_font_override("font", title_font())
	return h


## A hairline rule — cheaper than a nested panel for separating groups.
static func rule() -> Control:
	var r := ColorRect.new()
	var c := Palette.edge()
	c.a = 0.45
	r.color = c
	r.custom_minimum_size = Vector2(0, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Elastic gap — pushes whatever follows to the far edge of its box.
static func spring(vertical: bool = false) -> Control:
	var s := Control.new()
	if vertical:
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## A full-screen dim + centred panel. Returns {layer, box, panel, scroll}.
##
## A single scrim and opaque paper keep prose distinct from the scene behind it.
##
## `scrolling` wraps the content box in its own ScrollContainer. It is opt-in,
## not automatic: several callers already nest a scroll of their own around a
## list, and a ScrollContainer inside a ScrollContainer reports zero minimum
## height, which would collapse those lists to nothing. Pass true only for
## panels that are a plain column of rows — the settings panel, whose nine
## buttons run past the bottom of a small window at the HUGE type step.
static func overlay(parent: Node, min_size: Vector2,
		scrolling: bool = false) -> Dictionary:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.visible = false
	parent.add_child(layer)

	# A quiet scrim preserves contrast without adding another illustrated scene.
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Palette.scrim_color()
	# Let outside clicks bubble to the layer's dismiss handler.
	scrim.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(scrim)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(centre)

	var panel := PanelContainer.new()
	# Belt and braces: a Container cannot be shrunk below its content minimum,
	# so the rows themselves must wrap (see _icon_line). Clipping here only
	# guarantees an overgrown panel can never paint past the window edge.
	panel.clip_contents = true
	apply_card(panel, "notice")
	panel.custom_minimum_size = min_size
	centre.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Metrics.md())
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var scroll: ScrollContainer = null
	if scrolling:
		scroll = ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(scroll)
		scroll.add_child(box)
	else:
		panel.add_child(box)

	return {"layer": layer, "box": box, "panel": panel, "scroll": scroll}


## Click-outside-to-close for an overlay built above. Kept out of `overlay()`
## itself so a screen that must not be dismissed by accident — the ending
## confirmation — can decline it.
##
## Before this, an overlay could only be left by finding its own close button,
## and `overlay()` supplied none: anything built on it that forgot to add one
## trapped the player on that panel.
static func make_dismissable(layer: Control, panel: Control, on_close: Callable) -> void:
	FolioMotion.bind(layer)
	layer.gui_input.connect(func(ev: InputEvent) -> void:
		if not _is_outside_click(ev, panel):
			return
		layer.accept_event()
		if on_close.is_valid():
			FolioMotion.dismiss(layer, on_close))


## True when `ev` is a left press that landed on the dim rather than on the
## panel. Split out so the lambda above stays a straight line of statements.
static func _is_outside_click(ev: InputEvent, panel: Control) -> bool:
	if not (ev is InputEventMouseButton):
		return false
	var mb := ev as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return false
	if panel == null or not is_instance_valid(panel):
		return true
	return not panel.get_global_rect().has_point(mb.global_position)


## Escape handling across a stack of overlays. Closes the topmost visible one
## only — pressing Escape with the bag open over the city should close the bag,
## not the city too. Returns true if something was closed.
static func close_topmost(layers: Array, closers: Array) -> bool:
	var i := topmost_index(layers)
	if i < 0:
		return false
	if i < closers.size():
		var cb: Callable = closers[i]
		if cb.is_valid():
			cb.call()
	return true


## Mirrors CanvasLayer, inherited z-index and scene-tree drawing order instead
## of relying on the caller to keep a fixed array in the current visual order.
static func topmost_index(layers: Array) -> int:
	var best := -1
	var best_key: Array = []
	for i in layers.size():
		var item = layers[i]
		if not is_instance_valid(item) or not item is Control:
			continue
		if not item.is_visible_in_tree():
			continue
		var key := _draw_order_key(item)
		if best < 0 or _key_is_above(key, best_key):
			best = i
			best_key = key
	return best


static func _draw_order_key(item: Control) -> Array:
	var canvas_layer := 0
	var effective_z := 0
	var inherit_z := true
	var ancestry: Array = []
	var current: Node = item
	while current != null:
		ancestry.push_front(current.get_index())
		if current is CanvasLayer:
			canvas_layer = current.layer
			break
		if current is CanvasItem and inherit_z:
			effective_z += current.z_index
			inherit_z = current.z_as_relative
		current = current.get_parent()
	return [canvas_layer, effective_z] + ancestry


static func _key_is_above(a: Array, b: Array) -> bool:
	for i in mini(a.size(), b.size()):
		if a[i] != b[i]:
			return a[i] > b[i]
	return a.size() > b.size()


## Re-applies the current palette to every button and panel under `root`.
##
## `_restyle_all` previously walked only the screens that happened to expose a
## `restyle()` method, so the bag, party, ending, settings and hire overlays
## kept their old parchment styling after a switch to high contrast — the
## panels a struggling reader most needs legible were the ones that did not
## change.
##
## Font *sizes* are deliberately left alone here except on buttons: a title set
## at UiScale.title() must not be flattened to UiScale.ui() by a blind sweep.
## Overlay bodies are rebuilt from data each time they open, which is where
## sizes get picked up.
static func restyle_tree(root: Node) -> void:
	if root is Button:
		var b := root as Button
		if b.has_meta("i18n_key"):
			b.text = I18n.t(b.get_meta("i18n_key"))
		# A flat button is deliberately not a plate — the city's site portraits
		# are flat buttons wrapping an illustration, and dressing them in
		# parchment would box every figure in the scene.
		if not b.flat:
			style_button(b, b.focus_mode != Control.FOCUS_NONE)
	elif root is TextureRect and root.get_meta("decorative_panel_art", false):
		(root as TextureRect).visible = not UiScale.high_contrast and root.texture != null
	elif root is PanelContainer:
		if root.has_meta("card_kind"):
			apply_card(root, root.get_meta("card_kind"))
		else:
			root.add_theme_stylebox_override("panel", Palette.panel_style())
	elif root is RichTextLabel:
		(root as RichTextLabel).add_theme_color_override(
			"default_color", Palette.ink())
		root.add_theme_font_size_override("normal_font_size", UiScale.body())
	elif root is Label:
		if root.has_meta("i18n_key"):
			root.text = I18n.t(root.get_meta("i18n_key"))
		root.add_theme_color_override("font_color", Palette.ink())
		var role: String = root.get_meta("font_role", "ui")
		root.add_theme_font_size_override("font_size", UiScale.title() if role == "title" else UiScale.body() if role == "body" else UiScale.ui())
	elif root is ColorRect and (root as ColorRect).custom_minimum_size == Vector2(0, 1):
		var c := Palette.edge()
		c.a = 0.45
		(root as ColorRect).color = c
	for child in root.get_children():
		restyle_tree(child)
