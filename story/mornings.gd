extends StoryEvent
## What happens when Arabella wakes, in order. Called through Tale.morning() by the farm and the Manor.
## fainted: she was carried home the night before.  real: she has slept; false when she only comes home in the afternoon (then there
## is no post, no dream, and nothing else that belongs to a new day).

func morning(fainted := false, real := true) -> void:
	var post := Tale.post
	if real and not fainted:
		await _dream()
	if Stage.place and Stage.place.has_method("get_up"):
		await Stage.place.get_up()      # out of her bed, if that is where the night was spent
	if real:
		await _new_year()
	if fainted:
		var groan := Story.one("bark.arabella.faint")
		if not groan.is_empty():
			await lines([groan])
	if real:
		post.council_letter()
		await _missed_season()    # looked at before the new season's own events can begin
	await Hearts67.morning67()
	await Hearts89.morning89(real)
	if real:
		post.regular_post()
		if not fainted:
			post.flag_is_up()
	# Beaten by the Shadow: she wakes at home, and if anyone is close enough to her by now, she did not get there alone.
	if flag("fell_to_shadow"):
		set_flag("fell_to_shadow", 0)
		await Story.round_of("finale.fainted", 1 if G.FAIRIES.any(func(f: String) -> bool: return G.s["hearts"][f] >= 5) else 0)
	await _waiting_too_long()
	if real and await _five_years(fainted):
		return
	if real:
		await _the_way_down()
	if real and not fainted:
		await _own_ideas()
	if not fainted:
		_tip()
	await Hearts.part("pip_03", "saffron_calls")

## The quests Arabella decides on by herself, one thought a morning. The gate comes first, and then Ember: those two cannot wait.
const OWN_IDEAS := ["bramble_09", "ember_04", "pip_03", "lumi_03", "bramble_03"]
func _own_ideas() -> void:
	for id: String in OWN_IDEAS:
		if await Hearts.part(id, "plan", [], false):
			return

## The first morning of a new year: somebody has always left something at the door.
func _new_year() -> void:
	var years := (int(G.s["day"]) - 1) / 112
	if years < 1 or (int(G.s["day"]) - 1) % 112 != 0 or num("newyear") >= years:
		return
	# The scenes are told in order, one a year, and the later ones are about friends: the second waits until she knows all four and
	# Sprocket is built, the third until all four are close. However many years go by first.
	var scenes := Story.rows("newyear")
	var seen := num("newyear_seen") if flag("newyear_seen") else mini(num("newyear"), scenes.size())
	set_flag("newyear", years)
	var ready := seen == 0
	if seen == 1:
		ready = _everyone(1) and bool(flag("sprocket"))
	elif seen == 2:
		ready = _everyone(4)
	if ready and seen < scenes.size():
		mood("year-turns")
		await Story.play(scenes[seen])
		set_flag("newyear_seen", seen + 1)
	else:
		await turn("newyear.quiet")   # nothing new to tell: too few friends yet, or all three told already
	var gift := 100 * mini(years, 5)
	dew(gift)
	give("honey", 2)
	toast(text("newyear.note", {"dew": gift}), 2600)

func _everyone(hearts: int) -> bool:
	return G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] >= hearts)

## Some nights she dreams. The dreams change as the valley gets to her: the tags early, mid and late in dream.json.
func _dream() -> void:
	if G.s["day"] <= 3 or G.day_roll(int(G.s["day"]), 12) >= 0.22:
		return
	var sum := 0
	for f in G.FAIRIES:
		sum += int(G.s["hearts"][f])
	var time := "early" if sum < 12 else ("mid" if sum < 28 else "late")
	var dreams: Array = Story.rows("dream").filter(func(d: Array) -> bool: return d[0].get("tag", "") == time)
	dreams = dreams.filter(func(d: Array) -> bool: return not d[0].has("after") or flag(d[0]["after"]))
	var n := num("dream_" + time)
	if n >= dreams.size():
		return
	set_flag("dream_" + time, n + 1)
	G.s["seen"]["dreamt"] = int(G.s["day"])
	await Hud.fade(true, 0)
	# She is shown asleep, in a frame over the dark, while the dream is told. 101 is just over the black.
	var take_away: Callable = await Hud.panels([["st-arabella-story-asleep", 0.5, 0.3, 330, -2, 1.15]], 0, 101)
	await Story.play(dreams[n])
	take_away.call()
	await Hud.fade(false, 0.5)

## A friendship matter that belonged to the season just ended and was never begun: on the first morning of the next Arabella says
## it will wait a year, once for each (the user's request).
func _missed_season() -> void:
	var day := int(G.s["day"])
	if not G.SEASON_RULE.on or day <= 1 or (day - 1) % G.DAYS_PER_SEASON != 0:
		return
	var past: String = G.SEASONS[(day - 2) / G.DAYS_PER_SEASON % 4]
	for f: String in G.FAIRIES:
		var next := G.next_event(f)
		if next.is_empty() or G.s["hearts"][f] < 1 or G.event_season(f) != past or flag(next["id"] + "_started") \
				or next["id"] in Tale.talk.NOBODYS_PLAN:
			continue
		await Tale.talk.say_season("missed.season." + f, "missed_" + f, past)

## An event that has been waiting three days: she mutters where to go.
func _waiting_too_long() -> void:
	for f: String in G.FAIRIES:
		var next := G.next_event(f)
		if next.is_empty() or G.s["hearts"][f] < 3 or not G.event_ready(f) or G.too_soon(f):
			continue
		var id: String = next["id"]
		var since := num("open_" + id)
		if not since:
			set_flag("open_" + id, int(G.s["day"]))
			continue
		if (int(G.s["day"]) - since) % 3 != 0:
			continue
		# Before she has been asked, Arabella cannot know what the errand is: only that the fairy wants a word.
		var hint := Story.one("hint.planned." + id) if Tale.talk.only_planned(id) else Story.one("hint.stuck." + id) if Tale.talk.is_begun(id) else Tale.next_of("hint.word." + f)
		if not hint.is_empty():
			await lines([hint])
			return

## The five-year limit, when it is switched on in Settings: four warnings, and then the morning itself. True when she has gone down.
## limit.json has a second version of each for an Arabella nobody is close to (no neighbour above four hearts): .alone.
func _five_years(fainted: bool) -> bool:
	if not G.FIVE_YEARS.on or flag("cleared"):
		return false
	var left: int = G.FIVE_YEARS.day - int(G.s["day"])
	var alone := ".alone" if G.FAIRIES.all(func(f: String) -> bool: return G.s["hearts"][f] <= 4) else ""
	var warning: String = {28: "month", 7: "week", 2: "two", 1: "eve"}.get(left, "")
	if warning != "" and once_per_day("limit_" + warning):
		await turn("limit." + warning + alone)
	if left > 0 or fainted or not once_per_day("limit_morning"):
		return false
	mood("event-tense")
	await turn("limit.morning" + alone)
	set_flag("last_day")
	await Hud.fade(true, 0.6)
	await Stage.to_dungeon("gate-hall")
	await Hud.fade(false, 0.6)
	return true

## The way down is open and she has not gone: every fifth morning she says so. Once, on waking, and not after a dream.
func _the_way_down() -> void:
	if int(G.s["day"]) % 5 != 0 or flag("cleared") or int(G.s["seen"].get("dreamt", 0)) == int(G.s["day"]) or not once_per_day("keep_nag"):
		return
	if (flag("all_09") or flag("keep_seen_5")) and not flag("boss_empress-shadow"):
		await scene("remind.finale")
	elif Hearts89.keep_open() and not flag("keep_seen_1"):
		await scene("remind.underkeep")

## A tip in her own words, every third morning through the first weeks. Only what no first-time prompt (story/barks.gd) and no quest teaches
## (pep talks are Pip's to teach), and only once it is of use to her: hint.json has more lines than are said.
func _tips() -> Dictionary:
	var canals: bool = Achieve.farm_facts.canals > 0
	var below := bool(flag("taught_sickle"))      # she has been underground
	var known := G.FAIRIES.any(func(f: String) -> bool: return G.s["hearts"][f] >= 1)
	return {"affinity": known, "gate": canals, "witchlight": below, "elements": below, "stagnant": canals,
		"seasons": int(G.s["day"]) >= 20, "frost": G.season() in ["Autumn", "Winter"], "armour": below and G.can_join("ember"), "reservoir": canals, "oil": below}

func _tip() -> void:
	var day := int(G.s["day"])
	if day <= 1 or day > 35 or day % 3 != 0 or not Stage.is_active("Farm") or not once_per_day("morning_tip"):
		return
	var tips := _tips()
	for tag: String in tips:
		if tips[tag] and not flag("tip_" + tag):
			set_flag("tip_" + tag)
			var tip := Story.tagged("hint", [tag])
			if not tip.is_empty():
				Hud.hint("\"%s\"" % tip[0]["text"])
			return
