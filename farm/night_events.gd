class_name FarmNightEvents
extends RefCounted
## What comes out of the dark: slimes after eight in the evening, and the two story nights in Lumi's care, five fireflies into five
## jars (her fourth) and three waves while her lantern gutters (her fifth).

const TW := Defs.TW
const TH := Defs.TH
const WAVES := [["nightcap", "nightcap"], ["midnight-wolf", "nightcap"], ["timber-wolf", "midnight-wolf", "nightcap"]]

signal jars_full
signal waves_over

var yard: Node
var _flies: Array = []           # { x, y, ph, img }
var _jars: Array = []            # { x, y, full }
var _t := 0.0
var _wave := 0                   # the next wave, from 1; 0: no story night
var _told := 0                   # the wave Lumi has spoken before
var _wave_in := 0.0
var _slime_in := 8.0

func _init(y: Node) -> void:
	yard = y

func tick(dt: float) -> void:
	_t += dt
	if not _jars.is_empty():
		_tick_flies(dt)
	if _wave > 0:
		_tick_waves(dt)

# ---- fireflies ----
## Five jars beside her, five fireflies out over the rows. Returns when every jar is full.
func fireflies() -> void:
	var post := FarmNeighbours.LUMI
	for i in 5:
		var jar := Vector2((post.x - 2 + i + 0.5) * TW, (post.y + 1.6) * TH)
		var t := Tex.tex("st-minigame-jar")
		yard.sorted_layer().add_child(Tex.standing(t, jar.x, jar.y, 0.5, 0.5, 84, 84, jar.y))
		_jars.append({"x": jar.x, "y": jar.y, "full": false})
		var a := i * 1.26 + 0.4
		var fly := FarmLandArt.oval(18, 18, Color(1.0, 0.953, 0.627, 0.95), true)
		yard.over_layer().add_child(fly)
		_flies.append({"x": (post.x + 0.5) * TW + cos(a) * TW * 5.5, "y": (post.y + 0.5) * TH + sin(a) * TH * 4.5, "ph": i * 1.7, "img": fly})
	await jars_full

func _tick_flies(dt: float) -> void:
	for fly: Dictionary in _flies.duplicate():
		var at := Vector2(fly["x"], fly["y"])
		var pull := _pull(at)
		at += pull * dt
		at += Vector2(cos(_t * 2.3 + fly["ph"]), sin(_t * 3.1 + fly["ph"])) * 26 * dt
		fly["x"] = at.x
		fly["y"] = at.y
		fly["img"].position = at
		fly["img"].modulate.a = 0.6 + sin(_t * 6 + fly["ph"]) * 0.35
		for jar in _jars:
			if jar["full"] or Vector2(jar["x"], jar["y"] - 30).distance_to(at) >= TW * 0.8:
				continue
			jar["full"] = true
			fly["img"].position = Vector2(jar["x"], jar["y"] - 26)
			_flies.erase(fly)
			Sfx.play("pickup")
			Hud.toast(Story.text("farm.jar_filled", {"n": 5 - _flies.size()}), 1200)
			break
	if _flies.is_empty():
		_jars = []
		jars_full.emit()

## Where a firefly is drawn, in pixels a second. A row wet from the can within five tiles pulls; Arabella's damp boots pull hardest.
func _pull(at: Vector2) -> Vector2:
	var f: FarmModel = yard.farm
	var her := Vector2(yard.player.px, yard.player.py - 60)
	var to_her := her.distance_to(at)
	if to_her < TW * 3.2 and to_her > 60:
		return (her - at).normalized() * 150
	var best := TW * 5
	var pull := Vector2.ZERO
	var cx := int(floor(at.x / TW))
	var cy := int(floor(at.y / TH))
	for y in range(cy - 5, cy + 6):
		for x in range(cx - 5, cx + 6):
			if not FarmModel.inside(x, y) or not f.wet_can[FarmModel.idx(x, y)]:
				continue
			var bed := Vector2((x + 0.5) * TW, (y + 0.5) * TH)
			var d := bed.distance_to(at)
			if d < best and d > 30:
				best = d
				pull = (bed - at).normalized() * 110
	return pull

# ---- waves ----
## Three waves out of the dark while her lantern gutters. Returns when the last creature falls.
func waves() -> void:
	_wave = 1
	_told = 0
	_wave_in = 1.5
	yard.clear_enemies()
	yard.lumi.pose("dim")
	await waves_over

func _tick_waves(dt: float) -> void:
	if not yard.enemies.is_empty() or G.locked > 0:
		return
	_wave_in -= dt
	if _wave_in > 0:
		return
	if _wave > WAVES.size():
		_wave = 0
		yard.lumi.pose("")
		yard.lumi.rest()
		waves_over.emit()
		return
	if _wave > 1 and _told != _wave:
		# A word from Lumi with the field clear, then the next wave.
		_told = _wave
		_wave_in = 0.5
		Hearts.wave_word(_wave)
		return
	Sfx.play("wolf-howl", 0.7)
	Hud.toast(Story.text("farm.wave", {"n": _wave, "of": WAVES.size()}), 1600)
	var kinds: Array = WAVES[_wave - 1]
	for i in kinds.size():
		_out_of_the_dark(kinds[i], 6, 5, 30, i)
	_wave += 1
	_wave_in = 2.5

## A creature steps out on free ground on a ring of this many tiles round her. `hedged`: planted thistles keep it off.
func _out_of_the_dark(kind: String, across: float, down: float, tries: int, turn := 0.0, hedged := false) -> void:
	for n in tries:
		var a := randf() * TAU + turn
		var x := int(floor(yard.player.px / TW + cos(a) * across))
		var y := int(floor(yard.player.py / TH + sin(a) * down))
		if yard.farm.blocked(x, y) or (hedged and _hedge_near(x, y)):
			continue
		yard.add_enemy(kind, (x + 0.5) * TW, (y + 0.7) * TH)
		return

# ---- an ordinary night ----
## Slimes come out after dark, away from thistle hedges. Star lanterns keep all but canal-bred ones off: stagnant canals breed
## Spring Slimes, hedge or no hedge.
func raid(dt: float) -> void:
	_slime_in -= dt
	if G.s["minutes"] < 20 * 60 or _slime_in > 0 or yard.enemies.size() >= 3 or _wave > 0 or G.flag("no_raids"):
		return
	var murk: Array = []
	for k in FarmModel.N:
		if yard.farm.stale[k]:
			murk.append(k)
	if G.flag("star_lanterns") and murk.is_empty():
		return
	_slime_in = 14.0
	if not murk.is_empty() and randf() < 0.5:
		var k: int = murk.pick_random()
		yard.add_enemy("spring-slime", (k % FarmModel.FW + 0.5) * TW, (k / FarmModel.FW + 0.7) * TH)
	else:
		_out_of_the_dark("sprout-slime", 7, 6, 20, 0.0, true)

## The Thistle Crown makes every hedge reach twice as far.
func _hedge_near(x: int, y: int) -> bool:
	var r := 6 if G.flag("thistle_crown") else 3
	for ty in range(y - r, y + r + 1):
		for tx in range(x - r, x + r + 1):
			if FarmModel.inside(tx, ty) and yard.farm.kind_at(FarmModel.idx(tx, ty)) == "hedge-thistle":
				return true
	return false
