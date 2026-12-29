extends StoryEvent
## pip_01: A Weed by Any Other Name  (Pip, heart 1)
## Starts: the first time Arabella talks to Pip.
## The player: digs up three thistles with the Hoe, plants them along the edge of the field, and tells Pip.
## Scenes (story/text/<language>/pip_01.json): .start, .count (not yet three), .done.
## Flags: pip_01_started; reads thistles_planted (counted by the farm); at the end shy_seed (the pot on the windowsill) and pip_01.
## Painting: there is one (pip-01-thistle-hedge) that is not shown. scene("pip_01.start") instead of turn(...) would open on it.

func run() -> void:
	var planted := num("thistles_planted")
	if not flag("pip_01_started"):
		await turn("pip_01.start")
		set_flag("pip_01_started")
		show_goal(planted)
	elif planted < 3:
		await tell("pip_01.count", {"n": planted})
	else:
		await turn("pip_01.done")
		complete("pip_01")
		give("seed-golden-glow-turnip", 6)
		give("seed-sunberry", 4)
		set_flag("shy_seed")
		goal(text("pip_01.goal_farm"))

## The line at the top right while the thistles are being moved. The farm calls it each time one goes into the ground.
func show_goal(planted: int) -> void:
	if going("pip_01"):
		goal(text("pip_01.goal_tell") if planted >= 3 else text("pip_01.goal_replant", {"n": planted}))
