class_name Companion
extends Node2D
## The fairy who walks with Arabella. She follows, picks her own fights, and is never hurt.
## A port of Companion in Game/src/world/actors.ts. Add her to the place's sorted_layer() and call tick() every frame.
## The world she walks in answers blocked_px(x, y); if it also has event(what, arg), it is told of level-ups.

const ELEMENT_OF := {"pip": "sprout", "ember": "fire", "lumi": "light", "bramble": "frost"}
## How each fairy fights at Arabella's side.
const HELPER := {
	"pip": {"dmg": 2, "every": 1.3, "range": 125.0, "does": "root"},
	"ember": {"dmg": 4, "every": 1.7, "range": 125.0, "does": "stagger"},
	"lumi": {"dmg": 1, "every": 2.4, "range": 250.0, "does": "heal"},
	"bramble": {"dmg": 2, "every": 2.0, "range": 290.0, "does": "freeze"},
}
## The colour of a companion's speech bubble.
const VOICE := Color("d8f0ff")

var world: Object
var id := ""
var x := 0.0
var y := 0.0
var sprite: Sprite2D
## A scene is moving her by hand: she does nothing of her own.
var staged := false

var _side := "right"
const PACE := 34.0       # pixels of ground a picture of the walk lasts for
var _up_down := ""        # "front" or "back" while she goes mostly up or down
var _gone := 0.0         # how far she has walked, in pixels: the legs follow the ground, and slow down when she does
var _stood := 0.0        # how long she has been standing
var _walking := false
var _cool := 1.0          # seconds until she may strike again
var _swing_t := -1.0      # how far into a swing she is; below zero: not swinging
var _struck := false
var _hits := 0
var _heal_t := 0.0
var _aim: Enemy = null
var _quiet := 0.0         # seconds before she may call out again
var _stuck := 0.0
var _spell_in := 4.0      # seconds until her next spell
var _casting := -1.0      # how far into a spell she is; below zero: not casting
var _spell_at := Vector2.ZERO
var _way := Vector2.ZERO
var _way_t := 0.0

func _init(w: Object, who: String, at_x: float, at_y: float) -> void:
	world = w
	id = who
	x = at_x
	y = at_y
	sprite = Sprite2D.new()
	sprite.centered = false
	add_child(sprite)
	show_frame("front-1")
	_beside(at_x, at_y)
	_put()

func _draw() -> void:
	# her shadow on the ground
	draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, Defs.TW * 0.45, Color(0.11, 0.043, 0.122, 0.36))

func _put() -> void:
	position = Vector2(roundf(x), y)

## Draw one of her walking-sheet frames ("left-crouch"). `lift` raises her off the ground.
func show_frame(frame: String, flip := false, lift := 0.0) -> void:
	var t := Tex.tex("ch-%s-%s" % [id, frame])
	if t == null:
		t = Tex.tex("ch-%s-front-1" % id)
	if t == null:
		return
	var sc := Npc.scale_of(id)
	sprite.texture = t
	sprite.scale = Vector2(sc, sc)
	sprite.offset = Vector2(-0.5 * t.get_width(), -320.0 / 328.0 * t.get_height())
	Npc.mirror(sprite, id, flip)
	sprite.position = Vector2(0, -roundf(lift))

## Stand on the nearest free ground beside a point: never on Arabella, in the bed or inside a wall.
func _beside(at_x: float, at_y: float) -> void:
	for o: Array in [[-80, 0], [80, 0], [0, 76], [-80, 60], [80, 60], [0, -76], [-80, -60], [80, -60], [-150, 0], [150, 0], [0, 140]]:
		var nx: float = at_x + o[0]
		var ny: float = at_y + o[1]
		if not world.blocked_px(nx - 20, ny) and not world.blocked_px(nx + 20, ny) and not world.blocked_px(nx, ny - 10) and not world.blocked_px(nx, ny + 6):
			x = nx
			y = ny
			return
	x = at_x - 60
	y = at_y

func destroy() -> void:
	queue_free()

# ---- what she calls out ----
func _bark(text: String) -> void:
	Bark.say(world, x, y - Npc.head_lift(id), text, VOICE)

## A short call from the dialogue file: 0 skill, 1 Arabella hurt, 2 enemy down, 3 something found. Never two close together.
func say(occasion: int, chance := 1.0) -> void:
	if _quiet > 0 or randf() > chance:
		return
	_quiet = 6.0
	_bark(Story.nth("bark.companion." + id, occasion))

func _level_up() -> void:
	if world.has_method("event"):
		world.event("level-up", null)

## A picture that flares up and fades where something happened.
func _fx(key: String, at_x: float, at_y: float, size := 260.0) -> void:
	Fight.effect(world, key, at_x, at_y - 40, {"size": size, "depth": at_y + 3, "alpha": 0.95, "grow": 1.25, "delay": 0.35, "time": 0.45})

# ---- her spell ----
## Her own small magic, cast by herself every few seconds of a fight. (The bond skill is the big one, when Arabella asks for it.)
func _tick_spell(dt: float, p: Player, enemies: Array, foe: Enemy) -> bool:
	if not Feel.now.spells:
		return false
	if _casting >= 0:
		_casting += dt
		if _casting >= Feel.now.spell_cast and not _struck:
			_struck = true
			_cast(p, enemies)
		if _casting >= Feel.now.spell_cast + 0.35:
			_casting = -1.0
			sprite.modulate = Color.WHITE
		return true
	if foe == null or not foe.roused():
		return false
	_spell_in -= dt
	if _spell_in > 0 or _swing_t >= 0 or not _worth_it(p, foe):
		return false
	_spell_in = maxf(3.0, Feel.now.spell_every - Feel.now.spell_sooner * maxi(0, int(G.s["hearts"][id]) - 3))
	_casting = 0.0
	_struck = false
	_spell_at = Vector2(foe.x, foe.y)
	_side = "left" if foe.x < x else "right"
	Sfx.play("bond-" + id, 0.45)
	_quiet = 0.0
	# her spells come often: she has calls of her own for them, once the writer has written them (bark.companion.<name>.spell)
	if Story.has("bark.companion." + id + ".spell"):
		_quiet = 6.0
		_bark(Story.any_of("bark.companion." + id + ".spell"))
	else:
		say(0)
	Fight.effect(world, "st-fx-2-sparkle", x, y - 90, {"size": 240.0, "depth": y + 2, "alpha": 0.95, "grow": 1.35, "delay": 0.25, "time": 0.4, "add": true})
	return true

func _worth_it(p: Player, foe: Enemy) -> bool:
	match id:
		"lumi": return G.s["hp"] < G.s["maxHp"] or (foe.roused() and not p.veil)
		"ember": return Vector2(foe.x - x, foe.y - y).length() < Feel.now.ember_wide * 0.8
	return Vector2(foe.x - x, foe.y - y).length() < 420.0

func _cast(p: Player, enemies: Array) -> void:
	var live: Array = enemies.filter(func(e: Enemy) -> bool: return not e.dead and not e.dazed() and not e.asleep)
	var from := func(at: Vector2, within: float) -> Array:
		return live.filter(func(e: Enemy) -> bool: return Vector2(e.x - at.x, (e.y - at.y) * 1.2).length() < within)
	Sfx.play("skill-" + id, 0.8)
	match id:
		"pip":
			_fx("st-fx-vines", _spell_at.x, _spell_at.y, 300)
			for e: Enemy in from.call(_spell_at, Feel.now.pip_wide):
				e.hit(2 + int(G.s["hearts"]["pip"]) / 3, Vector2(x, y), 0, "")
				if not e.dead:
					e.root(Feel.now.pip_hold, "rooted")
				_fx("st-fx-vines", e.x, e.y, 200)
		"ember":
			var on := Vector2(x, y).move_toward(_spell_at, 80.0)
			_fx("st-fx-shockwave", on.x, on.y, Feel.now.ember_wide * 2.2)
			Sfx.play("hammer-mark", 0.7)
			Fight.shake(world, 0.16, Feel.now.shake * 1.5)
			for e: Enemy in from.call(on, Feel.now.ember_wide):
				e.crack()
				if e.hit(roundi(HELPER["ember"]["dmg"] * Feel.now.ember_blow) + int(G.s["hearts"]["ember"]) / 2, on, 420, "fire", true):
					if G.add_xp(e.stats["xp"]):
						_level_up()
				else:
					e.root(Feel.now.ember_stun)
		"lumi":
			G.s["hp"] = mini(G.s["maxHp"], int(G.s["hp"]) + maxi(1, roundi(G.s["maxHp"] * Feel.now.lumi_heal)))
			p.wear_veil(Feel.now.lumi_veil)
			_fx("st-fx-lantern-light", p.px, p.py, 300)
			_fx("st-fx-healing", p.px, p.py, 200)
		"bramble":
			var near: Array = from.call(_spell_at, 360.0)   # the pack around the one she looks at
			near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return Vector2(a.x - p.px, a.y - p.py).length() < Vector2(b.x - p.px, b.y - p.py).length())
			for e: Enemy in near.slice(0, Feel.now.bramble_many):
				e.root(Feel.now.bramble_hold, "frozen")
				_fx("st-fx-ice", e.x, e.y, 220)

## Which picture she casts with: painted for three of them, a leap for Pip.
func _casting_picture() -> void:
	var up := sin(clampf(_casting / Feel.now.spell_cast, 0.0, 1.0) * PI) * 26.0
	var painted: String = {"ember": "hammer", "lumi": "bright", "bramble": "cast"}.get(id, "")
	if painted == "" or not Npc.pose_on(sprite, id, painted, _side == "left"):
		show_frame(_side + ("-crouch" if _casting < Feel.now.spell_cast * 0.4 else "-jump"), false, up)
	sprite.modulate = Color(1, 1, 1).lerp(Color(1.5, 1.5, 1.35), clampf(_casting / Feel.now.spell_cast, 0.0, 1.0)) if not _struck else Color.WHITE

# ---- the big moves ----
## Her bond skill, once per room. Returns what it did ("root", "shatter", "heal", "freeze") so the place can add its own part.
func bond(p: Player, enemies: Array) -> String:
	var live: Array = enemies.filter(func(e: Enemy) -> bool: return not e.dead and not e.dazed() and Vector2(e.x - p.px, e.y - p.py).length() < 1100)
	Sfx.play("bond-" + id, 0.8)
	Sfx.play("skill-" + id, 0.7)
	_quiet = 6.0
	var words := Story.any_of("bark.companion.%s.bond" % id)
	_bark(words if words != "" else Story.nth("bark.companion." + id, 0))
	match id:
		"pip":
			for e: Enemy in live:
				e.root(4.0, "rooted")
				_fx("st-fx-vines", e.x, e.y)
			return "root"
		"ember":
			_fx("st-fx-shockwave", x, y, 620)
			for e: Enemy in live:
				if Vector2(e.x - x, e.y - y).length() >= 430:
					continue
				e.crack()
				if e.hit(8 + int(G.s["hearts"]["ember"]), Vector2(x, y), 600, "fire", true) and G.add_xp(e.stats["xp"]):
					_level_up()
				else:
					e.root(1.5)
			return "shatter"
		"lumi":
			G.s["hp"] = mini(G.s["maxHp"], int(G.s["hp"]) + int(ceil(G.s["maxHp"] / 2.0)))
			_fx("st-fx-lantern-light", p.px, p.py, 420)
			_fx("st-fx-healing", p.px, p.py, 260)
			return "heal"
	for e: Enemy in live:
		e.root(5.0, "frozen")
		_fx("st-fx-ice", e.x, e.y)
	return "freeze"

## Wrath spent together: one blow on everything near, in her element. Returns true on a level-up.
func link(p: Player, enemies: Array) -> bool:
	Sfx.play("link-attack", 0.9)
	Sfx.play("flare", 0.6)
	_quiet = 6.0
	_bark(Story.any_of("bark.companion.%s.link" % id))
	var el: String = ELEMENT_OF[id]
	var dmg := (Fight.sickle_power() + 4) * 3
	var up := false
	for e: Enemy in enemies:
		if not e.dead and Vector2(e.x - p.px, e.y - p.py).length() < 520:
			e.crack()
			if e.hit(dmg, Vector2(p.px, p.py), 640, el, true) and G.add_xp(e.stats["xp"]):
				up = true
	var key: String = {"sprout": "st-fx-vines", "fire": "st-fx-flame", "light": "st-fx-lantern-light", "frost": "st-fx-ice"}[el]
	for k: String in ["st-fx-demon-fire", key]:
		Fight.effect(world, k, p.px, p.py - 60, {"size": 700.0, "depth": p.py + 4, "alpha": 0.85, "turn": 40.0 if k == key else -40.0, "time": 0.6})
	return up

# ---- every frame ----
func _step(dx: float, dy: float) -> void:
	var to := Enemy.slide(world, x, y, dx, dy, 20.0, true)
	x = to.x
	y = to.y

func tick(dt: float, p: Player, enemies: Array) -> void:
	if staged:
		return
	var def: Dictionary = HELPER[id]
	var calm := G.locked > 0
	_quiet = maxf(0.0, _quiet - dt)
	_cool -= dt
	# whatever is nearest to Arabella
	var foe: Enemy = null
	var best := 430.0
	if not calm:
		for e: Enemy in enemies:
			if e.dead or e.dazed():
				continue
			var far := Vector2(e.x - p.px, e.y - p.py).length()
			if far < best:
				best = far
				foe = e
	# Stay beside Arabella, or close in on the foe.
	var look := p.dir()
	var goal := Vector2(p.px - look.x * 110 + (80.0 if look.y else 0.0), p.py - look.y * 90)
	var stop := 60.0
	if foe:
		goal = Vector2(foe.x, foe.y)
		stop = def["range"] * 0.8
	var d := goal - Vector2(x, y)
	var dist := d.length() if d.length() > 0 else 1.0
	var moving := false
	var away := Vector2(p.px - x, p.py - y).length()
	if away > 700:
		_beside(p.px, p.py)   # left behind: catch up at once
	elif calm and foe == null:
		# While people are talking, or Arabella is dreaming, she stands where she is; she only steps aside if she is standing on Arabella.
		if away < 44:
			_beside(p.px, p.py)
		_stuck = 0.0
	elif _casting < 0 and _swing_t < 0 and dist > stop + (30.0 if foe == null and not _walking else 0.0):   # once stopped she waits for a real step, or she would twitch
		var speed := minf(360.0, dist * 4.0)
		d = _round_things(dt, goal, d, dist)
		var was := Vector2(x, y)
		_step(d.x / dist * speed * dt, d.y / dist * speed * dt)
		_gone += minf(Vector2(x, y).distance_to(was), speed * dt) / maxf(PACE, speed / 9.0)
		moving = true
		if absf(d.x) > 6:
			_side = "left" if d.x < 0 else "right"
		# Up and down the lanes she walks facing the way she goes, as Arabella does, not sideways.
		if absf(d.y) > absf(d.x) * 1.3:
			_up_down = "back" if d.y < 0 else "front"
		elif absf(d.x) > absf(d.y) * 1.3:
			_up_down = ""
		# Caught on a thistle or the wrong side of a wall: after a second of getting nowhere she is simply beside Arabella again.
		_stuck = _stuck + dt if Vector2(x, y).distance_to(was) < speed * dt * 0.25 else 0.0
		if _stuck > 1.0 and foe == null:
			_beside(p.px, p.py)
			_stuck = 0.0
	_walking = moving
	_stood = 0.0 if moving else _stood + dt
	var spell := _tick_spell(dt, p, enemies, foe)
	if spell:
		moving = false
	if foe and not spell and _swing_t < 0 and _cool <= 0 and Vector2(foe.x - x, foe.y - y).length() < def["range"]:
		_swing_t = 0.0
		_struck = false
		_cool = def["every"]
		_aim = foe
		_side = "left" if foe.x < x else "right"

	var f := int(_gone)
	# Coming to a stop on the way up or down she stays turned that way for a moment before she looks to the side.
	var frame := _side + "-idle" if _up_down == "" or _stood > 0.8 else _up_down + "-1"
	if moving:
		frame = "%s-%d" % [_up_down, f % 2 + 1] if _up_down != "" else "%s-walk-%d" % [_side, f % 4 + 1]
	var flip := moving and _up_down != "" and f % 4 == 3
	if _swing_t >= 0:
		_swing_t += dt
		frame = "%s-swing-%d" % [_side, 1 if _swing_t < 0.1 else (2 if _swing_t < 0.24 else 3)]
		if not _struck and _swing_t >= 0.1 and is_instance_valid(_aim) and not _aim.dead:
			_struck = true
			_strike(_aim, def)
		if _swing_t > 0.42:
			_swing_t = -1.0
	# Lumi's lantern mends Arabella slowly while she stays close.
	if def["does"] == "heal" and not calm and Vector2(p.px - x, p.py - y).length() < 320:
		_heal_t += dt
		if _heal_t > 4.0:
			_heal_t = 0.0
			G.s["hp"] = mini(G.s["maxHp"], int(G.s["hp"]) + 1)
	if spell and _casting >= 0:
		_casting_picture()
	else:
		show_frame(frame, flip)
	_put()

## The way to where she is going, round whatever stands between.
func _round_things(dt: float, goal: Vector2, d: Vector2, dist: float) -> Vector2:
	var w := Walls.of(world) if Feel.now.bodies else null
	if w == null:
		return d
	_way_t -= dt
	if _way_t <= 0:
		_way_t = 0.25
		_way = w.way(Vector2(x, y), goal, 20.0)
	return _way * dist if _way != Vector2.ZERO else d

## Her blow lands on `e`.
func _strike(e: Enemy, def: Dictionary) -> void:
	_hits += 1
	Sfx.play("skill-" + id, 0.45)
	# A share of Arabella's lunch today makes her hit harder; her favourite dish, harder still.
	var fed := 0
	if int(G.s["seen"].get("fed_" + id, 0)) == int(G.s["day"]):
		fed = 4 if int(G.s["seen"].get("fav_" + id, 0)) == int(G.s["day"]) else 2
	var dmg: int = def["dmg"] + int(G.s["hearts"][id]) / 3 + fed
	if e.hit(dmg, Vector2(x, y), 140, ELEMENT_OF[id]):
		say(2, 0.5)
		if G.add_xp(e.stats["xp"]):
			_level_up()
	elif Feel.now.spells:
		return   # what she used to do now and then with a blow is her spell now
	elif def["does"] == "root" and _hits % 2 == 0:
		e.root(1.8, "rooted")
		say(0, 0.5)
	elif def["does"] == "stagger":
		e.root(0.9)
	elif def["does"] == "freeze":
		e.root(2.5, "frozen")
		say(0, 0.4)
