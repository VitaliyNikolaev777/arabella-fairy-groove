extends StoryEvent
## Bramble 8, "The Warden's Letters". Starts by itself on waking at the Manor on a winter morning with a full friendship meter:
## Nerine brings a sealed letter that is not for her.
##
## The player: goes down the Frost Cavern to the crystal shrine, takes the warden's stair behind it, alone, and talks to Bramble in the
## gate hall. Afterwards Bramble keeps her distance until Bramble 9.
## Scenes: bramble_08.letter, bramble_08.before (asked too early), remind.bramble_08, bramble_08.descent, bramble_08.gate, bramble_08.truth;
##         bramble_08.away is her small talk afterwards
## Flags: bramble_08_started, bramble_08_seen, then bramble_08 (bramble_08_day counts the week to the next one)

## Waking at the Manor. Only there: the letter comes to that door, never in the middle of a day somewhere else.
func morning():
	if G.s["hearts"]["bramble"] != 7 or not G.event_ready("bramble") or flag("bramble_08_started"):
		return
	# Nerine walks up with the pouch, and walks off again when it is over.
	mood("event-sad")
	var nerine_leaves: Callable = await Stage.caller("nerine")
	await scene("bramble_08.letter")
	await nerine_leaves.call()
	set_flag("bramble_08_started")
	if G.s["party"] == "bramble":
		G.s["party"] = ""
	goal(text("bramble_08.goal_stair"))

## Talking to her at home. Before the letter comes she is only herself.
func run():
	if not flag("bramble_08_started"):
		await scene("bramble_08.before")
		toast(text("bramble_08.note_early"), 3600)
		return
	await scene("remind.bramble_08")

## On the warden's stair.
func descent():
	if going("bramble_08") and not flag("bramble_08_seen"):
		set_flag("bramble_08_seen")
		mood("event-sad")
		await scene("bramble_08.descent")

## Walking into the gate hall.
func gate_enter():
	if going("bramble_08"):
		mood("event-tense")
		await scene("bramble_08.gate")

## Talking to her at the gate. The answer "leave" takes Arabella out.
func truth() -> String:
	hold()
	mood("event-sad")
	await painting("bg-story-gate-hall-vigil")
	await scene("bramble_08.truth")
	await painting("")
	complete("bramble_08")
	if G.s["party"] == "bramble":
		G.s["party"] = ""
	await tell("bramble_08.done")
	goal("")
	release()
	return "leave"
