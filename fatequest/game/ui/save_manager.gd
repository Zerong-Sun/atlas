class_name SaveManager
extends PanelContainer

signal closed()
signal save_requested(slot: String)
signal load_requested(slot: String)
signal backup_requested(slot: String)

var active_slot := ""

var db: ContentDb
var _list: VBoxContainer
var _restore_dialog: ConfirmationDialog
var _pending_restore := ""
var _deep_inspect_slots: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(680, 500)
	Panels.apply_card(self, "ledger")
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", Metrics.sm())
	add_child(root)
	root.add_child(Panels.translated_label("ui.save_heading", UiScale.title(), Palette.ink()))
	var hint := Panels.translated_label("ui.save_desc", UiScale.ui(), Palette.ink_soft())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint)
	root.add_child(Panels.rule())
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", Metrics.xs())
	scroll.add_child(_list)
	root.add_child(Panels.translated_button("ui.close", func(): closed.emit()))
	_restore_dialog = ConfirmationDialog.new()
	_restore_dialog.title = I18n.t("ui.restore_backup")
	_restore_dialog.dialog_text = I18n.t("ui.restore_confirm")
	_restore_dialog.confirmed.connect(_confirm_restore)
	add_child(_restore_dialog)
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()


func _fit_window() -> void:
	Panels.fit_panel(self, Vector2(760, 580))


func restyle() -> void:
	Panels.restyle_tree(self)
	_restore_dialog.title = I18n.t("ui.restore_backup")
	_restore_dialog.dialog_text = I18n.t("ui.restore_confirm")
	_fit_window()
	if db != null:
		refresh()


func setup(p_db: ContentDb) -> void:
	db = p_db


func refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var slots := SaveGame.journey_slots()
	slots.push_front("auto")
	for head in SaveGame.list_slots():
		if head.slot not in slots:
			slots.append(head.slot)
	if not active_slot.is_empty():
		slots.erase(active_slot)
		slots.push_front(active_slot)
	for slot in slots:
		var info := SaveGame.inspect_slot(slot, bool(_deep_inspect_slots.get(slot, false)))
		if info.status != "empty" or slot == active_slot:
			_list.add_child(_slot_row(slot, info))


static func slot_name(slot: String) -> String:
	if slot == "auto":
		return I18n.t("ui.auto_save")
	if SaveGame.numbered(slot):
		return I18n.t("ui.slot_manual_fmt") % int(slot.trim_prefix("manual-"))
	return slot


func mark_slot_for_deep_check(slot: String) -> void:
	_deep_inspect_slots[slot] = true
	refresh()


func trust_slot_header(slot: String) -> void:
	_deep_inspect_slots.erase(slot)
	refresh()


func _slot_row(slot: String, info: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Palette.panel_style(true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Metrics.sm())
	panel.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	panel.set_meta("slot", slot)
	var label := slot_name(slot)
	if slot == active_slot:
		label += " · " + I18n.t("ui.save.current")
	var person := str(info.get("header", {}).get("person_name", ""))
	if not person.is_empty() and I18n.has(person):
		label += " · " + I18n.t(person)
	var title := Panels.label(label, UiScale.ui(), Palette.ink())
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(title)
	var status := String(info.get("status", "empty"))
	var exists := status == "ok"
	var h: Dictionary = info.get("header", {})
	if exists:
		var city_id := String(h.get("city", ""))
		var city := db.get_record(city_id) if db != null else {}
		var city_name := I18n.t(city.get("name", city_id)) if not city.is_empty() else city_id
		var details := Panels.label("%s · %s" % [city_name, str(h.get("date", ""))],
			maxi(UiScale.ui() - 2, 10), Palette.ink_soft())
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(details)
	elif status == "empty":
		text.add_child(Panels.translated_label("ui.empty_slot", maxi(UiScale.ui() - 2, 10), Palette.ink_faint()))
	else:
		var message := I18n.t("ui.save_corrupted") if status == "corrupt" else I18n.t("ui.version_mismatch")
		text.add_child(Panels.label("%s · %s" % [
			message, String(info.get("code", "SAVE_INVALID"))],
			maxi(UiScale.ui() - 2, 10), Palette.loss()))
	if slot == active_slot:
		var save_btn := Panels.styled_button(I18n.t("ui.save_btn"), func(): save_requested.emit(slot))
		save_btn.set_meta("save", slot)
		save_btn.disabled = status not in ["ok", "empty"]
		if save_btn.disabled:
			save_btn.tooltip_text = I18n.t("ui.slot_blocked")
		row.add_child(save_btn)
	var load_btn := Panels.primary_button(I18n.t("ui.desk.view" if h.get("retired", false) else "ui.load"), func(): load_requested.emit(slot))
	load_btn.set_meta("load", slot)
	load_btn.disabled = not exists
	row.add_child(load_btn)
	if bool(info.get("backup_available", false)):
		row.add_child(Panels.styled_button(
			I18n.t("ui.restore"), _request_restore.bind(slot)))
	return panel


func _request_restore(slot: String) -> void:
	_pending_restore = slot
	_restore_dialog.popup_centered()


func _confirm_restore() -> void:
	if _pending_restore.is_empty():
		return
	var slot := _pending_restore
	_pending_restore = ""
	backup_requested.emit(slot)
