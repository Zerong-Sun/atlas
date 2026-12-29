extends Control
var port
var elapsed=0.
func _process(dt):
 visible=port.hint.visible and not port.menu.visible and port.height<120
 elapsed+=dt
 if visible and elapsed>.09:
  queue_redraw()
  elapsed=0
func _draw():
 var center=Vector2(88,88)
 draw_rect(Rect2(0,0,176,176),Color("0f2626da"))
 var land=Vector2(-210,650)-port.pos
 draw_rect(Rect2(center+land*Vector2(1,-1),Vector2(1000,975)),Color("af956357"))
 for path in port.roads:
  var p=PackedVector2Array()
  for a in path:p.append(center+(Vector2(a[0],a[1])-port.pos)*Vector2(1,-1))
  draw_polyline(p,Color("edc781"),3,true)
 for i in 10:
  var a=port.places[i]
  var at=center+(Vector2(a[1],a[2])-port.pos)*Vector2(1,-1)
  if at.distance_to(center)>12:
   draw_circle(at,5,Color("fff3d1"))
 var goal=(port.destination-port.pos)*Vector2(1,-1)
 var spot=center+goal.limit_length(76.)
 draw_circle(spot,8,Color("6e3022"))
 draw_circle(spot,5,Color("ffd978"))
 draw_string(ThemeDB.fallback_font,Vector2(8,20),"N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,14)
 draw_set_transform(center,port.yaw)
 draw_colored_polygon(PackedVector2Array([Vector2(0,-11),Vector2(7,8),Vector2(0,4),Vector2(-7,8)]),Color.WHITE)
