extends StoryEvent
## lumi_03: Starlight Soup  (Lumi, heart 3: from now on she can walk along)
## Starts: the morning after Old Songs Arabella decides on it herself (.plan); then talking to Lumi in Autumn.
## The player: cooks Starlight Soup (2 Star Corn) and brings Lumi a bowl.
## Scenes (story/text/<language>/lumi_03.json): .plan (a morning), .no_soup, .porch.
## Flags: lumi_03_planned; at the end lumi_03.
## Painting: there is one (lumi-03-soup-pot) that is not shown. scene("lumi_03.porch") instead of turn(...) would open on it.

## The morning after Lumi read her own name off a wall and did not know it.
func plan() -> bool:
	if not await decide("lumi_03", "lumi_02"):
		return false
	if Hud.objective == "" and G.in_season("lumi"):
		goal(text("lumi_03.goal_soup"))
	return true

func run() -> void:
	mood("event-tender")
	if not G.has_dish("star-corn-soup"):
		await turn("lumi_03.no_soup")
		return
	G.use_dish("star-corn-soup")
	await turn("lumi_03.porch")
	complete("lumi_03")
