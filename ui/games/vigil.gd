extends "res://ui/games/small_game.gd"
## The solstice night (bramble_10): four small kindnesses come round in turn. Nothing can go wrong; a wrong press is just not the right
## one yet.

## picture, the direction that does it, its sound; what it is called is `game.vigil.tasks` in the same order.
const TASKS := [["task-brush", "up", "vigil-brush"], ["task-brazier", "left", "vigil-brazier"], ["task-tea", "right", "vigil-tea"], ["task-sit", "down", "vigil-sit"]]

var _rounds: int
var _n := 0
var _wait := 0.6

func _init(rounds: int) -> void:
	super()
	_rounds = rounds
	title = words("vigil.title")
	how = words("vigil.how")

func _task() -> int:
	return (mini(_n, _rounds - 1) * 3 + 1) % 4

func step(dt: float) -> Variant:
	if left_early():
		return false
	_wait -= dt
	if _wait > 0.0:
		return null
	var task: Array = TASKS[_task()]
	if Inp.pressed(task[1]):
		Sfx.play(task[2], 0.6)
		_n += 1
		_wait = 0.7
		if _n >= _rounds:
			return true
	return null

func paint() -> void:
	var k := _task()
	var mid := Vector2(W() / 2, H() / 2)
	picture("st-minigame-3-" + TASKS[k][0], mid - Vector2(0, 30), 280)
	say(mid.x, mid.y + 150, "%s:  %s" % [Story.texts("game.vigil.tasks")[k], Inp.label(TASKS[k][1])], 38, GOLD)
	say(mid.x, mid.y + 230, words("vigil.count", {"n": mini(_n + 1, _rounds), "rounds": _rounds}), 28)
	var candle := "full" if _n < _rounds / 3.0 else ("half" if _n < _rounds * 2 / 3.0 else "low")
	picture("st-minigame-3-candle-" + candle, mid + Vector2(330, -30), 180)
	var asks: Array = Story.rows("bramble_10.task")
	if k < asks.size() and asks[k] is Array:
		say(mid.x, mid.y - 220, "%s: \"%s\"" % [Lang.t("Bramble"), asks[k][0]["text"]], 28, Color("d8f0ff"))
