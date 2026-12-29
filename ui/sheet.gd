extends "res://ui/ui_layer.gd"
## Something to read: a letter on its sealed sheet (one column), or an open book (two pages), a spread at a time; and the glossary,
## a book with one word to a spread: its name large on the left page with what it is beneath, and its picture on the right.

signal finished

const ART := {"letter": "bg-story-letter-panel", "book": "bg-story-book-open"}
const WIDE := 1664.0      # the size of both paintings
const TALL := 936.0
const SIZE := 34
const GAP := 10.0

var _kind := ""           # "letter", "book", "words" or "" when nothing is open
var _head := ""
var _pages: Array = []    # each a list of columns
var _entries: Array = []  # the glossary: { head, text, art }
var _i := 0
var _linger := 0.0        # the sheet stays a moment after it is done with: three letters in the box were three blinks of the farm between them

func is_open() -> bool:
	return _kind != ""

func _scale() -> float:
	return minf(W() / WIDE, H() / TALL) * 0.96

## Width and height of one column of writing, in screen pixels.
func _column(kind: String) -> Vector2:
	return (Vector2(1320, 500) if kind == "letter" else Vector2(610, 610)) * _scale()

## Await it. `kind` is "letter" or "book".
func read(kind: String, paragraphs: Array) -> void:
	while is_open():
		await finished
	paragraphs = paragraphs.map(func(t: Variant) -> String: return Lang.t(str(t)))
	# A letter that opens with a short line of its own (a title, a salutation) wears it as a heading, set apart by a rule.
	_head = ""
	if kind == "letter" and paragraphs.size() > 1 and paragraphs[0].length() <= 64 and not paragraphs[0].contains("\n"):
		_head = paragraphs[0]
		paragraphs = paragraphs.slice(1)
	var cols := _columns(kind, paragraphs)
	var per := 2 if kind == "book" else 1
	_pages = []
	for k in range(0, cols.size(), per):
		_pages.append(cols.slice(k, k + per))
	if _pages.is_empty():
		return
	_kind = kind
	_i = 0
	Sfx.play("book-open" if kind == "book" else "page-turn", 0.7)
	await finished

## Fill column after column, a sentence at a time, measuring with the real writing.
func _columns(kind: String, paragraphs: Array) -> Array:
	var room := _column(kind)
	if _head != "":
		room.y -= 96
	var cols: Array = []
	var cur := ""
	for para_: String in paragraphs:
		var first := true
		for m in _sentences.search_all(para_):
			var bit := m.get_string()
			var next := bit if cur == "" else cur + ("\n\n" if first else "") + bit
			if cur != "" and measure(next, SIZE, {"width": room.x, "gap": GAP}).y > room.y:
				cols.append(cur.strip_edges())
				cur = bit
			else:
				cur = next
			first = false
	if cur.strip_edges() != "":
		cols.append(cur.strip_edges())
	return cols
var _sentences := RegEx.create_from_string("[^.!?。！？]+[.!?。！？]+[\"')」』”]*\\s*|[^.!?。！？]+$|[.!?。！？]+\\s*")

## The glossary: [{ head, text, art }]. Left and right turn the pages.
func words(entries: Array) -> void:
	if entries.is_empty():
		return
	while is_open():
		await finished
	_entries = entries
	_kind = "words"
	_i = 0
	Sfx.play("book-open", 0.7)
	await finished

func _close() -> void:
	_was = _kind
	_kind = ""
	_linger = 0.14
	Hud.box_closed()
	Sfx.play("ui-cancel", 0.5)
	finished.emit()
var _was := ""            # what is still lying there while it lingers

## The Hud calls this every frame while a page has the screen.
func step(_dt: float) -> void:
	var count := _entries.size() if _kind == "words" else _pages.size()
	var turn := 0
	if Inp.pressed("menu") or Inp.pressed("hop"):
		_close()
		return
	if Inp.pressed("interact") or Inp.pressed("use") or (_kind == "words" and Inp.pressed("right")):
		turn = 1
	elif _kind == "words" and Inp.pressed("left") and _i > 0:
		turn = -1
	if turn == 0:
		return
	if _i + turn >= count:
		_close()
		return
	_i += turn
	Sfx.play("page-turn", 0.7)

func _process(dt: float) -> void:
	_linger = maxf(0.0, _linger - dt)
	queue_redraw()

func _draw() -> void:
	var kind := _kind if _kind != "" else (_was if _linger > 0.0 else "")
	if kind == "":
		return
	draw_rect(Rect2(0, 0, W(), H()), Color(INK, 0.72))
	var k := _scale()
	var r := Rect2((W() - WIDE * k) / 2, (H() - TALL * k) / 2, WIDE * k, TALL * k)
	var tex := Tex.tex(ART["letter" if kind == "letter" else "book"])
	if tex:
		draw_texture_rect(tex, r, false)
	var foot := ""
	match kind:
		"words": foot = _draw_word(r, k)
		"letter": foot = _draw_letter(r, k)
		"book": foot = _draw_book(r, k)
	write(foot, r.end.x - 40, r.end.y - 14, 26, CREAM, {"edge": 6, "ox": 1.0, "oy": 1.0})

func _next_hint() -> String:
	return "%s%s ▾" % ["%d / %d   " % [_i + 1, _pages.size()] if _pages.size() > 1 else "", Inp.label("interact")]

func _draw_letter(r: Rect2, k: float) -> String:
	var wide := _column("letter").x
	var mid := r.position.x + (172 + 660) * k
	var y := r.position.y + 110 * k
	if _head != "" and _i == 0:
		var top := r.position.y + 104 * k
		var tall := write(_head, mid, top, 44, RUST, {"style": "bold_italic", "ox": 0.5, "width": wide, "align": CENTER}).y
		_rule(mid - 230, mid + 230, top + tall + 16)
		y += tall + 44
	write(_pages[_i][0], mid, y, SIZE, BROWN, {"width": wide, "align": CENTER, "ox": 0.5, "gap": GAP})
	return _next_hint()

func _draw_book(r: Rect2, k: float) -> String:
	var wide := _column("book").x
	for n in _pages[_i].size():
		write(_pages[_i][n], r.position.x + (880 if n else 160) * k, r.position.y + 90 * k, SIZE, BROWN, {"width": wide, "gap": GAP})
	return _next_hint()

func _draw_word(r: Rect2, k: float) -> String:
	var e: Dictionary = _entries[_i]
	var wide := _column("book").x
	var x := r.position.x + 160 * k
	var y := r.position.y + 110 * k
	y += write(e["head"], x, y, 58, RUST, {"style": "bold_italic", "width": wide}).y + 18
	_rule(x, x + wide, y)
	write(e["text"], x, y + 26, SIZE, BROWN, {"width": wide, "gap": GAP})
	_plate(str(e["art"]), Rect2(r.position + Vector2(880, 90) * k, Vector2(610, 600) * k))
	return "%s ◂   %d / %d   ▸ %s" % [Inp.label("left"), _i + 1, _entries.size(), Inp.label("right")]

## The word's picture on the facing page; a painted scene hangs in a gilt frame.
func _plate(key: String, page: Rect2) -> void:
	var t := Tex.tex(key) if key != "" else null
	if t == null:
		return
	var painted := key.begins_with("bg-")
	var room := page.size - Vector2(16, 16) if painted else (page.size * 0.62 if t.get_width() <= 300 else page.size)
	var size_ := t.get_size() * minf(room.x / t.get_width(), room.y / t.get_height())
	var at := page.get_center() - size_ / 2
	if painted:
		draw_rect(Rect2(at + Vector2(2, 8), size_ + Vector2(8, 8)), Color(BROWN, 0.3))
	draw_texture_rect(t, Rect2(at, size_), false)
	if painted:
		draw_rect(Rect2(at - Vector2(4, 4), size_ + Vector2(8, 8)), Color("5a3a1e"), false, 8.0)
		draw_rect(Rect2(at - Vector2(9, 9), size_ + Vector2(18, 18)), Color("d9a441"), false, 2.0)

## A thin line with a small red diamond in the middle.
func _rule(x0: float, x1: float, y: float) -> void:
	var m := (x0 + x1) / 2
	draw_line(Vector2(x0, y), Vector2(m - 16, y), Color(FADED, 0.7), 2.0)
	draw_line(Vector2(m + 16, y), Vector2(x1, y), Color(FADED, 0.7), 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(m, y - 7), Vector2(m + 7, y), Vector2(m, y + 7), Vector2(m - 7, y)]), Color(RUST, 0.9))
