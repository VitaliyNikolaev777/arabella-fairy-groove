class_name DungeonMap
extends RefCounted
## What is known of a dungeon: which rooms she has stood in, which doors are still shut, how many chests are left, and at which
## witchlights she has rested. The map in the pause menu (ui/map_page.gd) draws it, and the witchlights ask it for the way between them.

## The dungeons, and where each room is drawn on its page: [column, row]. A room that is in none of them has no map.
const PLACES := [
	{"title": "The Rootway", "rooms": {"rootway-1": [1, 3], "rootway-2": [1, 2], "rootway-store": [2, 2], "rootway-2b": [1, 1], "rootway-garden": [2, 1],
		"rootway-3": [1, 0], "hollow-1": [2, 0], "hollow-2": [3, 0], "vents-1": [2, 3], "vents-2": [3, 3]}},
	{"title": "Sunken Grotto", "rooms": {"grotto-1": [1, 1], "grotto-cistern": [2, 1], "grotto-2": [1, 0], "grotto-wheels": [2, 0], "grotto-dark": [3, 0],
		"grotto-3": [0, 1], "shrine-1": [0, 2], "shrine-2": [1, 2]}},
	{"title": "Frost Cavern", "rooms": {"frost-1": [0, 3], "frost-den": [1, 3], "frost-store": [1, 2], "frost-lake": [1, 1], "frost-wolf": [1, 0], "frost-2": [0, 2],
		"frost-3": [0, 1]}},
	{"title": "The scrap vault", "rooms": {"vault-1": [0, 1], "vault-2": [1, 1], "vault-store": [1, 0], "vault-crane": [2, 1], "vault-3": [2, 0]}},
	{"title": "The Underkeep", "rooms": {"keep-1": [0, 0], "keep-2": [1, 0], "keep-3": [2, 0], "keep-4": [3, 0], "keep-5": [4, 0], "warden-1": [3, 1], "gate-hall": [4, 1]}},
]

## The dungeon a room belongs to, or {}.
static func place_of(room: String) -> Dictionary:
	for p: Dictionary in PLACES:
		if p["rooms"].has(room):
			return p
	return {}

static func seen(room: String) -> bool:
	return bool(G.flag("entered_" + room))

## What a room is called on its own page: without the name of the dungeon in front.
static func short_name(room: String) -> String:
	var whole := Lang.t(str(Defs.ROOMS[room]["name"]))
	for mark: String in [": ", "："]:
		if whole.contains(mark):
			whole = whole.get_slice(mark, whole.get_slice_count(mark) - 1)
	var front := Lang.t(str(place_of(room)["title"]))
	if whole.begins_with(front) and whole.length() > front.length():
		whole = whole.substr(front.length()).lstrip(", 、")
	return whole.substr(0, 1).to_upper() + whole.substr(1)

## The real chests in a room that are still shut. Flowers, levers and shrines are opened the same way and are not counted.
static func chests(room: String) -> int:
	var hooks: Dictionary = RoomHooks.of(room).get("things", {})
	var n := 0
	var things: Variant = Defs.ROOMS[room].get("things")
	for t: Dictionary in (things if things is Array else []):
		var tex := str(t["tex"]) if t.get("tex") else "chest"
		if t["kind"] != "chest" or not (tex.contains("chest") or tex.begins_with("strongbox")):
			continue
		var at := "%d,%d" % [t["x"], t["y"]]
		var does: Dictionary = hooks.get("%s %s" % [at, t.get("label", "")], hooks.get(at, {}))
		if does.has("absent") and does["absent"].call():
			continue
		if not does.has("when") or does["when"].call():
			n += 1
	return n

## Is this way out shut for now? The keep's doors only ask first.
static func shut(room: String, digit: String) -> bool:
	var why: Variant = RoomHooks.of(room).get("need", {}).get(digit)
	var said := str(why.call()) if why is Callable else ""
	return said != "" and said != str(Hearts89.KEEP_ASK)

## Where the plan has the way out with this digit: the middle of its squares.
static func door_at(room: String, digit: String) -> Vector2:
	var plan: Array = Defs.ROOMS[room]["plan"]
	var sum := Vector2.ZERO
	var n := 0
	for y in plan.size():
		for x in str(plan[y]).length():
			if plan[y][x] == digit:
				sum += Vector2(x + 0.5, y + 0.5)
				n += 1
	return sum / n if n else Vector2(-1, -1)

## Everything the page draws. `at` is where she stands, in squares.
## { title, cols, rows, chests, rooms: [{ id, col, row, name, plan, pools, seen, here, chests, doors: [{ at, shut, up }], light, lit }],
##   links: [[room, square, room, square]] }; a square of (-1, -1) is the middle of a room she has not seen.
static func page(room: String, at: Vector2) -> Dictionary:
	var place := place_of(room)
	if place.is_empty():
		return {}
	var out := {"title": place["title"], "at": at, "chests": 0, "rooms": [], "links": []}
	var known: Array = place["rooms"].keys().filter(seen)
	var guessed := {}      # behind an open door, and not looked at yet
	var drawn := {}
	for id: String in known:
		var def: Dictionary = Defs.ROOMS[id]
		var doors: Array = []
		for i in def["exits"].size():
			var digit := str(i + 1)
			var where := door_at(id, digit)
			if where.x < 0:
				continue
			var goal := str(def["exits"][i]["to"])
			var closed := shut(id, digit)
			doors.append({"at": where, "shut": closed, "up": not Defs.ROOMS.has(goal)})
			if closed or not place["rooms"].has(goal):
				continue
			var far := Vector2(-1, -1)
			var pair := [id, goal]
			pair.sort()
			# rooms joined by two doors have two lines: the entry says which door on the other side is meant
			if goal in known:
				far = _nearest_door(goal, id, def["exits"][i]["entry"])
			else:
				guessed[goal] = true
			var name := "%s %s %s" % [pair, where if pair[0] == id else far, far if pair[0] == id else where]
			if not drawn.has(name):
				drawn[name] = true
				out["links"].append([id, where, goal, far])
		var pools: Dictionary = G.run[id]["pools"] if G.run.has(id) else (def["pools"] if def.get("pools") else {})
		var n := chests(id)
		out["chests"] += n
		var light := light_at(id)
		out["rooms"].append(_box(place, id, {"seen": true, "here": id == room, "chests": n, "doors": doors, "pools": pools, "light": light, "lit": bool(G.flag("witch_" + id))}))
	for id: String in guessed:
		out["rooms"].append(_box(place, id, {"seen": false, "here": false}))
	return out

static func _box(place: Dictionary, id: String, more: Dictionary) -> Dictionary:
	var b := {"id": id, "col": place["rooms"][id][0], "row": place["rooms"][id][1], "name": short_name(id) if more["seen"] else "?", "plan": Defs.ROOMS[id]["plan"]}
	b.merge(more)
	return b

static func _nearest_door(room: String, back: String, entry: Array) -> Vector2:
	var best := Vector2(-1, -1)
	for i in Defs.ROOMS[room]["exits"].size():
		if str(Defs.ROOMS[room]["exits"][i]["to"]) == back:
			var d := door_at(room, str(i + 1))
			var from := Vector2(float(entry[0]) + 0.5, float(entry[1]) + 0.5)
			if best.x < 0 or d.distance_to(from) < best.distance_to(from):
				best = d
	return best

# ---------------- from light to light ----------------
## The witchlight's square in a room, or (-1, -1).
static func light_at(room: String) -> Vector2i:
	for f: Array in Defs.ROOMS[room]["fittings"]:
		if str(f[0]) == "witchlight":
			return Vector2i(int(f[1]), int(f[2]))
	return Vector2i(-1, -1)

## The floor beside it, where she steps out.
static func beside_light(room: String) -> Array:
	var def: Dictionary = Defs.ROOMS[room]
	var taken := {}
	for f: Array in def["fittings"]:
		taken[Vector2i(int(f[1]), int(f[2]))] = true
	for t: Dictionary in (def["things"] if def.get("things") is Array else []):
		taken[Vector2i(int(t["x"]), int(t["y"]))] = true
	var l := light_at(room)
	for step: Vector2i in [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1)]:
		var c := l + step
		if not taken.has(c) and str(def["plan"][c.y])[c.x] == ".":
			return [c.x, c.y]
	return []

## The other witchlights of this dungeon she has rested at. Not to or from a room a story has her walk alone.
static func others(room: String) -> Array:
	var place := place_of(room)
	if place.is_empty() or _alone(room):
		return []
	return place["rooms"].keys().filter(func(id: String) -> bool: return id != room and G.flag("witch_" + id) and not _alone(id))

static func _alone(room: String) -> bool:
	var hooks := RoomHooks.of(room)
	return hooks.has("alone") and bool(hooks["alone"].call())
