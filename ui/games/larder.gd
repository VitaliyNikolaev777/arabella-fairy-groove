extends "res://ui/games/two_grids.gd"
## Packing lunch at the Manor chest: the basket on the left, the pantry on the right, where she begins.

const PER_SLOT := 3

## Words how long a dish will keep: fresh.call(stack) -> String.
var fresh: Callable

func _init() -> void:
	super()
	side = 1

func stacks(n: int) -> Array:
	return G.s["pantry"] if n else G.s["basket"]
func room(n: int) -> int:
	return -1 if n else int(G.s["basketSlots"])

func heading(n: int) -> String:
	return "The pantry" if n else "%s  ·  %d / %d" % [Lang.t("The lunch basket"), G.s["basket"].size(), G.s["basketSlots"]]
func nothing_here(n: int) -> String:
	return "Nothing cooked in the pantry." if n else ""

func shift(all: bool) -> void:
	var st := chosen()
	var moved := 0
	for k in (int(st["n"]) if all else 1):
		if not _one(st):
			break
		moved += 1
	if moved:
		Sfx.play("equip" if all else "pickup", 0.6)
	else:
		Sfx.play("ui-error", 0.6)
		Hud.toast("The basket is full.", 1200)

## One dish across. False when it will not go (the basket is full).
func _one(st: Dictionary) -> bool:
	var basket: Array = G.s["basket"]
	var pantry: Array = G.s["pantry"]
	var from := pantry if side else basket
	var to := basket if side else pantry
	var home: Variant = null
	for b in to:
		if b["id"] == st["id"] and (b["n"] < PER_SLOT if side else b["made"] == st["made"]):
			home = b
			break
	if home != null:
		home["n"] += 1
		home["made"] = mini(home["made"], st["made"])   # a slot is as old as the oldest dish in it
	elif side == 0 or basket.size() < int(G.s["basketSlots"]):
		to.append({"id": st["id"], "n": 1, "made": st["made"]})
	else:
		return false
	st["n"] -= 1
	if st["n"] <= 0:
		from.erase(st)
	return true

func about(it: Dictionary) -> String:
	return "%s  x%d    %s" % [Lang.t(Defs.item(it["id"])["name"]), it["n"], Lang.t(str(fresh.call(it)))]

func buttons() -> String:
	return "%s %s   ·   %s %s   ·   %s %s" % [Inp.label("interact"), Lang.t("pack one" if side else "put one back"), Inp.label("use"), Lang.t("the whole stack"), Inp.label("hop"), Lang.t("close the chest")]
func note() -> String:
	return "Each basket slot holds up to 3 of one dish."
