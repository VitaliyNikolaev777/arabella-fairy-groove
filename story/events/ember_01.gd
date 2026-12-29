extends StoryEvent
## ember_01: Say Please  (Ember, heart 1)
## Starts: talking to Ember after rattling the locked workbench by the road (flag workbench_seen).
## The player: finds the one answer that works.
## Scenes (story/text/<language>/ember_01.json): .latched (before the bench was tried), .start, .answers, .no_1 .no_2 .no_3 (what
## Ember says to the wrong ones), .please; need.workbench at the locked bench.
## Flags: workbench_seen; at the end ember_01 (the workbench is open).
## Painting: there is one (ember-01-pump-yard) that is not shown. scene("ember_01.start") instead of turn(...) would open on it.

const PLEASE := 3    # the row of the answer that works

func run() -> void:
	if not flag("workbench_seen"):
		await turn("ember_01.latched")
		return
	await turn("ember_01.start")
	while true:
		var pick := await choose(text("ember_01.question"), texts("ember_01.answers"))
		if pick == PLEASE:
			break
		await turn("ember_01.no_%d" % (pick + 1))
	await turn("ember_01.please")
	complete("ember_01")
	give("lever-pump")
	give("pipe", 6)
	goal(text("ember_01.goal_pump"))

## Trying the workbench. True when it is open.
func try_workbench() -> bool:
	if flag("ember_01"):
		return true
	await turn("need.workbench")
	set_flag("workbench_seen")
	# While Pip's thistles are not all moved, they stay the goal on the screen.
	if not (going("pip_01") and num("thistles_planted") < 3):
		goal(text("ember_01.goal_ask"))
	return false
