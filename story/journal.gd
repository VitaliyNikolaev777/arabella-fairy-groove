extends Node
## What the journal says: a stack of cards for each neighbour and one for the sentence itself. (Game/src/story/journal.ts)
## The words are in story/text: `log.<event>` is Arabella's own line before and after each event, `log.main` hers on the main road,
## `journal.*` the plain ones. The pages are drawn by ui/journal_pages.gd.
##
## A card is { head, sub, text, state }; state is "done", "now" (under way or ready) or "wait" (not yet possible).

## Events the story itself ties to a season, whatever the season rule says: she will not go on with them in any other, begun or not.
const HARD := {"bramble_05": "Winter", "bramble_06": "Winter", "bramble_07": "Spring", "bramble_10": "Winter"}
## The three things all five did together, and the event after which each is spoken of.
const TOGETHER := [["all_03", "pip_01"], ["all_06", "all_03"], ["all_09", "all_06"]]

## The main road, in the order of `journal.road` and `log.main`: is this step behind her?
func _step_done(n: int) -> bool:
	match n:
		0: return bool(G.flag("intro"))
		1: return Achieve.counted("harvest") > 0 or G.s["hearts"]["pip"] >= 2
		2: return bool(G.flag("boss_blightcap"))
		3: return bool(G.flag("grotto_bottom"))
		4: return bool(G.flag("frost_bottom"))
		5: return bool(G.flag("boss_blightcap")) and bool(G.flag("grotto_bottom")) and bool(G.flag("frost_bottom"))
		6: return bool(G.flag("keep_seen_5")) or bool(G.flag("cleared"))
		7: return bool(G.flag("keep_seen_5")) or bool(G.flag("bramble_08")) or bool(G.flag("cleared"))
		8: return bool(G.flag("all_09"))
		_: return bool(G.flag("cleared"))

## What keeps the next step from being taken yet: "" when nothing does, a season, or LATER when only the story can open it. The journal must not
## send her where the way is still shut.
const LATER := "later"
func _step_waits(n: int) -> String:
	match n:
		2: return "" if G.flag("pip_05_started") else LATER        # the stair down opens with The Blight Root
		4: return "" if G.season() == "Winter" or int(G.s["day"]) > 84 else "Winter"   # the cave mouth, farm/targets.gd
		6, 7: return "" if Hearts89.keep_open() else LATER
		8: return LATER                                             # it comes by itself, when all four are close friends
	return ""

## The season this fairy's next event is waiting for, or "" when nothing but Arabella is keeping it.
func _event_season(f: String) -> String:
	if not G.in_season(f):
		return G.event_season(f)
	var hard: String = HARD.get(G.next_event(f).get("id", ""), "")
	return hard if hard != G.season() else ""

## The dish without which a talk begins nothing.
const DISH := {"lumi_03": "star-corn-soup", "bramble_03": "frosted-tea"}

## What this fairy's next event still waits for besides the season, in words, or "". The same rules as in story/talk.gd and the event itself:
## until then a talk is only small talk, and the journal must not call it ready.
func waits_for(f: String) -> String:
	var id := str(G.next_event(f).get("id", ""))
	if int(G.s["hearts"][f]) < 1 or G.flag(id + "_started"):
		return ""
	if id == "pip_02" and not G.flag("harvested"):
		return Story.text("journal.first_harvest")
	if id == "ember_02" and not (G.farm and G.farm.canal.has(1)):
		return Story.text("journal.first_canal")
	var dish := str(DISH.get(id, ""))
	if id == "pip_03":
		dish = "honey-tart" if G.flag("pip_03_pranked") else "pepper-jam"
	return Lang.t(Defs.DISHES[dish]["name"]) if dish != "" and not G.has_dish(dish) else ""

## Her own words about an event: line 0 while it is still to come, line 1 once it is over.
func _log(id: String, n: int) -> String:
	return str(Story.line_at("log." + id, n).get("text", ""))

func _card(head: String, sub: String, text: String, state: String) -> Dictionary:
	return {"head": head, "sub": sub, "text": text, "state": state}

## A fairy's cards, oldest first: every event so far, and the next one last.
func fairy_cards(f: String) -> Array:
	var out: Array = []
	var hearts := int(G.s["hearts"][f])
	for k in hearts:
		var e: Dictionary = G.fairy_data(f)["events"][k]
		out.append(_card("%d.  %s" % [e["heart"], Lang.t(e["title"])], str(e.get("when", "")), _log(e["id"], 1), "done"))
	var next := G.next_event(f)
	if next.is_empty():
		return out
	var season := _event_season(f)
	var begun := bool(G.flag(next["id"] + "_started"))
	var waits := waits_for(f)
	var ready := G.event_ready(f) and not G.too_soon(f) and waits == ""
	if hearts < 1:
		out.append(_card("%d.  ?" % next["heart"], "", Story.text("journal.card_not_met"), "wait"))
		return out
	var how: String
	if season != "":
		how = Story.text("journal.card_season", {"season": Lang.t(season)})
	elif begun:
		how = Story.text("journal.card_under_way")
	elif waits != "":
		how = Story.text("journal.card_season", {"season": waits})
	elif ready:
		how = Story.text("journal.card_ready")
	else:
		how = Story.text("journal.card_soon" if G.s["aff"][f] >= 70 else "journal.card_time")
	var hers := _log(next["id"], 0)
	# What to cook is worth reading while it is missing. The tart belongs to the day after the prank.
	var told := begun or ready or (season == "" and waits != "" and hearts == 2)
	if told and hers != "" and not (next["id"] == "pip_03" and not G.flag("pip_03_pranked")):
		how += "\n\"%s\"" % hers
	out.append(_card("%d.  %s" % [next["heart"], Lang.t(next["title"])], str(next.get("when", "")), how, "now" if season == "" and (begun or ready) else "wait"))
	return out

## The main road and the three things all five did together, oldest first. `goal` is what the screen says to do now.
func sentence_cards(goal: String) -> Array:
	var out: Array = []
	var road: Array = Story.texts("journal.road")
	var open := true   # the first step not done yet is the one she is on, if it can be taken; if not, there are friends to make meanwhile
	var ahead: Array = []
	for n in road.size():
		if _step_done(n):
			out.append(_card(road[n], "", _log("main", n), "done"))
		elif open:
			open = false
			var now := Story.text("journal.now", {"goal": Lang.t(goal)}) if goal != "" else ""
			var waits := _step_waits(n)
			if waits == "":
				out.append(_card(road[n], "", now, "now"))
			else:
				ahead.append(_card(Story.text("journal.between"), "", now if now != "" else _meanwhile(), "now"))
				if waits != LATER:
					ahead.append(_card(road[n], "", Story.text("journal.card_season", {"season": Lang.t(waits)}), "wait"))
	out.append_array(ahead)
	var titles: Array = Story.texts("journal.together_titles")
	for n in TOGETHER.size():
		var id: String = TOGETHER[n][0]
		if G.flag(id):
			out.append(_card(titles[n], Story.text("journal.all_five"), _log(id, 1), "done"))
		elif G.flag(TOGETHER[n][1]):
			out.append(_card(titles[n], Story.text("journal.all_five_later"), _log(id, 0), "wait"))
	if G.flag("ending_good"):
		out.append(_card(Story.text("journal.served"), "", Story.text("journal.served_text"), "done"))
	return out

## Who is ready for her or has begun something with her; with nobody waiting, a word of her own about a quiet day (`log.empty`).
func _meanwhile() -> String:
	var who: Array = []
	for f: String in G.FAIRIES:
		if G.s["hearts"][f] >= 1 and not G.next_event(f).is_empty() and fairy_cards(f)[-1]["state"] == "now":
			who.append("%s: %s" % [G.fairy_data(f)["name"], fairy_line(f)])
	if not who.is_empty():
		return "\n".join(who)
	var quiet: Array = Story.texts("log.empty")
	return "\"%s\"" % quiet[int(G.s["day"]) % quiet.size()] if not quiet.is_empty() else ""

## The line under a portrait on the journal's first page.
func fairy_line(f: String) -> String:
	var next := G.next_event(f)
	if next.is_empty():
		return Story.text("journal.line_all")
	if G.s["hearts"][f] < 1:
		return Story.text("journal.line_not_met")
	var season := _event_season(f)
	if season != "":
		return Story.text("journal.line_season", {"season": Lang.t(season)})
	if next["id"] == "pip_04" and G.flag("pip_04_pepped"):   # Pep Talk is done and ends at the Fair
		return Lang.t("waits for the Harvest Fair, Spring %d" % G.FAIR_DAY)
	if G.flag(next["id"] + "_started"):
		return Story.text("journal.line_under_way")
	var waits := waits_for(f)
	if waits != "":
		return Story.text("journal.line_season", {"season": waits})
	return Story.text("journal.line_ready" if G.event_ready(f) and not G.too_soon(f) else "journal.line_time")
