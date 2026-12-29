extends RefCounted
## The parchment frame at any size, as one mesh out of its painting (assets/story/ui-frames/dialogue.png). The corners are kept whole. Between them
## the rails run on from where the corner's own rail stops, back and forth over the longest clean stretch of the painting, so no two pieces
## meet that did not meet in the painting. The torn paper at the rails fades into the paper in the middle.

## Where in the painting (pixels): the frame's outer edges, and where the corners stop.
const X0 := 45.0
const X1 := 123.0
const X2 := 350.0
const X3 := 428.0
const Y0 := 179.0
const Y1 := 225.0
const Y2 := 294.0
const Y3 := 368.0
## How deep each rail is, torn paper included, and how far past that it fades away.
const TOP := 22.0
const SIDE := 24.0
const BOT := 36.0
const FADE := 16.0
const PAPER := Rect2(124, 212, 216, 104)
const MIDDLE := 235.0          # the turnip hangs here

var points := PackedVector2Array()
var uvs := PackedVector2Array()
var colours := PackedColorArray()
var order := PackedInt32Array()

var _s := 1.0
var _size := Vector2.ONE
var _tint := Color.WHITE

static var _made := {}

## The scale to draw it at: a narrow panel gets a finer frame, so that the painting always fits between its corners uncut.
static func scale_for(width: float, s: float) -> float:
	return minf(s, width / 387.0)

static func of(size_: Vector2, s: float, painting: Vector2, alpha: float) -> RefCounted:
	var key := [size_, s, snappedf(alpha, 0.01)]
	if not _made.has(key):
		if _made.size() > 60:
			_made.clear()
		var p: RefCounted = new()
		p._build(size_, s, painting, alpha)
		_made[key] = p
	return _made[key]

func _build(size_: Vector2, s: float, painting: Vector2, alpha: float) -> void:
	_s = s
	_size = painting
	_tint = Color(1, 1, 1, alpha)
	var w := size_.x
	var h := size_.y
	_paper(Rect2(SIDE * s, TOP * s, w - SIDE * 2 * s, h - (TOP + BOT) * s))
	var l := (X1 - X0) * s
	var t := (Y1 - Y0) * s
	var b := (Y3 - Y2) * s
	# the sides
	for x in _runs(Y1, Y2, Y1, Y2, h - t - b):
		_rail_v(t + x[0], t + x[1], x[2], x[3], 0.0, X0, 1.0, x[4], x[5])
		_rail_v(t + x[0], t + x[1], x[2], x[3], w, X3, -1.0, x[4], x[5])
	# the foot
	for x in _runs(X1, X2, X1, X2, w - l * 2):
		_rail_h(l + x[0], l + x[1], x[2], x[3], h, Y3, -1.0, BOT, x[4], x[5])
	# the head: the painting's own middle under the turnip, and rail between that and the corners
	var from := w / 2 - (MIDDLE - X1) * s
	var to := w / 2 + (X2 - MIDDLE) * s
	_rail_h(from, to, X1, X2, 0.0, Y0, 1.0, TOP, 1.0, 1.0)
	for x in _runs(X1, X1, 97.0, 130.0, from - l):
		_rail_h(l + x[0], l + x[1], x[2], x[3], 0.0, Y0, 1.0, TOP, x[4], x[5])
	for x in _runs(X2, X2, 343.0, 375.0, w - l - to):
		_rail_h(to + x[0], to + x[1], x[2], x[3], 0.0, Y0, 1.0, TOP, x[4], x[5])
	# the corners; their paper fades as the rails' does, but never through the brass or the leaves
	var head := [[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 0.6, 0], [1, 1, 0, 0]]
	var foot := [[1, 1, 0, 0, 0], [1, 1, 1, 0.5, 0], [1, 1, 1, 1, 0], [1, 1, 1, 1, 1], [1, 1, 1, 1, 1]]
	_corner([45, 69, 85, 123], [179, 201, 217, 225], head, Vector2(0, 0), Vector2(X0, Y0))
	_corner([428, 404, 388, 350], [179, 201, 217, 225], head, Vector2(w, 0), Vector2(X3, Y0))
	_corner([45, 69, 85, 113, 123], [294, 299, 316, 332, 368], foot, Vector2(0, h), Vector2(X0, Y3))
	_corner([428, 404, 388, 356, 350], [294, 299, 316, 332, 368], foot, Vector2(w, h), Vector2(X3, Y3))
	_crest(w)

## How to cover `room` screen pixels, entering the painting at `a` and leaving it at `b`, turning round between `low` and `high` as often as it
## takes: [from, to, painting from, painting to, alpha at the start, alpha at the end], the first two in screen pixels.
func _runs(a: float, b: float, low: float, high: float, room: float) -> Array:
	var out: Array = []
	var long := room / _s
	if long <= 0.01:
		return out
	var extra := long - (b - a)
	if extra < 0.0:   # shorter than the painting: half from each end, one melting into the other
		var half := long / 2
		var melt := minf(8.0, half)
		out.append([0.0, (half + melt) * _s, a, a + half + melt, 1.0, 1.0])
		out.append([(half - melt) * _s, (half + melt) * _s, b - half - melt, b - half + melt, 0.0, 1.0])
		out.append([(half + melt) * _s, room, b - half + melt, b, 1.0, 1.0])
		return out
	var there := maxi(1, ceili(extra / (2.0 * (high - low)))) if extra > 0.01 else 0
	var swing := extra / (2.0 * there) if there > 0 else 0.0
	var stops: Array = [a]
	if there > 0:
		var top := minf(high, maxf(b, a + swing))
		for n in there:
			stops.append(top)
			stops.append(top - swing)
	stops.append(b)
	var at := 0.0
	for i in stops.size() - 1:
		var step := absf(stops[i + 1] - stops[i])
		if step > 0.001:
			out.append([at * _s, (at + step) * _s, stops[i], stops[i + 1], 1.0, 1.0])
			at += step
	return out

## A piece of rail that lies along the top or the foot: `edge` is the outer edge on the screen, `inward` which way the paper is.
func _rail_h(x0: float, x1: float, u0: float, u1: float, edge: float, v: float, inward: float, deep: float, a0: float, a1: float) -> void:
	var m := inward * _s
	_quad(Vector2(x0, edge), Vector2(x1, edge + deep * m), Vector2(u0, v), Vector2(u1, v + deep * inward), [a0, a1, a1, a0])
	_quad(Vector2(x0, edge + deep * m), Vector2(x1, edge + (deep + FADE) * m), Vector2(u0, v + deep * inward), Vector2(u1, v + (deep + FADE) * inward), [a0, a1, 0.0, 0.0])

func _rail_v(y0: float, y1: float, v0: float, v1: float, edge: float, u: float, inward: float, a0: float, a1: float) -> void:
	var m := inward * _s
	_quad(Vector2(edge, y0), Vector2(edge + SIDE * m, y1), Vector2(u, v0), Vector2(u + SIDE * inward, v1), [a0, a0, a1, a1])
	_quad(Vector2(edge + SIDE * m, y0), Vector2(edge + (SIDE + FADE) * m, y1), Vector2(u + SIDE * inward, v0), Vector2(u + (SIDE + FADE) * inward, v1), [a0, 0.0, 0.0, a1])

## The paper: every other sheet turned over, so that the edges meet themselves.
func _paper(r: Rect2) -> void:
	var tile := PAPER.size * _s
	var rows := ceili(r.size.y / tile.y - 0.001)
	var cols := ceili(r.size.x / tile.x - 0.001)
	for j in rows:
		for i in cols:
			var from := Vector2(i, j) * tile
			var to := (from + tile).min(r.size)
			var a := (to - from) / _s
			var u0 := PAPER.position.x if i % 2 == 0 else PAPER.end.x
			var v0 := PAPER.position.y if j % 2 == 0 else PAPER.end.y
			_quad(r.position + from, r.position + to, Vector2(u0, v0), Vector2(u0 + a.x * (1 if i % 2 == 0 else -1), v0 + a.y * (1 if j % 2 == 0 else -1)), [1.0, 1.0, 1.0, 1.0])

func _corner(xs: Array, ys: Array, seen: Array, at: Vector2, from: Vector2) -> void:
	for j in ys.size() - 1:
		for i in xs.size() - 1:
			var p := Vector2(xs[i], ys[j])
			var q := Vector2(xs[i + 1], ys[j + 1])
			_quad(at + (p - from) * _s, at + (q - from) * _s, p, q, [seen[j][i], seen[j][i + 1], seen[j + 1][i + 1], seen[j + 1][i]])

func _crest(w: float) -> void:
	_quad(Vector2(w / 2 - 180 * _s, -75 * _s), Vector2(w / 2 + 180 * _s, 0), Vector2(55, 104), Vector2(415, Y0), [1.0, 1.0, 1.0, 1.0])
	# the turnip's tip and the two leaves hang a little lower than the rail
	_quad(Vector2(w / 2 - 85 * _s, TOP * _s), Vector2(w / 2 + 85 * _s, 27 * _s), Vector2(150, Y0 + TOP), Vector2(320, Y0 + 27), [1.0, 1.0, 1.0, 1.0])

## alphas go round from the top left: top left, top right, bottom right, bottom left
func _quad(p: Vector2, q: Vector2, a: Vector2, b: Vector2, alphas: Array) -> void:
	var n := points.size()
	points.append_array([p, Vector2(q.x, p.y), q, Vector2(p.x, q.y)])
	uvs.append_array([a / _size, Vector2(b.x, a.y) / _size, b / _size, Vector2(a.x, b.y) / _size])
	for x: float in alphas:
		colours.append(Color(_tint, _tint.a * x))
	order.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
