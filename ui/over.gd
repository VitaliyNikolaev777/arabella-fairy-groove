extends "res://ui/ui_layer.gd"
## What lies above everything: a pressure gauge while something is being timed, a word or two across the middle of the screen, a medal
## for an achievement, a note said while a list is open, the hint for looking at a painting without words, and the testers' frame count.

var _gauge := -1.0
var _caption := ""
var _flashes: Array = []     # { text, colour, ms, size, from }
var _medals: Array = []      # { id, name, from }
var art_hint := false
var _fps_low := 99.0
var _fps_words := ""
var _fps_wait := 0.0

func _process(dt: float) -> void:
	_count_frames(dt)
	queue_redraw()

func _draw() -> void:
	if _gauge >= 0.0:
		_draw_gauge()
	for f in _flashes:
		_draw_flash(f)
	for n in _medals.size():
		if _medals[n] != null:
			_draw_medal(_medals[n], 150.0 + n * 130.0)
	if art_hint:
		write("%s  hide the text and look at the picture" % Inp.label("use"), W() - 28, 20, 26, Color(CREAM, 0.9), {"edge": 6, "ox": 1.0})
	_draw_note()
	if Prefs.get_pref("fps", false):
		var box := measure(_fps_words, 22)
		draw_rect(Rect2(W() / 2 - box.x / 2 - 8, 4, box.x + 16, box.y + 8), Color(INK, 0.8))
		write(_fps_words, W() / 2, 8, 22, Color("fff7c0"), {"ox": 0.5})

# ---- the gauge ----
## Green, amber and red bands across the top of the screen, a needle at `v` (0 to 100) and a caption; null takes it away.
func gauge(v: Variant, caption := "") -> void:
	_gauge = -1.0 if v == null else clampf(float(v), 0.0, 100.0)
	_caption = caption

func _draw_gauge() -> void:
	var w := minf(760.0, W() - 160.0)
	var x := (W() - w) / 2
	var y := 74.0
	var h := 30.0
	card(Rect2(x - 8, y - 8, w + 16, h + 16), Color(INK, 0.85), 10)
	for band in [[0.0, 60.0, Color("4f9a4a")], [60.0, 80.0, Color("d9a13a")], [80.0, 100.0, Color("c8403a")]]:
		draw_rect(Rect2(x + w * band[0] / 100, y, w * (band[1] - band[0]) / 100, h), Color(band[2], 0.28))
		if _gauge > band[0]:
			draw_rect(Rect2(x + w * band[0] / 100, y, w * (minf(_gauge, band[1]) - band[0]) / 100, h), band[2])
	var hot := _gauge > 80.0 and Time.get_ticks_msec() / 180 % 2 == 0
	draw_rect(Rect2(x + w * _gauge / 100 - 3, y - 7, 6, h + 14), Color("fff2b0") if hot else Color.WHITE)
	draw_rect(Rect2(x, y, w, h), Color("d9b36a"), false, 3.0)
	var words := "%d / 100" % roundi(_gauge)
	if _caption != "":
		words = "%s  ·  %s" % [Lang.t(_caption), words]
	write(words, W() / 2, y - 12, 28, Color("ff9a8a") if _gauge > 80.0 else CREAM, {"edge": 6, "ox": 0.5, "oy": 1.0})

# ---- a word across the screen ----
## What the last action did. Await it: it returns when the words have gone.
func flash(text: String, colour: Color, ms: float, size_: int) -> void:
	var f := {"text": text, "colour": colour, "ms": ms, "size": size_, "from": Time.get_ticks_msec()}
	_flashes.append(f)
	await get_tree().create_timer(ms / 1000.0).timeout
	_flashes.erase(f)

func _draw_flash(f: Dictionary) -> void:
	var age := float(Time.get_ticks_msec() - f["from"])
	var come := clampf(age / 140.0, 0.0, 1.0)
	var alpha := minf(come, clampf((f["ms"] - age) / 180.0, 0.0, 1.0))
	# it springs up a little too large and settles
	var s := 0.6 + 0.4 * (1.0 + 2.7 * pow(come - 1.0, 3) + 1.7 * pow(come - 1.0, 2))
	draw_set_transform(Vector2(W() / 2, H() * 0.34), 0.0, Vector2(s, s))
	write(f["text"], 0, 0, f["size"], Color(f["colour"], alpha), {"style": "bold", "edge": roundi(f["size"] / 6.0), "ox": 0.5, "oy": 0.5, "align": CENTER, "width": W() - 160.0})
	draw_set_transform(Vector2.ZERO)

# ---- achievements ----
func medal(id: String, name_: String) -> void:
	var m := {"id": id, "name": name_, "from": Time.get_ticks_msec()}
	var at := _medals.find(null)
	if at >= 0:
		_medals[at] = m
	else:
		_medals.append(m)
	Sfx.play("achievement")
	await get_tree().create_timer(4.8).timeout
	_medals[_medals.find(m)] = null

func _draw_medal(m: Dictionary, y: float) -> void:
	var age := float(Time.get_ticks_msec() - int(m["from"])) / 1000.0
	var come := clampf(age / 0.35, 0.0, 1.0)
	var slide := 1.0 + 2.7 * pow(come - 1.0, 3) + 1.7 * pow(come - 1.0, 2)
	var alpha := clampf((4.7 - age) / 0.5, 0.0, 1.0)
	var look := {"align": RIGHT, "edge": 6, "ox": 1.0, "oy": 0.5, "gap": 2.0}
	var words := "%s\n%s" % [Lang.t("Achievement"), Lang.t(m["name"])]
	var tw := measure(words, 30, look).x
	var x := W() + 40 - 80 * slide
	var plate := Rect2(x + 20 - tw - 190, y - 56, tw + 190, 112)
	draw_rect(plate, Color(INK, 0.78 * alpha))
	draw_rect(plate, Color(AMBER, alpha), false, 3.0)
	write(words, x - 24, y, 30, Color(CREAM, alpha), look)
	picture("st-achievements-" + str(m["id"]), Vector2(x - tw - 90, y), 92, alpha)

# ---- a note while a list or a letter is open ----
func _draw_note() -> void:
	var text: String = Hud.bars.toast_text()
	if text == "" or not Hud.box_open():
		return
	var alpha: float = Hud.bars.toast_alpha()
	var look := {"width": minf(W() - 300.0, 1300.0), "align": CENTER, "ox": 0.5, "edge": 6}
	var box := measure(text, 34, look)
	card(Rect2(W() / 2 - box.x / 2 - 30, 14, box.x + 60, box.y + 20), Color(INK, 0.86 * alpha), 12, Color(AMBER, alpha), 3)
	write(text, W() / 2, 24, 34, Color(GOLD, alpha), look)

# ---- the testers' readout ----
## Frames a second now, and the worst over the last half second.
func _count_frames(dt: float) -> void:
	_fps_low = minf(_fps_low, 1.0 / maxf(0.001, dt))
	_fps_wait += dt
	if _fps_wait < 0.5:
		return
	var win := DisplayServer.window_get_size()
	_fps_words = "%d fps  ·  low %d  ·  %dx%d on %dx%d" % [roundi(Engine.get_frames_per_second()), roundi(_fps_low), int(W()), int(H()), win.x, win.y]
	_fps_wait = 0.0
	_fps_low = 9999.0
