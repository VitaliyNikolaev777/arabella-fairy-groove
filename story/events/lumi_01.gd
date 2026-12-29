extends StoryEvent
## lumi_01: Lovely Scowl  (Lumi, heart 1)
## Starts: talking to Lumi in the field after dark, for the first time.
## The player: sows three Moon Cabbages inside the circle of her lantern that night, and tells her.
## Scenes (story/text/<language>/lumi_01.json): .start, .count (not yet three), .done.
## Flags: lumi_01_started, lumi_sown = how many so far; at the end lumi_01 (night crops can be sown anywhere after dark).
## Painting: there is one (lumi-01-field-at-night) that is not shown. scene("lumi_01.start") instead of turn(...) would open on it.

func run() -> void:
	var count := num("lumi_sown")
	if not flag("lumi_01_started"):
		await turn("lumi_01.start")
		set_flag("lumi_01_started")
		give("seed-moon-cabbage", 4)
		set_flag("lumi_sown", 0)
		goal(text("lumi_01.goal_sow", {"n": 0}))
	elif count < 3:
		await tell("lumi_01.count", {"n": count})
		if not have("seed-moon-cabbage"):    # she has sown them somewhere else
			give("seed-moon-cabbage", 3)
			toast(text("lumi_01.note_seeds"), 1400)
	else:
		await turn("lumi_01.done")
		complete("lumi_01")
		give("seed-moon-cabbage", 3)
		goal(text("lumi_01.goal_water"))

## Called by the farm each time a night crop goes into the ground.
func sown() -> void:
	if not going("lumi_01"):
		return
	var n := num("lumi_sown") + 1
	set_flag("lumi_sown", n)
	goal(text("lumi_01.goal_tell") if n >= 3 else text("lumi_01.goal_sow", {"n": n}))
