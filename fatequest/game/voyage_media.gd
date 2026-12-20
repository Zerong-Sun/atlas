extends RefCounted
## Rows of the portrait sheet and the finale sheet identify the same stories.
## Only known event IDs may select a texture region or a local audio path.
const PILOTS := ["east6", "inner6", "coast8"]
const EARLY := ["1", "2a", "2b", "3a", "3b", "4a", "4b"]
const ENDINGS := ["5ac", "5ad", "5bc", "5bd"]
const COAST_ENDINGS := ["5aa", "5ab", "5ba", "5bb"]


static func arc(id: String) -> String:
	if not id.begins_with("ev-voyage-") or id.get_slice_count("-") != 4:
		return ""
	var key := id.get_slice("-", 2)
	if key not in PILOTS and not STORIES.has(key):
		return ""
	var step := id.get_slice("-", 3)
	var ends := COAST_ENDINGS if key.begins_with("coast") else ENDINGS
	return key if step in EARLY or step in ends else ""


## The column in this story’s result row.
static func ending_index(id: String) -> int:
	var key := arc(id)
	if key.is_empty():
		return -1
	var ends := COAST_ENDINGS if key.begins_with("coast") else ENDINGS
	return ends.find(id.get_slice("-", 3))


static func extension(key: String) -> String:
	return ".wav" if key in PILOTS else ".ogg"


## Each pair shares a 4x4 sheet. Art slots 0..3 show the cast and objects.
## The digits follow EARLY, then the A and B versions of the unread finale.
## A result page is the only surface allowed to use the row below.
const STORIES := {
	"east1": ["east1", 0, "000212313"],
	"east2": ["east1", 2, "012232303"],
	"east3": ["east3", 0, "020231323"],
	"east4": ["east3", 2, "010232131"],
	"east5": ["east5", 0, "020032313"],
	"inner1": ["east5", 2, "021203201"],
	"inner2": ["inner2", 0, "003230321"],
	"inner3": ["inner2", 2, "013103213"],
	"inner4": ["inner4", 0, "023232311"],
	"inner5": ["inner4", 2, "010313023"],
	"inner7": ["inner7", 0, "021202321"],
	"south1": ["inner7", 2, "011212323"],
	"south2": ["south2", 0, "023003011"],
	"south3": ["south2", 2, "010210301"],
	"south4": ["south4", 0, "001232323"],
	"south5": ["south4", 2, "011012103"],
	"west1": ["west1", 0, "013131203"],
	"west2": ["west1", 2, "023232311"],
	"west3": ["west3", 0, "020231323"],
	"west4": ["west3", 2, "023203213"],
	"west5": ["west5", 0, "023232313"],
	"west6": ["west5", 2, "023232311"],
	"coast1": ["coast1", 0, "023132323"],
	"coast2": ["coast1", 2, "023231123"],
	"coast3": ["coast3", 0, "023232311"],
	"coast4": ["coast3", 2, "020231120"],
	"coast5": ["coast5", 0, "023231123"],
	"coast6": ["coast5", 2, "023231123"],
	"coast7": ["coast7", 0, "023232311"],
	"coast9": ["coast7", 2, "021231123"],
	"coast10": ["coast10", 0, "021231123"],
	"coast11": ["coast10", 2, "023232311"],
	"coast12": ["coast12", 0, "023232311"],
}


static func plate(id: String, result: bool) -> Dictionary:
	var key := arc(id)
	if not STORIES.has(key):
		return {}
	var row: Array = STORIES[key]
	var step := id.get_slice("-", 3)
	var ending := ending_index(id)
	var slot := EARLY.find(step) if ending < 0 else EARLY.size() + int(step[1] == "b")
	var cell := 4 + ending if result and ending >= 0 else int(row[2][slot])
	return {"path": "res://assets/art/voyages/%s.png" % row[0], "index": row[1] * 4 + cell}
