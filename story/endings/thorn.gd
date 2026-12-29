extends StoryEvent
## The Thorn ending: at the gate, with nobody above four hearts, the Shadow offers its hand and she takes it.
## The story is told, and then the morning is given back: everything is as it was before she took the hand, and she wakes on the farm.
## Scenes: ending.thorn, (short credits), ending.thorn.back
## Flags: thorn_seen (the only thing that stays)

func run():
	var before: Dictionary = G.s.duplicate(true)
	mood("ending-thorn")
	await painting("bg-story-thorn", 900)
	await scene("ending.thorn")
	await Finale.credits(true)
	mood("thorn")
	await painting("bg-story-empty-sill", 900)
	G.s = before
	set_flag("thorn_seen")
	await scene("ending.thorn.back")
	await painting("")
	await fade(true, 350)
	await Stage.main.goto_farm()
