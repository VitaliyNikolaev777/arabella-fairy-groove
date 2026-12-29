extends StoryEvent
## Birthdays: the four fairies' and Arabella's own. Called through Tale.
## The words: birthday.json: .remember.<fairy> and .note.<fairy> (early in her season), .tomorrow, .today.<fairy>, birthday.<fairy>
## and its versions (with the present, see STAGES), .empty.<fairy> with .empty_answers and .plain.<fairy> (without), .date.<fairy> (for the journal);
## .arabella and its later versions .2 .3 .4 .usual, each with the tags none, some, all.
## Flags, each holding the year it last happened: bdaynote_<fairy> (she remembered), bdayeve_, bdayday_, bday_<fairy> (kept).

const BIRTHDAYS := {"pip": ["Spring", 12], "ember": ["Summer", 8], "lumi": ["Autumn", 20], "bramble": ["Winter", 14]}

## Which scene goes with the present: it follows how close they are, not the year (the user, 2026-12-28).
##   .early          fewer than three of her quests done
##   .friend         three or more, but not yet CLOSE
##   birthday.<id>   the full scene: CLOSE quests done. Never skipped, however late it is
##   .best           all ten done, on the next birthday after that
##   .usual          every one after .best
## A birthday that finds them no further than the last one did has .early.again, .friend.again or .again.
## The full scenes know things that are only told later, hence CLOSE: Pip's napkin says what Arabella writes in the Bloom Roll (Pip 9),
## Ember's stew is shared with Sprocket (7) and knows of the cellar (8), Lumi's notebook knows that she forgets (6),
## and until Bramble 7 nobody has ever looked after Bramble.
## The flag bdayseen_<fairy> holds the furthest one played, 1 to 5.
const CLOSE := {"pip": 9, "ember": 8, "lumi": 6, "bramble": 7}
const STAGES := ["", ".early", ".friend", "", ".best", ".usual"]

## The stage of this birthday, and whether it is the same one again.
func stage(id: String) -> Array:
	var quests: int = G.s["hearts"][id]
	var seen := num("bdayseen_" + id)
	if quests < 3:
		return [1, seen >= 1]
	if quests < CLOSE[id]:
		return [2, seen >= 2]
	if seen < 3 or quests < 10:
		return [3, seen >= 3]
	return [4 if seen < 4 else 5, false]

## The scene for a stage. One that is not written yet falls back on the nearest before it.
func scene_of(id: String, n: int, again: bool) -> String:
	var own := "birthday." + id
	var tries := [own + STAGES[n] + (".again" if again else ""), own + STAGES[n]]
	tries.append(own + (".early" if n <= 2 else ""))
	for t: String in tries:
		if Story.has(t):
			return t
	return own

## Called from the farm when nothing else is going on. Arabella remembers a birthday from the second day of its season, once she
## knows the fairy; on the eve and on the day itself, a reminder.
func note() -> void:
	if not G.REMINDERS.on:
		return
	if await Hearts.part("pip_04", "fair_morning", [], false):
		return
	var year := G.year()
	var today := G.day_of_season()
	for f: String in G.FAIRIES:
		var day: int = BIRTHDAYS[f][1]
		if G.season() != BIRTHDAYS[f][0] or G.s["hearts"][f] < 1 or num("bday_" + f) == year:
			continue
		if today >= 2 and today < day and num("bdaynote_" + f) != year:
			set_flag("bdaynote_" + f, year)
			hold()
			await turn("birthday.remember." + f)
			await scene("birthday.note." + f)
			release()
			return
		if today == day - 1 and num("bdayeve_" + f) != year:
			set_flag("bdayeve_" + f, year)
			toast(text("birthday.tomorrow", {"name": Lang.t(G.fairy_data(f)["name"])}), 4500)
			return
		if today == day and num("bdayday_" + f) != year:
			set_flag("bdayday_" + f, year)
			toast(text("birthday.today." + f), 4500)
			return

## Talking to her on the day. Once a year. True if something came of it.
func birthday(id: String) -> bool:
	var year := G.year()
	if G.season() != BIRTHDAYS[id][0] or G.day_of_season() != BIRTHDAYS[id][1] or num("bday_" + id) == year:
		return false
	var dish: String = Defs.FAVOURITE[id]
	if G.has_dish(dish):
		set_flag("bday_" + id, year)
		G.use_dish(dish)
		sound("gift")
		var now := stage(id)
		set_flag("bdayseen_" + id, now[0])
		await turn(scene_of(id, now[0], now[1]))
		await Tale.ready_word(id, Tale.warm(id, 60))
		return true
	# No present: she may still say it, for less, or go and fetch one. The day is not spent by coming back.
	if await choose(text("birthday.empty." + id), texts("birthday.empty_answers")) != 0:
		return true
	set_flag("bday_" + id, year)
	await turn("birthday.plain." + id)
	await Tale.ready_word(id, Tale.warm(id, 25))
	return true

## For the journal: the date, once she has remembered it this year or it has passed.
func journal_line(f: String) -> String:
	if G.s["hearts"][f] < 1 or not (flag("bdaynote_" + f) or flag("bday_" + f) or flag("bdayday_" + f)):
		return ""
	return text("birthday.date." + f)

## Arabella's own birthday: Autumn 29, a day the valley's calendar does not have, so it is kept on the night of Autumn 28.
## It plays on the farm that evening after six and is never announced: a thing to stumble on (the user's decision).
## Three versions by how many friends she has. Each time it is met it is a little different: the first, then .2 .3 .4, then
## .usual for good. What counts is how many times she has had it, not which year it is. True if it played.
func arabella(bedtime := false) -> bool:
	if G.season() != "Autumn" or G.day_of_season() != 28 or num("bday_arabella") == G.year():
		return false
	if not bedtime and G.s["minutes"] < 18 * 60:
		return false
	var seen := num("bday_arabella_n")
	set_flag("bday_arabella", G.year())
	set_flag("bday_arabella_n", seen + 1)
	var id := "birthday.arabella"
	if seen > 3:
		id += ".usual"
	elif seen > 0:
		id += ".%d" % (seen + 1)
	var hearts: Dictionary = G.s["hearts"]
	var tag := "none"
	var friends: Array = []
	if hearts.values().all(func(n: int) -> bool: return n >= 7):
		tag = "all"
		friends = G.FAIRIES
	elif hearts["pip"] >= 4 and hearts["ember"] >= 4:
		tag = "some"
		friends = ["pip", "ember"]
	hold()
	await Hud.fade(true, 0.5)
	await painting("bg-story-porch", 300)
	await Hud.fade(false, 0.4)
	await lines(Story.tagged(id, [tag]))
	await painting("")
	release()
	for f: String in friends:
		G.add_aff(f, 30)
	return true
