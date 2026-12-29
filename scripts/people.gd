extends Node
## Who is where. Everyone keeps hours; nothing here draws. (Game/src/world/people.ts)

## How many strangers stroll through each place by day.
const STROLLERS := {"shop": 2, "copperfall": 4, "pip": 1, "ember": 1, "lumi": 1, "bramble": 1}
const NAMES := {"pip": "Pip", "ember": "Ember", "lumi": "Lumi", "bramble": "Bramble", "barnaby": "Barnaby", "saffron": "Saffron", "nerine": "Nerine", "vesper": "Vesper", "rivet": "Rivet", "maris": "Maris", "chime": "Chime"}
## Nerine's round: a different doorstep each day.
const ROUND := ["pip", "shop", "ember", "lumi", "bramble"]

## Working hours on the farm in the early days: { pip: [6, 18], ... }. Outside them she is at home: in her yard until dusk, indoors after.
var HOURS: Dictionary:
	get: return Defs.HOURS

func is_night() -> bool:
	return G.is_night()

func is_day() -> bool:
	return G.s["minutes"] >= 6 * 60 and G.s["minutes"] < 18 * 60

## Frost comes every night from Autumn 22 to the end of winter.
func frosty(day := -1) -> bool:
	return G.frosty(day)

# ---- the fairies' habits ----
## Until her third event is done a fairy hovers around the new neighbour's farm. After it she lives at home and calls every third day.
func _settled(f: String) -> bool:
	return bool(G.flag(f + "_03")) and int(G.flag(f + "_03_day")) != int(G.s["day"])

func _calling(f: String) -> bool:
	return is_day() and G.day_of_season() % 3 == G.FAIRIES.find(f) % 3

func _at_work(f: String) -> bool:
	if not HOURS.has(f):
		return true
	return G.s["minutes"] >= HOURS[f][0] * 60 and G.s["minutes"] < HOURS[f][1] * 60

## Begun but not done yet.
func _open(event: String) -> bool:
	return bool(G.flag(event + "_started")) and not G.flag(event)

## After the Masterwork Ember has a place at the guild: two days in each week she spends the daylight in Copperfall's square
## (the user's decision). Not while a quest of hers is open, nor while she walks with Arabella.
func ember_at_guild() -> bool:
	return bool(G.flag("ember_09")) and is_day() and G.day_of_season() % 7 in [3, 6] and G.s["party"] != "ember" and not Hearts89.ember_missing() and not _open("ember_10")

## From the morning Arabella begins to wonder about her until the stew is eaten, Ember does nothing but work: at the anvil inside
## her forge day and night, no calls at the farm, no walks (the user's decision).
func ember_overworking() -> bool:
	return bool(G.flag("ember_04_planned") or G.flag("ember_04_started")) and not G.flag("ember_04")

## Pollen Season: Bramble is ill at home, indoors, day and night, from the first spring day after the Snow Orchard (whether or not
## she has been asked about it yet) until the last cup. Afterwards spring no longer keeps her in.
func bedridden() -> bool:
	return not G.flag("bramble_07") and (bool(G.flag("bramble_07_started")) or (G.season() == "Spring" and bool(G.flag("bramble_06"))))

## Bramble keeps to her rooms the whole Spring, day and night, and says nothing about why: Pollen Season tells it, and with the veil she
## walks about in Spring like anybody (the user's decision). Quests that place her elsewhere themselves still do.
func keeps_in(f: String) -> bool:
	return f == "bramble" and G.season() == "Spring" and not G.flag("spring_veil")

## Is this fairy standing on Arabella's farm right now?
func on_farm(f: String) -> bool:
	if G.s["party"] == f:
		return false
	if f == "lumi":
		# Her watch is in the field, every night; but while the telescope is being mended she keeps to her dome and waits there.
		return is_night() and not _open("lumi_07")
	if f == "pip":
		if _open("pip_02") or Hearts89.pip_missing() or int(G.flag("pip_03_pranked")) == int(G.s["day"]):
			return false
		return _calling(f) if _settled(f) else _at_work(f)
	if f == "ember":
		if Hearts89.ember_missing() or Hearts67.ember_at_bench() or ember_at_guild() or ember_overworking():
			return false
		return _calling(f) if _settled(f) else _at_work(f)
	# Bramble
	if keeps_in(f):
		return false
	if not G.flag("bramble_01"):   # she arrives with the first frost; before it she only looks in now and then, once they have met
		return frosty() or (bool(G.flag("bramble_met")) and _calling(f) and not _bramble_at_counter())
	if Hearts89.bramble_missing():
		return false      # The Warden's Letters and What the Demon Did: she is down at the gate, not out in the fields
	if bedridden():
		return false      # she keeps to her bed until the remedy has done its work
	if not _settled(f):
		return _at_work(f)
	return _calling(f) and not _bramble_at_counter()

## From the first Summer, long before the frost brings her to the farm, Bramble shops at Moss & Key every third day; and on the days she
## would look in at the farm too, until they have met.
func _bramble_shopping() -> bool:
	if G.flag("bramble_01") or frosty() or keeps_in("bramble") or not is_day() or G.s["party"] == "bramble":
		return false
	return G.day_of_season() % 3 == 1 or (_calling("bramble") and not G.flag("bramble_met"))

## The Cold Counter: she said to meet her at Moss & Key, so by day she waits outside it until the jars are sold.
func _bramble_at_counter() -> bool:
	return _open("bramble_04") and is_day()

## Is she in her own yard or house, and not at the farm, in the party or off on an errand?
func _at_home(f: String) -> bool:
	if on_farm(f) or G.s["party"] == f:
		return false
	match f:
		"pip": return not _open("pip_02") and not Hearts89.pip_missing()
		"ember": return not Hearts89.ember_missing() and not ember_at_guild()
		"bramble": return not _bramble_shopping() and not _bramble_at_counter() and not Hearts89.bramble_missing()
	return true

# ---- squares to stand on ----
## Cells Arabella can actually walk to from the way in: nobody may stand anywhere else, or they cannot be talked to.
var _reach: Dictionary = {}    # "pip:out" -> { cell number: true }
func _reachable(place: String, layer: String) -> Dictionary:
	var key := place + ":" + layer
	if _reach.has(key):
		return _reach[key]
	var l: Dictionary = Places.layer_of(place, layer)
	var got: Dictionary = {}
	var todo: Array = []
	for e in l["exits"]:
		todo.append(Vector2i(e[0], e[1]))
		todo.append(Vector2i(e[0], e[1] - 1))
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var k: int = c.y * int(l["w"]) + c.x
		if got.has(k) or not _standable(l, c.x, c.y):
			continue
		got[k] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			todo.append(c + d)
	_reach[key] = got
	return got

## Floor, with nothing on it that is in the way, and not under the house.
func _standable(l: Dictionary, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= l["w"] or y >= l["h"]:
		return false
	if int(l["ground"][y][x]) < 0 or int(l["ground"][y][x]) == Defs.M["pond"] or Places.under_fountain(l, x, y) or Places.under_house(l, x, y):
		return false
	var p: String = Places.prop_at(l, x, y)
	return p == "" or p in Places.FLAT

## The nearest cell to (x, y) that somebody can stand on: floor, nothing on it, not under the house, not the way out.
func _nearest(place: String, layer: String, x: int, y: int, taken: Array) -> Vector2i:
	var l: Dictionary = Places.layer_of(place, layer)
	var walk := _reachable(place, layer)
	for r in 12:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and _good_spot(l, walk, x + dx, y + dy, taken):
					return Vector2i(x + dx, y + dy)
	return Vector2i(x, y)

func _good_spot(l: Dictionary, walk: Dictionary, x: int, y: int, taken: Array) -> bool:
	if x < 1 or y < 1 or x >= l["w"] - (1 if l.has("house") else 0) or y >= Places.lowest(l) or not _standable(l, x, y):
		return false
	for e in l["exits"]:
		if e[0] == x and absi(e[1] - y) <= 1:
			return false
	if l.has("house") and l["house"]["door"][0] == x and l["house"]["door"][1] == y:
		return false
	if not walk.is_empty() and not walk.has(y * int(l["w"]) + x):
		return false
	return not taken.any(func(t: Dictionary) -> bool: return t["x"] == x and t["y"] == y)

## Where the anvil stands in a layer, as [x, y], or [] if it has none.
func anvil_of(l: Dictionary) -> Array:
	for y in l["h"]:
		for x in l["w"]:
			if Places.prop_at(l, x, y) == "anvil":
				return [x, y]
	return []

# ---- everyone at a place ----
## Everyone to draw at a place right now: a list of { who, name, layer, x, y } and, for those who stroll, roam: [from x, to x].
func people_at(place: String, layer: String) -> Array:
	var def: Dictionary = Defs.PLACES[place]
	var out: Array = []
	var put := func(who: String, l: String, x: int, y: int) -> void:
		if l == layer:
			var c := _nearest(place, l, x, y, out)
			out.append({"who": who, "name": NAMES[who], "layer": l, "x": c.x, "y": c.y})
	var door: Array = def["out"]["house"]["door"] if def["out"].has("house") else [0, 0]
	if place in G.FAIRIES and _at_home(place) and not (place == "lumi" and G.flag("lumi_05_posts")):
		# Out in the yard by day, indoors after dark. Lumi sleeps through the day indoors.
		var yard_anvil := anvil_of(def["out"])
		var room_anvil := anvil_of(def["in"])
		if place == "ember" and is_day() and not ember_overworking() and not yard_anvil.is_empty():
			put.call(place, "out", yard_anvil[0] - 1, yard_anvil[1])   # at home she is at her anvil, not by the door
		elif place == "ember" and not room_anvil.is_empty():
			put.call(place, "in", room_anvil[0] - 1, room_anvil[1])
		elif is_day() and place != "lumi" and not (place == "bramble" and (bedridden() or keeps_in(place))):
			# Bramble is the tallest: at the door her head would be behind the frame at the top of the screen, so she stands further down.
			put.call(place, "out", door[0] + (3 if place == "bramble" else 2), door[1] + (3 if place == "bramble" else 0))
		else:
			put.call(place, "in", 3, 3)
	# While her watch posts are dark Lumi waits in her yard, day or night: the talk when they are lit happens out there.
	if place == "lumi" and G.flag("lumi_05_posts"):
		put.call("lumi", "out", door[0] + 1, door[1] + 1)
	if place == "shop":
		put.call("barnaby", "in", 3, 3)   # in front of his counter, not behind it where the stall hid him
		if is_day():   # clear of the stall, whose awning covered her
			put.call("saffron", "out", door[0] - 3, door[1])
			if G.day_of_season() % 2 == 0:
				put.call("vesper", "out", door[0] + 2, door[1])
		if _bramble_shopping() or _bramble_at_counter():
			put.call("bramble", "out", door[0] - 1, door[1])
		if is_day() and Hearts67.chime_visiting():
			put.call("chime", "out", door[0] - 1, door[1] + 2)
	if place == "copperfall":
		put.call("rivet", "out", 4, 8)
		put.call("maris", "out", 14, 6)
		put.call("chime", "out", 8, 6)
		if ember_at_guild():
			put.call("ember", "out", 10, 7)
	if is_day() and ROUND[int(G.s["day"]) % ROUND.size()] == place:
		var way: Array = def["out"]["exits"][0]
		put.call("nerine", "out", way[0] - 2, way[1] - 2)
	if layer == "out" and is_day():
		_add_strollers(place, out)
	return out

# ---- passers-by ----
## Different faces each day, on the open rows of the yard. Never behind or beside a house: nobody can be talked to back there, and
## the roof hides them. Nobody strolls over a sown field: where a yard has a road or paving, passers-by keep to it.
func _add_strollers(place: String, out: Array) -> void:
	var many: int = STROLLERS.get(place, 0)
	var all: Array = Defs.META.get("villagers", [])
	if many == 0 or all.is_empty():
		return
	var l: Dictionary = Defs.PLACES[place]["out"]
	var seed_ := int(G.s["day"]) * 7 + place.length() * 13
	var first_row: int = l["house"]["door"][1] if l.has("house") else 1
	var rows: Array = []
	for y in range(first_row, Places.lowest(l)):
		if _run_of(func(x: int) -> bool: return _open_ground(place, l, x, y), l, 0).size() >= 5:
			rows.append(y)
	var roads: Array = rows.filter(func(y: int) -> bool: return _run_of(func(x: int) -> bool: return _stroll_ground(place, l, x, y) and _is_road(l, x, y), l, 0).size() >= 5)
	var on_road := roads.size() >= many
	if on_road:
		rows = roads
	# The longest stretch of a row that can be strolled along, from column min_x on: its columns.
	var longest := func(y: int, min_x: int) -> Array:
		return _run_of(func(x: int) -> bool: return _stroll_ground(place, l, x, y) and (not on_road or _is_road(l, x, y)), l, min_x)
	for i in many:
		if rows.is_empty():
			break
		var y: int = rows.pop_at((seed_ + i * 5) % rows.size())
		var run: Array = longest.call(y, 0)
		# At Moss & Key the second of the two keeps to the right half of the yard, so they are not both on one side.
		if place == "shop" and i == 1:
			var half := ceili(l["w"] / 2.0)
			for r: int in [y] + rows:
				var right: Array = longest.call(r, half)
				if right.size() >= 3 and not _somebody_on(out, r, right):
					y = r
					run = right
					break
		# Somebody is on that line already: another line will do.
		while (run.size() < 3 or _somebody_on(out, y, run)) and not rows.is_empty():
			y = rows.pop_at((seed_ + i * 5) % rows.size())
			run = longest.call(y, 0)
		if run.is_empty() or _somebody_on(out, y, run):
			continue
		var a: int = run[0]
		var b: int = run[-1]
		out.append({"who": all[(seed_ + i * 3) % all.size()], "name": "Passerby", "layer": "out", "x": a + (seed_ + i) % (b - a + 1), "y": y, "roam": [a, b]})

func _somebody_on(out: Array, y: int, run: Array) -> bool:
	return out.any(func(s: Dictionary) -> bool: return s["y"] == y and s["x"] >= run[0] and s["x"] <= run[-1])

## The longest unbroken run of columns for which `good` holds, as a list of x.
func _run_of(good: Callable, l: Dictionary, min_x: int) -> Array:
	var best: Array = []
	var run: Array = []
	for x in range(min_x, int(l["w"])):
		if good.call(x):
			run.append(x)
			if run.size() > best.size():
				best = run.duplicate()
		else:
			run = []
	return best

## Walkable, empty, and clear of the doorstep and the way out.
func _open_ground(place: String, l: Dictionary, x: int, y: int) -> bool:
	if not _reachable(place, "out").has(y * int(l["w"]) + x) or Places.prop_at(l, x, y) != "":
		return false
	if not l.has("house"):
		return true
	return absi(x - int(l["house"]["door"][0])) > 1 and not l["exits"].any(func(e: Array) -> bool: return absi(int(e[0]) - x) <= 1)

func _stroll_ground(place: String, l: Dictionary, x: int, y: int) -> bool:
	var g := int(l["ground"][y][x])
	return g != Defs.M["tilled"] and g != Defs.M["watered"] and _open_ground(place, l, x, y)

func _is_road(l: Dictionary, x: int, y: int) -> bool:
	return int(l["ground"][y][x]) in [Defs.M["path"], Defs.M["stone"]]
