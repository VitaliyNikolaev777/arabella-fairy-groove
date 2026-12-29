extends "res://ui/ui_layer.gd"
## The journal's two looks: portraits to choose from, and one neighbour's cards in a stack, the latest at the bottom.
## What the cards say comes from story/journal.gd; the picking is ui/lists.gd's.

const SCALE := 1.25
const CARD_FILL := {"done": Color("ead9ae"), "now": Color("fff0c4"), "wait": Color("d9cdb4")}
const CARD_MARK := {"done": Color("6f8f3a"), "now": Color("a5371f"), "wait": Color("8d8370")}

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	var p: Dictionary = Hud.lists.pick
	match p.get("look", ""):
		"portraits": _portraits(p)
		"cards": _cards(p)

func _portraits(p: Dictionary) -> void:
	var tiles: Array = p["tiles"]
	var col := 262.0 if tiles.size() > 5 else 300.0
	var fig := 470.0
	var inner := tiles.size() * col
	var pad := panel_pad(SCALE) + 26
	var now := "Now:  %s" % Hud.objective if Hud.objective != "" else ""
	var head := measure(p["title"], 40, {"style": "bold"}).y
	var y0 := head + 6 + maxf(measure(now, 25, {"width": inner}).y, 10.0) + 24
	var w := inner + pad * 2
	var h := y0 + fig + 150 + 14 + pad * 2 - 10
	var at := Vector2(roundf((W() - w) / 2), roundf(maxf(60.0, (H() - h) / 2)))
	panel(Rect2(at, Vector2(w, h)), SCALE)
	at += Vector2(pad, pad)
	write(p["title"], at.x, at.y, 40, BROWN, {"style": "bold"})
	write(now, at.x, at.y + head + 6, 25, FADED, {"width": inner})
	write("%s open   %s leave" % [Inp.label("interact"), Inp.label("hop")], at.x + inner, at.y + 12, 24, FADED, {"ox": 1.0})
	for k in tiles.size():
		_portrait(tiles[k], at + Vector2(k * col + col / 2, y0), col - 26, fig, k == p["i"])

## One of them: a card standing on the page; the chosen one is lifted and lit.
func _portrait(t: Dictionary, at: Vector2, cw: float, fig: float, on: bool) -> void:
	var x := at.x - cw / 2
	var y := at.y + (0.0 if on else 14.0)
	var tall := fig + 150.0
	card(Rect2(x + 6, y + 8, cw, tall), Color(BROWN, 0.22), 18)
	card(Rect2(x, y, cw, tall), Color("fff3cf") if on else Color("e9d7ab"), 18, RUST if on else FADED, 5 if on else 3)
	card(Rect2(x + 14, y + 14, cw - 28, fig - 10), Color("f0d9a0") if on else Color("dcc692"), 12)
	var tex := Tex.tex(t["icon"])
	if tex:
		var high := fig - 30.0
		var wide := high * tex.get_width() / tex.get_height()
		var foot := y + fig
		if tex.get_width() > tex.get_height() * 0.8:
			# a square picture (the almanac's turnip) sits in the middle, a figure stands on the floor
			wide = cw - 70
			high = wide * tex.get_height() / tex.get_width()
			foot = y + fig / 2 + high / 2
		elif wide > cw - 30:
			wide = cw - 30
			high = wide * tex.get_height() / tex.get_width()
		draw_texture_rect(tex, Rect2(at.x - wide / 2, foot - high, wide, high), false, Color(1, 1, 1, 1.0 if on else 0.7))
	write(str(t["name"]), at.x, y + fig + 14, _fit(str(t["name"]), 32, cw - 16, "bold"), RUST if on else BROWN, {"style": "bold", "ox": 0.5})
	# The flower beside it opens as the friendship fills up for the next event.
	var how := _fit(str(t.get("price", "")), 25, cw - 16)
	var bloom: float = 40.0 if Tex.exists(str(t.get("flower", ""))) else 0.0
	write(str(t.get("price", "")), at.x + bloom / 2, y + fig + 56, how, BROWN, {"ox": 0.5})
	if bloom:
		picture(t["flower"], Vector2(at.x - measure(str(t["price"]), how).x / 2 - 4, y + fig + 71), 42)
	write(str(t.get("text", "")), at.x, y + fig + 90, 23, RUST if on else FADED, {"ox": 0.5, "width": cw - 24, "align": CENTER})

## The largest size, up to `size_`, at which a line fits.
func _fit(text: String, size_: int, wide: float, style := "") -> int:
	while size_ > 16 and measure(text, size_, {"style": style}).x > wide:
		size_ -= 1
	return size_

func _cards(p: Dictionary) -> void:
	var cards: Array = p["cards"]
	var inner := minf(1560.0, W() - 240.0)
	var art_w := 430.0
	var cx := art_w + 30.0
	var cw := inner - cx - 16.0
	var strip := 58.0
	var lap := 10.0
	var pad := panel_pad(SCALE) + 26
	var head: String = p["title"].get_slice("\n", 0)
	var under: String = p["title"].get_slice("\n", 1) if p["title"].contains("\n") else ""
	var head_h := measure(head, 38, {"style": "bold"}).y
	var y0 := head_h + 22 + (measure(under, 26).y + 2 if under != "" else 0.0)
	var room := minf(H() - 300.0, 820.0)
	var h := y0 + room + pad * 2
	var at := Vector2(roundf((W() - inner - pad * 2) / 2), roundf(maxf(50.0, (H() - h) / 2)))
	panel(Rect2(at, Vector2(inner + pad * 2, h)), SCALE)
	at += Vector2(pad, pad)
	write(head, at.x, at.y, 38, BROWN, {"style": "bold"})
	write(under, at.x + 2, at.y + head_h + 2, 26, BROWN, {"style": "italic"})
	_figure(p["art"], Vector2(at.x + art_w / 2, at.y + y0 + room + 40), room + 20, art_w)
	if cards.is_empty():
		write("Nothing yet. Obviously.", at.x + cx, at.y + y0 + 20, 30, FADED)
	# The chosen card lies open; the rest show their top edge, like a stack fanned down the page.
	var i: int = p["i"]
	var open_h := 0.0
	if not cards.is_empty():
		open_h = strip + (34.0 if cards[i]["sub"] != "" else 0.0) + measure(cards[i]["text"], 27, {"width": cw - 56, "gap": 5.0}).y + 30
	var fit := maxi(1, int((room - open_h) / (strip - lap)) + 1)
	if i < p["top"]:
		p["top"] = i
	if i >= p["top"] + fit:
		p["top"] = i - fit + 1
	p["top"] = clampi(p["top"], 0, maxi(0, cards.size() - fit))
	var y := at.y + y0
	var open_y := y
	for k in range(p["top"], mini(cards.size(), p["top"] + fit)):
		if k == i:
			open_y = y
			y += open_h - lap
		else:
			_card(cards[k], Rect2(at.x + cx, y, cw - 28, strip + 12), false, strip)
			y += strip - lap
	if not cards.is_empty():
		_card(cards[i], Rect2(at.x + cx, open_y, cw, open_h), true, strip)   # the open card lies on top of its neighbours
	var arrows := ("▴ " if p["top"] > 0 else "") + ("▾ " if p["top"] + fit < cards.size() else "")
	write("%s  %s back" % [arrows, Inp.label("hop")], at.x + inner, at.y + 12, 24, FADED, {"ox": 1.0})

## She stands on the bottom edge of the book.
func _figure(key: String, foot: Vector2, tall: float, widest: float) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	var wide := tall * t.get_width() / t.get_height()
	if wide > widest:
		wide = widest
		tall = wide * t.get_height() / t.get_width()
	draw_texture_rect(t, Rect2(foot.x - wide / 2, foot.y - tall, wide, tall), false)

func _card(c: Dictionary, r: Rect2, on: bool, strip: float) -> void:
	var state: String = c["state"]
	card(Rect2(r.position + Vector2(5, 6), r.size), Color(BROWN, 0.25))
	card(r, Color("fff6d8") if on else CARD_FILL[state], 14, RUST if on else FADED, 5 if on else 3)
	card(Rect2(r.position + Vector2(12, 12), Vector2(12, minf(r.size.y - 24, strip - 22))), CARD_MARK[state], 5)
	var word: String = {"done": "done", "now": "now", "wait": "waiting"}[state]
	var room := r.size.x - 38 - 22 - measure(word, 23).x - 20
	var size_ := _fit(c["head"], 30, room, "bold" if on else "")
	write(c["head"], r.position.x + 38, r.position.y + 11 + (30 - size_) * 0.8, size_, RUST if on else (FADED if state == "wait" else BROWN), {"style": "bold" if on else ""})
	write(word, r.end.x - 22, r.position.y + 15, 23, RUST if state == "now" else FADED, {"ox": 1.0})
	if not on:
		return
	var y := r.position.y + strip
	if c["sub"] != "":
		write(c["sub"], r.position.x + 38, y - 4, 23, FADED, {"style": "italic"})
		y += 34
	write(c["text"], r.position.x + 38, y, 27, BROWN, {"width": r.size.x - 56, "gap": 5.0})
