extends Node
## The places away from the farm: the neighbours' yards and rooms, Copperfall, and the Manor's room. (Game/src/world/places.ts)
## What stands where is data: Defs.PLACES, read from data/tables.json. PLACES[id] = { id, name, music, ambienceIn, marker, out, in },
## and a layer ("out" or "in") = { w, h, ground: material ids by row, props: names by row or null, house: { id, x, y, door }, exits }.

## The road to Copperfall is opened once, for this much Dew.
const TOLL := 2000
## Places on the valley map, in the order the cursor visits them. The Manor stands for the whole farm.
const ON_MAP := ["manor", "pip", "shop", "ember", "lumi", "bramble", "copperfall"]

## Grove drew every yard on one 15 x 11 sheet; here each is pulled apart to 22 x 15. These say where each old column and row
## went, and anything placed by its old number (quest marks, watch posts) goes through yard_at().
const YARD_X := [0, 2, 4, 6, 8, 9, 10, 11, 12, 13, 14, 15, 17, 19, 21]
const YARD_Y := [0, 1, 2, 3, 4, 6, 8, 10, 12, 13, 14]
const YARD_W := 22
const YARD_H := 15
const WIDE := ["pip", "ember", "lumi", "bramble", "shop"]

## Things an event stands somewhere that have been put on a square of their own by hand: "place:layer" -> { picture: [x, y] }.
## (The moved furniture of Game/src/data/layout.json is already in Defs.PLACES.)
const MARKS := {
	"manor:in": {"st-dungeon-fittings-4-trapdoor-shut": [6, 2]},
	"shop:out": {"st-world-objects-notice-board": [16, 7]},
}

## Things that never block the way.
var FLAT: Array:
	get: return Defs.FLAT
var PLACES: Dictionary:
	get: return Defs.PLACES

## The layer of a place: Places.layer_of("pip", "in").
func layer_of(place: String, layer: String) -> Dictionary:
	return Defs.PLACES[place][layer]

## Where a square of Grove's sheet stands in the wider yard, as [x, y]. Places that were not widened answer with the same square.
func yard_at(place: String, x: int, y: int) -> Array:
	return [YARD_X[clampi(x, 0, 14)], YARD_Y[clampi(y, 0, 10)]] if place in WIDE else [x, y]

## Where an event's thing has been put by hand, or [].
func mark_at(place_and_layer: String, tex: String) -> Array:
	return MARKS.get(place_and_layer, {}).get(tex, [])

## Why Arabella cannot go there yet, or "" when the way is open.
func locked(place: String) -> String:
	if place != "copperfall" or G.flag("ember_09") or G.flag("copperfall_toll") or G.s["dew"] >= TOLL:
		return ""
	return Story.text("map.note_toll", {"toll": TOLL})

## The lowest line of a yard that can be walked. Nothing is ever put there, neither people nor an event's things: whoever stands higher up
## has the tool bar over it (the user's rule).
func lowest(l: Dictionary) -> int:
	return int(l["h"]) - 2 if l.has("house") else int(l["h"]) - 1

## What stands on a square of a layer, "" for nothing.
func prop_at(l: Dictionary, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= l["w"] or y >= l["h"]:
		return ""
	var k: Variant = l["props"][y][x]
	return "" if k == null else str(k)

## A fountain in a yard stands on four squares: its own (the near left corner), the one to its right and the two behind them.
## True for the three squares it covers besides its own. Copperfall's (the one place without a house) keeps its one square.
func under_fountain(l: Dictionary, x: int, y: int) -> bool:
	if not l.has("house"):
		return false
	return prop_at(l, x - 1, y) == "fountain" or prop_at(l, x, y + 1) == "fountain" or prop_at(l, x - 1, y + 1) == "fountain"

## Is this square under the house's walls? (Its doorstep row is not.)
func under_house(l: Dictionary, x: int, y: int) -> bool:
	if not l.has("house"):
		return false
	var h: Dictionary = l["house"]
	return x >= h["x"] and x < h["x"] + 7 and y >= h["y"] and y < h["y"] + 5

## The free square beside Arabella's bed, where a morning (and a new game, and a save made indoors) begins.
func bedside() -> Array:
	var room := layer_of("manor", "in")
	for y in room["h"]:
		for x in room["w"]:
			if prop_at(room, x, y) != "bed":
				continue
			for d in [[1, 0], [0, 1], [1, 1], [-1, 1], [-1, 0], [0, 2]]:
				var bx: int = x + d[0]
				var by: int = y + d[1]
				if bx >= 0 and by >= 0 and bx < room["w"] and by < room["h"] and prop_at(room, bx, by) == "":
					return [bx, by]
	return []
