class_name Bark
extends Node2D
## A few words over someone's head, in a speech bubble so they can be read against any ground: cream paper, dark ink,
## a small tail pointing at the speaker, the edge in the speaker's colour. Kept inside the picture; fades after a moment.
## (bark() and `speaking` in Game/src/world/actors.ts.)
##
##   Bark.say(place, x, y, "Hmph.")                       # x, y: where the speaker's feet are
##   Bark.say(place, x, y - Npc.head_lift(id), text, "#d8f0ff")

## When the last spoken bubble will have gone (Time.get_ticks_msec): a tip in the frame waits while somebody's words are up.
static var speaking_until := 0

const SIZE := 26
const INK := Color("2a1630")

var _text := ""
var _told := false
var _edge := Color("fff2d0")
var _w := 0.0
var _h := 0.0
var _tail := 0.0
var _font: Font
var _near: Node2D       # whoever spoke: the bubble moves with her, so it does not hang where she was when she walks on
var _near0 := Vector2.ZERO
var _at0 := Vector2.ZERO
var _beside := 0        # -1, 1: no room over her head, so the bubble is at that side of her
var _inner: Node2D      # does the fading and rising, while this node is moved with the speaker

## `told`: a sentence of narration, not speech: a plain caption card without a tail.
static func say(parent: Node, x: float, y: float, text: String, colour: Variant = "#fff2d0", told := false) -> void:
	if text == "" or parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	speaking_until = Time.get_ticks_msec() + 3800
	var b := Bark.new()
	b._text = Lang.t(text)
	b._told = told
	b._edge = colour if colour is Color else Color(str(colour))
	b._near = null if told else _speaker(parent, x, y)
	parent.add_child(b)
	b._begin(x, y)

## The part of the world that is on the screen.
static func view_of(node: CanvasItem) -> Rect2:
	return node.get_canvas_transform().affine_inverse() * node.get_viewport_rect()

## Where an actor's feet are. Arabella keeps them in px, py; everyone else in x, y.
static func feet(a: Object) -> Vector2:
	return Vector2(a.px, a.py) if "px" in a else Vector2(a.x, a.y)

static func _speaker(parent: Node, x: float, y: float) -> Node2D:
	if not parent.has_method("sorted_layer"):
		return null
	var best: Node2D = null
	var best_d := INF
	for a in parent.sorted_layer().get_children():
		if not ("px" in a or "x" in a):
			continue
		var f := feet(a)
		if absf(f.x - x) < 40 and absf(f.y - y) < 200 and f.distance_to(Vector2(x, y)) < best_d:
			best = a
			best_d = f.distance_to(Vector2(x, y))
	return best

func _begin(x: float, y: float) -> void:
	z_index = 1000
	_font = Hud.get("_font") if Hud.get("_font") else ThemeDB.fallback_font
	var words := _font.get_multiline_string_size(_text, HORIZONTAL_ALIGNMENT_CENTER, 560.0 if _told else 430.0, SIZE)
	_w = ceilf(words.x) + 36
	_h = ceilf(words.y) + 22
	_at0 = Vector2(x, y - 268)
	var v := view_of(self)
	if _at0.y < v.position.y + _h + 40:   # it would be pushed down over her face
		_beside = _free_side(x, v)
		_at0 = Vector2(x + _beside * (_w / 2 + 84), maxf(_at0.y + 150, v.position.y + _h + 24))
	_at0 = _inside(_at0)
	_tail = clampf(x - _at0.x, -_w / 2 + 26, _w / 2 - 26)
	position = _at0.round()
	if _near:
		_near0 = feet(_near)
	_inner = Node2D.new()
	_inner.modulate.a = 0.0
	_inner.draw.connect(_paint)
	add_child(_inner)
	var come := create_tween().set_parallel()
	come.tween_property(_inner, "modulate:a", 1.0, 0.14)
	come.tween_property(_inner, "position:y", -8.0, 0.14)
	# longer words stay longer
	var stay := ((2400 if _told else 1700) + maxi(0, _text.length() - 24) * 34) / 1000.0
	var go := create_tween()
	go.tween_interval(stay)
	go.tween_property(_inner, "position:y", -48.0, 0.45)
	go.parallel().tween_property(_inner, "modulate:a", 0.0, 0.45)
	go.tween_callback(queue_free)

## The nearest place for the bubble's foot at which the whole of it is on the screen and clear of the gauges.
func _inside(p: Vector2) -> Vector2:
	var v := view_of(self)
	var left := v.position.x + _w / 2 + 12
	return Vector2(clampf(p.x, left, maxf(left, v.end.x - _w / 2 - 12)), maxf(p.y, v.position.y + _h + (12 if _beside else 96)))

## The side of the speaker with room for the bubble: away from Arabella, and not under the gauges at the upper left.
func _free_side(x: float, v: Rect2) -> int:
	var need := _w + 100
	var left := x - need > v.position.x + 380
	var right := x + need < v.end.x
	var her: Variant = Stage.place.get("player") if Stage.place else null
	var away := -1 if her and her.px > x + 10 else 1
	if left and right:
		return away
	return 1 if right or not left else -1

func _process(_dt: float) -> void:
	if _near and is_instance_valid(_near):
		position = _inside(_at0 + feet(_near) - _near0).round()

func _box(r: Rect2, colour: Color, corner: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colour
	sb.set_corner_radius_all(corner)
	_inner.draw_style_box(sb, r)

func _paint() -> void:
	var dark := Color(0.11, 0.043, 0.122, 0.9)
	var paper := Color("e9e1f4") if _told else Color("fff6dc")
	_box(Rect2(-_w / 2 - 3, -_h - 3, _w + 6, _h + 6), dark, 8 if _told else 16)
	if not _told and _beside == 0:
		_inner.draw_colored_polygon(PackedVector2Array([Vector2(_tail - 15, 0), Vector2(_tail + 15, 0), Vector2(_tail, 22)]), dark)
	_box(Rect2(-_w / 2, -_h, _w, _h), _edge, 14)
	_box(Rect2(-_w / 2 + 3, -_h + 3, _w - 6, _h - 6), paper, 5 if _told else 11)
	if _beside:   # the tail points at her from the side
		if not _told:
			var ex := -_beside * _w / 2
			_inner.draw_colored_polygon(PackedVector2Array([Vector2(ex, -_h / 2 - 15), Vector2(ex, -_h / 2 + 15), Vector2(ex - _beside * 22, -_h / 2)]), dark)
			_inner.draw_colored_polygon(PackedVector2Array([Vector2(ex + _beside * 4, -_h / 2 - 10), Vector2(ex + _beside * 4, -_h / 2 + 10), Vector2(ex - _beside * 15, -_h / 2)]), paper)
	elif not _told:
		_inner.draw_colored_polygon(PackedVector2Array([Vector2(_tail - 10, -4), Vector2(_tail + 10, -4), Vector2(_tail, 15)]), paper)
	_inner.draw_multiline_string(_font, Vector2(-_w / 2 + 16, -_h + 11 + _font.get_ascent(SIZE)), _text, HORIZONTAL_ALIGNMENT_CENTER, _w - 32, SIZE, -1, INK)
