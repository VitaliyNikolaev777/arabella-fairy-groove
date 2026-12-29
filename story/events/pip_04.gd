extends StoryEvent
## pip_04: Pep Talk  (Pip, heart 4)
## Starts: talking to Pip in Spring before Fair day (Spring 14), once her meter is full.
## The player: says something to each of six squash plants. Praise works, so do threats; saying nothing does not. Four must perk up,
## or it is tried again another day. Then the Harvest Fair judges the squash: go to the square in Copperfall that day before 18:00,
## or hear of it from Pip afterwards. The Fair is what ends the event.
## Scenes (story/text/<language>/pip_04.json): .start, .plants (answers tagged "silence" do nothing), .fail, .win, .night, .learned;
## .fair.soon (waiting for the day), .fair.morning, .fair.hurry (on the day), .end (the judging), .fair.missed;
## .fair.today.lost and .fair.lost (the Fair came and the squash never had its talk), .fair.over (asked in Spring after the Fair).
## Flags: pip_04_offered = the Fair day she was asked for; pip_04_started and pip_04_pepped (the talk is done); pep_talk (the skill);
## pip_fair_day = the day of the judging; pip_fair_done; pip_04_lost = the Fair that was missed for good; at the end pip_04.

## The painting of the porch at night, with the two of them on the step: figure and how far across.
const PORCH := [["st-arabella-story-sit", 0.42], ["st-fairy-story-pip-asleep", 0.58]]

func run() -> void:
	if flag("pip_04_pepped"):
		await _getting_ready()
		return
	if not once_per_day("pip_04_try"):
		await scene("pip_04.enough_today")
		return
	# She was asked this year: if the Fair goes by without it, Pip has something to say.
	set_flag("pip_04_offered", G.fair_day_of())
	mood("event-comic")
	await scene("pip_04.start")

	# Six plants, three things to say to each. scene() gives back the tags of the answers.
	var said: Array = await scene("pip_04.plants")
	var perked := said.filter(func(tag: String) -> bool: return tag != "silence").size()
	if perked < 4:
		await scene("pip_04.fail")
		goal(text("pip_04.goal_again"))
		return

	await scene("pip_04.win")
	await fade(true, 500)
	clock_to(21.5)
	await painting("bg-story-porch", 1, PORCH)
	await fade(false, 500)
	await scene("pip_04.night")
	await painting("")

	set_flag("pep_talk")
	if G.SEASON_RULE.on:
		# The Fair is on a fixed day of Spring, and it is the Fair that ends the event.
		set_flag("pip_04_started")
		set_flag("pip_04_pepped")
		set_flag("pip_fair_day", G.fair_day_of())
		await scene("pip_04.learned")
		var left := num("pip_fair_day") - int(G.s["day"])
		if left > 1:
			await tell("pip_04.judged_in", {"left": left, "day": G.FAIR_DAY})
		else:
			await scene("pip_04.judged_tomorrow")
		goal(text("pip_04.goal_fair", {"day": G.FAIR_DAY}))
	else:
		# With the season rule switched off for testing it is done at once, and the Fair is a week later.
		complete("pip_04")
		set_flag("pip_fair_day", int(G.s["day"]) + 7)
		await scene("pip_04.learned")
		await scene("pip_04.judged_in_a_week")
		goal("")

## Talking to Pip between the pep talk and the Fair. Once a day; after that she chats and walks along as usual.
func _getting_ready() -> void:
	once_per_day("pip_fair_soon")
	await turn("pip_04.fair.soon")
	var left := num("pip_fair_day") - int(G.s["day"])
	if left > 1:
		await tell("pip_04.fair_in", {"left": left})
	else:
		await scene("pip_04.fair_tomorrow")

# ---- the Fair ----

## "" (nothing on), "early", "today" (the judging is on) or "missed" (it has been, and she was not there).
func fair_state() -> String:
	var day := num("pip_fair_day")
	if not day or flag("pip_fair_done"):
		return ""
	if G.s["day"] < day:
		return "early"
	return "today" if G.s["day"] == day else "missed"

## Fair day on the farm: Arabella remembers it, once. True if she did.
func fair_morning() -> bool:
	if fair_state() != "today" or num("pip_fair_told") == int(G.s["day"]) or G.s["minutes"] >= 18 * 60:
		return false
	set_flag("pip_fair_told", int(G.s["day"]))
	hold()
	await turn("pip_04.fair.morning")
	await scene("pip_04.fair_optional")
	release()
	return true

## Walking into the square on the day, before evening: the judging, on the Fair's painting. True if it was on.
func at_the_fair() -> bool:
	if fair_state() != "today" or G.s["minutes"] >= 18 * 60:
		return false
	set_flag("pip_fair_done")
	hold()
	mood("fair")
	await painting("bg-story-fair")
	await scene("pip_04.end")
	await painting("")
	release()
	complete("pip_04")    # a save where it was already ended is left as it is
	goal("")
	G.add_aff("pip", 20)
	sound("affinity-up", 0.7)
	toast(text("pip_04.note_came"), 2600)
	return true

## Talking to Pip about the Fair: on the day she hurries Arabella along, afterwards she brings the ribbon. True if something was said.
func fair_talk() -> bool:
	if not G.REMINDERS.on:    # the scripted tests talk to Pip on any day
		return false
	var state := fair_state()
	if state == "today" and G.s["minutes"] < 18 * 60:
		await scene("pip_04.fair.hurry")
		return true
	if state == "" and _squash_was_forgotten():
		return await _lost()
	if state != "missed" and state != "today":
		return false
	# It has been: Pip brings the ribbon herself, and pins it on.
	set_flag("pip_fair_done")
	await scene("pip_04.fair.missed")
	await lines(Story.rows("pip_04.end").slice(2))    # the first two lines of the judging are set in the square
	complete("pip_04")
	goal("")
	return true

## Pip asked this Spring, the Fair has come, and nobody talked to the squash.
func _squash_was_forgotten() -> bool:
	var fair := G.fair_day_of()
	return G.SEASON_RULE.on and G.s["hearts"]["pip"] == 3 and not flag("pip_04_pepped") and G.season() == "Spring" \
		and G.s["day"] >= fair and num("pip_04_offered") == fair and num("pip_04_lost") != fair

## She took the squash anyway, and it did not win. Next year.
func _lost() -> bool:
	if G.s["day"] == G.fair_day_of() and G.s["minutes"] < 18 * 60:
		# On the morning itself she is still loading the cart: what became of it is told from that evening on.
		if not once_per_day("pip_fair_cart"):
			return false
		await scene("pip_04.fair.today.lost")
		return true
	var before: bool = bool(flag("pip_04_lost")) and Story.has("pip_04.fair.lost.again")   # another Spring, and no pep talk again
	set_flag("pip_04_lost", G.fair_day_of())
	await turn("pip_04.fair.lost.again" if before else "pip_04.fair.lost")
	return true
