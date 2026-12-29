extends "res://ui/games/small_game.gd"
## A thing just made or found, held up to be looked at until a button is pressed.

var _tex: String
var _t := 0.0

func _init(tex: String, name_: String, under: String) -> void:
	super()
	_tex = tex
	title = name_
	how = under

func step(dt: float) -> Variant:
	_t += dt
	if _t > 0.7 and ["interact", "use", "hop", "menu"].any(func(a: String) -> bool: return Inp.pressed(a)):
		return true
	return null

func paint() -> void:
	var size_ := minf(520.0, H() - 420.0)
	var come := clampf(_t / 0.42, 0.0, 1.0)
	var grown := 1.0 + 2.7 * pow(come - 1.0, 3) + 1.7 * pow(come - 1.0, 2)   # springs a little past its size and settles
	picture(_tex, Vector2(W() / 2, 230 + size_ / 2), size_ * (0.6 + 0.4 * grown), come)
