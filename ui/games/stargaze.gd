extends "res://ui/games/small_game.gd"
## The Greater Arabella as she was drawn, seen through the telescope (lumi_07) until a button is pressed.

var order: Array
var area := Rect2()        # where the chart lies; empty for the whole view of the telescope
var _t := 0.0

func _init(stars: Array) -> void:
	super()
	order = stars

func step(dt: float) -> Variant:
	if _t == 0.0:
		Sfx.play("constellation", 0.5)
	_t += dt
	if _t > 0.4 and ["interact", "use", "hop", "menu"].any(func(a: String) -> bool: return Inp.pressed(a)):
		return true
	return null

func _draw() -> void:
	var r := area if area.has_area() else Rect2(W() * 0.14, 200, W() * 0.72, H() - 330)
	preload("res://ui/games/constellation.gd").paint_sky(self, order, r, 56, 90)
