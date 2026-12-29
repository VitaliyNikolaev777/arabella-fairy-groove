extends "res://ui/games/two_grids.gd"
## The seed cellar under the Manor: her bag on the left, what is put by on the right. Only crops and seed keep down there.

func _init() -> void:
	super()
	if not G.s.has("cellar"):
		G.s["cellar"] = {}

func _store(n: int) -> Dictionary:
	return G.s["cellar"] if n else G.s["inv"]

func stacks(n: int) -> Array:
	var ids: Array = _store(n).keys().filter(func(id: String) -> bool: return _store(n)[id] > 0 and (n == 1 or Defs.item(id)["kind"] in ["crop", "seed"]))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var x := Defs.item(a)
		var y := Defs.item(b)
		return x["name"].nocasecmp_to(y["name"]) < 0 if x["kind"] == y["kind"] else x["kind"] < y["kind"])
	return ids.map(func(id: String) -> Dictionary: return {"id": id, "n": _store(n)[id]})

func heading(n: int) -> String:
	return "The cellar" if n else "Her bag"
func nothing_here(n: int) -> String:
	return "Nothing put by yet." if n else "No crops or seed in the bag."

func shift(all: bool) -> void:
	var id: String = chosen()["id"]
	var from := _store(side)
	var to := _store(1 - side)
	var n: int = from[id] if all else 1
	from[id] -= n
	if from[id] <= 0:
		from.erase(id)
	to[id] = int(to.get(id, 0)) + n
	Sfx.play("equip" if all else "pickup", 0.6)

func about(it: Dictionary) -> String:
	var id: String = it["id"]
	var name_ := Lang.t(Defs.item(id)["name"])
	if id.begins_with("seed-"):
		name_ = "%s  ·  %s" % [Lang.t(Defs.CROPS[id.substr(5)]["name"]), Lang.t("Seeds")]
	return "%s    %s %d  ·  %s %d" % [name_, Lang.t("bag"), G.have(id), Lang.t("cellar"), int(G.s["cellar"].get(id, 0))]

func buttons() -> String:
	return "%s %s   ·   %s %s   ·   %s %s" % [Inp.label("interact"), Lang.t("take one out" if side else "put one by"), Inp.label("use"), Lang.t("the whole stack"), Inp.label("hop"), Lang.t("close the hatch")]
func note() -> String:
	return "What is in the cellar is never sold with the harvest."
