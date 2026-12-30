class_name DungeonIron
extends DungeonTools
## The other two farm tools underground, and what they work on.
## The ice shovel (found in the Frost Cavern): cuts grooves in the ice, four squares at a time. A crystal that slides into a groove
## follows it round the corner and goes on from its end. The magnet hoe (found in the scrap vault): draws an iron crate along its line
## until it stands before her, over a plate or into a gap that it fills; a crate right before her it pushes off the other way (so she can
## never wall herself in: tests/dungeon_iron_ways.gd); and it takes the plates off machines.
##
## Things in data/rooms.json:
##   crate { x, y }         an iron crate: nobody can push it. Back where it was the next time she comes in
##   drop { x, y, after }   a portcullis that comes down once the flag "after" is set, and goes up with the plate doors
## A room may also say: through: { at: [x, y, w, h], flag, or: flag } (the flag is set once she has stood in that patch, or if the flag
## "or" was set before: together with a grate it makes the short way back, and leaves old saves an open road).
## A creature in "spawns" may be [kind, x, y, "plated"]: blows hardly mark it until the magnet has its plate.

const GROOVES := 4        ## squares of ice that stay cut at a time
const PULL := 6           ## how far the magnet reaches, in squares
const TURN_ := {Vector2i.RIGHT: "right", Vector2i.LEFT: "left", Vector2i.DOWN: "front", Vector2i.UP: "back"}

var _crates: Array = []       # { x, y, sprite, tween }
var _sunk: Dictionary = {}    # gaps with a crate in them: cell -> its picture
var _drops: Array = []        # { x, y, after, sprite }
var _cuts: Node2D             # the grooves, drawn on the ice

# ---------------- the plan ----------------
func _place_thing(t: Dictionary) -> void:
	var x := int(t["x"])
	var y := int(t["y"])
	match str(t["kind"]):
		"crate":
			_crates.append({"x": x, "y": y, "sprite": _crate_picture(x, y), "tween": null})
		"drop":
			_drops.append({"x": x, "y": y, "after": str(t["after"]), "sprite": _art("portcullis-shut", x, y, 1.7)})
		_:
			super(t)

func _set_up_tools() -> void:
	_cuts = Node2D.new()
	_cuts.draw.connect(_draw_grooves)
	_floor.add_child(_cuts)
	if not _st.has("grooves"):
		_st["grooves"] = []
	var way: Variant = _def.get("through")
	if way and way.get("or") and G.flag(way["or"]):
		G.set_flag(way["flag"])
	super()

func _shut_cell(x: int, y: int) -> bool:
	return super(x, y) or not _crate_at(Vector2i(x, y)).is_empty() or _drops.any(func(d: Dictionary) -> bool: return d["x"] == x and d["y"] == y and _is_down(d))

func _reserved(x: int, y: int) -> bool:
	return super(x, y) or not _crate_at(Vector2i(x, y)).is_empty()

func _is_down(d: Dictionary) -> bool:
	return bool(G.flag(d["after"])) and not _was_open

func _pressed(p: Dictionary) -> bool:
	return super(p) or (not p.has("soil") and not p.has("basin") and not _crate_at(Vector2i(p["x"], p["y"])).is_empty())

func _respan() -> void:
	super()
	for c: Vector2i in _sunk:
		_spans[c] = "crate"

func _use_tool(id: String) -> void:
	match id:
		"shovel": _cut_ice()
		"hoe": _pull_iron()
		_: super(id)

func _tick_tools(dt: float) -> void:
	super(dt)
	for d in _drops:
		var down := _is_down(d)
		if down != d["sprite"].visible:
			d["sprite"].visible = down
			if _clock > 0.3:
				Sfx.play("portcullis-drop" if down else "portcullis-rise")
				shake(0.12, 4.0)
	var way: Variant = _def.get("through")
	if way and not G.flag(way["flag"]):
		var at: Array = way["at"]
		if Rect2i(at[0], at[1], at[2], at[3]).has_point(Vector2i(int(floor(player.px / TW)), int(floor(player.py / TH)))):
			G.set_flag(way["flag"])
			Sfx.play("portcullis-rise", 0.8)
			Sfx.play("puzzle-solved", 0.7)
			shake(0.15, 4.0)
			_goal()

# ---------------- the ice shovel ----------------
func _grooved(c: Vector2i) -> bool:
	return c in _st["grooves"]

## May the shovel cut here? On bare ice only, and not where something stands or lies.
func _may_cut(c: Vector2i) -> bool:
	return _ch(c.x, c.y) == "i" and not _reserved(c.x, c.y) and not _blocked_cell(c.x, c.y)

func _cut_ice() -> void:
	if player.busy():
		return
	var c := _facing()
	if not _may_cut(c):
		if _ch(c.x, c.y) == "i":
			Sfx.play("ui-error", 0.6)
		return
	player.swing(func(_n: int) -> void: _groove(c), "dig")

## One square more, or one that is there smoothed over. Past the fourth the oldest freezes shut.
func _groove(c: Vector2i) -> void:
	var cuts: Array = _st["grooves"]
	var at := _centre(c.x, c.y, 0.5)
	if c in cuts:
		cuts.erase(c)
		Sfx.play("ice-push", 0.4)
	else:
		if cuts.size() >= GROOVES:
			cuts.pop_front()
			Sfx.play("freeze", 0.35)
			if not G.flag("told_grooves"):
				G.set_flag("told_grooves")
				Hud.toast(Story.text("dungeon.groove_closes"), 2500)
		cuts.append(c)
		Sfx.play("dig", 0.7)
		Sfx.play("seal-crack", 0.35)
		Fight.effect(self, "st-fx-2-snow-gust", at.x, at.y - 10, {"size": 120.0, "depth": at.y + 30, "alpha": 0.8, "time": 0.35})
	_cuts.queue_redraw()

## The squares a crystal goes over when it is pushed from here, the last of them where it stops.
func _slide(from: Vector2i, d: Vector2i) -> Array:
	var out: Array = []
	var been := {}
	var at := from
	while true:
		var n := at + d
		if (_blocked_cell(n.x, n.y) and n != from) or not _exit_at(n.x, n.y).is_empty() or been.has([n, d]):
			return out
		been[[n, d]] = true
		out.append(n)
		at = n
		if _grooved(at) and not _grooved(at + d):
			var left := Vector2i(d.y, -d.x)
			var right := -left
			if _grooved(at + left) != _grooved(at + right):
				d = left if _grooved(at + left) else right
	return out

## A crystal slides until something stops it, and round the corners the shovel has cut for it.
func _push(b: Dictionary, d: Vector2) -> void:
	var way := _slide(Vector2i(b["x"], b["y"]), Vector2i(d))
	if way.is_empty():
		Hud.toast(Story.text("dungeon.block_stuck"), 900)
		return
	b["x"] = way[-1].x
	b["y"] = way[-1].y
	Sfx.play("ice-push")
	_stop_sliding(b)
	var sp: Sprite2D = b["sprite"]
	var tw := sp.create_tween()
	b["tween"] = tw
	for c: Vector2i in way:
		tw.tween_property(sp, "position", Vector2((c.x + 0.5) * TW, (c.y + 1) * TH - 8), 0.09)
	tw.tween_callback(func() -> void:
		if _plates.any(func(p: Dictionary) -> bool: return p["x"] == b["x"] and p["y"] == b["y"]):
			Sfx.play("plate")
		_check_doors())

## Is there a groove across this line? The first square of one that it crosses, or (-1, -1). (The Frost Wolf's run asks.)
func groove_on(from: Vector2, to: Vector2) -> Vector2i:
	var n := maxi(1, int(from.distance_to(to) / 20.0))
	for i in range(1, n + 1):
		var p := from.lerp(to, float(i) / n)
		var c := Vector2i(int(floor(p.x / TW)), int(floor(p.y / TH)))
		if _grooved(c):
			return c
	return Vector2i(-1, -1)

## The ice closes over a groove that has been fallen into.
func close_groove(c: Vector2i) -> void:
	_st["grooves"].erase(c)
	_cuts.queue_redraw()

# ---------------- the magnet hoe ----------------
func _crate_at(c: Vector2i) -> Dictionary:
	for k in _crates:
		if k["x"] == c.x and k["y"] == c.y:
			return k
	return {}

func _her_cell() -> Vector2i:
	return Vector2i(int(floor(player.px / TW)), int(floor((player.py - 12) / TH)))

## What the magnet would take hold of now: { crate } or { foe }, or {}.
func _iron_aim() -> Dictionary:
	var d := Vector2i(player.dir())
	var from := Vector2(player.px, player.py - 12)
	var c := _her_cell()
	var hold := {}
	var near := (PULL + 0.5) * (TW if d.x else TH)
	for i in PULL:
		c += d
		var k := _crate_at(c)
		if not k.is_empty():
			hold = {"crate": k}
		elif not _blocked_cell(c.x, c.y) or _empty(c.x, c.y):
			continue
		near = (_centre(c.x, c.y, 0.5) - from).dot(Vector2(d))
		break
	for e: Enemy in enemies:
		var off := Vector2(e.x, e.y - 12) - from
		var ahead := off.dot(Vector2(d))
		var beside := absf(off.x) if d.y else absf(off.y)
		if not e.dead and e.kind in Enemy.SCRAP and ahead > 0 and ahead < near and beside < (130.0 if e is Boss else 60.0):
			near = ahead
			hold = {"foe": e}
	return hold

## The squares a crate goes over when it is drawn from c towards her: the last is where it stops, or the gap it falls into.
func _drawn(from: Vector2i, to: Vector2i) -> Array:
	var d := (to - from).sign()
	var out: Array = []
	var c := from + d
	while c != to:
		if _empty(c.x, c.y):
			out.append(c)
			return out
		if _blocked_cell(c.x, c.y):
			return out
		out.append(c)
		c += d
	return out

## Where the crate at k goes when she uses the hoe from this square: to her, or, right before her, off the other way.
func _iron_way(k: Vector2i, her: Vector2i) -> Array:
	var d := k - her
	if absi(d.x) + absi(d.y) != 1:
		return _drawn(k, her)
	var out: Array = []
	var c := k + d
	while out.size() < PULL and _exit_at(c.x, c.y).is_empty():
		if _empty(c.x, c.y):
			out.append(c)
			break
		if _blocked_cell(c.x, c.y):
			break
		out.append(c)
		c += d
	return out

func _pull_iron() -> void:
	if player.busy():
		return
	player.swing(func(_n: int) -> void: _magnet(_iron_aim()), "hoe")

func _magnet(aim: Dictionary) -> void:
	if aim.is_empty():
		Sfx.play("reach", 0.35)
		return
	Sfx.play("spring-wind", 0.6)
	if aim.has("foe"):
		var foe: Enemy = aim["foe"]
		_pull_lines(Vector2(foe.x, foe.y - (150 if foe is Boss else 40)))
		if foe is Boss:
			if foe.magnetised():
				Hud.toast(Story.text("dungeon.boss_magnetised"), 1500)
				shake(0.2, 7.0)
		else:
			foe.tugged(Vector2(player.px, player.py))
		return
	var k: Dictionary = aim["crate"]
	_pull_lines(_centre(k["x"], k["y"], 0.4))
	_draw_in(k, _her_cell())

func _draw_in(k: Dictionary, to: Vector2i) -> void:
	var way := _iron_way(Vector2i(k["x"], k["y"]), to)
	if way.is_empty():
		Sfx.play("ui-error", 0.5)
		return
	var end: Vector2i = way[-1]
	var falls := _empty(end.x, end.y)
	Sfx.play("gate-chain", 0.6)
	Sfx.play("ice-push", 0.3)
	# whoever stands in its way
	for e: Enemy in enemies.duplicate():
		if not e.dead and not e is Boss and Vector2i(int(floor(e.x / TW)), int(floor(e.y / TH))) in way:
			if e.hit(Fight.sickle_power() * 2, _centre(k["x"], k["y"]), 420.0, "", true) and G.add_xp(e.stats["xp"]):
				event("level-up", null)
	_stop_sliding(k)
	var sp: Node2D = k["sprite"]
	var tw := sp.create_tween()
	k["tween"] = tw
	for c: Vector2i in way:
		tw.tween_property(sp, "position", Vector2((c.x + 0.5) * TW, (c.y + 1) * TH - 8), 0.07)
	if falls:
		_crates.erase(k)
		_sunk[end] = null
		_respan()
		tw.tween_property(sp, "position:y", (end.y + 1) * TH + 40.0, 0.12)
		tw.tween_callback(func() -> void:
			sp.queue_free()
			_sunk[end] = _sunk_picture(end)
			Sfx.play("pond-plop" if _is_water(end) else "panel-fall")
			shake(0.15, 6.0))
		return
	k["x"] = end.x
	k["y"] = end.y
	tw.tween_callback(func() -> void:
		if _plates.any(func(p: Dictionary) -> bool: return p["x"] == end.x and p["y"] == end.y):
			Sfx.play("plate")
		_check_doors())

## An iron crate, for somebody without the hoe.
func _tool_look() -> Dictionary:
	if not G.flag("has_magnet_hoe"):
		for k in _crates:
			if _by(k, 165):
				return {"label": "Look at the crate", "run": Story.tell.bind("dungeon.iron_crate")}
	return super()

# ---------------- drawing ----------------
## Lines of pull from the hoe to what it holds.
func _pull_lines(to: Vector2) -> void:
	var from := Vector2(player.px, player.py - 60)
	var n := Node2D.new()
	n.position = Vector2(0, maxf(from.y, to.y) + 80)
	n.material = Fight.glow_material()
	var side := (to - from).orthogonal().normalized()
	n.set_meta("k", 0.0)
	n.draw.connect(func() -> void:
		var k: float = n.get_meta("k")
		for i in 5:
			var pts := PackedVector2Array()
			for s in 15:
				var u := s / 14.0
				pts.append(to.lerp(from, u) + side * sin(u * PI) * (i - 2) * 26.0 * (1.0 - k * 0.6) - n.position)
			n.draw_polyline(pts, Color(1.0, 0.55 + 0.1 * i, 0.4, 0.75 * (1.0 - k)), 5.0, true))
	_sorted.add_child(n)
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		n.set_meta("k", k)
		n.queue_redraw(), 0.0, 1.0, 0.35)
	tw.tween_callback(n.queue_free)

## A crate bound in iron, with a brass plate on it so that it is not taken for one of the wooden ones.
func _crate_picture(x: int, y: int) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2((x + 0.5) * TW, (y + 1) * TH - 8)
	var t := Tex.tex("obj-crate")
	var plate := Tex.tex("st-gear-brass-plate")
	n.draw.connect(func() -> void:
		n.draw_set_transform(Vector2(0, -8), 0.0, Vector2(1.0, 0.32))
		n.draw_circle(Vector2.ZERO, 66.0, Color(0.07, 0.03, 0.09, 0.45))
		n.draw_set_transform(Vector2.ZERO)
		if t:
			n.draw_texture_rect(t, Rect2(-76, -140, 152, 152), false, Color(0.66, 0.74, 0.88))
		if plate:
			n.draw_texture_rect(plate, Rect2(-47, -73, 62, 62), false))
	_sorted.add_child(n)
	return n

## The top of a crate that lies in a gap, level with the floor.
func _sunk_picture(c: Vector2i) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2((c.x + 0.5) * TW, (c.y + 0.5) * TH)
	n.draw.connect(func() -> void:
		var r := Rect2(-TW * 0.5 + 5, -TH * 0.5 + 5, TW - 10, TH - 10)
		n.draw_rect(r.grow(4), Color("1a1420"))
		n.draw_rect(r, Color("545a72"))
		for i in 4:
			n.draw_rect(Rect2(r.position.x + 9, r.position.y + 9 + i * 18, r.size.x - 18, 14), Color("6c7690") if i % 2 else Color("626b85"))
		n.draw_rect(r.grow(-4), Color("8f9ab4"), false, 5.0)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			n.draw_circle(q * (r.size / 2 - Vector2(11, 11)), 5.0, Color("d9b25a")))
	_floor.add_child(n)
	return n

## The grooves: a trough in each square, joined to its neighbours.
func _draw_grooves() -> void:
	for pass_ in 3:
		var wide: float = [58.0, 46.0, 26.0][pass_]
		var tint: Color = [Color(0.93, 0.99, 1.0, 0.95), Color(0.2, 0.42, 0.62, 0.95), Color(0.1, 0.25, 0.44, 0.9)][pass_]
		for c: Vector2i in _st["grooves"]:
			var at := Vector2((c.x + 0.5) * TW, (c.y + 0.5) * TH)
			var joined := false
			for o: Vector2i in N4:
				if _grooved(c + o):
					joined = true
					var half := Vector2(o) * Vector2(TW, TH) * 0.5
					var across := Vector2(wide * 0.5, wide * 0.36) * Vector2(absf(o.y), absf(o.x))
					var a := at - across
					var b := at + half + across
					_cuts.draw_rect(Rect2(a.min(b), (b - a).abs()), tint)
			_cuts.draw_set_transform(at, 0.0, Vector2(1.0 if joined else 1.7, 0.72 if joined else 1.0))
			_cuts.draw_circle(Vector2.ZERO, wide * 0.5, tint, true, -1, true)
			_cuts.draw_set_transform(Vector2.ZERO)

## With the shovel in hand: the square it would cut, and the way the crystal before her would go. With the hoe: what it would take hold of.
func _draw_marks() -> void:
	super()
	if G.locked > 0 or not Hud.underground:
		return
	var id := G.selected()
	if id == "shovel":
		var c := _facing()
		var b := _block_at(c)
		if b.is_empty():
			if _may_cut(c):
				_mark_out({"x": c.x, "y": c.y}, Color("d6f6ff"))
			return
		_draw_way(_slide(c, Vector2i(player.dir())))
	elif id == "hoe":
		var aim := _iron_aim()
		if aim.has("crate"):
			_mark_out(aim["crate"], Color("ffb49a"))
			_draw_way(_iron_way(Vector2i(aim["crate"]["x"], aim["crate"]["y"]), _her_cell()))

## Dots along the way something would go, the last of them where it stops.
func _draw_way(way: Array) -> void:
	for i in way.size():
		var at := Vector2((way[i].x + 0.5) * TW, (way[i].y + 0.5) * TH)
		_marks.draw_circle(at, 8.0 if i < way.size() - 1 else 14.0, Color(0.08, 0.3, 0.5, 0.75), true, -1, true)
		_marks.draw_circle(at, 5.0 if i < way.size() - 1 else 10.0, Color(1, 1, 1, 0.9), true, -1, true)
