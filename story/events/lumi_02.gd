extends StoryEvent
## lumi_02: Old Songs  (Lumi, heart 2)
## Starts: talking to Lumi in Autumn.
## The player: goes through the low west door in the Sunken Grotto and plays the singing stones' tunes back.
## Scenes (story/text/<language>/lumi_02.json): .start, .again (asked a second time), .solved.
## Flags: lumi_02_started (opens the quiet wing); at the end lumi_02 and grotto_shortcut (the Manor pond holds twice the water).
## Painting: there is one (lumi-02-singing-stones) that is not shown. scene("lumi_02.solved") instead of turn(...) would open on it.

func run() -> void:
	mood("event-tender")
	if flag("lumi_02_started"):
		await turn("lumi_02.again")
		return
	await turn("lumi_02.start")
	set_flag("lumi_02_started")
	goal(text("lumi_02.goal_wing"))

## Called in the quiet wing when the last tune is played back.
func stones_solved() -> void:
	mood("event-tender")
	if flag("lumi_02"):
		return
	await turn("lumi_02.solved")
	complete("lumi_02")
	set_flag("grotto_shortcut")
	recipe("star-corn-soup")
	give("seed-star-corn", 4)
