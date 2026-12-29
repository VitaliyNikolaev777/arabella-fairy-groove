class_name FarmSprocket
extends RefCounted
## Sprocket the gear-fairy, once Ember has built it. It hovers by the door, and its round is done for real and in sight: it flies
## (over anything) to each dry planted bed and each ripe crop, a dozen of each in a day, waters or cuts, and carries what it cut
## back to the door, where it goes into the bag. What it had not reached by night is done then (Estate.sprocket_finish).

const TW := Defs.TW
const TH := Defs.TH
const SIZE := 150.0
const SPEED := 430.0

var yard: Node
var x := 0.0
var y := 0.0
var _spr: Sprite2D
var _key := ""
var _home := Vector2.ZERO
var _busy := false          # out on its round
var _wait := 0.0            # seconds it stays at what it is doing
var _look := 0.0            # seconds until it looks for work again
var _job: Dictionary = {}   # { k, job: "water" | "snip" }
var _hold: Dictionary = {}  # crop -> how many it carries
var _bob := 0.0
var _seen := 20.0           # seconds since it was last remarked on

func _init(yard_: Node) -> void:
	yard = yard_
	_home = Vector2((FarmModel.HOUSE["doorX"] + 1.6) * TW, (FarmModel.HOUSE["doorY"] + 0.4) * TH)
	x = _home.x
	y = _home.y
	_spr = Sprite2D.new()
	yard.sorted_layer().add_child(_spr)
	_show("hover")
	_put((FarmModel.HOUSE["doorY"] + 1) * TH)

func _show(what: String) -> void:
	var t := Tex.tex("st-sprocket-" + what)
	if t == null or what == _key:
		return
	_key = what
	_spr.texture = t
	_spr.scale = Vector2(SIZE / t.get_width(), SIZE / t.get_height())

func _put(depth: float) -> void:
	_spr.position = Vector2(x, depth)
	_spr.offset = Vector2(0, (y - depth) / _spr.scale.y)

func tick(dt: float, at_ease: bool) -> void:
	if not yard.ending:
		_round(dt)
	# It is noticed now and then: bumped into when she walks through it, otherwise about its business.
	_seen += dt
	if _seen > 45 and at_ease:
		var far := Vector2(x, y).distance_to(Vector2(yard.player.px, yard.player.py))
		if far < 420:
			_seen = 0.0
			Barks.react_sprocket(yard, "bumped" if far < 90 else ["watering", "done", "praised", "ignored"].pick_random(), x, y)

func _round(dt: float) -> void:
	if not _busy:   # hovering by the door
		_bob += dt
		y = _home.y - 8 + cos(_bob * PI / 0.9) * 8
		_put((FarmModel.HOUSE["doorY"] + 1) * TH)
	if _wait > 0:
		_wait -= dt
		return
	var home := not _busy or Vector2(x, y).distance_to(_home) < 30
	if _job.is_empty():
		if home and _hold.is_empty():
			_look -= dt
			if _look > 0:
				return   # nothing to do: it looks again in a moment
		_look = 1.5
		_job = _next()
		if _job.is_empty() and home:
			unload(true)
			if _busy:
				_busy = false
				_bob = 0.0
				_show("hover")
				_spr.flip_h = false
				x = _home.x
				y = _home.y
			return
	_busy = true
	var to := _home if _job.is_empty() else _over(_job["k"])
	var d := to - Vector2(x, y)
	var step := SPEED * dt
	if d.length() > step:
		x += d.normalized().x * step
		y += d.normalized().y * step
		_show("carry" if not _hold.is_empty() else "fly")
		if absf(d.x) > 4:
			_spr.flip_h = d.x < 0
		_put(y + 90)
		return
	x = to.x
	y = to.y
	_put(y + 90)
	if _job.is_empty():
		return
	var job := _job
	_job = {}
	if _do(job["k"], job["job"]):
		var watered: bool = job["job"] == "water"
		_show(job["job"])
		Sfx.play("water-can" if watered else "harvest", 0.25)
		if watered:
			yard.sync_ground()
		_wait = 0.7

static func _over(k: int) -> Vector2:
	return Vector2((k % FarmModel.FW + 0.5) * TW, (k / FarmModel.FW + 0.15) * TH)

## The nearest dry bed or ripe crop, or {} when its dozens are used up or nothing needs it.
func _next() -> Dictionary:
	var f: FarmModel = yard.farm
	var may_water := Estate.sprocket_count("w") < Estate.SPROCKET_DOZEN
	var may_cut := Estate.sprocket_count("h") < Estate.SPROCKET_DOZEN
	var best: Dictionary = {}
	var near := INF
	if not may_water and not may_cut:
		return best
	for k: int in f.crops:
		var ripe := f.ripe(k % FarmModel.FW, k / FarmModel.FW)
		var job := ""
		if may_cut and ripe:
			job = "snip"
		elif may_water and not ripe and f.parched(k):
			job = "water"
		var d := _over(k).distance_to(Vector2(x, y))
		if job != "" and d < near:
			near = d
			best = {"k": k, "job": job}
	return best

func _do(k: int, job: String) -> bool:
	var f: FarmModel = yard.farm
	var cx := k % FarmModel.FW
	var cy := k / FarmModel.FW
	if job == "water":
		if not f.parched(k) or not f.water_by_hand(cx, cy):
			return false
		Estate.sprocket_count("w", 1)
		return true
	var got := f.harvest(cx, cy)
	if got == "":
		return false
	_hold[got] = int(_hold.get(got, 0)) + 1
	Estate.sprocket_count("h", 1)
	G.set_flag("harvested")
	yard.redraw_crop(k)
	return true

## What it is carrying goes into the bag: said aloud when it lands with it, quietly when the farm is left or saved.
func unload(tell := false) -> void:
	var names: Array = []
	for id in _hold:
		G.give(id, _hold[id])
		names.append("%d %s" % [_hold[id], Lang.t(Defs.CROPS[id]["name"])])
	_hold = {}
	if tell and not names.is_empty():
		Sfx.play("harvest", 0.5)
		Hud.toast(Story.text("farm.sprocket_brought", {"what": ", ".join(names)}), 2600)
