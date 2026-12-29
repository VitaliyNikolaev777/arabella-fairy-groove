extends StoryEvent
## Pip 8, "Ditch-born". Starts by itself on a spring morning, at least a day after Windmill Day (no full meter needed): Pip does not come.
##
## The player: is told on the farm in the morning, finds Pip's yard empty, asks Barnaby at Moss & Key, then goes down the Rootway
## past the Blightcap's hollow, alone, to the deep hollow where Pip sits. Reward: the weed almanac.
## Scenes: pip_08.morning (farm), pip_08.gone and pip_08.missing (her yard), pip_08.start (Barnaby), pip_08.descent, pip_08.hollow, pip_08.end
## Flags: pip_08_morning, pip_08_noticed, pip_08_started, pip_08_seen, then pip_08 and almanac

## Is this the time for it? Seven hearts, spring, and at least the day after Windmill Day.
func due() -> bool:
	return G.s["hearts"]["pip"] == 7 and G.event_ready("pip")

## On waking: said once on the farm, so that her being gone is noticed without walking to her yard by chance.
func morning():
	if not due() or flag("pip_08_started") or flag("pip_08_noticed") or flag("pip_08_morning"):
		return
	set_flag("pip_08_morning")
	mood("event-sad")
	await scene("pip_08.morning")
	goal(text("pip_08.goal_look"))

## In her yard: she is not where she should be.
func run():
	if going("pip_08"):
		await lines([Story.line_at("pip_08.gone", 1)])
		return
	# The place is described, and then Arabella says aloud that Pip is missing and where to ask.
	hold()
	mood("event-sad")
	await lines([Story.line_at("pip_08.gone", 0)])
	if not flag("pip_08_noticed"):
		await scene("pip_08.missing")
	set_flag("pip_08_noticed")
	release()
	goal(text("pip_08.goal_ask"))

## Arriving at Moss & Key that day: Barnaby has seen which way she went. True if this happened.
func barnaby_saw_her() -> bool:
	if not due() or flag("pip_08_started"):
		return false
	hold()
	mood("event-sad")
	await scene("pip_08.start")
	set_flag("pip_08_started")
	if G.s["party"] == "pip":
		G.s["party"] = ""
	goal(text("pip_08.goal_find"))
	release()
	return true

## Going down past the Blightcap's hollow.
func descent():
	if going("pip_08") and not flag("pip_08_seen"):
		set_flag("pip_08_seen")
		mood("event-sad")
		await scene("pip_08.descent")

## Talking to Pip at the bottom. The answer "leave" takes them both up into the daylight.
func hollow_talk() -> String:
	hold()
	mood("event-sad")
	await painting("bg-story-deep-hollow")
	await scene("pip_08.hollow")
	# Arabella carries her up.
	mood("event-tender")
	await painting("bg-story-deep-hollow", 400, [["st-arabella-story-carry", 0.5, false, true]])
	await tell("pip_08.carried")
	await fade(true, 700)
	await painting("", 1)
	mood("event-tender")
	await fade(false, 500)
	await scene("pip_08.end")

	complete("pip_08")
	set_flag("almanac")
	await tell("pip_08.done")
	goal("")
	release()
	return "leave"
