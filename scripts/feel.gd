extends Node
## Hands out the numbers of the fighting (data/feel.tres; what each one means is in feel/fight_feel.gd). In a debug run the file is
## read again whenever it is saved, so it can be tuned while the game runs.

const FILE := "res://data/feel.tres"
var now: FightFeel = load(FILE)
## The test bench's switch: draw bodies, walls and reaches over the picture.
var draw := false

var _read := 0
var _look := 0.0

func _ready() -> void:
	_read = FileAccess.get_modified_time(FILE)
	set_process(OS.is_debug_build())

func _process(dt: float) -> void:
	_look += dt
	if _look < 0.5:
		return
	_look = 0.0
	var at := FileAccess.get_modified_time(FILE)
	if at != _read:
		_read = at
		var fresh: Resource = ResourceLoader.load(FILE, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
		if fresh is FightFeel:
			now = fresh
			Hud.toast("feel.tres read again", 900)

## "Gentle creatures" in the settings: any blow stops any attack, as it was before.
func answer() -> bool:
	return now.answer and not Prefs.get_pref("gentle", false)

## A creature's numbers, as the scripts use them.
func creature(kind: String) -> Dictionary:
	var c: CreatureFeel = now.creatures.get(kind)
	if c == null:
		push_error("no creature '%s' in data/feel.tres" % kind)
		c = CreatureFeel.new()
	return {"hp": c.health, "dmg": c.damage, "speed": c.speed, "xp": c.xp, "el": "" if c.element == "none" else c.element, "tell": c.tell,
		"weight": c.weight, "small": c.small, "style": c.style}

## The controller shakes in her hands. (Its own switch in the settings.)
func buzz(weak: float, strong: float, seconds: float) -> void:
	if not now.heft or not Prefs.get_pref("rumble", true) or not Inp.on_pad():
		return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak * now.rumble, strong * now.rumble, seconds)
