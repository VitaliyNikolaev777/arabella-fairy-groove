extends "res://ui/ui_layer.gd"
## Two grids side by side, for moving things from one store to another: what is hers on the left, the store on the right. Confirm moves
## one across, use the whole stack, hop or menu closes. ui/games/cellar.gd and larder.gd say what is in them.

const COLS := 5
const ROWS := 4
const EDGE := {"edge": 6}

var side := 0                 # which grid she is in: 0 left, 1 right
var at := [0, 0]              # the chosen square of each
var _top := [0, 0]            # the first row shown of each
var _wait := 0.2

# ---- what the two pages say (each overrides these) ----
## The stacks of one side: [{ id, n }, ...]
func stacks(_side: int) -> Array:
	return []
func heading(_side: int) -> String:
	return ""
func nothing_here(_side: int) -> String:
	return ""
## Move one of the chosen stack across, or all of it.
func shift(_all: bool) -> void:
	pass
## The line about the chosen stack, under the grids.
func about(_stack: Dictionary) -> String:
	return ""
func buttons() -> String:
	return ""
func note() -> String:
	return ""
## How many squares this side has; -1 for as many as fit.
func room(_side: int) -> int:
	return -1

func chosen() -> Dictionary:
	var list := stacks(side)
	return list[at[side]] if at[side] < list.size() else {}

func step(dt: float) -> Variant:
	_wait -= dt
	if _wait > 0.0:
		return null
	if Inp.pressed("hop") or Inp.pressed("menu"):
		Sfx.play("ui-confirm", 0.6)
		return true
	if Inp.pressed("interact") or Inp.pressed("use"):
		if not chosen().is_empty():
			shift(Inp.pressed("use"))
	else:
		for d in ["right", "left", "down", "up"]:
			if Inp.pressed(d):
				_move(d)
				Sfx.play("ui-move", 0.6)
				break
	for n in 2:
		at[n] = clampi(at[n], 0, maxi(0, stacks(n).size() - 1))
		var row: int = at[n] / COLS
		_top[n] = clampi(_top[n], row - ROWS + 1, row)
	return null

func _move(d: String) -> void:
	var n := stacks(side).size()
	var i: int = at[side]
	match d:
		"right":
			if i % COLS < COLS - 1 and i < n - 1:
				at[side] += 1
			elif side == 0:
				side = 1
				at[1] = at[1] / COLS * COLS
		"left":
			if i % COLS > 0:
				at[side] -= 1
			elif side == 1:
				side = 0
				at[0] = at[0] / COLS * COLS + COLS - 1
		"down":
			if i + COLS < n:
				at[side] += COLS
			elif i / COLS < (n - 1) / COLS:
				at[side] = n - 1
		"up":
			if i - COLS >= 0:
				at[side] -= COLS

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	var gap := roundf(W() * 0.02)
	var pw := roundf(minf(W() * 0.46, 760.0))
	var ph := roundf(H() * 0.64)
	var top := roundf(H() * 0.15)
	var lx := roundf((W() - pw * 2 - gap) / 2)
	for n in 2:
		_grid(n, Rect2(lx + n * (pw + gap), top, pw, ph))
	var it := chosen()
	if not it.is_empty():
		write(about(it), W() / 2, top + ph + 18, 32, CREAM, {"edge": 6, "ox": 0.5})
	write(buttons(), W() / 2, top + ph + 66, 26, DIM, {"edge": 5, "ox": 0.5})
	write(note(), W() / 2, maxf(8.0, top - 96), 24, DIM, {"edge": 5, "ox": 0.5})

func _grid(n: int, r: Rect2) -> void:
	panel(r, 1.1)
	var list := stacks(n)
	var pad := panel_pad(1.1) + 14
	var cell := Vector2(floorf((r.size.x - pad * 2) / COLS), floorf((r.size.y - pad * 2) / ROWS))
	write(heading(n), r.get_center().x, r.position.y - 14, 34, Color("ffb347") if n == side else CREAM, {"style": "bold", "edge": 6, "ox": 0.5, "oy": 1.0})
	for k in ROWS * COLS:
		var i: int = _top[n] * COLS + k
		if room(n) >= 0 and i >= room(n) and i >= list.size():
			continue   # the basket shows only the slots it has
		_square(list[i] if i < list.size() else {}, Rect2(r.position + Vector2(pad, pad) + Vector2(k % COLS, k / COLS) * cell, cell), n == side and i == at[n], room(n) >= 0)
	var rows := int(ceil(list.size() / float(COLS)))
	if rows > ROWS:
		var arrows := ("▴ " if _top[n] > 0 else "") + ("▾" if _top[n] + ROWS < rows else "")
		write("%s  %d / %d" % [arrows, mini(rows, _top[n] + ROWS), rows], r.end.x - pad, r.end.y - 16, 22, BROWN, {"ox": 1.0, "oy": 1.0})
	if list.is_empty():
		write(nothing_here(n), r.get_center().x, r.get_center().y, 26, FADED, {"style": "italic", "ox": 0.5, "oy": 0.5})

func _square(it: Dictionary, r: Rect2, chosen_: bool, slot: bool) -> void:
	var on := chosen_ and not it.is_empty()
	var inside := Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6))
	draw_rect(inside, Color(Color("ffd9a0"), 0.75) if on else Color(BROWN, 0.08))
	draw_rect(inside, RUST if on else Color(BROWN, 0.7 if slot else 0.35), false, 4.0 if on else 2.0)
	if it.is_empty():
		return
	var id: String = it["id"]
	var seed_ := id.begins_with("seed-")
	var size_ := minf(r.size.x - 26, r.size.y - 50)
	var mid := r.get_center().x
	picture(str(Defs.item(id).get("icon", "")), Vector2(mid, r.position.y + 8 + size_ / 2), size_)
	if seed_:
		var tag := measure("seed", 17)
		draw_rect(Rect2(r.position + Vector2(10, 8), tag + Vector2(10, 2)), BROWN)
		write("seed", r.position.x + 15, r.position.y + 9, 17, Color("f6ecd4"))
	write(str(int(it["n"])), r.end.x - 10, r.position.y + 6 + size_, 26, Color("fff6dc"), {"style": "bold", "edge": 6, "edge_colour": BROWN, "ox": 1.0, "oy": 1.0})
	write(Defs.item(id.substr(5) if seed_ else id)["name"], mid, r.end.y - 8, 17, BROWN, {"width": r.size.x - 10, "align": CENTER, "gap": -3.0, "ox": 0.5, "oy": 1.0})
