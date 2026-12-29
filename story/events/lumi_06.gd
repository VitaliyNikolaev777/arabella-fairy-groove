extends StoryEvent
## Lumi 6, "The Story Shelves". Starts by talking to Lumi in winter with a full friendship meter.
##
## The player: brings 2 Nightbell Aubergines and 2 Glowcaps for ink, then binds eight journals at the observatory table: cutting pages
## (timing), sewing (stitch) and pressing covers (hold_release) in turn. Can be left between books. Reward: the Bookshelf in the menu.
## Scenes: lumi_06.start, remind.lumi_06, lumi_06.indoors, lumi_06.bind (after the first), lumi_06.page (after the fourth), lumi_06.end
## Flags: lumi_06_started, lumi_06_ink, lumi_06_books (bound so far), then lumi_06 and bookshelf

func run():
	if not flag("lumi_06_started"):
		mood("event-warm")
		await scene("lumi_06.start")
		set_flag("lumi_06_started")
		set_flag("lumi_06_books", 0)
		goal(text("lumi_06.goal_ink"))
		return

	if not flag("lumi_06_ink"):
		if have("nightbell-aubergine") < 2 or have("glowcap") < 2:
			await scene("remind.lumi_06")
			await Hearts.grow_hint("lumi", [["nightbell-aubergine", 2]])
			toast(text("lumi_06.note_parts", {"aubergines": mini(2, have("nightbell-aubergine")), "glowcaps": mini(2, have("glowcap"))}), 2400)
			return
		give("nightbell-aubergine", -2)
		give("glowcap", -2)
		set_flag("lumi_06_ink")
		sound("craft")
		await tell("lumi_06.ink")

	# Bookbinding is table work: they go indoors at the observatory for it, wherever Lumi was asked, and the event ends there.
	await scene("lumi_06.indoors")
	await go_to("lumi", "in")

	# Each book wants one careful job; which one changes from book to book.
	var jobs := [cut_the_pages, Games.stitch.bind(5), press_the_cover]
	while num("lumi_06_books") < 8:
		var n := num("lumi_06_books")
		goal(text("lumi_06.goal_bind", {"n": n}))
		if not await play_until_won("lumi_06", jobs[n % 3]):
			return
		set_flag("lumi_06_books", n + 1)
		sound("book-close")
		if n == 0:
			await scene("lumi_06.bind")
		if n == 3:
			mood("event-sad")
			await scene("lumi_06.page")

	mood("event-warm")
	await painting("bg-story-story-shelves")
	await scene("lumi_06.end")
	await painting("")
	complete("lumi_06")
	set_flag("bookshelf")
	await tell("lumi_06.done")
	goal("")

func cut_the_pages() -> bool:
	return await Games.timing({"title": text("lumi_06.cut_title"), "how": text("lumi_06.cut_how"), "need": 1, "tries": 3, "speed": 0.9, "zone": 0.08, "hit": "page-cut", "miss": "ui-error", "icon": "st-minigame-page"})

func press_the_cover() -> bool:
	return await Games.hold_release({"title": text("lumi_06.press_title"), "how": text("lumi_06.press_how"), "art": ["st-minigame-book", "st-minigame-2-press", "st-minigame-2-press"], "sound": "page-turn"})
