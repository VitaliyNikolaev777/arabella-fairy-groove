extends "res://ui/ui_layer.gd"
## The short lines that come and go over the credits' road, evenly spaced.

var lines: Array = []
var ms := 26000.0
var shown := true
var _t := -1.0

func start() -> void:
	_t = 0.0

func _process(dt: float) -> void:
	if _t >= 0.0:
		_t += dt * 1000.0
	queue_redraw()

func _draw() -> void:
	if lines.is_empty() or not shown:
		return
	write("%s  %s" % [Inp.label("use"), Lang.t("hide the text and look at the picture")], W() - 28, 20, 26, Color(CREAM, 0.9), {"edge": 6, "ox": 1.0})
	var stay := maxf(1500.0, ms / (lines.size() + 1) - 2200.0)
	for n in lines.size():
		var age := _t - ms * (n + 0.25) / (lines.size() + 0.5)
		if _t < 0.0 or age < 0.0 or age > stay + 1400.0:
			continue
		var alpha := clampf(minf(age / 700.0, (stay + 1400.0 - age) / 700.0), 0.0, 1.0)
		write(str(lines[n]), W() / 2, H() - 150, 40, Color(CREAM, alpha), {"style": "italic", "edge": 8, "width": W() * 0.7, "align": CENTER, "ox": 0.5, "oy": 0.5})
