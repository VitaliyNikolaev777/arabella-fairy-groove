extends Node
## The save and everything read from it: the day, the clock, what she carries, the friendships, the farm.
## The same names as Game/src/core/state.ts, in snake_case.

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const FAIRIES := ["pip", "ember", "lumi", "bramble"]
const DAYS_PER_SEASON := 28
const SLOTS := [1, 2, 3]
const MINUTES_PER_SECOND := 10.0 / 7.0   ## one in-game day lasts about twelve minutes

## Sent when a friendship event is finished, with its id ("pip_04").
signal event_done(id: String)

var s: Dictionary = {}
## Above zero while something has the screen (a menu, a scene, a fade): nothing moves and the clock stands.
var locked := 0
## What has hold of Arabella right now (burning, chilled, frozen, rooted, poisoned); not saved.
var harm := ""
## The farm itself. Kept here so that any place can turn the day over.
var farm: FarmModel
## Water levels and tune progress underground for this visit; forgotten when she goes back up.
var run: Dictionary = {}
## Friendship events keep to the season they were written for. A Settings test row switches it off.
var SEASON_RULE := {"on": true}
## The optional five-year limit: on Spring 2 of year 6 she goes down to the gate by herself.
var FIVE_YEARS := {"on": false, "day": 5 * 4 * DAYS_PER_SEASON + 2}
## Fairies moving about on their spots; things Arabella remembers by herself; framed notices that wait for a press. Tests switch these off.
var IDLE_LIFE := {"on": true}
var REMINDERS := {"on": true}
var NOTICES := {"on": true}

var slot := 1

func _init() -> void:
	s = fresh()

func _ready() -> void:
	SEASON_RULE.on = not Prefs.get_pref("anySeason", false)
	FIVE_YEARS.on = bool(Prefs.get_pref("fiveYears", false))
	slot = int(Prefs.get_pref("slot", 1))
	if not slot in SLOTS:
		slot = 1
	# The one save of the first Godot trial becomes slot 1.
	if Prefs.DIR == "user://" and FileAccess.file_exists("user://afg-trial.save") and not FileAccess.file_exists(path_of(1)):
		DirAccess.copy_absolute("user://afg-trial.save", path_of(1))

func fresh() -> Dictionary:
	return {
		"version": 1, "day": 1, "minutes": 6.0 * 60.0,
		"hp": 20, "maxHp": 20, "vigor": 100, "maxVigor": 100, "wrath": 0,
		"dew": 100, "xp": 0, "level": 1, "can": 20,
		"hearts": {"pip": 0, "ember": 0, "lumi": 0, "bramble": 0},
		"flags": {}, "inv": {"seed-golden-glow-turnip": 6},
		"slot": 0, "farm": null, "px": 0.0, "py": 0.0,
		## where the save was made: {} for the farm, { place, layer } for a yard or a room
		"at": {"place": "manor", "layer": "in"},
		"pantry": [], "cellar": {}, "basket": [], "basketSlots": 3, "bslot": 0,
		## post in the box: "S:<scene id>" for a letter that is a scene, "T:<text>" for a plain one, then perhaps "|<item>*<n>"
		"post": [], "recipes": Defs.FIRST_RECIPES.duplicate(),
		"buffs": {}, "dayHp": 0, "still": false, "rain": false, "party": "",
		"oil": {}, "gear": {"sickle": 0, "apron": "", "charms": []},
		"aff": {"pip": 0, "ember": 0, "lumi": 0, "bramble": 0}, "seen": {}, "stats": {}, "played": 0.0,
	}

# ---- save slots ----
func path_of(n: int) -> String:
	return Prefs.DIR + "afg-save-%d.save" % n

func use_slot(n: int) -> void:
	slot = n
	Prefs.set_pref("slot", n)

func new_game(n: int = 0) -> void:
	s = fresh()
	use_slot(n if n else slot)
	farm = FarmModel.from_world(Defs.WORLD["farm"])

## Is there a save in this slot (or, with no number, in any)?
func has_save(n: int = 0) -> bool:
	if n:
		return FileAccess.file_exists(path_of(n))
	for k in SLOTS:
		if FileAccess.file_exists(path_of(k)):
			return true
	return false

func save_game() -> bool:
	if farm:
		s["farm"] = farm.to_save()
	var f := FileAccess.open(path_of(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(s))
	return true

## The save in a slot as a state, or {} when there is none.
func peek(n: int) -> Dictionary:
	if not FileAccess.file_exists(path_of(n)):
		return {}
	return state_of(FileAccess.get_file_as_string(path_of(n)))

func state_of(raw: String) -> Dictionary:
	var v: Variant = str_to_var(raw)
	if not (v is Dictionary) or not v.has("day"):
		return {}
	var out := fresh()
	for k in v:
		out[k] = v[k]
	return out

## Load a slot; with no number, the one last played, or failing that the first that holds a save.
func load_game(n: int = 0) -> bool:
	var pick := n
	if not pick:
		if has_save(slot):
			pick = slot
		else:
			for k in SLOTS:
				if has_save(k):
					pick = k
					break
	if not pick:
		return false
	var got := peek(pick)
	if got.is_empty():
		return false
	s = got
	use_slot(pick)
	farm = FarmModel.from_save(s["farm"]) if s["farm"] is Dictionary else FarmModel.from_world(Defs.WORLD["farm"])
	return true

func copy_slot(from: int, to: int) -> bool:
	return from != to and has_save(from) and DirAccess.copy_absolute(path_of(from), path_of(to)) == OK

func delete_slot(n: int) -> void:
	if has_save(n):
		DirAccess.remove_absolute(path_of(n))

## One line about a save, for the slot list.
func describe(v: Dictionary) -> String:
	if v.is_empty():
		return "empty"
	var d := int(v["day"])
	var hearts := 0
	for f in FAIRIES:
		hearts += int(v["hearts"][f])
	var mark := "  ·  the good ending" if v["flags"].get("ending_good") else ("  ·  the gate has been faced" if v["flags"].get("cleared") else "")
	return "%s %d, year %d  ·  level %d  ·  %d of 40 hearts  ·  %d:%02d played%s" % [SEASONS[((d - 1) / DAYS_PER_SEASON) % 4], (d - 1) % DAYS_PER_SEASON + 1, (d - 1) / (DAYS_PER_SEASON * 4) + 1, v["level"], hearts, int(v["played"]) / 3600, int(v["played"]) / 60 % 60, mark]

# ---- the calendar ----
func season() -> String:
	return SEASONS[((int(s["day"]) - 1) / DAYS_PER_SEASON) % 4]

func day_of_season() -> int:
	return ((int(s["day"]) - 1) % DAYS_PER_SEASON) + 1

func year() -> int:
	return (int(s["day"]) - 1) / (DAYS_PER_SEASON * 4) + 1

func clock() -> String:
	var m := int(s["minutes"])
	return "%02d:%02d" % [(m / 60) % 24, (m % 60) / 10 * 10]

func is_night() -> bool:
	return s["minutes"] >= 20 * 60 or s["minutes"] < 5 * 60

## Frost comes every night from Autumn 22 to the end of winter.
func frosty(day: int = -1) -> bool:
	if day < 0:
		day = int(s["day"])
	return (day - 1) % 112 >= 77

## The same throw of the dice for a given day as the Phaser game makes, so the weather falls on the same days.
func day_roll(day: int, salt: int) -> float:
	var v := sin(day * 127.1 + salt * 311.7) * 43758.5453
	return v - floorf(v)

## How dark it is, 0 to 0.5.
func darkness() -> float:
	var h: float = s["minutes"] / 60.0
	if h < 6.0:
		return 0.5
	if h < 18.0:
		return 0.0
	return minf(0.5, (h - 18.0) / 4.0 * 0.5)

# ---- what she carries ----
func flag(k: String) -> Variant:
	return s["flags"].get(k, 0)

func set_flag(k: String, v: Variant = 1) -> void:
	s["flags"][k] = v

func have(id: String) -> int:
	return int(s["inv"].get(id, 0))

func give(id: String, n: int = 1) -> void:
	var now := have(id) + n
	if now <= 0:
		s["inv"].erase(id)
	else:
		s["inv"][id] = now

## Work on the farm. (With Ember along it takes less: scripts/perks.gd.)
func spend_vigor(n: int) -> bool:
	if s["vigor"] < n:
		return false
	s["vigor"] -= Perks.work(n)
	Perks.at_work()
	return true

func add_xp(n: int) -> bool:
	s["xp"] += n
	var need: int = s["level"] * 30
	if s["xp"] < need:
		return false
	s["xp"] -= need
	s["level"] += 1
	s["maxHp"] += 3
	s["hp"] = s["maxHp"]
	Sfx.play("level-up")
	Sfx.jingle("jingle-level")
	return true

## True the first time it is asked on a given day; for once-a-day things.
func once_per_day(name_: String) -> bool:
	if int(s["seen"].get(name_, 0)) == int(s["day"]):
		return false
	s["seen"][name_] = int(s["day"])
	return true

## The element on the sickle today, if it has been oiled.
func oil() -> String:
	return str(s["oil"]["el"]) if s["oil"] and int(s["oil"].get("day", 0)) == int(s["day"]) else ""

func has_charm(id: String) -> bool:
	return id in s["gear"]["charms"]

## The Wrath gauge grows by one segment per fairy at heart 5, and again at heart 10.
func wrath_segments() -> int:
	var n := 1
	for f in FAIRIES:
		n += int(s["hearts"][f] >= 5) + int(s["hearts"][f] >= 10)
	return n

# ---- friendship events ----
func fairy_data(id: String) -> Dictionary:
	for f in Defs.STORY["fairies"]:
		if f["id"] == id:
			return f
	return {}

func event_data(id: String) -> Dictionary:
	for f in Defs.STORY["fairies"]:
		for e in f["events"]:
			if e["id"] == id:
				return e
	return {}

## The event that would give this fairy her next heart, or {} at 10.
func next_event(id: String) -> Dictionary:
	var list: Array = fairy_data(id)["events"]
	var h := int(s["hearts"][id])
	return list[h] if h < list.size() else {}

func complete_event(event_id: String) -> void:
	var fairy := event_id.split("_")[0]
	var e := event_data(event_id)
	if e.is_empty() or s["hearts"][fairy] >= e["heart"]:
		return
	s["hearts"][fairy] = int(e["heart"])
	s["aff"][fairy] = 0
	Sfx.jingle("jingle-heart")
	set_flag(event_id, 1)
	set_flag(event_id + "_day", int(s["day"]))
	Sfx.play("quest-done", 0.7)
	event_done.emit(event_id)

const ANY_SEASON := ["pip_01", "pip_02", "ember_01", "ember_02", "lumi_01", "bramble_01"]
## Events that open without a full meter, like the first three.
const NO_METER := ["pip_06", "pip_08", "bramble_07", "bramble_09"]
## The Harvest Fair is held on this day of Spring every year. Pip's squash must have had its talking-to before it.
const FAIR_DAY := 14

func event_season(f: String) -> String:
	var e := next_event(f)
	if e.is_empty() or e["id"] in ANY_SEASON:
		return ""
	var when := str(e.get("when", "")).to_lower()
	var best := -1
	var out := ""
	for sn in SEASONS:
		var at := when.find(sn.to_lower())
		if at >= 0 and (best < 0 or at < best):
			best = at
			out = sn
	return out

## The day, counted from the start of the game, of the Harvest Fair in the year that day `d` falls in.
func fair_day_of(d: int = -1) -> int:
	if d < 0:
		d = int(s["day"])
	return (d - 1) / (DAYS_PER_SEASON * 4) * DAYS_PER_SEASON * 4 + FAIR_DAY

func in_season(f: String) -> bool:
	var id := str(next_event(f).get("id", ""))
	# Pep Talk is for the Fair: it can be begun in Spring before Fair day only.
	if SEASON_RULE.on and id == "pip_04" and not flag("pip_04_started"):
		return season() == "Spring" and day_of_season() < FAIR_DAY
	# Dinner Is Not Optional: Arabella has made up her mind to look in on Ember, and that does not wait for a season.
	if id == "ember_04" and flag("ember_04_planned"):
		return true
	var want := event_season(f)
	if not SEASON_RULE.on or want == "" or want == season():
		return true
	return bool(flag(id + "_started"))

func event_ready(f: String) -> bool:
	var id := str(next_event(f).get("id", ""))
	if id == "ember_04":   # Arabella's own idea, the morning after the blueprint: no meter to fill, but not before that morning
		return bool(flag("ember_04_planned"))
	var asked: bool = id == "pip_07" and bool(flag("pip_07_asked"))
	return (s["hearts"][f] < 3 or s["aff"][f] >= 100 or id in NO_METER or asked) and in_season(f) and not (id == "pip_08" and s["day"] <= int(flag("pip_07_day")))

## What the Demon Did: a week has to pass after the truth at the gate before anything can happen.
func too_soon(f: String) -> bool:
	return f == "bramble" and str(next_event(f).get("id", "")) == "bramble_09" and not flag("bramble_09_started") and int(s["day"]) < int(flag("bramble_08_day")) + 7

## Returns true when this fills the meter.
func add_aff(f: String, n: int) -> bool:
	var was: int = s["aff"][f]
	s["aff"][f] = mini(100, was + n)
	return was < 100 and s["aff"][f] >= 100 and s["hearts"][f] >= 3 and s["hearts"][f] < 10

## A fairy can walk with Arabella once her third heart event is done.
func can_join(f: String) -> bool:
	return bool(flag(f + "_03"))

# ---- food ----
func _stamp() -> float:
	return s["day"] * 1440 + s["minutes"]

func has_buff(b: String) -> bool:
	return b in active_buffs()

func clear_buff(b: String) -> void:
	for k in ["food", "drink"]:
		if s["buffs"].has(k) and s["buffs"][k]["buff"] == b:
			s["buffs"].erase(k)

func active_buffs() -> Array:
	var out := []
	for k in ["food", "drink"]:
		if s["buffs"].has(k) and s["buffs"][k]["until"] > _stamp():
			out.append(s["buffs"][k]["buff"])
	return out

func add_wrath(n: float) -> void:
	s["wrath"] = minf(100, s["wrath"] + n * (2 if has_buff("wrath") else 1))

## Apply a dish to Arabella. Thrown dishes are handled by the caller.
func eat_dish(id: String) -> void:
	var d: Dictionary = Defs.DISHES[id]
	if d.get("maxHp") and not s["dayHp"]:
		s["dayHp"] = int(d["maxHp"])
		s["maxHp"] += int(d["maxHp"])
	s["hp"] = mini(s["maxHp"], int(s["hp"]) + int(d["heal"]))
	s["vigor"] = mini(s["maxVigor"], int(s["vigor"]) + int(d["vigor"]))
	if d.get("buff"):
		s["buffs"]["drink" if d["kind"] == "drink" else "food"] = {"buff": d["buff"], "until": _stamp() + (1440 if d["buff"] == "revive" else Defs.BUFF_MINUTES)}

## Put one of a dish into a list of stacks (the pantry, the basket). False when there is no room.
func stack_into(list: Array, id: String, max_per: int, max_slots: int) -> bool:
	var same: Variant = null
	for k in list:
		if k["id"] == id and k["n"] < max_per and (same == null or (k["made"] == s["day"] and same["made"] != s["day"])):
			same = k
	if same != null:
		same["n"] += 1
		same["made"] = mini(same["made"], int(s["day"]))
		return true
	if list.size() >= max_slots:
		return false
	list.append({"id": id, "n": 1, "made": int(s["day"])})
	return true

func take_from(list: Array, i: int) -> void:
	if i < 0 or i >= list.size():
		return
	list[i]["n"] -= 1
	if list[i]["n"] <= 0:
		list.remove_at(i)

## Morning: throw out what has gone off. Returns how many dishes were lost.
func spoil() -> int:
	var lost := 0
	for key in ["pantry", "basket"]:
		var kept := []
		for k in s[key]:
			if not Defs.DISHES[k["id"]].get("keeps") and s["day"] - k["made"] > Defs.FRESH_DAYS:
				lost += k["n"]
			else:
				kept.append(k)
		s[key] = kept
	return lost

## Slow effects of food, once per frame while the game is running.
var _hp_part := 0.0
var _vigor_part := 0.0
func tick_buffs(dt: float) -> void:
	s["played"] += dt
	if has_buff("regen"):
		_hp_part += dt * 0.25
	_vigor_part += dt * ((0.6 if has_buff("vigorRegen") else 0.0) + (0.2 if has_charm("charm-spring") else 0.0))
	# Health and Vigor stay whole numbers here: the parts are saved up until they make one.
	if _hp_part >= 1.0:
		_hp_part -= 1.0
		s["hp"] = mini(s["maxHp"], int(s["hp"]) + 1)
	if _vigor_part >= 1.0:
		_vigor_part -= 1.0
		s["vigor"] = mini(s["maxVigor"], int(s["vigor"]) + 1)

## "love", "like" or "dislike": how she takes a dish.
func taste(f: String, dish: String) -> String:
	return "love" if Defs.FAVOURITE[f] == dish else ("dislike" if Defs.DISHES.get(dish, {}).get("kind") == "throw" else "like")

## Is this dish in the basket or the pantry?
func has_dish(id: String) -> bool:
	for k in s["basket"] + s["pantry"]:
		if k["id"] == id:
			return true
	return false

func use_dish(id: String) -> bool:
	for list in [s["basket"], s["pantry"]]:
		for i in list.size():
			if list[i]["id"] == id:
				take_from(list, i)
				return true
	return false

# ---- gear ----
## Put on an apron (or take it off with ""). The Winter Apron's Health comes and goes with it.
func wear(apron: String) -> void:
	s["maxHp"] += (5 if apron == "apron-winter" else 0) - (5 if s["gear"]["apron"] == "apron-winter" else 0)
	s["hp"] = mini(s["hp"], s["maxHp"])
	s["gear"]["apron"] = apron

## Oil the sickle for today.
func apply_oil(id: String) -> bool:
	var el := str(Defs.GEAR.get(id, {}).get("el", ""))
	if el == "" or have(id) < 1:
		return false
	give(id, -1)
	s["oil"] = {"el": el, "day": int(s["day"])}
	return true

## The tool bar: the tools, then everything in the bag that can be held (seeds, crops, things to set down).
func hotbar() -> Array:
	var bar: Array = []
	if Hud.underground:   # down there: what works down there
		return ["sickle"] + (["pouch"] if flag("has_pouch") else []) + (["can"] if flag("has_deep_can") else []) \
			+ (["shovel"] if flag("has_ice_shovel") else []) + (["hoe"] if flag("has_magnet_hoe") else [])
	for t in Defs.TOOLS:
		if t["id"] != "pick" or flag("has_pick"):
			bar.append(t["id"])
	var bag: Array = []
	for id in s["inv"]:
		if have(id) > 0 and Defs.item(id)["kind"] != "mat":
			bag.append(id)
	bag.sort()
	bar.append_array(bag)
	return bar

func selected() -> String:
	var h := hotbar()
	s["slot"] = clampi(int(s["slot"]), 0, h.size() - 1)
	return h[s["slot"]]
