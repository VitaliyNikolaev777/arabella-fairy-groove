class_name TileGround
extends Node2D
## Draws a grid of ground materials with the 47-shape edge atlases, as the Phaser game's TileGround does:
## a plain tile of the base material under everything, and over it each other material with the edge shape its neighbours call for.
## Only the cells on screen are drawn.

const AROUND: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

var width := 0
var height := 0
## Extra columns drawn to the left of column 0: ground beyond the map's edge.
var pad := 0
## Material id at a cell, or -1 outside the map.
var at: Callable
## Material drawn under everything.
var base: Callable
## Materials that join without an edge answer with the same number.
var group: Callable

var _plain: Array = []      # per material id: [texture, column]
var _atlas: Array = []      # per material id: texture or null
var _under := PackedInt32Array()
var _over := PackedInt32Array()   # -1 nothing; id * 64 + shape (shape 63: the plain tile)
var _var := PackedByteArray()

## `sheets`, `names` and `atlas_prefix` are the farm's unless given: the dungeons have their own floor sheets.
func setup(w: int, h: int, pad_cols: int, at_fn: Callable, base_fn: Callable, group_fn: Callable, sheets: Array = [], names: Array = [], atlas_prefix := "atlas-") -> void:
	width = w; height = h; pad = pad_cols; at = at_fn; base = base_fn; group = group_fn
	if sheets.is_empty():
		sheets = Defs.GROUND_SHEETS
		names = Defs.GROUND_NAMES
	var found: Dictionary = {}
	for sh in sheets:
		var t := Tex.tex(sh["key"])
		var mats: Array = sh["materials"]
		for col in mats.size():
			found[mats[col]] = [t, col]
	for nm in names:
		_plain.append(found.get(nm, found[names[0]]))
		_atlas.append(Tex.tex(atlas_prefix + str(nm)))
	var n := (width + pad) * height
	_under.resize(n); _over.resize(n); _var.resize(n)
	refresh_all()

static func variant(x: int, y: int) -> int:
	# Math.imul(12417 * x + 9287 * y + 33, 1597334677), then ((a >> 15) ^ a) & 3, in 32-bit signed arithmetic
	var a := (((12417 * x + 9287 * y + 33) & 0xFFFFFFFF) * 1597334677) & 0xFFFFFFFF
	if a >= 0x80000000:
		a -= 0x100000000
	return ((a >> 15) ^ a) & 3

func refresh_all() -> void:
	for y in height:
		for x in range(-pad, width):
			_paint(x, y)
	queue_redraw()

## Repaint a cell and its neighbours after the map changes there.
func refresh(x: int, y: int) -> void:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			_paint(x + dx, y + dy)
	queue_redraw()

func _paint(x: int, y: int) -> void:
	if x < -pad or y < 0 or x >= width or y >= height:
		return
	var i := y * (width + pad) + x + pad
	_var[i] = variant(x, y)
	var b: int = base.call(x, y)
	var id: int = at.call(x, y)
	_under[i] = b
	if id < 0 or id == b:
		_over[i] = -1
		return
	var mask := 0
	var g: int = group.call(id)
	for n in 8:
		var m: int = at.call(x + AROUND[n].x, y + AROUND[n].y)
		if m >= 0 and group.call(m) == g:
			mask |= 1 << n
	var q: int = Defs.LOOKUP[mask]
	_over[i] = id * 64 + (63 if (q == 46 or _atlas[id] == null) else q)

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	var TW := Defs.TW
	var TH := Defs.TH
	var inv := get_canvas_transform().affine_inverse()
	var a := inv * Vector2.ZERO
	var b := inv * get_viewport_rect().size
	var x0 := maxi(-pad, int(floor(minf(a.x, b.x) / TW)) - 1)
	var x1 := mini(width - 1, int(floor(maxf(a.x, b.x) / TW)) + 1)
	var y0 := maxi(0, int(floor(minf(a.y, b.y) / TH)) - 1)
	var y1 := mini(height - 1, int(floor(maxf(a.y, b.y) / TH)) + 1)
	for layer in 2:
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var i := y * (width + pad) + x + pad
				var dst := Rect2(x * TW, y * TH, TW, TH)
				if layer == 0:
					var p: Array = _plain[_under[i]]
					draw_texture_rect_region(p[0], dst, Rect2(p[1] * TW, _var[i] * TH, TW, TH))
				elif _over[i] >= 0:
					var id := _over[i] / 64
					var q := _over[i] % 64
					if q == 63:
						var p: Array = _plain[id]
						draw_texture_rect_region(p[0], dst, Rect2(p[1] * TW, _var[i] * TH, TW, TH))
					else:
						draw_texture_rect_region(_atlas[id], dst, Rect2((q % 8) * TW, (q / 8) * TH, TW, TH))
