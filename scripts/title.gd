extends Node2D
## The title screen: the painting, her name, a line she has said lately, and what one can do from here. (TitleScene in
## Game/src/scenes/boot.ts.) scripts/main.gd puts it up; when a game has been loaded or begun it calls Stage.main.start_game().

const KIND := "Title"
const Layer_ := preload("res://ui/ui_layer.gd")
const ORANGE := Color("ef9242")

var _i := 0
var _options: Array = []      # [label, what it does]
var _art := ""
var _quote := ""
var _busy := false            # one of the options is at work
var _gone := false            # a game is starting: a held or repeated confirm cannot open a title menu over it
var _paper: Control

func _ready() -> void:
	Hud.reset_locks()
	Hud.show_hud = false
	Hud.prompt = ""
	Hud.objective = ""
	Hud.boss = {}
	Hud.sky = ""
	Hud.underground = false
	Hud.art.hide_art()
	Hud.fade(false, 0.2)
	Sfx.music("title")
	Sfx.ambience("")
	# After the good ending the title is the valley at dawn, and something Arabella has said lately stands on it, different each time.
	var done: Dictionary = G.peek(G.slot).get("flags", {})
	var groove := bool(done.get("groove", 0))
	_art = "bg-story-title-groove" if groove and Tex.exists("bg-story-title-groove") else "bg-story-title-art"
	var line: Dictionary = Story.one("title.quote.groove") if groove and randf() < 0.7 else {}
	if line.is_empty():
		var said: Array = Story.tagged("title.quote", ["", "cleared"] if done.get("cleared") else [""])   # softer once the game has been finished
		line = said.pick_random() if not said.is_empty() else {}
	_quote = "\"%s\"" % line["text"] if not line.is_empty() else ""
	var layer := CanvasLayer.new()   # flat on the screen, whatever a camera did before
	add_child(layer)
	_paper = Layer_.new()
	_paper.draw.connect(_draw_page)
	layer.add_child(_paper)
	_list_options()

func _list_options() -> void:
	_options = []
	if G.has_save():
		_options.append(["Continue", _continue])
		_options.append(["Load game", _load])
	_options.append(["New game", _new])
	if G.has_save():
		_options.append(["Manage saves", Hud.saves_page])
	_options.append(["Settings", Hud.settings_page])
	_options.append(["Achievements", Hud.achievements_page])
	_options.append(["Quit", func() -> void: get_tree().quit()])
	_i = mini(_i, _options.size() - 1)

func _process(_dt: float) -> void:
	_paper.queue_redraw()
	if _busy or _gone or Hud.busy():
		return
	if Inp.pressed("down"):
		_i = (_i + 1) % _options.size()
		Sfx.play("ui-move", 0.6)
	if Inp.pressed("up"):
		_i = (_i + _options.size() - 1) % _options.size()
		Sfx.play("ui-move", 0.6)
	if Inp.pressed("interact") or Inp.pressed("use"):
		_busy = true
		await _options[_i][1].call()
		if is_inside_tree() and not _gone:
			_busy = false
			_list_options()   # a save may have come or gone

# ---- what the rows do ----
func _continue() -> void:
	if G.load_game():
		_start()

func _load() -> void:
	var n: int = await Hud.slot_page("Load which save?", false)
	if n and G.load_game(n):
		_start()

func _new() -> void:
	var n: int = await Hud.slot_page("Begin in which slot?", true)
	if n == 0:
		return
	if G.has_save(n):
		var hers: Dictionary = Story.one("shell.slot-overwrite")
		var words := "\"%s\"\n\n" % hers["text"] if not hers.is_empty() else ""
		if await Hud.choose("%sSlot %d already holds a save. Starting here replaces it when the game first saves." % [words, n], ["Keep it", "Start over in this slot"]) != 1:
			return
	G.new_game(n)
	_start(true)

func _start(fresh := false) -> void:
	_gone = true
	Sfx.play("ui-confirm")
	if not fresh:
		_greet()
	Stage.main.start_game(fresh)

## A word of welcome a moment after a saved game is taken up again. (Static: by then the title itself is gone.)
static func _greet() -> void:
	await Hud.get_tree().create_timer(1.5).timeout
	var line: Dictionary = Story.one("load.greeting", G.season())
	if not line.is_empty() and not Hud.busy():
		Hud.toast("\"%s\"" % line["text"], 3600)

# ---- the page ----
func _draw_page() -> void:
	var p := _paper
	var W: float = p.W()
	var H: float = p.H()
	p.draw_rect(Rect2(0, 0, W, H), Layer_.INK)
	var t := Tex.tex(_art)
	if t:
		var size := t.get_size() * maxf(W / t.get_width(), H / t.get_height())
		p.draw_texture_rect(t, Rect2((Vector2(W, H) - size) / 2, size), false)
	# a dark wash on the left keeps the words readable
	var dark := Color(Layer_.INK, 0.88)
	var clear := Color(Layer_.INK, 0.0)
	p.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W * 0.5, 0), Vector2(W * 0.5, H), Vector2(0, H)]), PackedColorArray([dark, clear, clear, dark]))
	var x := W * 0.08
	var y := H * 0.2
	p.picture("st-emblem-emblem", Vector2(x + 60, y - 70), 190)
	p.write("Arabella\nFairy Groove", x, y + 30, 112, Layer_.CREAM, {"style": "bold", "edge": 12, "gap": -10.0})
	p.write("EXILED TO HARVEST, DOOMED TO CARE", x, y + 300, 34, ORANGE, {"style": "motto", "edge": 8})
	# bottom right: on the left the menu rows ran over it
	p.write(_quote, W * 0.95, H - 70, 40, Color("d9cfe8"), {"style": "italic", "edge": 6, "align": Layer_.RIGHT, "width": W * 0.46, "ox": 1.0, "oy": 1.0})
	var step := 60 if _options.size() > 6 else 70
	for k in _options.size():
		var on := k == _i
		p.write(("▸ " if on else "   ") + Lang.t(_options[k][0]), x, y + 410 + k * step, 48, ORANGE if on else Layer_.CREAM, {"edge": 8})
