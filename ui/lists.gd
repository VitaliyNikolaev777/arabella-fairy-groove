extends "res://ui/ui_layer.gd"
## Everything one picks from: a list on parchment, a shelf of pictures, the pause menu with its sheet of news at the side.
## The journal's portraits and cards are drawn by ui/journal_pages.gd, which shares the picking.

signal picked(index: int)

const SCALE := 1.25       # of the parchment frame

## What is being asked, or {}: { title, options, i, top, deco } for a list; with `tiles` and `cols` a shelf; with `side` the pause
## menu; `look` "portraits" or "cards" for the journal.
var pick: Dictionary = {}

func is_open() -> bool:
	return not pick.is_empty()
func side_open() -> bool:
	return pick.has("side")

## Await it: the row chosen, or -1 for backing out.
func ask(p: Dictionary, sound := "ui-open") -> int:
	while is_open():
		await picked
	p["i"] = clampi(int(p.get("i", 0)), 0, maxi(0, p["options"].size() - 1))
	p["top"] = 0
	pick = p
	Sfx.play(sound, 0.6)
	return await picked

func _close(i: int, sound: String) -> void:
	pick = {}
	Hud.box_closed()
	Sfx.play(sound, 0.7)
	picked.emit(i)

## The Hud calls this every frame while a list has the screen.
func step(_dt: float) -> void:
	var n: int = pick["options"].size()
	var was: int = pick["i"]
	if n > 0:
		pick["i"] = _moved(was, n)
	if pick["i"] != was:
		Sfx.play("ui-move", 0.6)
	elif Inp.pressed("interact") or Inp.pressed("use"):
		_close(was, "ui-confirm")
	elif Inp.pressed("menu") or Inp.pressed("hop"):
		_close(-1, "ui-cancel")

func _moved(i: int, n: int) -> int:
	if not pick.has("tiles"):
		if Inp.pressed("down"):
			return (i + 1) % n
		if Inp.pressed("up"):
			return (i + n - 1) % n
		return i
	var c: int = pick["cols"]
	if Inp.pressed("right"):
		return (i + 1) % n
	if Inp.pressed("left"):
		return (i + n - 1) % n
	if Inp.pressed("down"):
		if i + c < n:
			return i + c
		return i % c if i / c == (n - 1) / c else n - 1
	if Inp.pressed("up"):
		return i - c if i - c >= 0 else mini(n - 1, (n - 1) / c * c + i % c)
	return i

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	if not is_open():
		return
	if side_open():
		_draw_side()
	elif pick.has("look"):
		return   # ui/journal_pages.gd
	elif pick.has("tiles"):
		_draw_shelf()
	else:
		_draw_list()

## Which rows are on the page: scrolls so that the chosen one is, and says how far down the last of them reaches.
## `tall` holds the height of every row, `room` what there is for them. Returns { last, foot }.
func _window(tall: Array, gap: float, room: float) -> Dictionary:
	var i: int = pick["i"]
	if i < pick["top"]:
		pick["top"] = i
	while pick["top"] < i and _span(tall, gap, pick["top"], i) > room:
		pick["top"] += 1
	var last: int = pick["top"]
	var foot := 0.0
	for k in range(pick["top"], tall.size()):
		if foot + tall[k] > room and k > pick["top"]:
			break
		foot += tall[k] + gap
		last = k
	return {"last": last, "foot": foot}

func _span(tall: Array, gap: float, from: int, to: int) -> float:
	var sum := 0.0
	for k in range(from, to + 1):
		sum += tall[k] + gap
	return sum

func _more(last: int) -> String:
	return ("▴ " if pick["top"] > 0 else "") + ("▾ " + Lang.t("more") if last < pick["options"].size() - 1 else "")

# ---- a list ----
## `deco` puts a small picture beside a line: [n, texture], n a line of the title, or below zero option -n; 999 is a large one in the
## space left by four empty lines at the top of the title.
func _draw_list() -> void:
	var opts: Array = pick["options"]
	var deco: Array = pick["deco"].filter(func(d: Array) -> bool: return Tex.exists(d[1]))
	var i: int = pick["i"]
	var wrap := minf(1500.0, W() - 200.0)
	# A picture and two lines (the achievements): name and description share one left edge, and a rule divides the rows.
	var big := {}
	for d in deco:
		if d[0] < 0 and -d[0] < opts.size() and str(opts[-d[0]]).contains("\n"):
			big[-d[0]] = d[1]
	# A very long title (a long water report) is written closer, then smaller, before it runs off the screen.
	var title: String = pick["title"]
	var title_size := 32
	var title_look := {"width": wrap, "gap": 10.0}
	if measure(title, title_size, title_look).y > H() - 420.0:
		title_look["gap"] = 4.0
	while title_size > 22 and measure(title, title_size, title_look).y > H() - 420.0:
		title_size -= 2
	var title_box := measure(title, title_size, title_look)
	var gap := 16.0 if big.is_empty() else 26.0
	var tall: Array = []
	for k in opts.size():
		tall.append(measure(str(opts[k]), _row_size(big, k), _row_look(big, k, i, wrap)).y)
	var view := _window(tall, gap, H() - 330.0 - title_box.y)
	var more := _more(view["last"])
	var inner := maxf(520.0, title_box.x)
	var rule_w := 0.0
	for k in range(pick["top"], view["last"] + 1):
		rule_w = maxf(rule_w, _row_x(big, k) + measure(str(opts[k]), _row_size(big, k), _row_look(big, k, i, wrap)).x)
	inner = maxf(inner, rule_w)
	var pad := panel_pad(SCALE) + 26
	var foot: float = title_box.y + 34 + view["foot"]
	var w := inner + pad * 2
	var h := maxf(240.0, foot + (40.0 if more != "" else 0.0) + pad * 2 - 10)
	var o := Vector2(roundf((W() - w) / 2), roundf(maxf(110.0, minf((H() - h) / 2 + 40, H() - h - 12))))
	panel(Rect2(o, Vector2(w, h)), SCALE)
	var at := o + Vector2(pad, pad)
	write(title, at.x, at.y, title_size, BROWN, title_look)
	var y := at.y + title_box.y + 34
	for k in range(pick["top"], view["last"] + 1):
		if k == i:
			frame("cursor", Rect2(at.x, y + 24 - 16.5, 46, 33))
		if big.has(k):
			draw_line(Vector2(at.x + 58, y - gap / 2), Vector2(at.x + rule_w, y - gap / 2), Color(FADED, 0.45), 2.0)
			picture(big[k], Vector2(at.x + 98, y + tall[k] / 2), 78)
		write(str(opts[k]), at.x + _row_x(big, k), y, _row_size(big, k), RUST if k == i else BROWN, _row_look(big, k, i, wrap))
		for d in deco:
			if k > 0 and d[0] == -k and not big.has(k):
				picture(d[1], Vector2(at.x + 86, y + tall[k] / 2), 52)
		y += tall[k] + gap
	write(more, at.x + 58, y, 26, FADED)
	var line_h := title_box.y / maxf(1.0, line_count(title, title_size, wrap))
	for d in deco:
		if d[0] == 999:
			picture(d[1], at + Vector2(line_h * 1.9, line_h * 1.9), line_h * 3.6)
		elif d[0] >= 0:
			picture(d[1], at + Vector2(-26, (d[0] + 0.5) * line_h - 2), line_h * 1.1)

func _row_x(big: Dictionary, k: int) -> float:
	return 58.0 + (96.0 if big.has(k) else 0.0)
func _row_size(big: Dictionary, k: int) -> int:
	return 34 if big.has(k) else 36
func _row_look(big: Dictionary, k: int, i: int, wrap: float) -> Dictionary:
	return {"width": wrap - _row_x(big, k), "style": "bold" if k == i else "", "gap": 4.0 if big.has(k) else 0.0}

# ---- a shelf ----
## Big square tiles with a picture each: { name, icon, price, text, count, dim }; the chosen one is named and described below.
func _draw_shelf() -> void:
	var tiles: Array = pick["tiles"]
	var cols: int = pick["cols"]
	var i: int = pick["i"]
	var gap := 16.0
	var label := 36.0
	var rows_shown := 3
	var all_rows := int(ceil(tiles.size() / float(cols)))
	var rows := mini(rows_shown, all_rows)
	var pad := panel_pad(SCALE) + 20
	var y0 := 80.0   # the tile frames stand a little above their square
	# the tallest description sets the height, so the panel does not jump from tile to tile
	var text_w := maxf(cols * (150.0 + gap) - gap, 1000.0)
	var about := {"width": text_w, "gap": 4.0}
	var text_h := 44.0
	for t in tiles:
		text_h = maxf(text_h, measure(str(t.get("text", "")), 30, about).y)
	# the whole panel, crest and all, stays on the screen: the tiles shrink to fit
	var fixed := y0 + 6 + 50 + 6 + text_h + pad * 2 - 10
	var room := H() - 110.0 - 20.0 - fixed
	var size_ := clampf(floorf(room / rows - gap - label), 120.0, 190.0)
	var row := i / cols
	if row < pick["top"]:
		pick["top"] = row
	if row >= pick["top"] + rows_shown:
		pick["top"] = row - rows_shown + 1
	var top: int = pick["top"]
	var inner := maxf(cols * (size_ + gap) - gap, text_w)
	var grid_h := rows * (size_ + gap + label)
	var w := inner + pad * 2
	var h := fixed + grid_h
	var o := Vector2(roundf((W() - w) / 2), roundf(maxf(110.0, minf((H() - h) / 2 + 30, H() - h - 12))))
	panel(Rect2(o, Vector2(w, h)), SCALE)
	var at := o + Vector2(pad, pad)
	write(pick["title"], at.x, at.y, 32, BROWN)
	var x0 := (inner - (cols * (size_ + gap) - gap)) / 2
	for k in tiles.size():
		var r := k / cols - top
		if r >= 0 and r < rows_shown:
			_tile_at(tiles[k], at.x + x0 + (k % cols) * (size_ + gap), at.y + y0 + r * (size_ + gap + label), size_, k == i)
	var cur: Dictionary = tiles[i]
	var ny := at.y + y0 + grid_h + 6
	write(str(cur["name"]), at.x, ny, 36, RUST, {"style": "bold"})
	var arrows := ""
	if all_rows > rows_shown:
		arrows = ("▴ " if top > 0 else "") + ("▾ " if top + rows_shown < all_rows else "") + "  "
	write("%s%s %s   %s leave" % [arrows, Inp.label("interact"), pick["verb"], Inp.label("hop")], at.x + inner, ny + 8, 24, FADED, {"ox": 1.0})
	write(_plain(cur.get("text")), at.x, ny + 50, 30, BROWN, about)

## A tile's words; a missing one is no words, not "<null>".
func _plain(v: Variant) -> String:
	return "" if v == null else str(v)

func _tile_at(t: Dictionary, x: float, y: float, size_: float, on: bool) -> void:
	var dim := bool(t.get("dim", false))
	slot_frame(x, y, size_, on)
	var icon := _plain(t.get("icon"))
	if icon != "" and Tex.exists(icon):
		picture(icon, Vector2(x + size_ / 2, y + size_ * 0.52), size_ * 0.6, 0.45 if dim else 1.0)
	else:
		var look := {"width": size_ * 0.62, "align": CENTER, "ox": 0.5, "oy": 0.5, "gap": -2.0}
		var words := _plain(t["name"])
		var small := 21
		while small > 13 and measure(words, small, look).y > size_ * 0.5:
			small -= 1
		write(words, x + size_ / 2, y + size_ * 0.52, small, Color(Color("f3e6c8"), 0.5 if dim else 1.0), look)
	write(_plain(t.get("count")), x + size_ - 22, y + 12, 26, GOLD, {"edge": 5, "ox": 1.0})
	write(_plain(t.get("price")), x + size_ / 2, y + size_ + 4, 26, FADED if dim else (RUST if on else BROWN), {"ox": 0.5, "style": "bold" if on else ""})

# ---- the pause menu ----
## What can be done in a plain column down the left, as on the title screen, and what there is to know on a sheet at the right.
## `side` is things shown as pictures with a number: [label ("" for none), [[icon, count], ...]], ...
func _draw_side() -> void:
	var opts: Array = pick["options"]
	var i: int = pick["i"]
	var edge := {"edge": 7, "edge_colour": Color("1a0f24")}
	var bold := {"edge": 7, "edge_colour": Color("1a0f24"), "style": "bold"}
	# Left: the choices.
	var lx := roundf(W() * 0.055)
	var tall: Array = []
	var wide := 0.0
	for k in opts.size():
		var got := measure(str(opts[k]), 38, bold)
		tall.append(got.y)
		wide = maxf(wide, got.x)
	var view := _window(tall, 12.0, H() - 260.0)
	var y := 150.0
	for k in range(pick["top"], view["last"] + 1):
		if k == i:
			write("▸", lx, y, 38, Color("ffb347"), edge)
		write(str(opts[k]), lx + 44, y, 38, Color("ffb347") if k == i else Color("f6ecd4"), bold if k == i else edge)
		y += tall[k] + 12
	write(_more(view["last"]), lx + 44, y, 26, Color("d8c8a8"), {"edge": 5, "edge_colour": Color("1a0f24")})
	# Right: the sheet.
	var pad := panel_pad(SCALE) + 26
	var px := roundf(maxf(W() * 0.34, wide + lx + 44 + 70))
	var pw := W() - px - roundf(W() * 0.04)
	var inner := pw - pad * 2 - 30
	var title: String = pick["title"]
	# The line of news is made smaller before it is broken in two. A full bag has smaller pictures, then smaller words, so that the
	# whole sheet stays on the screen.
	var size_ := 36
	var gap := 10.0
	var most := H() - 132.0 - pad * 2
	_cell = 104.0
	while _cell > 62.0 and _side_height(size_, inner, gap) > most:
		_cell -= 6.0
	if _side_height(size_, inner, gap) > most:
		gap = 4.0
	while size_ > 22 and (measure(title, size_).x > inner or _side_height(size_, inner, gap) > most):
		size_ -= 2
	var ph := maxf(300.0, _side_height(size_, inner, gap) + pad * 2)
	var top := roundf(clampf((H() - ph) / 2 + 30, 120.0, 150.0))   # level with the top of the choices, not centred (build 19)
	if top + ph > H() - 12:
		top = H() - 12 - ph
	panel(Rect2(px, top, pw, ph), SCALE)
	var x := px + pad + 30
	var ty := top + pad
	var words := {"width": inner, "gap": gap}
	var box := write(title, x, ty, size_, BROWN, words)
	# the small pictures stand beside their own lines, wherever a longer line above has wrapped to
	var line_h := box.y / maxf(1.0, line_count(title, size_, inner))
	var lines := title.split("\n")
	for d in pick["deco"]:
		if d[0] < lines.size() and Tex.exists(d[1]):
			var before := 0
			for n in int(d[0]):
				before += maxi(1, line_count(lines[n], size_, inner)) if lines[n] != "" else 1
			picture(d[1], Vector2(x - 26, ty + (before + 0.5) * line_h - 2), line_h * 1.1)
	_side_things(size_, inner, gap, x, ty + box.y + 26)

var _cell := 104.0       ## how large a thing's picture is on the sheet

func _side_height(size_: int, inner: float, gap: float) -> float:
	return measure(pick["title"], size_, {"width": inner, "gap": gap}).y + 26 + _side_things(size_, inner, gap, 0, 0, false)

## The bag, the pantry and the basket. Returns the height they take; with `really` false they are only measured.
func _side_things(size_: int, inner: float, gap: float, x: float, y: float, really := true) -> float:
	var ty := 0.0
	var cell := _cell
	var num := maxi(28, roundi(cell * 0.38))
	for s in pick["side"]:
		if s[1].is_empty():
			continue
		if s[0] != "":
			if really:
				write(s[0], x, y + ty, size_, BROWN)
			ty += measure(s[0], size_).y + gap
		var tx := 0.0
		for thing in s[1]:
			var w := cell + measure(thing[1], num).x + 30
			if tx + w > inner:
				tx = 0.0
				ty += cell + 8
			if really:
				picture(thing[0], Vector2(x + tx + cell / 2, y + ty + cell / 2), cell)
				write(thing[1], x + tx + cell + 4, y + ty + cell / 2, num, BROWN, {"oy": 0.5})
			tx += w
		ty += cell + 8 + gap
	return ty
