extends StoryEvent
## Talking to anyone met away from the farm: the seven neighbours, strangers, and the four fairies in their yards.
## The words: meet.json (the first word with each), talk.json (talk.<who>, with .spring .rain .night .groove .after .true .year2,
## and talk.passerby), hint.json (hint.taste.<fairy>), look.json (look.home.<who>-<thing>), gossip.json. Called through Tale.

## The seven, and the painting of each one's place. Barnaby is always behind his counter.
const INSIDE := {
	"barnaby": "", "saffron": "bg-story-saffron-bakery-inside", "vesper": "bg-story-vesper-brewery-inside", "nerine": "bg-story-nerine-post-room-inside",
	"rivet": "bg-story-rivet-guildhall-inside", "maris": "bg-story-maris-office-inside", "chime": "bg-story-chime-loft-inside",
}
## Those whose place has a tune of its own.
const TUNES := ["saffron", "vesper", "nerine"]

## who: a neighbour, a fairy, or the name of a stranger's face. place: the yard or town they stand in.
func talk_at(who: String, place: String) -> void:
	if await Hearts67.errand(who, place):
		return
	if who == "saffron" and await _flour_bin():
		return
	if await _gossip(who):
		return
	# Ember has not come out of her forge for days: each of the others says so once.
	if who in ["saffron", "barnaby"] and People.ember_overworking() and not flag("overwork_" + who) and await turn("ember_04.others." + who):
		set_flag("overwork_" + who)
		return
	# Bramble's first event belongs to the first frost, on the farm. Until then she says the same few things wherever she is met.
	if who == "bramble" and (place == "shop" or (not flag("bramble_01") and not G.frosty())):
		await _bramble_before_frost(place)
	elif who == "pip":
		await Tale.talk_pip()
	elif who == "ember":
		await Tale.talk_ember(false)
	elif who == "bramble":
		await Tale.talk_bramble()
	elif who == "lumi":
		await _lumi_at_home()
	elif INSIDE.has(who):
		await _neighbour(who)
	else:
		await _stranger(who, place)

func _name(who: String) -> String:
	return who.capitalize()

## Windmill Day begins with Saffron's empty flour bin, not with a full friendship meter (the user's decision): she tells Arabella, and
## from then Pip will start the day.
func _flour_bin() -> bool:
	if G.next_event("pip").get("id") != "pip_07" or not G.in_season("pip") or flag("pip_07_asked") or flag("pip_07_started"):
		return false
	set_flag("pip_07_asked")
	await turn("pip_07.saffron")
	goal(text("pip_07.goal_saffron"))
	return true

## The valley has heard about the jam: Saffron and Barnaby each say so once, until the apology is made.
func _gossip(who: String) -> bool:
	if not flag("pip_03_pranked") or flag("pip_03") or flag("gossip_jam_" + who):
		return false
	for said: Array in Story.rows("gossip.pepper-jam"):
		if str(said[0].get("who", "")).to_lower() == who:
			set_flag("gossip_jam_" + who)
			await lines(said)
			return true
	return false

## Bramble at Moss & Key, at the Chalet or looking in at the farm, months before the frost: she can be met, and her events still wait for winter.
func _bramble_before_frost(place: String) -> void:
	if not flag("bramble_met"):
		var where := "meet.bramble_at_shop" if place == "shop" else ("meet.bramble_in_spring" if People.keeps_in("bramble") else "meet.bramble_at_home")
		await lines(Story.rows(where) + Story.rows("meet.bramble"))
		set_flag("bramble_met")
		return
	if place != "shop" and await turn("look.bramble." + ("farm" if place == "farm" else ("indoors" if People.keeps_in("bramble") else "doorstep"))):
		return
	await turn("talk.bramble.shop")

func _lumi_at_home() -> void:
	if not flag("lumi_01"):
		await scene("meet.lumi_by_day")
		return
	if not G.is_night() and Hearts.waiting("lumi") == "" and await turn("talk.lumi.day"):
		return
	await Tale.talk_lumi()

## Strangers talk about where they are, the weather, and whatever the valley is saying about Arabella this season.
func _stranger(who: String, place: String) -> void:
	var face := "st-villager-faces-" + who
	if not Tex.exists(face):   # the bakers, elders, guards and merchants were painted later, in a set of their own
		face = "st-villager-faces-2-" + who
	var other := ""
	if flag("groove") and randf() < 0.45:
		other = "talk.passerby.groove"
	elif place == "copperfall" and randf() < 0.5:
		other = "talk.passerby.copperfall"
	var words := Story.any_of(other) if other != "" else ""
	if words != "":
		await lines([{"who": "Passerby", "text": words, "key": face}])
		return
	var hearts := 0
	for f in G.FAIRIES:
		hearts += int(G.s["hearts"][f])
	var tags := ["normal", "absurd"]
	if place == "copperfall":
		tags.append("copperfall")
	if G.season() == "Winter":
		tags.append("winter")
	if int(G.s["seen"].get("fair", 0)) == int(G.s["day"]):
		tags.append("rumour-fair")
	else:
		tags.append("rumour-late" if hearts >= 28 else ("rumour-mid" if hearts >= 14 else "rumour-early"))
	var l: Dictionary = Story.tagged("talk.passerby", tags).pick_random()
	l["who"] = "Passerby"
	l["key"] = face
	await lines([l])

## One of the seven: a gift, a look round their place, or a word.
func _neighbour(who: String) -> void:
	var known := num("met_" + who)
	var options := ["Chat"]
	if who != "barnaby" and known > 0 and not G.s["basket"].is_empty():
		options.append("Give something from the basket")
	if INSIDE[who] != "" and known > 1 and Tex.exists(INSIDE[who]):
		options.append("Ask to see the place")
	if options.size() > 1:
		var pick := await choose(_name(who), options)
		if options[pick] == "Give something from the basket":
			await Tale.gift_villager(who)
			return
		if options[pick] == "Ask to see the place":
			await visit_home(who)
			return
	set_flag("met_" + who, known + 1)
	if known == 0:
		await scene("meet." + who)
	elif not (who == "saffron" and await _what_she_likes()) and not await _news(who, known):
		await turn("talk." + who)

## Saffron knows what everybody likes, and lets it slip one fairy at a time: the only list of favourites the game gives.
func _what_she_likes() -> bool:
	if not flag("pip_03"):
		return false
	for f: String in G.FAIRIES:
		if G.s["hearts"][f] < 1 or flag("taste_" + f):
			continue
		if not once_per_day("taste_hint"):
			return false
		set_flag("taste_" + f)
		await lines([Story.one("hint.taste." + f)])
		return true
	return false

## What has happened, the sky, the season: these take turns with the everyday rounds. n: how often they have talked. True if said.
func _news(who: String, n: int) -> bool:
	var id := "talk." + who
	# After the good ending each neighbour has one thing to say about it.
	if flag("ending_good") and not flag("said_%s.after" % id) and await turn(id + ".after"):
		return true
	if flag("true_form") and not flag("true_said_" + who):
		set_flag("true_said_" + who)
		await scene(id + ".true")
		return true
	if flag("groove") and n % 3 == 1 and await turn(id + ".groove"):
		return true
	var sky := ""
	if G.s["rain"]:
		sky = ".snow" if G.season() == "Winter" else ".rain"
	elif G.is_night():
		sky = ".night"
	elif G.s["day"] > 112:
		sky = ".year2"
	if n % 2 == 1 and sky != "" and once_per_day("sky_" + who) and await turn(id + sky):
		return true
	return n % 2 == 0 and once_per_day("season_" + who) and await turn("%s.%s" % [id, G.season().to_lower()])

## A look round a neighbour's place: the painting, and six things in it to look at.
func visit_home(who: String) -> void:
	var things: Array = Defs.META["story"]["villager-furniture"]["labels"].filter(func(l: String) -> bool: return l.begins_with(who + "-"))
	await painting(INSIDE[who], 500)
	if who in TUNES:
		mood("home-" + who)
	if not flag("inside_" + who):
		set_flag("inside_" + who)
		await scene("enter.home." + who)
	var at := 0
	while not things.is_empty():
		var tiles := things.map(func(l: String) -> Dictionary: return {"name": _thing(who, l), "icon": "st-villager-furniture-" + l, "text": _remark(l)})
		var pick: int = await Hud.shelf("%s's place" % _name(who), tiles, at, "look")
		if pick < 0:
			break
		at = pick
		if not await turn("look.home." + things[pick]):
			toast(_thing(who, things[pick]), 1200)
	await painting("")

## "saffron-dough-board" -> "Dough board"
func _thing(who: String, label: String) -> String:
	var words := label.substr(who.length() + 1).replace("-", " ")
	return words[0].to_upper() + words.substr(1)

## What she said of it, once she has looked.
func _remark(label: String) -> String:
	var id := "look.home." + label
	return str(Story.one(id).get("text", "")) if flag("said_" + id) else ""
