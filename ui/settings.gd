extends RefCounted
## Settings, controls, achievements, the save slots, and the testers' travel back. Reached from the pause menu and from the title.

## Arabella's remark on a setting. (Straight to the bars: Hud.toast would frame a line this long.)
func _aside(id: String) -> void:
	var line: Dictionary = Story.one("shell." + id)
	if not line.is_empty():
		Hud.bars.toast("\"%s\"" % line["text"], 3600)

func _on_off(on: Variant) -> String:
	return Story.text("shell.on" if on else "shell.off")

func _pause(seconds: float) -> void:
	await Hud.get_tree().create_timer(seconds).timeout

# ---- settings ----
## Volumes, text speed, screen shake, full screen, controls, language, and the testers' switches (to be removed before release).
## True when the game has gone back to the title and whoever asked should close too.
func settings_page() -> bool:
	var at := 0
	while true:
		var speed := maxi(0, Prefs.TEXT_SPEEDS.find_custom(func(t: Array) -> bool: return t[1] == Prefs.text_speed()))
		var tongue: Array = Lang.LANGS.filter(func(l: Array) -> bool: return l[0] == Lang.lang)[0]
		var rows: Array = [
			["Back", Callable()],
			["Music: %d%%" % roundi(Sfx.volume["music"] * 100), _music],
			["Sound: %d%%" % roundi(Sfx.volume["sfx"] * 100), _sound],
			["Text speed: %s" % Prefs.TEXT_SPEEDS[speed][0], _text_speed.bind(speed)],
			["Screen shake: %s" % _on_off(Prefs.shake()), _screen_shake],
			["Controller rumble: %s" % _on_off(Prefs.get_pref("rumble", true)), _rumble],
			["Gentle creatures: %s" % _on_off(Prefs.get_pref("gentle", false)), _gentle],
			["Full screen: %s" % _on_off(_full()), _full_screen],
			["Controls", controls_page],
			["Language: %s" % tongue[1], _language],
			["Test: quests in any season: %s" % _on_off(not G.SEASON_RULE.on), _any_season],
			["Test: show frames per second: %s" % _on_off(Prefs.get_pref("fps", false)), _fps],
			["Test: keep a copy of every morning: %s" % _on_off(Prefs.get_pref("history", false)), _keep_mornings],
			["Test: travel back", travel_page],
			["Test: the story ends after five years: %s" % _on_off(G.FIVE_YEARS.on), _five_years],
		]
		at = await Hud.choose("Settings", rows.map(func(r: Array) -> String: return r[0]), [], at)
		if at == 0:
			return false
		var gone: Variant = await rows[at][1].call()
		if gone is bool and gone:
			return true
	return false

func _louder(v: float) -> float:
	return 0.0 if v >= 0.99 else v + 0.1

func _music() -> void:
	Sfx.set_volume("music", _louder(Sfx.volume["music"]))
	if Sfx.volume["music"] < 0.05:
		_aside("music-off")

func _sound() -> void:
	Sfx.set_volume("sfx", _louder(Sfx.volume["sfx"]))
	Sfx.play("ui-confirm")
	if Sfx.volume["sfx"] < 0.05:
		_aside("sound-off")

func _text_speed(now: int) -> void:
	var next: Array = Prefs.TEXT_SPEEDS[(now + 1) % Prefs.TEXT_SPEEDS.size()]
	Prefs.set_pref("text", next[1])
	if next[0] == "slow" or next[0] == "instant":
		_aside("text-" + next[0])

func _screen_shake() -> void:
	Prefs.set_pref("shake", not Prefs.shake())
	if not Prefs.shake():
		_aside("shake-off")

func _rumble() -> void:
	Prefs.set_pref("rumble", not Prefs.get_pref("rumble", true))
	Feel.buzz(0.6, 0.6, 0.25)

## Any blow stops any creature's attack, and they do not wait for turns: the easier fighting of the first builds.
func _gentle() -> void:
	Prefs.set_pref("gentle", not Prefs.get_pref("gentle", false))

func _full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

func _full_screen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if _full() else DisplayServer.WINDOW_MODE_FULLSCREEN)
	Prefs.set_pref("full", _full())
	await _pause(0.25)
	if _full():
		_aside("fullscreen")

## The language changes at once, wherever she is; the save is untouched.
func _language() -> void:
	var n := Lang.LANGS.find_custom(func(l: Array) -> bool: return l[0] == Lang.lang)
	var next: String = Lang.LANGS[(n + 1) % Lang.LANGS.size()][0]
	if Lang.UNPROOFED.has(next):
		await Hud.choose(Lang.UNPROOFED[next][0], [Lang.UNPROOFED[next][1]])
	Lang.set_language(next)

func _any_season() -> void:
	G.SEASON_RULE.on = not G.SEASON_RULE.on
	Prefs.set_pref("anySeason", not G.SEASON_RULE.on)
	Sfx.play("ui-confirm")

func _fps() -> void:
	Prefs.set_pref("fps", not Prefs.get_pref("fps", false))
	Sfx.play("ui-confirm")

func _keep_mornings() -> void:
	Prefs.set_pref("history", not Prefs.get_pref("history", false))
	Sfx.play("ui-confirm")
	if Prefs.get_pref("history"):
		await Hud.choose("From now on the game keeps a copy of the save every morning. \"Test: travel back\" opens the list.", ["Good"])

## The five-year limit, an experiment: off unless switched on here.
func _five_years() -> void:
	G.FIVE_YEARS.on = not G.FIVE_YEARS.on
	Prefs.set_pref("fiveYears", G.FIVE_YEARS.on)
	Sfx.play("ui-confirm")
	if G.FIVE_YEARS.on:
		await Hud.choose("After five full years, on Spring 2 of year 6, Arabella goes down to the gate by herself. She says so a month, a week, two days and a day before. After an ending there is no limit.", ["Good"])

# ---- controls ----
const CONTROLS := [["use", "Use the tool in hand, strike"], ["interact", "Talk, pick up, confirm"], ["hop", "Hop, go back"], ["brace", "Brace (tap just in time to parry)"], ["wrath", "Demon Flare, when the gauge is full"], ["bond", "Bond skill with the fairy at her side"], ["eat", "Eat or throw from the lunch basket"], ["basket", "Next dish in the basket"], ["party", "Talk to the fairy at her side"], ["prev", "Previous tool"], ["next", "Next tool"], ["menu", "Menu"]]

## Every action with its key and its pad button; pick one to change it.
func controls_page() -> void:
	var at := 0
	while true:
		var rows: Array = CONTROLS.map(func(c: Array) -> String: return "%s\n        %s   ·   %s" % [Lang.t(c[1]), _label_on("key", c[0]), _label_on("pad", c[0])])
		at = await Hud.choose("Controls  ·  keyboard, then controller\nPick one to change it. Arrows, Enter and Escape always work as well.\nMove: W A S D or the arrows  ·  left stick or the d-pad\nController: " + Inp.pad_names(), ["Back"] + rows + ["Put everything back as it was"], [], at)
		if at == 0:
			return
		if at == rows.size() + 1:
			Inp.reset_bindings()
			Sfx.play("ui-confirm")
			_aside("controls-reset")
			continue
		G.locked += 1
		Hud.bars.toast("%s: press the new key or button. Escape leaves it alone." % CONTROLS[at - 1][1], 60000)
		await _pause(0.2)
		var got := await Inp.capture()
		Hud.bars.toast("", 1)
		G.locked -= 1
		if not got.is_empty():
			Inp.rebind(CONTROLS[at - 1][0], got["device"], got["code"])
			Sfx.play("ui-confirm")
		await _pause(0.25)

func _label_on(device: String, action: String) -> String:
	var now := Inp.device
	Inp.device = device
	var label := Inp.label(action)
	Inp.device = now
	return label if label != "" else Lang.t("(none)")

# ---- achievements ----
func achievements_page() -> void:
	var all: Array = Defs.ACHIEVEMENTS
	var n := all.filter(func(a: Array) -> bool: return Achieve.earned(a[0])).size()
	var word: Dictionary = Story.one("shell.achievements-none") if n == 0 else (Story.one("shell.achievements-all") if n == all.size() else {})
	var rows: Array = ["Back"]
	var deco: Array = []
	for a in all:
		var have: bool = Achieve.earned(a[0])
		deco.append([-rows.size(), "st-achievements-" + str(a[0]) if have else ("st-achievements-2-locked" if Tex.exists("st-achievements-2-locked") else "st-ui-icons-2-trophy")])
		rows.append("%s\n%s" % [Lang.t(a[1]) if have else Lang.t("(not yet)  %s" % Lang.t(a[1])), Story.one("achievement." + a[0]).get("text", "")])
	await Hud.choose("Achievements  ·  %d of %d%s" % [n, all.size(), "\n\"%s\"" % word["text"] if not word.is_empty() else ""], rows, deco)

# ---- save slots ----
## Pick a save slot; 0 for Back. An empty slot says so at the end of its own line, not on a second one.
func slot_page(title: String, empty_too: bool) -> int:
	while true:
		var rows: Array = G.SLOTS.map(func(n: int) -> String:
			var about := G.describe(G.peek(n))
			return "Slot %d%s\n        %s" % [n, " (last played)" if n == G.slot else "", about] if G.has_save(n) else "Slot %d        %s" % [n, about])
		var i: int = await Hud.choose(title, ["Back"] + rows)
		if i == 0 or empty_too or G.has_save(i):
			return i
		Hud.bars.toast("Nothing saved there.", 1200)
	return 0

func _hers(id: String) -> String:
	var line: Dictionary = Story.one("shell." + id)
	return "\"%s\"\n\n" % line["text"] if not line.is_empty() else ""

## Copy a save to another slot, or delete one, from the title screen.
func saves_page() -> void:
	while true:
		var n := await slot_page("Which save?", false)
		if n == 0:
			return
		var others: Array = G.SLOTS.filter(func(k: int) -> bool: return k != n)
		var copies: Array = others.map(func(k: int) -> String: return "Copy to slot %d%s" % [k, " (replaces what is there)" if G.has_save(k) else ""])
		var i: int = await Hud.choose("Slot %d\n        %s" % [n, G.describe(G.peek(n))], ["Back"] + copies + ["Delete this save"])
		if i == 0:
			continue
		if i <= others.size():
			var to: int = others[i - 1]
			if G.has_save(to) and await Hud.choose("%sSlot %d already holds a save. Copying replaces it." % [_hers("slot-overwrite"), to], ["Keep it", "Replace it"]) != 1:
				continue
			var good := G.copy_slot(n, to)
			Sfx.play("save-done" if good else "ui-error")
			_aside("slot-copy" if good else "save-failed")
		elif await Hud.choose("%sDelete the save in slot %d? This cannot be undone." % [_hers("slot-delete"), n], ["Keep it", "Delete it"]) == 1:
			G.delete_slot(n)
			Sfx.play("ui-confirm")
			Hud.bars.toast("Slot %d is empty." % n, 1800)
			if not G.has_save():
				return

# ---- travel back ----
## Testers: the copies of earlier mornings. Go to one as a visit, lock or delete it, keep the present moment, come back.
## True when the game has gone back to the title.
func travel_page() -> bool:
	while true:
		var away := History.visiting()
		var all := History.entries()
		var mine: Array = all.filter(func(e: Dictionary) -> bool: return e["kind"] == "progress")
		var list: Array = all.filter(func(e: Dictionary) -> bool: return e["kind"] != "progress")
		var top: Array = ["Back", "Return to my progress", "Stay here: make this day my progress"] if away else ["Back", "Lock this moment"]
		var i: int = await Hud.choose(_travel_head(away, mine, list), top + list.map(_copy_name))
		if i == 0:
			return false
		if away and i == 1:
			if not mine.is_empty() and History.travel(mine[0]["id"]):
				return await _restart("Back to your progress.")
			_wrong("Your progress could not be read back.")
		elif away and i == 2:
			if await Hud.choose("Make this earlier day your real progress? What was put by stays in the list as a locked copy.", ["No, this is only a visit", "Yes, stay here"]) == 1:
				History.stay()
				Hud.pages.write_save()
				Sfx.play("save-done")
		elif i == 1:
			if not Hud.pages.write_save():
				Hud.toast("Not down here. Lock a moment above ground.", 2600)
			elif History.keep_now():
				Sfx.play("save-done")
			else:
				_wrong("The copy could not be written.")
		elif await _one_copy(list[i - top.size()], away):
			return true
	return false

func _travel_head(away: bool, mine: Array, list: Array) -> String:
	if away:
		return "Travel back  ·  this is a visit to an earlier day\nNothing played here is kept. Your progress is safe: %s" % (str(mine[0]["label"]).trim_prefix("My progress  ·  ") if not mine.is_empty() else "not found")
	var what := "a copy of each morning, newest first"
	if list.is_empty():
		what = "no copies yet: the first is made tomorrow morning" if History.history_on() else "switch on \"keep a copy of every morning\" first"
	return "Travel back  ·  %s\nA locked day is never replaced. Going to a day is a visit: your progress is put by and one choice brings it back." % what

func _copy_name(e: Dictionary) -> String:
	return ("[locked]  " if e["locked"] else "") + str(e["label"])

## The page of one copy. True when the game has gone back to the title.
func _one_copy(e: Dictionary, away: bool) -> bool:
	match await Hud.choose(_copy_name(e), ["Back", "Travel to this day", "Unlock: it may be replaced" if e["locked"] else "Lock: never replace it", "Delete this copy"]):
		1:
			# the present moment is what "my progress" must hold
			if not away and not Hud.pages.write_save():
				Hud.toast("Not down here. Travel from above ground, so your progress can be saved first.", 3000)
			elif History.travel(e["id"]):
				return await _restart("On to another day. Your progress is still put by." if away else "Your progress is saved and put by. This will be a visit.")
			else:
				_wrong("That copy could not be read.")
		2:
			History.set_locked(e["id"], not e["locked"])
			Sfx.play("ui-confirm")
		3:
			if await Hud.choose("Delete this copy for good?", ["Keep it", "Delete it"]) == 1:
				History.remove(e["id"])
				Sfx.play("ui-confirm")
	return false

func _wrong(text: String) -> void:
	Sfx.play("ui-error")
	Hud.bars.toast(text, 3000)

func _restart(what: String) -> bool:
	await Hud.choose("%s\n\nThe game returns to the title screen now. Choose Continue there." % what, ["Good"])
	Hud.pages.to_title()
	return true
