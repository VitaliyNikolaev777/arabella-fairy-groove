extends StoryEvent
## bramble_04: The Cold Counter  (Bramble, heart 4)
## Starts: talking to Bramble in Autumn, once her meter is full.
## The player: cooks three preserves, meets Bramble outside Moss & Key by day, and sells them to Barnaby in three rounds:
## name the price, then touch nothing until he blinks.
## Scenes (story/text/<language>/bramble_04.json): .start, .learned, .lesson, .haggle (three rounds: her price, his answer), .stare,
## .fold (she filled the silence), .end and .sold (all three held), .end.fold and .sold_fold (not); remind.bramble_04.
## Flags: bramble_04_started; at the end bramble_04, and haggler (sales +15%) or haggler_half (+5%).

const PRESERVES := ["pickled-carrots", "beet-jam", "onion-soup"]
## What Barnaby pays after 0, 1, 2 or 3 silences held.
const PAID := [120, 200, 250, 300]

func run() -> void:
	if not flag("bramble_04_started"):
		mood("event-comic")
		await scene("bramble_04.start")
		set_flag("bramble_04_started")
		for dish in PRESERVES:
			recipe(dish)
		await scene("bramble_04.learned")
		goal(text("bramble_04.goal_preserves"))
		return
	var missing := PRESERVES.filter(func(dish: String) -> bool: return not G.has_dish(dish))
	if not missing.is_empty():
		await scene("remind.bramble_04")
		var names := missing.map(func(dish: String) -> String: return Lang.t(Defs.DISHES[dish]["name"]))
		toast(text("bramble_04.note_missing", {"dishes": ", ".join(names)}), 2600)
		if "beet-jam" in missing:
			await Hearts.grow_hint("bramble", [["heart-beet", 2]])
		return

	await scene("bramble_04.lesson")
	var held := await _haggle()
	for dish in PRESERVES:
		G.use_dish(dish)
	dew(PAID[held])
	sound("coin")
	mood("event-warm")
	if held == 3:
		await scene("bramble_04.end")
		complete("bramble_04")
		set_flag("haggler")
		await tell("bramble_04.sold", {"dew": PAID[held]})
	else:
		# She filled the silence: the lesson is learned the hard way, and the edge is smaller.
		await scene("bramble_04.end.fold")
		complete("bramble_04")
		set_flag("haggler_half")
		await tell("bramble_04.sold_fold", {"dew": PAID[held]})
	goal("")

## Three rounds, each a little longer. Returns how many she held.
func _haggle() -> int:
	for n in 3:
		await Story.round_of("bramble_04.haggle", n, 0)
		await scene("bramble_04.stare")
		if not await _hold_still(3.0 + n * 0.8):
			await scene("bramble_04.fold")
			return n
		await Story.round_of("bramble_04.haggle", n, 1)
	return 3

## Hold perfectly still while a bar fills. False if anything was pressed.
func _hold_still(seconds: float) -> bool:
	if Hud.auto.is_valid():    # tests
		var answer: Variant = Hud.auto.call("minigame", "hold_still")
		return answer if answer is bool else true
	hold()
	var start := Time.get_ticks_msec()
	var moved := false
	var part := 0.0
	while part < 1.0 and not moved:
		await Hud.get_tree().process_frame
		var ms := Time.get_ticks_msec() - start
		part = minf(1.0, ms / (seconds * 1000.0))
		var full := int(part * 12)
		toast("%s   %s%s" % [text("bramble_04.stare_bar"), "▮".repeat(full), "▯".repeat(12 - full)], 300)
		moved = ms > 350 and _anything_pressed()    # the press that closed the last line does not count
	release()
	sound("ui-error" if moved else "coin")
	return not moved

func _anything_pressed() -> bool:
	for a in ["use", "interact", "hop", "brace", "wrath", "bond", "eat", "basket", "up", "down", "left", "right"]:
		if Inp.pressed(a):
			return true
	return Inp.move().length() > 0.3
