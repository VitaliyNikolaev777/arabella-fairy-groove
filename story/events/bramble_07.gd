extends StoryEvent
## Bramble 7, "Pollen Season". Starts by talking to Bramble (ill indoors at the Chalet) in spring; no full friendship meter is needed.
##
## The player: brings Vesper 2 Glowcaps and a Frost Lily (she is at Moss & Key on even days), then gives Bramble three doses, one a day.
## Once started it can be finished in any season. Reward: Pollen Remedy recipe, and Bramble walks the valley in spring too.
## Scenes: bramble_07.notyet, bramble_07.start, remind.bramble_07, bramble_07.herbs, bramble_07.vesper, bramble_07.day1, .day2, .day3,
##         bramble_07.dose-wait, bramble_07.end
## Flags: bramble_07_started, bramble_07_brewed, bramble_07_dose, bramble_07_last (day of the last dose), then bramble_07 and spring_veil

func run():
	if not flag("bramble_07_started"):
		if G.season() != "Spring":
			await scene("bramble_07.notyet")
			return
		mood("event-comic")
		await scene("bramble_07.start")
		set_flag("bramble_07_started")
		set_flag("bramble_07_dose", 0)
		goal(text("bramble_07.goal_herbs"))
		return
	if not flag("bramble_07_brewed"):
		await scene("remind.bramble_07")
		return
	if num("bramble_07_last") == int(G.s["day"]):
		await scene("bramble_07.dose-wait")
		return

	var dose := num("bramble_07_dose") + 1
	mood("event-comic")
	await scene("bramble_07.day%d" % dose)
	set_flag("bramble_07_dose", dose)
	set_flag("bramble_07_last", int(G.s["day"]))
	sound("drink")
	if dose < 3:
		goal(text("bramble_07.goal_next", {"n": dose}))
		return

	mood("event-tender")
	await painting("bg-story-sickroom")
	await scene("bramble_07.end")
	await painting("")
	complete("bramble_07")
	set_flag("spring_veil")
	recipe("remedy")
	await tell("bramble_07.done")
	goal("")

## Talking to Vesper while Bramble is ill. True if that is what the talk was about.
func ask_vesper() -> bool:
	if not going("bramble_07") or flag("bramble_07_brewed"):
		return false
	if have("glowcap") < 2 or have("frost-lily") < 1:
		await scene("bramble_07.herbs")
		toast(text("bramble_07.note_herbs", {"glowcaps": mini(2, have("glowcap")), "lily": mini(1, have("frost-lily"))}), 2400)
		return true
	give("glowcap", -2)
	give("frost-lily", -1)
	await scene("bramble_07.vesper")
	set_flag("bramble_07_brewed")
	sound("cook")
	goal(text("bramble_07.goal_doses"))
	return true
