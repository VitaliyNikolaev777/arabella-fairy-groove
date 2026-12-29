extends StoryEvent
## Bramble 10, "Midwinter Bloom". Starts by talking to Bramble after 18:00 in winter with a full friendship meter; winter only.
##
## The player: walks with her to her yard and keeps the night watch over the one bud (long quiet game: vigil, eight rounds). It ends at
## half past eleven, and Bramble sees her home. Reward: 8 Midwinter Bloom seeds, and the snow orchard sends twice as many blooms.
## Scenes: bramble_10.call, bramble_10.start, bramble_10.vigil, bramble_10.report, bramble_10.vow, bramble_10.reward
## Flags: bramble_10, midwinter_bloom

func run():
	if G.SEASON_RULE.on and G.season() != "Winter":
		await lines(Story.rows("bramble_10.not_winter"))
		return
	if G.s["minutes"] < 18 * 60:
		await lines(Story.rows("bramble_10.too_early"))
		return

	hold()
	# She asks first, and they walk to her yard.
	mood("vigil")
	await scene("bramble_10.call")
	await go_to("bramble")
	await wait(0.4)
	await painting("bg-story-solstice-orchard")
	await scene("bramble_10.start")
	await painting("")

	await Games.vigil(8)
	await scene("bramble_10.vigil")

	await fade(true, 700)
	G.s["minutes"] = 23.5 * 60
	await fade(false, 500)
	sound("bloom-open")
	await painting("bg-story-solstice-orchard")
	await scene("bramble_10.report")
	await painting("")
	await Finale.vow("bramble", "bg-story-solstice-orchard")
	give("seed-midwinter-bloom", 8)
	set_flag("midwinter_bloom")
	await scene("bramble_10.reward")

	# Too late to walk back before she drops: Bramble sees her home.
	await fade(true, 500)
	await Finale.to_manor()
	await fade(false, 400)
	toast(text("bramble_10.note_home"), 4200)
	goal("")
	release()

## The brazier and the tea things stay in her yard for good.
func marks(place: String, layer: String) -> Array:
	if place != "bramble" or layer != "out" or not flag("bramble_10"):
		return []
	return [
		{"x": 4, "y": 9, "tex": "st-event-props-orchard-brazier-near", "size": 170},
		{"x": 6, "y": 9, "tex": "st-event-props-tea-set-steaming", "size": 110},
	]
