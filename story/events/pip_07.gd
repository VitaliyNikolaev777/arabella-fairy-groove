extends StoryEvent
## Pip 7, "Windmill Day". Starts in spring by talking to Pip before 11:00, and all of it must be done that same day.
##
## The player: sows Pip's six seed pots on the Clover Steps in her yard, starts the old windmill, and brings in the six crops.
## Reward: 3 Flour, 3 Star Corn, 3 Pearl Peas, the mill restored, and 2 Flour every seventh day.
## Scenes: pip_07.early (asked too late), pip_07.start, remind.pip_07, pip_07.midday, pip_07.sunset, pip_07.picnic
## Flags: pip_07_started, pip_07_day (the day it was begun), pip_07_sown, pip_07_mill, pip_07_cut, then pip_07 and windmill_restored

func run():
	if today():
		await scene("remind.pip_07")
		return
	if G.s["minutes"] >= 11 * 60:
		await scene("pip_07.early")
		goal(text("pip_07.goal_early"))
		return

	# Saffron speaks first, and she lives in the village: she walks up with her empty flour bin before a word is said.
	hold()
	var saffron_leaves: Callable = await Stage.caller("saffron")
	mood("event-comic")
	await scene("pip_07.start")
	await saffron_leaves.call()
	release()

	set_flag("pip_07_started")
	set_flag("pip_07_day", int(G.s["day"]))
	set_flag("pip_07_sown", 0)
	set_flag("pip_07_mill", 0)
	set_flag("pip_07_cut", 0)
	goal(text("pip_07.goal_begin"))
	# Nothing of this is grown on her own farm: the pots, the mill and the harvest are in Pip's yard, so that is where the scene leaves her.
	await go_to("pip")

## Is Windmill Day going on right now? A day that ran out has to be begun again.
func today() -> bool:
	return going("pip_07") and num("pip_07_day") == int(G.s["day"])

## A seed pot: sown one by one, twelve minutes each.
func sow_step():
	var n := num("pip_07_sown") + 1
	set_flag("pip_07_sown", n)
	sound("plant")
	G.s["minutes"] += 12
	if n < 6:
		goal(text("pip_07.goal_sow", {"n": n}))
	else:
		goal(text("pip_07.goal_mill"))

## The mill turns, the water comes, and it is half past twelve.
func start_mill():
	hold()
	set_flag("pip_07_mill")
	sound("pump-windmill")
	sound("canal-fill", 0.6)
	await fade(true, 400)
	clock_to(12.5)
	await fade(false, 400)
	mood("event-warm")
	await scene("pip_07.midday")
	goal(text("pip_07.goal_grown"))
	release()

## One step of the harvest, a quarter of an hour each; the last one brings the sunset.
func cut_step():
	var n := num("pip_07_cut") + 1
	set_flag("pip_07_cut", n)
	sound("harvest")
	G.s["minutes"] += 15
	goal(text("pip_07.goal_harvest", {"n": n}))
	if n < 6:
		return
	hold()
	await sunset()
	release()

func sunset():
	await fade(true, 500)
	clock_to(18.5)
	await fade(false, 500)
	mood("event-warm")
	var saffron_leaves: Callable = await Stage.caller("saffron")
	await scene("pip_07.sunset")
	await saffron_leaves.call()

	mood("event-tender")
	await painting("bg-story-picnic-sunset")
	await scene("pip_07.picnic")
	await painting("")

	complete("pip_07")
	set_flag("windmill_restored")
	give("flour", 3)
	give("star-corn", 3)
	give("pearl-peas", 3)
	await tell("pip_07.done")
	goal("")

## What stands in Pip's yard: the six pots (then the crop), and the old mill, which is there every day, a ruin until this event.
func marks(place: String, layer: String) -> Array:
	if place != "pip" or layer != "out":
		return []
	var out: Array = []
	var sown := num("pip_07_sown")
	var milled := bool(flag("pip_07_mill"))
	if today():
		for i in 6:
			var x: int = [1, 3, 5, 9, 11, 13][i]
			if not milled:
				if i < sown:
					out.append({"x": x, "y": 9, "tex": "st-growth-b-star-corn-sprout"})
				else:
					out.append({"x": x, "y": 9, "tex": "st-minigame-seed-pot", "size": 90, "label": "Sow this step", "run": sow_step})
			elif i >= num("pip_07_cut"):
				out.append({"x": x, "y": 9, "tex": "plant-star-corn" if i % 2 else "plant-pearl-peas", "size": 150, "label": "Bring in the crop", "run": cut_step})

	# The mill itself is what she starts: there used to be a small pump beside it that nobody found.
	var mill := {"x": 13, "y": 3, "size": 380, "tex": "st-pip-yard-windmill-restored" if flag("windmill_restored") else "st-pip-yard-windmill-derelict"}
	if today() and not milled:
		if sown >= 6:
			mill["label"] = "Start the old windmill"
			mill["run"] = start_mill
		else:
			mill["label"] = "Look at the old windmill"
			mill["run"] = func(): toast(text("pip_07.note_not_sown", {"n": num("pip_07_sown")}), 3000)
	out.append(mill)
	return out
