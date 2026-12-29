extends "res://ui/games/small_game.gd"
## bramble_06: six trees and three braziers on a 7 x 5 plot. Every tender bed warm, no tree scorched.

const COLS := 7
const ROWS := 5
const BEDS := [0, 1, 7, 20, 31, 32]   # column + row * 7
const TREES := 6
const FIRES := 3

## Called with "short", "cold" or "scorched" when she says it is done and it is not.
var on_wrong: Callable
var _cell: Array = []        # "", "tree" or "brazier"
var _at := Vector2i(3, 2)

func _init(wrong: Callable) -> void:
	super()
	on_wrong = wrong
	title = words("orchard.title")
	how = words("orchard.how")
	_cell.resize(COLS * ROWS)
	_cell.fill("")

func _near(a: int, b: int) -> bool:
	return absi(a % COLS - b % COLS) + absi(a / COLS - b / COLS) <= 2

## Is this square inside a brazier's glow?
func _warm(k: int) -> bool:
	for f in _cell.size():
		if _cell[f] == "brazier" and _near(f, k):
			return true
	return false

func _cold_beds() -> int:
	return BEDS.filter(func(b: int) -> bool: return not _warm(b)).size()

func _hot_trees() -> int:
	return range(_cell.size()).filter(func(k: int) -> bool: return _cell[k] == "tree" and _warm(k)).size()

func step(_dt: float) -> Variant:
	if left_early():
		return false
	if Inp.pressed("left"):
		_at.x = (_at.x + COLS - 1) % COLS
	if Inp.pressed("right"):
		_at.x = (_at.x + 1) % COLS
	if Inp.pressed("up"):
		_at.y = (_at.y + ROWS - 1) % ROWS
	if Inp.pressed("down"):
		_at.y = (_at.y + 1) % ROWS
	var k := _at.x + _at.y * COLS
	if not k in BEDS:
		if Inp.pressed("use"):
			_put(k, "tree", TREES)
		if Inp.pressed("brace"):
			_put(k, "brazier", FIRES)
		if Inp.pressed("hop") and _cell[k] != "":
			_cell[k] = ""
			Sfx.play("ui-cancel", 0.5)
	if not Inp.pressed("interact"):
		return null
	var wrong := ""
	if _cell.count("tree") < TREES or _cell.count("brazier") < FIRES:
		wrong = "short"
	elif _cold_beds() > 0:
		wrong = "cold"
	elif _hot_trees() > 0:
		wrong = "scorched"
	if wrong != "":
		on_wrong.call(wrong)
		return null
	Sfx.play("puzzle-solved")
	return true

func _put(k: int, what: String, most: int) -> void:
	if _cell[k] == what:
		_cell[k] = ""
	elif _cell.count(what) < most:
		_cell[k] = what
		Sfx.play("token-place")
	else:
		Sfx.play("ui-error")

func paint() -> void:
	var size_ := minf(132.0, minf((H() - 400.0) / ROWS, (W() - 200.0) / COLS))
	var o := Vector2(W() / 2 - COLS * size_ / 2 + size_ / 2, 300 + size_ / 2)
	var spot := func(k: int) -> Vector2: return o + Vector2(k % COLS, k / COLS) * size_
	for k in COLS * ROWS:
		# A cold bed is tinted blue and a scorching tree red, so that each rule can be seen while placing.
		if k in BEDS:
			picture("st-minigame-2-token-crop", spot.call(k), size_ - 8, 1.0, 0.0, Color.WHITE if _warm(k) else Color("7fa8ff"))
		else:
			picture("st-minigame-2-tile-shade", spot.call(k), size_ - 8, 0.55)
		# Warm ground glows faintly, so that the reach of each brazier can be seen.
		if _warm(k):
			draw_rect(Rect2(spot.call(k) - Vector2(size_, size_) / 2, Vector2(size_, size_)), Color(Color("ffb060"), 0.16))
	for k in COLS * ROWS:
		if _cell[k] != "":
			picture("st-minigame-2-token-" + _cell[k], spot.call(k), size_ - 14, 1.0, 0.0, Color("ff5a4a") if _cell[k] == "tree" and _warm(k) else Color.WHITE)
	draw_rect(Rect2(o + Vector2(_at) * size_ - Vector2(size_ - 4, size_ - 4) / 2, Vector2(size_ - 4, size_ - 4)), GOLD, false, 6.0)
	# What is still wrong, as it stands: once nothing said which rule was broken until Done.
	var y := o.y + ROWS * size_ - size_ / 2 + 16
	var trees := _cell.count("tree")
	var fires := _cell.count("brazier")
	say(W() / 2, y, words("orchard.count", {"trees": trees, "braziers": fires}), 32, GOLD)
	var right := trees == TREES and fires == FIRES and _cold_beds() == 0 and _hot_trees() == 0
	say(W() / 2, y + 42, words("orchard.ready") if right else words("orchard.wrong", {"cold": _cold_beds(), "hot": _hot_trees()}), 28)
