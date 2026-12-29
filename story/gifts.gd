extends StoryEvent
## Giving things: to the four fairies and to the neighbours. One gift a day counts; a second is turned down kindly.
## The words: gift.json (gift.<who> with the tags love, like, plain, dislike, hate; gift.<fairy>.<thing>; gift.full.<who>;
## gift.hand_over, what Arabella says), react.json. Called through Tale.

## How a fairy takes a particular thing. What is not listed she likes; her favourite dish is in Defs.FAVOURITE.
const FEEL := {
	"pip": {"sunberry": "love", "firepepper": "dislike", "pepper-jam": "dislike"},
	"ember": {"firepepper": "love", "frosted-tea": "dislike", "frostbloom": "dislike"},
	"lumi": {"moon-cabbage": "love", "pepper-jam": "dislike", "copper-onion": "dislike"},
	"bramble": {"frost-carrot": "love", "frostbloom": "love", "firepepper": "dislike", "pepper-jam": "dislike"},
}
## How much a gift warms her.
const WARMTH := {"love": 50, "like": 25, "dislike": 0}
## What the neighbours think of a dish: one they love, one they cannot stand, and the rest is welcome.
const VILLAGER_TASTE := {
	"barnaby": ["honey-tart", "spiced-stew"], "saffron": ["spiced-stew", "frosted-tea"], "nerine": ["star-corn-soup", "beet-jam"],
	"vesper": ["frosted-tea", "honey-tart"], "rivet": ["squash-pie", "cabbage-rolls"], "maris": ["cabbage-rolls", "spiced-stew"],
	"chime": ["beet-jam", "star-corn-soup"],
}

## Things in the bag (not dishes) that she has a particular answer for.
func giftable(id: String) -> Array:
	return G.s["inv"].keys().filter(func(k: String) -> bool: return have(k) > 0 and not Defs.DISHES.has(k) and Story.has("gift.%s.%s" % [id, k]))

func _fed_today(who: String) -> bool:
	return int(G.s["seen"].get("gift_" + who, 0)) == int(G.s["day"])

## One thing to eat a day is all they will take: the second is turned down before anything leaves the basket.
func _declines(who: String) -> void:
	if not await turn("gift.full." + who):
		await turn("gift.full.villager")

## The dishes in the lunch basket, for a question.
func _dishes() -> Array:
	return G.s["basket"].map(func(k: Dictionary) -> String: return "%s (%d)" % [Defs.DISHES[k["id"]]["name"], k["n"]])

## Give a fairy something from the basket or the bag.
func gift(id: String) -> void:
	if _fed_today(id):
		await _declines(id)
		return
	var dishes := _dishes()
	var things := giftable(id)
	var options := ["Never mind"] + dishes + things.map(func(k: String) -> String: return "%s (%d)" % [Defs.item(k)["name"], have(k)])
	var pick := await choose("Give which?", options)
	if pick == 0:
		return
	if pick > dishes.size():
		await _give_thing(id, things[pick - 1 - dishes.size()])
	else:
		await _give_dish(id, pick - 1)

func _give_thing(id: String, what: String) -> void:
	give(what, -1)
	sound("gift")
	await turn("gift.%s.%s" % [id, what])
	Barks.react("gift-given", 500)
	await _thanks(id, FEEL[id].get(what, "like"))

func _give_dish(id: String, at: int) -> void:
	var dish: String = G.s["basket"][at]["id"]
	# Pip knows that jar. Offered again after the apology it is a joke between them, and a kind one: nothing is handed over and
	# the jar goes back in the basket (the user's request).
	if id == "pip" and dish == "pepper-jam" and flag("pip_03"):
		await scene("gift.pip.pepper-jam.again")
		return
	var how: String = FEEL[id].get(dish, G.taste(id, dish))
	G.take_from(G.s["basket"], at)
	var here_you_are := Story.one("gift.hand_over", how)
	var own_scene := "gift.%s.%s" % [id, dish]
	if Story.has(own_scene):
		await lines([here_you_are])
		await scene(own_scene)
	else:
		await lines([here_you_are, Story.one("gift." + id, how)])
	sound("gift")
	var after := Story.one("react.gift." + id, how)
	if not after.is_empty():
		await lines([after])
	Barks.react("gift-given", 500)
	await _thanks(id, how)

func _thanks(id: String, how: String) -> void:
	if not once_per_day("gift_" + id):
		toast(text("gift.note_enough"), 1400)
		return
	await Tale.ready_word(id, Tale.warm(id, WARMTH[how]))

## Give a neighbour a dish. Every fifth welcome gift they press some Dew into her hand.
func gift_villager(who: String) -> void:
	if _fed_today(who):
		await _declines(who)
		return
	var pick := await choose("Give which?", ["Never mind"] + _dishes())
	if pick == 0:
		return
	var dish: String = G.s["basket"][pick - 1]["id"]
	var taste: Array = VILLAGER_TASTE.get(who, ["", ""])
	var how := "like"
	if dish == taste[0]:
		how = "love"
	elif dish == taste[1]:
		how = "hate"
	elif Defs.DISHES[dish].get("keeps"):
		how = "plain"
	G.take_from(G.s["basket"], pick - 1)
	sound("gift")
	var said := Story.one("gift." + who, how)
	if said.is_empty():
		said = Story.one("gift." + who)
	if not said.is_empty():
		await lines([said])
	if not once_per_day("gift_" + who):
		toast(text("gift.note_enough"), 1400)
		return
	if how == "hate":
		return
	var before := num("vf_" + who)
	var now := before + (2 if how == "love" else 1)
	set_flag("vf_" + who, now)
	if now / 5 > before / 5:
		var back := 60 + 20 * (now / 5)
		dew(back)
		toast(text("gift.note_dew", {"dew": back}), 2600)
