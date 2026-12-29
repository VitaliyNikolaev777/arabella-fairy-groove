extends StoryEvent
## Lumi 9, "Star Oil". Starts by talking to Lumi in (late) autumn with a full friendship meter.
##
## The player: brings a piece from every friend in the valley (PARTS below), and offers a memory: two proud ones, or the true one.
## The event ends either way; only the true memory gives the shared flame (once a day, a fall underground is undone), and after a proud
## one she can come back and tell it. It ends indoors at the observatory.
## Scenes: lumi_09.start, remind.lumi_09, lumi_09.ready, lumi_09.choice (answers false-1, false-2, true), lumi_09.true, lumi_09.end, lumi_09.again
## Flags: lumi_09_started, then lumi_09, and shared_flame for the true memory

## [item, how many, whose]. (The scene says Moonmelon; the valley grows Moon Cabbage.)
const PARTS := [["star-corn", 2, "lumi_09.of_pip"], ["moon-cabbage", 1, "lumi_09.of_lumi"], ["frostbloom", 1, "lumi_09.of_bramble"], ["cinder-core", 1, "lumi_09.from_vents"]]

func oil_line() -> String:
	return ",  ".join(PARTS.map(func(p: Array) -> String: return text("lumi_09.part", {"have": mini(p[1], have(p[0])), "need": p[1], "item": Lang.t(Defs.item(p[0])["name"]).to_lower(), "from": text(p[2])})))

## Where each part comes from, said in full: the list alone was cryptic.
func what_next() -> String:
	return text("lumi_09.goal_parts", {"parts": oil_line()})

func run():
	if not flag("lumi_09_started"):
		mood("event-warm")
		await scene("lumi_09.start")
		set_flag("lumi_09_started")
		goal(what_next())
		return
	if PARTS.any(func(p: Array) -> bool: return have(p[0]) < p[1]):
		await scene("remind.lumi_09")
		await Hearts.grow_hint("lumi", PARTS.map(func(p: Array) -> Array: return [p[0], p[1]]))
		toast(oil_line(), 3600)
		goal(what_next())
		return

	hold()
	# She says the list is complete and Lumi says where they are going, before the picture changes.
	await scene("lumi_09.ready")
	for p in PARTS:
		give(p[0], -p[1])
	sound("cook")
	mood("event-tender")
	await painting("bg-story-star-oil-table")
	var picked := await scene("lumi_09.choice")
	var honest := "true" in picked
	if honest:
		await scene("lumi_09.true")
		set_flag("shared_flame")
	await scene("lumi_09.end")
	await painting("")
	complete("lumi_09")
	if honest:
		await tell("lumi_09.done_true")
	else:
		await tell("lumi_09.done_proud")
	goal("")
	await go_to("lumi", "in")   # the table is in her dome: that is where they are when it ends
	release()

## Coming back to tell the true memory after offering a proud one. True if that happened.
func tell_true(who: String) -> bool:
	if who != "lumi" or not flag("lumi_09") or flag("shared_flame"):
		return false
	hold()
	mood("event-tender")
	await scene("lumi_09.again")
	await painting("bg-story-star-oil-table")
	await scene("lumi_09.true")
	await painting("")
	set_flag("shared_flame")
	await tell("lumi_09.done_true")
	release()
	return true

## A cinder slime has fallen in the vents: the oil wants one of its cores.
func core_dropped():
	if going("lumi_09") and have("cinder-core") < 1:
		give("cinder-core")
		sound("pickup")
		toast(text("lumi_09.note_core"), 2200)
