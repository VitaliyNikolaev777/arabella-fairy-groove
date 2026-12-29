extends "res://ui/games/small_game.gd"
## lumi_07: turn two rings until the sky is sharp.

var _a := randf_range(70.0, 250.0)
var _b := -randf_range(60.0, 240.0)
var _steady := 0.0
var _tick := 0.0

func _init() -> void:
	super()
	title = words("rings.title")
	how = words("rings.how")

## How far a ring still is from upright, in degrees.
func _err(v: float) -> float:
	return absf(rad_to_deg(wrapf(deg_to_rad(v), -PI, PI)))

func step(dt: float) -> Variant:
	if left_early():
		return false
	var m := Inp.move()   # the keys, the d-pad or the stick
	_a += m.x * dt * 70.0
	_b += m.y * dt * 70.0
	_tick -= dt
	if m != Vector2.ZERO and _tick <= 0.0:
		Sfx.play("lens-click", 0.4)
		_tick = 0.16
	_steady = _steady + dt if _err(_a) < 7.0 and _err(_b) < 7.0 else 0.0
	if _steady > 0.6:
		Sfx.play("puzzle-solved")
		return true
	return null

func paint() -> void:
	var c := Vector2(W() / 2, H() / 2 + 70)
	var size_ := minf(620.0, H() - 330.0)
	var blur := minf(1.0, (_err(_a) + _err(_b)) / 120.0)
	for i in 14:
		var at := c + Vector2(cos(i * 2.4) * (0.08 + (i * 37 % 100) / 100.0 * 0.26), sin(i * 2.4) * (0.08 + (i * 53 % 100) / 100.0 * 0.26)) * size_
		picture("st-minigame-star-bright", at, 60 + blur * 90 * (1 + i % 3), 1.0 - blur * 0.85)
	picture("st-minigame-2-ring-outer", c, size_, 1.0, deg_to_rad(_a))
	picture("st-minigame-2-ring-inner", c, size_, 1.0, deg_to_rad(_b))
