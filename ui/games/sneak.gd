extends "res://ui/games/small_game.gd"
## Past the shopkeeper (pip_09): walk while his back is turned, stand still when he looks.

const KEEPER := {"away": "ch-barnaby-back-1", "turning": "ch-barnaby-left-think", "looking": "ch-barnaby-front-1"}

var _phase := "away"
var _left := 2.2          # seconds this phase still lasts
var _at := 0.0            # how far along the stalls she is, 0 to 1
var _t := 0.0
var _step := 0.0
var _moving := false

func _init() -> void:
	super()
	title = words("sneak.title")
	how = words("sneak.how")

func step(dt: float) -> Variant:
	if left_early():
		return false
	_left -= dt
	_t += dt
	if _left <= 0.0:
		match _phase:
			"away":
				_phase = "turning"
				_left = 0.55
				Sfx.play("ui-move", 0.7)
			"turning":
				_phase = "looking"
				_left = randf_range(0.9, 1.7)
			_:
				_phase = "away"
				_left = randf_range(1.3, 2.9)
	_moving = Inp.move().x > 0.3
	if _moving and _phase == "looking":
		Sfx.play("sneak-caught")
		return false
	if _moving:
		_at += dt * 0.17
		_step -= dt
		if _step <= 0.0:
			Sfx.play("sneak-step", 0.6)
			_step = 0.3
	if _at >= 1.0:
		Sfx.play("part-fit")
		return true
	return null

func paint() -> void:
	var y := H() / 2 + 120
	var x0 := W() * 0.18
	var x1 := W() * 0.82
	var x := x0 + (x1 - x0) * minf(1.0, _at)
	draw_rect(Rect2(x0 - 6, y + 96, x1 - x0 + 12, 16), Color(Color("1c1430"), 0.9))
	draw_rect(Rect2(x0, y + 100, x - x0, 8), Color("e0603a") if _phase == "looking" else Color("7fd08a"))
	picture(KEEPER[_phase], Vector2(W() / 2, H() / 2 - 110), 260)
	var me := "ch-arabella-right-" + ("walk-%d" % (1 + int(_t * 8.0) % 4) if _moving else "crouch")
	picture(me if Tex.exists(me) else "ch-arabella-right-idle", Vector2(x, y), 170)
	picture("st-book-covers-bloom-roll", Vector2(x1 + 60, y), 110)
	say(W() / 2, y + 130, words("sneak." + _phase), 30, GOLD)
