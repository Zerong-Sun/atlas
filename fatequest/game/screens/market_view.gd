extends PanelContainer

## The market. Full-width tabs separate local goods from carried cargo.
##
## The screen's job is to make the ONE question answerable at a glance — is this
## worth carrying? — so every row shows the price, the demand tier and the hold
## cost together. GDD §9.2 makes arbitrage a matter of knowing where demand is,
## and a player who cannot see demand is just guessing.

signal closed()
signal traded()
signal intel_changed()

var db: ContentDb
var market: Market
var state: WorldState
var jdn: int = 0

const Reports = preload("res://game/ui/market_reports.gd")
var _price_good := ""
var _reports := VBoxContainer.new()
const FreightBoard = preload("res://game/ui/freight_board.gd")
var _freight := VBoxContainer.new()
var _departures: Array = []
var _city: Dictionary = {}
const FolioMotion := preload("res://game/fx/folio_motion.gd")
const Item := preload("res://game/screens/market_item.gd")
var _stock_box: GridContainer
var _hold_box: GridContainer
var _switch: Button
var _gallery := false
var _resetting_tab := false
var _expanded := {}
var _anchors := {}
var _purse: Label
var _title: Label
var _description: Label
var _description_scroll: ScrollContainer
var _hold_label: Label
var _layout: VBoxContainer
var _tabs: TabContainer
var _close: Button
var _feedback: Label
var _feedback_key := ""
var _feedback_name_key := ""
var _last_trade_frame := -1
var _refresh_revision := 0
var _armed_good: String = ""   ## gid awaiting the second (confirm) press of Abandon


func setup(p_db: ContentDb, p_market: Market) -> void:
	db = p_db
	market = p_market
	_build()


func _build() -> void:
	Panels.apply_card(self, "ledger")
	_layout = VBoxContainer.new()
	add_child(_layout)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_layout.add_child(head)
	_title = Panels.label("", UiScale.title(), Palette.ink())
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(Panels.Art.emblem(72))
	head.add_child(_title)
	var prefs := ConfigFile.new()
	prefs.load(UiScale.CFG)
	_gallery = bool(prefs.get_value("ui","market_gallery",false))
	_switch = Panels.styled_button("",_toggle_layout)
	_switch.name = "SwitchMarketLayout"
	_switch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_switch)
	_close = Panels.styled_button(I18n.t("ui.leave_market"), func(): closed.emit())
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_close)
	var metrics := HFlowContainer.new()
	metrics.add_theme_constant_override("h_separation", 24)
	_layout.add_child(metrics)
	_purse = Panels.label("", UiScale.hud(), Palette.ink())
	metrics.add_child(_purse)
	_hold_label = Panels.label("", UiScale.hud(), Palette.ink())
	metrics.add_child(_hold_label)
	_description_scroll = ScrollContainer.new()
	_description_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_description_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_layout.add_child(_description_scroll)
	_description = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_description_scroll.add_child(_description)
	_description.minimum_size_changed.connect(_fit_description)
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layout.add_child(_tabs)
	_tabs.add_child(_column(true))
	_tabs.add_child(_column(false))
	var prices := ScrollContainer.new()
	prices.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prices.follow_focus = true
	_reports.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reports.add_theme_constant_override("separation", Metrics.sm())
	prices.add_child(_reports)
	_tabs.add_child(prices)
	var board := ScrollContainer.new()
	board.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	board.follow_focus = true
	_freight.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_freight.add_theme_constant_override("separation", Metrics.sm())
	board.add_child(_freight)
	_tabs.add_child(board)
	_tabs.tab_alignment = TabBar.ALIGNMENT_LEFT
	_tabs.tab_changed.connect(func(index: int):
		_switch.visible = index < 2
		if index == 3 and state != null:
			FreightBoard.show(self)
			return
		if index == 2 and state != null:
			Reports.show(self)
			return
		if not _resetting_tab and is_visible_in_tree():
			FolioMotion.turn(_tabs.get_tab_control(index), "cloth" if index == 1 else "leaf")
			_restore_anchor(_stock_box if index == 0 else _hold_box))
	_layout.add_child(Panels.reading_hint(_stock_box.get_parent()))
	_layout.add_child(Panels.reading_hint(_hold_box.get_parent()))
	_feedback = Panels.label("", UiScale.ui(), Palette.ink_soft())
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_layout.add_child(_feedback)
	restyle()


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()


func _fit_window() -> void:
	if not is_inside_tree():
		return
	var viewport_size := get_viewport_rect().size
	# Keep a heading larger than body text on compact windows, but avoid a
	# multi-line title consuming the entire stock list at the large type step.
	var title_size := mini(UiScale.title(), UiScale.ui() + 6) if viewport_size.x < 760 else UiScale.title()
	_title.add_theme_font_size_override("font_size", title_size)
	# Wrapped titles and the first-use reading hint vary with font metrics.
	# Spend the outer margin and vertical gaps before shrinking the goods list.
	var short_window := viewport_size.y <= 520
	var margin := 16.0 if short_window else 48.0
	_layout.add_theme_constant_override("separation", 5 if short_window else 12)
	custom_minimum_size = Vector2(minf(1020, viewport_size.x - margin), minf(740, viewport_size.y - margin))
	# CenterContainer respects minimum size; reset stale sizes on a smaller window.
	size = custom_minimum_size
	_fit_description.call_deferred()


func _fit_description() -> void:
	if not is_inside_tree() or _description_scroll == null:
		return
	# A long cultural introduction must remain readable without consuming all
	# of the shopping area on a short window or at the largest text size.
	var height := get_viewport_rect().size.y
	var limit := 48.0 if height <= 500 else clampf(height * 0.12, 48, 100)
	_description_scroll.custom_minimum_size.y = minf(_description.get_minimum_size().y, limit)


## OS double-clicks arrive on different frames, so the transaction-frame
## guard alone cannot distinguish them from two intended purchases. Swallow
## the second press only on trade controls; a later ordinary click remains
## immediate, and tabs/scrolling/closing keep their usual behaviour.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventMouseButton:
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT or not mouse.pressed or not mouse.double_click:
		return
	var point := get_canvas_transform().affine_inverse() * mouse.position
	if _trade_control_at(_stock_box, point) or _trade_control_at(_hold_box, point) or _trade_control_at(_freight, point):
		get_viewport().set_input_as_handled()


func _trade_control_at(node: Node, point: Vector2) -> bool:
	if node is Control and not node.is_visible_in_tree():
		return false
	if node is Button and node.has_meta("trade_action"):
		return node.get_global_rect().has_point(point)
	for child in node.get_children():
		if _trade_control_at(child, point):
			return true
	return false


func _column(is_stock: bool) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Stock" if is_stock else "Hold"
	scroll.custom_minimum_size.y = 90
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var box := GridContainer.new()
	scroll.resized.connect(_fit_columns)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("h_separation", 10)
	box.add_theme_constant_override("v_separation", 8)
	scroll.add_child(box)
	if is_stock:
		_stock_box = box
	else:
		_hold_box = box
	return scroll


func _fit_columns() -> void:
	if _stock_box == null or _hold_box == null:
		return
	# Reserve the scrollbar even when a tab is hidden. Otherwise a last row
	# appearing and disappearing can alternate the number of columns.
	var available := _tabs.size.x - 2 * Metrics.sm() - 22
	var columns := clampi(floori((available+10)/(214*Metrics.factor()+10)),1,4)
	var compact := is_inside_tree() and get_viewport_rect().size.y <= 520
	for box in [_stock_box,_hold_box]:
		var count := columns if _gallery and box.get_child_count() > 0 and box.get_child(0) is Item else 1
		if box.columns != count:
			box.columns = count
		if _gallery:
			for item in box.get_children():
				if item is Item:
					item.fit_illustration(compact)


func _remember_anchor(box: GridContainer) -> void:
	if _anchors.has(box):
		return
	var scroll := box.get_parent() as ScrollContainer
	for item in box.get_children():
		if item is Item and item.position.y + item.size.y > scroll.scroll_vertical + 1:
			_anchors[box] = item.get_meta("good_id")
			return


func _restore_anchor(box: GridContainer) -> void:
	if not _anchors.has(box):
		return
	var revision := _refresh_revision
	await get_tree().process_frame
	await get_tree().process_frame
	# A hidden tab gets its new geometry only when selected.
	if revision != _refresh_revision or not box.is_visible_in_tree() or not _anchors.has(box):
		return
	var anchor: String = _anchors[box]
	_anchors.erase(box)
	for item in box.get_children():
		if item.get_meta("good_id", "") == anchor:
			var scroll := box.get_parent() as ScrollContainer
			scroll.scroll_vertical = roundi(item.position.y)
			break


func _toggle_layout() -> void:
	_remember_anchor(_stock_box)
	_remember_anchor(_hold_box)
	_gallery = not _gallery
	FolioMotion.turn(_tabs.get_current_tab_control())
	var prefs := ConfigFile.new()
	prefs.load(UiScale.CFG)
	prefs.set_value("ui", "market_gallery", _gallery)
	prefs.save(UiScale.CFG)
	_relabel()
	refresh()


func _listing(good: Dictionary, title: String, stock: bool) -> Item:
	var key := ("stock/" if stock else "hold/") + String(good.id)
	var item := Item.new(good.id,title,_gallery,_expanded.has(key))
	if _gallery:
		item.inspection_changed.connect(func(open: bool):
			if open:
				_expanded[key] = true
			else:
				_expanded.erase(key))
	return item


func _relabel() -> void:
	var cid := String(_city.get("id", ""))
	# setup/restyle can run before the first market has been opened. Do not
	# ask I18n for invented city..market keys during that unbound state.
	_title.text = I18n.t("ui.market")
	_title.tooltip_text = ""
	_description.text = ""
	if not cid.is_empty():
		var name_key := "city.%s.market.name" % cid
		var desc_key := "city.%s.market.desc" % cid
		var name_s := I18n.t(name_key) if I18n.has(name_key) else name_key
		var desc_s := I18n.t(desc_key) if I18n.has(desc_key) else desc_key
		_title.text = name_s if name_s != name_key else I18n.t("ui.market")
		_title.tooltip_text = desc_s if desc_s != desc_key else ""
		_description.text = desc_s if desc_s != desc_key else ""
	_description_scroll.visible = not _description.text.is_empty()
	_fit_description.call_deferred()
	_close.text = I18n.t("ui.leave_market")
	_switch.text = I18n.t("ui.market.list" if _gallery else "ui.market.gallery")
	_switch.tooltip_text = I18n.t("ui.market.layout") % _switch.text
	_switch.accessibility_name = _switch.tooltip_text
	_tabs.set_tab_title(0, I18n.t("ui.local_goods"))
	_tabs.set_tab_title(1, I18n.t("ui.your_bag"))
	_tabs.set_tab_title(2, I18n.t("ui.intel.tab"))
	_tabs.set_tab_title(3, I18n.t("ui.freight.tab"))
	_tabs.set_tab_tooltip(0, I18n.t("ui.tab.buy"))
	_tabs.set_tab_tooltip(1, I18n.t("ui.tab.sell"))
	var hint := "ui.market.gallery_hint" if _gallery else "ui.intel.help"
	_feedback.text = I18n.t(hint) if _feedback_key.is_empty() else I18n.t(_feedback_key) % I18n.t(_feedback_name_key)


func open(city: Dictionary, p_state: WorldState, p_jdn: int) -> void:
	_price_good = ""
	_city = city
	state = p_state
	jdn = p_jdn
	visible = true
	# A market opening must start from a clean slate: a stale pending order
	# from an earlier screen would otherwise fire on the next press here.
	_pending = []
	_armed_good = ""
	_feedback_key = ""
	_feedback_name_key = ""
	_last_trade_frame = -1
	_expanded.clear()
	_anchors.clear()
	_resetting_tab = true
	var order := Market.Freight.active(state)
	_tabs.current_tab = 3 if order.get("target") == state.city else 0
	_resetting_tab = false
	_relabel()
	refresh()


func refresh() -> void:
	_refresh_revision += 1
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_good := ""
	var focus_action := ""
	if focused != null and is_ancestor_of(focused):
		focus_good = String(focused.get_meta("good_id", ""))
		focus_action = String(focused.get_meta("trade_action", ""))
	_purse.text = I18n.t("ui.market.purse") % Panels.money(state.coins)
	_hold_label.text = I18n.t("ui.market.cargo") % [market.cargo_used(state), state.cargo_slots]

	for c in _stock_box.get_children():
		_stock_box.remove_child(c)
		c.queue_free()
	for c in _hold_box.get_children():
		_hold_box.remove_child(c)
		c.queue_free()

	_departures = market.departures(_city, state, jdn)
	var stock := market.stock(_city)
	stock.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return market.buy_price(a, _city, jdn, state.seed) < market.buy_price(b, _city, jdn, state.seed))
	for good in stock:
		_stock_box.add_child(_stock_row(good))
	if _stock_box.get_child_count() == 0:
		_stock_box.add_child(Panels.label(I18n.t("ui.market.empty"), UiScale.ui(), Palette.ink_soft()))
	for gid in state.goods:
		var g := db.get_record(String(gid))
		if not g.is_empty() and int(state.goods[gid]) > 0:
			_hold_box.add_child(_hold_row(g, int(state.goods[gid])))
	if _hold_box.get_child_count() == 0:
		_hold_box.add_child(Panels.label(I18n.t("ui.market.empty"), UiScale.ui(), Palette.ink_soft()))
	_fit_columns()
	if _tabs.current_tab == 3:
		FreightBoard.show(self)
		return
	if _tabs.current_tab == 2:
		Reports.show(self)
		return
	_restore_anchor(_stock_box if _tabs.current_tab == 0 else _hold_box)
	if not focus_good.is_empty():
		_restore_trade_focus.call_deferred(focus_good, focus_action, _refresh_revision)


func freight_action(row: Dictionary, action: String) -> void:
	if _tabs.current_tab != 3 or state.city != _city.id or jdn != state.jdn:
		return
	var good := db.get_record(row.id)
	if action in ["sign", "express"]:
		var effects := Market.Freight.sign(market, state, row, action == "express")
		if effects.is_empty() or not _begin_trade(good, "ui.freight.signed"):
			return
		_pending = effects
	elif row != Market.Freight.active(state):
		return
	elif action == "deliver" and row.target == state.city:
		_sell(good)
		return
	elif action == "cancel" and _begin_trade(good, "ui.freight.cancelled"):
		_pending = [{"op":"freight", "id":row.id, "value":null, "reason":"cancel-freight"}]
	else:
		return
	traded.emit()


func record_report(action: String, city: String, good: String) -> void:
	if not is_visible_in_tree() or state.city != _city.id or jdn != state.jdn or _tabs.current_tab != 2 or good != _price_good:
		return
	if market.inquire(state, city, good, action):
		_feedback_key = ""
		_feedback.text = I18n.t("ui.intel.saved")
		intel_changed.emit()
		refresh()


## Demand shown as words, not numbers: the player needs to recognise a market,
## not compute one.
func _demand_note(good: Dictionary) -> String:
	if market.local_order(_city) == good.id:
		return I18n.t("ui.market.order")
	match market.demand_tier(good, _city):
		0:
			# A regional price band does not establish that this city makes it.
			if String(_city.get("id", "")) in good.get("origin", []):
				return I18n.t("ui.local_produce")
			return I18n.t("ui.market.regional_supply")
		2: return I18n.t("ui.local_shortage")
	return I18n.t("ui.common_goods")


func _stock_row(good: Dictionary) -> Control:
	var panel := _listing(good,I18n.t(good.name),true)
	var flavor_key := "market.%s.item.%s" % [_city.get("id", ""),good.id]
	if I18n.has(flavor_key):
		panel.note(I18n.t(flavor_key),true)
	elif _gallery and I18n.has("good.%s.desc" % good.id):
		panel.note(I18n.t("good.%s.desc" % good.id),true)

	var check := market.can_buy(good, _city, state, jdn)
	var demand := _demand_note(good)
	var order := market.order_price(_city.id, good.id)
	if order > 0 and not state.once_fired.get("ev-order-" + _city.id, false):
		panel.note(I18n.t("ui.market.contract") % Panels.money(order))
	var sub := "" if _gallery else demand
	var bid := market.sell_price(good, _city, jdn, state.seed)
	sub += I18n.gap() + I18n.t("ui.market.story_bid") % Panels.money(bid)
	var money := Panels.money(check.price)
	var bulk := int(good.get("bulk",1))
	if not _gallery:
		var price := Panels.label(I18n.t("ui.folio.buy") % [money,bulk], UiScale.ui(), Palette.accent())
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price.custom_minimum_size.x = 105 * Metrics.factor()
		panel.actions.add_child(price)
	if check.ok:
		sub += "  " + I18n.t("ui.market.left") % Panels.money(state.coins - int(check.price))
		var buyer := market.best_buyer(good, _city, state, jdn, _departures)
		if not buyer.is_empty():
			sub += "\n" + I18n.t("ui.market.buyer") % [I18n.t(buyer.city),
				Panels.money(buyer.net), Panels.money(buyer.fare), Panels.money(buyer.margin)]
		elif not _departures.is_empty() and _departures.all(func(leg): return leg.fare + check.price > state.coins):
			sub += "\n" + I18n.t("ui.market.reserve")
	panel.note(sub.strip_edges().trim_prefix("·").strip_edges())
	panel.summary(I18n.t("ui.market.buy_sub") % [money,demand,bulk])
	var buy := Panels.styled_button(I18n.t("ui.buy"), Callable())
	buy.custom_minimum_size.x = 76 * Metrics.factor()
	if not check["ok"]:
		buy.disabled = true
		var why: Array[String] = []
		for r in check["reasons"]:
			if String(r).begins_with("trade.cannot_afford:"):
				why.append(I18n.t("ui.market.short") % Panels.money(int(check.price) - state.coins))
			else:
				why.append(I18n.fmt(String(r)))
		buy.tooltip_text = I18n.list(PackedStringArray(why))
		panel.warning(buy.tooltip_text)
	panel.add_action(buy, "buy", _buy.bind(good))
	return panel


func _hold_row(good: Dictionary, count: int) -> Control:
	var title := "%s ×%d" % [I18n.t(good.name),count]
	var basis: Dictionary = state.purchases.get(String(good.get("id", "")), {})
	var granted_here := int(basis.get("granted", {}).get(String(_city.get("id", "")), 0))
	var quote := market.sale_quote(good, _city, jdn, state.seed, basis)
	if granted_here > 0:
		title += " — " + I18n.t("ui.market.local_grant_count") % granted_here
	var panel := _listing(good,title,false)
	if basis.has("freight"):
		if int(basis.freight.due) < jdn:
			panel.note(I18n.t("ui.freight.late"))
		elif quote.delivery:
			panel.note(I18n.t("ui.freight.ready") % Panels.money(quote.top_up))
		else:
			panel.note(FreightBoard.summary(db, basis.freight))
	var summary := I18n.t("ui.market.sell_sub") % [Panels.money(quote.net), _demand_note(good)]
	if quote.blocked:
		summary = I18n.t("ui.market.sell_local_quote") % Panels.money(quote.gross)
	if not _gallery:
		panel.note(summary)
	elif I18n.has("good.%s.desc" % good.id):
		panel.note(I18n.t("good.%s.desc" % good.id),true)
	if not quote.blocked:
		if int(quote.cut) > 0:
			panel.note(I18n.t("ui.market.exchange_cut") % Panels.money(quote.cut))
		if basis.has("unit") and (quote.delivery or basis.get("granted", {}).is_empty()):
			panel.note(I18n.t("ui.market.margin") % [
				Panels.money(basis.unit), Panels.money(int(quote.net) - int(basis.unit))])
	panel.summary(summary)
	var sell := Panels.primary_button(I18n.t("ui.sell"), Callable())
	if quote.blocked:
		sell.disabled = true
		sell.tooltip_text = I18n.t("ui.market.local_grant")
	panel.add_action(sell, "sell", _sell.bind(good))

	# The release valve: a hold must never strand cargo with no way out.
	# Two presses: the first arms the button, the second commits — cargo is
	# the one thing the market destroys for nothing, so it asks twice.
	var gid := String(good.get("id", ""))
	var armed := _armed_good == gid
	var jettison := Panels.styled_button(
		I18n.t("ui.market.confirm_abandon") if armed else I18n.t("ui.market.abandon"),
		Callable())
	jettison.tooltip_text = I18n.t("ui.market.abandon_tip")
	panel.add_action(jettison, "abandon", _abandon.bind(good))
	return panel


func _buy(good: Dictionary) -> void:
	if good.get("id", "") not in _city.get("market", {}).get("goods", []):
		return
	if not market.can_buy(good, _city, state, jdn).get("ok", false) or not _begin_trade(good, "ui.market.bought"):
		return
	# Order matters: the host consumes _pending on the traded signal, so the
	# order must be queued BEFORE the signal fires — otherwise the first press
	# of a session applies nothing and the next press applies this trade.
	_pending = market.buy_effects(good, _city, jdn, state.seed)
	traded.emit()


func _sell(good: Dictionary) -> void:
	if int(state.goods.get(String(good.get("id", "")), 0)) < 1:
		return
	var basis: Dictionary = state.purchases.get(String(good.get("id", "")), {})
	var quote := market.sale_quote(good, _city, jdn, state.seed, basis)
	if quote.blocked:
		return
	if not _begin_trade(good, "ui.freight.done" if quote.delivery else "ui.market.sold"):
		return
	_pending = market.sell_effects(good, _city, jdn, state.seed, basis)
	traded.emit()


## Abandon a unit for nothing. Money never comes out of an abandon — it
## exists so a gated or bulk-heavy hold can always free a cargo slot.
## First press arms the button; the second press commits.
func _abandon(good: Dictionary) -> void:
	var gid := String(good.get("id", ""))
	if int(state.goods.get(gid, 0)) < 1:
		return
	if _armed_good != gid:
		_armed_good = gid
		refresh()
		return
	if not _begin_trade(good, "ui.market.abandoned"):
		return
	_armed_good = ""
	_pending = [{
		"op": "goods", "id": gid, "value": -1,
		"reason": "abandoned-at-%s" % String(_city.get("id", "")),
	}]
	traded.emit()


## Trade never writes WorldState here — it hands effects to the executor, like
## every other system (ARCHITECTURE §2.1). The screen holds the order until the
## host applies it.
var _pending: Array = []


func take_pending() -> Array:
	var p := _pending
	_pending = []
	return p


func _restore_trade_focus(gid: String, action: String, revision: int) -> void:
	# Rebuilt rows have not been laid out during this frame's deferred calls.
	# Focusing them immediately makes ScrollContainer follow a stale position
	# and can jump the first bought item far above the visible stock viewport.
	await get_tree().process_frame
	if revision != _refresh_revision or not is_visible_in_tree():
		return
	for box in [_stock_box, _hold_box]:
		for panel in box.get_children():
			if not panel is PanelContainer:
				continue
			for item in panel.find_children("*","Button",true,false):
				if item is Button and item.is_visible_in_tree() and not item.disabled and item.get_meta("good_id", "") == gid and item.get_meta("trade_action", "") == action:
					item.grab_focus()
					return
	# The sold/abandoned item may have disappeared, or the hold may be full.
	# Keep keyboard focus in the market instead of dropping it behind the modal.
	_close.grab_focus()


## Same-frame presses, including a stale button signal after refresh, cannot
## buy a second unit. Intentional purchases on later frames stay immediate.
func _begin_trade(good: Dictionary, feedback_key: String) -> bool:
	if not is_visible_in_tree() or state.city != _city.id or jdn != state.jdn:
		return false
	var frame := Engine.get_process_frames()
	if frame == _last_trade_frame or not _pending.is_empty():
		return false
	_last_trade_frame = frame
	_armed_good = ""
	_feedback_key = feedback_key
	_feedback_name_key = String(good.get("name", ""))
	_feedback.text = I18n.t(feedback_key) % I18n.t(_feedback_name_key)
	return true


func restyle() -> void:
	Panels.apply_card(self, "ledger")
	_title.add_theme_font_override("font", Panels.title_font())
	_title.add_theme_font_size_override("font_size", UiScale.title())
	_title.add_theme_color_override("font_color", Palette.ink())
	for label in [_purse, _hold_label]:
		label.add_theme_font_size_override("font_size", UiScale.hud())
		label.add_theme_color_override("font_color", Palette.ink())
	for label in [_description, _feedback]:
		label.add_theme_font_size_override("font_size", UiScale.ui())
		label.add_theme_color_override("font_color", Palette.ink_soft())
	_tabs.add_theme_font_size_override("font_size", UiScale.ui())
	_tabs.add_theme_color_override("font_selected_color", Palette.ink())
	_tabs.add_theme_color_override("font_unselected_color", Palette.ink_soft())
	var selected := Palette.button_style(Palette.State.HOVER)
	selected.border_color = Palette.accent()
	selected.set_border_width_all(0)
	selected.border_width_top = 0
	selected.border_width_bottom = 2
	selected.draw_center = false
	var unselected := Palette.button_style()
	unselected.set_border_width_all(0)
	unselected.draw_center = false
	_tabs.add_theme_color_override("font_hovered_color", Palette.ink())
	_tabs.add_theme_stylebox_override("tab_hovered", Palette.button_style(Palette.State.HOVER))
	_tabs.add_theme_stylebox_override("tab_focus", Palette.button_style(Palette.State.FOCUS_RING))
	_tabs.add_theme_stylebox_override("tab_selected", selected)
	_tabs.add_theme_stylebox_override("tab_unselected", unselected)
	var paper := StyleBoxEmpty.new()
	paper.set_content_margin_all(Metrics.sm())
	_tabs.add_theme_stylebox_override("panel", paper)
	Panels.style_button(_close)
	Panels.style_button(_switch)
	_relabel()
	_fit_window()
	if state != null:
		refresh()
