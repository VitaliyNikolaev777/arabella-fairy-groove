extends StoryEvent
## Lumi 8, "The First Lamp". Starts by talking to Lumi in autumn with a full friendship meter.
##
## The player: takes Lumi to the quiet wing of the Sunken Grotto, turns the sluice wheel, goes down the drained stair through the dark
## hall, and beats the Hollow Wick. Reward: the Wick Charm (the third hit of a combo strikes as light).
## Scenes: lumi_08.ask, remind.lumi_08, lumi_08.start (the wheel), lumi_08.dark, lumi_08.boss, lumi_08.wall, lumi_08.after
## Flags: lumi_08_started, shrine_drained, lumi_08_seen, then lumi_08

func run():
	if flag("lumi_08_started"):
		await scene("remind.lumi_08")
		G.s["party"] = "lumi"
		return
	await scene("lumi_08.ask")
	set_flag("lumi_08_started")
	G.s["party"] = "lumi"
	goal(text("lumi_08.goal_sluice"))

func turn_sluice():
	hold()
	sound("valve")
	sound("canal-fill", 0.7)
	set_flag("shrine_drained")
	mood("event-tense")
	await scene("lumi_08.start")
	goal(text("lumi_08.goal_down"))
	release()

## Coming into the dark hall.
func dark_hall():
	if going("lumi_08") and not flag("lumi_08_seen"):
		set_flag("lumi_08_seen")
		await scene("lumi_08.dark")

## Before the fight with the Hollow Wick.
func boss_start():
	if going("lumi_08"):
		await scene("lumi_08.boss")

## The Wick is down: the carving on the shrine wall. The answer "leave" takes them back up.
func boss_down():
	if not going("lumi_08"):
		return null
	hold()
	mood("event-sad")
	# The carving she points at is held up to be seen: after the line where it begins to glow, before the ones that read it.
	var wall: Array = Story.rows("lumi_08.wall")
	await Story.play(wall.slice(0, 1))
	await Games.show_thing("st-dungeon-fittings-3-shrine-wall", text("lumi_08.carving_name"), text("lumi_08.carving_under"))
	await Story.play(wall.slice(1))
	complete("lumi_08")
	give("charm-wick")
	await tell("lumi_08.done")
	# What comes next, said plainly: the scene itself only says "we are fixing this lamp".
	await scene("lumi_08.after")
	goal(text("lumi_08.goal_next"))
	release()
	return "leave"
