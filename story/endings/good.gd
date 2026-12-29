extends StoryEvent
## The good ending: the Empress Shadow is down and all four fairies are at ten hearts. She takes her own hand.
## Scenes: finale.reach, finale.two, ending.good, ending.good.letter, (credits), ending.after, ending.good.groove
## Flags: ending_good, cleared, groove. Then the valley is still there: play on.

func run():
	# her hand held out, and the two of them
	sound("empress-kneel")
	mood("reach")
	await painting("bg-story-reach", 500)
	await scene("finale.reach")
	await painting("bg-story-two-arabellas", 700)
	await scene("finale.two")

	# from here on the pictures show her true form
	sound("true-form")
	mood("ending-good")
	Hud.set("true_form", true)
	await painting("bg-story-good", 900)
	await scene("ending.good")
	await scene("ending.good.letter")
	set_flag("ending_good")
	set_flag("cleared")
	await Finale.credits()
	await Finale.end_card()
	await painting("")

	# after the credits: the farm, and the groove
	mood("farm-spring")
	await painting("bg-story-true-form-on-the-farm", 700)
	await scene("ending.after")
	mood("the-groove")
	await painting("bg-story-the-groove", 700)
	await scene("ending.good.groove")
	set_flag("groove")
	Hud.set("true_form", false)
	await painting("")
	await tell("ending.good.done")
