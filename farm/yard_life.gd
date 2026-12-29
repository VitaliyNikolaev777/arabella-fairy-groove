class_name FarmYardLife
extends RefCounted
## Small life about the yard: washing on a line, a wheelbarrow, what the season hangs on the Manor and the weather leaves on the
## ground, the groove's sign; and by day a crow, a frog, bees and butterflies going about their business. None of it is in the way.
## (farmLife in Game/src/scenes/farm.ts)

const TW := Defs.TW
const TH := Defs.TH
const HOUSE := FarmModel.HOUSE
const DRESSING := {
	"Spring": ["spring-bunting", "spring-flowerpots"], "Summer": ["summer-parasol", "summer-lemonade-stand"],
	"Autumn": ["autumn-leaf-garland", "autumn-pumpkins"], "Winter": ["winter-lantern-string", "winter-snow-fairy"]}

var yard: Node
## Things to look at: { at: Vector2, what: String }. FarmTargets offers them.
var looks: Array = []
var sign_at: Variant = null       # Vector2, once the groove has its name
var dressing_at: Variant = null   # Vector2, when the season is hung on the Manor

var _frog: Sprite2D
var _frog_cell := Vector2i(40, 23)
var _frog_in := 4.2
var _crow: Sprite2D
var _flitting: Array = []         # [sprite, first picture, second picture, seconds each, time]

func _init(y: Node) -> void:
	yard = y
	_dressing()
	if not Tex.exists("st-farm-life-crow-sit"):
		return
	for it in [["laundry-line", HOUSE["x"] - 1.2, HOUSE["y"] + 2.0, 1.8], ["wheelbarrow", HOUSE["x"] + HOUSE["w"] + 0.3, HOUSE["y"] + 4.0, 1.3]]:
		var foot := _foot(it[1], it[2])
		_stand("st-farm-life-" + str(it[0]), foot, TW * it[3])
		looks.append({"at": foot + Vector2(0, -30), "what": it[0]})
	_leavings()
	# The lit windows, from the path left of the door; only said after dark.
	looks.append({"at": Vector2((HOUSE["doorX"] - 2.5) * TW, (HOUSE["doorY"] + 1.6) * TH), "what": "manor-night"})
	if G.flag("groove"):
		_groove_sign()
	if G.season() != "Winter":
		_creatures()

static func _foot(tx: float, ty: float) -> Vector2:
	return Vector2((tx + 0.5) * TW, (ty + 0.9) * TH)

## A square picture standing at `foot`, sorted a little behind it.
func _stand(key: String, foot: Vector2, size: float) -> Sprite2D:
	var t := Tex.tex(key)
	if t == null:
		return null
	var s := Tex.standing(t, foot.x, foot.y, 0.5, 1.0, size, size, foot.y - 30)
	yard.sorted_layer().add_child(s)
	return s

## What the valley hangs on the Manor as the year turns, once anybody likes her enough to bother.
func _dressing() -> void:
	var two: Array = DRESSING[G.season()]
	var hung := Tex.tex("st-season-dressing-" + str(two[0]))
	if yard.average_hearts() < 3 or hung == null:
		return
	var door := Vector2((HOUSE["doorX"] + 0.5) * TW, (HOUSE["doorY"] + 1) * TH)
	# Bunting, garland and lantern string hang over the door. The parasol stands beside the lemonade stand, shading it.
	if two[0] == "summer-parasol":
		_stand("st-season-dressing-summer-parasol", door + Vector2(-TW * 1.75, TH * 0.95), TW * 2.2)
	else:
		yard.sorted_layer().add_child(Tex.standing(hung, door.x, door.y - TH * 1.9, 0.5, 0.5, TW * 2.2, TW * 2.2, door.y - 20))
	var foot := door + Vector2(-TW * 2.6, TH * 0.9)
	_stand("st-season-dressing-" + str(two[1]), foot, TW * 1.3)
	dressing_at = foot + Vector2(0, -30)

## What the weather leaves on the ground: puddles on a wet day, drifts in winter, raked leaves in autumn. Walked over.
func _leavings() -> void:
	var winter := G.season() == "Winter"
	var wet: bool = G.s["rain"] and not winter
	var kinds: Array = []
	var what := ""
	if wet:
		kinds = ["puddle-a", "puddle-b", "puddle-c"]
		what = "puddle"
	elif winter:
		kinds = ["snow-drift-a", "snow-drift-b"]
		what = "snow-drift"
	elif G.season() == "Autumn":
		kinds = ["leaf-pile-a", "leaf-pile-b"]
		what = "leaf-pile"
	if kinds.is_empty():
		return
	var spots := [[8.4, 23.9], [17.2, 24.5], [27.6, 23.8], [33.6, 26.4], [HOUSE["x"] - 0.6, HOUSE["y"] + HOUSE["h"] + 0.7], [HOUSE["x"] + HOUSE["w"] + 0.8, HOUSE["y"] + HOUSE["h"] + 0.5]]
	for i in spots.size():
		var t := Tex.tex("st-night-and-weather-" + str(kinds[i % kinds.size()]))
		if t == null or G.day_roll(G.s["day"], 40 + i) < 0.3 or not _dry_round(int(spots[i][0]), int(spots[i][1])):
			continue
		var at := Vector2(spots[i][0] * TW, spots[i][1] * TH)
		if wet:
			var p := Tex.standing(t, at.x, at.y, 0.5, 0.5, TW * 1.3, TW * 1.3 * 0.75, at.y)
			p.modulate.a = 0.8
			yard.floor_layer().add_child(p)
		else:
			yard.sorted_layer().add_child(Tex.standing(t, at.x, at.y, 0.5, 0.5, TW * 1.3, TW * 1.3, at.y - 30))
		looks.append({"at": at, "what": what})

## Nothing is left on or against water, a canal, a pipe or a bed: a puddle on the pond is no puddle.
func _dry_round(x: int, y: int) -> bool:
	var f: FarmModel = yard.farm
	for ty in range(y - 1, y + 2):
		for tx in range(x - 1, x + 2):
			if not FarmModel.inside(tx, ty):
				continue
			var k := FarmModel.idx(tx, ty)
			var g := f.ground[k]
			if f.is_water(g) or g == Defs.M["marsh"] or g == Defs.M["tilled"] or g == Defs.M["watered"] or f.canal[k] or f.pipe[k] or f.crops.has(k):
				return false
	return true

## The sign Pip painted, once the valley has its name. The letters are set here; the board is blank in the picture.
func _groove_sign() -> void:
	var t := Tex.tex("st-groove-farm-sign-blank" + ("-snow" if G.season() == "Winter" else ""))
	if t == null:
		return
	var at := Vector2((HOUSE["doorX"] + 4.5) * TW, (HOUSE["doorY"] + 2.9) * TH)
	var h := TW * 1.8
	yard.sorted_layer().add_child(Tex.standing(t, at.x, at.y, 0.5, 1.0, TW * 2.4, h, at.y - 30))
	var holder := Node2D.new()
	holder.position = Vector2(at.x, at.y - 29)
	var words := Label.new()
	words.text = "Arabella\nFairy Groove"
	words.add_theme_font_override("font", Hud._bold)
	words.add_theme_font_size_override("font_size", 30)
	words.add_theme_color_override("font_color", Color("5a2d1c"))
	words.add_theme_constant_override("line_spacing", -6)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.size = Vector2(260, 90)
	words.pivot_offset = words.size / 2
	words.position = Vector2(-130, 29 - h * 0.56 - 45)
	words.rotation_degrees = -3
	holder.add_child(words)
	yard.sorted_layer().add_child(holder)
	sign_at = at

func _creatures() -> void:
	# Butterflies and bees wander in slow loops over the meadow by the house, above everything.
	for it in [["butterfly", HOUSE["x"] - 3.0, HOUSE["y"] + 6.0], ["butterfly", HOUSE["x"] + 10.0, HOUSE["y"] + 3.0], ["bee", HOUSE["x"] + 12.0, HOUSE["y"] + 7.0]]:
		var at := _foot(it[1], it[2])
		var s := Tex.standing(Tex.tex("st-farm-life-%s-1" % it[0]), at.x, at.y, 0.5, 1.0, TW * 0.5, TW * 0.5, at.y)
		yard.over_layer().add_child(s)
		_flitting.append([s, "%s-1" % it[0], "%s-2" % it[0], 0.09 if it[0] == "bee" else 0.22, 0.0])
		_sway(s, "position:x", at.x, at.x + 220, 5.2)
		_sway(s, "position:y", at.y, at.y - 120, 3.3)
	_frog = _stand("st-farm-life-frog-sit", _foot(_frog_cell.x, _frog_cell.y), TW * 0.7)
	_crow = _stand("st-farm-life-crow-sit", _foot(HOUSE["x"] - 4, HOUSE["y"] + 4), TW * 0.8)

func _sway(s: Node, what: String, from: float, to: float, seconds: float) -> void:
	var tw := s.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(s, what, to, seconds)
	tw.tween_property(s, what, from, seconds)

func tick(dt: float) -> void:
	for fl in _flitting:
		if is_instance_valid(fl[0]):
			fl[4] += dt
			fl[0].texture = Tex.tex("st-farm-life-" + str(fl[1 + int(fl[4] / fl[3]) % 2]))
	if _frog:
		_frog_in -= dt
		if _frog_in <= 0:
			_frog_in = 4.2
			_frog_hops()
	if _crow:
		_crow_minds()

func _far(at: Vector2) -> float:
	return at.distance_to(Vector2(yard.player.px, yard.player.py))

## A frog by the pond that hops now and then. It does not sit under a pump: when something is stood, sown or dug on its square
## it hops to the nearest free square of the pond's bank (build 19).
func _frog_hops() -> void:
	var foot := _foot(_frog_cell.x, _frog_cell.y)
	_frog.texture = Tex.tex("st-farm-life-frog-hop")
	var to := _frog_cell if _frog_free(_frog_cell) else _bank_near(_frog_cell)
	if to != _frog_cell:
		var there := _foot(to.x, to.y)
		_frog.flip_h = there.x < foot.x
		_frog_cell = to
		var go := _frog.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		go.tween_property(_frog, "position", there + Vector2(0, -30), 0.42)
		go.tween_callback(_frog_sits)
		return
	if _far(foot) < 700:
		Sfx.play("frog-croak-a" if randf() < 0.5 else "frog-croak-b", 0.35)
	if _far(foot) < 500:
		Sfx.play("frog-croak", 0.3)
	var hop := _frog.create_tween()
	hop.tween_property(_frog, "position:y", foot.y - 56, 0.16)
	hop.tween_property(_frog, "position:y", foot.y - 30, 0.16)
	hop.tween_callback(_frog_sits)

func _frog_sits() -> void:
	_frog.texture = Tex.tex("st-farm-life-frog-sit")

## The nearest free square on the edge of the pond, or the same square when there is none.
func _bank_near(from: Vector2i) -> Vector2i:
	var best := from
	var near := INF
	for y in range(22, 27):
		for x in range(35, 41):
			var c := Vector2i(x, y)
			var far := Vector2(c).distance_to(Vector2(from))
			if (x == 35 or x == 40 or y == 22 or y == 26) and far < near and _frog_free(c):
				best = c
				near = far
	return best

func _frog_free(c: Vector2i) -> bool:
	var f: FarmModel = yard.farm
	if not FarmModel.inside(c.x, c.y):
		return false
	var k := FarmModel.idx(c.x, c.y)
	return not f.props.has(k) and not f.crops.has(k) and not f.canal[k] and not f.blocked(c.x, c.y) and not yard.wet_at((c.x + 0.5) * TW, (c.y + 0.5) * TH)

## A crow that sits until she comes close, and then is gone for the day.
func _crow_minds() -> void:
	if _far(_crow.position + Vector2(0, 30)) > 230:
		return
	var crow := _crow
	_crow = null
	Sfx.play("crow-flap", 0.5)
	_flitting.append([crow, "crow-fly-1", "crow-fly-2", 0.12, 0.0])
	crow.reparent(yard.over_layer())
	var tw := crow.create_tween()
	tw.tween_property(crow, "position", crow.position + Vector2(-900, -700), 2.6)
	tw.tween_callback(crow.queue_free)
