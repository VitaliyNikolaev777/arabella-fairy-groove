extends StoryEvent
## Ember 8, "The Ninety-Nine". Starts by talking to Ember in summer with a full friendship meter.
##
## The player: follows Ember down the cellar trapdoor in her yard into the scrap vault, alone, and beats Unfinished No. 99.
## Reward: a Pressure Heart (the one finished part, needed for Ember 9).
## Scenes: ember_08.walk (when asked away from the forge), ember_08.start, remind.ember_08, need.vault-trapdoor (before it opens),
##         ember_08.vault, ember_08.boss, ember_08.after
## Flags: ember_08_started, ember_08_seen, then ember_08

func run():
	if going("ember_08"):
		await scene("remind.ember_08")
		return
	hold()
	# It is told at her bench, with the trapdoor beside it. Asked anywhere else, they are at the forge first, on its painting,
	# and Arabella is left in the forge yard after.
	var away: bool = not Hearts67.at_forge()
	if away:
		await fade(true, 400)
		await painting("bg-story-ember-04-forge-kitchen", 1)
		await fade(false, 400)
		await scene("ember_08.walk")
	mood("event-sad")
	await scene("ember_08.start")
	if away:
		await fade(true, 300)
		await painting("", 1)
	set_flag("ember_08_started")
	if G.s["party"] == "ember":
		G.s["party"] = ""
	goal(text("ember_08.goal_follow"))
	if away:
		await go_to("ember")
		await fade(false, 400)
	release()

## Coming into the vault.
func vault_enter():
	if going("ember_08") and not flag("ember_08_seen"):
		set_flag("ember_08_seen")
		mood("event-sad")
		await scene("ember_08.vault")

## Before the fight with No. 99.
func boss_start():
	if going("ember_08"):
		await scene("ember_08.boss")

## No. 99 is down. The answer "leave" takes her back up.
func boss_down():
	if not going("ember_08"):
		return null
	hold()
	mood("event-sad")
	await scene("ember_08.after")
	complete("ember_08")
	give("pressure-heart")
	await tell("ember_08.done")
	goal("")
	release()
	return "leave"

func go_down():
	sound("trapdoor")
	await Stage.to_dungeon("vault-1")

## The cellar trapdoor in Ember's yard: shut and worth a look from heart 5, open from this event on.
func marks(place: String, layer: String) -> Array:
	if place != "ember" or layer != "out":
		return []
	if flag("ember_08_started"):
		return [{"x": 11, "y": 9, "tex": "st-dungeon-fittings-4-trapdoor-open", "size": 170, "label": "Go down the cellar trapdoor", "run": go_down}]
	if G.s["hearts"]["ember"] >= 5:
		return [{"x": 11, "y": 9, "tex": "st-dungeon-fittings-4-trapdoor-shut", "size": 170, "label": "Look at the cellar trapdoor",
			"run": func(): await lines([Story.line_at("need.vault-trapdoor", 0)])}]
	return []
