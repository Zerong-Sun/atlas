extends RefCounted

## Table coordinates. The same spots used to draw each piece accept pointer input.
const Trial = preload("res://core/minigames/city_trial.gd")
const Camel = preload("res://assets/art/marker-camel.webp")
const Skiff = preload("res://assets/art/marker-ship.webp")
const Cloth = preload("res://assets/art/item-silk.webp")
const Art = preload("res://game/ui/lesson_art.gd")
const GOLD := Color("edbd72")
const TEAL := Color("7dd6c4")
const IVORY := Color("fff1d1")
const INK := Color("122835")
const RED := Color("ff9880")
var hits := {}
var previous := {}
var selected := -1

func label(c: Control, y: float, value: String, color := IVORY, pt := 18) -> void:
	c.draw_string(c.get_theme_default_font(),Vector2(14,y),value,HORIZONTAL_ALIGNMENT_CENTER,492,pt,color)

func slot(index: int) -> Vector2:
	return Vector2(82+89*(index%5),96+78*(index/5))

func sea(leg: int, lane: int) -> Vector2:
	return Vector2(52+60*leg,130+84*lane)

func paint(c, game: Trial) -> void:
	hits.clear()
	var s := game.s
	var stage := game.level
	var t := smoothstep(0.0,1.0,c.progress)
	match game.kind:
		"chase":
			var trail: Array = Trial.TRAILS[stage]
			label(c,42,I18n.t("jobs.trail")%[s.turn,trail.size()-1],GOLD)
			for i in 20:
				var p := slot(i)
				if i in Trial.WALLS[stage]:
					c.draw_texture_rect(Art.prop("mountain"),Rect2(p-Vector2.ONE*29,Vector2.ONE*58),false)
					continue
				for j in [i+1,i+5]:
					if j >= 20 or j in Trial.WALLS[stage] or (j == i+1 and j%5 == 0): continue
					c.draw_line(p,slot(j),Color("876b47"),9,true)
					c.draw_line(p,slot(j),Color("cbac77"),2,true)
				c.draw_circle(p,19,Color("554430"),true,-1,true)
			for j in range(s.turn+1,trail.size()):
				var p := slot(trail[j])
				c.draw_line(slot(trail[j-1]),p,GOLD,4,true)
			for j in range(s.turn+1,trail.size()):
				var p := slot(trail[j])
				c.draw_circle(p,19,INK,true,-1,true)
				c.draw_arc(p,19,0,TAU,32,GOLD,2,true)
				c._text(p.x,p.y+6,str(j-s.turn),GOLD)
			for a in 9:
				var i := game.destination(a)
				if i < 0: continue
				var p := slot(i)
				c.draw_arc(p,29,0,TAU,40,TEAL if a < 5 else IVORY,2,true)
				hits[a] = Rect2(p-Vector2.ONE*33,Vector2.ONE*66)
			var here := slot(previous.get("pos",s.pos)).lerp(slot(s.pos),t)
			var there := slot(trail[previous.get("turn",s.turn)]).lerp(slot(trail[s.turn]),t)
			c.draw_texture_rect(Camel,Rect2(there-Vector2.ONE*32,Vector2.ONE*64),false)
			c.draw_texture_rect(Art.prop("traveler"),Rect2(here-Vector2.ONE*27,Vector2.ONE*54),false)
			label(c,399,I18n.t("jobs.road"),TEAL,16)
		"reef":
			label(c,47,I18n.t("jobs.tide")%[game.next_tide(),2-s.waits],GOLD)
			for x in 7:
				var p := sea(x+1,0)
				for y in 3:
					p = sea(x+1,y)
					var n: int = Trial.REEFS[stage][y][x]
					var shade := [Color("285e66"),Color("39797c"),Color("6c644f"),Color("51383b")]
					c._rect(Rect2(p-Vector2(27,36),Vector2(54,72)),shade[n])
					for dy in [-22,18]:
						c.draw_arc(p+Vector2(0,dy),16,.6,PI-.6,15,Color(IVORY,.3),1.7,true)
					c._text(p.x,p.y+7,"×" if n == 3 else str(n),IVORY,20)
					if x == s.leg and absi(y-s.lane) <= 1:
						var rect := Rect2(p-Vector2(27,36),Vector2(54,72))
						c.draw_rect(rect,GOLD,false,2)
						hits[y-s.lane+1] = rect
				if x >= s.leg:
					var tide := int(Trial.TIDE[(x+1+s.waits)%4])
					c._text(p.x,80,str(tide),GOLD)
			var ship := sea(previous.get("leg",s.leg),previous.get("lane",s.lane)).lerp(sea(s.leg,s.lane),t)
			c.draw_texture_rect(Skiff,Rect2(ship-Vector2.ONE*31,Vector2.ONE*62),false)
			label(c,389,I18n.t("jobs.forecast"),TEAL,16)
		"tile":
			label(c,41,I18n.t("jobs.firing")%[s.budget-s.turns,game.connected().size()],GOLD)
			var path := game.connected()
			for i in 9:
				var p := Vector2(148+112*(i%3),107+112*(i/3))
				var r := Rect2(p-Vector2.ONE*53,Vector2.ONE*106)
				c._rect(r,Color("17666b") if i in path else Color("244361"))
				hits[i] = r
				c.draw_rect(r.grow(-5),Color(GOLD,.6),false,1)
				for sign_x in [-1,1]:
					for sign_y in [-1,1]:
						c.draw_arc(p+Vector2(sign_x,sign_y)*40,6,0,TAU,16,GOLD,1.5,true)
				var offset := (t-1)*PI/2 if i == selected else 0.0
				for j in 4:
					if s.tiles[i] & (1<<j):
						var end := p+Vector2.UP.rotated(j*PI/2+offset)*55
						c.draw_line(p,end,INK,19,true)
						c.draw_line(p,end,TEAL if i in path else IVORY,10,true)
				c.draw_circle(p,20,INK,true,-1,true)
				for j in 8: c.draw_circle(p+Vector2.UP.rotated(j*PI/4+offset)*18,3,GOLD,true,-1,true)
				c._text(p.x,p.y+6,str(i+1))
			c._text(61,114,"→",TEAL,28)
			c._text(463,114+112*(Trial.ROUTES[stage].back()/3),"→",GOLD,28)
			label(c,411,I18n.t("jobs.ribbon"),IVORY,15)
		"bid":
			label(c,49,I18n.t("jobs.ledger")%[s.cash,s.profit,Trial.GOALS[stage]],GOLD)
			var i := mini(s.turn,s.lots.size()-1)
			var lot: Array = s.lots[i]
			c.draw_texture_rect(Cloth,Rect2(158,71,204,168),false)
			for j in s.lots.size():
				var x: float = 260.0+65*(j-(s.lots.size()-1)*.5)
				c.draw_circle(Vector2(x,274),23,GOLD if i==j else Color("355263"),true,-1,true)
				c._text(x,281,str(j+1),INK if i==j else IVORY,19)
			if game.status == "play":
				var b := int(lot[0])
				var text := I18n.t("jobs.open")%[b+lot[1],b+lot[2]] if s.checked else I18n.t("jobs.seal")%[b-1,b+1,b+1,b+5]
				label(c,340,text,TEAL,17)
			if not s.last.is_empty(): label(c,391,I18n.t("jobs.trade")%s.last,IVORY,15)
		"jade":
			label(c,40,I18n.t("jobs.scale")%[2-s.weighs,s.possible.size()],GOLD)
			var tilt := 0
			if not s.recent.is_empty(): tilt = [0,-1,1][s.recent[1]]
			var beam := Vector2(150,-tilt*17*t)
			var mid := Vector2(260,98)
			c.draw_line(mid,mid+Vector2(0,53),GOLD,8,true)
			c.draw_line(mid-beam,mid+beam,GOLD,5,true)
			c.draw_circle(mid,10,IVORY,true,-1,true)
			for side in [1,2]:
				var p: Vector2 = mid+beam*(2*side-3)
				for sign_x in [-1,1]: c.draw_line(p,p+Vector2(55*sign_x,44),GOLD,1.5,true)
				c.draw_arc(p+Vector2(0,4),68,.65,PI-.65,32,GOLD,4,true)
				var ids := ""
				for i in s.pans.size():
					if s.pans[i] == side: ids += str(i+1)+" "
				c._text(p.x,p.y+57,ids,IVORY,14)
			for i in s.pans.size():
				var p := Vector2(146+(i%3)*114,208+(i/3)*67)
				var col: Color = [TEAL,GOLD,Color("8cbbff")][s.pans[i]]
				if i not in s.possible: col = Color("52626b")
				c._rect(Rect2(p-Vector2(49,27),Vector2(98,54)),col,22)
				c.draw_arc(p+Vector2(-16,0),16,3.45,5.44,14,Color(IVORY,.65),3,true)
				c._text(p.x,p.y+7,str(i+1)+[""," ‹"," ›"][s.pans[i]],INK,20)
				hits[i] = Rect2(p-Vector2(49,27),Vector2(98,54))
			if not s.recent.is_empty(): label(c,406,I18n.t("jobs.tilt%d"%s.recent[1]),GOLD)
		"echo":
			var call: bool = s.beat < 8
			var shown: bool = call or game.status != "play" or not s.manual
			label(c,60,I18n.t("jobs.listen" if call else "jobs.answer"),GOLD,24)
			for i in 8:
				var x := 57+58*i
				var on: bool = Trial.RHYTHMS[stage][i] == "1"
				c._text(x,115,str(i+1),IVORY,16)
				c.draw_circle(Vector2(x,167),19,GOLD if on and shown else Color("334652"),true,-1,true)
				c.draw_circle(Vector2(x,264),19,TEAL if i in s.hits else Color("334652"),true,-1,true)
				if s.beat >= 0 and i == s.beat%8 and (not s.manual or call) and game.status == "play":
					c.draw_arc(Vector2(x,167 if call else 264),26,0,TAU,36,IVORY,3,true)
				hits[i if s.manual else 10] = Rect2(x-26,238,52,52) if s.manual else Rect2(20,202,480,108)
			if game.status == "play" and s.clock >= 0 and not (s.manual and not call) and not Motion.reduce_motion:
				var x := 28+58*fposmod(s.clock/Trial.BEATS[stage],8.0)
				c.draw_line(Vector2(x,130),Vector2(x,302),IVORY,2,true)
			label(c,363,I18n.t("jobs.echo_key"),TEAL,16)
