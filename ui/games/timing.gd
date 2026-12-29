extends "res://ui/games/small_game.gd"
## A marker runs along a bar; press when it is on the mark. Used for casting gears, cutting pages and the Moon Pump's joints.
## `o` is { title, how, need, tries } and perhaps speed, zone, hit, miss, icon.

var o: Dictionary
var _p := 0.0          # where the marker is, 0 to 1
var _dir := 1.0
var _hits := 0
var _left := 0
var _target := randf_range(0.3, 0.7)
var _pause := 0.0

func _init(what: Dictionary) -> void:
	super()
	o = what
	_left = int(o["tries"])
	title = o["title"]
	how = words("timing.buttons", {"how": o["how"]})

func _zone() -> float:
	return o.get("zone", 0.1)

func step(dt: float) -> Variant:
	if left_early():
		return false
	var need := int(o["need"])
	if _pause > 0.0:
		_pause -= dt
		if _pause > 0.0:
			return null
		if _hits >= need:
			return true
		return false if _left < need - _hits or _left <= 0 else null
	_p += _dir * dt * float(o.get("speed", 1.1)) * (1.0 + _hits * 0.18)
	if _p > 1.0:
		_p = 1.0
		_dir = -1.0
	if _p < 0.0:
		_p = 0.0
		_dir = 1.0
	if agreed():
		_left -= 1
		var good := absf(_p - _target) <= _zone()
		if good:
			_hits += 1
			Sfx.play(o.get("hit", "hammer-mark"))
			_target = randf_range(0.2, 0.8)
		else:
			Sfx.play(o.get("miss", "hammer-miss"))
		Hud.shake_screen(90 if good else 40, 0.004 if good else 0.002)
		_pause = 0.45
	return null

func paint() -> void:
	var bw := minf(1100.0, W() - 300.0)
	var bx := W() / 2 - bw / 2
	var by := H() / 2 + 40
	if o.has("icon"):
		picture(o["icon"], Vector2(W() / 2, by - 190), 200)
	picture("st-minigame-2-marker-bar", Vector2(W() / 2, by), Vector2(bw, bw * 0.12))
	draw_rect(Rect2(bx + (_target - _zone()) * bw, by - bw * 0.05, _zone() * 2 * bw, bw * 0.1), Color(Color("7fd08a"), 0.55))
	picture("st-minigame-2-marker", Vector2(bx + _p * bw, by - 6), 110)
	say(W() / 2, by + 120, words("timing.score", {"hits": _hits, "need": o["need"], "left": _left}), 36, GOLD)
