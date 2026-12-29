extends StoryEvent
## ember_03: The Lost Blueprint  (Ember, heart 3: from now on she can walk along)
## Starts: talking to Ember in Summer.
## The player: crosses the Sunken Grotto with its sluice wheels and finds the brass tube.
## Scenes (story/text/<language>/ember_03.json): .start, .again (asked a second time), .found.
## Flags: ember_03_started (opens the Grotto); at the end ember_03 and has_blueprint. Ember joins at once if nobody else walks along.
## Painting: there is one (ember-03-cistern-shelf) that is not shown. scene("ember_03.found") instead of turn(...) would open on it.

func run() -> void:
	mood("event-sad")
	if flag("ember_03_started"):
		await turn("ember_03.again")
		return
	await turn("ember_03.start")
	set_flag("ember_03_started")
	goal(text("ember_03.goal_grotto"))

## Opening the brass tube in the Grotto.
func blueprint_found() -> void:
	mood("event-warm")
	await turn("ember_03.found")
	complete("ember_03")
	set_flag("has_blueprint")
	if G.s["party"] == "":
		G.s["party"] = "ember"
