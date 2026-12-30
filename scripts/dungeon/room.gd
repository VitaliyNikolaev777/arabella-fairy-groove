class_name DungeonRoom
extends Node2D
## A room underground, as something to stand in: the floor, the walls, the furniture and the creatures, and what blocks the way.
## Built from data/rooms.json and RoomHooks. The scene script is scripts/dungeon.gd; it grows out of this file in steps:
## room.gd (what is there) <- puzzles.gd (what can be moved, turned, opened) <- tools.gd (what the seed pouch, the deep can and the fairies
## work on) <- iron.gd (the ice shovel and the magnet hoe) <- shades.gd (dark, snow, lights) <- happenings.gd (story and what the fight reports) <- dungeon.gd (every frame, and what the button does).
## (Game/src/scenes/dungeon.ts)

const TW := Defs.TW
const TH := Defs.TH
## Floor materials that the plan's letters stand for.
const SHALLOWS := 7
const DEEP := 8
const ICE := 9
const SNOW := 10
const N4 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Round 10 creatures: the sort that takes the place of some of a place's usual ones.
const EXTRA := {"rootway": "root-grub", "hollow": "root-grub", "grotto": "drip-jelly", "frost": "rime-hare", "snowfield": "rime-hare",
	"vault": "spanner-imp", "vents": "ash-moth", "shrine": "drowned-candle", "keep": "hollow-page", "warden": "hollow-page"}
## Once this guardian is down, a crowned one may lead the rest.
const BEATEN := {"rootway": "boss_blightcap", "hollow": "boss_blightcap", "frost": "boss_blightcap", "snowfield": "boss_blightcap",
	"vault": "boss_unfinished-99", "vents": "boss_unfinished-99"}
const CROWNED := {"rootway": "elite-sprout-slime", "hollow": "elite-redcap", "frost": "elite-frost-wolf", "snowfield": "elite-frost-wolf",
	"vault": "elite-gear-drone", "vents": "elite-gear-drone"}

var main: Node
var room_id := "rootway-1"
var entry: Array = []
var player: Player
var enemies: Array = []
var boss: Boss = null
## Whoever walks with her here, or null.
var friend: Companion = null

var _def: Dictionary           # the room in data/rooms.json
var _hooks: Dictionary         # what it does (RoomHooks.of)
var _area := "rootway"         # "keep-3" -> "keep"
var _plan: Array = []
var _w := 15
var _h := 11
var _st: Dictionary            # water levels, tune progress and winch, kept until she goes back up (G.run)
var _ground: TileGround
var _floor: Node2D             # what lies flat: plates, cut roots, the warnings a guardian paints
var _sorted: Node2D
var _cam: Camera2D
var _solid: Dictionary = {}    # cells that something stands in
var _furniture: Array = []     # pieces she can have an opinion about: { x, y, id }
var _witch: Variant = null     # the witchlight's cell
var _npcs: Array = []          # { def, npc }
var _shake_t := 0.0
var _shake := 0.0

# ---------------- the plan ----------------
func _ch(x: int, y: int) -> String:
	if y < 0 or y >= _h or x < 0 or x >= _w:
		return "#"
	return _plan[y][x]

func _wall(x: int, y: int) -> bool:
	return _ch(x, y) == "#"

func _is_pool(c: String) -> bool:
	return c >= "a" and c <= "c"

func _pool_full(x: int, y: int) -> bool:
	var c := _ch(x, y)
	return _is_pool(c) and bool(_st["pools"].get(c, false))

## The way out in a cell: { to, entry, digit } or {}.
func _exit_at(x: int, y: int) -> Dictionary:
	var c := _ch(x, y)
	if c >= "1" and c <= "9":
		var n := int(c) - 1
		if n < _def["exits"].size():
			var e: Dictionary = _def["exits"][n].duplicate()
			e["digit"] = c
			return e
	return {}

## Why a way out is shut, "" when it is open.
func _need(exit: Dictionary) -> String:
	var why: Variant = _hooks.get("need", {}).get(exit["digit"])
	return str(why.call()) if why is Callable else ""

## Something the room may or may not do ("alone", "guest", "objective").
func _ask(what: String, otherwise: Variant) -> Variant:
	return _hooks[what].call() if _hooks.has(what) else otherwise

func _list(what: String) -> Array:
	var v: Variant = _def.get(what)
	return v if v is Array else []

func _centre(x: int, y: int, down := 0.8) -> Vector2:
	return Vector2((x + 0.5) * TW, (y + down) * TH)

# ---------------- building ----------------
func _build_ground() -> void:
	var base := int(_def["base"])
	var patches := _list("patches")
	var cell := func(x: int, y: int) -> int:
		if x < 0 or y < 0 or x >= _w or y >= _h:
			return -1
		var over := _ground_over(x, y)
		if over >= 0:
			return over
		var c := _ch(x, y)
		if _is_pool(c):
			return DEEP if _st["pools"].get(c, false) else SHALLOWS
		if c == "w":
			return SHALLOWS
		if c == "i":
			return ICE
		if c == "s":
			return SNOW
		var id := base
		for p in patches:
			if x >= p[1] and x < p[1] + p[3] and y >= p[2] and y < p[2] + p[4]:
				id = int(p[0])
		return id
	_ground = TileGround.new()
	add_child(_ground)
	_ground.setup(_w, _h, 0, cell, func(_x: int, _y: int) -> int: return base, func(id: int) -> int: return SHALLOWS if id == DEEP else id,
		Defs.DUNGEON["sheets"], Defs.DUNGEON["materials"], "dg-atlas-")
	_floor = Node2D.new()
	add_child(_floor)
	_sorted = Node2D.new()
	_sorted.y_sort_enabled = true
	add_child(_sorted)

## Walls: an upright face where nothing stands in front, and a cap on top, raised 64 px.
func _build_walls() -> void:
	var row: int = Defs.DUNGEON["walls"].find(_def["set"])
	var faces := Tex.tex("dg-walls")
	var caps := Tex.tex("dg-cap-" + str(_def["set"]))
	for y in _h:
		for x in _w:
			if not _wall(x, y):
				continue
			var b := 0
			for i in 4:
				if _wall(x + N4[i].x, y + N4[i].y):
					b |= 1 << i
			var front := not (b & 4)
			var depth := y * TH + TH
			if front:
				_sheet_piece(faces, Rect2((x % 4) * 128, row * 128, 128, 128), Vector2(x * TW, y * TH + TH - 128), Vector2(128, 128), depth)
			_sheet_piece(caps, Rect2((b % 4) * 128, (b / 4) * 128, 128, 128), Vector2(x * TW, y * TH - 64), Vector2(TW, 32.0 if front else TH), depth)
	# The caps are raised, so under the last row a strip of bare floor and then nothing would show: solid rock goes on there.
	for x in _w:
		var top := _h * TH - (64.0 if _wall(x, _h - 1) else 0.0)
		for k in 3:
			_sheet_piece(caps, Rect2(3 * 128, 3 * 128, 128, 128), Vector2(x * TW, top + k * TH), Vector2(TW, TH), (_h + 2) * TH)
	# The same at the left, where the room asks for it: what lies in its corner comes out from behind the gauges.
	for x in range(-_rock_left(), 0):
		for y in range(-1, _h + 3):
			_sheet_piece(caps, Rect2(3 * 128, 3 * 128, 128, 128), Vector2(x * TW, y * TH - 64), Vector2(TW, TH), y * TH + TH)

## Columns of solid rock to be seen beyond the left wall.
func _rock_left() -> int:
	return int(_def.get("rock_left", 0))

func _sheet_piece(t: Texture2D, region: Rect2, top_left: Vector2, size: Vector2, depth: float) -> void:
	if t == null:
		return
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.region_enabled = true
	s.region_rect = region
	s.scale = size / region.size
	s.position = Vector2(top_left.x, depth)
	s.offset = Vector2(0, (top_left.y - depth) / s.scale.y)
	_sorted.add_child(s)

var _glow_tex: GradientTexture2D

## A soft pool of light that fades to nothing at its edge, breathing a little.
func _glow(x: float, y: float, r: float, tint: Color, depth: float) -> void:
	var g := Node2D.new()
	g.position = Vector2(x, depth)
	g.material = Fight.glow_material()
	if _glow_tex == null:
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.34))
		grad.set_color(1, Color(1, 1, 1, 0))
		grad.add_point(0.45, Color(1, 1, 1, 0.12))
		_glow_tex = _radial(grad, 128)
	var rr := r * 1.5
	g.draw.connect(func() -> void: g.draw_texture_rect(_glow_tex, Rect2(-rr, y - depth - rr, rr * 2, rr * 2), false, tint))
	_sorted.add_child(g)
	var tw := g.create_tween().set_loops()
	var d := 0.9 + randf() * 0.6
	tw.tween_property(g, "modulate:a", 0.5, d)
	tw.tween_property(g, "modulate:a", 1.0, d)

func _radial(grad: Gradient, size: int) -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.gradient = grad
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t

func _fitting(what: String, x: int, y: int) -> void:
	var props: Dictionary = Defs.DUNGEON["props"]
	if not props.has(what):
		# a piece from the story sheets
		_art(what, x, y)
		_solid[y * _w + x] = true
		if what.begins_with("st-rooms-"):
			# "st-rooms-keep-throne-empty" -> what she thinks of it is look.keep.throne-empty
			var rest := what.trim_prefix("st-rooms-")
			_furniture.append({"x": x, "y": y, "id": "look.%s.%s" % [rest.get_slice("-", 0), rest.substr(rest.find("-") + 1)]})
		return
	var m: Dictionary = props[what]
	var s: float = float(m["height"]) / float(m["bounds"][1])
	var size := s * 384.0
	var cx := (x + 0.5) * TW
	var on_wall := what == "torch"
	var foot := (y + 1) * TH - (30.0 if (on_wall or what == "witchlight") else 6.0)
	var t := Tex.tex("dg-prop-" + what)
	if t:
		_sorted.add_child(Tex.standing(t, cx, foot + 8 * s, 0.5, 1.0, size, size, foot + (40.0 if on_wall else 0.0)))
	if on_wall or what in ["witchlight", "glowcaps", "crystal"]:
		var tint: Color = Color("ffac38") if on_wall else {"witchlight": Color("36e5ff"), "glowcaps": Color("1de5fc"), "crystal": Color("b655ff")}[what]
		_glow(cx, foot - float(m["height"]) * 0.7, 150.0 if on_wall else 90.0, tint, foot + 50)
	if what == "witchlight":
		_witch = Vector2i(x, y)
	if not on_wall and what != "glowcaps":
		_solid[y * _w + x] = true

## A picture standing in a cell: a whole name, or one from the four sheets of dungeon fittings, or one of the plain props.
func _art(what: String, x: int, y: int, size := 1.45, flat := false) -> Sprite2D:
	var key := "dg-prop-" + what
	for k: String in [what, "st-dungeon-fittings-" + what, "st-dungeon-fittings-2-" + what, "st-dungeon-fittings-3-" + what, "st-dungeon-fittings-4-" + what]:
		if Tex.exists(k):
			key = k
			break
	# The round 8 fittings are drawn larger in their cell (440, foot at 428); the great gate fills three tiles.
	var late := key.contains("fittings-4-")
	if late and size == 1.45:
		size = 2.2 if key.contains("-gate-") else 1.6
	return _stand_picture(key, x, y, size, 428.0 / 440.0 if late else 356.0 / 368.0, flat)

## A picture from the second sheet of fittings: roots, the braziers in the snow.
func _art2(what: String, x: int, y: int, flat := false) -> Sprite2D:
	return _stand_picture("st-dungeon-fittings-2-" + what, x, y, 1.5, 428.0 / 440.0, flat)

func _stand_picture(key: String, x: int, y: int, size: float, foot_at: float, flat: bool) -> Sprite2D:
	var t := Tex.tex(key)
	if t == null:
		push_warning("no picture: " + key)
		return null
	var foot := (y + 1) * TH - 8
	var s := Tex.standing(t, (x + 0.5) * TW, foot, 0.5, foot_at, TW * size, TW * size, foot)
	if flat:
		s.position.y = 0
		s.offset.y += foot / s.scale.y
		_floor.add_child(s)
	else:
		_sorted.add_child(s)
	return s

# ---------------- creatures ----------------
func _spawn(kind: String, x: float, y: float) -> Enemy:
	var e := Enemy.new(self, kind, x, y)
	_sorted.add_child(e)
	enemies.append(e)
	return e

## The nearest open floor to a place inside a wall: one imp of the old guard room was put into a pillar.
func _open_floor(x: float, y: float) -> Vector2:
	for r: int in [0, 1, 2]:
		for off: Array in [[0, 0], [-r, 0], [r, 0], [0, -r], [0, r]]:
			if not blocked_px(x + off[0] * TW, y + off[1] * TH):
				return Vector2(x + off[0] * TW, y + off[1] * TH)
	return Vector2(x, y)

## A number that is this room's own, the same every day. (The sum wraps at 32 bits as it does in the Phaser game, so the
## same days bring the same surprises.)
func _salt(seed_: int, wrap: int) -> int:
	var a := seed_
	for c in room_id.to_utf8_buffer():
		a = (a * 31 + c) & 0xFFFFFFFF
		if a >= 0x80000000:
			a -= 0x100000000
	return a % wrap

## Each place has one more sort that takes the place of some of its usual ones, a different few each day; once the place's
## guardian is down, one room in three has a crowned one leading the rest.
func _variety(spawns: Array) -> Array:
	var out: Array = []
	for s: Array in spawns:
		out.append([str(s[0]), s[1], s[2]] + s.slice(3))
	if _def.get("boss") or _def.get("sealed") or (room_id == "rootway-1" and not G.flag("pip_02")):
		return out
	var salt := _salt(7, 997)
	var day := int(G.s["day"])
	if EXTRA.has(_area):
		for i in range(1, out.size()):
			if out[i].size() == 3 and G.day_roll(day, salt + i * 13) < 0.34:
				out[i][0] = EXTRA[_area]
	if out.size() >= 2 and out[0].size() == 3 and BEATEN.has(_area) and G.flag(BEATEN[_area]) and G.day_roll(day, salt + 5) < 0.34:
		out[0][0] = CROWNED[_area]
	return out

# ---------------- the world, as the player and the creatures ask about it ----------------
func floor_layer() -> Node2D:
	return _floor

func sorted_layer() -> Node2D:
	return _sorted

## Where the wall along the foot of the room begins to cover the floor.
func foot_wall() -> float:
	return (_h - 1) * TH - 64.0

## Cells shut by something that moves (blocks, doors, gates): puzzles.gd knows.
func _shut_cell(_x: int, _y: int) -> bool:
	return false

## A floor of its own in a cell, whatever the plan's patches say, or -1; and cells that must stay free: tools.gd knows.
func _ground_over(_x: int, _y: int) -> int:
	return -1
func _reserved(_x: int, _y: int) -> bool:
	return false

## The bodies of what cannot be walked through (scripts/walls.gd).
var walls: Walls = null

func cell_solid(x: int, y: int) -> bool:
	return _blocked_cell(x, y)

## People here, and solid things the user has laid down.
func solids() -> Array:
	var out := Stage.spot_solids()
	for n in _npcs:
		if n["npc"].visible:
			out.append([Walls.CIRCLE, n["npc"].x, n["npc"].y - 16, 40.0, 0.0])
	return out

func _blocked_cell(x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= _w or y >= _h:
		return true
	if _wall(x, y) or _pool_full(x, y) or _solid.has(y * _w + x) or _shut_cell(x, y):
		return true
	var ex := _exit_at(x, y)
	return not ex.is_empty() and _need(ex) != ""

func blocked_px(x: float, y: float) -> bool:
	if _blocked_cell(int(floor(x / TW)), int(floor(y / TH))) or Stage.spot_blocks(x, y):
		return true
	for n in _npcs:
		if n["npc"].visible and Vector2(n["npc"].x - x, n["npc"].y - 16 - y).length() < 58:
			return true
	return false

## What her steps sound like here.
func surface(x: float, y: float) -> String:
	var c := _ch(int(floor(x / TW)), int(floor(y / TH)))
	if c == "i" or c == "s":
		return "snow"
	if c == "w" or _is_pool(c):
		return "water"
	return "stone"

## A save made underground opens on the farm, by the door she went down: nothing of the room is kept.
func persist() -> void:
	pass

func shake(seconds: float, amount: float) -> void:
	if Prefs.shake():
		_shake_t = seconds
		_shake = amount

func _follow(delta: float) -> void:
	_cam.position = Vector2(player.px, player.py)
	if _shake_t > 0:
		_shake_t -= delta
		_cam.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	else:
		_cam.offset = Vector2.ZERO

func _build_camera() -> void:
	_cam = Camera2D.new()
	_cam.limit_left = -int(_rock_left() * TW)
	_cam.limit_top = -64
	_cam.limit_right = int(_w * TW)
	_cam.limit_bottom = int(_h * TH + 190)   # as in the yards: the last line comes up clear of the tool bar
	_cam.position = player.position
	_cam.position_smoothing_enabled = true
	_cam.position_smoothing_speed = 7.5
	add_child(_cam)
	_cam.make_current()
	_cam.reset_smoothing()

func _near(x: float, y: float, r := 150.0) -> bool:
	return Vector2(x - player.px, y - player.py).length() < r

func _by(t: Dictionary, r := 150.0) -> bool:
	var c := _centre(t["x"], t["y"])
	return _near(c.x, c.y, r)

## The cell right in front of her.
func _facing() -> Vector2i:
	var d := player.dir()
	return Vector2i(int(floor((player.px + d.x * TW * 0.8) / TW)), int(floor((player.py - 12 + d.y * TH * 0.85) / TH)))

## A few words from Arabella, over her head.
func _bark(text: String) -> void:
	Bark.say(self, player.px, player.py, text)
