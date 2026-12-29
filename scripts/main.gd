extends Node2D
## Holds whichever place she is in (the farm, a yard or a room, the map, a dungeon) or the title, and swaps one for another.
## Everything is reached from anywhere as Stage.main.goto_...() . Each goto clears the old place, builds the new one and
## fades the dark away; whoever calls it has already faded to dark if that is wanted.

const FARM := preload("res://scenes/farm.tscn")
const PLACE := preload("res://scenes/place.tscn")
const MAP := preload("res://scenes/map.tscn")
const DUNGEON := preload("res://scenes/dungeon.tscn")

var _place: Node
var _title: Node

func _ready() -> void:
	Stage.main = self
	_as_an_app()
	# AFG_TEST=res://tests/<name>.gd runs a scripted test (tests/base.gd) through the real scenes.
	if OS.get_environment("AFG_TEST") != "":
		var t: Node = load(OS.get_environment("AFG_TEST")).new()
		t.main = self
		add_child(t)
	title()

## The packaged game opens on the whole screen (unless Settings said otherwise last time), and waits, silent, while another window is in
## front: that is also what a Steam Deck does on going to sleep. Run from the editor it does neither, so that numbers can be tried beside it.
func _as_an_app() -> void:
	if OS.is_debug_build() or DisplayServer.get_name() == "headless":
		return
	_app = true
	if Prefs.get_pref("full", true):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

var _app := false
func _notification(what: int) -> void:
	if _app and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN]:
		wait_for_her(what == NOTIFICATION_APPLICATION_FOCUS_OUT)

func wait_for_her(away: bool) -> void:
	get_tree().paused = away
	Inp.asleep = away
	AudioServer.set_bus_mute(0, away)
	Engine.max_fps = 10 if away else 0   # nothing moves: let the battery rest

func _clear() -> void:
	if _place:
		remove_child(_place)
		_place.queue_free()
		_place = null
	if _title:
		remove_child(_title)
		_title.queue_free()
		_title = null
	Stage.place = null
	Stage.spots = []
	get_viewport().canvas_transform = Transform2D.IDENTITY   # the last place's camera is gone: the title and the map start level

# ---- the title ----
## Back to the title, from anywhere. scripts/title.gd draws it and does the rest; when a game has been loaded or begun
## it calls start_game().
func title() -> void:
	_clear()
	if not ResourceLoader.exists("res://scripts/title.gd"):
		Hud.fade(false, 0.0)
		return
	_title = load("res://scripts/title.gd").new()
	add_child(_title)

## Into the game with whatever G.s holds. A new game, and a save made in her own rooms, opens beside her bed; any other on the farm.
func start_game(fresh := false) -> void:
	if fresh or G.flag("abed"):
		await goto_place("manor", "in", Places.bedside(), "front", true)
		if G.flag("intro"):   # otherwise the opening gets her up, when it comes to that
			await _place.get_up()
	else:
		await goto_farm()

# ---- places ----
func _enter(where: Node, seconds := 0.3) -> void:
	_place = where
	Stage.place = where
	add_child(where)
	# A new game opens on the sentencing, not on a glimpse of her room first: the story lifts the dark itself.
	if where.get("holds_dark"):
		return
	await Hud.fade(false, seconds)

## `door`: she comes out of the house (or home by some other way than the road) and stands on the front step.
## Otherwise she is where G.s.px, py say; zero means the step too.
func goto_farm(door := false) -> void:
	if door or Stage.kind() == "Place":
		G.s["px"] = 0.0
		G.s["py"] = 0.0
	_clear()
	G.s["at"] = {}
	var p := FARM.instantiate()
	p.main = self
	await _enter(p)

## A neighbour's yard ("out") or room ("in"), Copperfall, or her own room (place "manor", layer "in").
## `entry`: the cell to stand on, [] for the way in. `face`: "front" or "back"; back (into the picture) unless told.
## `abed`: she is still in her bed, and gets up to stand there when the new place's get_up() is called.
func goto_place(id: String, layer := "out", entry: Array = [], face := "", abed := false) -> void:
	_clear()
	G.s["at"] = {"place": id, "layer": layer}
	var p := PLACE.instantiate()
	p.main = self
	p.place_id = id
	p.layer_id = layer
	p.entry = entry
	p.abed = abed
	p.entry_face = face if face != "" else "back"
	await _enter(p)

## The valley map, to choose where to walk. `from`: where she is now ("manor" is the farm).
func goto_map(from := "manor") -> void:
	_clear()
	var p := MAP.instantiate()
	p.main = self
	p.from = from
	await _enter(p, 0.25)

## Down into a room. `fresh`: she comes from above, so the water levels and tunes of the last visit are forgotten.
func goto_dungeon(room: String, entry: Array = [], fresh := true) -> void:
	_clear()
	if fresh:
		G.run = {}
	var p := DUNGEON.instantiate()
	p.main = self
	p.room_id = room
	p.entry = entry
	await _enter(p)

## The trial's names, for whatever still calls them.
func open_menu() -> void:
	await Hud.open_menu()
func goto_manor(entry: Array, face: String) -> void:
	await goto_place("manor", "in", entry, face)


