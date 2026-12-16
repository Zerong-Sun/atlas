extends Control
## North-up ink map in the same world coordinates as the collision geometry.
const Street = preload("res://game/kinsay/street.gd")
const Stories = preload("res://core/city/kinsay_stories.gd")
const INK := Color("3b3529")
const JADE := Color("538985")
const CINNABAR := Color("b23322")
var street: Street
var state: WorldState

func _point(x: float,z: float) -> Vector2:
	return size*.5+Vector2(x,z)*minf(size.x/68.,size.y/58.)

func _block(x: float,z: float,w: float,d: float,c: Color) -> void:
	draw_rect(Rect2(_point(x-w*.5,z-d*.5),Vector2(w,d)*minf(size.x/68.,size.y/58.)),c)

func _draw() -> void:
	if not street or not state:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("92b8aa"))
	for i in 18:
		var p := Vector2(7+(i%3)*8,i*size.y/18.+4)
		draw_line(p,p+Vector2(16,0),Color("afd2b9"),1.4)
	for side: int in [-1,1]:
		_block(1,14.25*side,54,19.5,Color("f4e6c5"))
	for x: float in [-17,1,20]:
		_block(x,0,3.3,10.3,Color("966343"))
		_block(x,0,2.5,10.3,Color("dbc698"))
	for bank: int in [-1,1]:
		for x: float in [-20,-11,-4,6,15,23]:
			_block(x,bank*17,6.1,5.6,Color("c5ad86"))
			_block(x,bank*17,6.3,.41,Color("a48665"))
	var font := get_theme_default_font()
	for id: String in Street.LOCATIONS:
		var v: Vector3 = Street.LOCATIONS[id]
		var p := _point(v.x,v.z)
		var marked := false
		for story: String in Stories.ROUTES:
			if Stories.lead(state,story) == id:
				marked = true
		draw_circle(p,6 if marked else 4,INK)
		draw_circle(p,4 if marked else 2,Color("ffba40") if marked else JADE)
		var parts := I18n.t("walk."+id).split("·")
		var label := parts[-1 if I18n.lang()=="zh" else 0].strip_edges()
		if id == "reader" and I18n.lang()=="zh":
			label=label.right(3)
		if id == "letter":
			label=label.right(2) if I18n.lang()=="zh" else label.get_slice(" ",1)
		var dy := -10 if id in ["letter","potter","lan","mat","qiao","tea","fang"] else 22
		if id=="rope":
			dy = -28
		if id=="tea" or id=="letter":
			dy = 22
		var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		var start := Vector2(clampf(p.x-width*.5,2,size.x-width-2),p.y+dy)
		draw_string_outline(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,Color("f4e6c5"))
		draw_string(font,start,label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,INK)
	var origin := _point(street.body.position.x,street.body.position.z)
	draw_circle(origin,7,Color.WHITE)
	draw_circle(origin,5.5,CINNABAR)
	var heading := Vector2.UP.rotated(-street.yaw)
	draw_line(origin,origin+heading*14,CINNABAR,3,true)
	draw_string(font,Vector2(size.x-31,26),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,16,INK)
