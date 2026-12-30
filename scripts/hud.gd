extends CanvasLayer
## Everything drawn over the world, and the one door to it: any script says Hud.say(...), Hud.choose(...), Hud.toast(...) and so on.
## (Game/src/scenes/ui.ts.) This file only decides who has the screen and in what order things lie; the drawing is in res://ui/ :
##   night.gd     the dark and the weather          bars.gd           clock, gauges, tool bar, basket, prompt, notices
##   painting.gd  story paintings and figures       talk.gd           lines of dialogue, portraits, the name plate
##   lists.gd     lists, shelves, the pause menu    journal_pages.gd  the journal's portraits and cards
##   sheet.gd     letters, books, the glossary      over.gd           pressure gauge, flashed words, medals
##   pages.gd     what the pause menu opens         settings.gd       settings, controls, saves, achievements, travel back
##   games/       the small games                   ui_layer.gd       fonts, writing, frames and the parchment panel they all use

const Layer_ := preload("res://ui/ui_layer.gd")

signal faded
signal _mini_over(won: bool)

## For whatever else writes in the game's fonts (bubbles over heads, the map).
var _font: Font:
	get: return Layer_.font()
var _bold: Font:
	get: return Layer_.font("bold")

# ---- what the places set ----
var show_hud := false
## What the talk-or-do button would do now: "E  Go inside". Empty for nothing.
var prompt := ""
## Indoors the night is a warm dimness and nothing falls. Underground it is always a little dark.
var indoors := false
var underground := false
## What drifts across the screen here, when it is not the weather: "ember" at the forge, "dust" in an old room.
var sky := ""
## A line at the top right: what there is to do here.
var objective := ""
## A guardian's health across the top: { name, hp, max, second }. Empty for none.
var boss: Dictionary = {}
## Set while a result is being held on screen (cooking): nothing else may be started.
var holding := false
## Set while the good ending plays: Arabella's figure is the demon she was, by choice this time.
var true_form := false
## Set while the pause menu or a page of it is up.
var menu_open := false

## For tests: when set, nothing is shown and nothing waits. It is called as auto.call(kind, what) with kind "say" (the lines),
## "choose" ({ title, options }), "shelf" ({ title, tiles }), "read" ({ kind, paragraphs }) or "minigame" (its name); for choose and
## shelf it returns the row to pick (null: 0 for choose, -1 for shelf), for minigame whether it was won (null: true).
var auto := Callable()

# ---- the layers, from the back to the front ----
var night: Control
var bars: Control
var dim: ColorRect
var art: Control
var games: Control
var lists: Control
var journal: Control
var map_page: Control
var sheet: Control
var veil: ColorRect
var talk: Control
var over: Control
var pages: RefCounted
var settings: RefCounted

var _fade := 0.0          # 0 clear, 1 black
var _fade_to := 0.0
var _fade_speed := 1.0
var _fading := false
## The locks of closed boxes are given back a frame late, so that the press that closed one cannot also act on the world.
var _release := 0
var _closed_frame := -1
var _open_frame := -1
var _mini: Dictionary = {}     # { box, step }
var _art_only := false         # the words are hidden so that the painting can be looked at
var _since_check := 0.0
var _shake := 0.0
var _shake_left := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	night = _add("res://ui/night.gd")
	bars = _add("res://ui/bars.gd")
	dim = _cover()
	art = _add("res://ui/painting.gd")
	games = _add("res://ui/ui_layer.gd")
	lists = _add("res://ui/lists.gd")
	journal = _add("res://ui/journal_pages.gd")
	map_page = _add("res://ui/map_page.gd")
	sheet = _add("res://ui/sheet.gd")
	veil = _cover()
	add_child(art.late_box)      # comic panels told in the dark
	talk = _add("res://ui/talk.gd")   # above the fade's black: a line said in the dark is still read
	over = _add("res://ui/over.gd")
	pages = load("res://ui/pages.gd").new()
	settings = load("res://ui/settings.gd").new()
	Achieve.awarded.connect(over.medal)
	G.event_done.connect(_reward_words)
	Lang.changed.connect(func() -> void: Layer_._paras.clear())   # the laid-out lines are of the language left behind

func _add(path: String) -> Control:
	var c: Control = load(path).new()
	add_child(c)
	return c

func _cover() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = Color.TRANSPARENT
	add_child(r)
	return r

# ---- who has the screen ----
## Something to read or answer is on screen.
func box_open() -> bool:
	return talk.is_open() or lists.is_open() or sheet.is_open() or not _mini.is_empty()

func busy() -> bool:
	return holding or box_open() or _fading or swallow()

## True on the frame a box closed: the press that closed it must not also hop, swing or open the thing again.
func swallow() -> bool:
	return _closed_frame == Engine.get_process_frames()

## The boxes call this as they close.
func box_closed() -> void:
	_closed_frame = Engine.get_process_frames()
	_release += 1

func _box_opens() -> void:
	G.locked += 1
	_open_frame = Engine.get_process_frames()

## The title screen begins with a clean slate, whatever brought us there.
func reset_locks() -> void:
	G.locked = 0
	_release = 0
	menu_open = false
	holding = false
	true_form = false

func _process(dt: float) -> void:
	if _release:
		G.locked = maxi(0, G.locked - _release)
		_release = 0
	_step_fade(dt)
	_step_shake(dt)
	_companion_button()
	_give_the_press(minf(dt, 0.25))
	_dim_behind()
	_look_after_the_day(dt)

## One box at a time has the buttons: what is said first, then a letter, a list, and a small game under them.
func _give_the_press(dt: float) -> void:
	if Engine.get_process_frames() == _open_frame or _looking_at_the_picture():
		return
	if talk.is_open():
		talk.step(dt)
	elif sheet.is_open():
		sheet.step(dt)
	elif lists.is_open():
		lists.step(dt)
	elif not _mini.is_empty():
		var out: Variant = _mini["step"].call(minf(0.05, dt))
		if out != null:
			_mini["box"].queue_free()
			_mini = {}
			box_closed()
			_mini_over.emit(bool(out))

## The paper behind the journal and the achievements: nothing to look at without the words.
const MENU_PAPER := ["bg-story-journal-page", "bg-story-menu-backdrop"]
## Over a painting one button clears every box away so the picture can be looked at; any button brings them back. Everybody in the
## scene stays: only the words go.
func _looking_at_the_picture() -> bool:
	var open: bool = painting() and not art.key in MENU_PAPER and (talk.is_open() or lists.is_open() or sheet.is_open())
	if not open:
		if _art_only:
			_show_words(true)
		over.art_hint = false
		return false
	over.art_hint = not _art_only
	if _art_only:
		for a in ["use", "interact", "hop", "menu", "up", "down", "left", "right"]:
			if Inp.pressed(a):
				_show_words(true)
				Sfx.play("ui-move", 0.5)
				break
		return true
	if Inp.pressed("use"):
		_show_words(false)
		Sfx.play("ui-move", 0.5)
		return true
	return false

func _show_words(on: bool) -> void:
	_art_only = not on
	for box in [talk, lists, journal, sheet]:
		box.modulate.a = 1.0 if on else 0.0

## The pause menu dims everything behind it, the bars and the clock included, and the dark stays between two of its pages, so that
## the game does not flash back. An ordinary list dims the world a little.
func _dim_behind() -> void:
	var a := 0.0
	if menu_open or lists.side_open():
		a = 0.62
	elif lists.is_open() and _mini.is_empty() and Stage.kind() != "Title":
		a = 0.4
	dim.color = Color(0.039, 0.024, 0.094, a)

## The fairy walking behind her is hard to turn round and catch: one button talks to her from anywhere.
func _companion_button() -> void:
	if G.locked or busy() or not show_hud or str(G.s["party"]) == "":
		return
	Tale.home_call()
	if Inp.pressed("party"):
		Tale.chat_or_join(G.s["party"], true)

func _look_after_the_day(dt: float) -> void:
	if not show_hud or lists.side_open():
		return
	if G.locked == 0:
		G.tick_buffs(dt)
	_since_check += dt
	if _since_check > 1.0:
		_since_check = 0.0
		Achieve.check()
		Barks.watch()
		Barks.teach()

# ---- things said ----
## Lines said one after another. Await it: it returns when the last line is dismissed.
func say(lines: Array) -> void:
	if lines.is_empty():
		return
	if auto.is_valid():
		auto.call("say", lines)
		return
	_box_opens()
	await talk.play(lines)

## A letter on its painted sheet ("letter"), or an open book ("book"), a spread at a time.
func read(kind: String, paragraphs: Array) -> void:
	if auto.is_valid():
		auto.call("read", {"kind": kind, "paragraphs": paragraphs})
		return
	if paragraphs.is_empty():
		return
	_box_opens()
	await sheet.read(kind, paragraphs)

## The glossary: a book with one word to a spread. Each entry is { head, text, art }.
func word_book(entries: Array) -> void:
	if auto.is_valid() or entries.is_empty():
		return
	_box_opens()
	await sheet.words(entries)

# ---- things asked ----
## A list to pick from. Await it: the row chosen. Backing out counts as the first row, so the first row is always the harmless one.
## `deco` puts small pictures beside lines ([n, texture]; see ui/lists.gd); `side` makes it the pause menu's page.
func choose(title: String, options: Array, deco: Array = [], start := 0, side: Array = []) -> int:
	if auto.is_valid():
		var a: Variant = auto.call("choose", {"title": title, "options": options})
		return a if a is int else 0
	var p := {"title": title, "options": options, "deco": deco, "i": start}
	if not side.is_empty():
		p["side"] = side
	_box_opens()
	return maxi(0, await lists.ask(p))

## A shelf of goods: square tiles with a picture each, moved over in two directions, with the chosen one described below.
## Each tile is { name, icon, price, text, count, dim }. Await it: the tile's number, or -1 for leaving.
func shelf(title: String, tiles: Array, start := 0, verb := "take") -> int:
	if auto.is_valid():
		var a: Variant = auto.call("shelf", {"title": title, "tiles": tiles})
		return a if a is int else -1
	var n := tiles.size()
	if n == 0:
		return -1
	_box_opens()
	return await lists.ask({"title": title, "options": tiles, "tiles": tiles, "deco": [], "i": start, "verb": verb, "cols": n if n <= 4 else (5 if n <= 10 else 6)})

## The journal's pages (ui/pages.gd): a list with a look of its own. -1 for leaving.
func ask_page(p: Dictionary, sound: String) -> int:
	_box_opens()
	return await lists.ask(p, sound)

# ---- short words ----
## A note at the top of the screen for a moment. The longer ones are the ones meant to be read: those go in a frame and wait for the
## button, unless a conversation or a menu is up.
func toast(text: String, ms := 2200) -> void:
	if text != "" and G.NOTICES.on and ms >= 2600 and not holding and not box_open() and not swallow() and not painting() and not auto.is_valid():
		notice(text)
		return
	bars.toast(text, ms)

## A hint: how something is done, not news. It has the same frame, but it never waits its turn: a conversation, a menu or a painting
## that opens over it takes it away for good, so that no old hint turns up when a quest is over.
## False when this is no moment for one.
func hint(text: String) -> bool:
	if not G.NOTICES.on or busy() or painting() or auto.is_valid():
		return false
	bars.notice(text, true)
	return true

## Something worth reading, in a frame at the top until the talk button.
func notice(text: String) -> void:
	bars.notice(text)

## A pressure gauge across the top of the screen: a needle at `v` (0 to 100) and a caption. Call it every frame while something is
## being timed; null takes it away.
func gauge(v: Variant, caption := "") -> void:
	over.gauge(v, caption)

## A word or two across the middle of the screen: what the last action did. Await it: it returns when it has gone.
func flash(text: String, colour := Color("fff6d8"), ms := 1100, size := 64, shake := 0.0) -> void:
	if auto.is_valid():
		await get_tree().process_frame
		return
	if shake > 0.0:
		shake_screen(minf(ms, 450), shake)
	await over.flash(text, colour, ms, size)

## Shake everything the interface draws, by this part of the screen's width.
func shake_screen(ms: float, much: float) -> void:
	if Prefs.shake():
		_shake = much
		_shake_left = ms / 1000.0

func _step_shake(dt: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left -= dt
	var far := _shake * 1920.0
	offset = Vector2(randf_range(-far, far), randf_range(-far, far)) if _shake_left > 0.0 else Vector2.ZERO

## What an eighth or ninth event leaves her with, said once it is over. (The tenth events say theirs themselves.)
func _reward_words(id: String) -> void:
	if not (id.ends_with("_08") or id.ends_with("_09")) or id == "pip_09":
		return
	await get_tree().create_timer(0.9).timeout
	var line: Dictionary = Story.one("lumi_09.reward-" + ("true" if G.flag("shared_flame") else "proud") if id == "lumi_09" else id + ".reward")
	if not line.is_empty():
		toast(line["text"], 5200)

# ---- pictures ----
## Fade to black (true) or back (false). Await it.
func fade(dark: bool, seconds := 0.35) -> void:
	_fade_to = 1.0 if dark else 0.0
	if seconds <= 0.0 or is_equal_approx(_fade, _fade_to) or auto.is_valid():
		_fade = _fade_to
		veil.color = Color(Layer_.INK, _fade)
		if _fading:
			_fading = false
			faded.emit()
		return
	_fade_speed = 1.0 / seconds
	_fading = true
	await faded

func _step_fade(dt: float) -> void:
	if not _fading:
		return
	_fade = move_toward(_fade, _fade_to, _fade_speed * dt)
	veil.color = Color(Layer_.INK, _fade)
	if is_equal_approx(_fade, _fade_to):
		_fading = false
		faded.emit()

## True while a story painting fills the screen.
func painting() -> bool:
	return art != null and art.key != ""

## A painted scene behind the dialogue, covering the world; "" takes it away. `cast` puts people into it: [texture, x as a part of
## the screen, flip, near]. Nothing can be pressed while the picture is coming or going.
func backdrop(key: String, ms := 450, cast: Array = []) -> void:
	var show_ := key != "" and Tex.exists(key)
	if not show_ and not painting():
		return
	G.locked += 1
	await fade(true, ms / 1000.0)
	if show_:
		art.show_art(key, cast)
	else:
		art.hide_art()
	await fade(false, ms / 1000.0)
	G.locked = maxi(0, G.locked - 1)

## A thing held up in the middle of the screen while a scene talks about it, with a soft glow behind. Call what it returns to take
## it away.
func hold(tex: String, size := 420.0, glow := Color("ffd98a")) -> Callable:
	if auto.is_valid():
		return func() -> void: pass
	return art.hold(tex, size, glow)

## Comic panels that pop in one after another (ui/painting.gd). Call what it returns to take them away.
func panels(list: Array, gap := 260.0, depth := 40.0) -> Callable:
	if auto.is_valid():
		return func() -> void: pass
	return await art.panels(list, gap, depth)

## A tall picture that travels upward behind the last of the credits, with short lines that come and go over it.
func roll(key: String, ms := 26000.0, captions: Array = []) -> void:
	if auto.is_valid():
		return
	await art.roll(key, ms, captions)

## Is her horn notched (once the gate is sealed)? Her portraits and figures carry it.
func notched() -> bool:
	return bool(G.flag("bramble_09")) or bool(G.flag("horn_notch"))

## The flower that shows how a friendship stands, 0 to 100.
func affinity_flower(a: float) -> String:
	return "st-affinity-" + ("glow" if a >= 100 else ("open" if a >= 75 else ("half-open" if a >= 50 else ("blush" if a >= 25 else "bud"))))

# ---- small games ----
## Run a small game on one screen. `build` is either a game made from ui/games/small_game.gd, or a function(box, width, height) that
## draws into the box and returns the per-frame step; the step answers true (won), false (lost) or null (still going).
func minigame(build: Variant, name_ := "") -> bool:
	if auto.is_valid():
		if build is Object and is_instance_valid(build) and build is Node:
			build.free()
		var a: Variant = auto.call("minigame", name_)
		return a if a is bool else true
	while not _mini.is_empty():
		await _mini_over
	_box_opens()
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	games.add_child(box)
	var dark := ColorRect.new()
	dark.color = Color(Layer_.INK, 0.82)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(dark)
	var step: Callable
	if build is Callable:
		var size := games.get_viewport_rect().size
		step = build.call(box, size.x, size.y)
	else:
		box.add_child(build)
		step = build.step
	_mini = {"box": box, "step": step}
	return await _mini_over

# ---- pages ----
func open_menu() -> void:
	await pages.open_menu()
func journal_book() -> void:
	await pages.journal_book()
func almanac() -> void:
	await pages.almanac()
## The seed cellar under the Manor, and packing lunch at the chest: two grids side by side.
func cellar() -> void:
	await minigame(load("res://ui/games/cellar.gd").new(), "cellar")
## `fresh` words how long a dish will keep.
func larder(fresh: Callable) -> void:
	var page: Control = load("res://ui/games/larder.gd").new()
	page.fresh = fresh
	await minigame(page, "larder")
func settings_page() -> void:
	await settings.settings_page()
func achievements_page() -> void:
	await settings.achievements_page()
func saves_page() -> void:
	await settings.saves_page()
## Pick a save slot; 0 for Back.
func slot_page(title: String, empty_too: bool) -> int:
	return await settings.slot_page(title, empty_too)
