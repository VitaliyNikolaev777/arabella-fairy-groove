extends "res://ui/ui_layer.gd"
## What stands on the screen while she walks about: the clock and the purse, the three gauges, what food is doing to her, the goal,
## the tool bar, the lunch basket, the button prompt, a guardian's health, short notes and framed notices.

## What the badges are called beside their pictures.
const BUFF_NAMES := {"speed": "quick", "attack": "strong", "regen": "mending", "vigorRegen": "refreshed", "wrath": "wrathful", "revive": "second wind", "defence": "sturdy", "stealth": "unnoticed", "ironBrace": "iron brace"}
const BUFF_BADGE := {"vigorRegen": "vigor-regen", "ironBrace": "iron-brace", "maxHp": "max-health"}
const EDGE := {"edge": 6}

## Framed notices waiting to be read, the one on screen first.
var notes: Array[String] = []
var _hints: Array[String] = []   # which of the notes are only hints
var _note_at := 0            # when the first of them came up
var _note_foot := 0.0        # how far down it reaches
var _toast := ""
var _toast_from := 0
var _toast_ms := 0
var _last_goal: Variant = null

func _ready() -> void:
	# After every place has had its turn: one press does one thing, and the world comes before a notice.
	process_priority = 1000

func _process(_dt: float) -> void:
	_goal_sound()
	_mind_notice()
	queue_redraw()

func _draw() -> void:
	if not Hud.show_hud:
		_draw_toast()
		return
	if Hud.lists.side_open():
		return   # the pause menu has the screen to itself
	_clock()
	_gauges()
	_buffs()
	_goal()
	if not Hud.busy():
		_hotbar()
		_basket()
		_prompt()
	if not Hud.boss.is_empty():
		_guardian()
	_draw_toast()
	_draw_notice()

# ---- the top left ----
## The season, the hour and the purse.
func _clock() -> void:
	var s := G.s
	var snow := G.season() == "Winter"
	picture("st-ui-icons-" + ("moon" if G.is_night() else G.season().to_lower()), Vector2(70, 66), 84)
	var line := write("%s %d  ·  %s\n      %d Dew" % [G.season(), G.day_of_season(), G.clock(), s["dew"]], 124, 22, 34, CREAM, EDGE)
	picture("st-ui-icons-coin", Vector2(146, 88), 44)
	picture("st-ui-icons-" + (("snow" if snow else "rain") if s["rain"] else ("calm" if s["still"] else "wind")), Vector2(124 + line.x + 44, 46), 52)

const BX := 84.0
const BY := 128.0
const STEP := 58.0
const TROUGH := 264.0

## Three troughs with the coloured fill in the hollow of each. The Wrath gauge grows with her friendships.
func _gauges() -> void:
	var s := G.s
	var th := roundf(TROUGH * 140.0 / 441.0)
	var rows := [[s["hp"], s["maxHp"], Color("e5536b"), 1.0, "health"], [s["vigor"], s["maxVigor"], Color("9cbb58"), 1.0, "vigor"], [s.get("wrath", 0), 100, Color("b04cff"), minf(1.0, (2 + G.wrath_segments()) / 11.0), "wrath"]]
	for k in 3:
		var g: Array = rows[k]
		frame("gauge-trough", Rect2(BX, BY + k * STEP, TROUGH, th))
		var x := BX + TROUGH * 0.158
		var y := BY + k * STEP + th * 0.37
		var full := TROUGH * 0.678
		var w: float = full * float(g[3])
		var h := th * 0.37
		if g[3] < 1.0:
			draw_rect(Rect2(x + w, y, full - w, h), Color(INK, 0.55))
		var part := clampf(float(g[0]) / maxf(1.0, float(g[1])), 0.0, 1.0)
		if part > 0:
			card(Rect2(x, y, w * part, h), Color(g[2], 0.92), 5)
		picture("st-gauges-" + str(g[4]), Vector2(46, BY + th * 0.55 + k * STEP), 60)
	write("%d / %d" % [int(ceil(s["hp"])), s["maxHp"]], BX + TROUGH / 2, BY + th * 0.56, 22, CREAM, {"edge": 6, "ox": 0.5, "oy": 0.5})

## A badge for each thing at work on her; the words stay beside them.
func _buffs() -> void:
	var act: Array = G.active_buffs()
	if G.harm != "":
		act.append(G.harm)
	for x in Fight.STOLEN if "STOLEN" in Fight else []:   # what the Hollow Wick has taken
		act.append("stolen-" + str(x))
	if act.is_empty():
		return
	for k in mini(act.size(), 6):
		picture("st-buffs-" + str(BUFF_BADGE.get(act[k], act[k])), Vector2(62 + k * 50, BY + STEP * 3 + 30), 44)
	var words := "  ·  ".join(act.map(func(b: String) -> String: return BUFF_NAMES.get(b, b.replace("stolen-", "taken: "))))
	write(words, 40 + mini(act.size(), 6) * 50 + 6, BY + STEP * 3 + 14, 24, Color("bfe3a0"), EDGE)

# ---- the top right ----
func _goal() -> void:
	if Hud.objective != "":
		write(Hud.objective, W() - 36, 24, 30, GOLD, {"edge": 6, "width": _goal_wide(), "align": RIGHT, "ox": 1.0})

## Narrower while a guardian's health is across the top, so that the two never meet.
func _goal_wide() -> float:
	return 620.0 if Hud.boss.is_empty() else minf(620.0, (W() - GUARD_W) / 2.0 - 36.0 - 30.0)

## A soft sound when the goal is a new one, not when only its numbers change.
func _goal_sound() -> void:
	var goal: String = Hud.objective
	if goal == _last_goal:
		return
	if goal != "" and _last_goal != null and _head_of(goal) != _head_of(_last_goal):
		Sfx.play("quest-new", 0.5, 1.0, 4000)
	_last_goal = goal

func _head_of(t: String) -> String:
	return t.replace(":", ".").get_slice(".", 0)

# ---- the foot of the screen ----
## The button is drawn as its glyph (a pad button, or a blank key cap with the key's name set on it); the words follow.
func _prompt() -> void:
	var text: String = Hud.prompt
	if text == "":
		return
	var at := text.find("  ")
	var glyph := glyph_for(text.substr(0, at)) if at > 0 else {}
	var y := H() - 190.0
	if glyph.is_empty() or not Tex.exists(glyph["tex"]):
		write(text, W() / 2, y, 30, CREAM, {"edge": 6, "ox": 0.5, "oy": 1.0})
		return
	var words := text.substr(at + 2)
	var wide_key: bool = glyph["tex"].contains("wide") or glyph["tex"].contains("space")
	var got := write(words, W() / 2 + 34, y, 30, CREAM, {"edge": 6, "ox": 0.5, "oy": 1.0})
	var centre := Vector2(W() / 2 + 34 - got.x / 2 - 44 - (16 if wide_key else 0), y - got.y / 2)
	picture(glyph["tex"], centre, Vector2(96 if wide_key else 64, 64))
	write(glyph["cap"], centre.x, centre.y - 3, 24, Color("2a1c14"), {"style": "bold", "ox": 0.5, "oy": 0.5})

## The tools, then everything in the bag that can be held.
func _hotbar() -> void:
	var bar := G.hotbar()
	G.s["slot"] = clampi(int(G.s["slot"]), 0, bar.size() - 1)
	var slot := int(G.s["slot"])
	var size_ := 112.0
	var gap := 4.0
	var n := mini(bar.size(), 9)
	var first := clampi(slot - 4, 0, maxi(0, bar.size() - n))
	var total := n * size_ + (n - 1) * gap
	var x0 := (W() - total) / 2.0
	var y0 := H() - size_ - 28.0
	for k in n:
		var id: String = bar[first + k]
		var def: Dictionary = Defs.item(id)
		var x := x0 + k * (size_ + gap)
		slot_frame(x, y0, size_, first + k == slot)
		var is_tool: bool = def["kind"] == "tool"
		var icon := str(def.get("icon", ""))
		var has_icon := icon != "" and Tex.exists(icon)
		if has_icon:
			picture(icon, Vector2(x + size_ / 2, y0 + size_ / 2 - (0 if is_tool else 4)), 76 if is_tool else 66)
		if not has_icon or not is_tool:
			write(str(def.get("short", "")), x + size_ / 2, y0 + (size_ - 8 if has_icon else size_ / 2), 22 if has_icon else 26, CREAM, {"edge": 5, "ox": 0.5, "oy": 1.0 if has_icon else 0.5})
		var count: int = (int(G.s["can"]) if id == "can" else 0) if is_tool else G.have(id)
		if count:
			write(str(count), x + size_ - 10, y0 + 6, 24, GOLD, {"edge": 5, "ox": 1.0})
	write(str(Defs.item(bar[slot])["name"]), x0 + total / 2, y0 - 26, 26, DIM, {"edge": 5, "ox": 0.5, "oy": 1.0})

## The lunch basket, bottom right. Three squares however big it has grown (five overlapped the tool bar): it scrolls with the dish
## in hand, as the tool bar does.
func _basket() -> void:
	var s := G.s
	var basket: Array = s["basket"]
	var slots: int = s["basketSlots"]
	s["bslot"] = clampi(int(s["bslot"]), 0, maxi(0, basket.size() - 1))
	var at: int = s["bslot"]
	var size_ := 100.0
	var gap := 4.0
	var shown := mini(3, slots)
	var first := clampi(at - 1, 0, maxi(0, slots - shown))
	var wide := shown * (size_ + gap) - gap
	var x0 := W() - wide - 36.0
	var y0 := H() - size_ - 28.0
	for j in shown:
		var k := first + j
		var x := x0 + j * (size_ + gap)
		var has := k < basket.size()
		slot_frame(x, y0, size_, has and k == at)
		if has:
			picture("st-food-" + str(basket[k]["id"]), Vector2(x + size_ / 2, y0 + size_ / 2), 78)
			write(str(int(basket[k]["n"])), x + size_ - 8, y0 + 4, 24, GOLD, {"edge": 5, "ox": 1.0})
	# More to either side: a small arrow, and how full the basket is.
	if first > 0:
		write("◀", x0 - 6, y0 + size_ / 2, 30, GOLD, {"edge": 6, "ox": 1.0, "oy": 0.5})
	if first + shown < slots and basket.size() > first + shown:
		write("▶", x0 + wide + 6, y0 + size_ / 2, 30, GOLD, {"edge": 6, "oy": 0.5})
	if slots > shown:
		write("%d/%d" % [basket.size(), slots], x0 + wide, y0 - 54, 22, DIM, {"edge": 5, "ox": 1.0, "oy": 1.0})
	var words := "Lunch basket"
	if not basket.is_empty():
		var dish: Dictionary = Defs.DISHES[basket[at]["id"]]
		words = "%s  %s %s" % [Inp.label("eat"), "throw" if dish["kind"] == "throw" else "eat", dish["name"]]
	write(words, x0 + wide, y0 - 24, 24, DIM, {"edge": 5, "ox": 1.0, "oy": 1.0})

# ---- the top middle ----
const GUARD_W := 700.0
## A guardian's health. The mark in the middle is where its second half begins.
func _guardian() -> void:
	var b: Dictionary = Hud.boss
	var bw := minf(GUARD_W, W() - 240.0)
	var bx := (W() - bw) / 2.0
	draw_rect(Rect2(bx - 6, 64, bw + 12, 34), Color(0.11, 0.043, 0.122, 0.85))
	draw_rect(Rect2(bx, 70, maxf(4.0, bw * float(b["hp"]) / float(b["max"])), 22), Color("b04cff") if b["second"] else Color("d8483c"))
	draw_rect(Rect2(bx + bw / 2 - 1, 68, 2, 26), Color(1, 0.95, 0.82, 0.6))
	write(b["name"], W() / 2, 60, 34, Color("fff2d0"), {"edge": 6, "ox": 0.5, "oy": 1.0})

func toast(text: String, ms: int) -> void:
	_toast = text
	_toast_from = Time.get_ticks_msec()
	_toast_ms = ms

func toast_text() -> String:
	return _toast if Time.get_ticks_msec() < _toast_from + _toast_ms + 500 else ""

func _draw_toast() -> void:
	# While a list or a letter is open the note is drawn above it instead (ui/over.gd).
	if toast_text() == "" or Hud.box_open():
		return
	var y := _note_foot + 34.0 if _notice_up() else 150.0
	if not Hud.boss.is_empty():
		y = maxf(y, 210.0)
	write(_toast, W() / 2, y, 36, Color(GOLD, toast_alpha()), {"edge": 6, "width": minf(W() - 240.0, 1300.0), "align": CENTER, "ox": 0.5})

func toast_alpha() -> float:
	return clampf(1.0 - (Time.get_ticks_msec() - _toast_from - _toast_ms) / 500.0, 0.0, 1.0)

# ---- notices ----
## Something worth reading: a framed note at the top that stays until the talk button.
func notice(text: String, hint := false) -> void:
	if text == "" or notes.has(text):
		return
	if notes.size() >= 4:
		notes.remove_at(1)
	notes.append(text)
	if hint:
		_hints.append(text)
	if notes.size() == 1:
		_note_at = Time.get_ticks_msec()
		Sfx.play("ui-move", 0.5)

## A notice is not drawn over a line of dialogue, a letter, a list, a small game or a painting, nor while a bubble of speech is up:
## it waits and comes up fresh once they are gone.
func _notice_up() -> bool:
	return not notes.is_empty() and Hud.show_hud and not Hud.painting() and not Hud.box_open() and Time.get_ticks_msec() > Bark.speaking_until

func _mind_notice() -> void:
	if notes.is_empty():
		return
	if not _hints.is_empty() and (Hud.box_open() or Hud.painting()):
		notes = notes.filter(func(n: String) -> bool: return not n in _hints)
		_hints.clear()
	if not _notice_up():
		_note_at = Time.get_ticks_msec()
		return
	# The button is not taken for the first moments, so that the notice is seen; and one press does one thing: if it has just
	# opened or closed something, the notice waits its turn.
	if Time.get_ticks_msec() - _note_at > 700 and not Hud.busy() and Inp.pressed("interact"):
		notes.pop_front()
		_note_at = Time.get_ticks_msec()
		Sfx.play("ui-confirm", 0.5)

func _draw_notice() -> void:
	if not _notice_up():
		return
	var age := Time.get_ticks_msec() - _note_at
	var alpha := minf(1.0, age / 180.0)
	var wide := minf(760.0, W() - 80.0)
	var o := {"width": wide - 110.0, "align": CENTER, "ox": 0.5}
	var got := measure(notes[0], 30, o)
	var w := clampf(got.x + 110.0, 420.0, wide)
	var h := got.y + 108.0
	var x := (W() - w) / 2.0
	# Under the clock and the purse, and under the goal when that is a long one: a notice covers neither.
	var y := 130.0
	if Hud.objective != "" and x + w > W() - 36.0 - _goal_wide():
		y = maxf(y, 24.0 + measure(Hud.objective, 30, {"edge": 6, "width": _goal_wide()}).y + 14.0)
	_note_foot = y + h
	panel(Rect2(x, y, w, h), 1.0, alpha)
	write(notes[0], W() / 2, y + 30, 30, Color(Color("2a1c14"), alpha), o)
	if age > 700 and not Hud.busy():
		var more := "next (%d more)" % (notes.size() - 1) if notes.size() > 1 else "close"
		write("%s  %s" % [Inp.label("interact"), Lang.t(more)], x + w - 96, y + h - 34, 22, Color("6b4a2a"), {"ox": 1.0, "oy": 1.0})
