extends Node
## Preferences that belong to the machine, not to a save: text speed, screen shake, language, volumes, key bindings, tester switches.

## Where saves and preferences are kept. AFG_USER points tests at a folder of their own, so they never touch a real save.
var DIR := "user://"
const TEXT_SPEEDS := [["slow", 0.6], ["normal", 1.0], ["fast", 2.0], ["instant", 99.0]]

var _v: Dictionary = {}

func _init() -> void:
	var other := OS.get_environment("AFG_USER")
	if other != "":
		DirAccess.make_dir_recursive_absolute(other)
		DIR = other.path_join("")
		if not DIR.ends_with("/"):
			DIR += "/"
	var got: Variant = str_to_var(FileAccess.get_file_as_string(DIR + "afg-prefs.txt")) if FileAccess.file_exists(DIR + "afg-prefs.txt") else null
	_v = got if got is Dictionary else {}

func get_pref(k: String, or_else: Variant = null) -> Variant:
	return _v.get(k, or_else)

func set_pref(k: String, v: Variant) -> void:
	_v[k] = v
	var f := FileAccess.open(DIR + "afg-prefs.txt", FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(_v))

func text_speed() -> float:
	return float(get_pref("text", 1.0))

func shake() -> bool:
	return bool(get_pref("shake", true))
