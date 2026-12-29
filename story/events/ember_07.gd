extends StoryEvent
## Ember 7, "Gear-Fairy No. 1". Starts by talking to Ember in spring with a full friendship meter.
##
## The player: builds the little machine at Ember's bench in three sittings on three different days: casts the gears (timing),
## winds the mainspring (hold_release), tunes the wings (pitch), and names it. Reward: Sprocket, who waters and harvests every morning.
## Scenes: ember_07.walk (when asked away from the forge; one version for each sitting), ember_07.start, ember_07.day1, .day2, .day3,
##         remind.ember_07, ember_07.name, ember_07.pilot, ember_07.end
## Flags: ember_07_started, ember_07_step (sittings done), ember_07_last (day of the last one), then ember_07 and sprocket

const BENCH := "bg-story-ember-04-forge-kitchen"

func run():
	# The building is done at her bench. Asked anywhere else (the farm, mostly), they walk up to the forge first,
	# and the sitting plays there, on its painting.
	var enough_today := bool(flag("ember_07_started")) and num("ember_07_last") == int(G.s["day"])
	var away: bool = not Hearts67.at_forge() and not enough_today
	if away:
		await fade(true, 400)
		await painting(BENCH, 1)
		await fade(false, 400)
		set_flag("said_ember_07.walk", num("ember_07_step"))   # the three versions are one for each sitting, in order
		await turn("ember_07.walk")
	await at_the_bench()
	if away:
		await fade(true, 300)
		await painting("", 1)
		await fade(false, 400)

func at_the_bench():
	if not flag("ember_07_started"):
		mood("event-warm")
		await scene("ember_07.start")
		set_flag("ember_07_started")
	elif num("ember_07_last") == int(G.s["day"]):
		await scene("remind.ember_07")
		toast(text("ember_07.note_tomorrow"), 2200)
		return

	# the sitting for today
	var step := num("ember_07_step")
	var part: String = ["cast", "spring", "wings"][step]
	var play: Callable = [cast_the_gears, wind_the_spring, Games.pitch][step]
	if not await play_until_won("ember_07." + part, play):
		goal(text("ember_07.goal_unfinished"))
		return
	mood("event-warm")
	await scene("ember_07.day%d" % (step + 1))
	set_flag("ember_07_step", step + 1)
	set_flag("ember_07_last", int(G.s["day"]))
	if step < 2:
		goal(text("ember_07.goal_tomorrow"))
		return
	await naming()

func cast_the_gears() -> bool:
	return await Games.timing({"title": text("ember_07.cast_title"), "how": text("ember_07.cast_how"), "need": 3, "tries": 6, "icon": "st-minigame-gear"})

func wind_the_spring() -> bool:
	return await Games.hold_release({"title": text("ember_07.spring_title"), "how": text("ember_07.spring_how"), "art": ["st-minigame-2-spring-slack", "st-minigame-2-spring-wound", "st-minigame-2-spring-overwound"]})

## The third sitting ends with its name; the little machine itself is in the picture.
func naming():
	var had_picture: bool = Hud.painting()
	await painting(BENCH, 350, [["st-sprocket-hover", 0.5]])
	mood("event-comic")
	await scene("ember_07.name")
	await scene("ember_07.pilot")
	await painting(BENCH, 250, [["st-sprocket-wave", 0.5]])
	mood("event-warm")
	await scene("ember_07.end")
	if not had_picture:
		await painting("", 350)
	complete("ember_07")
	set_flag("sprocket")
	await tell("ember_07.done")
	goal("")
