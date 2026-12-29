extends StoryEvent
## Ember 10, "Co-Inventor". Starts by talking to Ember in summer with a full friendship meter.
##
## The player: opens the valley valve in Pip's, Bramble's and Lumi's yards, talks to Ember again, and heaves up the giant turnip with
## her at the Manor. Reward: every bed on the farm is wet every morning, and 12 turnips.
## Scenes: ember_10.start, ember_10.valve (a line for each wheel), ember_10.valves, ember_10.turnip, ember_10.vow, ember_10.reward
## Flags: ember_10_started, valve_pip, valve_bramble, valve_lumi, then ember_10 and valley_water

const VALVES := ["pip", "bramble", "lumi"]

func still_shut() -> int:
	return VALVES.filter(func(f: String) -> bool: return not flag("valve_" + f)).size()

func valve_line() -> String:
	var each := VALVES.map(func(f: String) -> String: return text("ember_10.valve_" + f) + (text("ember_10.valve_open") if flag("valve_" + f) else ""))
	return text("ember_10.goal_valves", {"valves": ", ".join(each)})

func run():
	if not flag("ember_10_started"):
		mood("event-warm")
		await scene("ember_10.start")
		set_flag("ember_10_started")
		goal(valve_line())
		return
	if still_shut() > 0:
		await tell("ember_10.not_yet", {"n": still_shut()})
		goal(valve_line())
		return

	hold()
	mood("event-warm")
	await painting("bg-story-valley-waterwork")
	await scene("ember_10.valves")
	await painting("")

	# "Back at Turnip Manor": they really go there, and the turnip they heave up is on the screen.
	await fade(true, 500)
	clock_to(15)
	await Finale.to_manor()
	await fade(false, 400)
	mood("event-comic")
	var put_down: Callable = await Hud.hold("root-giant-turnip", 460)
	await scene("ember_10.turnip")
	put_down.call()

	await Finale.vow("ember", "bg-story-valley-waterwork")
	set_flag("valley_water")
	give("golden-glow-turnip", 12)
	await scene("ember_10.reward")
	goal("")
	release()

func open_valve(place: String):
	set_flag("valve_" + place)
	sound("valve")
	sound("canal-fill", 0.7)
	toast(Story.line_at("ember_10.valve", ["pip", "bramble", "lumi"].find(place))["text"], 3600)
	goal(valve_line())

## The iron wheel in each of the three yards.
func marks(place: String, layer: String) -> Array:
	if layer != "out" or not going("ember_10") or not place in VALVES:
		return []
	if flag("valve_" + place):
		return [{"x": 2, "y": 9, "tex": "st-farm-objects-2-valley-valve-open", "size": 150}]
	return [{"x": 2, "y": 9, "tex": "st-farm-objects-2-valley-valve-shut", "size": 150, "label": "Open the valley valve", "run": open_valve.bind(place)}]
