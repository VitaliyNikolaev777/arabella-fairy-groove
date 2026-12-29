extends Node2D
## Any place away from the farm: a neighbour's yard, the room inside her house, Moss & Key, Copperfall, and Arabella's own room
## at Turnip Manor (place "manor", layer "in"). (Game/src/scenes/place.ts)
##
## What stands in a place comes from Defs.PLACES (see places.gd) and who is there from people.gd. main.goto_place() builds one.
## To lay something of your own over a place, make edit/<place>_out.tscn or edit/<place>_in.tscn ("pip_out", "manor_in"): it is
## added on top at the end of _ready(), and event spots in it are offered before anything else here (Stage.spot_target).

const KIND := "Place"
const TW := Defs.TW
const TH := Defs.TH
const DARK := Color("00011e")
## The stall keepers of Copperfall and the column each stands in.
const KEEPERS := {"sweets": 8, "grill": 11, "pies": 14}
## Copperfall's three hot-food stalls: [name on the button, number for Shop.food_stall].
const FOOD_STALLS := {
	"stall-skewers": ["Skewers and broth", 0], "vendor-grill": ["Skewers and broth", 0],
	"stall-pies": ["The pie cart", 1], "vendor-pies": ["The pie cart", 1],
	"stall-sweets": ["Sweet things", 2], "vendor-sweets": ["Sweet things", 2],
}

var main: Node
var place_id := "pip"
var layer_id := "out"
## The square to stand on, [] for just inside the way in; and which way she looks, "front" or "back".
var entry: Array = []
var entry_face := "back"

var player: Player
var friend: Node2D            # the fairy walking with her
## Everybody here: [{ spot (from People.people_at), npc }].
var npcs: Array = []
## A new game: the screen stays dark until the opening scene has its painting up (read by main.gd).
var holds_dark := false
var abed := false                ## she is in her bed when the room opens; whoever opened it calls get_up()

var _def: Dictionary
var _layer: Dictionary        # a copy: what is moved or added here is forgotten on leaving
var _indoors := false
var _floor: Node2D            # what lies flat or hangs on the wall: never in front of her
var _shades: Node2D
var _hatches: Node2D
var _sorted: Node2D           # what stands up, sorted by the line of its foot
var _front: Sprite2D
var _front_key := ""
var _cam: Camera2D
var _leaving := false
var _two_frame: Array = []    # pictures with a second frame: [sprite, first, second, now and then]
var _frame_t := 0.0
var _keepers: Array = []      # { id, x, y, sprite }
var _who := ""                # who was here at the last count, as one string
var _count_t := 0.0
var _marks: Array = []        # what an event has stood here: the story's mark, and px, py, cx, cy
var _mark_sprites: Array = []
var _sails: Array = []
var _posts: Array = []        # Lumi's watch posts: { x, y, lit, sprite }

# ---- building the place ----
func _ready() -> void:
	# The cores are in the cage: at her own forge Ember goes to her bench, so the errand can be finished with her there.
	if place_id == "ember" and G.s["party"] == "ember" and Hearts67.ember_at_bench():
		G.s["party"] = ""
	_def = Defs.PLACES[place_id]
	_layer = _def[layer_id].duplicate(true)
	_indoors = layer_id == "in"
	_draw_ground()
	_floor = _child_layer()
	if _indoors:
		_draw_walls()
	_shades = _child_layer()
	_hatches = _child_layer()
	_sorted = _child_layer()
	_sorted.y_sort_enabled = true
	if _layer.has("house"):
		_draw_house()
	if _indoors and place_id == "manor":
		if G.flag("shy_seed"):
			_draw_shy_seed()
		if G.flag("groove"):
			_furnish_for_five()
	_draw_props()
	if place_id == "copperfall":
		_dress_square()

	var at: Array = entry if entry.size() == 2 else [_layer["exits"][0][0], _layer["exits"][0][1] - 1]
	player = Player.new(self, (at[0] + 0.5) * TW, (at[1] + 0.8) * TH)
	player.face = entry_face
	_sorted.add_child(player)
	_set_camera()

	Hud.show_hud = true
	Hud.indoors = _indoors
	Hud.underground = false
	Hud.prompt = ""
	_set_sky()
	_sounds()
	if not _indoors:
		Hud.toast(_def["name"], 1800)
	if place_id == "lumi" and not _indoors and G.flag("lumi_05_posts"):
		_stand_posts()
	_draw_marks()
	_sync_people()
	_begin()
	if not G.flag("visited_" + place_id):
		G.set_flag("visited_" + place_id)
	Stage.entered(self, "%s_%s" % [place_id, layer_id])

func _exit_tree() -> void:
	if _abed:   # left while she lies in bed: she must not stay held
		_abed = null
		G.locked -= 1
	Hud.indoors = false
	Hud.sky = ""

func _child_layer() -> Node2D:
	var n := Node2D.new()
	add_child(n)
	return n

func _draw_ground() -> void:
	var l := _layer
	var winter := not _indoors and G.season() == "Winter"
	var look := func(m: int) -> int:
		if winter and m == Defs.M["meadow"]:
			return Defs.M["snow"]
		return Defs.M["frost"] if winter and m == Defs.M["clover"] else m
	var floor_id: int = l["ground"][1][0] if _indoors else Defs.M["meadow"]
	var joins := {Defs.M["watered"]: Defs.M["tilled"], Defs.M["stone"]: Defs.M["path"], Defs.M["rug"]: floor_id}
	var ground := TileGround.new()
	add_child(ground)
	# A yard scrolls on two lines past its foot, so that nothing hides behind the tool bar: the grass and the road out go on there.
	var foot: int = 0 if _indoors else 2
	ground.setup(l["w"], l["h"] + foot, 0,
		func(x: int, y: int) -> int: return -1 if x < 0 or y < 0 or x >= l["w"] or y >= l["h"] + foot else look.call(l["ground"][mini(y, l["h"] - 1)][x]),
		func(_x: int, _y: int) -> int: return look.call(floor_id),
		func(id: int) -> int: return joins.get(id, id))

func _picture(parent: Node2D, key: String, x: float, bottom: float) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.position = Vector2(x, bottom - t.get_height())
	parent.add_child(s)

func _patch(parent: Node2D, r: Rect2, colour: Color) -> void:
	var c := ColorRect.new()
	c.color = colour
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

## The back wall is two tiles tall: a beam course above, and the painted wall below it, with windows and shelves let in where
## nothing tall stands. The row below the floor is dark but for the doormat.
func _draw_walls() -> void:
	var w: int = _layer["w"]
	var ex: int = _layer["exits"][0][0]
	var ey: int = _layer["exits"][0][1]
	_patch(_floor, Rect2(0, ey * TH, ex * TW, TH), DARK)
	_patch(_floor, Rect2((ex + 1) * TW, ey * TH, (w - ex - 1) * TW, TH), DARK)
	var windows: Array = []
	for x in w:
		_picture(_floor, "st-cottage-wall-2-upper", x * TW, 0)
		var clear := _prop(x, 0) == "" and _prop(x, 1) == ""
		var piece := "middle"
		if x == 0:
			piece = "left"
		elif x == w - 1:
			piece = "right"
		elif clear and x % 4 == 2:
			piece = "2-window"
		elif clear and x % 4 == 0:
			piece = "2-shelf"
		if piece == "2-window":
			# The Manor's window sits half a tile left, clear of the hearth, so there is room under it for the shy seed's pot.
			var wx := x * TW - (TW / 2 if place_id == "manor" and x == 2 else 0.0)
			if wx != x * TW:
				piece = "middle"
			windows.append(wx)
		_picture(_floor, "st-cottage-wall-" + piece, x * TW, TH)
	for wx: float in windows:
		_picture(_floor, "st-cottage-wall-2-window", wx, TH)
		_draw_window(wx)

## What a window shows follows the hour and the weather: night with stars, dusk, rain, snow, or a plain bright day.
func _draw_window(wx: float) -> void:
	var night := G.is_night()
	var snow := G.season() == "Winter"
	var dusk: bool = not night and (G.s["minutes"] >= 18 * 60 or G.s["minutes"] < 6 * 60)
	var pane := Rect2(wx + 46, 22, 35, 37)
	if night:
		_patch(_floor, pane, Color(Color("0a0f3a"), 0.78))
		for star in [Vector2(52, 28), Vector2(70, 33), Vector2(60, 46), Vector2(75, 51)]:
			_patch(_floor, Rect2(wx + star.x, star.y, 2, 2), Color(Color("fff6c8"), 0.95))
	elif G.s["rain"] and not snow:
		_patch(_floor, pane, Color(Color("5d6b80"), 0.6))
	elif snow:
		_patch(_floor, pane, Color(Color("e8f0fa"), 0.62))
	elif dusk:
		_patch(_floor, pane, Color(Color("e88a4a"), 0.45))

## The house front for the hour and the season (lit windows after dark, a white roof in winter).
func _draw_house() -> void:
	var h: Dictionary = _layer["house"]
	_front_key = Weather.front_key(h["id"], G.is_night(), G.season() == "Winter")
	var t := Tex.tex(_front_key)
	if t == null:
		return
	var b: Dictionary = Defs.BUILDINGS[h["id"]]
	var k := minf(885.0 / b["width"], 836.0 / b["height"])
	var hx: float = (h["x"] + 3.5) * TW
	var hy: float = (h["y"] + 5) * TH
	_front = Tex.standing(t, hx, hy, b["pivot"][0] / 544.0, b["pivot"][1] / 544.0, t.get_width() * k, t.get_height() * k, hy - 20)
	_sorted.add_child(_front)

## After the good ending the Manor is furnished for five: a fifth chair, a long table, a warm kettle, and what the tenth events left behind.
func _furnish_for_five() -> void:
	var things := [[2, 3, "long-table-set", true], [4, 3, "fifth-chair", true], [2, 1, "kettle-warm", true], [4, 1, "scowl-vase", G.flag("pip_10")], [0, 1, "midwinter-wreath", G.flag("midwinter_bloom")]]
	for t in things:
		if t[3] and _prop(t[0], t[1]) == "":
			_layer["props"][t[1]][t[0]] = "groove-" + t[2]

## How far the shy seed has grown: a stage for every heart or two of Pip's. Full bloom, and its name, wait for the event that
## names it (Pip's tenth): before that it stops at the gold-edged bud.
func _shy_stage() -> int:
	return mini(6 if G.flag("pip_10") else 5, clampi(ceili(G.s["hearts"]["pip"] * 6 / 10.0), 1, 6))

## Its pot stands on the floor under the Manor window (the window is too small to hold it).
func _draw_shy_seed() -> void:
	var names: Array = Defs.META["story"]["shy-seed"]["labels"]
	var t := Tex.tex("st-shy-seed-" + names[_shy_stage() - 1])
	var x := 2 * TW + 10
	var y := TH + 46
	_shade(Vector2(x, y - 4), 70, 18, Color(0, 0, 0, 0.22))
	if t:
		_sorted.add_child(Tex.standing(t, x, y, 0.5, 1.0, 104, 104, y))

func _shade(at: Vector2, w: float, h: float, colour: Color) -> void:
	var n := Node2D.new()
	n.position = at
	n.draw.connect(func() -> void:
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, h / w))
		n.draw_circle(Vector2.ZERO, w / 2, colour))
	_shades.add_child(n)

## Everything that stands on the squares of this place.
func _draw_props() -> void:
	for y in _layer["h"]:
		for x in _layer["w"]:
			var kind := _prop(x, y)
			if kind != "":
				_draw_prop(kind, x, y)

func _draw_prop(kind: String, x: int, y: int) -> void:
	var d := Defs.prop(kind)
	var key := str(d.get("tex", ""))
	if key == "":
		return   # a square something bigger covers, or where a stall keeper stands
	var t := Tex.tex(key if Tex.exists(key) else str(Defs.prop("market-stall")["tex"]))
	var base: float = y * TH + TH * float(d.get("foot", 0.9))
	var at_x := (x + 0.5) * TW
	var w: float = d["size"]
	var h := w * float(d.get("tall", 1.0))
	if kind == "notice-pillar":
		h = w * 1.5
	if kind == "fountain" and _layer.has("house"):   # in a yard it stands on four squares, the basin exactly two across; Copperfall's keeps its one
		at_x += TW / 2
		w *= 1.08
		h = w
	var oy := float(d.get("oy", 1.0))
	if kind in Places.FLAT:
		_floor.add_child(Tex.standing(t, at_x, base, 0.5, oy, w, h, base))
		return
	# A bed is lain on: she is over it while her feet are on the square it covers, and behind it only from the square beyond its head.
	var s := Tex.standing(t, at_x, base, 0.5, oy, w, h, y * TH if kind == "bed" else base)
	_sorted.add_child(s)
	# A trial: a soft shadow on the ground under each standing thing, in the yard of Moss & Key only, to see whether the street sits better for it.
	if place_id == "shop" and not _indoors:
		var size: float = d["size"]
		_shade(Vector2(at_x + size * 0.07, base - 2), size * 0.92, size * 0.26, Color(Color("0a0a1e"), 0.34))
	# Two-frame pictures: steam over the stalls, and the cat that opens one eye now and then.
	if key.ends_with("-1") and Tex.exists(key.trim_suffix("-1") + "-2"):
		_two_frame.append([s, key, key.trim_suffix("-1") + "-2", kind.contains("cat")])

## Copperfall's square: the stall keepers beside their stalls, bunting overhead, and the fair's arch, maypole and prize table on fair day.
func _dress_square() -> void:
	for id: String in KEEPERS:
		var t := Tex.tex("st-copperfall-vendors-vendor-%s-front-idle" % id)
		if t == null:
			continue
		var x: float = (KEEPERS[id] + 0.5) * TW
		var y := 7 * TH + TH * 0.9
		var k := TW * 1.74 / t.get_height()
		var s := Tex.standing(t, x, y, 0.5, 1.0, t.get_width() * k, t.get_height() * k, y)
		_sorted.add_child(s)
		_keepers.append({"id": id, "x": x, "y": y, "sprite": s})
	for b in [["bunting-a", 7.5], ["bunting-b", 13.5]]:
		var t := Tex.tex("st-copperfall-dressing-" + b[0])
		if t:
			var s := Tex.standing(t, b[1] * TW, 5.1 * TH, 0.5, 0.0, TW * 4, TW, 5.1 * TH)
			s.z_index = 50   # hung over everybody's heads
			_floor.add_child(s)
	var today := int(G.s["day"])
	if int(G.s["seen"].get("fair", -9)) in [today, today - 1] or int(G.flag("pip_fair_day")) == today:
		for f in [["fair-arch", 10.5, 10.4, 3.4], ["fair-maypole", 6.5, 4.2, 2.4], ["fair-prize-table", 13.5, 3.6, 2.0]]:
			var t := Tex.tex("st-fair-" + f[0])
			if t:
				_sorted.add_child(Tex.standing(t, f[1] * TW, f[2] * TH, 0.5, 1.0, TW * f[3], TW * f[3], f[2] * TH))

func _set_camera() -> void:
	_cam = Camera2D.new()
	if _indoors:
		_cam.position = Vector2(_layer["w"] * TW / 2, _layer["h"] * TH / 2)   # half a square higher than the middle: her last line is clear of the tool bar
	else:
		_cam.limit_left = 0
		_cam.limit_right = int(_layer["w"] * TW)
		_cam.limit_top = -64
		_cam.limit_bottom = int(_layer["h"] * TH + 190)   # it scrolls on past the last row, so nothing down there sits behind the tool bar
		_cam.position = player.position
		_cam.position_smoothing_enabled = true
		_cam.position_smoothing_speed = 7.5
	add_child(_cam)
	_cam.make_current()
	_cam.reset_smoothing()

## What starts by itself on walking in.
func _begin() -> void:
	if abed:
		lie_down()
	# A new game opens on the sentencing: the dark stays until that painting is up. The game is held from the first frame: a press
	# of the talk button in the moment before the first line used to start a Look at whatever stood by the bed, and the two collided.
	if not G.flag("intro"):
		holds_dark = true
		Hud.show_hud = false
		Hud.fade(true, 0.0)
		_intro()
	if place_id == "shop" and not _indoors:
		_after(0.7, func() -> void:
			if not await Hearts.pip_fair() and not await Hearts89.bloom_roll():
				await Hearts.fair())
	if place_id == "pip" and not _indoors and Hearts89.pip_missing():
		_after(0.6, func() -> void: await Hearts89.pip08())
	if place_id == "manor" and _indoors:
		_after(0.5, func() -> void:
			if await Hearts89.weave_crown():
				return
			if Hearts67.table_ready() and G.once_per_day("table"):
				Hud.toast(Story.text("place.note_long_table"), 2800))

func _intro() -> void:
	G.locked += 1
	await Tale.intro()
	G.locked -= 1
	if is_inside_tree():
		Hud.show_hud = true

## Do this a moment from now, unless she has left by then.
func _after(seconds: float, what: Callable) -> void:
	create_tween().tween_callback(what).set_delay(seconds)

# ---- what the actors ask of a place ----
func sorted_layer() -> Node2D:
	return _sorted
func floor_layer() -> Node2D:
	return _floor

func surface(_x: float, _y: float) -> String:
	return "wood" if _indoors else ("snow" if G.season() == "Winter" else "stone")

func _prop(x: int, y: int) -> String:
	return Places.prop_at(_layer, x, y)

func _cell_blocked(x: int, y: int) -> bool:
	var l := _layer
	if x < 0 or y < 0 or x >= l["w"] or y >= l["h"] or l["ground"][y][x] < 0:
		return true
	if l["ground"][y][x] == Defs.M["pond"]:
		return true   # a yard's pond is water, not lawn: nobody walks on it
	if Places.under_house(l, x, y) or Places.under_fountain(l, x, y):
		return true
	var kind := _prop(x, y)
	return kind != "" and not kind in Places.FLAT and bool(Defs.prop(kind).get("block", false))

## The bodies of what cannot be walked through (scripts/walls.gd).
var walls: Walls = null

func cell_solid(x: int, y: int) -> bool:
	return _cell_blocked(x, y)

## What is solid and not a square: people, benches and tea tables, the shy seed's pot, and what the user has laid down.
func solids() -> Array:
	var out := Stage.spot_solids()
	if place_id == "manor" and _indoors and G.flag("shy_seed"):
		out.append([Walls.CIRCLE, 2 * TW + 10, TH + 34, 24.0, 0.0])
	if _wide == null:
		_wide = []
		for y in _layer["h"]:
			for x in _layer["w"]:
				if _prop(x, y) in ["bench", "tea-table"]:
					_wide.append([Walls.RECT, (x + 0.5) * TW, (y + 0.5) * TH, TW * 1.9, TH])
	out.append_array(_wide)
	for n in npcs:
		out.append([Walls.CIRCLE, n["npc"].x, n["npc"].y - 16, 40.0, 0.0])
	return out
var _wide: Variant = null

func blocked_px(x: float, y: float) -> bool:
	var tx := floori(x / TW)
	var ty := floori(y / TH)
	if _cell_blocked(tx, ty) or Stage.spot_blocks(x, y):
		return true
	# the shy seed's pot is a thing on the floor, not a picture of one
	if place_id == "manor" and _indoors and G.flag("shy_seed") and Vector2(x - (2 * TW + 10), (y - (TH + 34)) * 1.6).length() < 46:
		return true
	# a garden seat and a tea table are drawn two squares wide, and are solid that wide
	for bx in [tx - 1, tx + 1]:
		if _prop(bx, ty) in ["bench", "tea-table"] and absf(x - (bx + 0.5) * TW) < TW * 0.95:
			return true
	for n in npcs:
		if Vector2(n["npc"].x - x, n["npc"].y - 16 - y).length() < 58:
			return true
	return false

## Somebody walks in from the edge of the screen for a scene. Await it; it gives the way out again.
func caller(id: String) -> Callable:
	return await Npc.caller(self, id, player.px, player.py)

## Before every save: a save made in her own rooms opens there, one made elsewhere on the farm.
func persist() -> void:
	G.set_flag("abed", 1 if place_id == "manor" and _indoors else 0)

func save_now() -> void:
	persist()
	G.save_game()
	Hud.toast(Story.text("place.note_saved"))
	Barks.shout("bark.arabella.save", null, 500)

# ---- who is here ----
func _sync_people() -> void:
	var now: Array = People.people_at(place_id, layer_id)
	var key := "|".join(now.map(func(s: Dictionary) -> String: return "%s@%d,%d" % [s["who"], s["x"], s["y"]]))
	if key == _who:
		return
	var first := _who == ""
	if G.locked > 0 and not first:
		return   # nobody arrives or leaves while something is being said
	_who = key
	# Only those whose being here changed are touched: the rest keep walking where they were. Leavers and arrivals fade.
	var stay: Dictionary = {}
	for n in npcs:
		stay[n["spot"]["who"]] = n
	var next: Array = []
	for spot in now:
		var was: Dictionary = stay.get(spot["who"], {})
		if not was.is_empty() and (was["spot"].has("roam") if spot.has("roam") else (was["spot"]["x"] == spot["x"] and was["spot"]["y"] == spot["y"])):
			stay.erase(spot["who"])
			was["spot"] = spot
			next.append(was)
		else:
			next.append({"spot": spot, "npc": _arrive(spot, not first)})
	npcs = next
	for who in stay:
		var gone: Npc = stay[who]["npc"]
		var t := gone.create_tween()
		t.tween_property(gone, "modulate:a", 0.0, 0.5)
		t.tween_callback(gone.queue_free)

func _arrive(spot: Dictionary, fade_in: bool) -> Npc:
	var n := Npc.new(self, spot["who"], spot["name"], (spot["x"] + 0.5) * TW, (spot["y"] + 0.8) * TH)
	_sorted.add_child(n)
	if spot["who"] == "ember":   # beside her anvil she hammers
		if _prop(spot["x"] + 1, spot["y"]) == "anvil":
			n.bench = "right"
		elif _prop(spot["x"] - 1, spot["y"]) == "anvil":
			n.bench = "left"
	if spot["who"] == "bramble" and _indoors and People.bedridden():
		n.pose("sick", TW * 2.2)   # Pollen Season: under her quilts, not standing about
	if spot.has("roam"):
		n.roam = {"from": (spot["roam"][0] + 0.5) * TW, "to": (spot["roam"][1] + 0.5) * TW, "wait": randf() * 2}
	if fade_in:
		n.modulate.a = 0.0
		n.create_tween().tween_property(n, "modulate:a", 1.0, 0.5)
	return n

# ---- things an event has stood here ----
## Is this square free for something of the story's: no furniture, not under the house or on its doorstep row?
func _free_for_mark(x: int, y: int) -> bool:
	if _prop(x, y) != "":
		return false
	if not _layer.has("house"):
		return true
	var h: Dictionary = _layer["house"]
	return not (x >= h["x"] and x < h["x"] + 7 and y >= h["y"] and y <= h["door"][1])

## Each mark (Hearts67.marks) stands on the free square nearest to where the story wants it. Drawn again after one has been used.
func _draw_marks() -> void:
	for s in _mark_sprites:
		s.queue_free()
	_mark_sprites = []
	_marks = []
	_sails = []
	var taken: Array = []
	var wanted: Variant = Hearts67.marks(place_id, layer_id)
	if not wanted is Array:
		return
	for m: Dictionary in wanted:
		var spot := _mark_square(m, taken)
		if spot.is_empty():
			continue
		taken.append(spot)
		var px: float = (spot[0] + 0.5) * TW
		var py: float = (spot[1] + 0.9) * TH
		var size := float(m.get("size", 120))
		var key: String = m["tex"]
		var t := Tex.tex(key)
		if t:
			var s := Tex.standing(t, px, py, 0.5, 1.0, size, size, py)
			(_hatches if key.contains("trapdoor") else _sorted).add_child(s)   # a hatch lies in the floor: she is never behind it
			_mark_sprites.append(s)
		if key == "st-pip-yard-windmill-restored":
			_add_sail(px, py, size)
		var here := m.duplicate()
		here.merge({"px": px, "py": py - TH * 0.4, "cx": spot[0], "cy": spot[1]}, true)
		_marks.append(here)

func _mark_square(m: Dictionary, taken: Array) -> Array:
	var by_hand: Array = Places.mark_at("%s:%s" % [place_id, layer_id], m["tex"])
	if not by_hand.is_empty():
		return by_hand
	return _nearest_square(int(m["x"]), int(m["y"]), 6, func(x: int, y: int) -> bool:
		return x > 0 and y > 0 and x < _layer["w"] - 1 and y < mini(_layer["h"] - 1, Places.lowest(_layer)) and _free_for_mark(x, y) and not [x, y] in taken)

## The restored mill turns: four sail frames over the tower, hub at 274, 143 of its 544 cell.
func _add_sail(px: float, py: float, size: float) -> void:
	var t := Tex.tex("st-pip-yard-windmill-sail-1")
	if t == null:
		return
	var k := size / 544.0
	var s := Tex.standing(t, px + 3 * k, py - (537 - 143) * k, 0.5, 0.5, size, size, py + 1)
	_sorted.add_child(s)
	_mark_sprites.append(s)
	_sails.append(s)

# ---- Lumi's fifth: four dark watch posts in her yard ----
func _stand_posts() -> void:
	var w: int = _layer["w"]
	# Only where she can walk to, spreading out from the way in, and not in a dead end: they once stood behind the yard's furniture.
	var reach: Dictionary = {}
	var start := Vector2i(entry[0], entry[1]) if entry.size() == 2 else Vector2i(_layer["exits"][0][0], _layer["exits"][0][1] - 1)
	var sides := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var todo: Array = [start]
	reach[start] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in sides:
			if not reach.has(c + d) and not blocked_px((c.x + d.x + 0.5) * TW, (c.y + d.y + 0.6) * TH):
				reach[c + d] = true
				todo.append(c + d)
	var good := func(x: int, y: int) -> bool:
		if x <= 0 or y <= 0 or x >= w - 1 or y >= Places.lowest(_layer) or not _free_for_mark(x, y) or not reach.has(Vector2i(x, y)):
			return false
		if sides.filter(func(d: Vector2i) -> bool: return reach.has(Vector2i(x, y) + d)).size() < 2:
			return false
		return not _posts.any(func(q: Dictionary) -> bool: return absi(q["x"] - x) + absi(q["y"] - y) < 3)
	# The corners of the ground she can stand on. Her pond fills the east side, so the two eastern posts stand at its near corners,
	# on the paving, and the water's edge stays clear.
	for corner in ([[1, 4], [1, 12], [14, 12], [20, 12]] if w > 15 else [[1, 2], [13, 2], [1, 8], [13, 8]]):
		var spot := _nearest_square(corner[0], corner[1], 9, good)
		if spot.is_empty():
			continue
		var y: float = (spot[1] + 0.9) * TH
		var s := Tex.standing(Tex.tex("st-event-props-lantern-post-dark"), (spot[0] + 0.5) * TW, y, 0.5, 1.0, 210, 210, y)
		_sorted.add_child(s)
		_posts.append({"x": spot[0], "y": spot[1], "lit": false, "sprite": s})
	_after(0.7, func() -> void: await Hearts.posts_seen())

## The first square for which `good` holds, looking outwards from (cx, cy); [] if there is none within `far`.
func _nearest_square(cx: int, cy: int, far: int, good: Callable) -> Array:
	for r in far:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if good.call(cx + dx, cy + dy):
					return [cx + dx, cy + dy]
	return []

func _light_post(post: Dictionary) -> void:
	post["lit"] = true
	post["sprite"].texture = Tex.tex("st-event-props-lantern-post-violet-gold")
	var lit := _posts.filter(func(q: Dictionary) -> bool: return q["lit"]).size()
	await Hearts.post_lit(lit + 4 - _posts.size())   # a post that found no room counts as lit

# ---- things to do ----
## What the talk-or-do button would do now: { label, run }, or {}.
func target() -> Dictionary:
	var laid: Dictionary = Stage.spot_target()   # what the user has laid over this place comes first
	if not laid.is_empty():
		return laid
	var p := player
	var feet := Vector2(p.px, p.py)
	var d := p.dir()
	var fx := floori((p.px + d.x * TW * 0.8) / TW)
	var fy := floori((p.py - 12 + d.y * TH * 0.85) / TH)
	var kind := _prop(fx, fy)

	var mark: Dictionary = {}
	for m in _marks:   # a big thing can be used from further off
		if m.get("label", "") != "" and feet.distance_to(Vector2(m["px"], m["py"])) < float(m.get("reach", maxf(150.0, float(m.get("size", 0)) * 0.55))):
			mark = m
			break
	# A hatch in the floor she is standing on must not hide the furniture she is facing. Facing anything else, the hatch is offered.
	if not mark.is_empty() and str(mark["tex"]).contains("trapdoor") and kind != "":
		mark = {}
	var near: Dictionary = {}
	for n in npcs:
		if feet.distance_to(Vector2(n["npc"].x, n["npc"].y)) < 150:
			near = n
			break
	# Whichever is closer: a neighbour standing by a job must not hide the job.
	if not mark.is_empty() and (near.is_empty() or feet.distance_to(Vector2(mark["px"], mark["py"])) <= feet.distance_to(Vector2(near["npc"].x, near["npc"].y))):
		return {"label": mark["label"], "run": _use_mark.bind(mark)}
	if not near.is_empty():
		return {"label": "Talk to " + near["npc"].called, "run": _talk.bind(near)}
	for q in _posts:
		if not q["lit"] and feet.distance_to(Vector2((q["x"] + 0.5) * TW, (q["y"] + 0.5) * TH)) < 170:
			return {"label": "Light the watch post", "run": _light_post.bind(q)}

	var cx := floori(p.px / TW)
	var cy := floori(p.py / TH)
	if _layer.has("house") and p.face == "back" and cx == _layer["house"]["door"][0] and cy == _layer["house"]["door"][1]:
		return {"label": "Go inside", "run": _swap.bind("in")}
	if place_id == "manor" and _indoors:
		# The shy seed's pot stands on the floor under the window: look at it from beside it.
		if G.flag("shy_seed") and p.face == "back" and cy == 1 and absf(p.px - 2 * TW) < TW * 0.6:
			return {"label": "Look at the pot", "run": func() -> void: await Tale.look_at("shy-seed-%d" % _shy_stage())}
		var own := _manor_target(kind)
		if not own.is_empty():
			return own
	return _prop_target(kind, fx) if kind != "" else {}

func _use_mark(mark: Dictionary) -> void:
	await mark["run"].call()
	if is_inside_tree():
		_draw_marks()

func _talk(n: Dictionary) -> void:
	var npc: Npc = n["npc"]
	var who: String = n["spot"]["who"]
	npc.look_at_px(player.px)
	await Tale.talk_at(who, place_id)
	if who == "barnaby":
		await Shop.moss_and_key()
	if is_instance_valid(npc):
		npc.rest()

## What her own furniture is for.
func _manor_target(kind: String) -> Dictionary:
	match kind:
		"bed":
			return {"label": "Sleep until morning", "run": _sleep}
		"hearth":
			return {"label": "Cook at the hearth", "run": _long_table} if Hearts67.table_ready() else {"label": "Cook in the scullery", "run": func() -> void: await Food.cook()}
		"treasure-chest", "wardrobe":
			return {"label": "Pack the lunch basket", "run": func() -> void: await Food.pack_basket()}
		"mirror":   # after the good ending it lets her put the horns and wings back on, or take them off
			if G.flag("groove"):
				return {"label": "Look in the mirror", "run": _mirror}
	return {}

## Counters, stalls, and a word about everything else.
func _prop_target(kind: String, x: int) -> Dictionary:
	if place_id == "ember" and kind == "workbench":
		return {"label": "Workbench", "run": func() -> void: await Shop.workbench()}
	if place_id == "shop" and kind == "seed-shelf":
		return {"label": "Ask Barnaby about the shelves", "run": func() -> void: await Shop.moss_and_key()}
	if place_id == "copperfall" and kind == "market-stall":
		return {"label": "Copperfall market", "run": func() -> void: await Shop.copper_market()}
	if kind == "stall-food":
		return {"label": "Hot food", "run": func() -> void: await Shop.food_stall(x / 3 % 3)}
	if FOOD_STALLS.has(kind):
		var stall: Array = FOOD_STALLS[kind]
		return {"label": stall[0], "run": func() -> void:
			if stall[1] == 0:
				Sfx.play("grill-sizzle", 0.7)
			await Shop.food_stall(stall[1])}
	match kind:
		"tea-wall", "tea-house":
			return {"label": "The Copper Kettle", "run": func() -> void: await Shop.tea_house()}
		"ember-greenhouse", "ember-glass":
			return {"label": "Ember's greenhouse", "run": func() -> void: await Hearts.ember_greenhouse()}
		"stall-seeds":
			return {"label": "The seed wagon", "run": func() -> void: await Shop.seed_trader()}
		"notice-pillar":
			return {"label": "Read the notices", "run": func() -> void: await Story.tell("place.notices")}
	if kind.begins_with("groove-"):
		return {"label": "Look", "run": _look_groove.bind(kind.trim_prefix("groove-"))}
	return {"label": "Look", "run": func() -> void:
		if not await Tale.look_at(kind):
			Hud.toast(Story.text("place.note_nothing"), 900)}

func _long_table() -> void:
	if await Hud.choose("The hearth", ["Cook the Long Table dinner", "Cook something else"]) == 0:
		await Hearts67.long_table()
	else:
		await Food.cook()

func _mirror() -> void:
	var on := bool(G.flag("true_form"))
	var pick: int = await Hud.choose("The mirror", ["Fold the wings away" if on else "Wear her true form", "Just look", "Leave it"])
	if pick == 0:
		G.set_flag("true_form", 0 if on else 1)
		Sfx.play("true-form")
		var l: Dictionary = Story.one("mirror.true", "off" if on else "on")
		if not l.is_empty():
			await Hud.say([l])
		if not on:
			Barks.shout("bark.arabella.true", null, 1600)
	elif pick == 1:
		await Tale.look_at("mirror")

## The furniture of the good ending: one of the lines written for it.
func _look_groove(what: String) -> void:
	if what == "scowl-vase":
		Sfx.play("scowl-shut", 0.7)
	elif what == "midwinter-wreath":
		Sfx.play("midwinter-chime", 0.7)
	var id: String = "look.groove." + str({"kettle-warm": "kettle", "long-table-set": "long-table"}.get(what, what))
	var all: Array = Story.rows(id).filter(func(e: Variant) -> bool: return e is Dictionary and e.get("text", "") != "")
	if not all.is_empty():
		var l: Dictionary = all.pick_random().duplicate()
		l["who"] = l.get("who", "Arabella")
		await Hud.say([l])

# ---- coming and going ----
## Through the front door.
func _swap(to: String) -> void:
	if _leaving:
		return
	_leaving = true
	Sfx.play("door")
	await _go_dark(0.25)
	if to == "in":
		main.goto_place(place_id, "in", [], "back")
	else:
		main.goto_place(place_id, "out", _def["out"]["house"]["door"], "front")

func _go_dark(seconds: float) -> void:
	G.locked += 1
	await Hud.fade(true, seconds)
	G.locked -= 1

## Out by the road (to the map), or out of the Manor's door onto her own step.
func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	await _go_dark(0.3)
	if place_id == "manor":
		main.goto_farm(true)
	else:
		main.goto_map(place_id)

func _sleep() -> void:
	if _leaving:
		return
	_leaving = true
	await Tale.pepper_night()
	# She is seen asleep in the bed before the dark comes.
	lie_down()
	Sfx.play("sleep", 0.5)
	await get_tree().create_timer(1.1).timeout
	await Day.end_day(false, true)

# There is no picture of her lying down. So it is made of the two there are: her head from the sleeping pose lies on the pillow, and the
# bed's own blanket is drawn once more over the rest of her. Outlines in the pixels of each picture.
const HEAD := [[136, 214], [136, 160], [172, 132], [176, 100], [256, 100], [334, 130], [336, 196], [274, 197], [264, 228], [240, 250], [160, 250]]
const NECK := Vector2(196, 238)          ## this point of the sleeping pose ...
const PILLOW := Vector2(109, 99)         ## ... lies on this point of the bed
const BLANKET := [[60, 101], [84, 91.5], [104, 92.5], [125, 94.5], [150, 98.5], [162, 93], [188, 100], [188, 206], [16, 206], [16, 112]]
const HEAD_SIZE := 0.55                  ## the pose's head against her standing one

const TORSO := [[118, 100], [334, 100], [380, 240], [380, 330], [100, 330], [118, 214]]   ## sitting up: all of her but the feet
const SITTING := Vector2(112, 80)        ## where NECK goes when she sits up, on the bed's picture

var _abed: Node2D = null                 ## she, in the bed, while the actor herself is hidden
var _bed_at := Vector2.ZERO              ## the upper left corner of the bed's picture, and its scale
var _bed_k := 1.0

## She lies in her bed, wherever she stood. Nobody can walk her about until get_up() (or until the room is gone).
func lie_down() -> void:
	if _abed:
		return
	for y in _layer["h"]:
		for x in _layer["w"]:
			if _prop(x, y) != "bed":
				continue
			var d := Defs.prop("bed")
			var bed := Tex.tex(str(d["tex"]))
			_bed_k = float(d["size"]) / bed.get_width()
			_bed_at = Vector2((x + 0.5) * TW - float(d["size"]) / 2, y * TH + TH * float(d["foot"]) - float(d["oy"]) * float(d["size"]))
			_abed = Node2D.new()
			_abed.position = Vector2(0, y * TH + 1)      # just before the bed in the order of drawing
			_abed.add_child(Node2D.new())
			var blanket := _cut_out(bed, BLANKET)
			blanket.scale = Vector2.ONE * _bed_k
			blanket.position = _bed_at - _abed.position
			_abed.add_child(blanket)
			_show_abed("asleep-left", HEAD, PILLOW)
			_sorted.add_child(_abed)
			player.visible = false
			G.locked += 1
			return

## What is seen of her over the blanket.
func _show_abed(pose: String, outline: Array, at: Vector2) -> void:
	var old := _abed.get_child(0)
	var her := _cut_out(Tex.tex("st-arabella-story-" + pose), outline)
	her.scale = Vector2.ONE * HEAD_SIZE
	her.position = _bed_at + at * _bed_k - _abed.position - NECK * HEAD_SIZE
	_abed.add_child(her)
	_abed.move_child(her, 0)
	_abed.remove_child(old)
	old.queue_free()

func open_eyes() -> void:
	if _abed:
		_show_abed("sit-left", HEAD, PILLOW)

## She wakes, sits up and hops out, to where the actor stands. Nothing happens if she is not in bed.
func get_up() -> void:
	if not _abed:
		return
	await get_tree().create_timer(0.7).timeout
	open_eyes()
	await get_tree().create_timer(0.6).timeout
	_show_abed("sit-left", TORSO, SITTING)
	Sfx.play("bench-sit", 0.4)
	await get_tree().create_timer(0.7).timeout
	_out_of_bed()
	player.hop_from(_bed_at + Vector2(SITTING.x, 150) * _bed_k)
	await get_tree().create_timer(0.55).timeout
	G.locked -= 1

func _out_of_bed() -> void:
	_abed.queue_free()
	_abed = null
	player.visible = true

func _cut_out(t: Texture2D, outline: Array) -> Polygon2D:
	var p := Polygon2D.new()
	var at := PackedVector2Array()
	for o: Array in outline:
		at.append(Vector2(o[0], o[1]))
	p.texture = t
	p.polygon = at
	p.uv = at
	return p

func _faint() -> void:
	if _leaving:
		return
	_leaving = true
	await Day.end_day(true, false)

# ---- every frame ----
func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	var s := G.s
	player.tick(dt)
	if not _indoors:   # a room fits the screen; a yard is wider and scrolls with her
		_cam.position = Vector2(player.px, player.py)
	_count_t -= dt
	if _count_t <= 0:
		_count_t = 0.25
		_sync_people()
		_sounds()
		_change_front()
	_move_pictures(dt)
	_move_people(dt)
	_walk_friend(dt)
	if G.locked > 0 or _leaving:
		Hud.prompt = ""
		return
	s["minutes"] += dt * G.MINUTES_PER_SECOND
	if s["hp"] <= 0 or s["minutes"] >= Perks.day_end():
		_faint()
		return
	var here := [floori(player.px / TW), floori((player.py - 10) / TH)]
	if here in _layer["exits"]:
		if _indoors and place_id != "manor":
			_swap("out")
		else:
			_leave()
		return
	_turn_slots()
	var t := target()
	Hud.prompt = "%s  %s" % [Inp.label("interact"), t["label"]] if not t.is_empty() else ""
	if Hud.swallow():
		return   # the press that closed a box is not also a press here
	if Inp.pressed("interact") and not t.is_empty():
		t["run"].call()
	elif Inp.pressed("use"):
		Hud.toast(Story.text("place.note_not_indoors" if place_id == "manor" else "place.note_not_here"), 1000)
	elif Inp.pressed("menu"):
		Hud.open_menu()
	else:
		Food.basket_input(player, [])

func _turn_slots() -> void:
	var n := G.hotbar().size()
	var held := int(G.s["slot"])
	var slot := held
	if Inp.pressed("next"):
		slot = (slot + 1) % n
	if Inp.pressed("prev"):
		slot = (slot + n - 1) % n
	if Inp.digit and Inp.digit <= n:
		slot = Inp.digit - 1
	if slot != held:
		G.s["slot"] = slot
		Sfx.play("ui-tool", 0.5)

func _move_people(dt: float) -> void:
	for n in npcs:
		var npc: Npc = n["npc"]
		var far := Vector2(npc.x - player.px, npc.y - player.py).length()
		var hold := G.locked > 0 or far < 170
		if npc.bench != "":
			if npc.potter(dt, hold) == "hammer":
				Sfx.play("hammer-mark", 0.35)
		else:
			npc.wander(dt, hold)
		if far > 190 and far < 340 and n["spot"]["who"] != G.s["party"]:
			Barks.react_pass(self, n["spot"]["who"], n["spot"]["name"], npc.x, npc.y)

func _walk_friend(dt: float) -> void:
	if friend and friend.id != G.s["party"]:
		friend.queue_free()
		friend = null
	if friend == null and G.s["party"] != "":
		friend = Companion.new(self, G.s["party"], player.px, player.py)
		_sorted.add_child(friend)
	if friend:
		friend.tick(dt, player, [])

func _set_texture(s: Sprite2D, key: String) -> void:
	var t := Tex.tex(key)
	if t:
		s.texture = t

func _move_pictures(dt: float) -> void:
	_frame_t += dt
	if _frame_t > 0.69:
		_frame_t = 0
		for f in _two_frame:
			if f[3]:
				_set_texture(f[0], f[2] if randf() < 0.12 else f[1])
			else:
				_set_texture(f[0], f[2] if f[0].texture == Tex.tex(f[1]) else f[1])
	var ms := Time.get_ticks_msec()
	if not G.s["still"]:
		for s in _sails:
			_set_texture(s, "st-pip-yard-windmill-sail-%d" % (1 + ms / 145 % 4))
	# The stall keepers turn to her when she comes by.
	for k in _keepers:
		var d := Vector2(player.px - k["x"], player.py - k["y"])
		var near := d.length() < TW * 1.8
		var face := "front"
		if near and absf(d.x) > absf(d.y):
			face = "left" if d.x < 0 else "right"
		elif near and d.y < 0:
			face = "back"
		_set_texture(k["sprite"], "st-copperfall-vendors-vendor-%s-%s-%s" % [k["id"], face, "talk" if near and ms / 400 % 2 else "idle"])

## Lights come on in the windows at dusk while she stands there.
func _change_front() -> void:
	if _front == null:
		return
	var key := Weather.front_key(_layer["house"]["id"], G.is_night(), G.season() == "Winter")
	if key != _front_key and Tex.exists(key):
		_front_key = key
		_front.texture = Tex.tex(key)

## Motes in the air of a room, sparks in the forge. Out of doors the Hud draws the weather.
func _set_sky() -> void:
	Hud.sky = "" if not _indoors else ("ember" if place_id == "ember" else "dust")

func _sounds() -> void:
	var night := G.is_night()
	if _def["music"]:
		Sfx.music(_def["music"])
	else:
		Sfx.music("farm-night" if night else "farm-" + G.season().to_lower())
	var air := "amb-farm-day"
	if _indoors:
		air = _def.get("ambienceIn", "amb-hearth")
	elif place_id == "bramble" and night:
		air = "amb-orchard-night"
	elif G.season() == "Winter":
		air = "amb-snow"
	elif night:
		air = "amb-farm-night"
	elif place_id == "copperfall":
		air = "amb-market"
	elif place_id == "shop":
		air = "amb-village"
	Sfx.ambience(air)
