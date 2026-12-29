@tool
class_name EventCondition
extends Resource
## When something may happen. Every box that is filled in must be true; empty boxes do not matter.

@export_group("Story")
## Flags that must be set: your own (from a SET_FLAG step) or the game's. A finished friendship event is a flag with its id: "pip_04".
@export var flags_set: PackedStringArray = []
## Flags that must not be set.
@export var flags_not_set: PackedStringArray = []
@export_enum("nobody", "pip", "ember", "lumi", "bramble") var friend := "nobody"
## Hearts that friend must have.
@export_range(0, 10) var hearts_at_least := 0
@export_range(0, 10) var hearts_at_most := 10
## Only while that friend walks with Arabella.
@export var friend_in_party := false
@export_group("Time")
@export var seasons: Array[String] = []
@export_range(1, 28) var day_from := 1
@export_range(1, 28) var day_to := 28
@export_range(1, 20) var year_from := 1
@export_range(0, 24) var hour_from := 0
@export_range(0, 24) var hour_to := 24
@export_enum("any", "dry", "rain or snow") var weather := "any"
@export_group("Bag")
@export var item := ""
@export var item_count := 1
@export var dish_in_basket := ""
@export var dew_at_least := 0

func met() -> bool:
	for f in flags_set:
		if not G.flag(f):
			return false
	for f in flags_not_set:
		if G.flag(f):
			return false
	if friend != "nobody":
		var h: int = G.s["hearts"][friend]
		if h < hearts_at_least or h > hearts_at_most or (friend_in_party and G.s["party"] != friend):
			return false
	if not seasons.is_empty() and not G.season() in seasons:
		return false
	var d := G.day_of_season()
	if d < day_from or d > day_to or G.year() < year_from:
		return false
	var hour := fmod(G.s["minutes"] / 60.0, 24.0)
	# from 20 to 4 means over midnight
	if not ((hour >= hour_from and hour < hour_to) if hour_from <= hour_to else (hour >= hour_from or hour < hour_to)):
		return false
	if weather != "any" and bool(G.s["rain"]) != (weather != "dry"):
		return false
	if item != "" and G.have(item) < item_count:
		return false
	return (dish_in_basket == "" or G.has_dish(dish_in_basket)) and G.s["dew"] >= dew_at_least
