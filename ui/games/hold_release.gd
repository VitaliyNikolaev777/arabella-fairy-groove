extends "res://ui/games/small_game.gd"
## Hold to fill, let go in the band. Too little does nothing; too much breaks it. Used for the mainspring and the book press.
## `o` is { title, how, art: [slack, right, too much] } and perhaps band [from, to] and sound.

var o: Dictionary
var _lo := 0.64
var _hi := 0.84
var _v := 0.0
var _was := false
var _down := false
var _wind := 0.0
var _tries := 3

func _init(what: Dictionary) -> void:
	super()
	o = what
	if o.has("band"):
		_lo = o["band"][0]
		_hi = o["band"][1]
	title = o["title"]
	how = words("hold.buttons", {"how": o["how"]})

func step(dt: float) -> Variant:
	if left_early():
		return false
	_down = Inp.held("use") or Inp.held("interact")
	if _down:
		_v += dt * (0.38 + _v * 0.5)
		_wind -= dt
		if _wind <= 0.0:
			Sfx.play(o.get("sound", "spring-wind"), 0.5)
			_wind = 0.28
	if _v >= 1.0:
		Sfx.play("spring-slip")
		_v = 0.0
		_was = false
		_tries -= 1
		return false if _tries <= 0 else null
	if _was and not _down:
		if _v >= _lo and _v <= _hi:
			Sfx.play("part-fit")
			return true
		if _v > 0.08:
			Sfx.play("ui-error")
			_tries -= 1
		_v = 0.0
		if _tries <= 0:
			return false
	_was = _down
	return null

func paint() -> void:
	var bw := minf(900.0, W() - 400.0)
	var bx := W() / 2 - bw / 2
	var by := H() / 2 + 230
	var state := 2 if _v > _hi else (1 if _v >= _lo else 0)
	picture(o["art"][state], Vector2(W() / 2, H() / 2 - 20), 300, 1.0, deg_to_rad(sin(_v * 60.0) * 2.0) if _down else 0.0)
	draw_rect(Rect2(bx - 6, by - 6, bw + 12, 52), Color(Color("1c1430"), 0.9))
	draw_rect(Rect2(bx + _lo * bw, by, (_hi - _lo) * bw, 40), Color(Color("7fd08a"), 0.6))
	draw_rect(Rect2(bx, by + 8, minf(1.0, _v) * bw, 24), Color("e0603a") if _v > _hi else GOLD)
	say(W() / 2, by + 60, words("hold.tries", {"tries": _tries}), 30)
