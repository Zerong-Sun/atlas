extends "res://game/fx/ambient_layer.gd"

const HOUSE = preload("res://assets/scene-work/window.png")
const Art = preload("res://game/ui/field_art.gd")
var view := "alo"
var corner := false
var base := false


func _draw() -> void:
	var w := minf(size.x, size.y * 4.0)
	var h := w * .25
	var origin := (size - Vector2(w,h))*.5
	var frame := Rect2(origin,Vector2(w,h))
	var paper := view in ["alo","sailor","overlay"]
	var t := elapsed if moving else 6.0
	var tide := smoothstep(0.0,1.75,t) if view == "flood" else 0.0
	var tint := Color(1,.84,.61) if paper else Color.WHITE
	draw_texture_rect_region(HOUSE,frame,Rect2(4,3,1766,436),tint)
	if not paper:
		# Raise only the water in front of the piles.
		if tide > 0:
			var band := Rect2(origin+Vector2(0,h*(.86-.17*tide)),Vector2(w,h*(.14+.17*tide)))
			draw_texture_rect_region(HOUSE,band,Rect2(4,381,1766,58))
		for i in 5:
			var light := origin + Vector2(w*(.06+i*.21),h*(.85-.16*tide+.033*cos(t*1.8+i)))
			draw_texture_rect_region(Art.AIR,Rect2(light,Vector2(.12*w,.085*h)),Art.SHINE,Color(1,1,1,.35))
	if view not in ["shore","alo"]:
		var x := .5 if paper else lerpf(.36,.50,1.0-pow(1.0-clampf(t/1.85,0,1),3))
		var bob := .009*sin(t*2.35) if moving and not paper else 0.0
		var dst := Rect2(origin+Vector2((x-.347)*w,(.475-.17*tide+bob)*h),Vector2(.694*w,.47*h))
		tint.a = .49 if view == "overlay" else 1.0
		draw_texture_rect_region(Art.TRIM,dst,Art.BOAT,tint)
	for marker in [Vector2(.526,.38) if corner else Vector2.ZERO, Vector2(.42,.81) if base else Vector2.ZERO]:
		if marker != Vector2.ZERO:
			draw_texture_rect_region(Art.TRIM,Rect2(origin+marker*frame.size-Vector2(8,29),Vector2(16,29)),Art.TIE)
