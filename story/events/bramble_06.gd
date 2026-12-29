extends StoryEvent
## Bramble 6, "Snow Orchard". Starts by talking to Bramble in winter with a full friendship meter; winter only, even once started.
##
## The player: walks with her to her yard and lays out the plot (small game: orchard): six Frostblooms and three braziers, every tender
## bed warm and no tree scorched. Can be put off and tried again. Reward: 3 Frostblooms, and 3 more every third winter morning.
## Scenes: remind.bramble_06 (out of season), bramble_06.call, bramble_06.start, bramble_06.wrong (lines), bramble_06.end
## Flags: bramble_06_started, then bramble_06 and snow_orchard

func run():
	if G.season() != "Winter":
		await scene("remind.bramble_06")
		toast(text("bramble_06.note_winter"), 2200)
		return
	if not flag("bramble_06_started"):
		# She asks first, and they walk to her orchard; only there does she explain the plot.
		mood("event-warm")
		await scene("bramble_06.call")
		hold()
		await go_to("bramble")
		await wait(0.4)
		release()
		await scene("bramble_06.start")
		set_flag("bramble_06_started")

	mood("minigame")
	if not await Games.orchard(wrong):
		goal(text("bramble_06.goal_waiting"))
		return
	await verdict("bramble_06", true)
	mood("event-tender")
	await painting("bg-story-snow-orchard")
	await scene("bramble_06.end")
	await painting("")
	complete("bramble_06")
	set_flag("snow_orchard")
	give("frostbloom", 3)
	await tell("bramble_06.done")
	goal("")

## What she says over the plot when "done" is pressed too early. `why`: short (pieces missing), cold (a bed) or scorched (a tree).
func wrong(why: String):
	match why:
		"short":
			toast(text("bramble_06.wrong_short"), 2400)
		"cold":
			toast(text("bramble_06.wrong_cold"), 2400)
		_:
			toast(text("bramble_06.wrong_scorched", {"line": Story.one("bramble_06.wrong")["text"]}), 2400)
	sound("ui-error")
