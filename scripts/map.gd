extends Node2D
## The valley map: choose where to walk. Time passes on the road. (Game/src/scenes/map.ts)

const KIND := "Map"
## The painting's size; the places' markers are fractions of it.
const ART := Vector2(1664, 936)
## A walk right across the painting takes two hours.
const MINUTES_ACROSS := 120
## Where Arabella stands on her own farm when she comes back by the road.
const ROAD := Vector2i(2, 23)
const INK := Color("00011e")

var main: Node
var from := "manor"
var player: Player = null    # nobody walks here

var _i := 0
var _busy := false
var _t := 0.0
var _board: Control          # drawn with the interface's own writing (ui/ui_layer.gd)
var _art := ""
var _at_home: Array = []     # the fairies to be found at their own place now

func _ready() -> void:
	Hud.show_hud = false
	Hud.prompt = ""
	Sfx.play("ui-open", 0.6)
	# Once the valley waterwork runs, the map is the restored one.
	_art = "bg-story-map-2" if G.flag("valley_water") and Tex.exists("bg-story-map-2") else "bg-story-valley-map"
	_i = maxi(0, Places.ON_MAP.find(from))
	_at_home = G.FAIRIES.filter(func(f: String) -> bool:
		return (People.people_at(f, "out") + People.people_at(f, "in")).any(func(s: Dictionary) -> bool: return s["who"] == f))
	# On a layer of its own, so that the camera of the last place does not move it.
	var over := CanvasLayer.new()
	add_child(over)
	_board = preload("res://ui/ui_layer.gd").new()
	_board.draw.connect(_paint)
	over.add_child(_board)
	Stage.entered(self, "map")

func persist() -> void:
	pass

## Where a place is on the screen: the painting covers it whole.
func _pin(id: String) -> Vector2:
	var size := get_viewport_rect().size
	var k := maxf(size.x / ART.x, size.y / ART.y)
	var m: Array = Defs.PLACES[id]["marker"]
	return (size - ART * k) / 2 + Vector2(m[0], m[1]) * ART * k

func minutes_to(id: String) -> int:
	var a: Array = Defs.PLACES[from]["marker"]
	var b: Array = Defs.PLACES[id]["marker"]
	var lit := 0.25 if G.flag("watch_posts") and G.is_night() else 1.0   # lit watch posts make the night roads short
	return maxi(10, roundi(Vector2((a[0] - b[0]) * 16.0 / 9.0, a[1] - b[1]).length() * MINUTES_ACROSS * lit / 10) * 10)

func _shut(id: String) -> String:
	return "" if id == from else Places.locked(id)

## Move the cursor to the nearest pin in a direction.
func _step(d: Vector2) -> void:
	var cur := _pin(Places.ON_MAP[_i])
	var best := -1
	var score := INF
	for k in Places.ON_MAP.size():
		var v := _pin(Places.ON_MAP[k]) - cur
		var along := v.dot(d)
		if k == _i or along <= 8:
			continue
		var s := along + absf(v.cross(d)) * 2.2
		if s < score:
			score = s
			best = k
	if best >= 0:
		_i = best
		Sfx.play("ui-move", 0.6)

func go(id: String) -> void:
	var why := _shut(id)
	if why != "":
		Sfx.play("ui-error")
		Hud.toast(why, 2000)
		return
	_busy = true
	G.locked += 1
	if id == from:
		Sfx.play("ui-cancel", 0.6)
	else:
		if id == "copperfall" and not G.flag("ember_09") and not G.flag("copperfall_toll"):
			G.s["dew"] -= Places.TOLL
			G.set_flag("copperfall_toll")
			Sfx.play("coin")
			await Story.scene("shop.toll")
			Hud.toast(Story.text("map.note_paid", {"toll": Places.TOLL}), 2600)
		G.s["minutes"] += minutes_to(id)
		Sfx.play("travel")
		Sfx.play("step-stone", 0.6)
	await Hud.fade(true, 0.3)
	G.locked -= 1
	if id == "manor":
		G.s["px"] = (ROAD.x + 0.5) * Defs.TW
		G.s["py"] = (ROAD.y + 0.8) * Defs.TH
		main.goto_farm()
	else:
		main.goto_place(id, "out")

func _process(dt: float) -> void:
	_t += dt
	_board.queue_redraw()
	if _busy or G.locked > 0 or Hud.swallow():
		return
	for a in [["left", Vector2.LEFT], ["right", Vector2.RIGHT], ["up", Vector2.UP], ["down", Vector2.DOWN]]:
		if Inp.pressed(a[0]):
			_step(a[1])
	if Inp.pressed("interact") or Inp.pressed("use"):
		go(Places.ON_MAP[_i])
	elif Inp.pressed("hop") or Inp.pressed("menu"):
		go(from)

# ---- drawing ----
## Words with their middle at x and their top at y, with the dark edge round them that keeps them readable on the painting.
func _words(text: String, x: float, top: float, size: int, colour: Color, edge: int, style := "") -> void:
	_board.write(text, x, top, size, colour, {"style": style, "edge": edge, "align": HORIZONTAL_ALIGNMENT_CENTER, "ox": 0.5})

func _icon(key: String, r: Rect2) -> void:
	var t := Tex.tex(key)
	if t:
		_board.draw_texture_rect(t, r, false)

func _paint() -> void:
	var size := get_viewport_rect().size
	_board.draw_rect(Rect2(Vector2.ZERO, size), INK)
	var k := maxf(size.x / ART.x, size.y / ART.y)
	_icon(_art, Rect2((size - ART * k) / 2, ART * k))
	var cur: String = Places.ON_MAP[_i]
	for id: String in Places.ON_MAP:
		var p := _pin(id)
		var shut := _shut(id) != ""
		_board.draw_circle(p, 15.5, INK)
		_board.draw_circle(p, 10.5, Color("ef9242") if id == from else (Color("6c6a86") if shut else Color("ffe7ab")))
		_words(Defs.PLACES[id]["name"], p.x, p.y + 22, 30, Color("ef9242") if id == cur else (Color("a7a3c2") if shut else Color("ece6d6")), 8, "bold")
	# Which fairies are at home today, and where Arabella is now.
	for id in _at_home:
		if id != from:
			_icon("st-map-markers-fairy-here-" + id, Rect2(_pin(id) + Vector2(44 - 32, -10 - 64), Vector2(64, 64)))
	_board.draw_arc(_pin(cur), 30 * (1.125 - 0.125 * cos(_t / 0.6 * PI)), 0, TAU, 48, Color("ef9242"), 6.0, true)
	_icon("st-map-markers-you-are-here", Rect2(_pin(from) + Vector2(-42, -16 - 84), Vector2(84, 84)))
	_words("The valley", size.x / 2, 40, 54, Color("ece6d6"), 10, "bold")
	_words(_note(cur), size.x / 2, 112, 34, Color("ffe7ab"), 8)

## What would happen on pressing the button, under the title.
func _note(id: String) -> String:
	var name_: String = Lang.t(Defs.PLACES[id]["name"])
	if id == from:
		return Story.text("map.here", {"place": name_, "button": Inp.label("interact"), "clock": G.clock()})
	if _shut(id) != "":
		return "%s\n%s" % [name_, _shut(id)]
	return Story.text("map.walk", {"place": name_, "minutes": minutes_to(id), "button": Inp.label("interact"), "back": Inp.label("hop"), "clock": G.clock()})
