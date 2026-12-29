extends StoryEvent
## Pip 6, "Greenhouse for Two". Starts by talking to Pip in autumn (no full friendship meter is needed, only Pip 5).
##
## The player: builds 4 Clay Pots, a Timber Frame and 6 Glass Panes at Ember's workbench, comes back to Pip, and finds the one
## sunny spot for the frame (small game: sun_grid). Reward: the glasshouse by the pond, whose beds ignore season and frost.
## Scenes: pip_06.start, remind.pip_06, pip_06.place, pip_06.seed, pip_06.end
## Flags: pip_06_started, then pip_06 and cold_frame (the glasshouse stands)

func run():
	if not flag("pip_06_started"):
		mood("event-warm")
		await scene("pip_06.start")
		set_flag("pip_06_started")
		goal(text("pip_06.goal_build"))
		return

	if have("clay-pot") < 4 or have("timber-frame") < 1 or have("glass-pane") < 6:
		await scene("remind.pip_06")
		toast(text("pip_06.note_parts", {"pots": mini(4, have("clay-pot")), "frame": mini(1, have("timber-frame")), "panes": mini(6, have("glass-pane"))}), 2600)
		return

	await scene("pip_06.place")
	if not await play_until_won("pip_06", Games.sun_grid):
		return
	give("clay-pot", -4)
	give("timber-frame", -1)
	give("glass-pane", -6)

	mood("event-warm")
	await painting("bg-story-potting-bench", 450, [["ch-pip-front-1", 0.36], ["st-arabella-story-arms-crossed", 0.62]])
	await scene("pip_06.seed")
	await scene("pip_06.end")
	await painting("")

	complete("pip_06")
	set_flag("cold_frame")
	# if they are standing on the farm, the glasshouse appears at once
	if Stage.is_active("Farm") and Stage.can("draw_frame"):
		Stage.place.draw_frame()
	await tell("pip_06.done")
	goal("")
