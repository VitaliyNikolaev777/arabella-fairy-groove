extends StoryEvent
## Ember 6, "Cinder Hunt". Starts by talking to Ember in autumn with a full friendship meter.
##
## The player: goes down the east stair of the Rootway to the ember vents, takes warm cores from cinder slimes and carries them to the
## iron cage by the stair before they go cold (sixty seconds each). With three in the cage, meets Ember at her forge.
## Reward: Heat Braziers keep the frost off everything within two tiles instead of one.
## Scenes: ember_06.start, remind.ember_06, ember_06.waiting, ember_06.vents, ember_06.cool, ember_06.not-here, ember_06.end, ember_06.reach
## Flags: ember_06_started, ember_06_cores (in the cage), ember_06_waited, core_cooled, then ember_06

## The warm cores in her bag: seconds each has left before it goes cold. Not saved: a core never outlives the trip.
var cores: Array = []

func run():
	if not flag("ember_06_started"):
		mood("event-warm")
		await scene("ember_06.start")
		set_flag("ember_06_started")
		set_flag("ember_06_cores", 0)
		goal(text("ember_06.goal_begin"))
		return
	if num("ember_06_cores") < 3:
		await scene("remind.ember_06")
		return
	# The cage goes on her bench: the errand ends at the forge, nowhere else.
	if not Hearts67.at_forge():
		await scene("ember_06.not-here")
		goal(text("ember_06.goal_forge"))
		return
	mood("event-warm")
	await scene("ember_06.end")
	await scene("ember_06.reach")
	complete("ember_06")
	await tell("ember_06.done")
	goal("")

## Coming into the vents for the first time during the errand.
func vents_entered():
	if not going("ember_06"):
		return
	mood("event-tense")
	# She came down alone: Ember went ahead and has been waiting by the cage.
	if G.s["party"] != "ember" and not flag("ember_06_waited"):
		set_flag("ember_06_waited")
		await scene("ember_06.waiting")
	await scene("ember_06.vents")

## A cinder slime has fallen: it leaves a core, as long as another is wanted.
func core_dropped():
	if not going("ember_06") or num("ember_06_cores") + cores.size() >= 3:
		return
	cores.append(60.0)
	sound("pickup")
	toast(text("ember_06.note_core"), 2600)

## Every running frame in the vents: the cores cool. Returns the line at the top of the screen.
func core_tick(dt: float) -> String:
	for i in range(cores.size() - 1, -1, -1):
		cores[i] -= dt
		if cores[i] <= 0:
			cores.remove_at(i)
			sound("wick-out")
			if not flag("core_cooled"):
				set_flag("core_cooled")
				scene("ember_06.cool")   # not awaited: this runs inside a frame
			else:
				toast(text("ember_06.note_cold"), 1800)
	var done := num("ember_06_cores")
	if done >= 3:
		return text("ember_06.goal_forge")
	var in_hand := text("ember_06.goal_none")
	if not cores.is_empty():
		in_hand = text("ember_06.goal_carrying", {"n": cores.size(), "seconds": ceili(cores.min())})
	return text("ember_06.goal_cores", {"n": done, "in_hand": in_hand})

## The iron cage by the stair. It stands there for the whole errand, cores in hand or not.
func core_cage():
	if cores.is_empty():
		toast(text("ember_06.goal_forge") if num("ember_06_cores") >= 3 else text("ember_06.note_cage", {"n": num("ember_06_cores")}), 2200)
		return
	set_flag("ember_06_cores", num("ember_06_cores") + cores.size())
	cores.clear()
	sound("part-fit")
	sound("lantern")
	toast(text("ember_06.note_full") if num("ember_06_cores") >= 3 else text("ember_06.note_in", {"n": num("ember_06_cores")}), 2200)
