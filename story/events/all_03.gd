extends StoryEvent
## all_03: The First Harvest Fair.
## Starts: by itself, the first time Arabella walks up to Moss & Key before 18:00 with all four neighbours at heart 3.
## The player: listens. Everything sold that day fetches half as much again.
## Scenes (story/text/<language>/all_03.json): .fair, .prices.  Sets: all_03, and seen.fair (the day the prices are good).

func run() -> void:
	if flag("all_03") or G.s["minutes"] >= 18 * 60:
		return
	for f in G.FAIRIES:
		if G.s["hearts"][f] < 3:
			return
	set_flag("all_03")
	mood("fair")
	await painting("bg-story-fair")
	await scene("all_03.fair")
	await painting("")
	G.s["seen"]["fair"] = int(G.s["day"])
	await scene("all_03.prices")
