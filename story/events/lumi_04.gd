extends StoryEvent
## lumi_04: Fireflies over the Rows  (Lumi, heart 4)
## Starts: talking to Lumi in Summer in the field after dark, once her meter is full.
## The player: leads five fireflies to the jars by Lumi. They follow freshly watered rows, and they follow Arabella.
## Scenes (story/text/<language>/lumi_04.json): .start, .again (while they are out), .jars, .sky (on the painting of the night sky),
## .end, .reward; remind.lumi_04 when she is asked anywhere but in the field.
## Flags: lumi_04_running while they are out; at the end lumi_04 and star_lanterns (nothing comes out of the dark onto the field).

var _field: Node    # the farm the fireflies are out on

func run() -> void:
	# Only while they really are out: if Arabella walked off the farm half way, it begins again.
	if flag("lumi_04_running") and is_instance_valid(_field) and _field == Stage.place:
		await scene("lumi_04.again")
		return
	if not Stage.can("fireflies"):
		await scene("remind.lumi_04")
		return
	mood("event-warm")
	await scene("lumi_04.start")
	set_flag("lumi_04_running")
	goal(text("lumi_04.goal_jars"))
	_field = Stage.place
	await Hearts.her_field(Stage.fireflies)    # goes on when every jar is full
	set_flag("lumi_04_running", 0)
	await scene("lumi_04.jars")
	mood("event-sad")
	await painting("bg-story-night-sky")
	await scene("lumi_04.sky")
	await painting("")
	mood("event-warm")
	await scene("lumi_04.end")
	complete("lumi_04")
	set_flag("star_lanterns")
	await scene("lumi_04.reward")
	goal("")
