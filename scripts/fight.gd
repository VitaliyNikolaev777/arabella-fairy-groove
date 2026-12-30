extends Node
## The parts of a fight that the farm and the dungeons share: sickle strikes, Reap, Demon Flare, link attacks, bond skills,
## thrown jars, and what people shout. (Game/src/world/fight.ts, and the strikes at the foot of world/actors.ts)
##
## A fight `f` is a Dictionary { scene, on_reap, on_bond }: `scene` is the place, which must have player: Player, enemies: Array,
## friend: Companion or null, sorted_layer(), floor_layer(), and a func event(what, arg) that hands everything on to Fight.event(f, what, arg).
## on_reap: Callable() and on_bond: Callable(did: String, by: Companion) are optional: what only this place knows about.
## Call start_fight(f) when the place is built, and fight_input(f, sickle_in_hand) every unlocked frame.

## Hearts needed before a fairy will use her bond skill, and before Wrath can be spent together.
const BOND_AT := 5
const LINK_AT := 8
const BOND_COST := 10

## What the Hollow Wick has taken for the rest of the fight: "bond" (the companion's skill), "basket", "brace".
var STOLEN: Array = []

var _bond_used := false
var _warned := false        # she has said she is badly hurt, in this room
var _quiet := 0             # nothing is shouted before this moment (ms)
var _landed := 0            # blows landed, for the companion's element on every third

# ---- what is said ----
func _voice(f: Dictionary, id: String, pair: int, chance: float, rest_ms: int) -> void:
	if _quiet > Time.get_ticks_msec() or randf() > chance:
		return
	_quiet = Time.get_ticks_msec() + rest_ms
	var p: Player = f["scene"].player
	Bark.say(f["scene"], p.px, p.py, Story.nth(id, pair))

func _shout(f: Dictionary, pair: int, chance := 1.0) -> void:
	_voice(f, "bark.arabella.fight", pair, chance, 5000)

## Arabella calling a move: 0 Reap, 1 link attack, 2 asking for a bond skill, 3 a blow that found the weak element.
func _call_move(f: Dictionary, pair: int, chance := 1.0) -> void:
	_voice(f, "bark.arabella.skill", pair, chance, 4000)

const RING_SHADER := preload("res://scripts/warn_ring.gdshader")

## A warning on the floor, its line exactly round the ground where the blow counts: 1.15 r to either side, 0.75 r up and down.
## The wall at a room's foot stands in front of the floor behind it; the part of a ring it would hide shows faintly through.
func warn_ring(place: Node, art: String, x: float, y: float, r: float) -> Sprite2D:
	var ring := _ring_picture(art, r, -100000.0)
	ring.position = Vector2(x, y)
	place.floor_layer().add_child(ring)
	if place.has_method("foot_wall") and place.foot_wall() < y + r * 0.75:
		var through := _ring_picture(art, r, place.foot_wall() - y)
		through.scale = Vector2.ONE
		through.z_index = 40
		through.self_modulate.a = 0.5
		ring.add_child(through)
	return ring

func _ring_picture(art: String, r: float, from: float) -> Sprite2D:
	var half := Vector2(r * 1.15, r * 0.75)
	var sheet := half + Vector2(1, 1) * r * 1.15 * 0.8   # room for the flames
	var ring := Sprite2D.new()
	ring.texture = Tex.tex(art)
	ring.scale = sheet * 2.0 / ring.texture.get_size()
	var m := ShaderMaterial.new()
	m.shader = RING_SHADER
	m.set_shader_parameter("half_size", half)
	m.set_shader_parameter("sheet", sheet)
	m.set_shader_parameter("show_from", from)
	ring.material = m
	return ring

## Run something a moment later, unless the place has gone by then.
func later(place: Node, seconds: float, fn: Callable) -> void:
	if place == null:
		return
	var t := place.create_tween()
	t.tween_interval(seconds)
	t.tween_callback(fn)

# ---- the fight in a place ----
## A new room: the bond skill is ready again.
func start_fight(f: Dictionary) -> void:
	_bond_used = false
	_warned = false
	_quiet = 0
	G.harm = ""
	var p: Player = f["scene"].player
	p.on_reap = func() -> void:
		_call_move(f, 0)
		if reap_strike(p, f["scene"].enemies):
			Hud.toast(Story.text("fight.level", {"level": G.s["level"]}))
			_shout(f, 3)
		if f.get("on_reap") is Callable:
			f["on_reap"].call()

## What the creatures, Arabella and her companion report. Every place passes its events on to here.
func event(f: Dictionary, what: String, arg: Variant = null) -> void:
	var place: Node = f["scene"]
	var p: Player = place.player
	match what:
		"weak":
			Bark.say(place, arg.x, arg.y + 120, Story.text("fight.weak"), Color("ffe27a"))
			_call_move(f, 3, 0.3)
		"glance":
			Bark.say(place, arg.x, arg.y + 120, Story.text("fight.glance"), Color("c8c8d8"))
		"kill":
			_shout(f, 4, 0.2)
		"veil-broken":
			effect(place, "st-fx-lantern-light", p.px, p.py - 70, {"size": 300.0, "depth": p.py + 4, "alpha": 0.95, "grow": 1.5, "time": 0.4})
			if _quiet < Time.get_ticks_msec() and randf() < 0.6:
				_quiet = Time.get_ticks_msec() + 4000
				Bark.say(place, p.px, p.py, Story.any_of("bark.arabella.veil"))
		"tired":
			Hud.toast(Story.text("fight.tired_reap"), 900)
		"parry":
			_shout(f, 1)
		"level-up":
			_shout(f, 3)
		"harm":
			_harmed(f, str(arg))
		"cured":
			G.harm = ""
			# arg is why it ended: by itself ("time"), by something she did ("act"), or by a dish ("remedy")
			if str(arg) != "time" or randf() < 0.5:
				var l := Story.any_of("bark.arabella.cured")
				if l != "" and _quiet < Time.get_ticks_msec():
					Bark.say(place, p.px, p.py, l)
		"player-hurt":
			if not _warned and G.s["hp"] > 0 and G.s["hp"] < G.s["maxHp"] * 0.3:
				_warned = true
				_quiet = 0
				_shout(f, 0)
			elif place.friend:
				place.friend.say(1, 0.35)

## Something has taken hold of her: she says so, whoever is with her answers, and the first time each is explained.
func _harmed(f: Dictionary, kind: String) -> void:
	var place: Node = f["scene"]
	var p: Player = place.player
	G.harm = kind
	_quiet = Time.get_ticks_msec() + 4000
	var l := Story.any_of("bark.arabella." + kind)
	if l != "":
		Bark.say(place, p.px, p.py, l)
	if place.friend:
		later(place, 1.5, func() -> void:
			if not is_instance_valid(place.friend) or place.friend == null:
				return
			var fr: Companion = place.friend
			var r := Story.any_of("bark.companion.%s.harm" % fr.id)
			if r != "":
				Bark.say(place, fr.x, fr.y - Npc.head_lift(fr.id), r, Companion.VOICE))
	if not G.flag("taught_harm_" + kind):
		G.set_flag("taught_harm_" + kind)
		var told := Story.tagged("prompt.harm", [kind])
		if not told.is_empty():
			later(place, 2.6, func() -> void: Hud.toast(_with_buttons(str(told[0]["text"])), 5200))

## "{hop}" in a tip becomes the button's name now.
func _with_buttons(text: String) -> String:
	for a: String in Inp.ACTIONS:
		text = text.replace("{%s}" % a, Inp.label(a) if Inp.label(a) != "" else a)
	return text

## Call every unlocked frame: the bond skill and the Wrath buttons. `sickle` says whether the sickle is in hand.
func fight_input(f: Dictionary, sickle: bool) -> void:
	var place: Node = f["scene"]
	var p: Player = place.player
	var friend: Companion = place.friend
	var s := G.s
	p.can_reap = sickle
	if Inp.pressed("bond"):
		if STOLEN.has("bond"):
			Hud.toast(Story.text("fight.bond_stolen"), 1400)
		elif friend == null:
			Hud.toast(Story.text("fight.bond_nobody"), 900)
		elif s["hearts"][friend.id] < BOND_AT:
			Hud.toast(Story.text("fight.bond_distant", {"who": Lang.t(friend.id.capitalize())}), 1300)
		elif _bond_used:
			Hud.toast(Story.text("fight.bond_used"), 900)
		elif s["vigor"] < BOND_COST:
			Hud.toast(Story.text("fight.too_tired"), 900)
		elif p.act(0.4, "think", func() -> void: pass):
			s["vigor"] -= BOND_COST
			_bond_used = true
			_quiet = 0
			_call_move(f, 2)
			var did := friend.bond(p, place.enemies)
			flash(place, Color.WHITE, 0.16)
			if f.get("on_bond") is Callable:
				f["on_bond"].call(did, friend)
	elif Inp.pressed("wrath"):
		if s["wrath"] < 100:
			Hud.toast(Story.text("fight.wrath_low"), 900)
			return
		var near: bool = friend != null and s["hearts"][friend.id] >= LINK_AT and Vector2(friend.x - p.px, friend.y - p.py).length() < 340
		s["wrath"] = 0
		p.act(0.45, "demon-flare", func() -> void: pass)
		flash(place, Color("b04cff"), 0.2)
		if near:
			_quiet = 0
			_call_move(f, 1)
			if friend.link(p, place.enemies):
				Hud.toast(Story.text("fight.level", {"level": s["level"]}))
			Hud.toast(Story.text("fight.link"), 1200)
		else:
			p.flare = 5.0 + G.wrath_segments()
			Sfx.play("flare")
			Hud.toast(Story.text("fight.flare"), 1200)
			_quiet = 0
			_shout(f, 2)

# ---- strikes ----
## How hard the sickle hits before combos, food and elements: her level, and the metal it is made of.
func sickle_power() -> int:
	return 3 + (int(G.s["level"]) - 1) + int(G.s["gear"]["sickle"]) * 2

func _strength(p: Player) -> float:
	return (2.0 if p.flare > 0 else 1.0) * (1.5 if G.has_buff("attack") else 1.0)

## The element of this blow: oil first, then the wick charm on a finisher, then the companion on every third hit.
func _blow_element(combo: int) -> String:
	var o := G.oil()
	if o != "":
		return o
	if combo == 3 and G.has_charm("charm-wick"):
		return "light"
	var f := str(G.s["party"]) if G.s["party"] else ""
	return Companion.ELEMENT_OF[f] if f != "" and _landed % 3 == 0 else ""

## One sickle strike on everything in front of Arabella. `combo` is which blow of the chain (1 to 3). Returns true when she levelled up.
## `struck`: who this blow has hit already; they are passed over, and whoever is hit now is added.
func sickle_strike(p: Player, enemies: Array, combo: int, struck: Array = []) -> bool:
	var d := p.aim if p.mode == "swing" else p.dir()
	var reach := Feel.now.reach
	var c := Vector2(p.px + d.x * reach, p.py - 24 + d.y * reach * 0.875)
	var hits := 0
	var dmg := int(round((sickle_power() + (2 if combo == 3 else 0)) * _strength(p)))
	if combo == 3 and G.has_charm("charm-whetstone"):
		dmg = int(ceil(dmg * 1.4))
	var levelled := false
	for e: Enemy in enemies:
		if e.dead or struck.has(e) or Vector2(e.x - c.x, e.y - 20 - c.y).length() >= Feel.now.reach_wide:
			continue
		struck.append(e)
		hits += 1
		_landed += 1
		G.add_wrath(9 if G.has_charm("charm-horn") else 6)
		if combo == 3:
			Sfx.play("hit-hard", 0.7)
		if e.hit(dmg, Vector2(p.px, p.py), Feel.now.push_third if combo == 3 else Feel.now.push, _blow_element(combo), combo == 3) and G.add_xp(e.stats["xp"]):
			levelled = true
		_weigh(e, combo == 3)
	if hits:
		_felt(p, combo == 3)
	return levelled

## A blow is felt: the two who touched stand still for a moment, and a third blow shakes the picture and her hands.
func _weigh(e: Enemy, hard: bool) -> void:
	if Feel.now.heft and not e.dead:
		e.pause = Feel.now.pause_third if hard else Feel.now.pause

func _felt(p: Player, hard: bool) -> void:
	if not Feel.now.heft:
		return
	p.pause = maxf(p.pause, Feel.now.pause_third if hard else Feel.now.pause)
	Feel.buzz(0.25, 0.5 if hard else 0.0, 0.14 if hard else 0.06)
	if hard:
		shake(p.world, 0.12, Feel.now.shake)

## Shake the picture of a place, if it can and she allows it.
func shake(place: Object, seconds: float, amount: float) -> void:
	var w: Variant = place if place.has_method("shake") else place.get("yard")
	if w and w.has_method("shake"):
		w.shake(seconds, amount)

## Let go of a held swing: one cut all the way round. Returns true when she levelled up.
func reap_strike(p: Player, enemies: Array) -> bool:
	Sfx.play("reap", 0.8)
	effect(p.world, "st-fx-spinning-slash", p.px, p.py - 60, {"size": 420.0, "depth": p.py + 2, "alpha": 0.9, "turn": 360.0, "time": 0.34})
	var dmg := int(round((sickle_power() + 2) * 1.5 * _strength(p)))
	var levelled := false
	for e: Enemy in enemies:
		if e.dead or Vector2(e.x - p.px, e.y - 20 - (p.py - 24)).length() >= 215:
			continue
		G.add_wrath(6)
		if e.hit(dmg, Vector2(p.px, p.py), 480.0, G.oil(), true) and G.add_xp(e.stats["xp"]):
			levelled = true
		_weigh(e, true)
		_felt(p, true)
	return levelled

## Throw a jar at whatever is in front of Arabella. Returns how many enemies it caught.
func throw_jar(p: Player, enemies: Array) -> int:
	var d := p.dir()
	var c := Vector2(p.px + d.x * 230, p.py - 24 + d.y * 190)
	var n := 0
	for e: Enemy in enemies:
		if e.dead or Vector2(e.x - c.x, e.y - 20 - c.y).length() >= 210:
			continue
		n += 1
		e.ignite(4)
		if e.hit(4, Vector2(p.px, p.py), 200, "", true):
			G.add_xp(e.stats["xp"])
	return n

# ---- pictures and flashes ----
## A picture hung in a place, centred on (x, y) and sorted among the things that stand there at `depth` (or flat on the floor).
## It sits in a holder of its own, so it can be turned and grown about its middle; free it with sprite.get_parent().queue_free().
func picture(place: Object, key: String, x: float, y: float, w: float, h: float, depth: float, flat := false) -> Sprite2D:
	var t := Tex.tex(key)
	if t == null:
		return null
	var holder := Node2D.new()
	holder.position = Vector2(x, y if flat else depth)
	var s := Sprite2D.new()
	s.texture = t
	s.scale = Vector2(w / t.get_width(), h / t.get_height())
	s.position = Vector2(0, 0.0 if flat else y - depth)
	holder.add_child(s)
	(place.floor_layer() if flat else place.sorted_layer()).add_child(holder)
	return s

## A picture that appears, fades and is gone. `o` may hold: size, depth, alpha (at the start), grow (times its size by the end),
## turn (degrees), rise (pixels), delay (seconds before it begins to fade), time (seconds of fading), add (glowing), flat (on the floor).
func effect(place: Object, key: String, x: float, y: float, o: Dictionary) -> Sprite2D:
	var size: float = o.get("size", 260.0)
	var s := picture(place, key, x, y, size, size, o.get("depth", y), o.get("flat", false))
	if s == null:
		return null
	s.modulate.a = o.get("alpha", 1.0)
	if o.get("add", false):
		s.material = glow_material()
	var time: float = o.get("time", 0.3)
	var t := s.create_tween().set_parallel()
	var delay: float = o.get("delay", 0.0)
	t.tween_property(s, "modulate:a", 0.0, time).set_delay(delay)
	if o.has("grow"):
		t.tween_property(s, "scale", s.scale * float(o["grow"]), time).set_delay(delay)
	if o.has("turn"):
		t.tween_property(s, "rotation_degrees", s.rotation_degrees + float(o["turn"]), time).set_delay(delay)
	if o.has("rise"):
		t.tween_property(s, "position:y", s.position.y - float(o["rise"]), time).set_delay(delay)
	t.chain().tween_callback(s.get_parent().queue_free)
	return s

var _glow: CanvasItemMaterial
func glow_material() -> CanvasItemMaterial:
	if _glow == null:
		_glow = CanvasItemMaterial.new()
		_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _glow

## The whole picture flares in a colour for a moment, under the gauges and the words.
func flash(place: Node, colour: Color, seconds: float) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	var r := ColorRect.new()
	r.color = colour
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	place.add_child(layer)
	var t := r.create_tween()
	t.tween_property(r, "modulate:a", 0.0, seconds)
	t.tween_callback(layer.queue_free)

# ---- pieces of story in a place ----
## Play a piece of story for a place and then tell it how it went: done.call(what the story returned). It is waited for here, and not
## in the place, because a story may leave for somewhere else and take the place down with it.
func tell(place: Node, story: Callable, done: Callable) -> void:
	var out: Variant = await story.call()
	if is_instance_valid(place) and place.is_inside_tree():
		done.call(out)
