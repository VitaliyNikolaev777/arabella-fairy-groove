extends Node
## One set of actions for keyboard and gamepad (a Steam Deck is a standard gamepad), the same layout as the Phaser game. (Game/src/core/input.ts)
## use X/J, talk-or-do A/E, hop B/K, brace L2/L, wrath Y/F, bond R1+Y/R, eat R2/G, next dish View/T, companion R3/V, tools L1 R1/Tab Q, menu Start/Esc.

const ACTIONS := ["use", "interact", "hop", "brace", "wrath", "bond", "eat", "basket", "party", "prev", "next", "menu", "up", "down", "left", "right"]
const KEYS := {
	"use": [KEY_J, KEY_Z], "interact": [KEY_E, KEY_SPACE, KEY_ENTER], "hop": [KEY_K, KEY_X], "brace": [KEY_L, KEY_C, KEY_SHIFT],
	"wrath": [KEY_F], "bond": [KEY_R], "eat": [KEY_G], "basket": [KEY_T], "party": [KEY_V],
	"prev": [KEY_TAB], "next": [KEY_Q], "menu": [KEY_ESCAPE],
	"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
}
## Pad buttons by the web's standard numbers: 0 A, 1 B, 2 X, 3 Y, 4 L1, 5 R1, 6 L2, 7 R2, 8 View, 9 Menu, 10 L3, 11 R3, 12-15 d-pad.
const PAD := {
	"use": 2, "interact": 0, "hop": 1, "brace": 6, "wrath": 3, "bond": -1, "eat": 7, "basket": 8, "party": 11, "prev": 4, "next": 5, "menu": 9,
	"up": 12, "down": 13, "left": 14, "right": 15,
}
const PAD_NAMES := ["A", "B", "X", "Y", "L1", "R1", "L2", "R2", "View", "Menu", "L3", "R3", "Up", "Down", "Left", "Right"]
const JOY := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, -1, -1, JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

## The next key or pad button pressed while the settings wait for one: { device, code }, or {} if Escape cancels.
signal captured(got: Dictionary)

## Which device was touched last; the prompts follow it.
var device := "key"
## A number key pressed this frame (1 to 9), or 0.
var digit := 0

var _key: Dictionary = {}       # action -> first key now
var _pad: Dictionary = {}       # action -> pad button number now
var _now: Dictionary = {}
var _before: Dictionary = {}
var _wanting := false
## The game's window is not the one in front (scripts/main.gd): a pad still reports its buttons then, and they are not meant for her.
var asleep := false
var _trigger_was := [false, false]

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000   # read before anything else looks
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.5)

func _ready() -> void:
	_apply()

func _apply() -> void:
	var b: Dictionary = Prefs.get_pref("bindings", {"key": {}, "pad": {}})
	for a in ACTIONS:
		_key[a] = b["key"].get(a, KEYS[a][0])
		_pad[a] = b["pad"].get(a, PAD[a])
		InputMap.action_erase_events(a)
		for k in [_key[a]] + KEYS[a].slice(1):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		var n: int = _pad[a]
		if n >= 0 and JOY[n] >= 0:
			var j := InputEventJoypadButton.new()
			j.button_index = JOY[n]
			j.device = -1
			InputMap.action_add_event(a, j)
		elif n >= 0:
			var m := InputEventJoypadMotion.new()
			m.axis = JOY_AXIS_TRIGGER_LEFT if n == 6 else JOY_AXIS_TRIGGER_RIGHT
			m.axis_value = 1.0
			m.device = -1
			InputMap.action_add_event(a, m)

## Give an action a new key or pad button. Whatever action had it takes the old one in exchange.
func rebind(action: String, dev: String, code: int) -> void:
	var b: Dictionary = Prefs.get_pref("bindings", {"key": {}, "pad": {}})
	var now := _key if dev == "key" else _pad
	for a in ACTIONS:
		if a != action and now[a] == code:
			b[dev][a] = now[action]
	b[dev][action] = code
	Prefs.set_pref("bindings", b)
	_apply()

func reset_bindings() -> void:
	Prefs.set_pref("bindings", {"key": {}, "pad": {}})
	_apply()

## Await the next key or button, for the settings page.
func capture() -> Dictionary:
	_wanting = true
	return await captured

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		device = "key"
		if _wanting:
			_wanting = false
			get_viewport().set_input_as_handled()
			captured.emit({} if e.physical_keycode == KEY_ESCAPE else {"device": "key", "code": e.physical_keycode})
			return
		if e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_9:
			digit = e.physical_keycode - KEY_0
	elif e is InputEventJoypadButton and e.pressed:
		device = "pad"
		if _wanting and JOY.has(e.button_index):
			_wanting = false
			captured.emit({"device": "pad", "code": JOY.find(e.button_index)})
	elif e is InputEventJoypadMotion and absf(e.axis_value) > 0.5:
		device = "pad"
		if _wanting and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_wanting = false
			captured.emit({"device": "pad", "code": 6 if e.axis == JOY_AXIS_TRIGGER_LEFT else 7})

func _process(_dt: float) -> void:
	_before = _now
	_now = {}
	for a in ACTIONS:
		_now[a] = not _wanting and not asleep and (Input.is_action_pressed(a) or Input.is_action_just_pressed(a))   # a tap shorter than a frame still counts
	# On a pad the bond skill is Y with R1 held, so it shares no button of its own.
	if _pad["bond"] < 0 and not asleep:
		for id in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(id, JOY[_pad["next"]]) and Input.is_joy_button_pressed(id, JOY[_pad["wrath"]]):
				_now["bond"] = true
				_now["wrath"] = false
				_now["next"] = false
	call_deferred("_clear_digit")

func _clear_digit() -> void:
	digit = 0

## Is she being played on a controller at this moment?
func on_pad() -> bool:
	return device != "key"

func pressed(a: String) -> bool:
	return bool(_now.get(a, false)) and not bool(_before.get(a, false))

func held(a: String) -> bool:
	return bool(_now.get(a, false))

## Movement, length at most 1: the stick pushed furthest on any controller, plus the keys and the d-pad.
func move() -> Vector2:
	var stick := Vector2.ZERO
	if asleep:
		return stick
	for id in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if v.length() > 0.25 and v.length() > stick.length():
			stick = v
	return (stick + Vector2(float(held("right")) - float(held("left")), float(held("down")) - float(held("up")))).limit_length(1.0)

func label(a: String) -> String:
	if device == "pad":
		if a == "bond" and _pad["bond"] < 0:
			return "%s+%s" % [PAD_NAMES[_pad["next"]], PAD_NAMES[_pad["wrath"]]]
		return PAD_NAMES[_pad[a]] if _pad[a] >= 0 else ""
	return OS.get_keycode_string(_key[a]).replace("Escape", "Esc")

## What is plugged in, for the Controls page.
func pad_names() -> String:
	var out: Array = []
	for id in Input.get_connected_joypads():
		out.append(Input.get_joy_name(id))
	return "  ·  ".join(out) if out else "none found"
