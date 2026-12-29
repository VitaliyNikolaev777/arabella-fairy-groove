extends StoryEvent
## Pip 10, "Shy Flower". Starts by talking to Pip in spring with a full friendship meter. Nothing to bring.
##
## The player: sees the shy seed bloom on the Manor windowsill, sows the shared field with Pip (long calm game: sow_field, 40 seeds)
## and hears its name. It ends in Pip's yard. Reward: the shared field, 150 Dew every fourth morning, and seeds.
## Scenes: pip_10.start, pip_10.rows, pip_10.name, pip_10.vow, pip_10.reward
## Flags: pip_10, shared_field

func run():
	hold()
	# It opens on the Manor windowsill, wherever Pip was asked; and it ends in her yard, by the field they sowed.
	mood("event-tender")
	await painting("bg-story-the-sill", 500)
	await scene("pip_10.start")
	await painting("")

	await fade(true, 500)
	clock_to(10)
	await fade(false, 400)
	mood("vigil")
	await Games.sow_field(40, func(sown: int) -> String: return "half" if sown == 20 else "")
	await scene("pip_10.rows")

	await painting("bg-story-new-field", 450, [["st-arabella-story-plant", 0.42], ["ch-pip-right-crouch", 0.62, true]])
	await scene("pip_10.name")
	await painting("")

	await Finale.vow("pip", "bg-story-new-field")
	set_flag("shared_field")
	give("seed-golden-glow-turnip", 6)
	give("seed-arabellas-scowl", 6)
	await scene("pip_10.reward")
	goal("")
	await go_to("pip")
	release()

## The new field at the foot of her yard, with its brass nameplate, there for good.
func marks(place: String, layer: String) -> Array:
	if place != "pip" or layer != "out" or not flag("pip_10"):
		return []
	return [
		{"x": 4, "y": 10, "tex": "st-event-props-new-field-row-budding", "size": 170},
		{"x": 6, "y": 10, "tex": "st-event-props-new-field-row-budding", "size": 170},
		{"x": 8, "y": 10, "tex": "st-event-props-nameplate-brass", "size": 110},
	]
