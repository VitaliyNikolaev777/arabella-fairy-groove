extends StoryEvent
## The first minutes of a new game: the sentence, the cottage, the letter, the valley; and the welcome sheet outside the door.
## The words: intro.json, letter.json (letter.intro), welcome.json. Called through Tale.intro() and Tale.welcome().

## Called with the screen dark, in the Manor.
func intro() -> void:
	mood("event-comic")
	# The sentencing, on its painting: what was done to her, before she wakes to it.
	await painting("bg-story-card-exile", 600)
	await scene("intro.council")
	await Hud.fade(true, 0.4)
	await painting("", 1)
	Hud.show_hud = true
	await Hud.fade(false, 0.5)

	# She takes in the room from the bed, and gets up for the letter.
	var room: Node = Stage.place if Stage.place and Stage.place.has_method("get_up") else null
	if room:
		room.open_eyes()
	await scene("intro.wake")
	if room:
		await room.get_up()
	await scene("letter.intro")

	# The first look out of the door, on the valley's painting.
	await painting("bg-story-card-farm", 600)
	await scene("intro.valley")
	await painting("", 500)
	await scene("intro.controls")
	set_flag("intro")
	goal(text("intro.goal"))

## The first step out of the Manor on the first day: one sheet that says what the game is, as plainly as it will ever be said.
func welcome() -> void:
	if flag("welcomed"):
		return
	set_flag("welcomed")
	await Hud.read("letter", texts("welcome.valley"))
