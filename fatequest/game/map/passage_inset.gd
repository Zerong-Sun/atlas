extends Control

## A miniature of the same projected route as the large chart. No separate
## journey clock. Only the existing countdown advances the ship or caravan.
const Atlas := preload("res://game/map/illuminated_atlas.gd")
var _source: PackedVector2Array
var _sheets: Array[Rect2]
var _vehicle: Texture2D
var _progress := .5
var _origin: String
var _dest: String


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(320,126)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()


func plot(chart: Node2D, origin: String, dest: String, mode: String, t := .5) -> void:
	var key := origin + ">" + dest
	visible = chart != null and chart._passages.has(key)
	if not visible:
		return
	_origin = origin
	_dest = dest
	_source = chart._passages[key]
	_sheets = chart._atlas.sheets.duplicate()
	_vehicle = Atlas.vehicle(mode, chart.projection.to_geo(_source[0]).x)
	advance(t)


func advance(t: float) -> void:
	_progress = clampf(t,0,1)
	queue_redraw()


func _draw() -> void:
	if _source.size()<2:
		return
	var bounds := Rect2(_source[0], Vector2.ZERO)
	for point in _source:
		bounds = bounds.expand(point)
	var factor := minf((size.x-76)/maxf(bounds.size.x,2), (size.y-48)/maxf(bounds.size.y,1))
	# At a short crossing both pins collapse into one texel. Keep a wider
	# chart for context and show a labelled, schematic passage over it.
	var native_scale := Atlas.CHART[0].get_width() / _sheets[0].size.x
	var local := factor > native_scale * 2.0
	if local:
		factor = native_scale
	var offset := size*.5 - bounds.get_center()*factor
	draw_rect(Rect2(Vector2.ZERO,size),Color("a1b7b2"))
	for i in _sheets.size():
		var r := Rect2(offset+_sheets[i].position*factor, _sheets[i].size*factor)
		if r.intersects(Rect2(Vector2.ZERO,size)):
			draw_texture_rect(Atlas.CHART[i],r,false)
	var curve := Curve2D.new()
	var points := PackedVector2Array()
	if local:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.98, 0.94, 0.82, 0.69))
		var font := get_theme_default_font()
		var width := size.x * .46
		var fs := mini(18, UiScale.ui())
		for i in 2:
			var x := size.x * (.25 if i == 0 else .75)
			var label := I18n.t("city.%s.name" % (_origin if i == 0 else _dest))
			var pt := Vector2(x, size.y * .53)
			points.append(pt)
			var fit := mini(fs, floori(fs * width / maxf(1, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)))
			draw_string(font, pt + Vector2(-width * .5, 12 + fit), label,
				HORIZONTAL_ALIGNMENT_CENTER, width, fit, Palette.ink())
	else:
		for p in _source:
			points.append(p*factor+offset)
	for pt in points:
		curve.add_point(pt)
	draw_polyline(points,Color("f9edca"),6,true)
	draw_polyline(points,Color("82432e"),2.8,true)
	for pt in [points[0],points[-1]]:
		draw_circle(pt,6,Color("fff5da"),true,-1,true)
		draw_circle(pt,4,Palette.RED,true,-1,true)
	var pin := curve.sample_baked(curve.get_baked_length()*_progress)
	if _vehicle:
		var sz := _vehicle.get_size() * (50.0 / maxf(_vehicle.get_width(),_vehicle.get_height()))
		var center := Vector2(pin.x,clampf(pin.y-14,sz.y*.5+4,size.y-sz.y*.5-4))
		draw_texture_rect(_vehicle,Rect2(center-sz*.5,sz),false)
	draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Palette.EDGE,false,2)
