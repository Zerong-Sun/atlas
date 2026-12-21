extends RefCounted

# Cleveland Museum of Art, CC0. Preserve original files and crop at draw time.
const SILK := preload("res://assets/minigames/1942.1078.jpg")
const SEA := preload("res://assets/minigames/1982.34.jpg")
const BIRDS := preload("res://assets/minigames/1945.382.a.jpg")
const QUAY := preload("res://assets/minigames/1997.93.jpg")
const PANELS := {
	"venice":[SILK,Rect2(65,183,780,421)],
	"zayton":[SEA,Rect2(26,247,790,425)],
	"ormus":[BIRDS,Rect2(277,451,312,263)],
	"kinsay":[QUAY,Rect2(0,531,436,257)]
}

static func scene(city: String) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = PANELS[city][0]
	frame.region = PANELS[city][1]
	frame.filter_clip = true
	return frame
