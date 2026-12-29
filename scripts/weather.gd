class_name Weather
extends Node2D
## Things that fall or drift across the screen: rain, snow, and on dry days whatever the season sheds.
## A fixed pool of pictures moved in screen space; nothing is created or destroyed while it runs. (Game/src/world/weather.ts)
## One is enough for the whole game: the Hud holds it (it must sit on a CanvasLayer), and calls update(kind, dt) every frame.

const LOOK := {
	"rain": {"tex": ["rain-streak"], "n": 80, "size": 46, "vx": -260, "vy": 1500, "spin": 0, "alpha": 0.75},
	"snow": {"tex": ["snowflake-a", "snowflake-b"], "n": 70, "size": 26, "vx": 40, "vy": 130, "spin": 40, "alpha": 0.95},
	"leaf": {"tex": ["leaf-gold", "leaf-red"], "n": 14, "size": 40, "vx": 120, "vy": 110, "spin": 120, "alpha": 0.95},
	"petal": {"tex": ["petal-pink"], "n": 12, "size": 30, "vx": 90, "vy": 80, "spin": 90, "alpha": 0.9},
	"seed": {"tex": ["dandelion-seed"], "n": 9, "size": 34, "vx": 70, "vy": -18, "spin": 20, "alpha": 0.9},
	"ember": {"tex": ["ember-spark"], "n": 22, "size": 22, "vx": 20, "vy": -120, "spin": 0, "alpha": 0.9},
	"dust": {"tex": ["dust-mote"], "n": 16, "size": 18, "vx": 12, "vy": -8, "spin": 0, "alpha": 0.5},
}
const FRONT := {"arabella": "manor", "pip": "sunleaf", "ember": "forge", "bramble": "chalet", "lumi": "observatory", "barnaby": "moss-and-key"}

var kind := ""
var _bits: Array[Sprite2D] = []
var _t := 0.0

func _init() -> void:
	for i in 80:
		var s := Sprite2D.new()
		s.visible = false
		add_child(s)
		_bits.append(s)

## What a dry day sheds, by season.
static func drift(season: String) -> String:
	return {"Autumn": "leaf", "Spring": "petal", "Summer": "seed"}.get(season, "")

## What the sky does now, out of doors: rain, snow, the season's own drift by day when there is wind, or "".
static func outdoors() -> String:
	if G.s["rain"]:
		return "snow" if G.season() == "Winter" else "rain"
	return "" if G.s["still"] or G.is_night() else drift(G.season())

## The picture of a house front for the hour and the season: lit windows after dark, snow on the roof in winter, the day picture otherwise.
static func front_key(id: String, night: bool, winter: bool) -> String:
	var n := "st-night-and-weather-%s-night" % FRONT[id]
	var s := "st-night-and-weather-%s-snow" % FRONT[id]
	if night and Tex.exists(n):
		return n
	return s if winter and Tex.exists(s) else "bld-" + id

func update(what: String, dt: float) -> void:
	if what != kind:
		kind = what
		for k in _bits.size():
			var b := _bits[k]
			b.visible = kind != "" and k < LOOK[kind]["n"]
			if not b.visible:
				continue
			var look: Dictionary = LOOK[kind]
			var t := Tex.tex("st-weather-" + str(look["tex"][k % look["tex"].size()]))
			var size: float = look["size"] * (0.7 + (k % 5) * 0.12)
			b.texture = t
			if t:
				b.scale = Vector2(size / t.get_width(), size / t.get_height())
			b.modulate.a = look["alpha"]
			b.rotation_degrees = 10.0 if kind == "rain" else k * 47.0
	if kind == "":
		return
	_t += dt
	var L: Dictionary = LOOK[kind]
	var screen := get_viewport().get_visible_rect().size
	for k in int(L["n"]):
		var speed := 1 + (k % 4) * 0.18
		var sway := 0.0 if kind == "rain" else sin(_t * (0.8 + k % 3 * 0.3) + k) * 26
		var px := fposmod(k * 197.3 + _t * L["vx"] * speed, screen.x + 200) - 100 + sway
		var py := fposmod(k * 131.7 + _t * L["vy"] * speed, screen.y + 120) - 60
		_bits[k].position = Vector2(px, py)
		if L["spin"]:
			_bits[k].rotation_degrees = k * 47.0 + _t * L["spin"] * (1 if k % 2 else -1)
