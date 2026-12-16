extends RefCounted

# Positions are relative to the rendered riverfront plan.
# Each destination still goes through the city's normal event eligibility check.
const VISITS := {
	"bazaar": ["南市  ·  逛街看铺", "South market · Browse", .215, .584],
	"hall": ["乐坊  ·  观舞", "Music hall · Dance", .226, .438],
	"song": ["街头  ·  听曲", "Street · Ballad", .297, .565],
	"cakes": ["食摊  ·  胡饼与橘子", "Stall · Cakes & citrus", .17, .461],
}
const PLACES := {
	"ev-thread-zayton": ["信铺", "Letters", .36, .23],
	"ev-thread-zayton-return": ["后街", "Back street", .36, .23],
	"ev-thread-zayton-view": ["街市", "Street", .52, .23],
	"ev-thread-p0-016": ["船行", "Shipowners", .68, .23],
	"ev-thread-p0-062": ["归船", "Arrivals", .68, .23],
	"ev-thread-p1-015": ["船籍房", "Registry", .84, .23],
	"harbour": ["货栈", "Wharf", 0.636, 0.53],
	"fanfang": ["番坊", "Silk shop", 0.54, 0.46],
	"mazu": ["天妃庙", "Shrine", 0.80, 0.45],
	"jiaobei-ask": ["庙前", "Shrine gate", 0.72, 0.57],
	"battuta-a": ["画铺", "Painter", 0.446, 0.45],
	"bowl": ["汤铺", "Soup stall", 0.35, 0.44],
	"greeting": ["船边", "Landing", 0.44, 0.72],
	"mentor": ["签摊", "Oracle", 0.67, 0.39],
}


static func shot(id: String) -> Texture2D:
	var path := shot_path(id)
	return null if path.is_empty() else load(path) as Texture2D


static func shot_path(id: String) -> String:
	if not id.begins_with("ev-zayton-"):
		return ""
	var key := id.trim_prefix("ev-zayton-")
	if key == "entry" or key.begins_with("watch-"):
		return "res://assets/zayton/soup.png"
	if key == "battuta-a":
		return "res://assets/zayton/studio.png"
	if key.begins_with("fanfang"):
		return "res://assets/zayton/silk.png"
	if key == "bowl":
		return "res://assets/zayton/bowl.png"
	if key.begins_with("harbour"):
		return "res://assets/zayton/pepper.png"
	if key.begins_with("mentor") or key == "jiaobei-ask":
		return "res://assets/zayton/lot.png"
	if key.begins_with("mazu"):
		return "res://assets/zayton/shrine.png"
	return "res://assets/zayton/quay.png"


static func site(ev: Dictionary, done: bool, callback: Callable) -> Button:
	var id := String(ev.id)
	var place: Array = PLACES.get(id.trim_prefix("ev-zayton-"), ["港口", "Port", .5, .5])
	if id.begins_with("ev-trade:"):
		place = ["同行", "Trade", .74, .33]
	if id.begins_with("ev-voyage-"):
		place = ["行旅客栈", "Travellers’ inn", .20, .23]
	var title := I18n.t(ev.title)
	var label := String(place[0 if I18n.lang() == "zh" else 1])
	var button := Panels.styled_button(("✓ " if done else "") + label + "  ·  " + title, callback)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.set_meta("event_id", id)
	button.set_meta("done", done)
	button.set_meta("once", ev.get("once", false))
	button.set_meta("point", Vector2(place[2], place[3]))
	button.set_meta("art_path", shot_path(id))
	button.disabled = done
	button.tooltip_text = I18n.t("ui.city.card_done" if done else ("ui.city.card_ready" if ev.get("once", false) else "ui.city.card_repeat"))
	return button
