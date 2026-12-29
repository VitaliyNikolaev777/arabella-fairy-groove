extends StoryEvent
## pip_05: The Blight Root  (Pip, heart 5)
## Starts: talking to Pip in Summer, once her meter is full. She walks along by herself for this one.
## The player: follows the grey roots to the bottom of the Rootway and fights the Blightcap. Half way Pip goes down, and Wrath is full.
## Scenes (story/text/<language>/pip_05.json): .lead and .start; .descent (entering floor 1); .boss; .shield (half way);
## .after (in the chamber), .end (on the porch), .reward; remind.pip_05 when asked again; demo.end and demo.card in the demo.
## Flags: pip_05_started; pip_05_down while she is out of the fight; at the end pip_05.

const PORCH := [["st-arabella-story-sit", 0.42], ["st-fairy-story-pip-asleep", 0.58]]

func run() -> void:
	if flag("pip_05_started"):
		await scene("remind.pip_05")
		G.s["party"] = "pip"
		return
	mood("event-tense")
	await scene("pip_05.lead")
	await scene("pip_05.start")
	set_flag("pip_05_started")
	G.s["party"] = "pip"
	goal(text("pip_05.goal_roots"))

## Stepping onto the lower floor.
func descent() -> void:
	if going("pip_05"):
		await scene("pip_05.descent")

## The guardian wakes.
func guardian_wakes() -> void:
	if flag("pip_05_started"):
		mood("event-tense")
		await scene("pip_05.boss")

## Half way: Pip throws herself over a seedling and goes down. Arabella fights on alone, and furious.
func half_way() -> void:
	if not going("pip_05"):
		return
	if Stage.is_active("Dungeon") and Stage.can("pip_shield"):
		await Stage.place.pip_shield(Story.rows("pip_05.shield"))    # the chamber plays it with the figures standing in it
	else:
		await scene("pip_05.shield")
	set_flag("pip_05_down")
	G.s["wrath"] = 100
	toast(text("pip_05.note_down"), 2600)

## The guardian has fallen. "leave": she is taken home from here.
func guardian_falls() -> String:
	if not going("pip_05"):
		return ""
	mood("event-warm")
	await scene("pip_05.after")
	# The way home, told on the porch with Pip asleep beside her. The screen goes dark only after the last line.
	await fade(true, 600)
	await painting("bg-story-porch", 1, PORCH)
	await fade(false, 500)
	await scene("pip_05.end")
	complete("pip_05")
	set_flag("pip_05_down", 0)
	give("seed-golden-glow-turnip", 6)
	give("seed-heart-beet", 4)
	await scene("pip_05.reward")
	goal("")
	if OS.has_feature("demo"):
		await _demo_ends()
		return ""
	await fade(true, 400)
	await painting("", 1)
	return "leave"

## The demo (an export with the custom feature "demo") ends here: a short scene, a card, and the title, with the save kept.
func _demo_ends() -> void:
	await painting("", 300)
	mood("demo-end")
	await scene("demo.end")
	await painting("bg-story-key-art-wide", 700)
	await scene("demo.card")
	G.save_game()
	await painting("")
	Stage.main.title()
