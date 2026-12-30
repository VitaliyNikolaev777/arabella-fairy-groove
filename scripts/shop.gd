extends Node
## Counters and benches: everything bought, built or sold through a list. (Game/src/world/shop.ts)
## A row of stock is [item, how many, price, what it does].

## The price of the slot that brings the lunch basket to this size.
const BASKET_COST := [0, 0, 0, 300, 600, 1000, 1500, 2200]
const DEED_COST := 1500
const TEA_COST := 40
## Seeds Barnaby has in each season. Gift crops appear once their fairy has handed over the first packet.
const IN_SEASON := {
	"Spring": ["golden-glow-turnip", "pearl-peas", "sunberry", "copper-onion", "heart-beet"],
	"Summer": ["firepepper", "star-corn", "sunwheel-squash", "moonmelon", "copper-onion", "heart-beet", "golden-glow-turnip"],
	"Autumn": ["nightbell-aubergine", "moon-cabbage", "moonmelon", "sunwheel-squash", "star-corn", "golden-glow-turnip", "frost-carrot"],
	"Winter": ["frost-carrot", "frostbloom", "copper-onion"],
}
const GIFT := {"sunberry": "pip_01", "moon-cabbage": "lumi_01", "moonmelon": "lumi_01", "frost-carrot": "bramble_01", "frostbloom": "bramble_02"}

func _capital(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)

## "5 Pipes", "Sprinkler".
func _several(id: String, n: int) -> String:
	return ("%d " % n if n > 1 else "") + str(Defs.item(id)["name"]) + ("s" if n > 1 else "")

func _owned(id: String) -> String:
	return str(G.have(id)) if G.have(id) else ""

## Take the money, or say that there is not enough.
func _pay(cost: int) -> bool:
	if G.s["dew"] < cost:
		Sfx.play("ui-error")
		Hud.toast("Not enough Dew.")
		return false
	G.s["dew"] -= cost
	return true

# ---- Ember's bench and the Copperfall market ----
## What can be built: the same list at Ember's bench and, dearer, on the Copperfall market (`all`: nothing held back).
func _parts(all := false) -> Array:
	var known := func(gate: Variant) -> bool: return all or not gate or bool(G.flag(str(gate)))
	var out: Array = [
		["sprinkler", 1, 40 if G.flag("ember_02") else 60, "waters a 5 x 5 patch beside water or a live pipe"],
		["pipe", 5, 40, "carries pumped water anywhere, even under paths"],
		["brazier", 1, 150, "warms a square five tiles by five with itself in the middle (two tiles every way, corners too): no frost on crops there, no ice on canals there" if G.flag("ember_06")
			else "keeps frost off crops one tile every way (three by three) and ice off canals two tiles every way (five by five); Ember is still working on the reach"],
	]
	for f: Array in Defs.FITTINGS:
		if known.call(f[4] if f.size() > 4 else null):
			out.append([f[0], int(f[1]), int(f[2]), f[3]])
	for id in Defs.PUMPS:
		var d: Dictionary = Defs.PUMPS[id]
		if known.call(d.get("gate")):
			out.append([d["id"], 1, int(d["cost"]), d["text"]])
	return out

## A shelf of squares, one per thing, with what she already has in the corner.
func _counter(title: String, stock: Array, verb: String, sound: String) -> void:
	if verb == "Bought":   # a shop; Ember's bench is not one
		await Perks.at_counter()
		stock = stock.map(func(r: Array) -> Array: return [r[0], r[1], Perks.price(r[2])] + r.slice(3))
	var at := 0
	while true:
		var tiles: Array = stock.map(func(r: Array) -> Dictionary:
			return {"name": _several(r[0], r[1]), "icon": Defs.item(r[0]).get("icon", ""), "price": "%d Dew" % r[2], "text": _capital(r[3]) + ".", "count": _owned(r[0]), "dim": G.s["dew"] < r[2]})
		at = await Hud.shelf("%s  ·  %d Dew" % [title, G.s["dew"]], tiles, at)
		if at < 0:
			return
		var id: String = stock[at][0]
		var n: int = stock[at][1]
		if not _pay(stock[at][2]):
			continue
		Sfx.play(sound)
		if id == "pick":
			G.set_flag("has_pick")
			Hud.toast("Built a Pickaxe")
			return
		G.give(id, n)
		Hud.toast("%s %s%s" % [verb, "" if n > 1 else "a ", _several(id, n)])

func workbench() -> void:
	if not await Tale.use_workbench():
		return
	var stock := _parts()
	if not G.flag("has_pick"):
		stock.append(["pick", 1, 120, "breaks boulders and stumps"])
	if G.flag("pip_06_started") and not G.flag("pip_06"):   # the glasshouse frame, while it is wanted
		stock = Hearts67.FRAME_PARTS.filter(func(r: Array) -> bool: return G.have(r[0]) < r[1]) + stock
	if not G.flag("ember_02"):
		await _counter("Ember's workbench", stock, "Built", "craft")
		return
	while true:
		var pick: int = await Hud.choose("Ember's workbench", ["Leave", "Water parts and tools", "Sickle, aprons, charms and oils"])
		if pick == 0:
			return
		if pick == 1:
			await _counter("Ember's workbench", stock, "Built", "craft")
		else:
			await forge(1)

## Is Ember where Arabella is? On the farm in her hours, at her forge otherwise, or walking with her.
func ember_here() -> bool:
	if G.s["party"] == "ember":
		return true
	if Stage.is_active("Farm"):
		return People.on_farm("ember")
	return Stage.is_active("Place") and People.people_at(Stage.place_id(), Stage.layer()).any(func(s: Dictionary) -> bool: return s["who"] == "ember")

## A scene at one of her benches. Ember is not always standing at it (there is one on the farm and one at the forge): without her,
## only Arabella's own lines are said.
func _at_bench(id: String) -> void:
	if ember_here():
		await Story.scene(id)
		return
	var mine: Array = Story.rows(id).filter(func(e: Variant) -> bool: return e is Dictionary and e.get("who", "") == "Arabella" and e.get("text", "") != "")
	if not mine.is_empty():
		await Hud.say(mine)

## Gear for a fight. Better metal waits on Ember's trust; Copperfall sells all of it, dearer (`times` the price).
func forge(times: int) -> void:
	var asked := func(dew: int) -> int: return Perks.price(dew) if times > 1 else dew   # Copperfall is a shop, Ember's bench is not
	if times > 1:
		await Perks.at_counter()
	while true:
		var s := G.s
		var next: int = s["gear"]["sickle"] + 1
		var all := times > 1
		var goods: Array = []      # [id, price]; "" is the next sickle
		var tiles: Array = []
		var sickle: Array = []     # [name, price, what it does, picture]
		if next == 1 and (all or G.flag("ember_03")):
			sickle = ["Brass Sickle", 800, "+2 to every blow", "st-tools-sickle-brass"]
		elif next == 2 and (all or G.flag("ember_07")):
			sickle = ["Moonsteel Sickle", 2400, "+4 to every blow", "st-tools-sickle-moonsteel"]
		if not sickle.is_empty():
			var cost: int = asked.call(sickle[1] * times)
			goods.append(["", cost])
			tiles.append({"name": sickle[0], "price": "%d Dew" % cost, "text": sickle[2] + ".", "icon": sickle[3], "dim": s["dew"] < cost})
		for id: String in Defs.GEAR:
			var g: Dictionary = Defs.GEAR[id]
			var oil: bool = g["kind"] == "oil"
			if g["cost"] <= 0 or (G.have(id) and not oil):
				continue
			if not all and ((id == "apron-moonsteel" and not G.flag("ember_07")) or (id == "oil-light" and not G.flag("lumi_03"))):
				continue
			var cost: int = asked.call(g["cost"] * times)
			goods.append([id, cost])
			tiles.append({"name": g["name"], "icon": g["icon"], "price": "%d Dew" % cost, "text": _capital(g["text"]) + ".", "count": _owned(id) if oil else "", "dim": s["dew"] < cost})
		if tiles.is_empty():
			Hud.toast(Story.text("shop.note_nothing_to_forge"), 1600)
			return
		var pick: int = await Hud.shelf("Gear  ·  %d Dew" % s["dew"], tiles)
		if pick < 0:
			return
		var id: String = goods[pick][0]
		if not _pay(goods[pick][1]):
			continue
		if id == "":
			s["gear"]["sickle"] = next
			Sfx.play("forge-blade")
			if not all:   # Ember hands over her own work; Copperfall just sells it
				await _at_bench("gear.sickle-" + ("brass" if next == 1 else "moonsteel"))
			Hud.toast("Forged the %s." % sickle[0])
			continue
		G.give(id)
		Sfx.play("craft")
		var is_oil: bool = Defs.GEAR[id]["kind"] == "oil"
		if not all and is_oil and not G.flag("oil_explained"):
			G.set_flag("oil_explained")
			await _at_bench("gear.oil")
		Hud.toast("%s: %s from the menu, under Gear and oils." % [Defs.GEAR[id]["name"], "oil the blade" if is_oil else "put it on"], 2200)

## Copperfall sells every water part ready-made at three times the bench price, so nobody needs Ember's hearts for them.
func copper_market() -> void:
	while true:
		var pick: int = await Hud.choose("Copperfall market", ["Leave", "Pumps, pipes and fittings", "Sickles, aprons, charms and oils"])
		if pick == 0:
			return
		if pick == 1:
			await _counter("Copperfall market", _parts(true).map(func(r: Array) -> Array: return [r[0], r[1], r[2] * 3, r[3]]), "Bought", "buy")
		else:
			await forge(2)

# ---- Copperfall's stalls ----
## What a cooked dish costs at a stall: dearer than its makings, cheaper than going without.
func dish_price(id: String) -> int:
	var d: Dictionary = Defs.DISHES[id]
	var extra: float = d.get("maxHp") if d.get("maxHp") else 0
	return Perks.price(maxi(30, roundi((30 + d["heal"] * 4 + d["vigor"] * 1.2 + (70 if d.get("buff") else 0) + extra * 8) / 5) * 5))

## One of Copperfall's three hot-food stalls. Each cooks three things, and the three change with the day.
func food_stall(n: int) -> void:
	await Perks.at_counter()
	n = n % 3
	if G.once_per_day("stall_food_%d" % n):
		await Story.turn("stall.food." + ["skewers", "pies", "sweets"][n])
	var all: Array = Defs.DISHES.keys().filter(func(id: String) -> bool: return Defs.DISHES[id]["kind"] != "throw" and id != "remedy")
	var menu: Array = []
	for k in 3:
		var id: String = all[(int(G.s["day"]) * 3 + n * 5 + k * 7) % all.size()]
		if not id in menu:
			menu.append(id)
	var at := 0
	while true:
		var tiles: Array = menu.map(func(id: String) -> Dictionary:
			return {"name": Defs.DISHES[id]["name"], "icon": "st-food-" + id, "price": "%d Dew" % dish_price(id),
				"text": "%s. Goes to the lunch basket if there is room, the pantry if not." % _capital(Defs.DISHES[id]["text"]), "dim": G.s["dew"] < dish_price(id)})
		at = await Hud.shelf("%s  ·  %d Dew" % [["Skewers and broth", "The pie cart", "Sweet things"][n], G.s["dew"]], tiles, at)
		if at < 0:
			return
		var id: String = menu[at]
		if not _pay(dish_price(id)):
			continue
		Sfx.play("buy")
		Sfx.play("coin-small", 0.7)
		var room: bool = G.s["basket"].size() < G.s["basketSlots"] or G.s["basket"].any(func(k: Dictionary) -> bool: return k["id"] == id)
		G.stack_into(G.s["basket"] if room else G.s["pantry"], id, 99, 99)
		Hud.toast("%s: %s" % [Lang.t(Defs.DISHES[id]["name"]), Lang.t("in the lunch basket" if room else "sent home to the pantry")], 1800)

## The seed trader's wagon: whatever Barnaby does not have this season, at twice the price.
func seed_trader() -> void:
	await Perks.at_counter()
	Sfx.play("seed-drawer", 0.7)
	if G.once_per_day("stall_seeds"):
		await Story.turn("stall.seeds")
	var at := 0
	while true:
		var stock: Array = Defs.CROPS.keys().filter(func(id: String) -> bool:
			return not id in IN_SEASON[G.season()] and Defs.CROPS[id]["seed"] > 0 and not id in ["arabellas-scowl", "midwinter-bloom"] and (not GIFT.has(id) or bool(G.flag(GIFT[id]))))
		if stock.is_empty():
			Hud.toast(Story.text("shop.note_wagon_empty"), 1600)
			return
		var tiles: Array = stock.map(func(id: String) -> Dictionary:
			var c: Dictionary = Defs.CROPS[id]
			var grows := ", grows in %s" % c["seasons"] if c.get("seasons") else ""
			return {"name": "5 %s seeds" % c["name"], "icon": Defs.item("seed-" + id).get("icon", ""), "price": "%d Dew" % Perks.price(c["seed"] * 10),
				"text": "Ripe in %d days%s. Each sells for %d Dew." % [c["days"], grows, c["sell"]], "count": _owned("seed-" + id), "dim": G.s["dew"] < Perks.price(c["seed"] * 10)})
		at = await Hud.shelf("The seed wagon  ·  out of season, twice the price  ·  %d Dew" % G.s["dew"], tiles, mini(at, stock.size() - 1))
		if at < 0:
			return
		_buy_seeds(stock[at], Perks.price(Defs.CROPS[stock[at]]["seed"] * 10))

func _buy_seeds(id: String, cost: int) -> void:
	if not _pay(cost):
		return
	Sfx.play("buy")
	G.give("seed-" + id, 5)
	Hud.toast("Bought 5 %s seeds" % Defs.CROPS[id]["name"])

## The tea house: a pot of tea and an hour off her feet.
func tea_house() -> void:
	if G.once_per_day("tea_house_hello"):
		await Story.turn("stall.tea")
	if await Hud.choose(Story.text("shop.tea_ask", {"dew": G.s["dew"], "cost": Perks.price(TEA_COST)}), ["Not now", "Sit down"]) != 1:
		return
	if not _pay(Perks.price(TEA_COST)):
		return
	var s := G.s
	Sfx.play("buy")
	Sfx.play("tea-pour", 0.8)
	G.locked += 1
	await Hud.fade(true, 0.4)
	s["minutes"] = minf(23 * 60, s["minutes"] + 60)
	s["vigor"] = s["maxVigor"]
	s["hp"] = mini(s["maxHp"], int(s["hp"]) + 5)
	await Hud.fade(false, 0.4)
	G.locked -= 1
	await Hud.say([{"who": "Arabella", "face": "pout", "text": Story.any_of("stall.tea.after")}])

# ---- selling ----
## The whole harvest in the bag at the plain price.
func _harvest_worth() -> int:
	var sum := 0
	for id in G.s["inv"]:
		if Defs.CROPS.has(id):
			sum += G.have(id) * int(Defs.CROPS[id]["sell"])
	return sum

## Sell everything ripe. `bonus`: 1.1 across Barnaby's counter. Returns what it brought.
func sell_harvest(bonus := 1.0) -> int:
	var worth := roundi(_harvest_worth() * bonus * Hearts.sale_bonus())
	if worth == 0:
		return 0
	for id in G.s["inv"].keys():
		if Defs.CROPS.has(id):
			G.s["inv"].erase(id)
	G.s["dew"] += worth
	Sfx.play("coin")
	Hud.toast("Sold for %d Dew" % worth)
	if worth >= 200:
		Barks.react("coin", 1500)
	return worth

## Sell part of the harvest: pick a crop from a shelf of what is in the bag, then how many. Keeps what a quest or a recipe needs.
func sell_some(bonus := 1.0) -> void:
	var at := 0
	while true:
		var rate: float = bonus * Hearts.sale_bonus()
		var crops: Array = G.s["inv"].keys().filter(func(id: String) -> bool: return Defs.CROPS.has(id) and G.have(id) > 0)
		crops.sort()
		if crops.is_empty():
			Hud.toast(Story.text("shop.note_no_harvest"), 1400)
			return
		var tiles: Array = crops.map(func(id: String) -> Dictionary:
			var each := roundi(Defs.CROPS[id]["sell"] * rate)
			return {"name": Defs.CROPS[id]["name"], "icon": Defs.item(id).get("icon", ""), "count": str(G.have(id)), "price": "%d Dew" % each, "text": "%d Dew each. %d in the bag." % [each, G.have(id)]})
		at = await Hud.shelf("Sell by the piece  ·  %d Dew" % G.s["dew"], tiles, mini(at, crops.size() - 1), "sell")
		if at < 0:
			return
		await _sell_one_kind(crops[at], rate)

func _sell_one_kind(id: String, rate: float) -> void:
	var n := G.have(id)
	var price: int = Defs.CROPS[id]["sell"]
	var ways: Array = [["Sell 1", 1]]
	if n >= 5:
		ways.append(["Sell 5", 5])
	if n >= 2:
		ways.append(["Sell all but one", n - 1])
		ways.append(["Sell all %d" % n, n])
	var rows: Array = ["Back"] + ways.map(func(w: Array) -> String: return "%s (%d Dew)" % [w[0], roundi(price * w[1] * rate)])
	var pick: int = await Hud.choose("%s  ·  %d in the bag  ·  %d Dew each" % [Defs.CROPS[id]["name"], n, roundi(price * rate)], rows)
	if pick <= 0:
		return
	var k: int = ways[pick - 1][1]
	var worth := roundi(price * k * rate)
	G.give(id, -k)
	G.s["dew"] += worth
	Sfx.play("coin")
	Hud.toast("Sold %d for %d Dew" % [k, worth])
	# At Moss & Key, Barnaby remarks on the one kept back, once a day.
	if ways[pick - 1][0] == "Sell all but one" and Stage.place_id() == "shop" and G.once_per_day("barnaby_keeps_one"):
		await Story.turn("shop.barnaby.keeps-one")

## The handcart by the Manor door: sells the harvest and carries the plainest seeds.
func cart() -> void:
	var seeds: Array = [["golden-glow-turnip", 5, 50], ["copper-onion", 5, 50], ["pearl-peas", 3, 45], ["sunberry", 3, 54], ["firepepper", 3, 60], ["star-corn", 3, 75]]
	# Frostbloom grows in the Frost Hollow in any season, so once Bramble has given the first packet its seed rides the cart all year.
	if G.flag("bramble_02"):
		seeds.append(["frostbloom", 3, 90])
	await Perks.at_counter("cart")
	seeds = seeds.map(func(r: Array) -> Array: return [r[0], r[1], Perks.price(r[2])])
	while true:
		var rows: Array = ["Leave", "Sell the harvest (%d Dew)" % _harvest_worth(), "Sell by the piece"]
		for r in seeds:
			rows.append("Buy %d %s seeds (%d Dew)" % [r[1], Defs.CROPS[r[0]]["name"], r[2]])
		var pick: int = await Hud.choose("Handcart to Moss & Key  ·  %d Dew" % G.s["dew"], rows)
		if pick == 0:
			return
		if pick == 1:
			sell_harvest()
		elif pick == 2:
			await sell_some()
		elif G.s["dew"] < seeds[pick - 3][2]:
			Hud.toast("Not enough Dew.")
		else:
			G.s["dew"] -= seeds[pick - 3][2]
			Sfx.play("buy")
			G.give("seed-" + seeds[pick - 3][0], seeds[pick - 3][1])
			Hud.toast("Bought %d seeds" % seeds[pick - 3][1])

# ---- Moss & Key ----
## What Barnaby has on the seed shelves today.
func _barnabys_seeds() -> Array:
	var stock: Array = IN_SEASON[G.season()].filter(func(id: String) -> bool: return not GIFT.has(id) or bool(G.flag(GIFT[id])))
	# A quest never waits a year for a packet of seed: while it is open Barnaby orders the seed in, and the glasshouse grows it out of season.
	# The Frost Hollow grows frostbloom all year. Once Pip has named it he keeps Arabella's Scowl too, in the seasons it grows.
	var star_oil: bool = G.flag("lumi_08") and not G.flag("lumi_09")
	var ordered: Array = [
		["frostbloom", G.flag("bramble_02")],
		["nightbell-aubergine", G.flag("lumi_06_started") and not G.flag("lumi_06_ink")],
		["moon-cabbage", star_oil], ["star-corn", star_oil],
		["heart-beet", G.flag("bramble_04_started") and not G.flag("bramble_04")],
		["arabellas-scowl", G.flag("pip_10") and G.season() in Defs.CROPS["arabellas-scowl"]["seasons"]],
	]
	for o in ordered:
		if o[1] and not o[0] in stock:
			stock.append(o[0])
	return stock

## Barnaby's counter. Pays a tenth more than the handcart: no carriage. The shelves as squares: the till first, then this
## season's seed, then the odd things under the counter.
func moss_and_key() -> void:
	await Perks.at_counter("moss")
	var at := 0
	while true:
		var dew: int = G.s["dew"]
		var worth := roundi(_harvest_worth() * 1.1)
		var tiles: Array = [
			{"name": "Sell the harvest", "icon": "st-items-ledger", "price": "%d Dew" % worth, "text": Story.text("shop.barnaby_tenth"), "dim": worth == 0, "run": func() -> void: sell_harvest(1.1)},
			{"name": "Sell by the piece", "icon": "st-items-ledger", "price": "", "text": Story.text("shop.barnaby_piece"), "dim": worth == 0, "run": func() -> void: await sell_some(1.1)},
		]
		for id: String in _barnabys_seeds():
			var c: Dictionary = Defs.CROPS[id]
			var cost: int = Perks.price((c["seed"] if c["seed"] else 40) * 5)   # Arabella's Scowl began as a gift and has no price of its own
			tiles.append({"name": "5 %s seeds" % c["name"], "icon": Defs.item("seed-" + id).get("icon", ""), "price": "%d Dew" % cost,
				"text": "Ripe in %d days. Each sells for %d Dew." % [c["days"], c["sell"]], "count": _owned("seed-" + id), "dim": dew < cost, "run": _buy_seeds.bind(id, cost)})
		var slots: int = G.s["basketSlots"]
		if slots < 8:
			var basket := Perks.price(BASKET_COST[slots])
			tiles.append({"name": "A bigger lunch basket", "icon": "st-gear-basket-large", "price": "%d Dew" % basket,
				"text": "Room for %d dishes instead of %d." % [slots + 1, slots], "dim": dew < basket, "run": _buy_basket.bind(basket)})
		if G.flag("boss_blightcap") and not G.flag("orchard_deed"):
			# (Barnaby says it himself: the Council fixed that sum, and no staring by Bramble will move it.)
			tiles.append({"name": "The deed to the Orchard Rise", "icon": "st-gear-deed", "price": "%d Dew" % DEED_COST, "text": Story.text("shop.deed_about"), "dim": dew < DEED_COST, "run": _buy_deed})
		if not G.s["basket"].is_empty() and Story.has("gift.barnaby"):
			tiles.append({"name": "Give Barnaby something", "icon": "st-items-lunch-basket", "price": "a gift", "text": Story.text("shop.barnaby_gift"), "run": func() -> void: await Tale.gift_villager("barnaby")})
		at = await Hud.shelf("Moss & Key  ·  %s %d  ·  %d Dew" % [G.season(), G.day_of_season(), dew], tiles, mini(at, tiles.size() - 1))
		if at < 0:
			return
		await tiles[at]["run"].call()

func _buy_basket(cost: int) -> void:
	if not _pay(cost):
		return
	G.s["basketSlots"] += 1
	Sfx.play("buy")
	if not G.flag("basket_bought"):
		G.set_flag("basket_bought")
		await Story.scene("shop.basket")
	Hud.toast("The lunch basket now holds %d dishes." % G.s["basketSlots"])

func _buy_deed() -> void:
	if G.s["dew"] < DEED_COST:
		Sfx.play("ui-error")
		Hud.toast(Story.text("shop.note_deed_poor", {"cost": DEED_COST}), 2200)
		return
	var tags: Array = await Story.scene("deed.offer")
	if "wait" in tags:
		return
	G.s["dew"] -= DEED_COST
	Sfx.play("buy")
	G.set_flag("orchard_deed", int(G.s["day"]))
	Sfx.play("orchard-gate-creak")
	await Story.scene("deed.signed")
	Hud.toast(Story.text("shop.note_deed_signed"), 2600)
