extends "res://ui/ui_layer.gd"
## Conversation: lines said one after another in the parchment box at the foot of the screen, written out letter by letter, with the
## speaker's name on a plate and their portrait beside the words. Before a painting the speakers stand in the picture instead
## (ui/painting.gd). A line is { who, text, face, pose, emote, over, sting, key, stage }.

signal finished

const BOX_H := 300.0
## Each of these has a voice of their own while the letters come; everybody else shares one.
const VOICES := ["arabella", "pip", "ember", "lumi", "bramble"]
const VENDORS := ["skewer-seller", "pie-woman", "confectioner", "seed-trader", "tea-mistress"]

var _lines: Array = []
var _i := 0
var _shown := 0.0          # letters written out so far
var _text := ""            # the line in the language being played
var _face := ""            # the portrait's picture, or ""
var _blip := 0
var _body: Label
var _heart := RegEx.create_from_string("[ \\t\\x{3000}]+♥")

func _init() -> void:
	super()
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# the words do not jump to the next line while they are being written
	_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	hide()

func is_open() -> bool:
	return not _lines.is_empty()

## Await it: it returns when the last line is dismissed. A second conversation started meanwhile waits for the first to end.
func play(lines: Array) -> void:
	while is_open():
		await finished
	_lines = lines
	_i = 0
	_open_line()
	if is_open():
		await finished

func _end() -> void:
	_lines = []
	hide()
	Hud.box_closed()
	finished.emit.call_deferred()   # deferred: a scene of nothing but entrances ends before anybody awaits it

func _open_line() -> void:
	_shown = 0.0
	_blip = 0
	# Entrances and exits take no line of their own.
	while _i < _lines.size() and _lines[_i].get("stage"):
		var st: Dictionary = _lines[_i]["stage"]
		if st["act"] == "exit":
			Hud.art.walk_off(st["who"])
		else:
			Hud.art.stand(st["who"], str(st.get("side", "")))
		_i += 1
	if _i >= _lines.size():
		_end()
		return
	var line: Dictionary = _lines[_i]
	var who := str(line.get("who", ""))
	_sting(str(line.get("sting", "")))
	# Whoever has a pose, or stands there already, speaks from the picture and needs no portrait as well.
	var standing := false
	if who != "" and (line.has("pose") or Hud.art.has_figure(who)):
		standing = Hud.art.stand(who, "", str(line.get("pose", line.get("face", "contempt") if who == "Shadow" else "calm")))
	Hud.art.light(who if standing else ("" if who == "" else "nobody"))
	_face = "" if standing else portrait(line)
	_text = _heart.sub(Lang.t(str(line.get("text", ""))), "\n♥", true)   # the heart gained always starts a line of its own
	_lay_out()
	show()
	_bubble(line, who)

func _sting(id: String) -> void:
	if id == "hush":
		# 'hush' is not a sound: the music stops on this line, and comes back sad a little later (the turn in the pepper jam scene).
		Sfx.mood("hush")
		get_tree().create_timer(3.2).timeout.connect(func() -> void:
			if G.locked > 0:
				Sfx.mood("event-sad"))
	elif id != "":
		Sfx.play("sting-" + id, 0.8)

func _bubble(line: Dictionary, who: String) -> void:
	var emote := str(line.get("emote", ""))
	if emote == "" or Hud.art.bubble_over(str(line.get("over", who)), emote):
		return
	if _face != "":
		Hud.art.bubble(_box().position + Vector2(34 + 310, BOX_H - 34 - 314), emote)
	else:
		Hud.art.bubble(Vector2(W() / 2, H() * 0.45), emote)

## The picture beside the words, or "" for the narrator and for faces nobody has painted.
func portrait(line: Dictionary) -> String:
	if line.get("key"):
		return line["key"] if Tex.exists(line["key"]) else ""
	var name_ := str(line.get("who", ""))
	if name_ == "":
		return ""
	var face := str(line.get("face", "neutral"))
	var who: String = Hud.art.first_name(name_)
	if who == "shadow":
		who = "empress"
	# Copperfall's stall keepers have portraits of their own, named by trade rather than by first word.
	var trade := name_.to_lower().replace(" ", "-")
	if trade in VENDORS:
		var mood := face if line.has("face") and face in ["neutral", "happy", "talk"] else ("happy" if str(line["text"]).strip_edges().ends_with("!") else "talk")
		if Tex.exists("st-vendor-faces-%s-%s" % [trade, mood]):
			return "st-vendor-faces-%s-%s" % [trade, mood]
	if who == "arabella" and Hud.notched():
		for set_ in ["st-arabella-notch", "st-arabella-faces-2-notch"]:
			if Tex.exists("%s-%s-notch" % [set_, face]):
				return "%s-%s-notch" % [set_, face]
	var key := "face-%s-%s" % [who, face]
	return key if Tex.exists(key) else ""

func _box() -> Rect2:
	var w := minf(1500.0, W() - 120.0)
	return Rect2((W() - w) / 2, H() - BOX_H - 40, w, BOX_H)

func _words_x() -> float:
	return _box().position.x + (392.0 if _face != "" else 84.0)

func _lay_out() -> void:
	var b := _box()
	var x := _words_x()
	var wide := b.end.x - x - 84.0
	# A long line is written a little smaller rather than off the paper.
	var size_ := 36
	while size_ > 26 and para(_text, size_, "", wide).get_size().y > 200.0:
		size_ -= 2
	var style := LabelSettings.new()
	style.font = font()
	style.font_size = size_
	style.font_color = BROWN
	style.line_spacing = 0
	_body.label_settings = style
	_body.text = wrap_ja(_text, wide, font(), size_) if Lang.lang == "ja" else _text
	_body.position = Vector2(x, b.position.y + 62 - 0.175 * size_)   # (a label starts its first line a little lower than ui_layer's write)
	_body.size = Vector2(wide, 210)
	_body.visible_characters = 0

## The Hud calls this every frame while a conversation has the screen.
func step(dt: float) -> void:
	if _shown < _text.length():
		_shown = minf(_text.length(), _shown + dt * 60.0 * Prefs.text_speed())
		_voice()
		if _agree():
			_shown = _text.length()
		_body.visible_characters = -1 if _shown >= _text.length() else int(_shown)
	elif _agree():
		Sfx.play("ui-confirm", 0.5)
		_i += 1
		if _i >= _lines.size():
			_end()
		else:
			_open_line()

func _agree() -> bool:
	return Inp.pressed("interact") or Inp.pressed("use")

func _voice() -> void:
	var at := int(_shown / 3.0)
	var who := str(_lines[_i].get("who", ""))
	if at == _blip or who == "":
		return
	_blip = at
	who = Hud.art.first_name(who)
	Sfx.play("text-" + (who if who in VOICES else ("shadow" if who == "shadow" or who == "empress" else "other")), 0.3, 1.0, 40)

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not is_open():
		return
	var b := _box()
	panel(b, 1.5)
	if _face != "":
		draw_texture_rect(Tex.tex(_face), Rect2(b.position.x + 34, b.end.y - 34 - 324, 330, 324), false)
	var who := str(_lines[_i].get("who", ""))
	if who != "":
		var plate := Rect2(_words_x() - 30, b.position.y - 104, 290, 129)
		frame("nameplate", plate)
		# a long name (the seed trader, the tea mistress) is set smaller to stay on the plate
		var size_ := 34
		while size_ > 22 and measure(who, size_, {"style": "bold"}).x > 196.0:
			size_ -= 2
		write(who, _words_x() + 115, b.position.y - 12, size_, GOLD, {"style": "bold", "ox": 0.5, "oy": 0.5, "edge": 6, "edge_colour": Color("2a1408")})
	write("%s ▾" % Inp.label("interact"), b.end.x - 130, b.end.y - 46, 26, FADED, {"ox": 1.0, "oy": 1.0})
