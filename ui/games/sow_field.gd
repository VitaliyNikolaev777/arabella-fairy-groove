extends "res://ui/games/small_game.gd"
## Forty tiles between two farms (pip_10). Nothing can go wrong: each press sows one, and Pip keeps pace in the next row.

const COLS := 10

var _n: int
var _sown := 0
var _pip := 0
var _t := 0.0
var _said := ""

func _init(n: int) -> void:
	super()
	_n = n
	title = words("sow.title")
	how = words("sow.how")

func step(dt: float) -> Variant:
	if left_early():
		return false
	_t += dt
	if _pip < _sown and _t > 0.12:
		_pip += 1
		_t = 0.0
	if agreed():
		_sown += 1
		Sfx.play("sow-row", 0.7)
		if _sown % 8 == 0:
			var l: Dictionary = Story.line_at("bark.pip_10.rows", _sown / 8 - 1)
			if not l.is_empty():
				_said = "%s: %s" % [l["who"], l["text"]]
	return true if _sown >= _n else null

func paint() -> void:
	var rows := int(ceil(_n / float(COLS)))
	var cell := minf(110.0, (W() - 300.0) / COLS)
	var x0 := W() / 2 - COLS * cell / 2 + cell / 2
	var y0 := H() / 2 - 60
	for i in _n:
		var at := Vector2(x0 + i % COLS * cell, y0 + i / COLS * cell * 1.5)
		picture("st-minigame-seed-pot", at, cell * 0.55, 1.0 if i < _sown else 0.25)
		picture("st-minigame-seed-pot", at + Vector2(0, cell * 0.7), cell * 0.45, 1.0 if i < _pip else 0.15, 0.0, Color("b8e986"))
	say(W() / 2, y0 + rows * cell * 1.5 + 30, words("sow.count", {"sown": _sown, "all": _n}), 34, GOLD)
	say(W() / 2, y0 - 150, _said, 28)
