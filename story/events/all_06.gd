extends StoryEvent
## Everyone, "The Long Table". On a morning with all four fairies at heart 6 or more, four notes come under the door.
##
## The player: on any winter day before 21:00, cooks at the hearth in the Manor and picks the Long Table dinner. Nothing has to be in the
## pantry: the evening is a gift. Reward: 4 more Health, and half a friendship meter with everyone.
## Scenes: all_06.notes, all_06.invite, all_06.table, all_06.after
## Flags: all_06_invited, then all_06

## On waking.
func morning():
	if flag("all_06_invited") or not G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] >= 6):
		return
	set_flag("all_06_invited")
	await scene("all_06.notes")
	goal(text("all_06.goal_cook"))

## Can the dinner be cooked now? Invited, winter, and not too late in the day.
func can_cook() -> bool:
	return bool(flag("all_06_invited")) and not flag("all_06") and G.season() == "Winter" and G.s["minutes"] < 21 * 60

## Cooked at the Manor hearth. True if the dinner was held.
func run():
	if not can_cook():
		return false
	hold()
	mood("event-warm")
	await scene("all_06.invite")
	mood("long-table")
	await fade(true, 500)
	clock_to(18)
	await fade(false, 500)
	await painting("bg-story-long-table")
	await scene("all_06.table")
	await painting("")
	await scene("all_06.after")
	set_flag("all_06")
	sound("jingle-heart")
	for f in G.FAIRIES:
		G.s["aff"][f] = mini(100, G.s["aff"][f] + 50)
	G.s["maxHp"] += 4
	G.s["hp"] = G.s["maxHp"]
	await tell("all_06.done")
	goal("")
	release()
	return true
