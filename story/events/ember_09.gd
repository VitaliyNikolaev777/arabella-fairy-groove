extends StoryEvent
## Ember 9, "Masterwork". Starts by talking to Ember in (late) summer with a full friendship meter.
##
## The player: brings the parts of the Moon Pump (PARTS below), talks to Ember before 16:00, rides to the guild hall in Copperfall and
## fits three joints on stage (timing). However well they go the pump stalls: that is the scene. It ends in Copperfall.
## Reward: windmill pumps turn on still days too, and the road to Copperfall is free.
## Scenes: ember_09.start, remind.ember_09, ember_09.late, ember_09.ready, ember_09.road, ember_09.hall, ember_09.stall, ember_09.end
## Flags: ember_09_started, then ember_09 and moon_pump

## What the Moon Pump is made of: [item, how many, where from]. The vault's one finished part, seal oil from the farm, something from each dungeon.
const PARTS := [["pressure-heart", 1, "ember_09.from_vault"], ["firepepper", 3, "ember_09.for_oil"], ["glowcap", 2, "ember_09.from_rootway"], ["frostbloom", 1, "ember_09.from_cold"]]

func parts_line() -> String:
	return ",  ".join(PARTS.map(func(p: Array) -> String: return text("ember_09.part", {"have": mini(p[1], have(p[0])), "need": p[1], "item": Lang.t(Defs.item(p[0])["name"]).to_lower(), "from": text(p[2])})))

func run():
	if not flag("ember_09_started"):
		mood("event-warm")
		await scene("ember_09.start")
		set_flag("ember_09_started")
		goal(text("ember_09.goal_parts", {"parts": parts_line()}))
		return
	if PARTS.any(func(p: Array) -> bool: return have(p[0]) < p[1]):
		await scene("remind.ember_09")
		await Hearts.grow_hint("ember", [["frostbloom", 1]])
		toast(parts_line(), 3600)
		goal(text("ember_09.goal_parts", {"parts": parts_line()}))
		return
	if G.s["minutes"] >= 16 * 60:
		await scene("ember_09.late")
		return

	hold()
	# Before the picture changes: Arabella says the list is complete, and Ember says where they are going.
	await scene("ember_09.ready")
	for p in PARTS:
		give(p[0], -p[1])
	mood("event-comic")
	await fade(true, 500)
	clock_to(12)
	await painting("bg-story-masterwork-stage", 1)
	await fade(false, 500)
	await scene("ember_09.road")
	mood("event-tense")
	await scene("ember_09.hall")

	# three joints on the guild floor, each a little quicker
	mood("minigame")
	for i in 3:
		var fitted: bool = await Games.timing({"title": text("ember_09.joint_title", {"n": i + 1}), "how": text("ember_09.joint_how"), "need": 1, "tries": 3, "speed": 1.0 + i * 0.25, "icon": "st-minigame-3-stage-part-%d" % (i + 1)})
		await verdict("ember_09", fitted)

	mood("event-sad")
	sound("spring-slip")
	await scene("ember_09.stall")
	mood("event-warm")
	sound("pump-windmill")
	await scene("ember_09.end")
	complete("ember_09")
	set_flag("moon_pump")
	await tell("ember_09.done")
	goal("")

	# The judging was in Copperfall, so that is where she is when it is over.
	await fade(true, 400)
	await painting("", 1)
	await go_to("copperfall")
	await fade(false, 400)
	release()
