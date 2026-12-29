extends StoryEvent
## The other ending: the Empress Shadow is down, but not every friendship is whole. The Shadow draws back, and she stays "for the turnips".
## Scenes: finale.retreat, ending.tsundere, (credits)
## Flags: ending_tsundere, cleared, and solo_shadow when nobody was at ten hearts. The gate can be faced again.

func run():
	mood("event-sad")
	await painting("bg-story-retreat", 600)
	await scene("finale.retreat")
	mood("ending-tsundere")
	await painting("bg-story-tsundere", 900)
	await scene("ending.tsundere")
	if G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] < 10):
		set_flag("solo_shadow")
	set_flag("ending_tsundere")
	set_flag("cleared")
	await Finale.credits()
	await Finale.end_card()
	await painting("")
	await tell("ending.tsundere.done")
