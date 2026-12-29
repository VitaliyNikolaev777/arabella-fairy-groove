class_name Npc
extends Node2D
## Somebody standing on the map: a fairy, a shopkeeper, a passer-by. (Npc and the size helpers in Game/src/world/actors.ts.)
##
## The place makes one with Npc.new(place, id, name, x, y), adds it to its sorted_layer(), and calls each frame whichever suits:
##   wander(dt, hold)            strolls along `roam`
##   potter(dt, hold)            small steps and bits of work about her own spot
##   attend(here, dt, view, wet) is she supposed to be here? walks off the screen when not, comes back when so
## `hold` is true while she should stand still: Arabella is close, or a talk is going on.

const ACTOR_SCALE := (128.0 * 1.74) / 328.0   ## the walking sheets are drawn for 1.74 tiles tall
## Bramble is drawn as a tall adult with a small head; at the common scale she looks shrunken beside the others. Her footprint
## stays one tile. Vesper is a grown woman under a wide hat: beside the others she read as a child.
const TALL := {"bramble": 1.38, "vesper": 1.3, "nerine": 1.3}

var place: Node
var id := ""
var called := ""
## Where her feet are. `position` follows it.
var x := 0.0
var y := 0.0
var sprite: Sprite2D
## Set to { from, to, wait } to make this one stroll back and forth between two x positions.
var roam: Dictionary = {}
## The side her anvil is on ("left", "right"), when she stands at one: then most of what she does is hammering at it.
var bench := ""

var _heading := 1
var _step := 0.0
var _gone := 0.0       # how far she has walked, in pixels: the legs follow the ground, not the clock
var _talking := false
var _posed := false
var _home: Variant = null            # where she stands when she is here (Vector2)
var _going := 0                      # -1, 1: walking off that side of the screen
var _round := 0                      # -1 up, 1 down: the way she is going round water in front of her
var _idle := {"wait": 2.0 + randf() * 4.0, "to": 0.0, "act": "", "t": 0.0, "side": "right"}
var _trip: Dictionary = {}           # an errand away from her spot: { path, n, work, t, face, back, leave }

func _init(where: Node, who: String, name_: String, at_x: float, at_y: float) -> void:
	place = where
	id = who
	called = name_
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	_look("ch-%s-front-1" % id)
	_put(at_x, at_y)

func _draw() -> void:
	# the shadow on the ground
	draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, Defs.TW * 0.45, Color(0.11, 0.043, 0.122, 0.36))

# ---- pictures ----
static func scale_of(who: String) -> float:
	return ACTOR_SCALE * float(TALL.get(who, 1.0))

## How much higher than the others this one's head is, in pixels: a speech bubble is lifted by it so it never covers a tall one's face.
static func head_lift(who: String) -> int:
	return roundi(Defs.TW * 1.74 * (float(TALL.get(who, 1.0)) - 1.0))

## The painted part of a picture: { w, h, frame }, the width and height in its own pixels of everything that is not clear, and its
## full height. Measured once per picture; {} if it cannot be read.
static var _boxes: Dictionary = {}
static func content_box(key: String) -> Dictionary:
	if _boxes.has(key):
		return _boxes[key]
	var box: Dictionary = {}
	var t := Tex.tex(key)
	var img: Image = t.get_image() if t else null
	if img:
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width()
		var h := img.get_height()
		var data := img.get_data()
		var x0 := w
		var x1 := -1
		var y0 := h
		var y1 := -1
		for py in range(0, h, 2):
			for px in range(0, w, 2):
				if data[(py * w + px) * 4 + 3] > 40:
					x0 = mini(x0, px)
					x1 = maxi(x1, px)
					y0 = mini(y0, py)
					y1 = maxi(y1, py)
		if x1 >= x0:
			box = {"w": x1 - x0 + 2, "h": y1 - y0 + 2, "frame": h}
	_boxes[key] = box
	return box

## Kneeling, bundled up or with an arm raised, a figure's height says little about her size, so these are matched by the head, from hair to chin:
## her head in the standing picture divided by her head in this one, both in their own pixels. (Bramble standing: 42.)
const HEADS := {"st-fairy-story-bramble-cast": ["bramble", 42.0 / 84.0], "st-fairy-story-bramble-sick": ["bramble", 42.0 / 87.0],
	"st-fairy-story-lumi-bright": ["lumi", 60.0 / 77.0]}

## How large to draw a painted pose so that the figure in it is the size of the same character standing.
## The poses fill their frames far more than the walking sheets do, so a size given in tiles made every pose a giant.
## `stand_h` is the height on screen of the standing figure's painted part. An upright pose is matched by height, with a
## little over for a raised arm, a lantern or a hammer; a pose that is wider than tall (lying, crouched, fallen) by its length.
static func pose_size(key: String, stand_h: float, fallback: float) -> float:
	var b := content_box(key)
	if b.is_empty() or stand_h <= 0:
		return fallback
	var by_head: Array = HEADS.get(key.trim_suffix("-left"), [])
	if by_head:
		return b["frame"] * by_head[1] * stand_h / float(content_box("ch-%s-front-1" % by_head[0]).get("h", b["frame"]))
	# sitting or bundled up she is shorter than standing: matched by height alone her head came out half as big again
	var pose := key.trim_suffix("-left")
	var sat := 0.68 if pose.ends_with("-asleep") else (0.82 if pose.ends_with("-sick") else 1.0)
	return sat * b["frame"] * (1.18 * stand_h / b["h"] if b["h"] >= b["w"] * 1.05 else 1.02 * stand_h / b["w"])

## The height on screen of a character's standing figure (the painted part of her front frame).
static func stand_height(who: String, scale_ := 0.0) -> float:
	var b := content_box("ch-%s-front-1" % who)
	return float(b.get("h", 328.0 * 0.9)) * (scale_ if scale_ > 0 else scale_of(who))

## The pictures of a walk, in order. The cast have four a side that make one stride (foot down, low, passing, reaching). The passers-by have
## two, both with the legs apart: between them they pass through their standing picture, or they would slide along like skaters.
const WALK := ["walk-1", "walk-2", "walk-3", "walk-4"]
const WALK_OF_TWO := ["walk-1", "idle", "walk-2", "idle"]
const WALK_OF := {"saffron": ["walk-1", "walk-3", "walk-2", "walk-4"]}   # drawn in another order

## Picture number n of the walk to that side.
static func walk_key(who: String, side: String, n: int) -> String:
	var order: Array = WALK_OF.get(who, WALK) if Tex.exists("ch-%s-%s-walk-4" % [who, side]) else WALK_OF_TWO
	var k := "ch-%s-%s-%s" % [who, side, order[n % 4]]
	return k if Tex.exists(k) else "ch-%s-front-1" % who

## Pixels of ground a picture of the walk lasts for. In a hurry the strides are longer.
const PACE := 24.0
const PACE_OF_TWO := 30.0
## Take a step: she has moved this far since the last frame. Returns the number of the picture to show.
func _stride(far: float, dt: float) -> int:
	_gone += far
	var pace := PACE if Tex.exists("ch-%s-left-walk-4" % id) else PACE_OF_TWO
	return int(_gone / maxf(pace, far / maxf(dt, 0.001) / 9.0))

## Up and down there are two pictures, standing and one step: stand, step, stand, and the step mirrored, so that both feet have their turn.
const UP_DOWN := [1, 2, 1, 2]
func _look_along(way: String, far: float, dt: float) -> void:
	_gone += far
	var n := int(_gone / maxf(PACE_OF_TWO, far / maxf(dt, 0.001) / 8.0)) % 4
	_look("ch-%s-%s-%d" % [id, way, UP_DOWN[n]])
	mirror(sprite, id, n == 3)

## Whose step is mirrored from the waist down only (at this part of the picture's height): Pip's watering can would jump from hip to hip.
const LEGS_ONLY := {"pip": 0.72}
static var _legs: Shader
## Show a sprite's picture mirrored, or not.
static func mirror(s: Sprite2D, who: String, on: bool) -> void:
	s.material = null
	s.flip_h = on and not LEGS_ONLY.has(who)
	if not on or s.flip_h:
		return
	if _legs == null:
		_legs = Shader.new()
		_legs.code = """shader_type canvas_item;
uniform float waist = 0.72;
uniform float middle = 0.5;
void fragment() {
	vec2 at = UV;
	if (at.y > waist) {
		at.x = 2.0 * middle - at.x;
	}
	COLOR = at.x < 0.0 || at.x > 1.0 ? vec4(0.0) : texture(TEXTURE, at);
}"""
	if not _turned.has(s.texture):   # one for each picture, made the first time
		var m := ShaderMaterial.new()
		m.shader = _legs
		m.set_shader_parameter("waist", LEGS_ONLY[who])
		m.set_shader_parameter("middle", _middle_at(s.texture, LEGS_ONLY[who]))
		_turned[s.texture] = m
	s.material = _turned[s.texture]
static var _turned: Dictionary = {}

## The middle of what is painted in this row of a picture, as a part of its width.
static func _middle_at(t: Texture2D, part: float) -> float:
	var img := t.get_image()
	if img == null:
		return 0.5
	if img.is_compressed():
		img.decompress()
	var row := int(img.get_height() * part)
	var from := -1
	var to := -1
	for at in img.get_width():
		if img.get_pixel(at, row).a > 0.16:
			from = at if from < 0 else from
			to = at
	return (from + to + 1) / 2.0 / img.get_width() if from >= 0 else 0.5

## One of the walking sheet's pictures, standing on her feet.
func _look(key: String) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	mirror(sprite, id, false)
	var sc := scale_of(id)
	sprite.texture = t
	sprite.scale = Vector2(sc, sc)
	sprite.offset = Vector2(-0.5 * t.get_width(), -320.0 / 328.0 * t.get_height())

## The same by its short name ("left-talk"), if she has it.
func _tex(what: String) -> void:
	var k := "ch-%s-%s" % [id, what]
	if Tex.exists(k):
		_look(k)

func _put(at_x: float, at_y: float) -> void:
	x = at_x
	y = at_y
	position = Vector2(x, y)

# ---- being told what to do ----
## Put her somewhere else for good (for today): her spot, her shadow and where her idle steps return to.
func stand(at_x: float, at_y: float) -> void:
	_home = Vector2(at_x, at_y)
	roam = {}
	_trip = {}
	sprite.position.y = 0
	_put(at_x, at_y)

func home() -> Vector2:
	if _home == null:
		_home = Vector2(x, y)
	return _home

## Turn to face Arabella (at this x) for a talk. rest() ends it.
func look_at_px(px: float) -> void:
	_talking = true
	if not _posed:
		sprite.position.y = 0
		_look("ch-%s-%s-talk" % [id, "left" if px < x else "right"])

func rest() -> void:
	_talking = false
	if not _posed:
		_look("ch-%s-front-1" % id)

## A painted story pose in place of the walking sprite: Bramble kneeling to her staff, Ember with the hammer up, Lumi with the
## lantern high, Bramble under her quilts. "" puts the ordinary sprite back. `size` is only used if the picture cannot be measured.
func pose(what: Variant, size := 128.0 * 2.8, left := false) -> bool:
	if what and pose_on(sprite, id, str(what), left, size):
		_posed = true
		return true
	if _posed:
		_posed = false
		_look("ch-%s-front-1" % id)
	return false

## The same for any sprite of a fairy (a companion casting). False when there is no such picture.
static func pose_on(s: Sprite2D, who: String, what: String, left := false, size := 128.0 * 2.8) -> bool:
	var k := "st-fairy-story-%s-%s%s" % [who, what, "-left" if left else ""]
	if not Tex.exists(k):
		return false
	var t := Tex.tex(k)
	var fit := pose_size(k, stand_height(who), size)
	s.texture = t
	s.scale = Vector2(fit / t.get_width(), fit / t.get_height())
	s.offset = Vector2(-0.5 * t.get_width(), -436.0 / 448.0 * t.get_height())
	mirror(s, who, false)
	s.position.y = 0
	return true

## She is walking off along a path and will be gone at its end (Pip to the Rootway).
func running() -> bool:
	return bool(_trip.get("leave", false))
func away() -> bool:
	return not _trip.is_empty()
func at_home() -> bool:
	return _home == null or Vector2(x, y).distance_to(_home) < 120
## True while she is on her way out: she cannot be stopped for a chat.
func leaving() -> bool:
	return _going != 0

## Walk this path (an array of Vector2 or { x, y }) and be gone at the end of it.
func leave_by(path: Array) -> void:
	if path.is_empty():
		return
	_trip = _new_trip(path, [], x, true)
	_talking = false

## Walk this path, do the `work` (names of pictures: "crouch", "swing", "jump", "look") facing face_x, and walk back the way she came.
func send_on(path: Array, work: Array, face_x: float) -> void:
	if not path.is_empty() and not _posed and _going == 0:
		_trip = _new_trip(path, work, face_x, false)

func _new_trip(path: Array, work: Array, face_x: float, leave: bool) -> Dictionary:
	_idle["to"] = 0.0
	_idle["act"] = ""
	var pts: Array = [Vector2(x, y)]
	for p in path:
		pts.append(p if p is Vector2 else Vector2(p["x"], p["y"]))
	return {"path": pts, "n": 1, "work": work, "t": 0.0, "face": face_x, "back": false, "leave": leave}

# ---- every frame ----
## Pixels a second when nothing presses. An elder leans on a stick, a child skips ahead, and Lumi carries the light people sow by.
func _stroll() -> float:
	if id == "lumi" or id.begins_with("elder"):
		return 76.0
	return 118.0 if id.begins_with("child") else 100.0

func wander(dt: float, hold: bool) -> void:
	if roam.is_empty() or _talking:
		return
	if hold:
		if _step > 0:
			_step = 0
			rest()
		return
	if roam["wait"] > 0:
		roam["wait"] -= dt
		if roam["wait"] <= 0:
			_heading = -1 if x > (roam["from"] + roam["to"]) / 2 else 1
		return
	_step += dt
	_put(x + _heading * _stroll() * dt, y)
	_look(walk_key(id, "left" if _heading < 0 else "right", _stride(_stroll() * dt, dt)))
	if (_heading > 0 and x >= roam["to"]) or (_heading < 0 and x <= roam["from"]):
		roam["wait"] = 2 + randf() * 4
		_step = 0
		_look("ch-%s-front-1" % id)

func _trip_step(dt: float, hold: bool) -> void:
	var tr := _trip
	if hold:
		if _step > 0:
			_step = 0
			sprite.position.y = 0
			_tex("front-1")
		return
	var path: Array = tr["path"]
	if tr["n"] >= 0 and tr["n"] < path.size():   # on the way, there or back
		var to: Vector2 = path[tr["n"]]
		var d := to - Vector2(x, y)
		var go := (190.0 if tr["leave"] else _stroll()) * dt
		if d.length() <= go:
			_put(to.x, to.y)
			tr["n"] += -1 if tr["back"] else 1
		else:
			_put(x + d.normalized().x * go, y + d.normalized().y * go)
		_step += dt
		if absf(d.x) >= absf(d.y):
			_look(walk_key(id, "left" if d.x < 0 else "right", _stride(go, dt)))
		else:
			_look_along("back" if d.y < 0 else "front", go, dt)
		return
	if tr["leave"]:   # down the stair and out of sight
		_trip = {}
		_step = 0
		var t := create_tween().set_parallel()
		t.tween_property(sprite, "modulate:a", 0.0, 0.38)
		t.tween_property(sprite, "position:y", 14.0, 0.38)
		t.chain().tween_callback(func() -> void:
			visible = false
			sprite.modulate.a = 1.0
			sprite.position.y = 0)
		return
	if tr["back"]:   # home again
		_trip = {}
		_step = 0
		_tex("front-1")
		_idle["wait"] = 3 + randf() * 4
		return
	# At the thing: one piece of work after another, turned towards it.
	var side := "left" if tr["face"] < x else "right"
	var each := 1.7
	var k := int(tr["t"] / each)
	var u: float = tr["t"] - k * each
	tr["t"] += dt
	_step = 0
	if k >= tr["work"].size():
		sprite.position.y = 0
		tr["back"] = true
		tr["n"] = path.size() - 2
		return
	var what: String = tr["work"][k]
	if what == "jump":
		_tex(side + "-jump")
		sprite.position.y = -sin(minf(1.0, u / 0.45) * PI) * 24
		if u > 0.5:
			sprite.position.y = 0
			_tex(side + "-talk")
	elif what == "swing":
		_tex("%s-swing-%d" % [side, mini(3, int(u / 0.16) % 5 + 1)])
	elif what == "look":
		_tex(side + ("-think" if u < each * 0.5 else "-talk"))
	else:
		_tex("%s-%s" % [side, what])

const IDLE_ACTS := {"ember": ["swing", "swing", "think"], "pip": ["crouch", "jump", "crouch"], "bramble": ["think", "crouch"]}

## Life on her own spot: after a few seconds of standing she either takes a few steps to one side of it and back
## another time, or does a bit of work (Ember swings her hammer, Pip stoops to a plant and hops, Bramble thinks).
## Returns the name of a sound to play, once ("hammer"), or "".
func potter(dt: float, hold: bool) -> String:
	if running():
		return ""   # attend() walks her out
	if away():
		if _talking or _going != 0 or _posed or not visible:
			if _going != 0 or _posed:
				_trip = {}
			return ""
		_trip_step(dt, hold)
		return ""
	var h := home()
	var d := _idle
	if not G.IDLE_LIFE.on or _posed or _talking or _going != 0 or not visible:
		return ""
	if hold:
		if d["to"] or d["act"] != "":
			d["to"] = 0.0
			d["act"] = ""
			d["wait"] = 1.5
			sprite.position.y = 0
			_tex("front-1")
		return ""
	if d["act"] != "":   # a short piece of work, played once
		var was: float = d["t"]
		d["t"] += dt
		var t: float = d["t"]
		if d["act"] == "swing":
			_tex("%s-swing-%d" % [d["side"], mini(3, int(t / 0.16) % 5 + 1)])
			if t > 2.4:
				d["act"] = ""
			elif int(was / 0.8) != int(t / 0.8) or was == 0.0:
				return "hammer"
		elif d["act"] == "crouch":
			_tex(d["side"] + "-crouch")
			if t > 1.8:
				d["act"] = ""
		elif d["act"] == "think":
			_tex(d["side"] + "-think")
			if t > 2.4:
				d["act"] = ""
		elif d["act"] == "jump":
			_tex(d["side"] + "-jump")
			sprite.position.y = -sin(minf(1.0, t / 0.45) * PI) * 26
			if t > 0.45:
				sprite.position.y = 0
				d["act"] = ""
		if d["act"] == "":
			_tex("front-1")
			d["wait"] = 1 + randf() * 2 if bench != "" else 3 + randf() * 5
		return ""
	if d["to"]:   # a few steps along her row
		var dir := 1 if d["to"] > x else -1
		_step += dt
		d["side"] = "left" if dir < 0 else "right"
		_put(x + dir * _stroll() * dt, y)
		_look(walk_key(id, d["side"], _stride(_stroll() * dt, dt)))
		if (d["to"] - x) * dir <= 0:
			d["to"] = 0.0
			_step = 0
			_tex("front-1")
			d["wait"] = 2 + randf() * 4
		return ""
	d["wait"] -= dt
	if d["wait"] > 0:
		return ""
	var acts: Array = IDLE_ACTS.get(id, ["think"])
	var off := absf(x - h.x) > 30
	if bench != "" and randf() < 0.85:   # at her anvil: hammering, with a look at the work now and then
		if off:
			d["to"] = h.x
		else:
			d["act"] = "swing" if randf() < 0.8 else "think"
			d["t"] = 0.0
			d["side"] = bench
	elif randf() < (0.25 if id == "lumi" else 0.5):
		d["act"] = acts.pick_random()
		d["t"] = 0.0
		if d["act"] == "swing":   # she hammers at her bench, which is on her right
			if off:
				d["act"] = ""
				d["to"] = h.x
			else:
				d["side"] = bench if bench != "" else "right"
	elif id == "lumi":   # on her night watch she paces a good stretch either side of her post, and need not come back to it between
		d["to"] = h.x + (randf() * 2 - 1) * 250
	else:
		d["to"] = h.x if off else h.x + (-1 if randf() < 0.5 else 1) * (50 + randf() * 45)
	return ""

## Called every frame with whether she belongs here now. When she stops belonging (a quest has sent her off, or her
## hours are over) she walks to the nearest side of the screen and only then is gone; she is back at her spot when she returns.
## `view`: what of the world is on screen (Bark.view_of). `wet`: a Callable (x, y) -> bool, true where there is water she must go round.
func attend(here: bool, dt: float, view: Rect2, wet := Callable()) -> void:
	var h := home()
	if here:
		if _going != 0 or not visible:
			_going = 0
			_put(h.x, h.y)
			rest()
			visible = true
			if view.has_point(Vector2(x, y)):
				modulate.a = 0.0
				create_tween().tween_property(self, "modulate:a", 1.0, 0.45)
		return
	if not visible:
		return
	if running():
		_trip_step(dt, false)
		return
	if _going == 0:
		if not view.has_point(Vector2(x, y)):
			visible = false
			return
		_going = -1 if x < view.get_center().x else 1
		_talking = false
		_step = 0
		sprite.position.y = 0
	_step += dt
	# Nobody wades through the pond: with water ahead she turns along its bank, the shorter way, and goes on once she is past it.
	var ahead := func(at_y: float) -> bool:
		if not wet.is_valid():
			return false
		for d in [40, 100]:
			if wet.call(x + _going * d, at_y) or wet.call(x + _going * d, at_y - 30):
				return true
		return false
	if ahead.call(y):
		if _round == 0:
			var up := 99
			var down := 99
			for n in range(1, 12):
				if up == 99 and not ahead.call(y - n * Defs.TH) and not wet.call(x, y - n * Defs.TH):
					up = n
				if down == 99 and not ahead.call(y + n * Defs.TH) and not wet.call(x, y + n * Defs.TH):
					down = n
			_round = -1 if up <= down else 1
		_put(x, y + _round * 230 * dt)
		_look_along("back" if _round < 0 else "front", 230 * dt, dt)
		return
	_round = 0
	_put(x + _going * 230 * dt, y)
	_look(walk_key(id, "left" if _going < 0 else "right", _stride(230 * dt, dt)))
	if x < view.position.x - 90 or x > view.end.x + 90 or y < view.position.y - 90 or y > view.end.y + 260:
		_going = 0
		_round = 0
		visible = false
		_put(h.x, h.y)
		rest()

# ---- walking into a scene ----
## Somebody who is not standing here walks in from the nearer edge of the screen and stops beside Arabella, for a scene they speak in.
## Await it; it returns the way out again: `await leave.call()` walks them back off the same edge.
static func caller(where: Node, who: String, px: float, py: float, wet := Callable()) -> Callable:
	if not Tex.exists("ch-%s-front-1" % who):
		return func() -> void: pass
	var view := Bark.view_of(where)
	var dry := func(a: float, b: float) -> bool:
		if wet.is_valid():
			var at := minf(a, b)
			while at <= maxf(a, b):
				if wet.call(at, py):
					return false
				at += 40
		return true
	# From the nearer edge, unless there is water that way and none the other.
	var left_dry: bool = dry.call(view.position.x, px)
	var right_dry: bool = dry.call(px, view.end.x)
	var near_left := px - view.position.x < view.end.x - px
	var from_left := (left_dry or not right_dry) if near_left else not (right_dry or not left_dry)
	var edge := view.position.x - 120 if from_left else view.end.x + 120
	var n := Npc.new(where, who, "", edge, py)
	where.sorted_layer().add_child(n)
	await n._walk_to(px + (-190 if from_left else 190))
	if not is_instance_valid(n):
		return func() -> void: pass
	n._tex("right-idle" if from_left else "left-idle")
	return func() -> void:
		if not is_instance_valid(n) or not n.is_inside_tree():
			return
		await n._walk_to(edge)
		if is_instance_valid(n):
			n.queue_free()

func _walk_to(to: float) -> void:
	var tree := get_tree()
	var side := "right" if to > x else "left"
	while x != to:
		await tree.process_frame
		if not is_instance_valid(self) or not is_inside_tree():
			return
		var dt := get_process_delta_time()
		_put(move_toward(x, to, 400 * dt), y)
		_look(walk_key(id, side, _stride(400 * dt, dt)))
