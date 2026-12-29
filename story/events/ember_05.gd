extends StoryEvent
## ember_05: Boiler Night  (Ember, heart 5)
## Starts: talking to Ember in Summer after 19:00, once her meter is full.
## The player: mends four faults before the pressure reaches 100. At 100 it goes BOOM and begins again from the first fault.
## Scenes (story/text/<language>/ember_05.json): .start, .barks (what Ember shouts), .boom, .burst, .confess, .pilot (why an
## empress knows a relief valve by its sound), .end, .reward; .game_... are the words of the boiler game; remind.ember_05 before 19:00.
## Flags: at the end ember_05.

## Each fault says what it wants (ember_05.game_faults, in this order); the right part is the one that answers it.
const FAULTS := [
	{"parts": ["washer", "sleeve", "coil"], "right": 1},
	{"parts": ["washer", "glass", "sleeve"], "right": 0},
	{"parts": ["glass", "sleeve", "coil"], "right": 2},
	{"parts": ["coil", "glass", "washer"], "right": 1},
]
const START_PRESSURE := 35.0
const PER_SECOND := 0.55     ## how fast the needle climbs by itself
const WRONG_PART := 14       ## and how far it jumps
const VENT := 18             ## how much a vent lets out
const VENTS := 3

func run() -> void:
	if G.s["minutes"] < 19 * 60 and G.s["minutes"] >= 5 * 60:
		await scene("remind.ember_05")
		goal(text("ember_05.goal_evening"))
		return
	mood("event-tense")
	await painting("bg-story-boiler-night")
	await scene("ember_05.start")
	await boiler()
	await scene("ember_05.burst")
	mood("event-sad")
	await scene("ember_05.confess")
	mood("event-comic")
	await scene("ember_05.pilot")
	mood("event-warm")
	await scene("ember_05.end")
	await painting("")
	complete("ember_05")
	give("steam-pump")
	await scene("ember_05.reward")
	goal("")

# ---- the game ----
var _pressure := START_PRESSURE
var _still := false    # the needle stands still while a result is being shown, so reading it costs nothing
var _last_tick := 0

## Mend the four faults. It cannot be lost, only begun again.
func boiler() -> void:
	var tree := Hud.get_tree()
	_pressure = START_PRESSURE
	_last_tick = Time.get_ticks_msec()
	tree.process_frame.connect(_tick)
	hold()    # hers for the whole of it: nothing else is started between one choice and the next
	var vents := VENTS
	var i := 0
	while i < FAULTS.size():
		if _gauge() >= 100:
			await _boom()
			i = 0
			vents = VENTS
			_pressure = START_PRESSURE
			continue
		var before := _gauge()
		var pick := await _ask(i, vents)
		if pick == 3 and vents > 0:
			vents -= 1
			_pressure -= VENT
			sound("steam-vent")
			sound("pump-steam", 0.5)
			_shout(4)
			await _show("game_vented", "#9ad8ff", 1100, 56)
		elif pick == 3:
			sound("ui-error")
			await _show("game_no_vents", "#ffd9a0", 1100, 44)
		elif pick == FAULTS[i]["right"]:
			i += 1
			sound("craft")
			_shout(2 if i % 2 else 6)
			await _show("game_right" if i < FAULTS.size() else "game_last", "#b9f0a0", 1100, 56)
		else:
			_pressure += WRONG_PART
			sound("ui-error")
			sound("steam-burst", 0.5)
			_shout(0 if before > 70 else 3)
			await _show("game_wrong", "#ff9a8a", 1400, 56, 0.008)
	tree.process_frame.disconnect(_tick)
	Hud.gauge(null)
	release()

## The question for fault i: three parts to fit, or a valve to vent.
func _ask(i: int, vents: int) -> int:
	var title := text("ember_05.game", {
		"n": i + 1,
		"red": text("ember_05.game_red") if _gauge() > 80 else "",
		"fault": texts("ember_05.game_faults")[i],
	})
	var options: Array = []
	for part: String in FAULTS[i]["parts"]:
		options.append(text("ember_05.game_fit", {"part": text("ember_05.game_" + part).to_lower()}))
	options.append(text("ember_05.game_vent", {"n": vents}))
	return await choose(title, options)

func _boom() -> void:
	sound("steam-burst")
	sound("steam-vent", 0.8)
	await _show("game_boom", "#ff6a55", 1700, 150, 0.02)
	await turn("ember_05.boom")

## Every frame: the needle climbs.
func _tick() -> void:
	var now := Time.get_ticks_msec()
	if not _still:
		_pressure += (now - _last_tick) / 1000.0 * PER_SECOND
	_last_tick = now
	Hud.gauge(_gauge(), text("ember_05.game_gauge"))

func _gauge() -> int:
	return maxi(0, roundi(_pressure))

## A result in large letters, with the needle standing still.
func _show(what: String, colour: String, ms: int, size := 64, shake := 0.0) -> void:
	_still = true
	await Hud.flash(text("ember_05." + what), Color(colour), ms, size, shake)
	_still = false

func _shout(n: int) -> void:
	var l := Story.line_at("ember_05.barks", n)
	if not l.is_empty():
		toast("%s: %s" % [Lang.t(l["who"]), l["text"]], 1800)
