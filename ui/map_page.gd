extends "res://ui/ui_layer.gd"
## The map in the pause menu underground: every room she has stood in at its true shape, the doors, the chests left, the witchlights
## and herself. What it shows is worked out in scripts/dungeon/maps.gd when the page opens; ui/lists.gd listens for the button.

const SCALE := 1.25
const INNER := Vector2(1640, 740)
const PAPER := Color("f6deaa")
const FLOOR := Color("e3c98f")
const FLOOR_HERE := Color("fff3cf")
const WATER := Color("5f9fb5")
const WET := Color("a9c4ae")
const ICE_ := Color("bfe0e6")
const PIT := Color("6b5236")
const LIGHT := Color("1fb8cf")

func _process(_dt: float) -> void:
	if Hud.lists.pick.get("look", "") == "map" or visible:
		visible = Hud.lists.pick.get("look", "") == "map"
		queue_redraw()

func _draw() -> void:
	if Hud.lists.pick.get("look", "") != "map":
		return
	var m: Dictionary = Hud.lists.pick["map"]
	var pad := panel_pad(SCALE) + 22
	var size_ := INNER + Vector2(pad, pad) * 2
	var at := Vector2((W() - size_.x) / 2, (H() - size_.y) / 2).round()
	panel(Rect2(at, size_), SCALE)
	at += Vector2(pad, pad)
	var head := write(m["title"], at.x, at.y, 40, BROWN, {"style": "bold"}).y
	write("%s  %s back" % ["", Inp.label("hop")], at.x + INNER.x, at.y + 12, 24, FADED, {"ox": 1.0})
	var foot := 46.0
	_key(Vector2(at.x, at.y + INNER.y - 26), m)
	var area := Rect2(at.x, at.y + head + 14, INNER.x, INNER.y - head - 14 - foot)
	# the part of the grid that is in use, in the middle of the page
	var lo := Vector2(99, 99)
	var hi := Vector2.ZERO
	for r: Dictionary in m["rooms"]:
		lo = lo.min(Vector2(r["col"], r["row"]))
		hi = hi.max(Vector2(r["col"], r["row"]))
	var n := hi - lo + Vector2.ONE
	var cell := Vector2(minf(area.size.x / n.x, 460), minf(area.size.y / n.y, 300))
	var t := minf(18.0, minf((cell.x - 70) / 19.0, (cell.y - 46) / (12 * 0.75)))
	var tile := Vector2(t, t * 0.75)
	var start := area.position + (area.size - cell * n) / 2
	var boxes := {}
	for r: Dictionary in m["rooms"]:
		var plan := Vector2(str(r["plan"][0]).length(), r["plan"].size()) * tile
		var mid := start + (Vector2(r["col"], r["row"]) - lo + Vector2(0.5, 0.5)) * cell - Vector2(0, 14)
		boxes[r["id"]] = Rect2((mid - plan / 2).round(), plan)
	for l: Array in m["links"]:
		var a := _spot(boxes[l[0]], l[1], tile)
		var b := _spot(boxes[l[2]], l[3], tile)
		draw_line(a, b, Color(BROWN, 0.55), 7.0, true)
	for r: Dictionary in m["rooms"]:
		_room(r, boxes[r["id"]], tile, cell.x - 20)
	for r: Dictionary in m["rooms"]:
		if r["here"]:
			_her(boxes[r["id"]].position + m["at"] * tile)

func _spot(box: Rect2, square: Vector2, tile: Vector2) -> Vector2:
	return box.get_center() if square.x < 0 else box.position + square * tile

func _room(r: Dictionary, box: Rect2, tile: Vector2, wide: float) -> void:
	if not r["seen"]:
		var b := Rect2(box.get_center() - Vector2(46, 34), Vector2(92, 68))
		card(b, Color("d9c598"), 12, FADED, 3)
		write("?", b.get_center().x, b.get_center().y, 40, FADED, {"style": "bold", "ox": 0.5, "oy": 0.5})
		return
	var plan: Array = r["plan"]
	var line := RUST if r["here"] else BROWN
	for pass_ in 2:
		for y in plan.size():
			for x in str(plan[y]).length():
				var c: String = plan[y][x]
				if c == "#":
					continue
				var q := Rect2(box.position + Vector2(x, y) * tile, tile)
				if pass_ == 0:
					draw_rect(q.grow(4), line)
				else:
					draw_rect(q.grow(0.3), _colour(c, r))
	for d: Dictionary in r["doors"]:
		var at := box.position + (d["at"] as Vector2) * tile
		if d["shut"]:
			draw_circle(at, 11, BROWN, true, -1, true)
			draw_circle(at, 8, RUST, true, -1, true)
			draw_line(at - Vector2(4, 0), at + Vector2(4, 0), CREAM, 3.0)
		elif d["up"]:
			draw_colored_polygon(PackedVector2Array([at + Vector2(-11, 7), at + Vector2(0, -10), at + Vector2(11, 7)]), Color("6f8f3a"))
	if r["light"].x >= 0:
		_lamp(box.position + (Vector2(r["light"]) + Vector2(0.5, 0.5)) * tile, r["lit"])
	# Its name underneath, with a chest for each one still shut.
	var y0 := box.end.y + 8
	var chest := 30.0
	var row: float = r["chests"] * (chest + 2)
	var size_ := 23
	while size_ > 15 and measure(r["name"], size_).x > wide - row - 8:
		size_ -= 1
	var long := measure(r["name"], size_, {"style": "bold" if r["here"] else ""}).x
	var x0 := box.get_center().x - (long + (row + 8 if row > 0 else 0.0)) / 2
	write(r["name"], x0 - 4, y0 - 4, size_, line, {"style": "bold" if r["here"] else "", "edge": 8.0, "edge_colour": PAPER})   # the lines between rooms stop at it
	for k in int(r["chests"]):
		picture("st-chests-chest-wood-shut", Vector2(x0 + long + 8 + chest / 2 + k * (chest + 2), y0 + 13), chest)

func _colour(c: String, r: Dictionary) -> Color:
	if c >= "a" and c <= "c":
		return WATER if r["pools"].get(c, false) else WET
	match c:
		"~", "l": return WATER      # what lies under the black water is for Lumi's lantern to show
		"w": return WET
		"i", "s": return ICE_
		"o": return PIT
	return FLOOR_HERE if r["here"] else FLOOR

func _lamp(at: Vector2, lit: bool) -> void:
	draw_circle(at, 9, BROWN, true, -1, true)
	draw_circle(at, 6.5, LIGHT if lit else Color("d8ccb0"), true, -1, true)

func _her(at: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	draw_circle(at, 13 + beat * 7, Color(RUST, 0.30), true, -1, true)
	draw_circle(at, 10, CREAM, true, -1, true)
	draw_circle(at, 7.5, RUST, true, -1, true)

## What the marks mean, along the foot of the page.
func _key(at: Vector2, m: Dictionary) -> void:
	var x := at.x
	var y := at.y + 14
	_her(Vector2(x + 14, y))
	x = _word("Arabella", x + 40, at.y)
	_lamp(Vector2(x + 10, y), true)
	x = _word("witchlight she has rested at", x + 28, at.y)
	draw_circle(Vector2(x + 11, y), 11, BROWN, true, -1, true)
	draw_circle(Vector2(x + 11, y), 8, RUST, true, -1, true)
	draw_line(Vector2(x + 7, y), Vector2(x + 15, y), CREAM, 3.0)
	x = _word("shut for now", x + 30, at.y)
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + 8), Vector2(x + 11, y - 9), Vector2(x + 22, y + 8)]), Color("6f8f3a"))
	_word("way out", x + 30, at.y)
	var n: int = m["chests"]
	var words := "Chests left in these rooms: %d" % n
	var long := write(words, at.x + INNER.x, at.y, 24, BROWN, {"ox": 1.0}).x
	picture("st-chests-chest-wood-shut", Vector2(at.x + INNER.x - long - 24, y), 34)

func _word(text: String, x: float, y: float) -> float:
	return x + write(text, x, y + 1, 22, FADED).x + 34
