extends Node
## Cooking at the Manor and eating out of the lunch basket. (Game/src/world/food.ts)

## Hot dishes that warm a chill away.
const WARMING := ["spiced-stew", "onion-soup", "pea-broth", "star-corn-soup", "frosted-tea", "roast-turnip"]

func _dish(id: String) -> Dictionary:
	return Defs.DISHES[id]

func _dish_name(id: String) -> String:
	return Lang.t(_dish(id)["name"])

func _capital(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1)

func _can_cook(id: String) -> bool:
	var needs: Dictionary = _dish(id)["needs"]
	return needs.keys().all(func(k: String) -> bool: return G.have(k) >= needs[k])

## "2 Copper Onion (5), 1 Firepepper (0)": what it takes, and what is in the bag.
func _needs_text(id: String) -> String:
	var needs: Dictionary = _dish(id)["needs"]
	return ", ".join(needs.keys().map(func(k: String) -> String: return "%d %s (%d)" % [needs[k], Defs.item(k)["name"], G.have(k)]))

## How long a dish made on that day still keeps.
func _age(made: int) -> String:
	var left := Defs.FRESH_DAYS - (int(G.s["day"]) - made)
	return "eat today" if left <= 0 else "%d day%s left" % [left, "s" if left > 1 else ""]

# ---- the scullery ----
## Hold on the room so the result can be read: three seconds, or until a button is pressed. _let_go() comes only once the next
## thing is open, so the press that ends the wait cannot start anything else.
func _linger(seconds := 3.0) -> void:
	if not Hud.holding:
		Hud.holding = true
		G.locked += 1
	if Hud.auto.is_valid():
		return   # a scripted test reads nothing
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()
		if t > 0.35 and (Inp.pressed("interact") or Inp.pressed("use") or Inp.pressed("menu")):
			return

func _let_go() -> void:
	if Hud.holding:
		Hud.holding = false
		G.locked -= 1

## Cook a recipe she knows, or try what is in the bag and maybe learn a new one.
func cook() -> void:
	var at := 0
	while true:
		var s := G.s
		var known: Array = s["recipes"].filter(func(id: String) -> bool: return Defs.DISHES.has(id))
		var untried: Array = Defs.DISHES.keys().filter(func(id: String) -> bool: return not id in s["recipes"] and _can_cook(id))
		# Pictures, as at the workbench and the stalls: one tile per recipe she knows, dimmed when something is missing.
		var tiles: Array = []
		if not untried.is_empty():
			tiles.append({"name": "Try something new", "text": Story.text("food.try_new"), "price": "new"})
		for id: String in known:
			var ready := _can_cook(id)
			var kept: Array = s["pantry"].filter(func(k: Dictionary) -> bool: return k["id"] == id)
			tiles.append({"name": _dish(id)["name"], "icon": "st-food-" + id, "text": "%s.\nNeeds %s" % [_capital(_dish(id)["text"]), _needs_text(id)],
				"dim": not ready, "price": "" if ready else "missing", "count": str(kept[0]["n"]) if not kept.is_empty() else ""})
		if tiles.is_empty():
			_let_go()
			Hud.toast(Story.text("food.note_nothing_known"), 1800)
			return
		_let_go.call_deferred()   # after the shelf below has opened and holds the game itself
		at = await Hud.shelf("The Manor scullery  ·  cooked dishes go to the pantry", tiles, mini(at, tiles.size() - 1), "cook")
		if at < 0:
			return
		var id: String
		if not untried.is_empty() and at == 0:
			id = untried[0]
			s["recipes"].append(id)
			await Story.tell("food.new_dish", {"dish": _dish_name(id)})
		else:
			id = known[at - (0 if untried.is_empty() else 1)]
		if not _can_cook(id):
			Hud.toast(Story.text("food.note_missing"), 3000)
			await _linger()
			continue
		for k in _dish(id)["needs"]:
			G.give(k, -_dish(id)["needs"][k])
		G.stack_into(s["pantry"], id, 99, 99)
		Sfx.play("cook")
		G.set_flag("cooked_" + id, true)
		Achieve.check()
		# Flour from Pip's mill stretches anything that is eaten with a spoon or a fork.
		var two: bool = _dish(id)["kind"] == "food" and G.have("flour") > 0
		if two:
			G.give("flour", -1)
			G.stack_into(s["pantry"], id, 99, 99)
		Hud.toast(Story.text("food.note_cooked_two" if two else "food.note_cooked", {"dish": _dish_name(id)}), 3000)
		await _linger()

# ---- over a witchlight ----
## Dishes of a single ingredient that she knows and has the ingredient for.
func simple_dishes() -> Array:
	return G.s["recipes"].filter(func(id: String) -> bool: return Defs.DISHES.has(id) and _dish(id)["needs"].size() == 1 and _can_cook(id))

## One of them, straight into the lunch basket.
func cook_simple() -> void:
	var known := simple_dishes()
	var tiles: Array = known.map(func(id: String) -> Dictionary: return {"name": _dish(id)["name"], "icon": "st-food-" + id, "text": "%s.\nNeeds %s" % [_capital(_dish(id)["text"]), _needs_text(id)]})
	var at: int = await Hud.shelf(Story.text("dungeon.witchlight_cook"), tiles, 0, "cook")
	if at < 0:
		return
	var id: String = known[at]
	if not G.stack_into(G.s["basket"], id, 3, G.s["basketSlots"]):
		Hud.toast(Story.text("dungeon.witchlight_full"), 1800)
		return
	for k: String in _dish(id)["needs"]:
		G.give(k, -_dish(id)["needs"][k])
	Sfx.play("cook")
	G.set_flag("cooked_" + id, true)
	Achieve.check()
	Hud.toast(Story.text("dungeon.witchlight_cooked", {"dish": _dish_name(id)}), 1800)

## Move dishes between the pantry and the basket: two grids, as in the cellar.
func pack_basket() -> void:
	await Hud.larder(func(k: Dictionary) -> String: return "keeps" if _dish(k["id"]).get("keeps") else _age(k["made"]))

# ---- the lunch basket ----
## Basket buttons, read once a frame by whichever place Arabella is in.
func basket_input(p: Player, enemies: Array) -> void:
	var s := G.s
	var basket: Array = s["basket"]
	if basket.is_empty():
		if Inp.pressed("eat"):
			Hud.toast(Story.text("food.note_basket_empty"), 1600)
		return
	s["bslot"] = mini(s["bslot"], basket.size() - 1)
	if Inp.pressed("basket"):
		s["bslot"] = (s["bslot"] + 1) % basket.size()
		Sfx.play("ui-tool", 0.6)
	if not Inp.pressed("eat"):
		return
	var id: String = basket[s["bslot"]]["id"]
	var d := _dish(id)
	if d["kind"] == "throw":
		if p.act(0.25, "swing-2", _burst.bind(p, enemies, id)):
			Sfx.play("throw")
			G.take_from(basket, s["bslot"])
	elif p.act(0.9, "eat", _swallow.bind(p, id)):   # eating takes a moment, and she can be hit while she chews
		Sfx.play("drink" if d["kind"] == "drink" else "eat")
		G.take_from(basket, s["bslot"])

func _burst(p: Player, enemies: Array, id: String) -> void:
	Sfx.play("jar-burst")
	var n := int(Fight.throw_jar(p, enemies))
	Hud.toast(Story.text("food.note_jar" if n else "food.note_jar_missed", {"dish": _dish_name(id), "n": n}), 1200)

func _swallow(p: Player, id: String) -> void:
	var s := G.s
	if s["hp"] < s["maxHp"] / 10.0:
		Achieve.award("basket-save")
	G.eat_dish(id)
	if p.harm != "" and (id == "remedy" or (p.harm == "chilled" and id in WARMING)):
		p.cure("remedy")
	var b: Dictionary = Story.one("eat." + id)
	if not b.is_empty():
		Bark.say(p.world as Node, p.px, p.py, b["text"])
	var words := ["%s: %s." % [_dish_name(id), Lang.t(_dish(id)["text"])]]
	# Whoever walks with her gets a share: she hits harder for the rest of the day, and remembers it.
	var f: String = s["party"]
	if f != "" and G.once_per_day("fed_" + f):
		var fav := G.taste(f, id) == "love"
		s["seen"]["fav_" + f] = int(s["day"]) if fav else 0
		words.append(Story.text("food.note_favourite" if fav else "food.note_shared", {"who": Lang.t(f.capitalize())}))
		var full := G.add_aff(f, 30 if fav else 10)
		Sfx.play("affinity-full" if full else "affinity-up", 0.6)
		if full:
			words.append(Story.text("food.note_on_her_mind"))
		var l: Dictionary = Story.one("fed." + f, G.taste(f, id))
		if not l.is_empty():
			Bark.say(p.world as Node, p.px + 90, p.py + 40, l["text"], "#d8f0ff")
	Hud.toast(" ".join(words), 1900)
