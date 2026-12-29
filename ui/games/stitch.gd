extends "res://ui/games/small_game.gd"
## Stitch along the dots: press the directions in the order shown. Three slips and the thread is out.

const GLYPH := {"up": "▲", "right": "▶", "down": "▼", "left": "◀"}

var _seq: Array = []
var _slipped: Array = []     # marks that went red
var _at := 0

func _init(n: int) -> void:
	super()
	title = words("stitch.title")
	how = words("stitch.how")
	for i in n:
		_seq.append(GLYPH.keys().pick_random())

func step(_dt: float) -> Variant:
	if left_early():
		return false
	for d: String in GLYPH:
		if not Inp.pressed(d):
			continue
		if d == _seq[_at]:
			_at += 1
			Sfx.play("stitch")
			if _at >= _seq.size():
				return true
		else:
			Sfx.play("ui-error")
			_slipped.append(_at)
			if _slipped.size() >= 3:
				return false
		break
	return null

func paint() -> void:
	var n := _seq.size()
	var gap := minf(150.0, (W() - 300.0) / n)
	var x0 := W() / 2 - gap * (n - 1) / 2
	var y := H() / 2 + 30
	picture("st-minigame-2-stitch-dots", Vector2(W() / 2, y + 90), Vector2(gap * n, gap * n * 0.2))
	for i in n:
		say(x0 + i * gap, y - 40, GLYPH[_seq[i]], 76, Color("7fd08a") if i < _at else (Color("e0603a") if i in _slipped else CREAM))
	picture("st-minigame-needle-thread", Vector2(x0 + mini(_at, n - 1) * gap, y + 90), 120)
