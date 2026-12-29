extends StoryEvent
## Lumi 10, "Keep the Lantern Lit". Starts by talking to Lumi after 20:00 in autumn with a full friendship meter.
##
## The player: carries the shared flame to the lantern in five yards (Pip, Ember, Lumi, Bramble, the shop), on any night or day after,
## then talks to Lumi again. Reward: no slime ever raids the farm at night again.
## Scenes: lumi_10.call, lumi_10.start, lumi_10.lit (a line for each lantern), lumi_10.ready, lumi_10.lanterns, lumi_10.journal, lumi_10.vow, lumi_10.reward
## Flags: lumi_10_started, lamp_pip, lamp_ember, lamp_lumi, lamp_bramble, lamp_shop, then lumi_10 and no_raids

const LAMPS := ["pip", "ember", "lumi", "bramble", "shop"]

func lit() -> int:
	return LAMPS.filter(func(p: String) -> bool: return bool(flag("lamp_" + p))).size()

func lamp_line() -> String:
	return text("lumi_10.goal_lamps", {"n": lit(), "all": LAMPS.size()})

func run():
	if not flag("lumi_10_started"):
		if G.s["minutes"] < 20 * 60:
			await lines(Story.rows("lumi_10.too_early"))
			return
		# A word where they stand before the picture, so that the scene does not begin from nothing.
		await scene("lumi_10.call")
		mood("harvest-moon")
		await painting("bg-story-harvest-moon")
		await scene("lumi_10.start")
		await painting("")
		set_flag("lumi_10_started")
		goal(lamp_line())
		return
	if lit() < LAMPS.size():
		await tell("lumi_10.not_yet", {"n": LAMPS.size() - lit()})
		goal(lamp_line())
		return

	hold()
	await scene("lumi_10.ready")
	mood("event-tender")
	await painting("bg-story-harvest-moon")
	await scene("lumi_10.lanterns")
	await scene("lumi_10.journal")
	await painting("")
	await Finale.vow("lumi", "bg-story-harvest-moon")
	set_flag("no_raids")
	await scene("lumi_10.reward")
	goal("")
	release()

func light_lamp(place: String):
	Finale.strike_pose("lantern", 1600)
	set_flag("lamp_" + place)
	sound("lantern-light")
	if lit() == LAMPS.size():
		sound("lantern-shared")
	# the writer's lines are in this order: the farm, Pip, Ember, Bramble, Lumi, the shop
	toast(Story.line_at("lumi_10.lit", {"pip": 1, "ember": 2, "bramble": 3, "lumi": 4, "shop": 5}[place])["text"], 3400)
	goal(lamp_line())

## The lantern in each of the five yards: dark, then lit, and after the event a gold and violet post for good.
func marks(place: String, layer: String) -> Array:
	if layer != "out" or not place in LAMPS:
		return []
	var at := {"x": 14 if place == "ember" else 12, "y": 9}
	# On the open forecourt, two squares right of the door and one row down: by the road it landed behind Pip's well, where nobody saw it.
	var house: Variant = Defs.PLACES[place]["out"].get("house")
	if house:
		at = {"x": house["door"][0] + 2, "y": house["door"][1] + 1, "wide": true}
	if flag("lumi_10"):
		return [at.merged({"tex": "st-event-props-lantern-post-violet-gold", "size": 190})]
	if not going("lumi_10"):
		return []
	if flag("lamp_" + place):
		return [at.merged({"tex": "st-farm-objects-2-shared-lantern-lit", "size": 150})]
	return [at.merged({"tex": "st-farm-objects-2-shared-lantern-dark", "size": 150, "label": "Light the lantern from the shared flame", "run": light_lamp.bind(place)})]
