class_name Enemy
extends Node2D
## A creature underground: wanders, notices her, shows its attack for a beat, lunges. A port of Enemy in Game/src/world/actors.ts.
## `room` is the scene it lives in: it answers blocked_px(x, y) and is told what happens through room.event(name, arg).

## What each sort can take, do and how it fights is in data/feel.tres (Creatures).
## Drawn larger than the rest: the Underkeep's knights loom over her, wolves are wolf-sized, and the shadows out of the gate must
## be readable in the dark hall. Only the picture and its shadow grow; reach and speed are as they were (builds 17 and 18).
const BIG := {"hollow-armour": 1.5, "hollow-page": 1.35, "timber-wolf": 1.3, "russet-wolf": 1.3, "midnight-wolf": 1.35, "elite-frost-wolf": 1.25, "shadow-imp": 1.45}
## Water puts out fire, fire burns sprout, sprout drinks water. Fire melts frost. Light undoes the dark.
const BEATS := {"water": "fire", "fire": "sprout", "sprout": "water"}
const DARK := ["nightcap", "midnight-wolf", "hollow-armour", "gargoyle", "shadow-imp", "hollow-wick", "empress-shadow"]
const SCRAP := ["brass-automaton", "gear-drone", "scrap-crawler", "unfinished-99", "spanner-imp", "elite-gear-drone"]
const SHROOMS := ["redcap", "chanterelle", "nightcap", "elite-redcap"]
const BOSSES := ["blightcap", "unfinished-99", "hollow-wick", "empress-shadow", "frost-wolf"]

var room: Node
var kind := ""
var x := 0.0
var y := 0.0
var hp := 1
var dead := false
var stats: Dictionary
var mode := "idle"   ## idle, chase, tell, lunge, hurt, stun, dazed
## Spared creatures cannot be killed: at no health they sit dazed for a while and can be scooped up.
var spare := false
## Turns blows from the front until something cracks it. (No creature starts with it since build 17: getting behind one was close to
## impossible, so the hollow armour is only tough now.)
var armoured := false
## Wears a brass plate: blows hardly mark it until the magnet hoe has taken that away (scripts/dungeon/iron.gd).
var plated := false
var _plate: Sprite2D
## A gargoyle or a brass worker is a statue until Arabella walks past it.
var asleep := false

var _t := 0.0
var _side := "left"
var _v := Vector2.ZERO
var _wander := 0.0
var _burn := 0.0
var _burn_tick := 0.0
var _slow := 0.0
var _held := ""
var _stun_for := 1.2
var _sheet := ""
## Its picture, for a scene that needs to touch it.
var sprite: Sprite2D:
	get: return _spr
var _spr: Sprite2D
var _shadow_w := 100.0
var _flash := 0.0
var _oy := 0.97
var _sc := 1.0
var _dazed_for := 0.0
## It stands still this long: a blow has landed.
var pause := 0.0
var _turn := 1.0            # which way round her it goes
var _rest := 0.0            # until it may attack again
var _round := 0.0           # how long it has been going round her
var _reeling := false       # thrown back by her brace: it needs a moment when it lands
var _thrown := false        # a heavy blow sent it flying: a wall will stun it
var _bend := 0.0            # how its jump curves, in radians a second
var _zone: Dictionary = {}  # the marked floor its blow will land on: x, y, r, ring
var _way := Vector2.ZERO    # which way to walk, looked at now and then
var _way_t := 0.0
var _badge: Sprite2D        # the icon of what is wrong with it, over its head

static func is_elite(k: String) -> bool:
	return k.begins_with("elite-")

static func family(k: String) -> String:
	if k.contains("wolf"):
		return "wolf"
	if k in SCRAP:
		return "automaton"
	if k in SHROOMS:
		return "shroom"
	return "slime"

static func sickle_power() -> int:
	return Fight.sickle_power()

## How much a thing can take, set against her sickle as it is today, so a level never makes the valley fall over at a touch: five plain
## blows for the smallest slime, up to seven or so for the big ones, and a guardian a good thirty. Never less than its own number.
## (Charged cuts, the right oil and a friend still shorten it.) The last fight keeps its own numbers.
static func toughness(k: String) -> int:
	var base: int = Feel.creature(k)["hp"]
	if k == "empress-shadow":
		return base
	return maxi(base, int(round(Fight.sickle_power() * (Feel.now.blows_guardian if k in BOSSES else clampf(4.5 + base / 20.0, Feel.now.blows_least, Feel.now.blows_most)))))

## How much harder a hit of this element lands on this creature.
static func weakness(k: String, el: String) -> float:
	if el == "":
		return 1.0
	if el == "light":
		return 2.0 if k in DARK else 1.0
	var own := str(Feel.creature(k)["el"])
	return 1.5 if (own != "" and (BEATS.get(el, "") == own or (el == "fire" and own == "frost"))) else 1.0

## Slide along walls. Returns where it ends up. `r` is how wide the body is. (scripts/walls.gd does it; the old way, for a place without
## walls of its own or with "bodies" switched off, tries the full step and then each axis by itself.)
static func slide(world: Object, from_x: float, from_y: float, dx: float, dy: float, r: float, guided := false) -> Vector2:
	var w := Walls.of(world) if Feel.now.bodies else null
	if w:
		return w.slide(Vector2(from_x, from_y), Vector2(dx, dy), r, guided)
	var clear := func(nx: float, ny: float) -> bool:
		return not world.blocked_px(nx - r, ny) and not world.blocked_px(nx + r, ny) and not world.blocked_px(nx, ny - r * 0.5) and not world.blocked_px(nx, ny + r * 0.3)
	if clear.call(from_x + dx, from_y + dy):
		return Vector2(from_x + dx, from_y + dy)
	if clear.call(from_x + dx, from_y):
		return Vector2(from_x + dx, from_y)
	if clear.call(from_x, from_y + dy):
		return Vector2(from_x, from_y + dy)
	return Vector2(from_x, from_y)

func _init(r: Node, k: String, at_x: float, at_y: float) -> void:
	room = r
	kind = k
	x = at_x
	y = at_y
	stats = Feel.creature(k)
	stats["hp"] = toughness(k)
	stats["dmg"] = maxi(1, roundi(stats["dmg"] * Feel.now.damage_times))
	_turn = 1.0 if randf() < 0.5 else -1.0
	hp = stats["hp"]
	asleep = k == "gargoyle" or k == "brass-automaton"
	_spr = Sprite2D.new()
	_spr.centered = false
	add_child(_spr)
	_badge = Sprite2D.new()
	_badge.visible = false
	add_child(_badge)
	if k == "empress-shadow" or k == "frost-wolf":
		return   # their poses are loose pictures, not a sheet of their own: boss.gd draws them
	var big: float = BIG.get(k, 1.0)
	var m: Dictionary = Defs.DUNGEON["enemies"].get(k, {})
	if not m.is_empty():
		# the first creatures: a left and a right set each
		_shadow_w = float(m["shadow"]) * 3.2 * big
		_oy = float(m["pivot"][1]) / float(m["frame"])
		_sc = float(m["scale"]) * big
	else:
		# newer creatures come as one right-facing set and are mirrored for the other side
		for j in Defs.DUNGEON["story"]:
			if (str(j).begins_with("enemies-") or j == "bosses") and (k + "-idle") in Defs.DUNGEON["story"][j]["labels"]:
				_sheet = j
		var s: Dictionary = Defs.DUNGEON["story"][_sheet]
		_shadow_w = Defs.TW * 0.8 * big
		_oy = minf(0.97, float(s["pivot"][1]) / float(s["cell"][1]))
		_sc = Defs.TW * (1.85 if is_elite(k) else 1.45) * big / float(s["cell"][0])
	_place("idle", 0.0)

func _draw() -> void:
	draw_set_transform(Vector2(0, -4), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, _shadow_w * 0.5, Color(0.11, 0.043, 0.122, 0.36))

func dazed() -> bool:
	return mode == "dazed"

## Has it noticed her? (For the music: a thing asleep or wandering is not a fight yet.)
func roused() -> bool:
	return not dead and not asleep and mode != "idle" and mode != "dazed"

## What is wrong with it, for the icon over its head.
func status() -> String:
	if _burn > 0:
		return "burning"
	if mode == "stun" and _held != "":
		return _held
	return "slowed" if _slow > 0 else ""

## Sickle hit. Returns true when it dies.
## `heavy`: a third blow, a Reap, a bond skill. Those stop an attack that has begun; a plain blow only hurts.
func hit(dmg: int, from: Vector2, knock: float, el := "", heavy := false) -> bool:
	if dead or mode == "dazed":
		return false
	if asleep:
		Sfx.play("armour-clang", 0.6)
		return false
	if armoured and knock > 0 and (from.x < x) == (_side == "left"):
		dmg = 1
		el = ""
		Sfx.play("armour-clang", 0.6)
		room.event("glance", self)
	if plated and dmg < 900:
		dmg = maxi(1, dmg / 3)
		knock *= 0.4
		Sfx.play("armour-clang", 0.6)
	var w := weakness(kind, el)
	if w > 1.0:
		dmg = int(ceil(dmg * w))
		Sfx.play("element-weak", 0.7)
		room.event("weak", self)
	if G.has_charm("charm-blight") and status() != "":
		dmg += 2
	if el == "fire" and stats.get("el", "") != "fire":
		if _burn <= 0:
			_burn = 2.0
		_burn_tick = 0.5
	elif el == "water":
		_burn = 0.0
		knock *= 1.5
	elif el == "frost" and stats.get("el", "") != "frost":
		# the first touch of frost slows it, the second freezes it
		if _slow > 0 and hp - dmg > 0:
			hp -= dmg
			root(2.2, "frozen")
			_slow = 0.0
			return false
		_slow = 3.5
	elif el == "sprout" and randf() < 0.3 and hp - dmg > 0:
		hp -= dmg
		root(1.4, "rooted")
		return false
	hp -= dmg
	Sfx.play("hit", 0.7)
	_flash = 0.07
	if hp <= 0 or not _stands(knock, heavy):
		_drop_zone()
		mode = "hurt"
		_t = 0.0
		_v = (Vector2(x, y) - from).normalized() * knock
		if Feel.now.heft:
			_v /= float(stats["weight"])
		_thrown = heavy and Feel.now.heft
		_rest = 0.0
		_round = 99.0   # struck, it does not go round her any longer: it comes
	if hp > 0:
		return false
	if spare:
		room.event("dazed", self)
		hp = 0
		mode = "dazed"
		_dazed_for = 9.0
		_burn = 0.0
		return false
	dead = true
	Sfx.play(family(kind) + "-die")
	_badge.visible = false
	room.event("kill", self)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.26)
	tw.parallel().tween_property(_spr, "scale:y", _spr.scale.y * 0.3, 0.26)
	tw.tween_callback(queue_free)
	return true

## Does it go on with what it is doing when struck like this?
func _stands(knock: float, heavy: bool) -> bool:
	if not Feel.answer():
		return false
	if knock <= 0:
		return true   # a burn or a thorn hurts, no more
	if heavy or stats["small"]:
		return false
	return mode in ["tell", "lunge", "strike"] or float(stats["weight"]) >= 2.0

func stagger() -> void:
	root(Feel.now.braced_stun)

## Held in place for a while: vines, frost or a hammer blow. `how` ("rooted", "frozen" or "") names it for the tint and the icon.
func root(seconds: float, how := "") -> void:
	if dead or mode == "dazed" or asleep:
		return
	_drop_zone()
	mode = "stun"
	_t = 0.0
	_stun_for = seconds
	_held = how
	if how != "":
		Sfx.play(how, 0.6)

## Ember's hammer: the plate is split for good.
func crack() -> void:
	armoured = false

func wear_plate() -> void:
	var t := Tex.tex("st-boss-extras-2-fallen-panel")
	if not kind in SCRAP or t == null:
		return
	plated = true
	_plate = Sprite2D.new()
	_plate.texture = t
	_plate.scale = Vector2.ONE * 118.0 / t.get_width()
	add_child(_plate)

## The magnet has hold of it: its plate flies off, and it is dragged a little way and stands dazed.
func tugged(to: Vector2) -> void:
	if dead or mode == "dazed":
		return
	asleep = false
	_drop_zone()
	if plated:
		plated = false
		Sfx.play("panel-fall")
		_flash = 0.07
		var p := _plate
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position", p.position + (to - Vector2(x, y)) * 0.6 + Vector2(0, -30), 0.35).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "rotation", 5.0, 0.35)
		tw.tween_property(p, "modulate:a", 0.0, 0.2).set_delay(0.3)
		tw.chain().tween_callback(p.queue_free)
	mode = "hurt"
	_t = 0.0
	_v = (to - Vector2(x, y)).limit_length(1.0) * 620.0 / maxf(1.0, float(stats["weight"]))
	_reeling = true
	_rest = 0.0

## Lift a dazed creature off the floor.
func scoop() -> void:
	Sfx.play("pickup")
	Achieve.count("scoop")
	dead = true
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_property(_spr, "position:y", _spr.position.y - 60, 0.3)
	tw.chain().tween_callback(queue_free)

## Set alight: a point of damage every half second.
func ignite(seconds: float) -> void:
	_burn = seconds
	_burn_tick = 0.5
	Sfx.play("burn", 0.7)

func _move(dx: float, dy: float, r: float) -> void:
	var to := slide(room, x, y, dx, dy, r)
	x = to.x
	y = to.y

func _exit_tree() -> void:
	_drop_zone()

# ---- how it fights ----
func _style() -> String:
	return str(stats["style"]) if Feel.now.styles else "plain"

## May it attack now? Two at a time; the rest wait their turn.
func _may() -> bool:
	if _rest > 0:
		return false
	if not Feel.answer():
		return true
	var n := 0
	for e: Enemy in room.enemies if "enemies" in room else []:
		if e != self and not e.dead and e.mode in ["tell", "lunge", "strike"]:
			n += 1
	return n < Feel.now.attackers

## From how far it shows its attack.
func _reach() -> float:
	match _style():
		"circle": return Feel.now.circle_from
		"dash": return Feel.now.dash_from
		"sweep": return Feel.now.sweep_from
		"curve": return Feel.now.curve_from
		"spores": return Feel.now.spores_from
		"line": return Feel.now.line_from
	return Feel.now.plain_from

## Nothing between it and her that its attack could not cross.
func _sees(p: Player) -> bool:
	var w := Walls.of(room) if Feel.now.bodies else null
	return w == null or w.clear(Vector2(x, y), Vector2(p.px - x, p.py - y) * 0.8, 20.0)

## Which way to walk to get to her, round whatever stands between.
func _towards(dt: float, to: Vector2) -> Vector2:
	_way_t -= dt
	if _way_t <= 0:
		_way_t = 0.2 + randf() * 0.1
		var w := Walls.of(room) if Feel.now.bodies else null
		_way = w.way(Vector2(x, y), to, 20.0) if w else (to - Vector2(x, y)).normalized()
	return _way

## Awake and after her: come nearer, wait for a turn, or begin an attack. Returns how it moves in this moment.
func _hunt(dt: float, p: Player, d: Vector2, dist: float) -> Vector2:
	var speed: float = float(stats["speed"]) * (0.5 if _slow > 0 else 1.0)
	var style := _style()
	var turns := Feel.answer()
	if not turns and style == "plain":
		# as it was: straight at her, and at once
		if dist < Feel.now.plain_from:
			_begin_tell(p, d / dist)
		return _towards(dt, Vector2(p.px, p.py)) * speed * dt
	if style == "spores" and dist < Feel.now.spores_shy and _rest > 0.0:
		return -d / dist * speed * 0.8 * dt
	var near := dist < _reach()
	if near and _may() and _sees(p):
		if style != "circle" or _beside_her(p, d / dist) or _round > Feel.now.circle_patience:
			_begin_tell(p, d / dist)
			return Vector2.ZERO
		_round += dt
		return _go_round(p, d, dist, speed, Feel.now.circle_from * 0.92) * dt
	if dist < Feel.now.wait_ring + 40.0 and (_rest > 0 or near):
		return _go_round(p, d, dist, speed * (1.0 if dist < Feel.now.wait_ring * 0.75 else 0.65), maxf(Feel.now.wait_ring, _reach() * 0.8)) * dt
	return _towards(dt, Vector2(p.px, p.py)) * speed * dt

## At her side or back, where she is not looking?
func _beside_her(p: Player, to_her: Vector2) -> bool:
	return p.dir().dot(-to_her) < 0.45

## Walk round her at a distance.
func _go_round(_p: Player, d: Vector2, dist: float, speed: float, ring: float) -> Vector2:
	var out := -d / dist
	return (Vector2(-out.y, out.x) * _turn + out * clampf((ring - dist) / 50.0, -1.0, 1.0)).limit_length(1.0) * speed

## The attack is shown for a beat before it comes, so it can be read and braced.
func _begin_tell(p: Player, u: Vector2) -> void:
	mode = "tell"
	_t = 0.0
	_round = 0.0
	Sfx.play("wolf-growl" if family(kind) == "wolf" else "telegraph", 0.6)
	match _style():
		"sweep": _mark(x + u.x * 72.0, y + u.y * 60.0, Feel.now.sweep_wide)
		"spores": _mark(p.px, p.py, Feel.now.spores_wide)

func _mark(at_x: float, at_y: float, r: float) -> void:
	if not room.has_method("floor_layer"):
		_zone = {"x": at_x, "y": at_y, "r": r, "ring": null}
		return
	var ring := Fight.warn_ring(room, "st-fx-2-warn-red", at_x, at_y, r)
	ring.modulate.a = 0.15
	ring.create_tween().tween_property(ring, "modulate:a", 0.9, float(stats["tell"]) * 0.8)
	_zone = {"x": at_x, "y": at_y, "r": r, "ring": ring}

func _drop_zone() -> void:
	if _zone.get("ring") and is_instance_valid(_zone["ring"]):
		_zone["ring"].queue_free()
	_zone = {}

## The beat is over: it comes. `u` points at her.
func _let_fly(p: Player, u: Vector2) -> void:
	_t = 0.0
	_bend = 0.0
	Sfx.play({"wolf": "wolf-lunge", "shroom": "shroom-spore", "slime": "slime-attack", "automaton": "automaton-step-a"}[family(kind)], 0.7)
	if not _zone.is_empty():
		mode = "strike"
		var z := _zone
		if Vector2((p.px - z["x"]) / 1.15, (p.py - z["y"]) / 0.75).length() < z["r"]:
			_wound(p)
		if room.has_method("floor_layer"):
			var spores := _style() == "spores"
			Fight.effect(room, "st-fx-2-blight" if spores else "st-fx-shockwave", z["x"], z["y"] - (30.0 if spores else 0.0),
				{"size": z["r"] * 2.3, "depth": z["y"] + 6, "alpha": 0.9, "delay": 0.12, "time": 0.28, "flat": not spores})
		_drop_zone()
		return
	mode = "lunge"
	match _style():
		"circle": _v = u * Feel.now.circle_speed
		"dash": _v = u * Feel.now.dash_speed
		"line": _v = u * Feel.now.line_speed
		"curve":
			var off := deg_to_rad(Feel.now.curve_bend) * _turn
			_v = u.rotated(off) * Feel.now.curve_speed
			_bend = -off * 2.0 / Feel.now.curve_time
		_: _v = u * Feel.now.plain_speed

func _lunge_time() -> float:
	match _style():
		"circle": return Feel.now.circle_time
		"dash": return Feel.now.dash_time
		"line": return Feel.now.line_time
		"curve": return Feel.now.curve_time
	return Feel.now.plain_time

## Its attack reaches her.
func _wound(p: Player) -> void:
	var r := p.hurt(stats["dmg"], Vector2(x, y))
	if r == -1:
		stagger()
		if G.has_charm("charm-plate"):   # thrown back first, and dazed where it lands
			mode = "hurt"
			_t = 0.0
			_v = (Vector2(x, y) - Vector2(p.px, p.py)).normalized() * Feel.now.push_third * 1.25 / float(stats["weight"])
			_thrown = true
			_reeling = true
		room.event("parry", self)
	elif r > 0:
		room.event("player-hurt", r)
		p.afflict_by(str(stats.get("el", "")), kind)

## The attack is over: rest a little, or run off first.
func _done_attacking() -> void:
	_rest = Feel.now.rest * randf_range(0.85, 1.3) if Feel.answer() else 0.0
	_turn = -_turn if randf() < 0.4 else _turn
	_t = 0.0
	if _style() == "dash" and Feel.now.dash_away > 0:
		mode = "away"
	else:
		mode = "chase" if Feel.answer() else "idle"
		_wander = 0.8
	_v = Vector2.ZERO

## Creatures do not stand inside one another.
func _keep_apart(dt: float) -> void:
	if not Feel.answer() or not "enemies" in room:
		return
	var push := Vector2.ZERO
	for e: Enemy in room.enemies:
		if e == self or e.dead or e.asleep:
			continue
		var d := Vector2(x - e.x, (y - e.y) * 1.2)
		var far := d.length()
		var room_for: float = Feel.now.apart * (float(BIG.get(kind, 1.0)) + float(BIG.get(e.kind, 1.0))) * 0.5
		if far < room_for:
			if far < 1.0:
				d = Vector2(_turn, 0.3)
			push += d.normalized() * (1.0 - far / room_for)
	if push != Vector2.ZERO:
		push = push.limit_length(1.0) * 620.0 * dt
		_move(push.x, push.y, 20.0)

func tick(dt: float, p: Player) -> void:
	if dead:
		return
	_flash = maxf(0.0, _flash - dt)
	if pause > 0:
		pause -= dt
		_spr.modulate = Color(3, 3, 3) if _flash > 0 else Color.WHITE
		return
	_t += dt
	_rest = maxf(0.0, _rest - dt)
	_slow = maxf(0.0, _slow - dt)
	if asleep:
		# Stone until she is close; then it shakes itself awake behind her.
		if G.locked > 0 or Vector2(p.px - x, p.py - y).length() >= 190:
			_spr.modulate = Color("9a9aa8") if kind == "gargoyle" else Color.WHITE
			_place("idle" if kind == "gargoyle" else "dormant", 0.0)
			return
		asleep = false
		mode = "stun"
		_t = 0.0
		_stun_for = 0.7
		_held = ""
		Sfx.play("gargoyle-wake" if kind == "gargoyle" else "automaton-wake", 0.7)
		room.event("wake", self)
	if _burn > 0:
		_burn -= dt
		_burn_tick -= dt
		if _burn_tick <= 0:
			_burn_tick = 0.5
			if hit(1, Vector2(x, y + 1), 0) and G.add_xp(stats["xp"]):
				room.event("level-up", null)
			if dead:
				return
	var d := Vector2(p.px - x, p.py - y)
	var dist := maxf(1.0, d.length())
	var pose := "idle"
	var m := Vector2.ZERO
	var calm := G.locked > 0
	var tint := Color.WHITE
	match mode:
		"idle":
			_wander -= dt
			if _wander <= 0:
				_wander = 1.0 + randf() * 2.0
				var a := randf() * TAU
				_v = Vector2(cos(a), sin(a)) * 40.0
				if randf() < 0.4:
					_v = Vector2.ZERO
			m = _v * dt
			if _v != Vector2.ZERO:
				pose = "move"
			if not calm and dist < (Feel.now.notice_stealth if G.has_buff("stealth") else Feel.now.notice):
				mode = "chase"
		"chase":
			pose = "move"
			if calm or dist > 700:
				mode = "idle"
			else:
				m = _hunt(dt, p, d, dist)
		"tell":
			pose = "attack"
			tint = Color("ffd0d0") if fmod(_t, 0.16) < 0.08 else Color.WHITE
			if _t > float(stats.get("tell", 0.5)):
				_let_fly(p, d / dist)
		"lunge":
			pose = "attack"
			_v = _v.rotated(_bend * dt)
			m = _v * dt
			if dist < Feel.now.touch:
				_wound(p)
			if _t > _lunge_time() and mode == "lunge":
				_done_attacking()
		"strike":
			pose = "attack"
			if _t > 0.35:
				_done_attacking()
		"away":
			pose = "move"
			m = -d / dist * float(stats["speed"]) * 1.4 * dt
			if _t > Feel.now.dash_away:
				mode = "chase"
		"hurt":
			pose = "hurt"
			m = _v * dt
			_v *= pow(0.86, dt * 60.0)
			if _t > Feel.now.flinch:
				mode = "chase"
				if _reeling:
					_reeling = false
					stagger()
		"stun":
			pose = "hurt"
			if _held == "frozen":
				tint = Color("9fd8ff")
			elif _held == "rooted":
				tint = Color("8fe07a")
			if _t > _stun_for:
				mode = "chase"
				_held = ""
		"dazed":
			pose = "hurt"
			_dazed_for -= dt
			_spr.self_modulate.a = 0.75 + sin(_t * 10.0) * 0.2
			if _dazed_for <= 0:
				hp = int(ceil(stats["hp"] / 2.0))
				mode = "idle"
				_spr.self_modulate.a = 1.0
	if m != Vector2.ZERO:
		var was := Vector2(x, y)
		_move(m.x, m.y, 20.0)
		var stopped := _thrown and mode == "hurt" and was.distance_to(Vector2(x, y)) < m.length() * 0.3
		if stopped and _v.length() > 40.0 and room.has_method("gulps") and room.gulps(self, _v.normalized()):
			return   # over the edge
		if stopped and _v.length() > 170.0:
			_thrown = false
			Sfx.play("hit-hard", 0.8)
			Fight.shake(room, 0.1, Feel.now.shake)
			root(Feel.now.wall_stun)
	if not calm and mode != "dazed" and mode != "lunge":
		_keep_apart(dt)
	if not mode in ["hurt", "stun", "dazed", "idle", "lunge", "away"] and absf(d.x) > 8:
		_side = "left" if d.x < 0 else "right"
	elif mode == "idle" and _v.x != 0:
		_side = "left" if _v.x < 0 else "right"
	var hop := absf(sin(_t * 9.0)) * 10.0 if pose == "move" else 0.0
	if _burn > 0 and mode != "tell" and mode != "hurt":
		tint = Color("ff9a4a")
	elif _slow > 0 and mode != "stun" and mode != "tell":
		tint = Color("cfe8ff")
	if _flash > 0:
		tint = Color(3, 3, 3)
	_spr.modulate = tint
	_place(pose, hop)
	_show_status()

## The icon of what is wrong with it, over its head.
func _show_status() -> void:
	var st := status()
	var t := Tex.tex("st-ui-icons-2-" + st) if st != "" else null
	_badge.visible = t != null
	if t:
		_badge.texture = t
		_badge.scale = Vector2(44.0 / t.get_width(), 44.0 / t.get_height())
		_badge.position = Vector2(0, -_spr.texture.get_height() * _spr.scale.y * 0.9)

func _place(pose: String, hop: float) -> void:
	var key := ""
	var flip := false
	if _sheet != "":
		var label := pose
		if _sheet == "enemies-3" and pose == "move":
			label = "move-%d" % (1 + int(_t * 6) % 2)
		elif _sheet == "enemies-3" and mode == "dazed":
			label = "dazed"
		key = "st-%s-%s-%s" % [_sheet, kind, label]
		flip = _side == "left"
	else:
		key = "enemy-%s-%s-%s" % [kind, _side, pose]
	var t := Tex.tex(key)
	if t:
		_spr.texture = t
		_spr.scale = Vector2(_sc, _sc)
		_spr.offset = Vector2(-0.5 * t.get_width(), -_oy * t.get_height())
		_spr.flip_h = flip
	_spr.position = Vector2(0, -roundf(hop))
	if plated and _plate:
		_plate.position = Vector2(-6.0 if flip else 6.0, -_spr.texture.get_height() * _sc * (0.36 if kind != "gear-drone" else 0.42) - roundf(hop))
	position = Vector2(roundf(x), y)
