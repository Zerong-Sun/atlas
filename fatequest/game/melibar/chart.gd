extends Control
var port
func project(p):
 return (p+Vector2(375,-700))*Vector2(.51,-.51)
func _draw():
 draw_rect(Rect2(0,0,610,586),Color("35676c"))
 draw_rect(Rect2(84,0,526,523),Color("c6bc98"))
 draw_rect(Rect2(84,560,526,26),Color("c6bc98"))
 for road in port.roads:
  var line=PackedVector2Array()
  for pt in road:line.append(project(Vector2(pt[0],pt[1])))
  draw_polyline(line,Color("80572d"),3.8,true)
  draw_polyline(line,Color("ffe7ad"),2.2,true)
 for b in port.world[1]:
  if b[2]<1 and b[3]<1:continue
  var s=Vector2(b[2],b[3])*1.02
  draw_set_transform(project(Vector2(b[0],b[1])),-b[4] if b.size()>4 else 0.)
  draw_rect(Rect2(-s*.5,s),Color("966c4b") if b[3]<23 else Color("35676c"))
 draw_set_transform(Vector2.ZERO)
 draw_string(ThemeDB.fallback_font,Vector2(15,32),"N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,18)
 for i in range(10):
  var pt=port.places[i]
  var p=project(Vector2(pt[1],pt[2]))
  var t=p+[Vector2(0,-26),Vector2(-32,-8),Vector2(-44,8),Vector2(31,-5),Vector2(28,22),Vector2(31,-4),Vector2(-40,-9),Vector2(48,-20),Vector2(-28,-8),Vector2(-43,18)][i]
  draw_line(p,t,Color("173932"),2.)
  draw_circle(p,4.,Color("173932"))
  draw_circle(t,13.,Color("173932"))
  draw_string(ThemeDB.fallback_font,t+Vector2(-13,6),str(i+1),HORIZONTAL_ALIGNMENT_CENTER,26,16,Color("f8e6bd"))
 draw_arc(project(port.destination),10,0,TAU,24,Color("bc4517"),3,true)
 var tip=project(port.pos).clamp(Vector2(9,9),Vector2(601,577))
 draw_set_transform(tip,port.yaw)
 draw_colored_polygon(PackedVector2Array([Vector2(0,-13),Vector2(8,9),Vector2(0,5),Vector2(-8,9)]),Color("ffab21"))
func _gui_input(e):
 if e is InputEventMouseButton and e.button_index==1 and e.pressed:
  var p=e.position/Vector2(.51,-.51)-Vector2(375,-700)
  for i in range(10):
   var pt=port.places[i]
   var v=project(Vector2(pt[1],pt[2]))
   if e.position.distance_to(v)<8 or e.position.distance_to(v+[Vector2(0,-26),Vector2(-32,-8),Vector2(-44,8),Vector2(31,-5),Vector2(28,22),Vector2(31,-4),Vector2(-40,-9),Vector2(48,-20),Vector2(-28,-8),Vector2(-43,18)][i])<14:
    port.jump(i)
    return
  port.change(2)
  port.pos=p
  port.height=34
  port.pitch=-1.27
  port.menu.hide()
