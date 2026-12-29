extends Node
## Friendship events 6 and 7 and the Long Table: what the places, the farm and the menus ask while one of them is under way, and everything
## that stands about a place for an event. (Game/src/story/hearts67.ts)
##
## The events themselves are files of their own: story/events/pip_06.gd ... bramble_07.gd, all_06.gd.

const EVENTS67 := ["pip_06", "pip_07", "ember_06", "ember_07", "lumi_06", "lumi_07", "bramble_06", "bramble_07"]

## Parts for the cold frame, built at Ember's bench while pip_06 is open: [item, how many, Dew each, what for].
const FRAME_PARTS := [["clay-pot", 4, 40, "four pots for the cuttings"], ["timber-frame", 1, 60, "the frame itself"], ["glass-pane", 6, 90, "six panes of glass"]]

func _going(id: String) -> bool:
	return bool(G.flag(id + "_started")) and not G.flag(id)

# ---- ember_06: the cinder cores ----
## The warm cores in the bag: seconds each has left.
var cores: Array:
	get: return Hearts.event("ember_06").cores

## A cinder slime has fallen in the vents.
func core_dropped() -> void:
	if _going("ember_06"):
		Hearts.event("ember_06").core_dropped()
	else:
		Hearts89.spare_core()

## Every running frame in the vents. Returns the objective line.
func core_tick(dt: float) -> String:
	return Hearts.event("ember_06").core_tick(dt)

## The cage stands by the stair for the whole errand, and goes once Ember has her cores.
func core_cage_open() -> bool:
	return _going("ember_06")
func core_cage() -> void:
	Hearts.event("ember_06").core_cage()

## The cores are in: Ember is at her forge with the cage until Arabella comes, not on the farm and not in the party.
func ember_at_bench() -> bool:
	return _going("ember_06") and int(G.flag("ember_06_cores")) >= 3
## Is Arabella at the forge, in the yard or indoors?
func at_forge() -> bool:
	return Stage.place_id() == "ember"

## Ember is in the vents for her own errand whoever Arabella brought, or did not bring. "" for nobody.
func vents_guest() -> String:
	return "ember" if _going("ember_06") else ""
func vents_entered() -> void:
	await Hearts.event("ember_06").vents_entered()

# ---- lumi_07: the telescope ----
## The stars Arabella joined, in order, or nothing yet.
func my_stars() -> Array:
	return Hearts.event("lumi_07").my_stars()
## Look through the eyepiece. False when there is nothing named up there yet.
func stargaze() -> bool:
	return await Hearts.event("lumi_07").stargaze()

## Chime comes down to the Moss & Key yard while the telescope waits on her gears, so nobody has to pay the toll for them.
func chime_visiting() -> bool:
	return _going("lumi_07") and not G.flag("lumi_07_gears")

## Tomorrow's weather, once the telescope works. Weather is rolled from the day number, so it can be read ahead. The menu picks its
## icon by these English words.
func forecast() -> String:
	if not G.flag("telescope"):
		return ""
	var d := int(G.s["day"]) + 1
	var season: String = ["Spring", "Summer", "Autumn", "Winter"][floori((d - 1) / 28.0) % 4]
	var rain: bool = G.day_roll(d, 2) < {"Spring": 0.22, "Summer": 0.07, "Autumn": 0.18, "Winter": 0.3}[season]
	var still: bool = G.day_roll(d, 1) < 0.25
	return "Tomorrow: %s%s%s" % [("snow" if season == "Winter" else "rain") if rain else "dry", ", no wind" if still else "", ", frost at night" if (d - 1) % 112 >= 77 else ""]

# ---- errands ----
## Somebody Arabella has been sent to see for one of the events. True if that is what the talk was about.
func errand(who: String, place := "") -> bool:
	if await Hearts89.tell_true(who) or await Hearts89.brass_for(who):
		return true
	if await Hearts.event("lumi_07").ask_for_part(who, place):
		return true
	return who == "vesper" and await Hearts.event("bramble_07").ask_vesper()

# ---- what stands about a place for an event ----
## Every thing the events have put in this yard or house, and the few that are always there. Each is a dictionary:
## x, y (squares of the yard on screen), tex (picture), size (width in pixels, when given), reach (how near she must stand, when given),
## label ("" is only to look at) and run (what using it does).
## An event says what it has standing about in its own `marks(place, layer)`.
func marks(place: String, layer: String) -> Array:
	return event_marks(Hearts.EVENTS.keys(), place, layer) + _always_there(place, layer)

func event_marks(ids: Array, place: String, layer: String) -> Array:
	var out: Array = []
	for id: String in ids:
		var ev: Variant = Hearts.event(id)
		if ev != null and ev.has_method("marks"):
			for m: Dictionary in ev.marks(place, layer):
				out.append(_whole(m, place, layer))
	return out

## The things that belong to no event: the cellar hatch and the notice board on the market square.
func _always_there(place: String, layer: String) -> Array:
	var out: Array = []
	if place == "manor" and layer == "in":
		out.append({"x": 5, "y": 4, "tex": "st-dungeon-fittings-4-trapdoor-shut", "size": 120, "reach": 85, "label": "Open the cellar hatch", "run": _cellar})
	if place == "shop" and layer == "out" and Story.has("notice"):
		out.append({"x": 9, "y": 8, "tex": "st-world-objects-notice-board", "size": 170, "label": "Read the notice board", "run": _notices})
	return out.map(func(m: Dictionary) -> Dictionary: return _whole(m, place, layer))

## Fills in what a mark leaves out. The events count in squares of the first, narrow yards; the yards are wider now ("wide": already counted there).
func _whole(m: Dictionary, place: String, layer: String) -> Dictionary:
	if layer == "out" and not m.get("wide", false):
		var at: Array = Places.yard_at(place, m["x"], m["y"])
		m["x"] = at[0]
		m["y"] = at[1]
	if not m.has("label"):
		m["label"] = ""
	if not m.has("run"):
		m["run"] = func() -> void: pass
	return m

func _cellar() -> void:
	Sfx.play("trapdoor")
	await Hud.cellar()

## Three notices, others every day (those marked "late" only once a fairy is a close friend: seven hearts), and once the good ending has been seen a word about the groove above them.
func _notices() -> void:
	Sfx.play("page-turn")
	var day := int(G.s["day"])
	var up: Array = []
	if G.flag("groove"):
		up.append(Story.line_at("notice.groove", day % maxi(1, Story.rows("notice.groove").size())).get("text", ""))
	var close := G.FAIRIES.any(func(f: String) -> bool: return G.s["hearts"][f] >= 7)
	var pinned: Array = Story.tagged("notice", ["", "late"] if close else [""])
	for i in mini(3, pinned.size()):
		up.append(pinned[(day * 3 + i) % pinned.size()]["text"])
	await Hud.read("letter", up.filter(func(t: String) -> bool: return t != ""))

# ---- mornings, and the Long Table ----
## On waking: the Long Table's invitation.
func morning67() -> void:
	await Hearts.event("all_06").morning()

## What the orchard, the mill and the new field send. Returns notes for the morning line.
func deliveries() -> Array:
	var notes: Array = []
	if G.flag("snow_orchard") and G.season() == "Winter" and int(G.s["day"]) % 3 == 0:
		G.give("frostbloom", 3)
		notes.append(Story.text("bramble_06.note_morning"))
	if G.flag("windmill_restored") and int(G.s["day"]) % 7 == 0:
		G.give("flour", 2)
		notes.append(Story.text("pip_07.note_morning"))
	return notes + Finale.deliveries10()

## The dinner can be cooked now: the Manor hearth offers it.
func table_ready() -> bool:
	return Hearts.event("all_06").can_cook()
## Cooked at the Manor hearth. True if the dinner was held.
func long_table() -> bool:
	return await Hearts.event("all_06").run()
