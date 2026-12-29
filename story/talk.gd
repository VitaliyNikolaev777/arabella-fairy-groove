extends StoryEvent
## Talking to the four fairies: which event a word with her starts, small talk, and asking her along.
## The words: talk.json (talk.<fairy>.<thorns|thaw|bloom|rain|night|spring|farm|about.<other>|groove|vow|true|pilot>), wait.json,
## ready.json, join.json, party.json. Other scripts call these through Tale.

## Events in which the fairy walks with Arabella because the event itself put her there.
const SELF_JOIN := ["pip_05", "lumi_08"]

# ---- one function a fairy: what a word with her does ----

func talk_pip() -> void:
	if not flag("pip_01"):
		await Hearts.play("pip_01")
		return
	if await Hearts.pip_fair_talk():
		return
	if await Tale.birthday("pip"):
		return
	if not flag("pip_02"):
		if flag("harvested"):
			await Hearts.play("pip_02")
		else:
			await small_talk("pip")
	elif not flag("pip_03") and not await _not_yet("pip"):
		await Hearts.play("pip_03")
	else:
		await chat_or_join("pip")

## has_canal: a canal has been dug on the farm (only known there).
func talk_ember(has_canal: bool) -> void:
	if not flag("ember_01"):
		await Hearts.play("ember_01")
	elif not flag("ember_02") and has_canal:
		await Hearts.play("ember_02")
	elif flag("ember_02") and not flag("ember_03") and not await _not_yet("ember"):
		await Hearts.play("ember_03")
	else:
		await chat_or_join("ember")

func talk_lumi() -> void:
	if not flag("lumi_01"):
		await Hearts.play("lumi_01")
	elif not flag("lumi_02") and not await _not_yet("lumi"):
		await Hearts.play("lumi_02")
	elif flag("lumi_02") and not flag("lumi_03") and not await _not_yet("lumi"):
		await Hearts.play("lumi_03")
	else:
		await chat_or_join("lumi")

func talk_bramble() -> void:
	if not flag("bramble_01"):
		await Hearts.play("bramble_01")
		return
	if not flag("bramble_02"):
		await Hearts.play("bramble_02")    # out of season it says so itself
		return
	if await Tale.birthday("bramble"):
		return
	if not flag("bramble_03") and not await _not_yet("bramble"):
		await Hearts.play("bramble_03")
	else:
		await chat_or_join("bramble")

# ---- chat, come along, go home ----

## What a word with her does once she is a friend. From heart 3 it also offers to ask her along.
## aside: asked over the shoulder with the companion button, wherever they are. No event starts that way: only chat, a gift, or
## sending her home.
func chat_or_join(id: String, aside := false) -> void:
	if not aside:
		if id == "pip" and await Hearts.pip_fair_talk():
			return
		if await Hearts67.errand(id):
			return
		if await Hearts.heart_talk(id):
			return
		if await Tale.birthday(id):
			return
		if id == "bramble" and Hearts89.bramble_apart():
			await turn("bramble_08.away")
			return
		if not G.can_join(id):
			await small_talk(id)
			return
	var here: bool = G.s["party"] == id
	var options := ["Chat", "Go home for now" if here else "Come along with me"]
	if not here and People.keeps_in(id):
		options.remove_at(1)     # Bramble does not go out in Spring
	if not G.s["basket"].is_empty() or not Tale.giftable(id).is_empty():
		options.append("Give her something")
	var pick := await choose(G.fairy_data(id)["name"], options)
	if pick == 0:
		await small_talk(id)
	elif options[pick] == "Give her something":
		await Tale.gift(id)
	elif here:
		G.s["party"] = ""
		await scene("join.leave." + id)
	else:
		G.s["party"] = id
		await lines([Story.line_at("join.ask." + id, 0), Story.one("join." + id)])
		# Each of these is said once: the button the first time anybody comes along, and what a fairy is good for the first time she does.
		if not flag("told_party"):
			set_flag("told_party")
			toast(text("join.note", {"button": Inp.label("party")}), 2600)
		if Perks.first_time(id):
			Fight.later(Stage.place, 2.8, func() -> void: toast(text("party.perk." + id), 3600))

## She has an event ready or under way, so she stays home for it and cannot be asked along.
func quest_busy(id: String) -> bool:
	var next: String = Hearts.waiting(id)
	return next != "" and not next in SELF_JOIN

var _calling := false
## A companion whose next event has just come ready cannot start it at Arabella's elbow: events begin at her own door. So she
## excuses herself without saying why and goes home, and everything after is her ordinary behaviour (the user's idea).
func home_call() -> void:
	var id: String = G.s["party"]
	if id == "" or _calling or not (quest_busy(id) or People.keeps_in(id)) or not (Stage.is_active("Farm") or Stage.is_active("Place")):
		return
	_calling = true
	var note := "party.note_waiting" if is_begun(Hearts.waiting(id)) else "party.note_asks"
	await lines([Story.one("party.home." + id)])
	G.s["party"] = ""
	if quest_busy(id):
		toast(text(note, {"name": Lang.t(G.fairy_data(id)["name"])}), 3600)
	_calling = false

## Has she asked, and is it under way? Not every event keeps a `_started` flag, so any flag of its own counts.
func is_begun(event_id: String) -> bool:
	for k: String in G.s["flags"]:
		if k.begins_with(event_id + "_") and k != event_id + "_planned" and G.s["flags"][k]:
			return true
	return false

## Arabella has decided on it herself, and nothing more has happened yet.
func only_planned(event_id: String) -> bool:
	return bool(flag(event_id + "_planned")) and not is_begun(event_id)

# ---- small talk ----

## Words fill the meter once a day. True when this filled it.
func warm(id: String, n: int) -> bool:
	if n <= 0:
		return false
	var full := G.add_aff(id, n)
	sound("affinity-full" if full else "affinity-up", 0.7)
	if full and G.in_season(id):
		toast(text("ready.note", {"name": Lang.t(G.fairy_data(id)["name"])}), 2600)
	return full

## The line she says the moment her meter fills: come and see me. Not when what she has in mind must wait for another season.
func ready_word(id: String, full: bool) -> void:
	if full and G.in_season(id):
		await lines([Story.one("ready." + id)])

## An event Arabella has already set her own mind on, before its season (Mornings.OWN_IDEAS): the Smoked Pepper Incident is her idea. Such an event is
## named in the menu from then on, and the neighbour does not announce that she is waiting for the season: it is not her plan.
func planned(id: String) -> bool:
	return bool(flag(str(G.next_event(id).get("id", "")) + "_planned"))

## Quests that nobody plans: Pip vanishes, wolves come, a letter goes to the wrong door. Before their season the neighbour cannot have
## anything "in mind", so she only enjoys the visit (wait.quiet.<name>), and Arabella does not count them as missed.
const NOBODYS_PLAN := ["pip_08", "bramble_05", "bramble_08"]

## Her next event belongs to another season, so the visit is an ordinary one. True out of season. When to come back she says at the
## end of the chat (_see_you).
func _not_yet(id: String) -> bool:
	if G.in_season(id):
		return false
	if planned(id):
		return true
	# Pep Talk after this year's Fair: it is Spring, so "wait for Spring" would be nonsense. Pip says the Fair is over.
	if id == "pip" and G.next_event("pip").get("id") == "pip_04" and G.season() == "Spring":
		if once_per_day("season_pip"):
			await turn("pip_04.fair.over")
		return true
	if str(G.next_event(id).get("id", "")) in NOBODYS_PLAN:
		if once_per_day("season_" + id):
			await turn("wait.quiet." + id)
		return true
	return true

## The last words of a chat: which season to come back in, when her next event belongs to another one. The first time for each event
## she says it at length (wait.season.<name>), and from then on in one line every few days (wait.bye.<name>.soon for the very next
## season, .later for one further off).
const REMIND_DAYS := 3
func _see_you(id: String) -> void:
	var next := str(G.next_event(id).get("id", ""))
	if next == "" or int(G.s["hearts"][id]) < 1 or G.in_season(id) or planned(id) or next in NOBODYS_PLAN:
		return
	var season := G.event_season(id)
	if season == G.season():      # Pep Talk after this year's Fair: Pip has her own words for that (_not_yet)
		return
	var today := int(G.s["day"])
	if not flag("season_told_" + next):
		await say_season("wait.season." + id, "said_wait_" + id, season)
	elif today - num("season_told_" + next) >= REMIND_DAYS:
		var ahead := posmod(G.SEASONS.find(season) - G.SEASONS.find(G.season()), 4)
		var kind := "soon" if ahead == 1 else "later"
		await say_season("wait.bye.%s.%s" % [id, kind], "said_bye_%s_%s" % [id, kind], season)
	else:
		return
	set_flag("season_told_" + next, today)

## The next written version of an exchange that names a season, with {season} filled in. The flag counts the versions said.
func say_season(id: String, counted_by: String, season: String) -> void:
	var versions := Story.rows(id)
	var n := num(counted_by)
	set_flag(counted_by, n + 1)
	if versions.is_empty():
		return
	var said: Array = []
	for row: Dictionary in versions[n % versions.size()]:
		var l := row.duplicate()
		l["text"] = str(row.get("text", "")).replace("{season}", Lang.t(season))
		said.append(l)
	await lines(said)

func small_talk(id: String) -> void:
	# Pip is in bed with a stomach full of pepper: the others have something to say about it.
	if id != "pip" and flag("pip_03_pranked") and not flag("pip_03") and once_per_day("pepper_" + id):
		await scene("pip_03.others." + id)
		return
	# Ember has not come out of her forge for days: the others have noticed too.
	if id != "ember" and People.ember_overworking() and once_per_day("overwork_" + id) and await turn("ember_04.others." + id):
		return
	var first := once_per_day("talk_" + id)
	var full := first and warm(id, 20)
	var hearts := int(G.s["hearts"][id])
	if hearts < 10 and G.s["aff"][id] >= 100:
		await _not_yet(id)
	# Asked a second time in a day with nothing new to do, she says so.
	if not first and hearts >= 3 and hearts < 10 and G.in_season(id) and not G.event_ready(id) and await turn("wait." + id):
		return
	if not await _special_talk(id, first) and not await _talk_of_the_day(id):
		await turn("talk.%s.%s" % [id, "bloom" if hearts >= 7 else ("thaw" if hearts >= 4 else "thorns")])
	await ready_word(id, full)
	await _see_you(id)

## Things that are said because of what has happened. True if one was said.
func _special_talk(id: String, first: bool) -> bool:
	var hearts := int(G.s["hearts"][id])
	# Once she has told Ember she was a pilot: each of these exchanges once, on a first chat of a day.
	var pilot := "talk.%s.pilot" % id
	if first and hearts >= 5 and flag("ember_05") and num("said_" + pilot) < Story.sets_of(pilot) and await turn(pilot):
		return true
	var vow := "talk.%s.vow" % id
	if hearts >= 10 and num("said_" + vow) < 1 and await turn(vow):
		return true
	if flag("true_form") and not flag("true_said_" + id):
		set_flag("true_said_" + id)
		await scene("talk.%s.true" % id)
		return true
	# After the good ending every other chat is about the Groove.
	if flag("groove"):
		var n := num("gt_" + id)
		set_flag("gt_" + id, n + 1)
		if n % 2 == 0 and await turn("talk.%s.groove" % id):
			return true
	return false

## Every other chat is about the day itself: the weather, the hour, the season, the farm, or one of the others.
func _talk_of_the_day(id: String) -> bool:
	var chats := num("st_" + id)
	set_flag("st_" + id, chats + 1)
	if chats % 2 == 0 or G.s["hearts"][id] < 2:
		return false
	var turn_no := chats / 2
	var about: Array = []
	if G.s["rain"]:
		about.append("snow" if G.season() == "Winter" else "rain")
	if G.is_night():
		about.append("night")
	elif G.s["minutes"] < 10 * 60:
		about.append("morning")
	about.append(G.season().to_lower())
	if Stage.is_active("Farm"):
		about.append("farm")
	var friends := G.FAIRIES.filter(func(f: String) -> bool: return f != id and G.s["hearts"][f] >= 2 and Story.has("talk.%s.about.%s" % [id, f]))
	if not friends.is_empty():
		about.append("about." + friends[turn_no % friends.size()])
	return await turn("talk.%s.%s" % [id, about[turn_no % about.size()]])
