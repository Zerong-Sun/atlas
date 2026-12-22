extends RefCounted

const SHEET := preload("res://assets/scene-work/keepsakes.png")
const CORNERS := {"caiju":Vector2i.ZERO,"venice":Vector2i.RIGHT,
	"goa":Vector2i.DOWN,"malindi":Vector2i.ONE}


static func picture(city: String) -> AtlasTexture:
	var item := AtlasTexture.new()
	item.atlas = SHEET
	var size := SHEET.get_size() * .5
	item.region = Rect2(Vector2(CORNERS[city])*size,size)
	item.filter_clip = true
	return item
