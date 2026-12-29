extends StoryEvent
## ember_04: Dinner Is Not Optional  (Ember, heart 4)
## Starts: the morning after The Lost Blueprint Arabella makes up her mind to look in on Ember (.plan). From then on talking to Ember
## starts it, with no meter to fill and in any season. Until it is over Ember stays in her workshop (People.ember_overworking).
## The player: cooks Spiced Stew (1 Firepepper, 1 Golden Glow Turnip, 1 Copper Onion) and brings it before the forge bell at 18:00.
## Ember's greenhouse in the forge yard gives two peppers and two onions a day.
## Scenes (story/text/<language>/ember_04.json): .plan (a morning), .others.<fairy> (what the others say about it), .lead and .start, .learned, .greenhouse (asked again: a handful of each), .late
## (after 18:00), .end, .shared; remind.ember_04; look.ember.greenhouse and ember.greenhouse.daily at the glass itself.
## Flags: ember_04_planned; ember_04_started; at the end ember_04 and greenhouse_shared (the glass is hers to pick from for good).

func run() -> void:
	if not flag("ember_04_started"):
		mood("event-tense")
		await scene("ember_04.lead")
		await scene("ember_04.start")
		set_flag("ember_04_started")
		recipe("spiced-stew")
		await scene("ember_04.learned")
		goal(text("ember_04.goal_stew"))
		return
	if not G.has_dish("spiced-stew"):
		if once_per_day("ember_greenhouse"):
			await scene("ember_04.greenhouse")
			_pick()
		else:
			await scene("remind.ember_04")
		return
	if G.s["minutes"] >= 18 * 60:
		await scene("ember_04.late")
		return
	G.use_dish("spiced-stew")
	mood("event-warm")
	await scene("ember_04.end")
	complete("ember_04")
	set_flag("greenhouse_shared")
	goal("")
	await scene("ember_04.shared")

## The morning after the blueprint: Ember is not about, and Arabella does not like it.
func plan() -> bool:
	if not await decide("ember_04", "ember_03"):
		return false
	if G.s["party"] == "ember":   # she went back to her forge in the night
		G.s["party"] = ""
	goal(text("ember_04.goal_check"))
	return true

## The glass frames in the forge yard. Open to Arabella while the stew is owed, and for good once Ember has shared them.
func greenhouse() -> void:
	if not flag("greenhouse_shared") and not going("ember_04"):
		await turn("look.ember.greenhouse")
		return
	if not once_per_day("ember_greenhouse"):
		toast(text("ember_04.note_counted"), 1800)
		return
	sound("plant")
	_pick()
	if Shop.ember_here():    # she counts them aloud only when she is there to count
		await turn("ember.greenhouse.daily")

func _pick() -> void:
	give("firepepper", 2)
	give("copper-onion", 2)
	toast(text("ember_04.note_picked"), 2200)
