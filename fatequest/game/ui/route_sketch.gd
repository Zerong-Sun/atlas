extends Control

## Plot only the recorded stops. Repeated visits remain in the itinerary.
var coords := PackedVector2Array()
var labels := PackedStringArray()

func configure(db: ContentDb, stops: Array) -> void:
	custom_minimum_size = Vector2(240,160)
	size_flags_horizontal = SIZE_EXPAND_FILL
	coords.clear()
	labels.clear()
	for city in stops:
		var c := db.get_record(city)
		if not c.has("coord"): continue
		coords.append(Vector2(c.coord[0],-c.coord[1]))
		labels.append(I18n.t(c.name))
	queue_redraw()

func _draw() -> void:
	if coords.is_empty(): return
	var ink := Color("245562")
	var red := Color("993f24")
	draw_rect(Rect2(Vector2.ZERO,size), Color("ecdfc2"))
	for i in range(10,int(size.x),28):
		draw_line(Vector2(i,0),Vector2(i,size.y),Color("aa8d5d",.24))
	for j in range(10,int(size.y),28):
		draw_line(Vector2(0,j),Vector2(size.x,j),Color("aa8d5d",.24))
	var points := project(size)
	if points.size()>1:
		draw_polyline(points,Color("fff5db"),7,true)
		draw_polyline(points,ink,3,true)
	for p in points:
		draw_circle(p,5,ink,true,-1,true)
		draw_circle(p,2,Color.WHITE,true,-1,true)
	draw_circle(points[-1],8,red,true,-1,true)
	draw_circle(points[-1],4,Color.WHITE,true,-1,true)
	for i in [0,points.size()-1]:
		var p := points[i]
		var w := minf(size.x-16,180)
		var x := clampf(p.x-w*.5,8,size.x-w-8)
		draw_string(get_theme_default_font(),Vector2(x,p.y+(22 if i else -10)),labels[i],HORIZONTAL_ALIGNMENT_CENTER,w,16,red if i else ink)
		if points.size()==1 or points[0]==points[-1]: break

func project(extent: Vector2) -> PackedVector2Array:
	if coords.is_empty(): return PackedVector2Array()
	var bounds := Rect2(coords[0],Vector2.ZERO)
	for p in coords: bounds = bounds.expand(p)
	var points := PackedVector2Array()
	# Use a single scale so the shape agrees with the chart's compass.
	var center := bounds.get_center()
	var aspect := Vector2(cos(deg_to_rad(center.y)),1)
	var fit := (extent-Vector2(90,56))/(bounds.size*aspect).max(Vector2(.001,.001))
	var factor := minf(fit.x,fit.y)
	for p in coords: points.append(extent*.5+(p-center)*aspect*factor)
	return points
