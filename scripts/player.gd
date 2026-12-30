class_name Player
extends Node2D
## Arabella: walking, hopping, swinging a tool, and (underground) bracing, reaping and being hurt.
## A port of the Player class in Game/src/world/actors.ts. The world she walks in must answer blocked_px(x, y) and surface(x, y);
## where there is fighting it also has event(what, arg), and is told: "harm" (what), "cured" (why), "tired", "revived".

const ACTOR_SCALE := (128.0 * 1.74) / 328.0   ## the walking sheets are drawn for 1.74 tiles tall
const WORK := ["hoe", "water", "dig", "eat", "basket", "faint", "demon-flare"]
const HARM_TIME := {"burning": 5.0, "chilled": 6.0, "frozen": 3.0, "rooted": 3.5, "poisoned": 12.0}
## What each apron takes off a blow.
const APRON := {"apron-leather": 1, "apron-winter": 1, "apron-moonsteel": 2}
const HARM_TINT := {"burning": Color("ffb37a"), "chilled": Color("bfe4ff"), "frozen": Color("8fd0ff"), "rooted": Color("b9d98a"), "poisoned": Color("d3a6ff")}

var world: Object
var px := 0.0
var py := 0.0
var face := "front"            ## front, back, left, right
var side := "right"
var mode := "move"             ## move, swing, hop, act, brace, hurt, charge, reap
var hop_dir := Vector2.ZERO
var _hop_from := Vector2.ZERO  ## hop_from(): how far from where she stands the hop began
## A pose held from outside, such as lying where she fell.
var forced := ""
## Underground: she can brace and be hurt, and a held swing of the sickle winds up a Reap.
var fighting := false
var can_reap := false
var on_reap: Callable
var invuln := 0.0
var flare := 0.0               ## seconds of Demon Flare left
var harm := ""                 ## burning, chilled, frozen, rooted, poisoned
var harm_t := 0.0

var _t := 0.0
var _walk_t := 0.0
var _step_t := 0.0
var _combo := 0
var _queued := false
var _struck := false
var _on_strike: Callable
var _work := ""
var _act_for := 0.0
var _act_pose := "think"
var _act_done: Callable
## Her picture, for a scene that hides it or puts another in its place.
var sprite: Sprite2D:
	get: return _spr
var _spr: Sprite2D
var _fx: Sprite2D
## Everything stands still for her this long: a blow has landed.
var pause := 0.0
## Which way this blow goes: where she faces, turned a little towards a creature beside that line.
var aim := Vector2.DOWN
## Who this blow has hit already: it lands for its whole strike, but once on each.
var struck: Array = []
## One blow that Lumi's veil will take for her.
var veil := false
var _want := ""           # a press that came too early: "hop", "brace" or "use"
var _want_t := 0.0
var _want_strike: Callable
var _brace_t := 0.0       # how long this brace has been held
var _brace_least := 0.0   # a brace from a remembered tap is held at least this long
var _hold_t := 0.0
var _harm_tick := 0.0

func _init(w: Object, x: float, y: float) -> void:
	world = w
	px = x
	py = y
	_spr = Sprite2D.new()
	_spr.centered = false
	add_child(_spr)
	_fx = Sprite2D.new()
	_fx.visible = false
	add_child(_fx)
	_show("ch-arabella-front-1", 320.0 / 328.0, ACTOR_SCALE, false, 0.0)
	position = Vector2(roundf(px), py)

## Lumi's light round her: the next blow does nothing.
var _veil_t := 0.0
func wear_veil(seconds: float) -> void:
	veil = true
	_veil_t = seconds
	queue_redraw()

func _draw() -> void:
	if veil:
		for i in 3:
			draw_arc(Vector2(0, -78), 74.0 + i * 5.0, 0, TAU, 48, Color(1.0, 0.94, 0.62, 0.5 - i * 0.15), 3.0, true)
	# her shadow on the ground
	draw_set_transform(Vector2(0, -6), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, Defs.TW * 0.45, Color(0.11, 0.043, 0.122, 0.36))

## Unit vector of where she is looking.
func dir() -> Vector2:
	match face:
		"left": return Vector2(-1, 0)
		"right": return Vector2(1, 0)
		"back": return Vector2(0, -1)
	return Vector2(0, 1)

## Tell the place she is in, if it listens.
func _tell(what: String, arg: Variant = null) -> void:
	if world.has_method("event"):
		world.event(what, arg)

func busy() -> bool:
	return mode != "move"

func stuck() -> bool:
	return harm == "frozen" or harm == "rooted"

## Swing whatever she is holding. `strike` runs on the frame the tool lands, with the number of the hit (1 to 3).
func swing(strike: Callable, work := "") -> void:
	if harm == "frozen":
		return
	if mode == "swing":
		_queued = _work == ""
		if _queued and _combo == 3 and work == "":
			_remember("use", strike)
		return
	if mode != "move":
		if work == "":
			_remember("use", strike)
		return
	_work = work
	mode = "swing"
	_t = 0.0
	_combo = 1
	_struck = false
	_queued = false
	_on_strike = strike
	_aim_blow()

func _remember(what: String, strike := Callable()) -> void:
	if not Feel.now.hands:
		return
	_want = what
	_want_t = Feel.now.remember
	_want_strike = strike

## Pressed now, or a moment too early.
func _asked(what: String) -> bool:
	return Inp.pressed(what) or (_want == what and _want_t > 0)

## The creatures here, if there are any.
func _foes() -> Array:
	var w: Variant = world if "enemies" in world else world.get("yard")
	return w.enemies if w and "enemies" in w else []

func _near_foe(within: float) -> Enemy:
	var best: Enemy = null
	for e: Enemy in _foes():
		if e.dead or e.dazed() or e.asleep:
			continue
		var d := Vector2(e.x - px, e.y - py).length()
		if d < within:
			within = d
			best = e
	return best

## A new blow begins: who it is meant for.
func _aim_blow() -> void:
	struck = []
	aim = dir()
	if not Feel.now.hands or not fighting or _work != "":
		return
	var foe := _near_foe(Feel.now.reach + Feel.now.reach_wide + 30.0)
	if foe:
		var off := aim.angle_to(Vector2(foe.x - px, foe.y - py))
		if absf(off) < deg_to_rad(80):
			aim = aim.rotated(clampf(off, -deg_to_rad(Feel.now.turn_help), deg_to_rad(Feel.now.turn_help)))

## The step into a blow, never through the creature it is meant for.
func _step_in(dt: float) -> void:
	if not Feel.now.hands or not fighting or _work != "" or stuck():
		return
	var foe := _near_foe(Feel.now.step_when_near)
	if foe == null or Vector2(foe.x - px, foe.y - py).length() < 74.0:
		return
	var far: float = (Feel.now.step_third if _combo == 3 else Feel.now.step) / maxf(0.02, Feel.now.swing_strike) * dt
	_step(aim.x * far, aim.y * far)

## The rest of the strike, after its first moment: whoever comes into the sickle's way is hit too.
func _sweep() -> void:
	if Feel.now.hands and fighting and _work == "" and Fight.sickle_strike(self, _foes(), _combo, struck):
		Hud.toast(Story.text("fight.level", {"level": G.s["level"]}))

## Stand still doing something for a moment (pumping, eating).
func act(seconds: float, pose: String, done: Callable) -> bool:
	if mode != "move":
		return false
	mode = "act"
	_t = 0.0
	_act_for = seconds
	_act_pose = pose
	_act_done = done
	return true

# ---- harm: one thing at a time. Burning and poison take health, a chill slows, ice and roots hold her where she stands. ----
## What a blow of this element, from this sort of creature, may leave on her.
func afflict_by(el: String, kind: String) -> void:
	if harm == "frozen" or harm == "rooted" or G.s["hp"] <= 0:
		return
	var r := randf()
	if kind == "blightcap":
		if r < 0.35: afflict("rooted")
	elif kind in ["redcap", "chanterelle", "nightcap", "elite-redcap"]:
		if r < 0.3: afflict("poisoned")
	elif el == "fire":
		if r < 0.3: afflict("burning")
	elif el == "frost":
		if harm == "chilled":
			if r < 0.5: afflict("frozen")
		elif r < 0.45:
			afflict("chilled")

func afflict(kind: String) -> void:
	if G.has_buff("defence") and kind in ["chilled", "burning"]:
		return   # a sturdy meal keeps weather off
	if G.has_charm("charm-snowflake") and kind in ["chilled", "frozen"]:
		return
	harm = kind
	harm_t = HARM_TIME[kind]
	_harm_tick = 0.0
	Sfx.play({"burning": "burn-tick", "chilled": "chill-on", "frozen": "freeze-on", "rooted": "root-on", "poisoned": "poison-tick"}[kind], 0.7)
	if kind == "frozen" or kind == "chilled":
		Sfx.play("freeze", 0.5)
	_tell("harm", kind)

## `why` it ended: "time", "act" (something she did) or "remedy" (something she ate).
func cure(why := "act") -> void:
	if harm == "":
		return
	var was := harm
	harm = ""
	harm_t = 0.0
	_spr.modulate = Color.WHITE
	Sfx.play("freeze-shatter" if was == "frozen" else ("root-snap" if was == "rooted" else "cure"), 0.7)
	_tell("cured", why)

func _tick_harm(dt: float, locked: bool) -> void:
	if harm == "":
		return
	harm_t -= dt
	_harm_tick += dt
	if harm == "burning" or harm == "poisoned":
		var every := 1.0 if harm == "burning" else 2.0
		if _harm_tick >= every and not locked:
			_harm_tick = 0.0
			if G.s["hp"] > 1:
				G.s["hp"] -= 1
			Sfx.play("burn-tick" if harm == "burning" else "poison-tick", 0.4)
		if harm == "burning" and mode == "hop":
			cure()
			return
	# Ice: every press of the sickle or hop button takes time off. Roots: a swing of the sickle cuts them.
	if harm == "frozen" and not locked and (Inp.pressed("use") or Inp.pressed("hop")):
		harm_t -= 0.45
		Sfx.play("seal-crack", 0.4)
	if harm == "rooted" and not locked and Inp.pressed("use") and can_reap:
		cure()
		return
	if harm_t <= 0:
		cure("time")

## Returns the damage actually taken, or -1 for a perfect brace.
func hurt(dmg: int, from: Vector2) -> int:
	if invuln > 0:
		return 0
	if veil:
		veil = false
		invuln = 0.5
		Sfx.play("brace-perfect", 0.6)
		_tell("veil-broken")
		return 0
	if mode == "brace":
		if _brace_t < Feel.now.brace_perfect:
			invuln = 0.4
			if Feel.now.heft:
				pause = Feel.now.pause_third
			Feel.buzz(0.6, 0.2, 0.12)
			Sfx.play("brace-perfect")
			Achieve.count("brace")
			return -1
		if G.has_buff("ironBrace"):
			invuln = 0.3
			return 0
		dmg = int(ceil(dmg * Feel.now.brace_share))
	if G.has_buff("defence"):
		dmg = maxi(1, int(ceil(dmg * 0.6)))
	dmg = maxi(1, dmg - int(APRON.get(G.s["gear"]["apron"], 0)))
	G.s["hp"] = maxi(0, G.s["hp"] - dmg)
	Sfx.play("hurt")
	if G.s["hp"] <= 0 and G.has_buff("revive"):
		G.clear_buff("revive")
		G.s["hp"] = int(ceil(G.s["maxHp"] / 2.0))
		invuln = 2.0
		_tell("revived")
		return dmg
	G.add_wrath(8)
	invuln = Feel.now.safe_after_hurt
	if Feel.now.heft:
		pause = Feel.now.pause_hurt
	Feel.buzz(0.4, 0.8, 0.18)
	if mode != "brace":
		mode = "hurt"
		_t = 0.0
		_act_done = Callable()
		hop_dir = (Vector2(px, py) - from).normalized()
	return dmg

func _turn_to(mv: Vector2) -> void:
	if mv == Vector2.ZERO:
		return
	if absf(mv.x) >= absf(mv.y):
		face = "left" if mv.x < 0 else "right"
		side = face
	else:
		face = "back" if mv.y < 0 else "front"

## Slide along walls: try the full step, then each axis by itself.
func _step(dx: float, dy: float) -> void:
	var to := Enemy.slide(world, px, py, dx, dy, 26.0, mode == "move")
	px = to.x
	py = to.y

## Early presses are remembered, and a hop or a brace may cut off the end of a swing.
func _listen(dt: float, deaf: bool) -> void:
	_want_t = maxf(0.0, _want_t - dt)
	if deaf:
		_want = ""
		return
	if mode == "move" or not Feel.now.hands:
		return
	if Inp.pressed("hop"):
		_remember("hop")
	elif fighting and Inp.pressed("brace"):
		_remember("brace")
	if mode == "swing" and _t >= Feel.now.swing_before + Feel.now.swing_strike and pause <= 0:
		if (_want in ["hop", "brace"] and _want_t > 0) or (fighting and Inp.held("brace")):
			mode = "move"
			_queued = false

func tick(dt: float) -> void:
	var locked := G.locked > 0 or Hud.swallow()
	_tick_harm(dt, locked)
	var held_fast := stuck()
	_listen(dt, locked or held_fast)
	if pause > 0:
		pause -= dt
		return
	var mv := Vector2.ZERO if (locked or held_fast) else Inp.move()
	if _veil_t > 0:
		_veil_t -= dt
		if _veil_t <= 0 or not veil:
			_veil_t = 0.0
			veil = false
			queue_redraw()
	invuln = maxf(0.0, invuln - dt)
	flare = maxf(0.0, flare - dt)
	_t += dt
	var tex := ""
	var lift := 0.0
	var away := Vector2.ZERO
	var work := forced
	var story := ""
	var tint := Color.WHITE

	# Holding the swing button with the sickle out winds up a Reap.
	if fighting and not locked and can_reap and Inp.held("use") and mode in ["move", "swing", "charge"]:
		_hold_t += dt
	else:
		_hold_t = 0.0
	if mode == "move" and _hold_t > Feel.now.reap_hold * (0.62 if G.flag("has_counterweight") else 1.0):
		mode = "charge"
		_t = 0.0
		Sfx.play("reap-charge", 0.6)
	if mode == "move":
		if not locked and not held_fast and _asked("hop"):
			_want = ""
			mode = "hop"
			_t = 0.0
			if fighting:
				invuln = maxf(invuln, Feel.now.hop_safe)
			Sfx.play("hop", 0.6)
			hop_dir = mv if mv != Vector2.ZERO else dir()
		elif fighting and not locked and (Inp.held("brace") or _asked("brace")) and not Fight.STOLEN.has("brace"):
			mode = "brace"
			_brace_least = 0.0 if Inp.held("brace") else 0.16
			_brace_t = 0.0
			_want = ""
			Sfx.play("brace", 0.6)
		elif not locked and not held_fast and _want == "use" and _want_t > 0 and _want_strike.is_valid():
			_want = ""
			_turn_to(mv)
			swing(_want_strike)
		elif mv != Vector2.ZERO:
			var speed := (Feel.now.walk_speed_fast if G.has_buff("speed") else Feel.now.walk_speed) * (0.6 if harm == "chilled" else 1.0)
			_step(mv.x * speed * dt, mv.y * speed * dt)
			_turn_to(mv)
			_walk_t += dt
			_step_t -= dt
			if _step_t <= 0:
				_step_t = 0.24 if G.has_buff("speed") else 0.3
				Sfx.play("step-" + str(world.surface(px, py)), 0.32)
		else:
			_walk_t = 0.0
			_step_t = 0.08
	if mode == "hop":
		var p := minf(1.0, _t / Feel.now.hop_time)
		_step(hop_dir.x * Feel.now.hop_speed * dt, hop_dir.y * Feel.now.hop_speed * dt)
		lift = sin(p * PI) * 70.0
		tex = side + "-jump"
		away = _hop_from * (1.0 - p)
		if p >= 1.0:
			mode = "move"
			_hop_from = Vector2.ZERO
			Sfx.play("land", 0.5)
	elif mode == "brace":
		tex = side + "-crouch"
		var k := "st-arabella-story-shield" + ("-left" if side == "left" else "")
		if Tex.exists(k):
			story = k
		_brace_t += dt
		if locked or (not Inp.held("brace") and _brace_t >= _brace_least):
			mode = "move"
	elif mode == "charge":
		tex = side + "-crouch"
		tint = Color("ffe9a8") if fmod(_t, 0.2) < 0.1 else Color.WHITE
		if not Inp.held("use") or locked:
			if G.s["vigor"] >= Feel.now.reap_cost and not locked:
				G.s["vigor"] -= Feel.now.reap_cost
				mode = "reap"
				_t = 0.0
				invuln = maxf(invuln, 0.3)
				if on_reap.is_valid():
					on_reap.call()
			else:
				mode = "move"
				if not locked:
					_tell("tired")
	elif mode == "reap":
		var f := int(_t / 0.07) % 4
		tex = "%s-swing-%d" % ["left" if f % 2 else "right", 2 if f < 2 else 3]
		if _t > 0.34:
			mode = "move"
	elif mode == "hurt":
		_step(hop_dir.x * Feel.now.hurt_push * dt, hop_dir.y * Feel.now.hurt_push * dt)
		tex = side + "-crouch"
		if _t > Feel.now.hurt_time:
			mode = "move"
	elif mode == "act":
		if _act_pose in WORK:
			tex = side + "-think"
			work = _act_pose
		else:
			tex = side + "-" + _act_pose
		if _t >= _act_for:
			mode = "move"
			var done := _act_done
			_act_done = Callable()
			if done.is_valid():
				done.call()
	elif mode == "swing":
		# wind-up, swing, follow-through; a queued press chains up to three hits
		var a := Feel.now.swing_before
		var b := Feel.now.swing_strike
		var c := Feel.now.swing_after
		tex = "%s-swing-%d" % [side, 1 if _t < a else (2 if _t < a + b else 3)]
		if _work != "":
			work = ("hoe-raise" if _t < a else "hoe-strike") if _work == "hoe" else _work
		if not _struck and _t >= a:
			_struck = true
			if _on_strike.is_valid():
				_on_strike.call(_combo)
		elif _struck and _t < a + b:
			_sweep()
		if _struck and _t < a + b:
			_step_in(dt)
		if _t >= a + b + c:
			if _queued and _combo < 3:
				_combo += 1
				_t = 0.0
				_struck = false
				_queued = false
				if Feel.now.hands:
					_turn_to(mv)   # not in the middle of a blow, but between two
				_aim_blow()
			else:
				mode = "move"

	var flip := false
	var grand := ""
	if tex == "":
		var moving := _walk_t > 0
		var f := int(_walk_t * 8.0)
		# Her true form, worn by choice after the good ending: it only walks and stands, so work and fighting fall back to the fairy.
		if G.flag("true_form") and work == "":
			grand = "st-arabella-true-%s-%s" % [face, ("walk-%d" % (f % 4 + 1)) if moving else "idle"]
		if face == "front" or face == "back":
			tex = "%s-%d" % [face, (2 if f % 2 else 1) if moving else 1]
			flip = moving and f % 4 == 3
		else:
			tex = ("%s-walk-%d" % [face, f % 4 + 1]) if moving else (face + "-idle")
	# The farm-work poses are a larger sheet drawn facing right; Brace is the painted shield pose.
	if story != "" and work == "":
		_show(story, 420.0 / 432.0, ACTOR_SCALE * 0.75, false, lift)
	elif work != "" and Tex.exists("st-arabella-work-" + work):
		_show("st-arabella-work-" + work, 444.0 / 456.0, ACTOR_SCALE * 0.72, side == "left", lift)
	elif grand != "" and Tex.exists(grand):
		_show(grand, 1.0, ACTOR_SCALE * 1.12, false, lift)
	else:
		_show("ch-arabella-" + tex, 320.0 / 328.0, ACTOR_SCALE, flip, lift)
	_spr.position += away.round()
	# what has hold of her, and the blink after a blow
	if harm != "" and (invuln <= 0 or harm == "frozen"):
		tint = HARM_TINT[harm] if (harm == "frozen" or fmod(_t, 0.5) < 0.3) else Color.WHITE
	elif flare > 0 and work == "" and mode != "charge":
		tint = Color("ff8a9c")
	tint.a = 0.45 if (invuln > 0 and mode != "hop" and int(invuln * 16) % 2) else 1.0
	_spr.modulate = tint
	var fx_key := ("st-status-fx-%s-%d" % [harm, 1 + int(_t * 4) % 2]) if harm != "" else ""
	var fx := Tex.tex(fx_key) if fx_key != "" else null
	_fx.visible = fx != null
	if fx:
		_fx.texture = fx
		_fx.centered = false
		var k := Defs.TW * 1.25 / fx.get_width()
		_fx.scale = Vector2(k, k)
		_fx.offset = Vector2(-0.5 * fx.get_width(), -fx.get_height())
		_fx.position = Vector2(0, 6)
		_fx.modulate.a = 0.9 if harm == "frozen" else 0.8
	position = Vector2(roundf(px), py)

## She hops from there (a bed, say) to where she already stands, whether or not the keys are locked.
func hop_from(at: Vector2) -> void:
	mode = "hop"
	_t = 0.0
	hop_dir = Vector2.ZERO
	_hop_from = at - Vector2(px, py)
	side = "left" if _hop_from.x > 0 else "right"
	Sfx.play("hop", 0.6)

func _show(key: String, oy: float, sc: float, flip: bool, lift: float) -> void:
	var t := Tex.tex(key)
	if t == null:
		return
	_spr.texture = t
	_spr.scale = Vector2(sc, sc)
	_spr.offset = Vector2(-0.5 * t.get_width(), -oy * t.get_height())
	_spr.flip_h = flip
	_spr.position = Vector2(0, -roundf(lift))
