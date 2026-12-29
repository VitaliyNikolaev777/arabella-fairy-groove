extends Control
## What every part of the interface is drawn with: the colours, the fonts, writing, the painted frames cut out of their cells,
## and the parchment panel at any size. Each layer of the Hud (bars, lists, dialogue, letters, small games...) extends this,
## draws itself in _draw(), and is drawn again every frame.

const INK := Color("00011e")
const CREAM := Color("ece6d6")
const DIM := Color("a7a3c2")
const AMBER := Color("ef9242")
const GOLD := Color("ffe7ab")
# ink for writing on parchment
const BROWN := Color("3b2313")
const RUST := Color("a5371f")
const FADED := Color("7a5c3d")

const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT

const F := "st-ui-frames-"
## The painted part of each frame inside its 472 px cell.
const TRIM := {"slot": Rect2(102, 85, 267, 302), "slot-selected": Rect2(102, 85, 267, 302), "gauge-trough": Rect2(15, 166, 441, 140), "nameplate": Rect2(76, 165, 320, 142), "cursor": Rect2(152, 177, 167, 118)}
## The parchment frame at any size.
const Parchment := preload("res://ui/parchment.gd")
const PAD_GLYPH := {
	"A": "south-plain", "B": "east-plain", "X": "west-plain", "Y": "north-plain", "L1": "bumper-left", "R1": "bumper-right", "L2": "trigger-left", "R2": "trigger-right",
	"View": "view", "Menu": "menu", "L3": "stick-press", "R3": "stick-press", "Up": "dpad-up", "Down": "dpad-down", "Left": "dpad-left", "Right": "dpad-right",
}

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## The size of the screen in the game's own pixels: 1920 x 1080, or 1920 x 1200 on a Steam Deck.
func W() -> float:
	return get_viewport_rect().size.x
func H() -> float:
	return get_viewport_rect().size.y

# ---- fonts ----
static var _fonts := {}

## "" plain, "bold", "italic", "bold_italic", "motto" (bold, letters set apart).
static func font(style := "") -> Font:
	if _fonts.is_empty():
		var plain := _load_font("400")
		var bold := _load_font("700")
		_fonts[""] = _variant(plain, 0.0, 0)
		_fonts["bold"] = _variant(bold, 0.0, 0)
		# There is no italic file: the letters are leaned over, as a browser does.
		_fonts["italic"] = _variant(plain, 0.2, 0)
		_fonts["bold_italic"] = _variant(bold, 0.2, 0)
		_fonts["motto"] = _variant(bold, 0.0, 5)
	return _fonts[style]

static func _load_font(weight: String) -> Font:
	var f: FontFile = load("res://assets/fonts/alegreya-latin-%s-normal.woff2" % weight)
	var more: Array[Font] = []
	# accents, then Japanese, then the small triangles and the heart (assets/fonts/symbols.ttf, made for this game)
	for name_ in ["alegreya-latin-ext-%s-normal.woff2" % weight, "noto-serif-jp-japanese-%s-normal.woff2" % weight, "symbols.ttf"]:
		if ResourceLoader.exists("res://assets/fonts/" + name_):
			more.append(load("res://assets/fonts/" + name_))
	f.fallbacks = more
	return f

static func _variant(base: Font, lean: float, apart: int) -> Font:
	var v := FontVariation.new()
	v.base_font = base
	v.variation_transform = Transform2D(Vector2(1, lean), Vector2(0, 1), Vector2.ZERO)
	# a browser draws letters a shade heavier than Godot does; this is what the Phaser game's text looked like
	v.variation_embolden = 0.15
	v.spacing_glyph = apart
	return v

# ---- writing ----
# Every place and size on these pages was settled in the Phaser game, whose lines are measured from the top of a capital with an
# accent to the foot of a "g". The same is done here (measured in the running game), so its numbers can be used as they stand.
const RISE := {"": 0.82, "bold": 0.851, "italic": 0.82, "bold_italic": 0.851, "motto": 0.851}
const FALL := 0.269

static var _paras := {}

## A laid-out piece of text; kept, because every page is drawn afresh each frame. `width` 0 for no wrapping.
static func para(text: String, size_: int, style := "", width := 0.0, trim := false) -> TextParagraph:
	var key := "%s|%d|%s|%d|%s" % [text, size_, style, int(width), trim]
	if _paras.has(key):
		return _paras[key]
	if _paras.size() > 900:
		_paras.clear()
	var f := font(style)
	if Lang.lang == "ja" and width > 0.0:
		text = wrap_ja(text, width, f, size_)
	var p := TextParagraph.new()
	var how := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	if trim:
		# trimming would swallow the empty lines, so an unseen character stands in them
		text = text.replace("\n\n", "\n\u2060\n").replace("\n\n", "\n\u2060\n")
		how |= TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	p.break_flags = how
	p.width = width if width > 0.0 else -1.0
	p.add_string(text, f, size_)
	_paras[key] = p
	return p

const NO_START := "、。，．,.!?！？:;：；）)」』】〕〉》ー～…‥・ゃゅょっぁぃぅぇぉャュョッァィゥェォ々"
static var _ja_units: RegEx
## Line breaking for Japanese, which has no spaces: break between any two characters, but keep Latin words and numbers whole
## and never start a line with a closing mark or a small kana.
static func wrap_ja(text: String, width: float, f: Font, size_: int) -> String:
	if _ja_units == null:
		_ja_units = RegEx.create_from_string("[A-Za-z0-9À-ÿ'’%+\\-#&]+|\\s+|[\\s\\S]")
	var out: Array = []
	for par in text.split("\n"):
		var cur := ""
		for m in _ja_units.search_all(par):
			var u := m.get_string()
			if cur != "" and not NO_START.contains(u[0]) and u.strip_edges() != "" and f.get_string_size(cur + u, LEFT, -1, size_).x > width:
				out.append(cur.strip_edges(false, true))
				cur = u
			else:
				cur += u
		out.append(cur)
	return "\n".join(out)

## Write in the language being played. (x, y) is the top left; `o` may hold
## style ("bold"...), width (wrap to it), align (of several lines), gap (extra between lines), edge (thickness of the dark outline),
## edge_colour, ox and oy (which part of the text sits on the point: 0.5 the middle, 1 the right or the foot).
## Returns the size it took.
func write(text: String, x: float, y: float, size_: int, colour: Color, o := {}) -> Vector2:
	return _laid(text, x, y, size_, colour, o, true)

## How much room write() would take.
func measure(text: String, size_: int, o := {}) -> Vector2:
	return _laid(text, 0, 0, size_, BROWN, o, false)

func _laid(text: String, x: float, y: float, size_: int, colour: Color, o: Dictionary, really: bool) -> Vector2:
	if text == "":
		return Vector2.ZERO
	var style: String = o.get("style", "")
	var align: int = o.get("align", LEFT)
	var edge: float = o.get("edge", 0.0)
	var p := para(Lang.t(text), size_, style, o.get("width", 0.0), align != LEFT)
	var n := p.get_line_count()
	var wide := 0.0
	for i in n:
		wide = maxf(wide, p.get_line_width(i))
	var rise: float = RISE[style] * size_
	var step := rise + FALL * size_ + edge
	var gap: float = o.get("gap", 0.0)
	var got := Vector2(wide + edge, n * step + (n - 1) * gap)
	if not really:
		return got
	var left := x - got.x * float(o.get("ox", 0.0)) + edge / 2.0
	var top := y - got.y * float(o.get("oy", 0.0)) + edge / 2.0
	var ci := get_canvas_item()
	# all the outlines first, so that no line's edge lies over the letters of the one above
	for pass_ in ([0, 1] if edge > 0.0 else [1]):
		for i in n:
			var room := wide - p.get_line_width(i)
			var at := Vector2(left + (room / 2.0 if align == CENTER else (room if align == RIGHT else 0.0)), top + rise + i * (step + gap) - p.get_line_ascent(i))
			if pass_ == 0:
				var e: Color = o.get("edge_colour", INK)
				p.draw_line_outline(ci, at, i, int(edge * EDGE_SCALE), Color(e, e.a * colour.a))
			else:
				p.draw_line(ci, at, i, colour)
	return got

## Godot counts an outline's thickness differently from a browser's stroke.
const EDGE_SCALE := 1.7

func line_count(text: String, size_: int, width: float) -> int:
	return para(Lang.t(text), size_, "", width).get_line_count()

# ---- pictures ----
## A picture by name, its middle at `centre`, drawn `size_` across (a number for a square, or a Vector2).
func picture(key: String, centre: Vector2, size_: Variant, alpha := 1.0, turn := 0.0, tint := Color.WHITE) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	var s: Vector2 = size_ if size_ is Vector2 else Vector2(size_, size_)
	draw_set_transform(centre, turn)
	draw_texture_rect(t, Rect2(-s / 2.0, s), false, Color(tint, alpha))
	draw_set_transform(Vector2.ZERO)

## A frame's painted part, drawn into a rectangle.
func frame(piece: String, dst: Rect2) -> void:
	var t := Tex.tex(F + piece)
	if t:
		draw_texture_rect_region(t, dst, TRIM[piece])

## A wooden slot whose square is (x, y, size_, size_); the leaves stand a little above it.
func slot_frame(x: float, y: float, size_: float, on: bool) -> void:
	var tall := size_ * 302.0 / 267.0
	frame("slot-selected" if on else "slot", Rect2(x, y + size_ - tall, size_, tall))

static var _boxes := {}
## A plain card with round corners and perhaps a border.
func card(r: Rect2, fill: Color, radius := 14, border := Color.TRANSPARENT, thick := 0) -> void:
	var key := [fill, radius, border, thick]
	if not _boxes.has(key):
		var made := StyleBoxFlat.new()
		made.bg_color = fill
		made.set_corner_radius_all(radius)
		made.border_color = border
		made.set_border_width_all(thick)
		_boxes[key] = made
	draw_style_box(_boxes[key], r.grow(thick / 2.0))   # the border straddles the edge

## How far the paper starts inside a panel drawn at this scale.
func panel_pad(s: float) -> float:
	return roundf(40 * s)

## The parchment panel at any size.
func panel(r: Rect2, s: float, alpha := 1.0) -> void:
	var t := Tex.tex(F + "dialogue")
	if t == null:
		draw_rect(r, Color("e9d8b0"))
		draw_rect(r, AMBER, false, 4.0)
		return
	var size_ := Vector2(maxf(r.size.x, roundf(78 * s) * 2 + 20), maxf(r.size.y, roundf(46 * s) + roundf(74 * s) + 10)).round()
	var p := Parchment.of(size_, Parchment.scale_for(size_.x, s), t.get_size(), alpha)
	draw_set_transform(r.position.round())
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), p.order, p.points, p.colours, p.uvs, PackedInt32Array(), PackedFloat32Array(), t.get_rid())
	draw_set_transform(Vector2.ZERO)

## The picture for a button name as the prompts print it: { tex, cap }, or {} when there is none.
## Keys are a blank cap with the key's name set on top.
func glyph_for(label: String) -> Dictionary:
	if Inp.device == "pad":
		return {"tex": "st-glyphs-" + str(PAD_GLYPH[label]), "cap": ""} if PAD_GLYPH.has(label) else {}
	if label.length() > 6:
		return {}
	return {"tex": "st-glyphs-key-" + ("space" if label == "Space" else ("wide" if label.length() > 1 else "small")), "cap": "" if label == "Space" else label}

