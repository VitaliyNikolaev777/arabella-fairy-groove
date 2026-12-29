class_name FarmPipeArt
extends RefCounted
## Pipes, gates, bridges, the platforms under pumps. They are few, so they are simply drawn again whenever one changes or the
## water does. (syncPipes in Game/src/scenes/farm.ts)

const TW := Defs.TW
const TH := Defs.TH
const FW := FarmModel.FW
const DRY := Color("8f8aa6")

## Below this depth a piece lies on the ground; above it, it stands among the sorted things at that line.
const STANDS := 10.0

var yard: Node
var under: Node2D        # bare pipes, under the creek's banks
var over: Node2D         # platforms, sockets, caps, bridges
var _sprites: Array = []
var _drawn := ""         # what was drawn last, as text
var _pieces: Array = []  # [depth, node]

func _init(y: Node, under_: Node2D, over_: Node2D) -> void:
	yard = y
	under = under_
	over = over_

## Draws the lot again if anything about it has changed.
func sync() -> void:
	var now := _state()
	if now == _drawn:
		return
	_drawn = now
	for s in _sprites:
		s.queue_free()
	_sprites = []
	_pieces = []
	_fittings()
	_platforms()
	_pipes()
	_pieces.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for p in _pieces:
		if p[0] <= 0:
			under.add_child(p[1])
		elif p[0] < STANDS:
			over.add_child(p[1])
		else:
			yard.sorted_layer().add_child(p[1])
		_sprites.append(p[1])

func _state() -> String:
	var f: FarmModel = yard.farm
	var key := PackedStringArray()
	for k in FarmModel.N:
		if f.pipe[k]:
			key.append("%d:%d%d%d%d" % [k, f.pipe[k], f.pipe_mask(k % FW, k / FW), f.powered[k], f.outlet[k]])
		if f.canal[k] > 1 or f.bridge[k] or f.filter[k]:
			key.append("%dg%d%d%d%d" % [k, f.canal[k], f.bridge[k], f.filter[k], f.filled[k]])
	for k in f.props:
		var kind: String = f.props[k]["kind"]
		if Defs.is_pump(kind):
			key.append("%dp%d" % [k, 0 if f.pump_idle(k) != "" else 1])
		elif kind == "sprinkler":
			key.append("%ds" % k)
	return ",".join(key)

func _piece(key: String, x: float, y: float, ox: float, oy: float, w: float, h: float, depth: float, tint := Color.WHITE) -> Sprite2D:
	var t := Tex.tex(key)
	if t == null:
		return null
	var s := Tex.standing(t, x, y, ox, oy, w, h, depth if depth >= STANDS else y)
	s.modulate = tint
	_pieces.append([depth, s])
	return s

## A flat picture one tile wide and high, centred on its tile.
func _tile(key: String, x: int, y: int, depth: float) -> void:
	_piece(key, (x + 0.5) * TW, (y + 0.5) * TH, 0.5, 0.5, TW, TW, depth)

func _foot() -> float:
	return float(Defs.PIPES["pivot"][1]) / Defs.PIPES["cell"][1]

func _fittings() -> void:
	var f: FarmModel = yard.farm
	var oy := _foot()
	for k in FarmModel.N:
		var x := k % FW
		var y := k / FW
		var base := y * TH + TH
		if f.filter[k]:
			_piece("pump-triple-filter", (x + 0.5) * TW, base - 4, 0.5, 0.9, TW * 1.2, TW * 1.2, base)
		if f.canal[k] > 1:
			_piece("st-pipes-sluice-closed" if f.canal[k] == 2 else "st-pipes-sluice-open", (x + 0.5) * TW, base, 0.5, oy, TW * 1.35, TW * 1.35, base)
		if f.bridge[k]:
			# A two-tile crossing (the creek) is one bridge: drawn once, large, from its left tile. Anything else is the small arch.
			# A little flatter than the art, so the arch does not climb over the row above.
			var span := f.bridge_span(x, y)
			var wide: bool = span.size() == 2 and span[1] == span[0] + 1 and f.bridge[span[0]] and f.bridge[span[1]]
			if not wide:
				_piece("st-pipes-footbridge", (x + 0.5) * TW, base, 0.5, oy, TW * 3.2, TW * 3.2, 3)
			elif span[0] == k:
				_piece("st-pipes-footbridge", (x + 1) * TW, base + 10, 0.5, oy, TW * 6.2, TW * 6.2 * 0.82, 3)
		if f.pipe[k] > 1:
			_valve(x, y, Color("9a94b8") if f.pipe[k] == 2 else Color.WHITE)

## A valve sits in the pipe: the middle of its body on the pipe's own middle line. The picture was painted as a tap of its own with two
## bent spouts, so only a part of it is shown: along a level pipe with its two side collars, on any other the body and the wheel alone.
const VALVE_SCALE := 0.42
const VALVE_MIDDLE := Vector2(222, 332)     # in the picture, where its side pipes meet the body

func _valve(x: int, y: int, tint: Color) -> void:
	var t := Tex.tex("pump-sluice-valve")
	if t == null:
		return
	var m: int = yard.farm.pipe_mask(x, y)
	var level: bool = not yard.farm.cliff[FarmModel.idx(x, y)] and (m & 5) == 0
	var parts := [Rect2(113, 135, 220, 310)] if level else [Rect2(130, 135, 182, 105), Rect2(163, 240, 118, 205)]
	var line := y * TH + TH + 1.0            # just in front of a pipe that climbs a wall
	var holder := Node2D.new()
	holder.position = Vector2((x + 0.5) * TW, line)
	for r: Rect2 in parts:
		var s := Sprite2D.new()
		s.texture = t
		s.centered = false
		s.region_enabled = true
		s.region_rect = r
		s.scale = Vector2.ONE * VALVE_SCALE
		s.position = Vector2(0, (y + 0.5) * TH - line) + (r.position - VALVE_MIDDLE) * VALVE_SCALE
		s.modulate = tint
		holder.add_child(s)
	_pieces.append([line, holder])

## A round platform under each pump, with a brass socket on every side a pipe joins and a cap on the others.
func _platforms() -> void:
	if not Tex.exists("st-pump-base-base-stone"):
		return
	var f: FarmModel = yard.farm
	for k in f.props:
		var kind: String = f.props[k]["kind"]
		var x: int = k % FW
		var y: int = k / FW
		if kind == "sprinkler":
			_tile("st-pump-base-base-sprinkler", x, y, 1)
			continue
		if not Defs.is_pump(kind):
			continue
		var base := "base-stone"
		if (kind.contains("windmill") or kind.contains("waterwheel")) and Tex.exists("st-pump-base-base-brass"):
			base = "base-brass"
		elif f.pump_idle(k) == "" and Tex.exists("st-pump-base-base-wet"):
			base = "base-wet"
		_tile("st-pump-base-" + base, x, y, 1)
		for d in [["n", 0, -1], ["e", 1, 0], ["s", 0, 1], ["w", -1, 0]]:
			var nx: int = x + d[1]
			var ny: int = y + d[2]
			var joined := FarmModel.inside(nx, ny) and f.pipe[FarmModel.idx(nx, ny)] > 0
			_tile("st-pump-base-%s-%s" % ["socket" if joined else "socket-cap", d[0]], x, y, 2)

func _pipes() -> void:
	var f: FarmModel = yard.farm
	var oy := _foot()
	var sheet := Tex.tex("pipes-96")
	for k in FarmModel.N:
		if not f.pipe[k]:
			continue
		var x := k % FW
		var y := k / FW
		var m := f.pipe_mask(x, y)   # 1 north, 2 east, 4 south, 8 west
		var tint := Color.WHITE if f.powered[k] else DRY
		var lone := m != 0 and (m & (m - 1)) == 0
		# A run that stops in the open with no water in it is shown capped.
		var capped: bool = lone and not f.powered[k]
		if f.cliff[k] and (m & 5) == 5 and Tex.exists("pipe-riser"):
			# Straight up a wall: the painted riser, an elbow at the foot and one over the lip, half a tile into the pipe above and below.
			var rt := Tex.tex("pipe-riser")
			_piece("pipe-riser", (x + 0.5) * TW, y * TH - TH / 2, 0.5, 0.0, rt.get_width(), rt.get_height(), y * TH + TH, tint)
		elif f.cliff[k]:
			_piece("st-pipes-riser", (x + 0.5) * TW, (y + 1) * TH, 0.5, oy, TW * 1.5, TW * 1.5, y * TH + TH, tint)
		elif sheet:
			# A lone end shows as a straight piece along its one join.
			var frame := 10 if m == 0 else ((5 if (m & 5) else 10) if lone else m)
			_flat_pipe(sheet, x, y, frame, m if capped and Tex.exists("st-pump-base-pipe-end-cap-e") else 0, tint)
		if capped and not f.cliff[k]:
			_tile("st-pump-base-pipe-end-cap-" + {1: "s", 2: "w", 4: "n", 8: "e"}[m], x, y, 2)
		if f.outlet[k]:
			_splash(x, y, m)

## One tile of pipe from the sheet. Under a rounded end cap its square end is trimmed away: 12 px along, 9 px up and down.
func _flat_pipe(sheet: Texture2D, x: int, y: int, frame: int, trim: int, tint: Color) -> void:
	var r := Rect2((frame % 4) * TW, (frame / 4) * TH, TW, TH)
	var off := Vector2.ZERO
	match trim:
		8: r.size.x -= 12
		2:
			r.position.x += 12
			r.size.x -= 12
			off.x = 12
		1: r.size.y -= 9
		4:
			r.position.y += 9
			r.size.y -= 9
			off.y = 9
	var s := Sprite2D.new()
	s.texture = sheet
	s.centered = false
	s.region_enabled = true
	s.region_rect = r
	s.position = Vector2(x * TW, y * TH) + off
	s.modulate = tint
	_pieces.append([0, s])

## The water comes out at the open end: the splash sits just past it and sprays away from the run, never back over the pipes (build 15).
func _splash(x: int, y: int, m: int) -> void:
	var t := Tex.tex("st-fx-water")
	if t == null:
		return
	var to: Array = {1: [0, 1, 180], 2: [-1, 0, -90], 4: [0, -1, 0], 8: [1, 0, 90]}.get(m, [0, 0.4, 0])
	var at := Vector2((x + 0.5 + to[0] * 0.5) * TW, (y + 0.5 + to[1] * 0.5) * TH)
	var holder := Node2D.new()
	holder.position = at + Vector2(0, 40)
	var sp := Sprite2D.new()
	sp.texture = t
	sp.scale = Vector2.ONE * TW * 0.9 / t.get_width()
	sp.position = Vector2(0, -40)
	sp.rotation_degrees = to[2]
	sp.modulate.a = 0.85
	holder.add_child(sp)
	_pieces.append([at.y + 40, holder])
