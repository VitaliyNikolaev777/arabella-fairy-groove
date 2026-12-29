class_name FarmLandArt
extends RefCounted
## What is painted on the land once, when the farm is built: the creek in its gully, the stone steps, the west verge.

const TW := Defs.TW
const TH := Defs.TH
const FW := FarmModel.FW
const FH := FarmModel.FH
## The two rows of terrace wall.
const WALL_ROWS := [14, 32]

## A picture lying flat, its (ox, oy) point at (x, y).
static func lay(parent: Node2D, key: String, x: float, y: float, ox: float, oy: float, w: float, h: float) -> Sprite2D:
	var t := Tex.tex(key)
	if t == null:
		return null
	var s := Tex.standing(t, x, y, ox, oy, w, h, y)
	parent.add_child(s)
	return s

## A soft-edged-by-colour oval, drawn once. `add`: light laid over what is under it.
static func oval(w: float, h: float, colour: Color, add := false) -> Node2D:
	var n := Node2D.new()
	if add:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
	n.draw.connect(func() -> void:
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, h / w))
		n.draw_circle(Vector2.ZERO, w / 2, colour))
	return n

## The marker that bobs over a way out: an arrow pointing left.
static func way_out(x: float, y: float) -> Label:
	var l := Label.new()
	l.text = "◀"
	l.add_theme_font_size_override("font_size", 54)
	l.add_theme_color_override("font_color", Color("ffe7ab"))
	l.add_theme_color_override("font_outline_color", Color("00011e"))
	l.add_theme_constant_override("outline_size", 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(80, 80)
	l.position = Vector2(x - 40, y - 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.ready.connect(func() -> void:
		var tw := l.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(l, "position:x", x - 62, 0.7)
		tw.tween_property(l, "position:x", x - 40, 0.7))
	return l

## The creek runs in a gully: on the two upper terraces it lies below the land, between painted banks (the user's own two
## paintings), and darker for being deeper. Laid in this order: shade, waterfall, foam, banks, wall corners.
static func creek(flat: Node2D) -> void:
	var left := 57 * TW
	var right := 59 * TW
	# [first row, last row, picture, its width on screen, how far it reaches over the land, how dark the water]
	var runs := [[0, 15, "creek-bank-deep", 112.0, 20.0, 0.3], [15, 33, "creek-bank-shallow", 92.0, 18.0, 0.16]]
	for run in runs:
		var shade := ColorRect.new()
		shade.color = Color(0, 0.004, 0.118, run[5])
		shade.position = Vector2(left, run[0] * TH)
		shade.size = Vector2(right - left, (run[1] - run[0]) * TH)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flat.add_child(shade)
	# Where the creek drops a terrace it falls, its top and bottom faded into the running water, with a pulsing line of foam.
	var fall := Tex.tex("creek-fall")
	if fall:
		var size := fall.get_size() * (2 * TW / fall.get_width())
		for row in WALL_ROWS:
			lay(flat, "creek-fall", 58 * TW, (row + 0.5) * TH, 0.5, 0.5, size.x, size.y)
		for row in WALL_ROWS:
			var foam := oval(TW * 1.7, 26, Color(1, 1, 1, 0.22), true)
			foam.position = Vector2(58 * TW, (row + 0.5) * TH + size.y * 0.26)
			flat.add_child(foam)
			var tw := foam.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(foam, "modulate:a", 0.08 / 0.22, 0.52)
			tw.parallel().tween_property(foam, "scale:x", 1.08, 0.52)
			tw.tween_property(foam, "modulate:a", 1.0, 0.52)
			tw.parallel().tween_property(foam, "scale:x", 1.0, 0.52)
	for run in runs:
		_bank(flat, run[2] + "-w", left - run[4], run)
		_bank(flat, run[2] + "-e", right + run[4] - run[3], run)
	# The banks turn the corner of each terrace wall with it: wall course on wall course, water edge on the banks' water edge (build 19).
	var e := Tex.tex("creek-wall-e")
	var w := Tex.tex("creek-wall-w")
	if e and w:
		for row in WALL_ROWS:
			lay(flat, "creek-wall-e", right - 106, row * TH - 145, 0, 0, e.get_width(), e.get_height())
			lay(flat, "creek-wall-w", left - 124, row * TH - 145, 0, 0, w.get_width(), w.get_height())

static func _bank(flat: Node2D, key: String, x: float, run: Array) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, run[3], (run[1] - run[0]) * TH)
	s.position = Vector2(x, run[0] * TH)
	flat.add_child(s)

## Every way up through a terrace wall is a flight of stone steps. The painted flight is two tiles wide, as every way up is, and is
## drawn once from its left tile. A single tile left over (a canal through its twin) has the drawn steps.
static func steps(flat: Node2D, f: FarmModel) -> void:
	var painted := Tex.exists("farm-stairs")
	var open := func(x: int, y: int) -> bool: return FarmModel.inside(x, y) and f.stair_at(x, y) and not f.canal[FarmModel.idx(x, y)]
	for y in WALL_ROWS:
		for x in FW:
			if not open.call(x, y):
				continue
			if painted and open.call(x + 1, y) and not open.call(x - 1, y):
				var w := TW * 2 + 26
				lay(flat, "farm-stairs", (x + 1) * TW, (y + 1) * TH + 16, 0.5, 1.0, w, w * 270.0 / 600.0)
			elif painted and open.call(x - 1, y) and not open.call(x - 2, y):
				continue   # the right half of the flight just drawn
			else:
				_drawn_step(flat, x, y, not open.call(x - 1, y), not open.call(x + 1, y))

## Four treads in the wall's own colours, lit on top, the dark riser facing the camera. Each step up is a little narrower than the
## one below and the bottom one stands out onto the path, so the flight is seen to climb to the north.
static func _drawn_step(flat: Node2D, x: int, y: int, first: bool, last: bool) -> void:
	var n := Node2D.new()
	n.position = Vector2(x * TW, y * TH)
	n.draw.connect(func() -> void:
		var tread := TH / 4
		n.draw_rect(Rect2(0, 0, TW, TH), Color("1f4450"))
		for i in 4:
			var top := i * tread
			var inset := (3 - i) * 7.0
			var x0 := inset if first else 0.0
			var w := TW - x0 - (inset if last else 0.0)
			var deep := tread + 12 if i == 3 else tread
			n.draw_rect(Rect2(x0, top, w, 13), Color("4f8794"))
			n.draw_rect(Rect2(x0, top, w, 3), Color("86b8ad"))
			n.draw_rect(Rect2(x0, top + 13, w, deep - 13), Color("2a5764"))
			n.draw_rect(Rect2(x0, top + deep - 2, w, 2), Color("132c35"))
			for joint in range((i % 2) * 32 + 16, int(TW), 64):
				if joint < x0 + 4 or joint > x0 + w - 4:
					continue
				n.draw_rect(Rect2(joint, top + 13, 2, deep - 15), Color("132c35"))
				n.draw_rect(Rect2((joint + 32) % int(TW), top + 3, 2, 10), Color("3b6f7c"))
			# moss in the corners of the treads, as on the wall's cap
			for mx in [x0 + 6 + (i * 37) % 50, x0 + w - 16 - (i * 53) % 40]:
				n.draw_rect(Rect2(mx, top, 8, 2), Color("7fa23a"))
				n.draw_rect(Rect2(mx + 2, top + 2, 4, 2), Color("7fa23a")))
	flat.add_child(n)

## The west verge: a line of trees with a gap where the lane leaves.
static func west_verge(sorted: Node2D) -> void:
	for y in FH:
		if y >= 22 and y <= 25:
			continue
		var d: Dictionary = Defs.prop("spruce" if y % 3 == 0 else "oak")
		var t := Tex.tex(str(d.get("tex", "")))
		if t:
			var foot := y * TH + TH * 0.9
			sorted.add_child(Tex.standing(t, -TW * (0.45 if y % 2 else 1.1), foot, 0.5, d.get("oy", 1.0), d["size"], d["size"], foot))
