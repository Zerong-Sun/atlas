extends RefCounted
## Rows of the portrait sheet and the finale sheet identify the same stories.
## Only known event IDs may select a texture region or a local audio path.
const ARCS := ["east6", "inner6", "coast8"]
const EARLY := ["1", "2a", "2b", "3a", "3b", "4a", "4b"]
const ENDINGS := ["5ac", "5ad", "5bc", "5bd"]
const COAST_ENDINGS := ["5aa", "5ab", "5ba", "5bb"]


static func arc(id: String) -> String:
	if not id.begins_with("ev-voyage-") or id.get_slice_count("-") != 4:
		return ""
	var key := id.get_slice("-", 2)
	if key not in ARCS:
		return ""
	var step := id.get_slice("-", 3)
	var ends := COAST_ENDINGS if key == "coast8" else ENDINGS
	return key if step in EARLY or step in ends else ""


static func ending_index(id: String) -> int:
	var key := arc(id)
	if key.is_empty():
		return -1
	var ends := COAST_ENDINGS if key == "coast8" else ENDINGS
	var column := ends.find(id.get_slice("-", 3))
	return ARCS.find(key) * 4 + column if column >= 0 else -1
