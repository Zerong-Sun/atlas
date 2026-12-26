extends RefCounted

## Table coordinates. The same spots used to draw each piece accept pointer input.
const Trial = preload("res://core/minigames/city_trial.gd")
const Camel = preload("res://assets/art/marker-camel.webp")
const Skiff = preload("res://assets/art/marker-ship.webp")
const Cloth = preload("res://assets/art/item-silk.webp")
const Art = preload("res://game/ui/lesson_art.gd")
const Leaf = preload("res://game/minigames/atelier.gd")
const CERAMIC := preload("res://assets/minigames/atelier/faience.svg")
const JADE := preload("res://assets/minigames/atelier/jade.svg")
const BEAM := preload("res://assets/minigames/atelier/beam.svg")
const PAN := preload("res://assets/minigames/atelier/pan.svg")
const SEA := preload("res://assets/art/map-sea.webp")
const REEF := preload("res://assets/art/map-reef.webp")
const DRUM := preload("res://assets/minigames/atelier/drum.svg")
const GOLD := Color("744110")
const TEAL := Color("194e50")
const INK := Palette.INK
const SILK_LOT := Rect2(135,81,250,157)
var previous := {}
var selected := -1

func label(c: Control, y: float, value: String, color := INK, pt := 18) -> void:
	c.draw_string(c.get_theme_default_font(),Vector2(14,y),value,HORIZONTAL_ALIGNMENT_CENTER,492,pt,color)

func slot(index: int) -> Vector2:
	return Vector2(82+89*(index%5),96+78*(index/5))

func sea(leg: int, lane: int) -> Vector2:
	return Vector2(52+60*leg,130+84*lane)

func _tile(index: int) -> Vector2:
	return Vector2(148+112*(index%3),107+112*(index/3))

func _stone(index: int) -> Rect2:
	return Rect2(97+(index%3)*114,181+(index/3)*67,98,54)

func _channel(leg: int, lane: int) -> Rect2:
	return Rect2(sea(leg,lane)-Vector2(30,42),Vector2(60,84))

func _drum(index: int, row: int) -> Vector2:
	return Vector2(57+58*index,167+97*row)

# Use current state even for a second click before the next rendered frame.
func hit(game: Trial, point: Vector2) -> int:
	if game.status != "play": return -1
	var s := game.s
	match game.kind:
		"chase":
			for action in 9:
				var i := game.destination(action)
				if i >= 0 and Rect2(slot(i)-Vector2.ONE*33,Vector2.ONE*66).has_point(point):
					return action
		"reef":
			for lane in 3:
				if absi(lane-s.lane) <= 1 and _channel(s.leg+1,lane).has_point(point):
					return lane-s.lane+1
		"tile":
			for i in 9:
				if Rect2(_tile(i)-Vector2.ONE*56,Vector2.ONE*112).has_point(point): return i
		"bid":
			if not s.checked and s.cash > 0 and SILK_LOT.has_point(point): return 4
		"jade":
			for i in s.pans.size():
				if _stone(i).has_point(point): return i
		"echo":
			if s.beat < 8: return -1
			if not s.manual: return 10 if Rect2(20,202,480,108).has_point(point) else -1
			for i in 8:
				if Rect2(_drum(i,1)-Vector2.ONE*26,Vector2.ONE*52).has_point(point): return i
	return -1

func paint(c, game: Trial) -> void:
	var s := game.s
	var t := smoothstep(0.0,1.0,c.progress)
	match game.kind:
		"chase": _caravan(c,game,t)
		"reef": _pilot(c,s,game.depths,game.next_tide(),t)
		"tile": _mosaic(c,game,t)
		"bid": _auction(c,game,t)
		"jade": _balance(c,s,t)
		"echo": _drums(c,game)

func _caravan(c, game: Trial, t: float) -> void:
	var s := game.s
	var trail: Array = game.trail
	var walls: Array = game.walls
	label(c,42,I18n.t("jobs.trail")%[s.turn,trail.size()-1],GOLD)
	for i in 20:
		var p := slot(i)
		if i in walls:
			Leaf.Art.place(c,Art.prop("mountain"),Rect2(p-Vector2(41,45),Vector2(82,78)))
			continue
		for j in [i+1,i+5]:
			if j >= 20 or j in walls or (j == i+1 and j%5 == 0): continue
			c.draw_line(p,slot(j),Color("a8804d"),7,true)
			c.draw_line(p,slot(j),Color("edd8a8"),4,true)
		Leaf.relief(c,Art.prop("coin_tails"),Rect2(p-Vector2.ONE*13,Vector2.ONE*26))
	for j in range(s.turn+1,trail.size()):
		c.draw_dashed_line(slot(trail[j-1]),slot(trail[j]),GOLD,3,6,true)
	for j in range(s.turn+1,trail.size()):
		var p := slot(trail[j])
		Leaf.relief(c,Leaf.ROSE,Rect2(p-Vector2.ONE*24,Vector2.ONE*48))
		c._text(p.x,p.y+6,str(j-s.turn),INK)
	for a in 9:
		var i := game.destination(a)
		if i < 0: continue
		var p := slot(i)
		if a >= 5: c.draw_arc(p,29,0,TAU,40,GOLD,5,true)
		c.draw_arc(p,29,0,TAU,40,TEAL if a < 5 else Color.WHITE,3.5 if c.hover == a else 2.3,true)
	var here := slot(previous.get("pos",s.pos)).lerp(slot(s.pos),t)
	var there := slot(trail[previous.get("turn",s.turn)]).lerp(slot(trail[s.turn]),t)
	Leaf.shade(c,there+Vector2(0,21),Vector2(82,18))
	Leaf.Art.place(c,Camel,Rect2(there-Vector2(39,40),Vector2(78,65)))
	Leaf.shade(c,here+Vector2(0,22),Vector2(48,20))
	Leaf.Art.place(c,Art.prop("traveler"),Rect2(here-Vector2(28,41+7*sin(t*PI)),Vector2(56,66)))
	label(c,399,I18n.t("jobs.road"),TEAL,16)

func _pilot(c, s: Dictionary, depths: Array, next: int, t: float) -> void:
	label(c,44,I18n.t("jobs.tide")%[next,2-s.waits],GOLD)
	for x in 7:
		var tide := int(Trial.TIDE[(x+1+s.waits)%4])
		var mark := sea(x+1,0)
		if x >= s.leg:
			Leaf.relief(c,Leaf.LABEL,Rect2(mark.x-25,54,50,29))
			c._text(mark.x,75,str(tide),GOLD,18)
		for y in 3:
			var p := sea(x+1,y)
			var n: int = depths[y][x]
			var rect := _channel(x+1,y)
			var tint: Color = [Color("a5c4bd"),Color("bacaaf"),Color("ddc798"),Color("c69c72")][n]
			c.draw_rect(rect,tint)
			# Different samples of a painted wave strip keep adjacent shoals distinct.
			c.draw_texture_rect_region(SEA,rect,Rect2(3,31*x+193*y,87,122),Color(.7,.84,.91,.37))
			c.draw_rect(rect,Color("6c4d2980"),false,1)
			if n >= 2: c.draw_texture_rect(REEF,Rect2(p-Vector2(33,7),Vector2(66,48)),false)
			var id: int = y-s.lane+1
			if x == s.leg and id in range(3):
				c.draw_rect(rect.grow(-2),GOLD,false,4)
				c.draw_rect(rect.grow(-2),Palette.RED if c.hover == id else Color("f7d785"),false,2)

			if n == 3:
				c.draw_texture_rect(REEF,Rect2(p-Vector2(35,35),Vector2(70,46)),false)
			var lift := 3 if id >= 0 and x == s.leg and id == c.hover and not Motion.reduce_motion else 0
			Leaf.relief(c,Leaf.PEARL,Rect2(p-Vector2.ONE*16,Vector2.ONE*32),lift)
			c._text(p.x,p.y+6-lift,"×" if n == 3 else str(n),Palette.RED if n == 3 else INK,18)
	for y in 3:
		var p := sea(1,y)
		c.draw_line(p-Vector2(30,42),p+Vector2(390,-42),Color("876348"),1)
	if s.leg < 7 and c.hover in range(3) and s.lane+c.hover-1 in range(3):
		var aim := _channel(s.leg+1,s.lane+c.hover-1)
		c.draw_dashed_line(sea(s.leg,s.lane),aim.get_center(),Palette.RED,2,6,true)
	var ship := sea(previous.get("leg",s.leg),previous.get("lane",s.lane)).lerp(sea(s.leg,s.lane),t)
	Leaf.shade(c,ship+Vector2(0,18),Vector2(68,24))
	Leaf.Art.place(c,Skiff,Rect2(ship-Vector2(35,38+sin(t*PI)*6),Vector2(70,68)))
	label(c,389,I18n.t("jobs.forecast"),TEAL,16)

func _mosaic(c, game: Trial, t: float) -> void:
	var s := game.s
	var path := game.connected()
	label(c,39,I18n.t("jobs.firing")%[s.budget-s.turns,path.size()],GOLD)
	var base := Transform2D.IDENTITY.scaled(c.size/Vector2(520,436))
	# Raise the turning tile above its neighbours, then drop it back into the bed.
	var order := range(9)
	if selected in order and t < 1:
		order.erase(selected)
		order.append(selected)
	for i in order:
		var p := _tile(i)
		var rise := sin(PI*t) if selected == i else 0.0
		var lift := 8*rise + (3.0 if c.hover == i and not Motion.reduce_motion else 0.0)
		var angle := (t-1)*PI/2 if selected == i else 0.0
		c.draw_set_transform_matrix(base*Transform2D(angle,p-Vector2(0,lift)))
		Leaf.relief(c,CERAMIC,Rect2(-55,-55,110,110),0,Color.WHITE if c.hover != i else Color("fff3be"))
		for j in 4:
			if not s.tiles[i] & (1<<j): continue
			var end := Vector2.UP.rotated(j*PI/2)*56
			c.draw_line(Vector2.ZERO,end,Color("714525"),22,true)
			c.draw_line(Vector2.ZERO,end,Color("f6d58d"),19,true)
			c.draw_line(Vector2.ZERO,end,Color("277875") if i in path else Color("6e442a"),14,true)
			c.draw_line(Vector2.ZERO,end,Color("bfe8c6") if i in path else Color("f2cc89"),2,true)
		c.draw_set_transform_matrix(base)
		p.y -= lift
		c.draw_texture_rect(Leaf.ROSE,Rect2(p-Vector2.ONE*30,Vector2.ONE*60),false)
		c._text(p.x,p.y+6,str(i+1),INK)
	c.draw_texture_rect(Leaf.ARROW,Rect2(28,96,65,22),false,Color("65f4ef"))
	c.draw_texture_rect(Leaf.ARROW,Rect2(427,96+112*(game.ribbon.back()/3),65,22),false)
	label(c,412,I18n.t("jobs.ribbon"),INK,15)

func _auction(c, game: Trial, t: float) -> void:
	var s := game.s
	label(c,49,I18n.t("jobs.ledger")%[s.cash,s.profit,Trial.GOALS[game.level]],GOLD)
	var i := mini(s.turn,s.lots.size()-1)
	var lot: Array = s.lots[i]
	Leaf.Art.place(c,Leaf.Art.LOTUS,Rect2(31,65,450,180),.3)
	Leaf.shade(c,Vector2(260,217),Vector2(283,43))
	Leaf.relief(c,Cloth,SILK_LOT,12*sin(PI*t)+(5 if (s.checked or c.hover == 4) and not Motion.reduce_motion else 0))
	if s.checked or (c.action == "inspect" and t < 1): Leaf.relief(c,Art.prop("letter"),Rect2(328,152,76,83))
	for j in s.lots.size():
		var x: float = 260.0+65*(j-(s.lots.size()-1)*.5)
		Leaf.relief(c,Leaf.ROSE if j == i else Leaf.PEARL,Rect2(x-24,250,48,48),0,Color.WHITE if j >= i else Color("ae9171"))
		c._text(x,280,str(j+1),INK,16)
	if game.status == "play":
		var b := int(lot[0])
		var text := I18n.t("jobs.open")%[b+lot[1],b+lot[2]] if s.checked else I18n.t("jobs.seal")%[b-1,b+1,b+1,b+5]
		label(c,340,text,TEAL,17)
		if not s.checked:
			label(c,315,I18n.t("parlor.bidbase")%[b,I18n.t("parlor.rich" if lot[2]>=3 else "parlor.poor")],INK,15)
	if not s.last.is_empty(): label(c,391,I18n.t("jobs.trade")%s.last,INK,15)

# Positive canvas rotation lowers the right pan (positive Y is down).
static func beam_angle(heavy_side: int, t: float) -> float:
	var direction: int = [0,-1,1][heavy_side]
	return direction*.115*(t+.22*sin(t*TAU))

func _balance(c, s: Dictionary, t: float) -> void:
	label(c,39,I18n.t("jobs.scale")%[2-s.weighs,s.possible.size()],GOLD)
	var reading: bool = not s.recent.is_empty() and not s.pans.has(1) and not s.pans.has(2)
	var mid := Vector2(260,80)
	var past: bool = not previous.get("recent",[]).is_empty() and not previous.pans.has(1) and not previous.pans.has(2)
	var before := beam_angle(previous.recent[1] if past else 0,1)
	var after := beam_angle(s.recent[1] if reading else 0,1)
	var angle := lerpf(before,after,t+.10*sin(t*TAU))
	var base := Transform2D.IDENTITY.scaled(c.size/Vector2(520,436))
	c.draw_set_transform_matrix(base*Transform2D(angle,mid))
	Leaf.relief(c,BEAM,Rect2(-164,-16,328,32))
	c.draw_set_transform_matrix(base)
	Leaf.relief(c,Leaf.ROSE,Rect2(mid-Vector2.ONE*28,Vector2.ONE*56))
	for side in [1,2]:
		var p: Vector2 = mid+Vector2(150*(2*side-3),0).rotated(angle)
		c.draw_texture_rect(PAN,Rect2(p-Vector2(66,3),Vector2(132,77)),false)
		var pans: Array = s.recent[0] if reading else s.pans
		var n := pans.count(side)
		var at := 0
		for i in pans.size():
			if pans[i] != side: continue
			var pos := p+Vector2((at-(n-1)*.5)*minf(24,92.0/n),43)
			c.draw_texture_rect(JADE,Rect2(pos-Vector2(13,11),Vector2(26,22)),false)
			c._text(pos.x,pos.y+4,str(i+1),INK,12)
			at += 1
	for i in s.pans.size():
		var p := _stone(i).get_center()
		var col: Color = [Color.WHITE,Color("ffe0af"),Color("cce5fa")][s.pans[i]]
		if i not in s.possible: col = Color("b8b0a8")
		var lift := 4.0 if c.hover == i and not Motion.reduce_motion else 0.0
		if selected == i: lift += 5*sin(PI*t)
		Leaf.relief(c,JADE,_stone(i),lift,col)
		c._text(p.x,p.y+6-lift,str(i+1)+[""," ‹"," ›"][s.pans[i]],INK,20)
	if reading: label(c,406,I18n.t("jobs.tilt%d"%s.recent[1]),GOLD)

func _drums(c, game: Trial) -> void:
	var s := game.s
	var call: bool = s.beat < 8
	var shown: bool = call or game.status != "play" or not s.manual
	label(c,60,I18n.t("jobs.listen" if call else "jobs.answer"),GOLD,24)
	for i in 8:
		var x := 57+58*i
		c._text(x,115,str(i+1),INK,16)
		for row in 2:
			var p := _drum(i,row)
			var on: bool = (game.rhythm[i] == "1" and shown) if row == 0 else i in s.hits
			var active: bool = s.beat == i+row*8 and (not s.manual or call) and game.status == "play"
			var lift := 4.0 if active and not Motion.reduce_motion else 0.0
			Leaf.relief(c,DRUM,Rect2(p-Vector2.ONE*26,Vector2.ONE*52),lift)
			if row == 1: c.draw_arc(p-Vector2(0,3+lift),16,0,TAU,32,TEAL,2,true)
			if on:
				var token := Art.prop("sun" if row == 0 else "wood")
				c.draw_texture_rect(token,Rect2(p-Vector2(15,18+lift),Vector2.ONE*30),false)
			if row == 1 and (s.errors.has(i) or s.offbeat.has(i)):
				c.draw_line(p-Vector2(10,10),p+Vector2(10,10),Palette.RED,3,true)
				c.draw_line(p+Vector2(10,-10),p+Vector2(-10,10),Palette.RED,3,true)
			if active: c.draw_arc(p,29,0,TAU,36,Palette.RED,3,true)
	if game.status == "play" and s.clock >= 0 and not (s.manual and not call) and not Motion.reduce_motion:
		var x := 28+58*fposmod(s.clock/Trial.BEATS[game.level],8.0)
		c.draw_line(Vector2(x,130),Vector2(x,302),GOLD,4,true)
		c.draw_line(Vector2(x,130),Vector2(x,302),Color.WHITE,2,true)
		Leaf.Art.flower(c,Vector2(x,303),"east_asia",.85)
	label(c,363,I18n.t("jobs.echo_key"),TEAL,16)
