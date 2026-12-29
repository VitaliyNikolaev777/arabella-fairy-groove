extends Node
## The small one-screen games of the heart events, by name. Await one: true when it was won, false when lost or left.
## (Game/src/story/games.ts.) Each is a file of its own in res://ui/games/.

## Where the twelve stars of the chart sit, as fractions of the sky.
const SKY := [Vector2(0.12, 0.3), Vector2(0.25, 0.62), Vector2(0.3, 0.18), Vector2(0.4, 0.45), Vector2(0.46, 0.78), Vector2(0.52, 0.25), Vector2(0.6, 0.55), Vector2(0.66, 0.15), Vector2(0.72, 0.8), Vector2(0.8, 0.4), Vector2(0.88, 0.66), Vector2(0.9, 0.2)]
## The Greater Arabella has seven stars: the scene says so, and so does her journal. (A sky drawn when it was five keeps its five.)
const STARS := 7

func _run(file: String, args: Array = []) -> bool:
	return await Hud.minigame(load("res://ui/games/%s.gd" % file).callv("new", args), file)

## pip_06: find the one spot in the yard that the roof's shadow never reaches.
func sun_grid() -> bool:
	return await _run("sun_grid")
## A marker runs along a bar: { title, how, need, tries } and perhaps speed, zone, hit, miss, icon.
func timing(o: Dictionary) -> bool:
	return await _run("timing", [o])
## Hold to fill, let go in the band: { title, how, art: [three pictures] } and perhaps band, sound.
func hold_release(o: Dictionary) -> bool:
	return await _run("hold_release", [o])
## Two wings, two notes: slide yours until the beating stops.
func pitch() -> bool:
	return await _run("pitch")
## Press the directions in the order shown.
func stitch(n := 6) -> bool:
	return await _run("stitch", [n])
## lumi_07: turn two rings until the sky is sharp.
func rings() -> bool:
	return await _run("rings")
## A thing just made or found, held up to be looked at until a button is pressed.
func show_thing(tex: String, title: String, under: String) -> bool:
	return await _run("show_thing", [tex, title, under])

## lumi_07: join seven stars. The ones picked, in order, or [] if she walks away.
func constellation() -> Array:
	if Hud.auto.is_valid():
		return [1, 2, 3, 5, 6, 9, 10] if await Hud.minigame(Callable(), "constellation") else []
	var game: Control = load("res://ui/games/constellation.gd").new()
	var picked: Array = game.picked   # (kept: the game itself is gone when it ends)
	return picked.duplicate() if await Hud.minigame(game, "constellation") else []

## Draw a saved constellation into a box, stars, lines and all.
func draw_sky(box: Control, order: Array, x0: float, y0: float, w: float, h: float) -> void:
	var chart: Control = load("res://ui/games/stargaze.gd").new(order)
	chart.area = Rect2(x0, y0, w, h)
	box.add_child(chart)
## The same through the telescope, until a button is pressed.
func stargaze(order: Array) -> bool:
	return await _run("stargaze", [order])

## bramble_06: trees and braziers on a plot. `on_wrong` is called with "short", "cold" or "scorched" when it is not right yet.
func orchard(on_wrong: Callable) -> bool:
	return await _run("orchard", [on_wrong])
## Past the shopkeeper: walk while his back is turned, stand still when he looks.
func sneak() -> bool:
	return await _run("sneak")
## Forty tiles between two farms; nothing can go wrong. (The second argument is not used, as in the Phaser game.)
func sow_field(n := 40, _at := Callable()) -> bool:
	return await _run("sow_field", [n])
## The solstice night: four small kindnesses come round in turn.
func vigil(rounds := 8) -> bool:
	return await _run("vigil", [rounds])
