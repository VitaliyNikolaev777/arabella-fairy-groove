extends "res://ui/games/small_game.gd"
## lumi_07: join seven of the chart's twelve stars. The ones picked, in order, are in `picked`.

var picked: Array = []
var _at := 3
var _wait := 0.0

func _init() -> void:
	super()
	title = words("constellation.title")
	how = words("constellation.how")

func _sky() -> Rect2:
	return Rect2(W() * 0.14, 250, W() * 0.72, H() - 330)

func step(dt: float) -> Variant:
	if left_early():
		picked = []
		return false
	if _wait > 0.0:
		_wait -= dt
		return true if _wait <= 0.0 else null
	_move()
	if agreed() and not picked.has(_at):
		picked.append(_at)
		Sfx.play("star-pick", 0.8)
	if Inp.pressed("hop") and not picked.is_empty():
		picked.pop_back()
		Sfx.play("ui-cancel", 0.5)
	if picked.size() >= Games.STARS:
		Sfx.play("constellation")
		_wait = 1.2
	return null

## To the nearest star in the direction pressed.
func _move() -> void:
	var m := Vector2(float(Inp.pressed("right")) - float(Inp.pressed("left")), float(Inp.pressed("down")) - float(Inp.pressed("up")))
	if m == Vector2.ZERO:
		return
	var best := -1
	var score := 1e9
	for i in Games.SKY.size():
		var d: Vector2 = (Games.SKY[i] - Games.SKY[_at]) * _sky().size
		if i == _at or d.dot(m) <= 0.0:
			continue
		var sc := d.length() + absf(d.x * m.y - d.y * m.x) * 1.5
		if sc < score:
			score = sc
			best = i
	if best >= 0:
		_at = best
		Sfx.play("ui-move", 0.6)

func paint() -> void:
	paint_sky(self, picked, _sky(), 70, 96)
	draw_arc(_sky().position + Games.SKY[_at] * _sky().size, 48, 0, TAU, 48, GOLD, 5.0, true)

## The chart: the lines between the stars joined so far, then every star.
static func paint_sky(on: Control, order: Array, r: Rect2, dim_size: float, bright_size: float) -> void:
	for i in range(1, order.size()):
		on.draw_line(r.position + Games.SKY[order[i - 1]] * r.size, r.position + Games.SKY[order[i]] * r.size, Color(GOLD, 0.85), 5.0, true)
	for i in Games.SKY.size():
		var lit := order.has(i)
		on.picture("st-minigame-star-bright" if lit else "st-minigame-star-dim", r.position + Games.SKY[i] * r.size, bright_size if lit else dim_size)
