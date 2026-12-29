extends Node
## Which place is on screen, how to go to another, and what the place on screen can do for a story event.
## (stage in Game/src/story/hearts.ts, and the Phaser scene manager's part.)

## The Main node: goto_farm, goto_place, goto_dungeon, goto_map, title.
var main: Node
## The place on screen (farm, place, dungeon, map) or null at the title.
var place: Node

## Called by every place at the end of its _ready: what the user has laid over it in edit/<id>.tscn is put on it.
## id: "farm", "<yard>_out", "<yard>_in" ("pip_in"), or a dungeon room's id.
func entered(where: Node, id: String) -> void:
	place = where
	spots = []
	var path := "res://edit/%s.tscn" % id
	if ResourceLoader.exists(path):
		var layer_: Node = load(path).instantiate()
		where.add_child(layer_)

## The hand-placed event spots on the place now on screen (each adds itself).
var spots: Array = []
## What the hand-placed spot in reach offers: { label, run: Callable }, or {}. Every place asks this first in its own target().
func spot_target() -> Dictionary:
	for sp in spots:
		var t: Dictionary = sp.offer()
		if not t.is_empty():
			return t
	return {}

## The solid ones among them, as bodies for scripts/walls.gd.
func spot_solids() -> Array:
	var out: Array = []
	for sp in spots:
		if sp.stands():
			out.append([Walls.RECT, sp.global_position.x, sp.global_position.y, sp.width * Defs.TW * 0.84 - 20.0, Defs.TH * 0.8 - 12.0])
	return out

## Does a solid hand-placed thing stand here? Every place asks this in its own blocked_px().
func spot_blocks(x: float, y: float) -> bool:
	for sp in spots:
		if sp.blocks(x, y):
			return true
	return false

## "Farm", "Place", "Dungeon", "Map" or "Title". The place's root script says it in `const KIND`.
func kind() -> String:
	return str(place.KIND) if place and is_instance_valid(place) and "KIND" in place else "Title"

func is_active(k: String) -> bool:
	return kind() == k

## Yard id and layer when a Place is on screen ("pip", "in"), else "" .
func place_id() -> String:
	return str(place.place_id) if is_active("Place") else ""
func layer() -> String:
	return str(place.layer_id) if is_active("Place") else ""

## Does the place on screen offer this? The farm has fireflies, waves, parch; farm and yards have caller; and so on.
func can(what: String) -> bool:
	return place != null and is_instance_valid(place) and place.has_method(what)

## Five fireflies and five jars; resolves when every jar is full. (farm)
func fireflies() -> void:
	if can("fireflies"): await place.fireflies()
## Three waves out of the dark; resolves when the last creature falls. (farm)
func waves() -> void:
	if can("waves"): await place.waves()
## Every crop loses a day. (farm)
func parch() -> void:
	if can("parch"): place.parch()
## Someone walks in from the edge of the screen for a scene. Await the returned Callable to walk them off again.
func caller(id: String) -> Callable:
	if can("caller"): return await place.caller(id)
	return func() -> void: pass
## Dark, with her held still meanwhile: nothing can be walked into or pressed while the picture goes.
func _dark() -> void:
	G.locked += 1
	await Hud.fade(true, 0.5)
	G.locked = maxi(0, G.locked - 1)
## Fade, and into a dungeon room.
func to_dungeon(room: String) -> void:
	await _dark()
	if place and place.has_method("persist"):
		place.persist()   # so she comes back to where she stood
	await main.goto_dungeon(room, [], true)
## Fade, and into a neighbour's yard / indoors at a neighbour's house. Nothing happens if she is there already.
func to_place(id: String) -> void:
	if place_id() == id and layer() == "out":
		return
	await _dark()
	await main.goto_place(id, "out")
func to_room(id: String) -> void:
	if place_id() == id and layer() == "in":
		return
	await _dark()
	await main.goto_place(id, "in")
## Fade, and back to the Manor field.
func home() -> void:
	await _dark()
	await main.goto_farm()
