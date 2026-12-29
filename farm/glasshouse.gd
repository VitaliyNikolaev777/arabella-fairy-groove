class_name FarmGlasshouse
extends RefCounted
## Pip's glasshouse by the pond, once her sixth event has built it. It stands over nine beds, taller than Arabella; its back,
## right and front walls are solid, and she walks in through the left side, middle row. While she is inside, the world outside
## goes dark and the beds stand alone in it, as the old games did it: nothing is painted but the dark. (build 15)

const TW := Defs.TW
const TH := Defs.TH
const X0 := FarmModel.FRAME[0] * TW
const Y0 := FarmModel.FRAME[1] * TH
const X1 := (FarmModel.FRAME[2] + 1) * TW
const Y1 := (FarmModel.FRAME[3] + 1) * TH
const DARK := Color("0b0714")

var yard: Node
var built := false
var _art: Sprite2D
var _room: Array = []   # what is seen only from inside

func _init(y: Node) -> void:
	yard = y

## Draw it, once. Also called the moment it is finished.
func build() -> void:
	if built:
		return
	built = true
	yard.farm.cold_frame = true
	for k in Estate.frame_beds(yard.farm):
		yard.redraw_prop(k)
	yard.sync_ground()
	var w: float = X1 - X0
	var h: float = Y1 - Y0
	var ground := Node2D.new()
	ground.draw.connect(func() -> void:
		ground.draw_rect(Rect2(X0, Y0, w, h), Color(0.804, 0.933, 1.0, 0.12))
		# a worn doormat of light where the way in is
		var mat := StyleBoxFlat.new()
		mat.bg_color = Color(1.0, 0.949, 0.753, 0.28)
		mat.set_corner_radius_all(10)
		ground.draw_style_box(mat, Rect2(X0 - TW * 0.55, Y0 + TH + 14, TW * 0.6, TH - 28)))
	yard.floor_layer().add_child(ground)
	var t := Tex.tex("st-farm-objects-2-cold-frame-wide")
	if t:
		# Its walls stand on the edge of the beds, where she is stopped; drawn a quarter taller than painted, so it stands over her.
		_art = Tex.standing(t, X0 + w / 2, Y1 + 14, 0.5, 244.0 / 256.0, w * 1.34, w * 1.34 * 256 / 384 * 1.25, Y1 + 2)
		yard.sorted_layer().add_child(_art)
	_dark(w, h)

func _patch(parent: Node2D, rects: Array, at_y := 0.0) -> void:
	var n := Node2D.new()
	n.position.y = at_y
	n.modulate.a = 0.0
	n.visible = false
	n.draw.connect(func() -> void:
		for r: Rect2 in rects:
			n.draw_rect(Rect2(r.position - Vector2(0, at_y), r.size), DARK))
	parent.add_child(n)
	_room.append(n)

## The way out is the one lit tile on the left, with a marker bobbing over it like the lane's.
func _dark(w: float, h: float) -> void:
	var m := 44.0       # a little room round the beds
	var top := 170.0    # and more over the back row, for the tall crops
	var far := 6000.0
	_patch(yard.over_layer(), [
		Rect2(X0 - m - far, Y0 - top - far, w + 2 * m + 2 * far, far),
		Rect2(X0 - m - far, Y1 + m, w + 2 * m + 2 * far, far),
		Rect2(X1 + m, Y0 - top, far, h + top + m),
		Rect2(X0 - TW - far, Y0 - top, far, h + top + m),
		Rect2(X0 - TW, Y0 - top, TW - m, top + TH),
		Rect2(X0 - TW, Y0 + 2 * TH, TW - m, TH + m)])
	# The dark close round the beds lies under her, so her head and wings are never cut by it.
	_patch(yard.sorted_layer(), [Rect2(X0 - m, Y0 - top, w + 2 * m, top)], Y0 + 1)
	_patch(yard.floor_layer(), [
		Rect2(X0 - m, Y0, m, TH), Rect2(X0 - m, Y0 + 2 * TH, m, TH + m),
		Rect2(X1, Y0, m, h + m), Rect2(X0, Y1, w, m)])
	var arrow := FarmLandArt.way_out(X0 - TW * 0.5, Y0 + TH * 1.5)
	arrow.modulate.a = 0.0
	yard.over_layer().add_child(arrow)
	_room.append(arrow)

## The same walls, as bodies.
func solids() -> Array:
	if not yard.farm.cold_frame:
		return []
	var t := 16.0
	var w: float = X1 - X0
	var h: float = Y1 - Y0
	return [[Walls.RECT, X0 + w * 0.5, Y0, w + 2 * t, 2 * t], [Walls.RECT, X0 + w * 0.5, Y1, w + 2 * t, 2 * t], [Walls.RECT, X1, Y0 + h * 0.5, 2 * t, h],
		[Walls.RECT, X0, Y0 + (TH + 6) * 0.5, 2 * t, TH + 6], [Walls.RECT, X0, Y0 + TH * 2 - 6 + (h - TH * 2 + 6) * 0.5, 2 * t, h - TH * 2 + 6]]

## Is this point in one of the walls? Thin bands along the back, the right and the front, and the left but for the middle row.
func wall(px: float, py: float) -> bool:
	if not yard.farm.cold_frame:
		return false
	var t := 16.0
	if px < X0 - t or px > X1 + t or py < Y0 - t or py > Y1 + t:
		return false
	if py < Y0 + t or py > Y1 - t or px > X1 - t:
		return true
	return px < X0 + t and (py < Y0 + TH + 6 or py > Y0 + TH * 2 - 6)

## Inside means past the wall line: standing against the back or front wall from outside is still outside (build 18).
func holds(p: Player) -> bool:
	return p.px > X0 - 20 and p.px < X1 and p.py > Y0 + 8 and p.py < Y1 - 8

func tick(dt: float) -> void:
	if _art == null:
		return
	var inside := holds(yard.player)
	var part := 1.0 - pow(1.0 - 0.18, dt * 60.0)   # 0.18 of the way each frame at 60 frames a second
	_art.modulate.a = lerpf(_art.modulate.a, 0.0 if inside else 1.0, part)
	for n in _room:
		n.modulate.a = lerpf(n.modulate.a, 1.0 if inside else 0.0, part)
		n.visible = n.modulate.a > 0.004
