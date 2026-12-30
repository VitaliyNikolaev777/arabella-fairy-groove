extends Node
## The test bench, for whoever is polishing the game: jump to any friendship event, place, day or hour. In the pause menu of debug
## runs (last row), or F9. It changes the game being played: keep a real playthrough in another slot.

func _unhandled_key_input(e: InputEvent) -> void:
	if OS.is_debug_build() and e.is_pressed() and not e.is_echo() and e.physical_keycode == KEY_F9 and Stage.place and G.locked == 0 and not Hud.busy():
		open()

func open() -> void:
	while true:
		match await Hud.choose("Test bench  ·  it changes this playthrough; keep your real one in another slot", ["Back", "Play a friendship event", "Play any written scene", "Go somewhere", "Day, season and hour", "Hearts", "Gifts to herself", "Training hall", "Fighting: old rules or new, bodies drawn"]):
			0: return
			1: if await _event(): return
			2: await _scene()
			3: if await _go(): return
			4: await _time()
			5: await _hearts()
			6: await _give()
			7: if await _hall(): return
			8: await _rules()

## Make the valley as it would be when this event can start: the hearts and flags before it, a full meter, the right season.
func prepare(id: String) -> void:
	var f := id.get_slice("_", 0)
	var e := G.event_data(id)
	if e.is_empty():
		return
	for ev in G.fairy_data(f)["events"]:
		var before: bool = ev["heart"] < e["heart"]
		for k: String in G.s["flags"].keys():
			if k == ev["id"] or (k.begins_with(ev["id"] + "_") and not before):
				G.s["flags"].erase(k)
		if before:
			G.set_flag(ev["id"])
			G.set_flag(ev["id"] + "_day", int(G.s["day"]) - 1)
	G.s["hearts"][f] = int(e["heart"]) - 1
	G.s["aff"][f] = 100
	if id == "bramble_09":
		G.set_flag("bramble_08_day", int(G.s["day"]) - 7)   # the week she waits before going down
	if id == "ember_04":
		G.set_flag("ember_04_planned")   # it begins with Arabella's own decision (ember_04.plan), not with the meter
	var sn := G.event_season(f)
	if sn != "" and sn != G.season():
		set_season(sn)

func set_season(sn: String, day := 3) -> void:
	var y := (int(G.s["day"]) - 1) / 112 * 112
	var d := y + G.SEASONS.find(sn) * 28 + day
	G.s["day"] = d if d >= G.s["day"] else d + 112

func _event() -> bool:
	var f := await Hud.choose("Whose?", ["Back"] + G.FAIRIES.map(func(x: String) -> String: return x.capitalize()))
	if f == 0:
		return false
	var list: Array = G.fairy_data(G.FAIRIES[f - 1])["events"]
	var n := await Hud.choose("Which?", ["Back"] + list.map(func(e: Dictionary) -> String: return "%d  ·  %s" % [e["heart"], e["title"]]))
	if n == 0:
		return false
	var id: String = list[n - 1]["id"]
	var how := await Hud.choose("%s  ·  %s" % [list[n - 1]["title"], id], ["Back", "Make it ready and play it here and now", "Only make it ready, and find her myself"])
	if how == 0:
		return false
	prepare(id)
	if how == 1:
		await Hearts.play(id)
	else:
		await Stage.home()
	return true

func _scene() -> void:
	var groups: Array = []
	for id: String in Story.ids_under(""):
		var g := id.get_slice(".", 0)
		if not g in groups:
			groups.append(g)
	groups.sort()
	var g := await Hud.choose("Which file?", ["Back"] + groups)
	if g == 0:
		return
	var ids: Array = Story.ids_under(groups[g - 1] + ".")
	while true:
		var n := await Hud.choose(groups[g - 1] + ".json", ["Back"] + ids)
		if n == 0:
			return
		var id: String = groups[g - 1] + "." + ids[n - 1]
		if Story.has(id):
			if Story.rows(id)[0] is Array:
				await Story.turn(id)
			else:
				await Story.play(Story.rows(id))

func _go() -> bool:
	var places: Array = ["farm"] + Defs.PLACES.keys()
	var rooms: Array = Defs.ROOMS.keys()
	var n := await Hud.choose("Where to?", ["Back"] + places.map(func(x: String) -> String: return x.capitalize()) + rooms)
	if n == 0:
		return false
	n -= 1
	if n == 0:
		await Stage.home()
	elif n < places.size():
		if places[n] == "manor" or await Hud.choose(places[n].capitalize(), ["Outside", "Inside"]) == 1:
			await Stage.to_room(places[n])
		else:
			await Stage.to_place(places[n])
	else:
		await Stage.to_dungeon(rooms[n - places.size()])
	return true

func _time() -> void:
	var sn := await Hud.choose("Season", ["Leave it"] + G.SEASONS)
	if sn > 0:
		var days: Array = range(1, 29)
		set_season(G.SEASONS[sn - 1], 1 + await Hud.choose("Day", days.map(func(d: int) -> String: return str(d))))
	var h := await Hud.choose("Hour", ["Leave it", "06:00", "09:00", "12:00", "17:00", "19:30", "21:00", "23:00"])
	if h > 0:
		G.s["minutes"] = [0.0, 360.0, 540.0, 720.0, 1020.0, 1170.0, 1260.0, 1380.0][h]
	Hud.toast("Go through a door to see the change.", 1800)

func _hearts() -> void:
	var f := await Hud.choose("Whose?", ["Back"] + G.FAIRIES.map(func(x: String) -> String: return x.capitalize()))
	if f == 0:
		return
	var id: String = G.FAIRIES[f - 1]
	var n := await Hud.choose("Hearts", range(0, 11).map(func(x: int) -> String: return str(x)))
	for e in G.fairy_data(id)["events"]:
		if e["heart"] <= n:
			G.set_flag(e["id"])
			G.set_flag(e["id"] + "_day", int(G.s["day"]) - 1)
		else:
			G.s["flags"].erase(e["id"])
	G.s["hearts"][id] = n

func _give() -> void:
	while true:
		var ids: Array = Defs.ITEMS.keys()
		var n := await Hud.choose("Take", ["Back", "1000 Dew", "All recipes", "Full Health, Vigor and Wrath", "The four dungeon tools", "Put the dungeon tools back", "Who comes along"] + ids.map(func(x: String) -> String: return Defs.ITEMS[x]["name"]))
		match n:
			0: return
			1: G.s["dew"] += 1000
			2: G.s["recipes"] = Defs.DISHES.keys()
			3:
				G.s["hp"] = G.s["maxHp"]
				G.s["vigor"] = G.s["maxVigor"]
				G.s["wrath"] = 100
			4, 5:
				for f: String in ["has_pouch", "has_deep_can", "has_ice_shovel", "has_magnet_hoe"]:
					G.set_flag(f, n == 4)
			6:
				var who := await Hud.choose("Who comes along?", ["Nobody"] + G.FAIRIES.map(func(x: String) -> String: return x.capitalize()))
				G.s["party"] = "" if who == 0 else G.FAIRIES[who - 1]
			_:
				var id: String = ids[n - 7]
				if Defs.DISHES.has(id):
					G.stack_into(G.s["basket"], id, 3, G.s["basketSlots"])
				else:
					G.give(id, 5)

# ---- the training hall ----
## An empty hall under the Rootway to fight in: choose what comes in. She cannot fall there.
const HALL := "training"

func make_hall() -> void:
	if not Defs.ROOMS.has(HALL):
		var r: Dictionary = Defs.ROOMS["hollow-1"].duplicate(true)
		r["name"] = "Training hall"
		r["plan"] = ["#################", "#################", "#...............#", "#...............#", "#...#.......#...#", "#...............#", "#...............#", "#...............#", "#...#.......#...#", "#...............#", "#...............#", "######11111######"]
		r["fittings"] = [["torch", 4, 1], ["torch", 12, 1]]
		r["spawns"] = []
		r["exits"] = [{"to": "farm", "entry": [12, 20]}]
		for k in ["alone", "enter", "objective"]:
			r.erase(k)
		Defs.ROOMS[HALL] = r

func _hall() -> bool:
	make_hall()
	if Stage.kind() != "Dungeon" or Stage.place.room_id != HALL:
		await Stage.to_dungeon(HALL)
		await _fill_hall()
		return true
	return await _fill_hall()

func _fill_hall() -> bool:
	var sorts: Array = Feel.now.creatures.keys().filter(func(k: String) -> bool: return not k in Enemy.BOSSES)
	var n := await Hud.choose("What comes in?  ·  F9 brings this back", ["Nothing, thank you", "Send everything away", "Walk with somebody else"] + sorts.map(func(k: String) -> String: return "%s  ·  %s" % [k, Feel.creature(k)["style"]]))
	if n == 0:
		return true
	var d: Node = Stage.place
	if n == 1:
		for e: Enemy in d.enemies:
			e.queue_free()
		d.enemies = []
		return true
	if n == 2:
		var f := await Hud.choose("Who?", ["Nobody"] + G.FAIRIES.map(func(x: String) -> String: return x.capitalize()))
		G.s["party"] = "" if f == 0 else G.FAIRIES[f - 1]
		await Stage.to_dungeon(HALL)
		return true
	var many := 1 + await Hud.choose("How many?", ["1", "2", "3", "4", "5"])
	for i in many:
		var at: Vector2 = d._open_floor((3.5 + (i * 5 + 2) % 11) * Defs.TW, (3.0 + i % 3) * Defs.TH)
		d._spawn(sorts[n - 3], at.x, at.y)
	return true

## Nobody falls in the training hall.
func _process(_dt: float) -> void:
	if Stage.kind() == "Dungeon" and Stage.place.get("room_id") == HALL:
		if G.s["hp"] <= G.s["maxHp"] * 0.2:
			G.s["hp"] = G.s["maxHp"]
			G.s["vigor"] = G.s["maxVigor"]
			Hud.toast("You would have fallen there.", 1200)
	if Feel.draw and Stage.place and Stage.place.get_node_or_null("FightDrawing") == null:
		var x := FightDrawing.new()
		x.name = "FightDrawing"
		Stage.place.add_child(x)

## Every part of the new fighting by itself, for comparing. (Lasts until the game is closed; the lasting switches are in data/feel.tres.)
func _rules() -> void:
	var parts := {"hands": "Early presses, steps into blows", "answer": "Creatures answer back and take turns", "heft": "Pauses, pushes by weight, shake, rumble", "bodies": "Smooth walls, ways round things", "styles": "Every creature its own way", "spells": "The fairies' spells"}
	var at := 0
	while true:
		var keys := parts.keys()
		at = await Hud.choose("Fighting", ["Back", "All as it was before", "All new", "Draw bodies and reaches: %s" % ("on" if Feel.draw else "off")] + keys.map(func(k: String) -> String: return "%s: %s" % [parts[k], "new" if Feel.now.get(k) else "old"]), [], at)
		match at:
			0: return
			1, 2:
				for k in keys:
					Feel.now.set(k, at == 2)
			3:
				Feel.draw = not Feel.draw
				if not Feel.draw and Stage.place and Stage.place.get_node_or_null("FightDrawing"):
					Stage.place.get_node("FightDrawing").queue_free()
			_: Feel.now.set(keys[at - 4], not Feel.now.get(keys[at - 4]))
