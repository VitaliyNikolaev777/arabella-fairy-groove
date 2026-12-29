extends StoryEvent
## pip_02: Slime in the Seedbeds  (Pip, heart 2)
## Starts: talking to Pip after the first harvest (flag harvested).
## The player: goes down the hollow stump into the Rootway, knocks three slimes dizzy and scoops them into the basket.
## Scenes (story/text/<language>/pip_02.json): .start, .again (asked a second time), .rescued.
## Flags: pip_02_started (opens the Rootway); at the end pip_02 (the compost pit by the Manor).
## Painting: there is one (pip-02-seedbeds) that is not shown. scene("pip_02.start") instead of turn(...) would open on it.

func run() -> void:
	mood("event-tense")
	if flag("pip_02_started"):
		await turn("pip_02.again")
		return
	await turn("pip_02.start")
	set_flag("pip_02_started")
	goal(text("pip_02.goal_stump"))

## Called in the Rootway when the third slime is in the basket.
func slimes_rescued() -> void:
	mood("event-warm")
	await turn("pip_02.rescued")
	complete("pip_02")
	give("seed-firepepper", 3)
	give("fertiliser", 2)
	goal(text("pip_02.goal_peppers"))
