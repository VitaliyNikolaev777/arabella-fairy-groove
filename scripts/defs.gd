extends Node
## The game's tables: crops, pumps, props, items, ground materials.
## Read from data/defs.json, which Game/scripts/godot-export-defs.mjs writes straight from the Phaser game's src/data/defs.ts,
## and data/world.json (the farm as a new game finds it, and the Manor's room), from Game/scripts/godot-export-world.mjs.

const TW := 128.0
const TH := 96.0

var M: Dictionary = {}            ## material name -> id, as in the Phaser game (meadow 0, clover 1, ... canalStale 23)
var GROUND_NAMES: Array = []      ## id -> the art's name for it
var GROUND_SHEETS: Array = []     ## [{ key, materials }]: the sheets of plain tiles
var CROPS: Dictionary = {}
var PUMPS: Dictionary = {}
var FITTINGS: Array = []
var TOOLS: Array = []
var PROPS: Dictionary = {}
var CROP_LOOK: Dictionary = {}
var ITEMS: Dictionary = {}
var LOOKUP: Array = []            ## 8-neighbour mask (0..255) -> which of the 47 edge shapes
var BUILDINGS: Dictionary = {}
var PIPES: Dictionary = {}
var WORLD: Dictionary = {}
var DUNGEON: Dictionary = {}       ## floor materials, wall sets, fittings, creatures and sheet cells for the rooms underground
var DISHES: Dictionary = {}
var FIRST_RECIPES: Array = []
var FRESH_DAYS := 3
var BUFF_MINUTES := 360
var GEAR: Dictionary = {}          ## aprons, charms and oils
var SICKLES: Array = []
var FAVOURITE: Dictionary = {}     ## fairy -> the dish she loves
var PLACES: Dictionary = {}        ## every yard, room and town square (Game/src/world/places.ts)
var FLAT: Array = []               ## props that never block the way
var MANUAL: Array = []
var ACHIEVEMENTS: Array = []
var HOURS: Dictionary = {}
var STORY: Dictionary = {}         ## story.json: the fairies and their forty events
var ENCLOSED: Dictionary = {}      ## "mail.lumi#0" -> what the letter brings
var MAILFIX: Dictionary = {}
var META: Dictionary = {}          ## meta.json: sheet cells, pivots and labels
var ROOMS: Dictionary = {}         ## every dungeon room as data (Game/src/world/rooms.ts, without its story hooks)

func _init() -> void:
	var d: Dictionary = read_json("res://data/defs.json")
	for k in d["M"]:
		M[k] = int(d["M"][k])
	GROUND_NAMES = d["GROUND_NAMES"]
	GROUND_SHEETS = d["GROUND_SHEETS"]
	CROPS = d["CROPS"]
	for id in CROPS:
		CROPS[id]["days"] = int(CROPS[id]["days"])
		CROPS[id]["sell"] = int(CROPS[id]["sell"])
		CROPS[id]["seed"] = int(CROPS[id]["seed"])
		CROPS[id]["thirst"] = int(CROPS[id]["thirst"])
	PUMPS = d["PUMPS"]
	for id in PUMPS:
		for f in ["reach", "lift", "cost"]:
			PUMPS[id][f] = int(PUMPS[id][f])
	FITTINGS = d["FITTINGS"]
	TOOLS = d["TOOLS"]
	PROPS = d["PROPS"]
	CROP_LOOK = d["cropLook"]
	ITEMS = d["items"]
	for v in d["lookup"]:
		LOOKUP.append(int(v))
	BUILDINGS = d["buildings"]
	PIPES = d["pipes"]
	WORLD = read_json("res://data/world.json")
	DUNGEON = read_json("res://data/dungeon.json")
	ROOMS = whole(read_json("res://data/rooms.json"))
	# Everything beyond the farm: data/tables.json, from Game/scripts/godot-export-story.mjs
	var t: Dictionary = whole(read_json("res://data/tables.json"))
	for k in ["DISHES", "FIRST_RECIPES", "FRESH_DAYS", "BUFF_MINUTES", "GEAR", "SICKLES", "FAVOURITE", "PLACES", "FLAT", "MANUAL", "ACHIEVEMENTS", "HOURS", "STORY", "ENCLOSED", "MAILFIX", "META", "PROPS", "FITTINGS"]:
		set(k, t[k])
	for id in t["items"]:
		ITEMS[id] = t["items"][id]

## JSON has only one kind of number: turn the whole ones back into int, all the way down.
static func whole(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = whole(v[i])
	elif v is Dictionary:
		for k in v:
			v[k] = whole(v[k])
	return v

static func read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var v: Variant = JSON.parse_string(text)
	if v == null:
		push_error("Could not read " + path)
		return {}
	return v

## What an item is called, what kind it is and which picture stands for it.
func item(id: String) -> Dictionary:
	# the tool bar shows the sickle she holds, not the first one
	if id == "sickle" and G.s and G.s["gear"]["sickle"]:
		var it: Dictionary = ITEMS[id].duplicate()
		it["icon"] = ["st-tools-sickle-copper", "st-tools-sickle-brass", "st-tools-sickle-moonsteel"][G.s["gear"]["sickle"]]
		return it
	if id == "can" and G.s and G.flag("has_deep_can"):
		var it: Dictionary = ITEMS[id].duplicate()
		it["name"] = "Deep can"
		return it
	if G.s and ((id == "shovel" and G.flag("has_ice_shovel")) or (id == "hoe" and G.flag("has_magnet_hoe"))):
		var it: Dictionary = ITEMS[id].duplicate()
		it["name"] = "Ice shovel" if id == "shovel" else "Magnet hoe"
		return it
	if ITEMS.has(id):
		return ITEMS[id]
	return {"id": id, "name": id, "kind": "mat", "short": ""}

func prop(kind: String) -> Dictionary:
	return PROPS.get(kind, {})

func is_pump(kind: String) -> bool:
	return PUMPS.has(kind)
