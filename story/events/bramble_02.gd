extends StoryEvent
## bramble_02: Push Gently  (Bramble, heart 2)
## Starts: talking to Bramble in Winter.
## The player: pushes the ice crystals in the Frost Cavern onto their plates and opens the small chest.
## Scenes (story/text/<language>/bramble_02.json): .not_winter, .start with .way or .way_in_winter, .again, .found.
## Flags: bramble_02_started; frost_seeds (the chest is open, with or without the quest); at the end bramble_02.
## Painting: there is one (bramble-02-ice-blocks) that is not shown. scene("bramble_02.found") instead of turn(...) would open on it.

func run() -> void:
	if flag("bramble_02_started"):
		await turn("bramble_02.again")
		return
	if G.season() != "Winter":
		await turn("bramble_02.not_winter")
		return
	# From the first winter on (day 85) the cavern stays open for good.
	var way := "bramble_02.way" if G.s["day"] > 84 else "bramble_02.way_in_winter"
	await lines(Story.rows("bramble_02.start") + Story.rows(way))
	set_flag("bramble_02_started")
	goal(text("bramble_02.goal_cavern"))

## Opening the rimed chest in the Frost Cavern.
func seeds_found() -> void:
	mood("event-warm")
	set_flag("frost_seeds")
	give("seed-frostbloom", 5)
	if not going("bramble_02"):    # found without having been sent
		toast(text("bramble_02.note_seeds"), 2000)
		return
	await turn("bramble_02.found")
	complete("bramble_02")
	goal(text("bramble_02.goal_tea"))
