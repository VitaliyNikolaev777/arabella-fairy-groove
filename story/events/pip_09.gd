extends StoryEvent
## Pip 9, "The Thistle Crown". Starts by itself on a spring morning at the Manor, once Pip's friendship meter is full.
##
## The player: gathers a thistle (dug up with the hoe), a dandelion (bottom of the Rootway) and a daisy (by the bench in Pip's
## yard), goes indoors at the Manor, where the crown is woven, and then borrows the Bloom Roll from its stand outside Moss & Key
## without Barnaby seeing (small game: sneak). Reward: thistle hedges turn slimes away from twice as far.
## Scenes: pip_09.start, pip_09.plan, pip_09.early, remind.pip_09, pip_09.picked (lines), pip_09.gather, pip_09.crown,
##         pip_09.caught, pip_09.barnaby, pip_09.roll, pip_09.end, pip_09.reward
## Flags: pip_09_started, pip_09_dandelion, pip_09_daisy, pip_09_crown, then pip_09 and thistle_crown

## Waking at the Manor. Only on waking: begun in passing on coming home in the afternoon, it was missed.
func morning():
	if G.s["hearts"]["pip"] != 8 or not G.event_ready("pip") or flag("pip_09_started"):
		return
	mood("event-tender")
	await scene("pip_09.start")
	await scene("pip_09.plan")
	set_flag("pip_09_started")
	goal(what_next())

## Talking to Pip: she knows nothing, or gives a hint.
func run():
	if not flag("pip_09_started"):
		await scene("pip_09.early")
		return
	await scene("remind.pip_09")
	goal(what_next())

func has_flower(flower: String) -> bool:
	return have("thistle") > 0 if flower == "thistle" else bool(flag("pip_09_" + flower))

func all_flowers() -> bool:
	return has_flower("thistle") and has_flower("dandelion") and has_flower("daisy")

func what_next() -> String:
	if flag("pip_09_crown"):
		return text("pip_09.goal_roll")
	if all_flowers():
		return text("pip_09.goal_weave")
	var got := func(flower: String) -> String: return text("pip_09.got") if has_flower(flower) else ""
	return text("pip_09.goal_flowers", {"thistle": got.call("thistle"), "dandelion": got.call("dandelion"), "daisy": got.call("daisy")})

## The dandelion in the deep hollow under the Rootway.
func pick_dandelion():
	_picked("dandelion", 1)

func pick_daisy():
	_picked("daisy", 2)

func _picked(flower: String, line_number: int):
	set_flag("pip_09_" + flower)
	sound("pickup")
	toast(Story.line_at("pip_09.picked", line_number)["text"], 3200)
	goal(what_next())

## Coming indoors at the Manor with all three: the crown is woven. True if it was.
func weave_crown() -> bool:
	if not going("pip_09") or flag("pip_09_crown") or not all_flowers():
		return false
	hold()
	mood("event-tender")
	await scene("pip_09.gather")
	give("thistle", -1)
	set_flag("pip_09_crown")
	sound("crown-woven")
	await Games.show_thing("st-event-props-thistle-crown", text("pip_09.crown_name"), text("pip_09.crown_under"))
	await lines([Story.line_at("pip_09.crown", 0)])
	goal(what_next())
	release()
	return true

## The stand outside Moss & Key.
func borrow_roll():
	mood("event-comic")
	if not await Games.sneak():
		await scene("pip_09.caught")
		goal(what_next())
		return
	hold()
	await scene("pip_09.barnaby")
	mood("event-tender")
	await painting("bg-story-bloom-roll")
	await scene("pip_09.roll")
	mood("event-warm")
	await scene("pip_09.end")
	await painting("")
	complete("pip_09")
	set_flag("thistle_crown")
	await scene("pip_09.reward")
	goal("")
	release()

## The daisies by the bench in Pip's yard, and the Bloom Roll on its stand in the square.
func marks(place: String, layer: String) -> Array:
	if layer != "out" or not going("pip_09"):
		return []
	if place == "pip" and not flag("pip_09_daisy"):
		return [{"x": 11, "y": 9, "tex": "prop-daisies", "size": 96, "label": "Pick a daisy by the bench", "run": pick_daisy}]
	if place == "shop" and flag("pip_09_crown"):
		return [{"x": 4, "y": 8, "tex": "st-dungeon-fittings-4-bloom-roll-stand", "size": 170, "label": "Borrow the Bloom Roll", "run": borrow_roll}]
	return []
