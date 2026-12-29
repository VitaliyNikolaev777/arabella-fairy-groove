extends StoryEvent
## bramble_01: Refreshingly Honest  (Bramble, heart 1)
## Starts: on the farm in the first frost (from Autumn 22), when Arabella walks out and Bramble is there, or by talking to her.
## The player: listens, and gets something to sow that does not mind the cold.
## Scenes (story/text/<language>/bramble_01.json): .start.
## Flags: at the end bramble_01.
## Painting: there is one (bramble-01-cold-doorstep) that is not shown. scene("bramble_01.start") instead of turn(...) would open on it.

func run() -> void:
	await turn("bramble_01.start")
	complete("bramble_01")
	give("seed-frost-carrot", 6)
	goal(text("bramble_01.goal_carrots"))
