extends StoryEvent
## ember_02: Two Millimetres  (Ember, heart 2)
## Starts: talking to Ember on the farm once a canal has been dug.
## The player: sets the valve, the nozzle and the gasket so that the gauge holds in the green.
## Scenes (story/text/<language>/ember_02.json): .start, .read (what Arabella mutters before each part: the hint), .tuned, .end,
## .reward. For each part <valve|nozzle|gasket>: its title, .<part>_answers and .<part>_gauge (what the needle does for each answer).
## Flags: at the end ember_02 (sprinklers cost less at the workbench).
## Painting: there is one (ember-02-workbench) that is not shown. scene("ember_02.start") instead of turn(...) would open on it.

## The parts in order, and the row of the right answer for each.
const PARTS := {"valve": 1, "nozzle": 1, "gasket": 1}

func run() -> void:
	mood("event-comic")
	await turn("ember_02.start")
	var n := 0
	for part: String in PARTS:
		# She is an engineer: she reads each part aloud to herself first, and that is how the player knows.
		await lines([Story.line_at("ember_02.read", n)])
		await _tune(part)
		n += 1
	await turn("ember_02.tuned")
	await turn("ember_02.end")
	await turn("ember_02.reward")
	complete("ember_02")
	give("sprinkler", 2)
	goal(text("ember_02.goal_sprinkler"))

## Ask until the right setting is picked.
func _tune(part: String) -> void:
	while true:
		var pick := await choose(text("ember_02." + part), texts("ember_02.%s_answers" % part))
		var needle := Story.line_at("ember_02.%s_gauge" % part, pick)
		if pick == PARTS[part]:
			await lines([needle])
			return
		await lines([needle, Story.line_at("ember_02.no_first" if pick == 0 else "ember_02.no_last", 0)])
