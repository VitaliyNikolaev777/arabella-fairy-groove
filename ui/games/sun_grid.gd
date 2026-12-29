extends "res://ui/games/small_game.gd"
## pip_06: find the one spot in the yard that the roof's shadow never reaches.

const COLS := 4
const ROWS := 3
const HOURS := ["9:00", "12:00", "15:00"]

var _flip := randf() < 0.5      # the same yard, seen from the other side
var _at := Vector2i.ZERO
var _hour := 0
var _t := 0.0

func _init() -> void:
	super()
	title = words("sun_grid.title")
	how = words("sun_grid.how")

## Shadow by hour: morning from one side, noon along the wall, afternoon from the other side.
func _shade(c: int, r: int, hour: int) -> bool:
	var x := COLS - 1 - c if _flip else c
	match hour:
		0: return (x <= 1 and r <= 1) or (x == 0 and r == 2)
		1: return r == 0 or (x == 1 and r >= 1)
		_: return (x >= 2 and r <= 1) or (x == 3 and r == 2)

func step(dt: float) -> Variant:
	if left_early():
		return false
	_t += dt
	_hour = int(_t / 1.5) % 3
	var was := _at
	if Inp.pressed("left"):
		_at.x = (_at.x + COLS - 1) % COLS
	if Inp.pressed("right"):
		_at.x = (_at.x + 1) % COLS
	if Inp.pressed("up"):
		_at.y = (_at.y + ROWS - 1) % ROWS
	if Inp.pressed("down"):
		_at.y = (_at.y + 1) % ROWS
	if _at != was:
		Sfx.play("ui-move", 0.6)
	if agreed():
		Sfx.play("token-place")
		return not [0, 1, 2].any(func(h: int) -> bool: return _shade(_at.x, _at.y, h))
	return null

func paint() -> void:
	var size_ := minf(190.0, (H() - 420.0) / ROWS)
	var o := Vector2(W() / 2 - COLS * size_ / 2 + size_ / 2, 330 + size_ / 2)
	for r in ROWS:
		for c in COLS:
			picture("st-minigame-2-tile-shade" if _shade(c, r, _hour) else "st-minigame-2-tile-sun", o + Vector2(c, r) * size_, size_ - 6)
	say(W() / 2, 262, HOURS[_hour], 40, GOLD)
	picture("st-farm-objects-cold-frame", o + Vector2(_at) * size_, size_ * 0.8)
