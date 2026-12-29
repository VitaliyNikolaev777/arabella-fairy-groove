extends StoryEvent
## Everyone, "The Summons". By itself on waking at the Manor with all four fairies at heart 9 or more: Nerine hands over the Council's summons.
##
## The player: reads it. From here on the gate under the keep answers (Finale.gate_answers).
## Scenes: all_09.summons
## Flags: all_09

func morning():
	if not flag("all_09") and G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] >= 9):
		await run()

func run():
	set_flag("all_09")
	mood("event-sad")
	await painting("bg-story-summons")
	await scene("all_09.summons")
	await painting("")
	goal(text("all_09.goal_gate"))
