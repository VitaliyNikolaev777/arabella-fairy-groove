extends "res://ui/ui_layer.gd"
## The base of the one-screen games of the heart events. Each is one idea, played with the direction keys and two buttons, so every one
## of them works on a gamepad. Hud.minigame() puts it on a dark screen and calls step(dt) each frame while nothing lies over it.

## Heading and instructions, already with the names of the buttons in them.
var title := ""
var how := ""

## True once won, false once lost or left, null while it is still going.
func step(_dt: float) -> Variant:
	return null

## Leaving a game early with the menu button counts as not done, never as a loss with a cost.
func left_early() -> bool:
	return Inp.pressed("menu")

func agreed() -> bool:
	return Inp.pressed("use") or Inp.pressed("interact")

## Words of a game by id (story/text/<language>/game.json); {use}, {interact}, {up}... become the names of the buttons.
static func words(id: String, fill := {}) -> String:
	var all: Dictionary = fill.duplicate()
	for a in ["use", "interact", "hop", "brace", "up", "down", "left", "right"]:
		if not all.has(a):
			all[a] = Inp.label(a)
	return Story.text("game." + id, all)

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	say(W() / 2, 70, title, 52, GOLD)
	say(W() / 2, 150, how, 30)
	paint()

## Draw the game here.
func paint() -> void:
	pass

## Light writing with a dark edge, centred on x, from y down.
func say(x: float, y: float, text: String, size_ := 34, colour := CREAM) -> void:
	write(text, x, y, size_, colour, {"edge": 6, "ox": 0.5, "align": CENTER, "gap": 8.0})
