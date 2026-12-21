class_name Palette
extends RefCounted

## Cleveland Museum of Art, Tabriz, 1330–35. Sample locations and adaptations
## for legibility are recorded in docs/UI_REVISION_2026-12-21.md.
const LAPIS := Color("40516b")       # 1943.658.b, robe
const LAPIS_DARK := Color("293546")
const VERMILION := Color("a24840")   # 1943.658.b, dragon
const GOLD := Color("c6a16d")        # 1943.658.b, halo
const EDGE := Color("8e7555")        # 1943.658.b, armour
const INK := Color("2b2524")
const INK_SOFT := Color("464240")    # 1959.330.b, throne
const INK_FAINT := Color("675c55")
const PANEL := Color("f3ebdc")
const PANEL_DEEP := Color("eae0cd")
const PANEL_SUNK := Color("e2cfaa")
const HAIRLINE := Color("bbaa90")
const RED := Color("8b3932")
const BLUE := Color("40536f")        # 1959.330.b, robe

## High-contrast mode: near-black on near-white, for readers who need it.
const HC_INK   := Color("000000")
const HC_PANEL := Color("ffffff")

const FOCUS := LAPIS

## Button visual states. Previously `pressed` was handed the identical stylebox
## as `hover`, so a click produced no change on screen at all — on a game where
## one choice can cost forty days, the press deserves to be felt. Each state now
## differs in a way that survives greyscale as well as colour.
enum State { NORMAL, HOVER, PRESSED, FOCUS_RING }


static func ink() -> Color:
	return HC_INK if UiScale.high_contrast else INK


static func ink_soft() -> Color:
	return HC_INK if UiScale.high_contrast else INK_SOFT


## Captions and provenance lines. Under high contrast this collapses to plain
## ink rather than staying faint — a reader who needs high contrast is exactly
## the reader who cannot make out 4.6:1 grey.
static func ink_faint() -> Color:
	return HC_INK if UiScale.high_contrast else INK_FAINT


static func panel() -> Color:
	return HC_PANEL if UiScale.high_contrast else PANEL


static func edge() -> Color:
	return HC_INK if UiScale.high_contrast else EDGE


## Gains blue, losses red — but under high contrast both fall back to ink.
## Colour never carries the meaning on its own here; it only reinforces a sign
## (+ / −) that is already written out.
static func gain() -> Color:
	return HC_INK if UiScale.high_contrast else BLUE


static func loss() -> Color:
	return HC_INK if UiScale.high_contrast else RED


static func accent() -> Color:
	return HC_INK if UiScale.high_contrast else LAPIS


## Modal scrim. Darker under high contrast so the panel edge still reads
## against whatever illustration happens to sit behind it.
static func scrim_color() -> Color:
	return Color(0, 0, 0, 0.68) if UiScale.high_contrast else Color(0.095, 0.069, 0.055, 0.44)


## A filled, bordered panel style. Text must never sit straight on the map.
static func panel_style(deep: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = HC_PANEL if UiScale.high_contrast else (PANEL_DEEP if deep else PANEL)
	s.border_color = HC_INK if UiScale.high_contrast else HAIRLINE
	s.set_border_width_all(Metrics.BORDER_HC if UiScale.high_contrast else Metrics.BORDER)
	s.set_corner_radius_all(5)
	# Padding scales with the type. Fixed 12/8 padding around 26 pt text is the
	# difference between a panel and a box with words crammed into its border.
	var pad_x := Metrics.md() + Metrics.xs()
	var pad_y := Metrics.sm() + 2
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


## An inset plate — used for read-only value fields inside a panel, so a number
## you cannot edit does not look like a button you failed to click.
static func inset_style() -> StyleBoxFlat:
	var s := panel_style()
	s.bg_color = HC_PANEL if UiScale.high_contrast else PANEL_SUNK
	return s


static func button_style(state: int = State.NORMAL, primary := false, light := false) -> StyleBoxFlat:
	var s := panel_style(state == State.HOVER or state == State.PRESSED)
	s.set_corner_radius_all(3 if light else 6)
	if not UiScale.high_contrast and state == State.NORMAL:
		s.bg_color = Color("fcf7ea", 0.54)
	var pad_y := Metrics.sm() + 1
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	if light:
		s.set_border_width_all(0)
		s.border_width_bottom = 1
		s.draw_center = state != State.NORMAL
	match state:
		State.HOVER:
			s.border_color = HC_INK if UiScale.high_contrast else LAPIS
			s.set_border_width_all(1)
		State.PRESSED:
			s.bg_color = HC_PANEL if UiScale.high_contrast else PANEL_SUNK
			s.border_color = HC_INK if UiScale.high_contrast else LAPIS
			s.set_border_width_all(1)
			# Shift the label down a pixel so the press is felt, not just seen.
			s.content_margin_top = pad_y + 1
			s.content_margin_bottom = maxi(pad_y - 1, 1)
		State.FOCUS_RING:
			s.border_color = HC_INK if UiScale.high_contrast else FOCUS
			s.set_border_width_all(2)
			s.draw_center = false
			if primary:
				s.border_color = Color.WHITE
				s.set_expand_margin_all(-3)
	if primary and state != State.FOCUS_RING:
		s.bg_color = HC_INK if UiScale.high_contrast else LAPIS
		if not UiScale.high_contrast and state == State.HOVER:
			s.bg_color = Color("465790")
		elif state == State.PRESSED:
			s.bg_color = LAPIS_DARK
		s.border_color = HC_INK if UiScale.high_contrast else EDGE
		if not UiScale.high_contrast:
			s.shadow_size = 3 if state != State.PRESSED else 0
			s.shadow_offset = Vector2(0, 2)
			s.shadow_color = Color("402614", 0.24)
	return s
