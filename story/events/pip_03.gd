extends StoryEvent
## pip_03: The Smoked Pepper Incident  (Pip, heart 3: from now on she can walk along)
## Starts: talking to Pip in Summer with a jar of Smoked Pepper Jam in the basket or the pantry.
## The player: offers Pip the jam, sleeps on it, gets the Honey Tart recipe from Saffron, bakes one and says sorry.
## Scenes (story/text/<language>/pip_03.json): .plan (a morning in Spring), .prank, .night (in bed), .others.<fairy> (what the
## others say), .saffron_knocks + .morning + .saffron (the next morning), .after and .after.2 (talking to Pip too early),
## .apology, .joins, .gifts.
## Flags: pip_03_planned; pip_03_pranked = the day of the prank; pip_03_chest (Saffron has been); at the end pip_03.

func run() -> void:
	mood("event-comic")
	if not flag("pip_03_pranked"):
		await _prank()
	elif not flag("pip_03_chest"):
		await scene("pip_03.after")      # the same day: no apology yet
	elif not G.has_dish("honey-tart"):
		await scene("pip_03.after.2")    # not empty-handed
	else:
		await _apology()

func _prank() -> void:
	if not G.has_dish("pepper-jam"):
		await Tale.small_talk("pip")
		return
	var pick := await choose(text("pip_03.ask_jam"), texts("pip_03.answers_jam"))
	if pick == 0:
		await Tale.small_talk("pip")
		return
	G.use_dish("pepper-jam")
	await scene("pip_03.prank")
	# Pip goes home unwell, and is off the farm for the rest of the day.
	set_flag("pip_03_pranked", int(G.s["day"]))
	goal(text("pip_03.goal_bed"))

func _apology() -> void:
	G.use_dish("honey-tart")
	await scene("pip_03.apology")
	await scene("pip_03.joins")
	# The one place the game says it outright: presents matter (the user's decision). From the next heart on the meter has to fill.
	await scene("pip_03.gifts")
	complete("pip_03")
	goal(text("pip_03.goal_along"))

## The morning after Pip's Firepepper seeds: Arabella decides what they are for. From then the menu names this event.
func plan() -> bool:
	return await decide("pip_03", "pip_02")

## Going to bed on the day of the prank.
func night() -> void:
	if num("pip_03_pranked") == int(G.s["day"]) and not flag("pip_03_chest") and once_per_day("pip_03_night"):
		await scene("pip_03.night")

## The morning after the prank: Saffron knocks.
func saffron_calls() -> void:
	var pranked := num("pip_03_pranked")
	if not pranked or int(G.s["day"]) <= pranked or flag("pip_03_chest"):
		return
	# One conversation; .morning holds two versions of Arabella's first line, one of them is picked.
	await lines(Story.rows("pip_03.saffron_knocks") + [Story.one("pip_03.morning")] + Story.rows("pip_03.saffron"))
	set_flag("pip_03_chest")
	recipe("honey-tart")
	# Enough for two tarts: Sunberries take 18 days, and she cannot be made to wait for a harvest to say sorry.
	give("honey", 2)
	give("sunberry", 2)
	goal(text("pip_03.goal_tart"))
