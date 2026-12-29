extends "res://ui/ui_layer.gd"
## Between the world and the interface: the dark of night, and over it whatever falls or drifts across the screen (scripts/weather.gd).

const WEATHER := "res://scripts/weather.gd"
var _weather: Node2D

func _ready() -> void:
	_weather = load(WEATHER).new()
	add_child(_weather)

func _process(dt: float) -> void:
	_weather.update(_sky(), dt)
	queue_redraw()

func _at_title() -> bool:
	return Stage.kind() == "Title"

## What is in the air: what the place asks for (Hud.sky), or the day's weather out of doors.
func _sky() -> String:
	if _at_title() or Stage.kind() == "Map":
		return ""
	if Hud.sky != "":
		return Hud.sky
	return "" if Hud.indoors or Hud.underground else str(_weather.outdoors())

func _draw() -> void:
	if _at_title():
		return
	var all := Rect2(Vector2.ZERO, Vector2(W(), H()))
	if Hud.underground:
		draw_rect(all, Color(0.02, 0.016, 0.1, 0.28))
		return
	var dark := G.darkness()
	if dark > 0.0:
		draw_rect(all, Color(0.165, 0.078, 0.031, dark * 0.35) if Hud.indoors else Color(0.039, 0.039, 0.235, dark))
