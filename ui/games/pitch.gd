extends "res://ui/games/small_game.gd"
## Two wings, two notes: slide yours until the beating stops.

var _target := randf_range(0.2, 0.8)
var _p := 0.0
var _steady := 0.0
var _done := 0
var _time := 40.0
var _hum := 0.0

func _init() -> void:
	super()
	title = words("pitch.title")
	how = words("pitch.how")
	_p = 0.1 if _target > 0.5 else 0.9

func step(dt: float) -> Variant:
	if left_early():
		return false
	_p = clampf(_p - Inp.move().y * dt * 0.32, 0.0, 1.0)
	_time -= dt
	_hum -= dt
	if _hum <= 0.0:
		Sfx.play("wisp-hum", 0.25, pow(2.0, (_p - _target) * 900.0 / 1200.0))   # higher or lower by up to nine semitones
		_hum = 0.5
	_steady = _steady + dt if absf(_p - _target) < 0.035 else 0.0
	if _steady > 0.9:
		Sfx.play("pitch-match")
		_done += 1
		if _done >= 2:
			return true
		_target = randf_range(0.15, 0.85)
		if absf(_target - _p) < 0.25:
			_target = 0.12 if _p > 0.5 else 0.88
		_steady = 0.0
	return false if _time <= 0.0 else null

func paint() -> void:
	var bh := minf(520.0, H() - 420.0)
	var by := H() / 2 + 60
	var bx := W() / 2 + 220
	var off := absf(_p - _target)
	var now := float(Time.get_ticks_msec())
	picture("st-minigame-2-pitch-bar", Vector2(bx, by), Vector2(bh * 0.22, bh))
	picture("st-minigame-2-marker", Vector2(bx, by + (0.5 - _p) * bh * 0.86), 90, 1.0, PI / 2)
	picture("st-minigame-2-tuning-fork", Vector2(W() / 2 - 200 + sin(now / 28.0) * minf(26.0, off * 90.0), by), 340, 1.0, deg_to_rad(sin(now / 40.0) * minf(8.0, off * 30.0)))
	say(W() / 2, by + bh / 2 + 30, words("pitch.count", {"n": mini(2, _done + 1), "holding": Story.text("game.pitch.holding") if _steady > 0.0 else "", "seconds": int(ceil(_time))}), 32, GOLD)
