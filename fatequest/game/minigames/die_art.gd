extends RefCounted

# Orthographic projection of a cube. Opposite faces sum to seven.
const Leaf = preload("res://game/minigames/atelier.gd")
const INK := Color("262733")
const BASES := [
	[Vector3.RIGHT, Vector3.UP, Vector3.BACK],
	[Vector3.UP, Vector3.BACK, Vector3.RIGHT],
	[Vector3.BACK, Vector3.RIGHT, Vector3.UP],
]
const PIPS := [
	[], [4], [0,8], [0,4,8], [0,2,6,8], [0,2,4,6,8], [0,2,3,5,6,8]
]
# Front, right, bottom in one of the 24 rigid orientations of the die.
const FACES := [[1,2,3],[2,3,1],[3,1,2],[4,2,1],[5,1,3],[6,3,2]]

# Both the projected and resting dice use the same six transparent impressions.
# Cache the ink once instead of tessellating every dot on every animation frame.
static var impressions := {}

static func stamp(canvas: Control, box: Rect2, number: int) -> void:
	if not impressions.has(number):
		var ink := Palette.RED if number in [1,4] else INK
		var image := Image.create(96,96,false,Image.FORMAT_RGBA8)
		for dot: int in PIPS[number]:
			var x := 48 + (dot%3-1)*23
			var y := 44 + (floori(dot/3.0)-1)*23
			for u in range(-9,9):
				for v in range(-9,9):
					var radius := Vector2(u+.5,v+.5).length()
					var color := Color("ddb77c").lerp(ink,smoothstep(2.0,3.8,radius))
					color.a = 1.0-smoothstep(6.8,8.8,radius)
					image.set_pixel(x+u,y+v,color)
		impressions[number] = ImageTexture.create_from_image(image)
	canvas.draw_texture_rect(impressions[number],box,false)

static func _project(axis: Vector3) -> Vector2:
	return Vector2(axis.x,axis.y)

static func roll(canvas: Control, center: Vector2, side: float, face: int,
		tint: Color, progress: float, direction: int, turning := false) -> void:
	# Ease into the exact static drawing, including the bevel, dots and contact shadow.
	if progress > .88:
		Leaf.shade(canvas,center+Vector2(2,40),Vector2(96,27))
		canvas._die(center,face,side,tint)
		return
	var base := Transform2D.IDENTITY.scaled(canvas.size / Vector2(520,436))
	var remaining := (1.0-progress)*(1.0-progress)
	var spin := remaining * PI * direction
	var rotation := Basis(Vector3.RIGHT,spin)
	if not turning:
		rotation = Basis(Vector3.FORWARD,spin*.37) * Basis(Vector3.UP,spin*1.55) * Basis(Vector3.RIGHT,spin*1.8)
	var height := 0.0
	if not turning:
		# Two ballistic arcs, with a much smaller second bounce.
		var t := progress/.67 if progress <= .67 else (progress-.67)/.33
		height = t*(1.0-t)*(105.0 if progress <= .67 else 22.0)
		center.x += direction*63*remaining
	var shadow := center + Vector2(0,side*.48)
	canvas.draw_set_transform_matrix(base * Transform2D(Vector2(1,0),Vector2(0,.24),shadow))
	canvas.draw_circle(Vector2.ZERO,side*.53+height*.19,Color(0,0,0,.36-height*.006),true,-1,true)
	canvas.draw_set_transform_matrix(base)
	center.y -= height
	for i in 3:
		var normal: Vector3 = rotation * BASES[i][2]
		if absf(normal.z) < .002: continue
		var sign_z := signf(normal.z)
		var point := center + _project(normal)*side*.5*sign_z
		var x := _project(rotation * BASES[i][0])
		var y := _project(rotation * BASES[i][1])
		var number: int = FACES[face-1][i]
		if sign_z < 0: number = 7-number
		canvas.draw_set_transform_matrix(base * Transform2D(x,y,point))
		var box := Rect2(-side*.5,-side*.5,side,side)
		canvas.draw_texture_rect(preload("res://assets/minigames/atelier/bone.svg"),box,false,tint.darkened(.36*(1-absf(normal.z))))
		canvas.draw_rect(box,INK,false,1.2)
		canvas.draw_rect(box.grow(-3),Color(1,1,1,.48),false,1)
		stamp(canvas,box,number)
	canvas.draw_set_transform_matrix(base)
