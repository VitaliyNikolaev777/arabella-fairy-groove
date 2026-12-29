extends Node
## Pictures by name. The names are the Phaser game's texture keys ("prop-thistle", "ch-arabella-left-walk-2"):
## data/manifest.json lists name -> file, written by tools/export_assets.py.

var _paths: Dictionary = {}
var _cache: Dictionary = {}

func _init() -> void:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/manifest.json"))
	if m is Dictionary:
		_paths = m.get("tex", {})

func exists(key: String) -> bool:
	return _paths.has(key) and tex(key) != null

## The picture for a name, or null if there is none.
func tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D = null
	if _paths.has(key):
		var p := "res://assets/" + str(_paths[key])
		if ResourceLoader.exists(p):
			t = load(p)
	_cache[key] = t
	return t

## A picture standing on the ground. (x, y) is where its foot is; (ox, oy) is where in the picture the foot is, as fractions;
## w and h are its size on screen. `depth` is the line it is sorted by among the things that stand up: it is the node's own y.
static func standing(t: Texture2D, x: float, y: float, ox: float, oy: float, w: float, h: float, depth: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	var sc := Vector2(w / t.get_width(), h / t.get_height())
	s.scale = sc
	s.position = Vector2(x, depth)
	s.offset = Vector2(-ox * t.get_width(), -oy * t.get_height() + (y - depth) / sc.y)
	return s
